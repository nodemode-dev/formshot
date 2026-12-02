use crate::error::{malformed, IoError, Result};
use crate::paths::Siblings;
use crate::raw::{RawMaterial, RawMesh, RawNode, RawScene, RawTexture, UpAxis};
use crate::watch::{Stage, Watch};
use fsh_core::{LengthUnit, Mat4, Quat, Vec2, Vec3, Vec4};
use fsh_scene::TextureRole;
use serde_json::Value;
use std::borrow::Cow;
use std::collections::BTreeMap;

const GLB_MAGIC: &[u8; 4] = b"glTF";
const CHUNK_JSON: u32 = 0x4E4F_534A;
const CHUNK_BIN: u32 = 0x004E_4942;

const SUPPORTED_REQUIRED: &[&str] = &[
    "KHR_materials_transmission",
    "KHR_materials_ior",
    "KHR_materials_clearcoat",
    "KHR_materials_emissive_strength",
    "KHR_materials_specular",
    "KHR_materials_volume",
    "KHR_texture_transform",
    "KHR_mesh_quantization",
    "KHR_texture_basisu",
    "EXT_texture_webp",
    "KHR_lights_punctual",
    "KHR_materials_unlit",
];

/// True when the bytes start like a GLB.
pub fn is_glb(bytes: &[u8]) -> bool {
    bytes.len() >= 4 && &bytes[..4] == GLB_MAGIC
}

fn u32_at(b: &[u8], at: usize) -> Option<u32> {
    let s = b.get(at..at.checked_add(4)?)?;
    Some(u32::from_le_bytes([s[0], s[1], s[2], s[3]]))
}

fn split_glb(bytes: &[u8]) -> Result<(&[u8], Option<&[u8]>)> {
    if bytes.len() < 12 {
        return malformed("GLB header is cut short");
    }
    let version = u32_at(bytes, 4).unwrap_or(0);
    if version != 2 {
        return Err(IoError::Unsupported(format!("GLB version {version} (only 2 is read)")));
    }
    let total = u32_at(bytes, 8).unwrap_or(0) as usize;
    if total > bytes.len() || total < 12 {
        return malformed(format!("GLB declares {total} bytes but the file has {}", bytes.len()));
    }
    let mut at = 12;
    let mut json = None;
    let mut bin = None;
    while at + 8 <= total {
        let len = u32_at(bytes, at).unwrap_or(0) as usize;
        let kind = u32_at(bytes, at + 4).unwrap_or(0);
        let start = at + 8;
        let end = start.checked_add(len).filter(|&e| e <= total);
        let Some(end) = end else {
            return malformed("a GLB chunk runs past the end of the file");
        };
        match kind {
            CHUNK_JSON if json.is_none() => json = Some(&bytes[start..end]),
            CHUNK_BIN if bin.is_none() && json.is_some() => bin = Some(&bytes[start..end]),
            _ => {}
        }
        at = end;
    }
    let json = json.ok_or_else(|| IoError::Malformed("GLB has no JSON chunk".into()))?;
    Ok((json, bin))
}

fn decode_base64(s: &str) -> Result<Vec<u8>> {
    let mut out = Vec::with_capacity(s.len() / 4 * 3);
    let mut acc = 0u32;
    let mut bits = 0u32;
    for c in s.bytes() {
        let v = match c {
            b'A'..=b'Z' => c - b'A',
            b'a'..=b'z' => c - b'a' + 26,
            b'0'..=b'9' => c - b'0' + 52,
            b'+' | b'-' => 62,
            b'/' | b'_' => 63,
            b'=' => break,
            b' ' | b'\n' | b'\r' | b'\t' => continue,
            _ => return malformed("a data URI holds a character that is not base64"),
        };
        acc = (acc << 6) | v as u32;
        bits += 6;
        if bits >= 8 {
            bits -= 8;
            out.push((acc >> bits) as u8);
            acc &= (1 << bits) - 1;
        }
    }
    Ok(out)
}

