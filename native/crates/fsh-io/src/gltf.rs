use crate::error::{malformed, IoError, Result};
use crate::gltf_pose::{Moment, Pose, Shape};
use crate::paths::Siblings;
use crate::raw::{
    RawLight, RawLightKind, RawMaterial, RawMaterialExtra, RawMesh, RawNative, RawNode, RawScene, RawSlot, RawTexture, UpAxis,
};
use crate::watch::{Stage, Watch};
use fsh_core::{LengthUnit, Mat4, Vec2, Vec3, Vec4};
use fsh_scene::fsh_materials::{ColourSpace, Filter, Wrap};
use fsh_scene::{Channel, MapProjection, MaterialInput, TextureRole, TextureSlot, UvTransform};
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
    "KHR_materials_sheen",
    "KHR_materials_iridescence",
    "KHR_materials_dispersion",
    "KHR_materials_anisotropy",
    "KHR_texture_transform",
    "KHR_mesh_quantization",
    "KHR_texture_basisu",
    "EXT_texture_webp",
    "KHR_lights_punctual",
    "KHR_materials_unlit",
    "KHR_materials_variants",
    "KHR_node_visibility",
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

pub(crate) fn idx(v: &Value, key: &str) -> Result<Option<usize>> {
    match v.get(key) {
        None | Some(Value::Null) => Ok(None),
        Some(x) => x
            .as_u64()
            .and_then(|n| usize::try_from(n).ok())
            .map(Some)
            .ok_or_else(|| IoError::Malformed(format!("\"{key}\" must be a non-negative integer"))),
    }
}

pub(crate) fn need(v: &Value, key: &str, what: &str) -> Result<usize> {
    idx(v, key)?.ok_or_else(|| IoError::Malformed(format!("{what} has no \"{key}\"")))
}

pub(crate) fn arr<'a>(v: &'a Value, key: &str) -> &'a [Value] {
    v.get(key).and_then(Value::as_array).map(Vec::as_slice).unwrap_or(&[])
}

fn num(v: &Value, key: &str, default: f32) -> f32 {
    v.get(key)
        .and_then(Value::as_f64)
        .map(|x| x as f32)
        .filter(|x| x.is_finite())
        .unwrap_or(default)
}

