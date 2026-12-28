use crate::error::{malformed, IoError, Result};
use crate::paths::Siblings;
use crate::raw::{RawMaterial, RawMesh, RawNode, RawScene, RawSlot, RawTexture};
use crate::triangulate::triangulate;
use crate::watch::{Stage, Watch};
use fsh_core::{Vec2, Vec3, Vec4};
use fsh_scene::fsh_materials::Wrap;
use fsh_scene::{Channel, MaterialInput, TextureRole, TextureSlot, UvTransform};
use std::collections::HashMap;

const NONE: u32 = u32::MAX;

struct Part {
    name: String,
    material: Option<String>,
    corners: Vec<[u32; 3]>,
}

/// Roughness from a Phong exponent: alpha = sqrt(2 / (Ns + 2)) (Beckmann match), roughness = sqrt(alpha).
pub fn roughness_from_phong(ns: f32) -> f32 {
    let ns = if ns.is_finite() { ns.max(0.0) } else { 0.0 };
    (2.0 / (ns + 2.0)).sqrt().sqrt().clamp(0.0, 1.0)
}

fn takes_a_name(key: &str) -> bool {
    let key = key.to_ascii_lowercase();
    key.starts_with("map_") || matches!(key.as_str(), "usemtl" | "newmtl" | "mtllib" | "o" | "g" | "bump" | "disp" | "decal" | "norm" | "refl")
}

fn logical_lines(text: &str) -> Vec<String> {
    let mut out = Vec::new();
    let mut cur = String::new();
    for line in text.lines() {
        let head = if cur.is_empty() { line } else { cur.as_str() };
        let named = head.split_whitespace().next().is_some_and(takes_a_name);
        let line = if line.trim_start().starts_with('#') {
            ""
        } else if named {
            line
        } else {
            line.split('#').next().unwrap_or("")
        };
        if let Some(stripped) = line.trim_end().strip_suffix('\\') {
            cur.push_str(stripped);
            cur.push(' ');
            continue;
        }
        cur.push_str(line);
        out.push(std::mem::take(&mut cur));
    }
    if !cur.is_empty() {
        out.push(cur);
    }
    out
}

fn nums<const N: usize>(toks: &[&str], what: &str, line: usize) -> Result<[f32; N]> {
    let mut o = [0.0f32; N];
    for (i, slot) in o.iter_mut().enumerate() {
        let t = toks.get(i).ok_or_else(|| IoError::Malformed(format!("line {line}: {what} needs {N} numbers")))?;
        *slot = t
            .parse::<f32>()
            .map_err(|_| IoError::Malformed(format!("line {line}: {t:?} is not a number")))?;
    }
    Ok(o)
}

fn resolve_index(tok: &str, count: usize, line: usize) -> Result<u32> {
    if tok.is_empty() {
        return Ok(NONE);
    }
    let v: i64 = tok.parse().map_err(|_| IoError::Malformed(format!("line {line}: bad index {tok:?}")))?;
    let i = if v > 0 { v - 1 } else if v < 0 { count as i64 + v } else { -1 };
    if i < 0 || i >= count as i64 {
        return Err(IoError::InvalidData(format!("line {line}: index {v} is out of range ({count} defined)")));
    }
    Ok(i as u32)
}

