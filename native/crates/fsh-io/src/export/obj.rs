//! Wavefront OBJ with its MTL library and the pictures the MTL names (0.12.0).

use super::{ExportAlpha, ExportImage, ExportMap, ExportMaterial, ExportScene, ExportWrap};
use crate::error::{IoError, Result};
use std::collections::{BTreeSet, HashMap, HashSet};
use std::fmt::Write as _;

/// OBJ writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ObjOptions {
    /// File name of the MTL library the OBJ names (`mtllib`); empty leaves the library out.
    pub mtl_name: String,
}

/// The files an OBJ export writes side by side.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ObjFiles {
    /// The OBJ text.
    pub obj: Vec<u8>,
    /// The MTL text; empty when no library is written.
    pub mtl: Vec<u8>,
    /// Pictures the MTL names, as (file name, bytes).
    pub images: Vec<(String, Vec<u8>)>,
}

/// One drawn node's geometry in world space.
pub(super) struct WorldPart {
    pub name: String,
    pub positions: Vec<[f32; 3]>,
    pub normals: Vec<[f32; 3]>,
    pub uvs: Vec<[f32; 2]>,
    pub colours: Vec<[f32; 4]>,
    pub indices: Vec<u32>,
    pub material: Option<usize>,
}

fn cross(a: [f64; 3], b: [f64; 3]) -> [f64; 3] {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

fn dot(a: [f64; 3], b: [f64; 3]) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

/// Every visible node that draws triangles, in node order, with positions in world space, normals by the inverse
/// transpose (renormalised) and the winding flipped when the world matrix mirrors.
pub(super) fn world_parts(scene: &ExportScene) -> Result<Vec<WorldPart>> {
    let mut shown = vec![true; scene.nodes.len()];
    let mut parts = Vec::new();
    for (ni, node) in scene.nodes.iter().enumerate() {
        let parent_shown = node.parent.is_none_or(|p| p >= ni || shown[p]);
        shown[ni] = node.visible && parent_shown;
        if !shown[ni] {
            continue;
        }
        let Some(mesh) = node.mesh.and_then(|m| scene.meshes.get(m)) else { continue };
        let tris: Vec<[u32; 3]> = mesh
            .indices
            .as_chunks::<3>()
            .0
            .iter()
            .filter(|t| t.iter().all(|&i| (i as usize) < mesh.positions.len()))
            .copied()
            .collect();
        if tris.is_empty() {
            continue;
        }
        if node.world.iter().any(|v| !v.is_finite()) {
            return Err(IoError::InvalidData(format!("the transform of {:?} holds a value that is not a number", node.name)));
        }
        if mesh.positions.iter().any(|p| p.iter().any(|v| !v.is_finite())) {
            return Err(IoError::InvalidData(format!("the mesh of {:?} holds a position that is not a number", node.name)));
        }
        let m: Vec<f64> = node.world.iter().map(|&v| v as f64).collect();
        let (c0, c1, c2) = ([m[0], m[1], m[2]], [m[4], m[5], m[6]], [m[8], m[9], m[10]]);
        let det = dot(c0, cross(c1, c2));
        if !det.is_finite() || det.abs() < 1e-30 {
            continue;
        }
        let rows = [cross(c1, c2), cross(c2, c0), cross(c0, c1)].map(|r| [r[0] / det, r[1] / det, r[2] / det]);
        let positions: Vec<[f32; 3]> = mesh
            .positions
            .iter()
            .map(|p| {
                let (x, y, z) = (p[0] as f64, p[1] as f64, p[2] as f64);
                [0, 1, 2].map(|k| (m[k] * x + m[4 + k] * y + m[8 + k] * z + m[12 + k]) as f32)
            })
            .collect();
        let normals: Vec<[f32; 3]> = if mesh.normals.len() == mesh.positions.len() {
            mesh.normals
                .iter()
                .map(|n| {
                    let (x, y, z) = (n[0] as f64, n[1] as f64, n[2] as f64);
                    let v = [0, 1, 2].map(|k| x * rows[0][k] + y * rows[1][k] + z * rows[2][k]);
                    let len = dot(v, v).sqrt();
                    if len.is_finite() && len > 0.0 {
                        [(v[0] / len) as f32, (v[1] / len) as f32, (v[2] / len) as f32]
                    } else {
                        [0.0, 0.0, 1.0]
                    }
                })
                .collect()
        } else {
            Vec::new()
        };
        let flip = det < 0.0;
        let indices: Vec<u32> = tris.iter().flat_map(|t| if flip { [t[0], t[2], t[1]] } else { *t }).collect();
        let uvs = mesh.uvs.first().filter(|u| u.len() == mesh.positions.len()).cloned().unwrap_or_default();
        let colours = if mesh.colours.len() == mesh.positions.len() { mesh.colours.clone() } else { Vec::new() };
        parts.push(WorldPart {
            name: node.name.clone(),
            positions,
            normals,
            uvs,
            colours,
            indices,
            material: node.material.filter(|&m| m < scene.materials.len()),
        });
    }
    if parts.is_empty() {
        return Err(IoError::InvalidData("the scene has no visible mesh with triangles to export".into()));
    }
    Ok(parts)
}

/// A single-line, space-free token for names inside text formats.
pub(super) fn token(name: &str, fallback: &str) -> String {
    let t: String = name.chars().map(|c| if c.is_whitespace() || c.is_control() || c == '#' { '_' } else { c }).collect();
    let t = t.trim_matches('_').to_string();
    if t.is_empty() {
        fallback.to_string()
    } else {
        t
    }
}

/// One line of free text (comments, headers) without line breaks.
pub(super) fn line(text: &str) -> String {
    text.chars().map(|c| if c.is_control() { ' ' } else { c }).collect::<String>().trim().to_string()
}

fn unique(base: String, used: &mut HashSet<String>) -> String {
    let mut name = base.clone();
    let mut n = 0;
    while !used.insert(name.clone()) {
        n += 1;
        name = format!("{base}.{n:03}");
    }
    name
}

fn flat(v: f32) -> f32 {
    v + 0.0
}

fn file_token(name: &str, fallback: &str) -> String {
    let base = name.rsplit(['/', '\\']).next().unwrap_or("");
    let t: String = base.chars().map(|c| if c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_') { c } else { '_' }).collect();
    let t = t.trim_start_matches('.').to_string();
    if t.is_empty() {
        fallback.to_string()
    } else {
        t
    }
}

struct Pictures<'a> {
    scene: &'a ExportScene,
    names: HashMap<usize, String>,
    used: HashSet<String>,
    files: Vec<(String, Vec<u8>)>,
}

impl<'a> Pictures<'a> {
    fn name_of(&mut self, index: usize) -> Option<String> {
        if let Some(n) = self.names.get(&index) {
            return Some(n.clone());
        }
        let img: &ExportImage = self.scene.images.get(index)?;
        if img.bytes.is_empty() {
            return None;
        }
        let ext = if img.mime.contains("jpeg") { "jpg" } else { "png" };
        let mut name = file_token(&img.name, &format!("image{index}.{ext}"));
        if !name.contains('.') {
            name = format!("{name}.{ext}");
        }
        let (stem, ext) = match name.rsplit_once('.') {
            Some((s, e)) => (s.to_string(), e.to_string()),
            None => (name.clone(), ext.to_string()),
        };
        let mut candidate = name.clone();
        let mut n = 0;
        while !self.used.insert(candidate.to_lowercase()) {
            n += 1;
            candidate = format!("{stem}_{n}.{ext}");
        }
        self.files.push((candidate.clone(), img.bytes.clone()));
        self.names.insert(index, candidate.clone());
        Some(candidate)
    }

    fn statement(&mut self, keyword: &str, channel: Option<char>, map: &ExportMap) -> Option<String> {
        let file = self.name_of(map.image)?;
        let mut s = String::from(keyword);
        if map.rotation == 0.0 && !map.untransformed() {
            let t = crate::gltf_texture_transform(map.offset, map.rotation, map.scale);
            if t.offset != [0.0; 2] {
                write!(s, " -o {} {} 0", flat(t.offset[0]), flat(t.offset[1])).ok();
            }
            if t.scale != [1.0; 2] {
                write!(s, " -s {} {} 1", flat(t.scale[0]), flat(t.scale[1])).ok();
            }
        }
        if map.wrap_s == ExportWrap::Clamp || map.wrap_t == ExportWrap::Clamp {
            s.push_str(" -clamp on");
        }
        if let Some(c) = channel {
            write!(s, " -imfchan {c}").ok();
        }
        write!(s, " {file}").ok();
        Some(s)
    }
}

fn phong_exponent(roughness: f32) -> f32 {
    let r = roughness.clamp(0.0, 1.0) as f64;
    if r < 0.05 {
        return 1000.0;
    }
    (2.0 / r.powi(4) - 2.0).clamp(0.0, 1000.0) as f32
}

fn material_text(out: &mut String, name: &str, m: &ExportMaterial, pics: &mut Pictures) {
    let rgb = |c: [f32; 3]| format!("{} {} {}", flat(c[0]), flat(c[1]), flat(c[2]));
    writeln!(out, "newmtl {name}").ok();
    writeln!(out, "illum 2").ok();
    writeln!(out, "Kd {}", rgb([m.base_colour[0], m.base_colour[1], m.base_colour[2]])).ok();
    let ks = [0, 1, 2].map(|k| m.specular_colour[k] * m.specular);
    writeln!(out, "Ks {}", rgb(ks)).ok();
    writeln!(out, "Ns {}", flat(phong_exponent(m.roughness))).ok();
    let opacity = if m.alpha == ExportAlpha::Opaque { 1.0 } else { m.base_colour[3].clamp(0.0, 1.0) };
    writeln!(out, "d {}", flat(opacity)).ok();
    writeln!(out, "Ni {}", flat(m.ior)).ok();
    let ke = [0, 1, 2].map(|k| m.emissive[k] * m.emissive_strength);
    writeln!(out, "Ke {}", rgb(ke)).ok();
    writeln!(out, "Pr {}", flat(m.roughness.clamp(0.0, 1.0))).ok();
    writeln!(out, "Pm {}", flat(m.metallic.clamp(0.0, 1.0))).ok();
    let sheen = m.sheen_colour.iter().copied().fold(0.0f32, f32::max);
    if sheen > 0.0 {
        writeln!(out, "Ps {}", flat(sheen.min(1.0))).ok();
    }
    if m.clearcoat > 0.0 {
        writeln!(out, "Pc {}", flat(m.clearcoat.clamp(0.0, 1.0))).ok();
        writeln!(out, "Pcr {}", flat(m.clearcoat_roughness.clamp(0.0, 1.0))).ok();
    }
    if m.anisotropy != 0.0 {
        writeln!(out, "aniso {}", flat(m.anisotropy)).ok();
        writeln!(out, "anisor {}", flat((m.anisotropy_rotation / std::f32::consts::TAU).rem_euclid(1.0))).ok();
    }
    let mut maps: Vec<Option<String>> = Vec::new();
    maps.push(m.base_colour_map.as_ref().and_then(|t| pics.statement("map_Kd", None, t)));
    if m.alpha != ExportAlpha::Opaque {
        let alpha_picture = m.base_colour_map.as_ref().is_some_and(|t| {
            pics.scene.images.get(t.image).is_some_and(|i| i.mime.contains("png") && crate::obj::png_has_alpha(&i.bytes))
        });
        if alpha_picture {
            maps.push(m.base_colour_map.as_ref().and_then(|t| pics.statement("map_d", None, t)));
        }
    }
    maps.push(m.emissive_map.as_ref().and_then(|t| pics.statement("map_Ke", None, t)));
    maps.push(m.normal_map.as_ref().and_then(|t| pics.statement("norm", None, t)));
    maps.push(m.metallic_roughness_map.as_ref().and_then(|t| pics.statement("map_Pr", Some('g'), t)));
    maps.push(m.metallic_roughness_map.as_ref().and_then(|t| pics.statement("map_Pm", Some('b'), t)));
    for s in maps.into_iter().flatten() {
        writeln!(out, "{s}").ok();
    }
    out.push('\n');
}

/// Writes the scene as OBJ and MTL.
pub fn write_obj(scene: &ExportScene, opts: &ObjOptions) -> Result<ObjFiles> {
    let parts = world_parts(scene)?;
    let mtl_name = line(&opts.mtl_name);
    let with_mtl = !mtl_name.is_empty();

    let mut mat_names: HashMap<Option<usize>, String> = HashMap::new();
    let mut used_mats = HashSet::new();
    if with_mtl {
        let wanted: BTreeSet<usize> = parts.iter().filter_map(|p| p.material).collect();
        for &mi in &wanted {
            let n = unique(token(&scene.materials[mi].name, "Material"), &mut used_mats);
            mat_names.insert(Some(mi), n);
        }
        if parts.iter().any(|p| p.material.is_none()) {
            let n = unique("Default".into(), &mut used_mats);
            mat_names.insert(None, n);
        }
    }

    let mut obj = String::new();
    writeln!(obj, "# {}", if scene.generator.trim().is_empty() { "FormShot".to_string() } else { line(&scene.generator) }).ok();
    if !line(&scene.name).is_empty() {
        writeln!(obj, "# scene {}", line(&scene.name)).ok();
    }
    if !line(&scene.copyright).is_empty() {
        writeln!(obj, "# {}", line(&scene.copyright)).ok();
    }
    if with_mtl {
        writeln!(obj, "mtllib {mtl_name}").ok();
    }
    let (mut vbase, mut tbase, mut nbase) = (1usize, 1usize, 1usize);
    let mut used_objects = HashSet::new();
    for part in &parts {
        let name = unique(token(&part.name, "Object"), &mut used_objects);
        writeln!(obj, "o {name}").ok();
        let has_c = !part.colours.is_empty();
        for (i, p) in part.positions.iter().enumerate() {
            if has_c {
                let c = part.colours[i];
                writeln!(obj, "v {} {} {} {} {} {}", flat(p[0]), flat(p[1]), flat(p[2]), flat(c[0]), flat(c[1]), flat(c[2])).ok();
            } else {
                writeln!(obj, "v {} {} {}", flat(p[0]), flat(p[1]), flat(p[2])).ok();
            }
        }
        for t in &part.uvs {
            writeln!(obj, "vt {} {}", flat(t[0]), flat(t[1])).ok();
        }
        for n in &part.normals {
            writeln!(obj, "vn {} {} {}", flat(n[0]), flat(n[1]), flat(n[2])).ok();
        }
        if with_mtl {
            if let Some(m) = mat_names.get(&part.material) {
                writeln!(obj, "usemtl {m}").ok();
            }
        }
        let (has_t, has_n) = (!part.uvs.is_empty(), !part.normals.is_empty());
        for tri in part.indices.as_chunks::<3>().0 {
            obj.push('f');
            for &i in tri {
                let i = i as usize;
                let v = vbase + i;
                match (has_t, has_n) {
                    (true, true) => write!(obj, " {v}/{}/{}", tbase + i, nbase + i),
                    (true, false) => write!(obj, " {v}/{}", tbase + i),
                    (false, true) => write!(obj, " {v}//{}", nbase + i),
                    (false, false) => write!(obj, " {v}"),
                }
                .ok();
            }
            obj.push('\n');
        }
        vbase += part.positions.len();
        tbase += part.uvs.len();
        nbase += part.normals.len();
    }

    let mut files = ObjFiles { obj: obj.into_bytes(), ..Default::default() };
    if with_mtl {
        let mut pics = Pictures { scene, names: HashMap::new(), used: HashSet::new(), files: Vec::new() };
        let mut mtl = String::new();
        writeln!(mtl, "# {}", if scene.generator.trim().is_empty() { "FormShot".to_string() } else { line(&scene.generator) }).ok();
        let mut keys: Vec<Option<usize>> = mat_names.keys().copied().collect();
        keys.sort_by_key(|k| k.unwrap_or(usize::MAX));
        for key in keys {
            let name = mat_names[&key].clone();
            match key {
                Some(mi) => material_text(&mut mtl, &name, &scene.materials[mi], &mut pics),
                None => material_text(&mut mtl, &name, &ExportMaterial { name: name.clone(), ..Default::default() }, &mut pics),
            }
        }
        files.mtl = mtl.into_bytes();
        files.images = pics.files;
    }
    Ok(files)
}