pub(crate) fn floats<const N: usize>(v: &Value, key: &str) -> Result<Option<[f32; N]>> {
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

pub(crate) struct Reader<'a> {
    pub(crate) json: &'a Value,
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
        "MAT4" => 16,
        "MAT2" | "MAT3" => return Err(IoError::Unsupported(format!("{kind} accessors"))),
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

    pub(crate) fn floats(&self, i: usize) -> Result<(Vec<f32>, usize)> {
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

pub(crate) fn vec3s(f: &[f32], comps: usize, what: &str) -> Result<Vec<Vec3>> {
    if comps != 3 {
        return malformed(format!("{what} must be VEC3"));
    }
    Ok(f.as_chunks::<3>().0.iter().map(|c| Vec3::new(c[0], c[1], c[2])).collect())
}

/// Reads glTF 2.0 (JSON or GLB) into a raw scene, posed as its nodes stand.
pub fn read_gltf(bytes: &[u8], name: &str, siblings: &Siblings, watch: &Watch) -> Result<RawScene> {
    read_gltf_at(bytes, name, siblings, None, watch)
}

/// Same as [`read_gltf`], with the model posed as a clip of the file has it at one moment.
pub fn read_gltf_at(bytes: &[u8], name: &str, siblings: &Siblings, moment: Option<&Moment>, watch: &Watch) -> Result<RawScene> {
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

    let mut tex = Textures { json: &json, uris: BTreeMap::new(), cache: BTreeMap::new() };
    for (mi, m) in arr(&json, "materials").iter().enumerate() {
        read_material(&reader, siblings, m, mi, &mut tex, &mut scene)?;
    }
    let root_ext = json.get("extensions");
    if let Some(v) = root_ext.and_then(|e| e.get("KHR_materials_variants")) {
        scene.variants = arr(v, "variants")
            .iter()
            .enumerate()
            .map(|(i, x)| x.get("name").and_then(Value::as_str).map(str::to_string).unwrap_or_else(|| format!("Variant {i}")))
            .collect();
    }
    if let Some(l) = root_ext.and_then(|e| e.get("KHR_lights_punctual")) {
        for (i, x) in arr(l, "lights").iter().enumerate() {
            scene.lights.push(read_light(x, i)?);
        }
    }

    let meshes_json = arr(&json, "meshes");
    let nodes_json = arr(&json, "nodes");
    let mut mesh_map: Vec<Option<Vec<usize>>> = vec![None; meshes_json.len()];
    let mut cameras_seen = !arr(&json, "cameras").is_empty();
    let mut pose = Pose::read(&reader, moment)?;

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
        let transform = pose.local(ni);
        if n.get("camera").is_some() {
            cameras_seen = true;
        }
        let mut parts = Vec::new();
        let mut skinned = false;
        if let Some(mi) = idx(n, "mesh")? {
            let Some(mj) = meshes_json.get(mi) else {
                return malformed(format!("node {ni} names missing mesh {mi}"));
            };
            let shape = pose.shape(&reader, ni, mj)?;
            watch.step(Stage::Reading, (done as f32 / meshes_json.len().max(1) as f32).min(1.0))?;
            if !shape.is_plain() {
                skinned = shape.joints.is_some();
                parts = read_mesh(&reader, mj, mi, &shape, &mut scene, watch)?;
                done += 1;
            } else {
                if mesh_map[mi].is_none() {
                    mesh_map[mi] = Some(read_mesh(&reader, mj, mi, &shape, &mut scene, watch)?);
                    done += 1;
                }
                parts = mesh_map[mi].clone().unwrap_or_default();
            }
        }
        let name = n.get("name").and_then(Value::as_str).map(str::to_string).unwrap_or_else(|| format!("Node {ni}"));
        let (parent, transform) = if skinned { (None, Mat4::IDENTITY) } else { (parent, transform) };
        scene.nodes.push(RawNode { name, parent, transform, meshes: parts });
        let me = scene.nodes.len() - 1;
        let ext = n.get("extensions");
        if let Some(li) = ext.and_then(|e| e.get("KHR_lights_punctual")).map(|e| idx(e, "light")).transpose()?.flatten() {
            if li < scene.lights.len() {
                scene.node_extra_mut(me).light = Some(li);
            } else {
                scene.warnings.push(format!("node {ni} names missing light {li}"));
            }
        }
        if ext.and_then(|e| e.get("KHR_node_visibility")).and_then(|v| v.get("visible")).and_then(Value::as_bool) == Some(false) {
            scene.node_extra_mut(me).visible = false;
        }
        if let Some(md) = n.get("extras").and_then(|e| e.get("formshot")).and_then(|f| f.get("metadata")).and_then(Value::as_object) {
            let pairs: Vec<(String, String)> = md.iter().filter_map(|(k, v)| v.as_str().map(|s| (k.clone(), s.to_string()))).collect();
            scene.node_extra_mut(me).metadata.extend(pairs);
        }
        for c in arr(n, "children").iter().rev() {
            let c = c.as_u64().map(|x| x as usize).ok_or_else(|| IoError::Malformed("a child is not a node index".into()))?;
            stack.push((c, Some(me)));
        }
    }
    if cameras_seen {
        scene.warnings.push("cameras in the file were ignored".into());
    }
    let clips: Vec<&str> = arr(&json, "animations").iter().filter_map(|a| a.get("name").and_then(Value::as_str)).collect();
    if moment.is_none() && !clips.is_empty() {
        scene.warnings.push(format!("the model is read as it stands; import it with clip and clip_time for a moment of one of its clips: {}", clips.join(", ")));
    }
    watch.step(Stage::Reading, 1.0)?;
    Ok(scene)
}

fn read_light(x: &Value, i: usize) -> Result<RawLight> {
    let name = x.get("name").and_then(Value::as_str).map(str::to_string).unwrap_or_else(|| format!("Light {i}"));
    let colour = floats::<3>(x, "color")?.unwrap_or([1.0; 3]).map(|v| v.max(0.0));
    let intensity = num(x, "intensity", 1.0).max(0.0);
    let kind = match x.get("type").and_then(Value::as_str).unwrap_or("") {
        "directional" => RawLightKind::Directional,
        "spot" => {
            let s = x.get("spot");
            let outer = s.map(|s| num(s, "outerConeAngle", std::f32::consts::FRAC_PI_4)).unwrap_or(std::f32::consts::FRAC_PI_4);
            let inner = s.map(|s| num(s, "innerConeAngle", 0.0)).unwrap_or(0.0);
            let outer = outer.clamp(1.0e-4, std::f32::consts::FRAC_PI_2);
            RawLightKind::Spot { inner: inner.clamp(0.0, outer), outer }
        }
        "point" => RawLightKind::Point,
        other => return malformed(format!("light {i} has the unknown type {other:?}")),
    };
    let native = x
        .get("extras")
        .and_then(|e| e.get("formshot"))
        .filter(|f| f.get("format").and_then(Value::as_str) == Some("formshot.light"))
        .and_then(|f| f.get("light"))
        .filter(|v| v.is_object())
        .map(Value::to_string);
    Ok(RawLight { name, kind, colour, intensity, native })
}

fn read_mesh(r: &Reader, mj: &Value, mi: usize, shape: &Shape, scene: &mut RawScene, watch: &Watch) -> Result<Vec<usize>> {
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
            m.uvs.push(f.as_chunks::<2>().0.iter().map(|c| Vec2::new(c[0], 1.0 - c[1])).collect());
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
        if let Some(v) = p.get("extensions").and_then(|e| e.get("KHR_materials_variants")) {
            let mut list = Vec::new();
            for mp in arr(v, "mappings") {
                let Some(mat) = idx(mp, "material")?.filter(|&m| m < scene.materials.len()) else { continue };
                list.extend(arr(mp, "variants").iter().filter_map(Value::as_u64).map(|v| (v as usize, mat)));
            }
            scene.variant_materials.resize(scene.meshes.len(), Vec::new());
            scene.variant_materials.push(list);
        }
        let mut tangents: Vec<Vec4> = Vec::new();
        if let Some(ti) = idx(attrs, "TANGENT")? {
            let (f, c) = r.floats(ti)?;
            if c != 4 || f.len() / 4 != n {
                return malformed(format!("{mesh_name}: TANGENT must be VEC4 with one entry per vertex"));
            }
            tangents = f.as_chunks::<4>().0.iter().map(|v| Vec4::new(v[0], v[1], v[2], if v[3] < 0.0 { -1.0 } else { 1.0 })).collect();
        }
        if !shape.is_plain() {
            shape.apply(r, p, &mesh_name, &m.indices, &mut m.positions, &mut m.normals, &mut tangents)?;
        }
        if !tangents.is_empty() {
            scene.tangents.resize(scene.meshes.len(), Vec::new());
            scene.tangents.push(tangents);
        }
        scene.meshes.push(m);
        out.push(scene.meshes.len() - 1);
    }
    Ok(out)
}