/// Reads Wavefront OBJ with its MTL libraries into a raw scene.
pub fn read_obj(bytes: &[u8], name: &str, siblings: &Siblings, watch: &Watch) -> Result<RawScene> {
    watch.step(Stage::Reading, 0.0)?;
    let text = String::from_utf8_lossy(bytes);
    let lines = logical_lines(&text);
    let mut scene = RawScene::named(name);
    let mut pos: Vec<Vec3> = Vec::new();
    let mut col: Vec<Vec3> = Vec::new();
    let mut any_colour = false;
    let mut tex: Vec<Vec2> = Vec::new();
    let mut nor: Vec<Vec3> = Vec::new();
    let mut parts: Vec<Part> = vec![Part { name: "default".into(), material: None, corners: Vec::new() }];
    let mut materials: HashMap<String, usize> = HashMap::new();
    let total = lines.len().max(1);
    for (ln, raw) in lines.iter().enumerate() {
        if ln % 65536 == 0 {
            watch.step(Stage::Reading, ln as f32 / total as f32)?;
        }
        let line = ln + 1;
        let toks: Vec<&str> = raw.split_whitespace().collect();
        let Some((&kw, rest)) = toks.split_first() else { continue };
        match kw {
            "v" => {
                let p = nums::<3>(rest, "v", line)?;
                pos.push(Vec3::from(p));
                if rest.len() >= 6 {
                    let c = nums::<3>(&rest[3..], "v colour", line)?;
                    col.resize(pos.len() - 1, Vec3::ONE);
                    col.push(Vec3::from(c));
                    any_colour = true;
                }
            }
            "vt" => {
                let u = nums::<1>(rest, "vt", line)?[0];
                let v = rest.get(1).and_then(|t| t.parse::<f32>().ok()).unwrap_or(0.0);
                tex.push(Vec2::new(u, v));
            }
            "vn" => nor.push(Vec3::from(nums::<3>(rest, "vn", line)?)),
            "f" | "fo" => {
                if rest.len() < 3 {
                    scene.warnings.push(format!("line {line}: a face with fewer than 3 corners was skipped"));
                    continue;
                }
                let mut poly = Vec::with_capacity(rest.len());
                for t in rest {
                    let mut it = t.split('/');
                    let v = resolve_index(it.next().unwrap_or(""), pos.len(), line)?;
                    if v == NONE {
                        return malformed(format!("line {line}: a face corner has no vertex index"));
                    }
                    let vt = resolve_index(it.next().unwrap_or(""), tex.len(), line)?;
                    let vn = resolve_index(it.next().unwrap_or(""), nor.len(), line)?;
                    poly.push([v, vt, vn]);
                }
                let part = parts.last_mut().expect("parts is never empty");
                if poly.len() == 3 {
                    part.corners.extend_from_slice(&poly);
                } else {
                    let pts: Vec<Vec3> = poly.iter().map(|c| pos[c[0] as usize]).collect();
                    for t in triangulate(&pts) {
                        part.corners.extend_from_slice(&[poly[t[0]], poly[t[1]], poly[t[2]]]);
                    }
                }
            }
            "g" | "o" => {
                let n = rest.join(" ");
                let n = if n.is_empty() { "default".to_string() } else { n };
                let mat = parts.last().and_then(|p| p.material.clone());
                start_part(&mut parts, n, mat);
            }
            "usemtl" => {
                let m = rest.join(" ");
                let n = parts.last().map(|p| p.name.clone()).unwrap_or_default();
                start_part(&mut parts, n, Some(m));
            }
            "mtllib" => {
                let whole = rest.join(" ");
                let candidates: Vec<String> = if siblings.resolve(&whole).is_ok() {
                    vec![whole]
                } else {
                    rest.iter().map(|s| s.to_string()).collect()
                };
                for lib in candidates {
                    match siblings.read(&lib) {
                        Ok(b) => read_mtl(&b, siblings, &mut scene, &mut materials),
                        Err(e) => scene.warnings.push(format!("material library {lib}: {e}")),
                    }
                }
            }
            _ => {}
        }
    }
    if any_colour {
        col.resize(pos.len(), Vec3::ONE);
    }
    scene.nodes.push(RawNode::new(name, None, Vec::new()));
    let mut groups: Vec<&str> = Vec::new();
    for p in parts.iter().filter(|p| !p.corners.is_empty()) {
        if !groups.contains(&p.name.as_str()) {
            groups.push(&p.name);
        }
    }
    let nested = groups.len() > 1;
    let multi: Vec<bool> = groups.iter().map(|g| parts.iter().filter(|p| !p.corners.is_empty() && p.name == *g).count() > 1).collect();
    let group_node: Vec<usize> = if nested {
        groups
            .iter()
            .map(|g| {
                scene.nodes.push(RawNode::new(*g, Some(0), Vec::new()));
                scene.nodes.len() - 1
            })
            .collect()
    } else {
        vec![0]
    };
    let names: Vec<String> = groups.iter().map(|g| g.to_string()).collect();
    for (pi, part) in parts.into_iter().enumerate() {
        if part.corners.is_empty() {
            continue;
        }
        let gi = names.iter().position(|g| *g == part.name).unwrap_or(0);
        let node = group_node[gi.min(group_node.len() - 1)];
        let mesh_name = match (&part.material, multi[gi]) {
            (Some(m), true) => m.clone(),
            _ => part.name.clone(),
        };
        if pi % 64 == 0 {
            watch.step(Stage::Reading, 1.0)?;
        }
        let has_uv = part.corners.iter().all(|c| c[1] != NONE);
        let has_n = part.corners.iter().all(|c| c[2] != NONE);
        if !has_uv && part.corners.iter().any(|c| c[1] != NONE) {
            scene.warnings.push(format!("{}: some corners lack texture coordinates; UVs dropped", part.name));
        }
        let mut map: HashMap<[u32; 3], u32> = HashMap::new();
        let mut m = RawMesh { name: mesh_name, ..Default::default() };
        let mut uv = Vec::new();
        for (ci, c) in part.corners.iter().enumerate() {
            watch.poll(ci)?;
            let key = [c[0], if has_uv { c[1] } else { NONE }, if has_n { c[2] } else { NONE }];
            let next = m.positions.len() as u32;
            let id = *map.entry(key).or_insert_with(|| {
                m.positions.push(pos[key[0] as usize]);
                if has_uv {
                    uv.push(tex[key[1] as usize]);
                }
                if has_n {
                    m.normals.push(nor[key[2] as usize]);
                }
                if any_colour {
                    let c = col[key[0] as usize];
                    m.colours.push(Vec4::new(c.x, c.y, c.z, 1.0));
                }
                next
            });
            m.indices.push(id);
        }
        if has_uv {
            m.uvs.push(uv);
        }
        if let Some(mn) = &part.material {
            let slot = match materials.get(mn) {
                Some(&s) => s,
                None => {
                    scene.warnings.push(format!("material {mn} is not defined in any library; a default was used"));
                    scene.materials.push(RawMaterial { name: mn.clone(), ..Default::default() });
                    materials.insert(mn.clone(), scene.materials.len() - 1);
                    scene.materials.len() - 1
                }
            };
            m.material = Some(slot);
        }
        scene.meshes.push(m);
        let mi = scene.meshes.len() - 1;
        scene.nodes[node].meshes.push(mi);
    }
    watch.step(Stage::Reading, 1.0)?;
    Ok(scene)
}