fn data_uri(uri: &str) -> Option<Result<Vec<u8>>> {
    let rest = uri.strip_prefix("data:")?;
    let Some(comma) = rest.find(',') else {
        return Some(malformed("a data URI has no comma"));
    };
    let (head, body) = (&rest[..comma], &rest[comma + 1..]);
    if !head.ends_with(";base64") {
        return Some(Err(IoError::Unsupported("data URIs that are not base64".into())));
    }
    Some(decode_base64(body))
}

fn idx(v: &Value, key: &str) -> Result<Option<usize>> {
    match v.get(key) {
        None | Some(Value::Null) => Ok(None),
        Some(x) => x
            .as_u64()
            .and_then(|n| usize::try_from(n).ok())
            .map(Some)
            .ok_or_else(|| IoError::Malformed(format!("\"{key}\" must be a non-negative integer"))),
    }
}

fn need(v: &Value, key: &str, what: &str) -> Result<usize> {
    idx(v, key)?.ok_or_else(|| IoError::Malformed(format!("{what} has no \"{key}\"")))
}

fn arr<'a>(v: &'a Value, key: &str) -> &'a [Value] {
    v.get(key).and_then(Value::as_array).map(Vec::as_slice).unwrap_or(&[])
}

fn num(v: &Value, key: &str, default: f32) -> f32 {
    v.get(key)
        .and_then(Value::as_f64)
        .map(|x| x as f32)
        .filter(|x| x.is_finite())
        .unwrap_or(default)
}

fn floats<const N: usize>(v: &Value, key: &str) -> Result<Option<[f32; N]>> {
    let Some(a) = v.get(key) else { return Ok(None) };
    let a = a.as_array().ok_or_else(|| IoError::Malformed(format!("\"{key}\" must be an array")))?;
    if a.len() != N {
        return malformed(format!("\"{key}\" must hold {N} numbers"));
    }
    let mut out = [0.0f32; N];
    for (o, x) in out.iter_mut().zip(a) {
        let f = x.as_f64().map(|f| f as f32).filter(|f| f.is_finite());
        *o = f.ok_or_else(|| IoError::Malformed(format!("\"{key}\" holds a value that is not a finite number")))?;
    }
    Ok(Some(out))
}

struct View {
    buffer: usize,
    offset: usize,
    length: usize,
    stride: Option<usize>,
}

struct Reader<'a> {
    json: &'a Value,
    buffers: Vec<Cow<'a, [u8]>>,
    views: Vec<View>,
    budget: usize,
}

fn comp_size(ctype: u64) -> Result<usize> {
    Ok(match ctype {
        5120 | 5121 => 1,
        5122 | 5123 => 2,
        5125 | 5126 => 4,
        _ => return malformed(format!("unknown accessor componentType {ctype}")),
    })
}

fn comps_of(kind: &str) -> Result<usize> {
    Ok(match kind {
        "SCALAR" => 1,
        "VEC2" => 2,
        "VEC3" => 3,
        "VEC4" => 4,
        "MAT2" | "MAT3" | "MAT4" => {
            return Err(IoError::Unsupported(format!("{kind} accessors in mesh attributes")))
        }
        _ => return malformed(format!("unknown accessor type {kind:?}")),
    })
}

fn read_comp(b: &[u8], ctype: u64, normalized: bool) -> f32 {
    match ctype {
        5120 => {
            let v = b[0] as i8 as f32;
            if normalized {
                (v / 127.0).max(-1.0)
            } else {
                v
            }
        }
        5121 => {
            let v = b[0] as f32;
            if normalized {
                v / 255.0
            } else {
                v
            }
        }
        5122 => {
            let v = i16::from_le_bytes([b[0], b[1]]) as f32;
            if normalized {
                (v / 32767.0).max(-1.0)
            } else {
                v
            }
        }
        5123 => {
            let v = u16::from_le_bytes([b[0], b[1]]) as f32;
            if normalized {
                v / 65535.0
            } else {
                v
            }
        }
        5125 => {
            let v = u32::from_le_bytes([b[0], b[1], b[2], b[3]]) as f32;
            if normalized {
                v / 4_294_967_295.0
            } else {
                v
            }
        }
        _ => f32::from_le_bytes([b[0], b[1], b[2], b[3]]),
    }
}