struct Textures<'a> {
    json: &'a Value,
    uris: BTreeMap<usize, String>,
    cache: BTreeMap<(usize, u8, u32), usize>,
}

fn wrap_of(code: u64) -> Wrap {
    match code {
        33071 => Wrap::Clamp,
        33648 => Wrap::Mirror,
        _ => Wrap::Repeat,
    }
}

fn filter_of(mag: Option<u64>, min: Option<u64>) -> Filter {
    match (mag, min) {
        (Some(9728), None | Some(9728) | Some(9984) | Some(9986)) => Filter::Nearest,
        (_, Some(9728) | Some(9729)) => Filter::Bilinear,
        _ => Filter::Trilinear,
    }
}

/// glTF's `KHR_texture_transform` (`T * R(-r) * S` on uvs whose v grows downwards) as a slot transform on uvs whose
/// v grows upwards, the convention the texture sampler reads (row 0 at v = 1).
pub fn gltf_texture_transform(offset: [f32; 2], rotation: f32, scale: [f32; 2]) -> UvTransform {
    let (s, c) = rotation.sin_cos();
    UvTransform {
        offset: [offset[0] + scale[1] * s, 1.0 - offset[1] - scale[1] * c],
        scale,
        rotation,
        ..UvTransform::default()
    }
}