fn start_part(parts: &mut Vec<Part>, name: String, material: Option<String>) {
    let last = parts.last_mut().expect("parts is never empty");
    if last.corners.is_empty() {
        last.name = name;
        last.material = material;
    } else {
        parts.push(Part { name, material, corners: Vec::new() });
    }
}

fn read_mtl(bytes: &[u8], siblings: &Siblings, scene: &mut RawScene, index: &mut HashMap<String, usize>) {
    let text = String::from_utf8_lossy(bytes);
    let mut cur: Option<usize> = None;
    let mut have_d = false;
    let mut have_pr = false;
    for (ln, raw) in logical_lines(&text).iter().enumerate() {
        let toks: Vec<&str> = raw.split_whitespace().collect();
        let Some((&kw, rest)) = toks.split_first() else { continue };
        if kw == "newmtl" {
            let n = rest.join(" ");
            scene.materials.push(RawMaterial { name: n.clone(), roughness: 1.0, ..Default::default() });
            cur = Some(scene.materials.len() - 1);
            index.insert(n, scene.materials.len() - 1);
            have_d = false;
            have_pr = false;
            continue;
        }
        let Some(ci) = cur else { continue };
        let f1 = || rest.first().and_then(|t| t.parse::<f32>().ok()).filter(|v| v.is_finite());
        let f3 = || nums::<3>(rest, kw, ln + 1).ok().filter(|v| v.iter().all(|x| x.is_finite()));
        let mut texture: Option<(TextureRole, &'static str, MaterialInput)> = None;
        let m = &mut scene.materials[ci];
        match kw {
            "Kd" => {
                if let Some(c) = f3() {
                    m.base_colour = c;
                }
            }
            "Ks" => {
                if let Some(c) = f3() {
                    m.specular = c[0].max(c[1]).max(c[2]).clamp(0.0, 1.0);
                }
            }
            "Ke" => {
                if let Some(c) = f3() {
                    m.emissive = c;
                }
            }
            "Ns" => {
                if let (Some(v), false) = (f1(), have_pr) {
                    m.roughness = roughness_from_phong(v);
                }
            }
            "Pr" => {
                if let Some(v) = f1() {
                    m.roughness = v.clamp(0.0, 1.0);
                    have_pr = true;
                }
            }
            "Pm" => {
                if let Some(v) = f1() {
                    m.metallic = v.clamp(0.0, 1.0);
                }
            }
            "Pc" => {
                if let Some(v) = f1() {
                    m.clearcoat = v.clamp(0.0, 1.0);
                }
            }
            "Pcr" => {
                if let Some(v) = f1() {
                    m.clearcoat_roughness = v.clamp(0.0, 1.0);
                }
            }
            "Ni" => {
                if let Some(v) = f1() {
                    m.ior = v;
                }
            }
            "d" => {
                if let Some(v) = f1() {
                    m.opacity = v.clamp(0.0, 1.0);
                    have_d = true;
                }
            }
            "Tr" => {
                if let (Some(v), false) = (f1(), have_d) {
                    m.opacity = (1.0 - v).clamp(0.0, 1.0);
                }
            }
            "map_Kd" => texture = Some((TextureRole::BaseColour, "srgb", MaterialInput::BaseColor)),
            "map_Ks" => texture = Some((TextureRole::Other, "srgb", MaterialInput::SpecularWeight)),
            "map_Pr" => texture = Some((TextureRole::Roughness, "linear", MaterialInput::SpecularRoughness)),
            "map_Ns" => texture = Some((TextureRole::Roughness, "linear", MaterialInput::SpecularRoughness)),
            "map_Pm" => texture = Some((TextureRole::Metalness, "linear", MaterialInput::BaseMetalness)),
            "map_Bump" | "map_bump" | "bump" => texture = Some((TextureRole::Bump, "linear", MaterialInput::Bump)),
            "norm" | "map_Kn" => texture = Some((TextureRole::Normal, "linear", MaterialInput::Normal)),
            "map_d" => texture = Some((TextureRole::Opacity, "linear", MaterialInput::GeometryOpacity)),
            "map_Ke" => texture = Some((TextureRole::Emission, "srgb", MaterialInput::EmissionColor)),
            "disp" => texture = Some((TextureRole::Other, "linear", MaterialInput::Displacement)),
            _ => {}
        }
        if let Some((role, space, input)) = texture {
            let o = map_options(rest);
            if o.file.is_empty() {
                continue;
            }
            let file = o.file.as_str();
            let uri = match siblings.resolve(file) {
                Ok(p) => p.to_string_lossy().into_owned(),
                Err(IoError::OutsideFolder(_)) => {
                    scene.warnings.push(format!("texture file {file} lies outside the model's folder and was not read"));
                    file.to_string()
                }
                Err(_) => {
                    scene.warnings.push(format!("texture file {file} was not found beside the model"));
                    file.to_string()
                }
            };
            let channel = match (o.channel, input) {
                (Some(c), _) => c,
                (None, MaterialInput::GeometryOpacity) if has_alpha(&uri) => Channel::A,
                (None, MaterialInput::GeometryOpacity) => Channel::Luminance,
                _ => Channel::Rgb,
            };
            let mut slot = TextureSlot {
                transform: UvTransform { offset: o.offset, scale: o.scale, ..UvTransform::default() },
                wrap: if o.clamp { Wrap::Clamp } else { Wrap::Repeat },
                channel,
                invert: kw == "map_Ns",
                ..TextureSlot::for_input(input, fsh_core::TextureKey::NONE)
            };
            if input == MaterialInput::Bump {
                slot.strength *= o.bump;
            }
            if input == MaterialInput::EmissionColor && scene.materials[ci].emissive.iter().all(|v| *v <= 0.0) {
                scene.materials[ci].emissive = [1.0; 3];
            }
            scene.textures.push(RawTexture { uri, role, uv_set: 0, colour_space: space });
            let t = scene.textures.len() - 1;
            scene.materials[ci].textures.push(t);
            let x = scene.extra_mut(ci);
            x.slots.retain(|s| s.input != input);
            x.slots.push(RawSlot { input, texture: t, slot });
        }
    }
}

struct MapOptions {
    file: String,
    offset: [f32; 2],
    scale: [f32; 2],
    clamp: bool,
    bump: f32,
    channel: Option<Channel>,
}

/// Reads the options before a map's file name (`-o u v w`, `-s u v w`, `-clamp on`, `-bm m`, `-imfchan c`; others
/// are skipped with their arguments); the rest of the line is the file name, spaces included.
fn map_options(toks: &[&str]) -> MapOptions {
    let mut o = MapOptions { file: String::new(), offset: [0.0; 2], scale: [1.0; 2], clamp: false, bump: 1.0, channel: None };
    let num = |t: Option<&&str>| t.and_then(|t| t.parse::<f32>().ok()).filter(|v| v.is_finite());
    let mut i = 0;
    while i < toks.len() {
        let t = toks[i];
        if !t.starts_with('-') || num(Some(&t)).is_some() {
            break;
        }
        i += 1;
        match t {
            "-o" | "-s" | "-t" => {
                let mut v = Vec::new();
                while v.len() < 3 && i + 1 < toks.len() {
                    match num(toks.get(i)) {
                        Some(x) => v.push(x),
                        None => break,
                    }
                    i += 1;
                }
                let d = if t == "-s" { 1.0 } else { 0.0 };
                let pair = [v.first().copied().unwrap_or(d), v.get(1).copied().unwrap_or(d)];
                match t {
                    "-o" => o.offset = pair,
                    "-s" => o.scale = pair,
                    _ => {}
                }
            }
            "-mm" => i += 2,
            "-clamp" => {
                o.clamp = toks.get(i).is_some_and(|v| v.eq_ignore_ascii_case("on"));
                i += 1;
            }
            "-bm" => {
                o.bump = num(toks.get(i)).unwrap_or(1.0);
                i += 1;
            }
            "-imfchan" => {
                o.channel = match toks.get(i).copied() {
                    Some("r") => Some(Channel::R),
                    Some("g") => Some(Channel::G),
                    Some("b") => Some(Channel::B),
                    Some("m") | Some("l") | Some("z") => Some(Channel::Luminance),
                    _ => None,
                };
                i += 1;
            }
            _ => i += 1,
        }
    }
    o.file = toks[i.min(toks.len())..].join(" ");
    o
}

/// True when the bytes start a PNG whose colour type carries alpha (grey-alpha or RGBA).
pub(crate) fn png_has_alpha(head: &[u8]) -> bool {
    head.len() >= 26 && head.starts_with(&[0x89, b'P', b'N', b'G']) && matches!(head[25], 4 | 6)
}

/// True when the file at `path` is a PNG with alpha.
pub(crate) fn has_alpha(path: &str) -> bool {
    use std::io::Read;
    let mut head = [0u8; 26];
    std::fs::File::open(path).and_then(|mut f| f.read_exact(&mut head)).is_ok() && png_has_alpha(&head)
}