fn read_index(b: &[u8], ctype: u64) -> Result<u32> {
    Ok(match ctype {
        5121 => b[0] as u32,
        5123 => u16::from_le_bytes([b[0], b[1]]) as u32,
        5125 => u32::from_le_bytes([b[0], b[1], b[2], b[3]]),
        _ => return malformed(format!("index componentType {ctype} is not an unsigned integer")),
    })
}

impl<'a> Reader<'a> {
    fn view_bytes(&self, view: usize, offset: usize, elem: usize, stride: usize, count: usize) -> Result<&[u8]> {
        let v = self.views.get(view).ok_or_else(|| IoError::Malformed(format!("bufferView {view} does not exist")))?;
        let buf = &self.buffers[v.buffer];
        if offset > v.length {
            return malformed(format!("an accessor starts past the end of bufferView {view}"));
        }
        let need = if count == 0 {
            0
        } else {
            stride
                .checked_mul(count - 1)
                .and_then(|x| x.checked_add(elem))
                .and_then(|x| x.checked_add(offset))
                .ok_or_else(|| IoError::Malformed("accessor size overflows".into()))?
        };
        if need > v.length {
            return malformed(format!("an accessor needs {need} bytes but its bufferView has {}", v.length));
        }
        Ok(&buf[v.offset + offset..v.offset + v.length])
    }