fn image_uri(r: &Reader, siblings: &Siblings, si: usize, tex: &mut Textures, scene: &mut RawScene) -> Result<Option<String>> {
    if let Some(u) = tex.uris.get(&si) {
        return Ok(Some(u.clone()));
    }
    let Some(img) = arr(tex.json, "images").get(si) else {
        scene.warnings.push(format!("a texture names missing image {si}"));
        return Ok(None);
    };
    let name = img.get("name").and_then(Value::as_str).map(str::to_string).unwrap_or_else(|| format!("image {si}"));
    let uri = match (img.get("uri").and_then(Value::as_str), idx(img, "bufferView")?) {
        (Some(u), _) if u.starts_with("data:") => match data_uri(u) {
            Some(Ok(bytes)) => scene.add_image(name, bytes),
            _ => {
                scene.warnings.push(format!("{name}: its data URI could not be decoded; the texture was skipped"));
                return Ok(None);
            }
        },
        (Some(u), _) => match siblings.resolve(u) {
            Ok(p) => p.to_string_lossy().into_owned(),
            Err(IoError::OutsideFolder(_)) => {
                scene.warnings.push(format!("texture file {u} lies outside the model's folder and was not read"));
                u.to_string()
            }
            Err(_) => {
                scene.warnings.push(format!("texture file {u} was not found beside the model"));
                u.to_string()
            }
        },
        (None, Some(bv)) => {
            let v = r.views.get(bv).ok_or_else(|| IoError::Malformed(format!("image {si} names missing bufferView {bv}")))?;
            let bytes = r.buffers[v.buffer][v.offset..v.offset + v.length].to_vec();
            scene.add_image(name, bytes)
        }
        (None, None) => {
            scene.warnings.push(format!("{name} has neither a uri nor a bufferView; the texture was skipped"));
            return Ok(None);
        }
    };
    tex.uris.insert(si, uri.clone());
    Ok(Some(uri))
}

fn texture_slot(
    r: &Reader,
    siblings: &Siblings,
    info: &Value,
    role: TextureRole,
    space: &'static str,
    tex: &mut Textures,
    scene: &mut RawScene,
) -> Result<Option<(usize, TextureSlot)>> {
    let Some(ti) = idx(info, "index")? else { return Ok(None) };
    let tt = info.get("extensions").and_then(|e| e.get("KHR_texture_transform"));
    let uv = match tt.map(|t| idx(t, "texCoord")).transpose()?.flatten() {
        Some(set) => set,
        None => idx(info, "texCoord")?.unwrap_or(0),
    } as u32;
    let Some(t) = arr(tex.json, "textures").get(ti) else {
        scene.warnings.push(format!("a material names missing texture {ti}"));
        return Ok(None);
    };
    let mut source = idx(t, "source")?;
    if let Some(ext) = t.get("extensions").and_then(Value::as_object) {
        for v in ext.values() {
            if let Some(s) = idx(v, "source")? {
                source.get_or_insert(s);
            }
        }
    }
    let Some(si) = source else { return Ok(None) };
    let key = (si, role as u8, uv);
    let index = match tex.cache.get(&key) {
        Some(&i) => i,
        None => {
            let Some(uri) = image_uri(r, siblings, si, tex, scene)? else { return Ok(None) };
            scene.textures.push(RawTexture { uri, role, uv_set: uv, colour_space: space });
            tex.cache.insert(key, scene.textures.len() - 1);
            scene.textures.len() - 1
        }
    };
    let mut slot = TextureSlot { projection: MapProjection::Uv { set: uv }, ..TextureSlot::default() };
    if let Some(t) = tt {
        let offset = floats::<2>(t, "offset")?.unwrap_or([0.0, 0.0]);
        let scale = floats::<2>(t, "scale")?.unwrap_or([1.0, 1.0]);
        slot.transform = gltf_texture_transform(offset, num(t, "rotation", 0.0), scale);
    }
    if let Some(sampler) = idx(t, "sampler")?.and_then(|s| arr(tex.json, "samplers").get(s)) {
        let code = |k: &str| sampler.get(k).and_then(Value::as_u64);
        let (ws, wt) = (code("wrapS").unwrap_or(10497), code("wrapT").unwrap_or(10497));
        if ws != wt {
            scene.warnings.push(format!("texture {ti} wraps differently along u and v; its u wrapping is used for both"));
        }
        slot.wrap = wrap_of(ws);
        slot.filter = filter_of(code("magFilter"), code("minFilter"));
    }
    Ok(Some((index, slot)))
}

struct Want<'a> {
    info: &'a Value,
    what: &'static str,
    role: TextureRole,
    space: &'static str,
    inputs: &'a [(MaterialInput, Channel, Option<ColourSpace>)],
    strength: f32,
}

fn want<'a>(
    parent: Option<&'a Value>,
    key: &'static str,
    role: TextureRole,
    space: &'static str,
    inputs: &'a [(MaterialInput, Channel, Option<ColourSpace>)],
) -> Option<Want<'a>> {
    let info = parent?.get(key)?;
    let strength = info.get("scale").and_then(Value::as_f64).map(|v| v as f32).filter(|v| v.is_finite()).unwrap_or(1.0);
    Some(Want { info, what: key, role, space, inputs, strength })
}

const BASE: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[(MaterialInput::BaseColor, Channel::Rgb, Some(ColourSpace::Srgb))];
const BASE_ALPHA: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[
    (MaterialInput::BaseColor, Channel::Rgb, Some(ColourSpace::Srgb)),
    (MaterialInput::GeometryOpacity, Channel::A, Some(ColourSpace::Srgb)),
];
const METAL_ROUGH: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[
    (MaterialInput::SpecularRoughness, Channel::G, Some(ColourSpace::Data)),
    (MaterialInput::BaseMetalness, Channel::B, Some(ColourSpace::Data)),
];
const NORMAL: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[(MaterialInput::Normal, Channel::Rgb, Some(ColourSpace::Data))];
const EMISSION: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[(MaterialInput::EmissionColor, Channel::Rgb, Some(ColourSpace::Srgb))];
const COAT: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[(MaterialInput::CoatWeight, Channel::R, Some(ColourSpace::Data))];
const COAT_ROUGH: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[(MaterialInput::CoatRoughness, Channel::G, Some(ColourSpace::Data))];
const SPECULAR: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[(MaterialInput::SpecularWeight, Channel::A, Some(ColourSpace::Data))];
const SHEEN: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[(MaterialInput::FuzzColor, Channel::Rgb, Some(ColourSpace::Srgb))];
const SHEEN_ROUGH: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[(MaterialInput::FuzzRoughness, Channel::A, Some(ColourSpace::Data))];
const NONE_INPUTS: &[(MaterialInput, Channel, Option<ColourSpace>)] = &[];