    fn accessor(&self, i: usize) -> Result<&'a Value> {
        arr(self.json, "accessors")
            .get(i)
            .ok_or_else(|| IoError::Malformed(format!("accessor {i} does not exist")))
    }

    fn stride_of(&self, view: usize, elem: usize) -> Result<usize> {
        let s = self.views.get(view).and_then(|v| v.stride).unwrap_or(elem);
        if s < elem {
            return malformed(format!("byteStride {s} is smaller than the element size {elem}"));
        }
        Ok(s)
    }

    fn floats(&self, i: usize) -> Result<(Vec<f32>, usize)> {
        let a = self.accessor(i)?;
        let count = need(a, "count", "an accessor")?;
        let ctype = a.get("componentType").and_then(Value::as_u64).unwrap_or(0);
        let csize = comp_size(ctype)?;
        let comps = comps_of(a.get("type").and_then(Value::as_str).unwrap_or(""))?;
        let normalized = a.get("normalized").and_then(Value::as_bool).unwrap_or(false);
        let elem = comps * csize;
        let total = count
            .checked_mul(comps)
            .filter(|&t| t <= self.budget)
            .ok_or_else(|| IoError::Malformed(format!("accessor {i} declares more data than the file holds")))?;
        let mut out = Vec::new();
        if let Some(view) = idx(a, "bufferView")? {
            let offset = idx(a, "byteOffset")?.unwrap_or(0);
            let stride = self.stride_of(view, elem)?;
            let bytes = self.view_bytes(view, offset, elem, stride, count)?;
            out.reserve_exact(total);
            for e in 0..count {
                let base = e * stride;
                for c in 0..comps {
                    out.push(read_comp(&bytes[base + c * csize..], ctype, normalized));
                }
            }
        } else {
            out = vec![0.0; total];
        }
        if let Some(sp) = a.get("sparse") {
            let n = need(sp, "count", "a sparse accessor")?;
            if n > count {
                return malformed("a sparse accessor replaces more elements than it has");
            }
            let ind = sp.get("indices").ok_or_else(|| IoError::Malformed("sparse accessor without indices".into()))?;
            let val = sp.get("values").ok_or_else(|| IoError::Malformed("sparse accessor without values".into()))?;
            let ictype = ind.get("componentType").and_then(Value::as_u64).unwrap_or(0);
            let isize = comp_size(ictype)?;
            let ib = self.view_bytes(
                need(ind, "bufferView", "sparse indices")?,
                idx(ind, "byteOffset")?.unwrap_or(0),
                isize,
                isize,
                n,
            )?;
            let vb = self.view_bytes(
                need(val, "bufferView", "sparse values")?,
                idx(val, "byteOffset")?.unwrap_or(0),
                elem,
                elem,
                n,
            )?;
            for k in 0..n {
                let target = read_index(&ib[k * isize..], ictype)? as usize;
                if target >= count {
                    return malformed(format!("sparse index {target} is outside the accessor's {count} elements"));
                }
                for c in 0..comps {
                    out[target * comps + c] = read_comp(&vb[k * elem + c * csize..], ctype, normalized);
                }
            }
        }
        if out.iter().any(|v| !v.is_finite()) {
            return Err(IoError::InvalidData(format!("accessor {i} holds a value that is not finite")));
        }
        Ok((out, comps))
    }

    fn indices(&self, i: usize) -> Result<Vec<u32>> {
        let a = self.accessor(i)?;
        let count = need(a, "count", "an accessor")?;
        let ctype = a.get("componentType").and_then(Value::as_u64).unwrap_or(0);
        let csize = comp_size(ctype)?;
        if a.get("type").and_then(Value::as_str) != Some("SCALAR") {
            return malformed("an index accessor must be SCALAR");
        }
        if count > self.budget {
            return malformed(format!("accessor {i} declares more indices than the file holds"));
        }
        if a.get("sparse").is_some() {
            let (f, _) = self.floats(i)?;
            return Ok(f.into_iter().map(|v| v as u32).collect());
        }
        let Some(view) = idx(a, "bufferView")? else {
            return Ok(vec![0; count]);
        };
        let offset = idx(a, "byteOffset")?.unwrap_or(0);
        let stride = self.stride_of(view, csize)?;
        let bytes = self.view_bytes(view, offset, csize, stride, count)?;
        let mut out = Vec::with_capacity(count);
        for e in 0..count {
            out.push(read_index(&bytes[e * stride..], ctype)?);
        }
        Ok(out)
    }
}

fn vec3s(f: &[f32], comps: usize, what: &str) -> Result<Vec<Vec3>> {
    if comps != 3 {
        return malformed(format!("{what} must be VEC3"));
    }
    Ok(f.as_chunks::<3>().0.iter().map(|c| Vec3::new(c[0], c[1], c[2])).collect())
}