fn read_material(r: &Reader, siblings: &Siblings, m: &Value, mi: usize, tex: &mut Textures, scene: &mut RawScene) -> Result<()> {
    let mut mat = RawMaterial {
        name: m.get("name").and_then(Value::as_str).map(str::to_string).unwrap_or_else(|| format!("Material {mi}")),
        roughness: 1.0,
        metallic: 1.0,
        base_colour: [1.0; 3],
        ..Default::default()
    };
    let mut extra = RawMaterialExtra::default();
    let alpha_mode = m.get("alphaMode").and_then(Value::as_str).unwrap_or("OPAQUE");
    let cutoff = num(m, "alphaCutoff", 0.5);
    let pbr = m.get("pbrMetallicRoughness");
    let mut alpha = 1.0;
    if let Some(pbr) = pbr {
        if let Some(c) = floats::<4>(pbr, "baseColorFactor")? {
            mat.base_colour = [c[0], c[1], c[2]];
            alpha = c[3];
        }
        mat.metallic = num(pbr, "metallicFactor", 1.0);
        mat.roughness = num(pbr, "roughnessFactor", 1.0);
    }
    let alpha_textured = pbr.and_then(|p| p.get("baseColorTexture")).is_some();
    match alpha_mode {
        "BLEND" => mat.opacity = alpha,
        "MASK" => {
            mat.opacity = if alpha_textured { alpha } else if alpha >= cutoff { 1.0 } else { 0.0 };
            extra.alpha_cutoff = Some(cutoff);
        }
        _ => {}
    }
    if let Some(e) = floats::<3>(m, "emissiveFactor")? {
        mat.emissive = e;
    }
    mat.double_sided = m.get("doubleSided").and_then(Value::as_bool).unwrap_or(false);
    let ext = m.get("extensions");
    let x = |name: &str| ext.and_then(|e| e.get(name));
    let mut has_volume = false;
    if let Some(v) = x("KHR_materials_volume") {
        has_volume = num(v, "thicknessFactor", 0.0) > 0.0;
        let c = floats::<3>(v, "attenuationColor")?.unwrap_or([1.0; 3]);
        extra.attenuation = Some((c, num(v, "attenuationDistance", f32::INFINITY)));
    }
    if let Some(v) = x("KHR_materials_transmission") {
        mat.transmission = num(v, "transmissionFactor", 0.0);
        extra.thin_walled = Some(!has_volume && mat.transmission > 0.0);
    } else if has_volume {
        extra.thin_walled = Some(false);
    }
    let absorbs = extra.attenuation.is_some_and(|(_, d)| d.is_finite() && d > 0.0);
    let base_textured = pbr.and_then(|p| p.get("baseColorTexture")).is_some();
    if mat.transmission >= 1.0 && !absorbs && !base_textured && mat.base_colour != [1.0; 3] {
        extra.transmission_colour = Some(mat.base_colour);
    }
    if let Some(v) = x("KHR_materials_ior") {
        mat.ior = num(v, "ior", 1.5);
    }
    if let Some(v) = x("KHR_materials_clearcoat") {
        mat.clearcoat = num(v, "clearcoatFactor", 0.0);
        mat.clearcoat_roughness = num(v, "clearcoatRoughnessFactor", 0.0);
        extra.coat_ior = Some(1.5);
    }
    if let Some(v) = x("KHR_materials_emissive_strength") {
        mat.emissive_strength = num(v, "emissiveStrength", 1.0);
    }
    if let Some(v) = x("KHR_materials_specular") {
        mat.specular = num(v, "specularFactor", 1.0);
        extra.specular_colour = floats::<3>(v, "specularColorFactor")?;
    }
    if let Some(v) = x("KHR_materials_sheen") {
        let c = floats::<3>(v, "sheenColorFactor")?.unwrap_or([0.0; 3]);
        extra.sheen = Some((c, num(v, "sheenRoughnessFactor", 0.0)));
    }
    if let Some(v) = x("KHR_materials_iridescence") {
        let max = num(v, "iridescenceThicknessMaximum", 400.0);
        let min = num(v, "iridescenceThicknessMinimum", 100.0);
        let nm = if v.get("iridescenceThicknessTexture").is_some() { 0.5 * (min + max) } else { max };
        extra.thin_film = Some([num(v, "iridescenceFactor", 0.0), num(v, "iridescenceIor", 1.3), nm / 1000.0]);
    }
    if let Some(v) = x("KHR_materials_dispersion") {
        let d = num(v, "dispersion", 0.0);
        if d > 0.0 {
            extra.abbe = Some(20.0 / d);
        }
    }
    if let Some(v) = x("KHR_materials_anisotropy") {
        extra.anisotropy = Some(num(v, "anisotropyStrength", 0.0));
    }
    let base = if matches!(alpha_mode, "BLEND" | "MASK") { BASE_ALPHA } else { BASE };
    let wants: Vec<Want> = [
        want(pbr, "baseColorTexture", TextureRole::BaseColour, "srgb", base),
        want(pbr, "metallicRoughnessTexture", TextureRole::OcclusionRoughnessMetalness, "linear", METAL_ROUGH),
        want(Some(m), "normalTexture", TextureRole::Normal, "linear", NORMAL),
        want(Some(m), "emissiveTexture", TextureRole::Emission, "srgb", EMISSION),
        want(Some(m), "occlusionTexture", TextureRole::Other, "linear", NONE_INPUTS),
        want(x("KHR_materials_clearcoat"), "clearcoatTexture", TextureRole::Other, "linear", COAT),
        want(x("KHR_materials_clearcoat"), "clearcoatRoughnessTexture", TextureRole::Roughness, "linear", COAT_ROUGH),
        want(x("KHR_materials_clearcoat"), "clearcoatNormalTexture", TextureRole::Normal, "linear", NONE_INPUTS),
        want(x("KHR_materials_transmission"), "transmissionTexture", TextureRole::Other, "linear", NONE_INPUTS),
        want(x("KHR_materials_specular"), "specularTexture", TextureRole::Other, "linear", SPECULAR),
        want(x("KHR_materials_specular"), "specularColorTexture", TextureRole::Other, "srgb", NONE_INPUTS),
        want(x("KHR_materials_sheen"), "sheenColorTexture", TextureRole::Other, "srgb", SHEEN),
        want(x("KHR_materials_sheen"), "sheenRoughnessTexture", TextureRole::Other, "linear", SHEEN_ROUGH),
        want(x("KHR_materials_volume"), "thicknessTexture", TextureRole::Other, "linear", NONE_INPUTS),
        want(x("KHR_materials_iridescence"), "iridescenceTexture", TextureRole::Other, "linear", NONE_INPUTS),
        want(x("KHR_materials_iridescence"), "iridescenceThicknessTexture", TextureRole::Other, "linear", NONE_INPUTS),
        want(x("KHR_materials_anisotropy"), "anisotropyTexture", TextureRole::Other, "linear", NONE_INPUTS),
    ]
    .into_iter()
    .flatten()
    .collect();
    let mut unused = Vec::new();
    for w in wants {
        let Some((index, slot)) = texture_slot(r, siblings, w.info, w.role, w.space, tex, scene)? else { continue };
        if !mat.textures.contains(&index) {
            mat.textures.push(index);
        }
        if w.inputs.is_empty() && w.what != "occlusionTexture" {
            unused.push(w.what);
        }
        for &(input, channel, colour_space) in w.inputs {
            let mut s = TextureSlot { channel, colour_space, multiply: input != MaterialInput::Normal, ..slot.clone() };
            if input == MaterialInput::Normal {
                s.strength = w.strength;
            }
            extra.slots.push(RawSlot { input, texture: index, slot: s });
        }
    }
    if !unused.is_empty() {
        scene.warnings.push(format!("{}: {} kept with the material but drive no input yet", mat.name, unused.join(", ")));
    }
    let native = m.get("extras").and_then(|e| e.get("formshot")).filter(|f| f.get("format").and_then(Value::as_str) == Some("formshot.material"));
    if let Some(material) = native.and_then(|f| f.get("material")).filter(|v| v.is_object()) {
        let mut textures = Vec::new();
        for (k, t) in native.and_then(|f| f.get("textures")).and_then(Value::as_object).into_iter().flatten() {
            let (Ok(key), Some(image)) = (k.parse::<u64>(), t.get("image").and_then(Value::as_u64)) else { continue };
            let Some(uri) = image_uri(r, siblings, image as usize, tex, scene)? else { continue };
            scene.textures.push(RawTexture { uri, role: TextureRole::Other, uv_set: 0, colour_space: "srgb" });
            let ti = scene.textures.len() - 1;
            mat.textures.push(ti);
            textures.push((key, ti, t.get("ref").cloned().unwrap_or(Value::Null).to_string()));
        }
        extra.native = Some(RawNative { material: material.to_string(), textures });
    }
    scene.materials.push(mat);
    let i = scene.materials.len() - 1;
    *scene.extra_mut(i) = extra;
    Ok(())
}