/// Reads glTF 2.0 (JSON or GLB) into a raw scene.
pub fn read_gltf(bytes: &[u8], name: &str, siblings: &Siblings, watch: &Watch) -> Result<RawScene> {
    watch.step(Stage::Reading, 0.0)?;
    let (json_bytes, bin) = if is_glb(bytes) { split_glb(bytes)? } else { (bytes, None) };
    let json: Value = serde_json::from_slice(json_bytes).map_err(|e| IoError::Malformed(format!("glTF JSON: {e}")))?;
    if !json.is_object() {
        return malformed("glTF JSON is not an object");
    }
    let version = json.get("asset").and_then(|a| a.get("version")).and_then(Value::as_str).unwrap_or("");
    if !version.starts_with('2') {
        return Err(IoError::Unsupported(format!("glTF version {version:?} (only 2.x is read)")));
    }
    for ext in arr(&json, "extensionsRequired") {
        let e = ext.as_str().unwrap_or("");
        if !SUPPORTED_REQUIRED.contains(&e) {
            return Err(IoError::Unsupported(format!("required glTF extension {e}")));
        }
    }
    let mut scene = RawScene::named(name);
    scene.unit = Some(LengthUnit::Metre);
    scene.up_axis = Some(UpAxis::Y);

    let mut buffers: Vec<Cow<[u8]>> = Vec::new();
    for (i, b) in arr(&json, "buffers").iter().enumerate() {
        let declared = need(b, "byteLength", "a buffer")?;
        let data: Cow<[u8]> = match b.get("uri").and_then(Value::as_str) {
            None => {
                if i != 0 {
                    return malformed(format!("buffer {i} has no uri"));
                }
                Cow::Borrowed(bin.ok_or_else(|| IoError::Malformed("buffer 0 has no uri and there is no GLB binary chunk".into()))?)
            }
            Some(uri) => match data_uri(uri) {
                Some(d) => Cow::Owned(d?),
                None => Cow::Owned(siblings.read(uri)?),
            },
        };
        if declared > data.len() {
            return malformed(format!("buffer {i} declares {declared} bytes but holds {}", data.len()));
        }
        buffers.push(match data {
            Cow::Borrowed(s) => Cow::Borrowed(&s[..declared]),
            Cow::Owned(mut v) => {
                v.truncate(declared);
                Cow::Owned(v)
            }
        });
    }
    let mut views = Vec::new();
    for (i, v) in arr(&json, "bufferViews").iter().enumerate() {
        let buffer = need(v, "buffer", "a bufferView")?;
        let offset = idx(v, "byteOffset")?.unwrap_or(0);
        let length = need(v, "byteLength", "a bufferView")?;
        let stride = idx(v, "byteStride")?;
        let Some(buf) = buffers.get(buffer) else {
            return malformed(format!("bufferView {i} names missing buffer {buffer}"));
        };
        if offset.checked_add(length).is_none_or(|e| e > buf.len()) {
            return malformed(format!("bufferView {i} runs past the end of buffer {buffer}"));
        }
        if stride == Some(0) {
            return malformed(format!("bufferView {i} has a zero byteStride"));
        }
        views.push(View { buffer, offset, length, stride });
    }
    let total_bytes: usize = buffers.iter().map(|b| b.len()).sum::<usize>() + json_bytes.len();
    let reader = Reader { json: &json, buffers, views, budget: total_bytes.saturating_mul(4).saturating_add(4096) };

    let images = arr(&json, "images");
    let textures_json = arr(&json, "textures");
    let mut tex_cache: BTreeMap<(usize, u8, u32), usize> = BTreeMap::new();
    for (mi, m) in arr(&json, "materials").iter().enumerate() {
        let mut mat = RawMaterial {
            name: m.get("name").and_then(Value::as_str).map(str::to_string).unwrap_or_else(|| format!("Material {mi}")),
            roughness: 1.0,
            metallic: 1.0,
            base_colour: [1.0; 3],
            ..Default::default()
        };
        let mut tex_refs: Vec<(&Value, TextureRole, &'static str)> = Vec::new();
        if let Some(pbr) = m.get("pbrMetallicRoughness") {
            if let Some(c) = floats::<4>(pbr, "baseColorFactor")? {
                mat.base_colour = [c[0], c[1], c[2]];
                if m.get("alphaMode").and_then(Value::as_str) == Some("BLEND") {
                    mat.opacity = c[3];
                }
            }
            mat.metallic = num(pbr, "metallicFactor", 1.0);
            mat.roughness = num(pbr, "roughnessFactor", 1.0);
            if let Some(t) = pbr.get("baseColorTexture") {
                tex_refs.push((t, TextureRole::BaseColour, "srgb"));
            }
            if let Some(t) = pbr.get("metallicRoughnessTexture") {
                tex_refs.push((t, TextureRole::OcclusionRoughnessMetalness, "linear"));
            }
        }
        if let Some(t) = m.get("normalTexture") {
            tex_refs.push((t, TextureRole::Normal, "linear"));
        }
        if let Some(t) = m.get("emissiveTexture") {
            tex_refs.push((t, TextureRole::Emission, "srgb"));
        }
        if let Some(t) = m.get("occlusionTexture") {
            tex_refs.push((t, TextureRole::Other, "linear"));
        }
        if let Some(e) = floats::<3>(m, "emissiveFactor")? {
            mat.emissive = e;
        }
        mat.double_sided = m.get("doubleSided").and_then(Value::as_bool).unwrap_or(false);
        if let Some(ext) = m.get("extensions") {
            if let Some(x) = ext.get("KHR_materials_transmission") {
                mat.transmission = num(x, "transmissionFactor", 0.0);
            }
            if let Some(x) = ext.get("KHR_materials_ior") {
                mat.ior = num(x, "ior", 1.5);
            }
            if let Some(x) = ext.get("KHR_materials_clearcoat") {
                mat.clearcoat = num(x, "clearcoatFactor", 0.0);
                mat.clearcoat_roughness = num(x, "clearcoatRoughnessFactor", 0.0);
            }
            if let Some(x) = ext.get("KHR_materials_emissive_strength") {
                mat.emissive_strength = num(x, "emissiveStrength", 1.0);
            }
            if let Some(x) = ext.get("KHR_materials_specular") {
                mat.specular = num(x, "specularFactor", 1.0);
            }
        }
        for (info, role, space) in tex_refs {
            let Some(ti) = idx(info, "index")? else { continue };
            let uv = idx(info, "texCoord")?.unwrap_or(0) as u32;
            let Some(t) = textures_json.get(ti) else {
                scene.warnings.push(format!("material {} names missing texture {ti}", mat.name));
                continue;
            };
            let mut source = idx(t, "source")?;
            if let Some(ext) = t.get("extensions").and_then(Value::as_object) {
                for v in ext.values() {
                    if let Some(s) = idx(v, "source")? {
                        source.get_or_insert(s);
                    }
                }
            }
            let Some(si) = source else { continue };
            let key = (si, role as u8, uv);
            let slot = if let Some(&s) = tex_cache.get(&key) {
                s
            } else {
                let Some(img) = images.get(si) else {
                    scene.warnings.push(format!("texture {ti} names missing image {si}"));
                    continue;
                };
                let uri = match img.get("uri").and_then(Value::as_str) {
                    Some(u) if !u.starts_with("data:") => match siblings.resolve(u) {
                        Ok(p) => p.to_string_lossy().into_owned(),
                        Err(_) => {
                            scene.warnings.push(format!("texture file {u} was not found beside the model"));
                            u.to_string()
                        }
                    },
                    _ => format!("#image{si}"),
                };
                scene.textures.push(RawTexture { uri, role, uv_set: uv, colour_space: space });
                tex_cache.insert(key, scene.textures.len() - 1);
                scene.textures.len() - 1
            };
            mat.textures.push(slot);
        }
        scene.materials.push(mat);
    }
    if scene.textures.iter().any(|t| t.uri.starts_with("#image")) {
        scene.warnings.push("embedded images are recorded as references only (#image<n>)".into());
    }

    let meshes_json = arr(&json, "meshes");
    let nodes_json = arr(&json, "nodes");
    let mut mesh_map: Vec<Option<Vec<usize>>> = vec![None; meshes_json.len()];
    let mut cameras_seen = !arr(&json, "cameras").is_empty();
    let mut skins_seen = false;

    let roots: Vec<usize> = {
        let scenes = arr(&json, "scenes");
        let chosen = idx(&json, "scene")?.unwrap_or(0);
        if let Some(s) = scenes.get(chosen) {
            let mut r = Vec::new();
            for n in arr(s, "nodes") {
                r.push(n.as_u64().map(|x| x as usize).ok_or_else(|| IoError::Malformed("scene node is not an index".into()))?);
            }
            r
        } else {
            let mut child = vec![false; nodes_json.len()];
            for n in nodes_json {
                for c in arr(n, "children") {
                    if let Some(c) = c.as_u64().and_then(|c| child.get_mut(c as usize)) {
                        *c = true;
                    }
                }
            }
            (0..nodes_json.len()).filter(|&i| !child[i]).collect()
        }
    };

    let mut visited = vec![false; nodes_json.len()];
    let mut stack: Vec<(usize, Option<usize>)> = roots.iter().rev().map(|&r| (r, None)).collect();
    let mut done = 0usize;
    while let Some((ni, parent)) = stack.pop() {
        let Some(n) = nodes_json.get(ni) else {
            return malformed(format!("node {ni} does not exist"));
        };
        if visited[ni] {
            scene.warnings.push(format!("node {ni} appears more than once in the hierarchy; later uses skipped"));
            continue;
        }
        visited[ni] = true;
        let transform = if let Some(m) = floats::<16>(n, "matrix")? {
            Mat4::from_cols_array(&m)
        } else {
            let t = floats::<3>(n, "translation")?.unwrap_or([0.0; 3]);
            let r = floats::<4>(n, "rotation")?.unwrap_or([0.0, 0.0, 0.0, 1.0]);
            let s = floats::<3>(n, "scale")?.unwrap_or([1.0; 3]);
            Mat4::from_trs(Vec3::from(t), Quat::new(r[0], r[1], r[2], r[3]).normalize(), Vec3::from(s))
        };
        if n.get("camera").is_some() {
            cameras_seen = true;
        }
        if n.get("skin").is_some() {
            skins_seen = true;
        }
        let mut parts = Vec::new();
        if let Some(mi) = idx(n, "mesh")? {
            let Some(mj) = meshes_json.get(mi) else {
                return malformed(format!("node {ni} names missing mesh {mi}"));
            };
            if mesh_map[mi].is_none() {
                watch.step(Stage::Reading, done as f32 / meshes_json.len().max(1) as f32)?;
                let list = read_mesh(&reader, mj, mi, &mut scene, watch)?;
                mesh_map[mi] = Some(list);
                done += 1;
            }
            parts = mesh_map[mi].clone().unwrap_or_default();
        }
        let name = n.get("name").and_then(Value::as_str).map(str::to_string).unwrap_or_else(|| format!("Node {ni}"));
        scene.nodes.push(RawNode { name, parent, transform, meshes: parts });
        let me = scene.nodes.len() - 1;
        for c in arr(n, "children").iter().rev() {
            let c = c.as_u64().map(|x| x as usize).ok_or_else(|| IoError::Malformed("a child is not a node index".into()))?;
            stack.push((c, Some(me)));
        }
    }
    if cameras_seen {
        scene.warnings.push("cameras in the file were ignored".into());
    }
    if skins_seen || !arr(&json, "animations").is_empty() {
        scene.warnings.push("skins and animations were ignored; meshes are read in their rest pose".into());
    }
    if json.get("extensions").and_then(|e| e.get("KHR_lights_punctual")).is_some() {
        scene.warnings.push("lights in the file were ignored".into());
    }
    watch.step(Stage::Reading, 1.0)?;
    Ok(scene)
}

fn read_mesh(r: &Reader, mj: &Value, mi: usize, scene: &mut RawScene, watch: &Watch) -> Result<Vec<usize>> {
    let mesh_name = mj.get("name").and_then(Value::as_str).map(str::to_string).unwrap_or_else(|| format!("Mesh {mi}"));
    let prims = arr(mj, "primitives");
    let mut out = Vec::new();
    for (pi, p) in prims.iter().enumerate() {
        watch.poll(0)?;
        let mode = p.get("mode").and_then(Value::as_u64).unwrap_or(4);
        if !(4..=6).contains(&mode) {
            scene.warnings.push(format!("{mesh_name}: primitive {pi} draws points or lines and was skipped"));
            continue;
        }
        if !arr(p, "targets").is_empty() {
            scene.warnings.push(format!("{mesh_name}: morph targets were ignored"));
        }
        let attrs = p.get("attributes").ok_or_else(|| IoError::Malformed(format!("{mesh_name}: primitive without attributes")))?;
        let pos_i = need(attrs, "POSITION", "a primitive")?;
        let (pf, pc) = r.floats(pos_i)?;
        let positions = vec3s(&pf, pc, "POSITION")?;
        let n = positions.len();
        let mut m = RawMesh {
            name: if prims.len() > 1 { format!("{mesh_name} {pi}") } else { mesh_name.clone() },
            positions,
            ..Default::default()
        };
        if let Some(ni) = idx(attrs, "NORMAL")? {
            let (f, c) = r.floats(ni)?;
            m.normals = vec3s(&f, c, "NORMAL")?;
            if m.normals.len() != n {
                return malformed(format!("{mesh_name}: NORMAL count differs from POSITION count"));
            }
        }
        let mut set = 0;
        while let Some(ti) = idx(attrs, &format!("TEXCOORD_{set}"))? {
            let (f, c) = r.floats(ti)?;
            if c != 2 || f.len() / 2 != n {
                return malformed(format!("{mesh_name}: TEXCOORD_{set} must be VEC2 with one entry per vertex"));
            }
            m.uvs.push(f.as_chunks::<2>().0.iter().map(|c| Vec2::new(c[0], c[1])).collect());
            set += 1;
        }
        if let Some(ci) = idx(attrs, "COLOR_0")? {
            let (f, c) = r.floats(ci)?;
            if !(c == 3 || c == 4) || f.len() / c != n {
                return malformed(format!("{mesh_name}: COLOR_0 must be VEC3 or VEC4 with one entry per vertex"));
            }
            m.colours = f
                .chunks_exact(c)
                .map(|v| Vec4::new(v[0], v[1], v[2], if c == 4 { v[3] } else { 1.0 }))
                .collect();
        }
        let list = match idx(p, "indices")? {
            Some(ii) => r.indices(ii)?,
            None => (0..n as u32).collect(),
        };
        m.indices = match mode {
            4 => {
                let mut l = list;
                l.truncate(l.len() / 3 * 3);
                l
            }
            5 => {
                let mut t = Vec::with_capacity(list.len().saturating_sub(2) * 3);
                for i in 0..list.len().saturating_sub(2) {
                    let o = i % 2;
                    t.extend_from_slice(&[list[i], list[i + 1 + o], list[i + 2 - o]]);
                }
                t
            }
            _ => {
                let mut t = Vec::with_capacity(list.len().saturating_sub(2) * 3);
                for i in 1..list.len().saturating_sub(1) {
                    t.extend_from_slice(&[list[i], list[i + 1], list[0]]);
                }
                t
            }
        };
        if let Some(mat) = idx(p, "material")? {
            if mat < scene.materials.len() {
                m.material = Some(mat);
            } else {
                scene.warnings.push(format!("{mesh_name}: missing material {mat}"));
            }
        }
        if let Some(ti) = idx(attrs, "TANGENT")? {
            let (f, c) = r.floats(ti)?;
            if c != 4 || f.len() / 4 != n {
                return malformed(format!("{mesh_name}: TANGENT must be VEC4 with one entry per vertex"));
            }
            let t: Vec<Vec4> = f.as_chunks::<4>().0.iter().map(|v| Vec4::new(v[0], v[1], v[2], if v[3] < 0.0 { -1.0 } else { 1.0 })).collect();
            scene.tangents.resize(scene.meshes.len(), Vec::new());
            scene.tangents.push(t);
        }
        scene.meshes.push(m);
        out.push(scene.meshes.len() - 1);
    }
    Ok(out)
}
