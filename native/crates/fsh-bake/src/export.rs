use crate::bake::{bake, default_padding, BakeJob, BakeOptions, Baked, Group, MAX_SIZE, MIN_SIZE};
use crate::layout::{atlas, layout_tangents, own_layout, Layout, UvIssue};
use crate::surface::{unit, Placement, Surface};
use crate::world::reads_world;
use fsh_core::{srgb_encode, Mat4, MaterialKey, NodeId, Rgb, Transform, Vec2, Vec3, Vec4};
use fsh_io::export::{ExportAlpha, ExportImage, ExportMap, ExportMaterial, ExportMesh, ExportScene, ExportWrap};
use fsh_io::{write_png, Picture, Samples, EMISSIVE_NITS_PER_UNIT};
use fsh_materials::TextureSet;
use fsh_scene::{compile_material, Document, Mesh, NodeKind, RenderTexture, TextureTable};
use std::sync::Arc;

/// Where a node wears a material: its own slot or variant entry `k`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Slot {
    Own,
    Variant(usize),
}

#[derive(Clone, Debug, PartialEq)]
struct Key {
    mesh: usize,
    tint: Option<[u32; 3]>,
    world: Option<[u32; 16]>,
}

struct Wearer {
    node: usize,
    slot: Slot,
    tint: Option<Rgb>,
    world: Transform,
}

struct Geometry {
    positions: Vec<Vec3>,
    normals: Vec<Vec3>,
    uvs: Vec<Vec<Vec2>>,
    tangents: Vec<Vec4>,
    indices: Vec<u32>,
}

impl Geometry {
    fn of_export(m: &ExportMesh) -> Self {
        let v3 = |a: &[f32; 3]| Vec3::new(a[0], a[1], a[2]);
        Self {
            positions: m.positions.iter().map(v3).collect(),
            normals: m.normals.iter().map(v3).collect(),
            uvs: m.uvs.iter().map(|s| s.iter().map(|u| Vec2::new(u[0], u[1])).collect()).collect(),
            tangents: m.tangents.iter().map(|t| Vec4::new(t[0], t[1], t[2], t[3])).collect(),
            indices: m.indices.clone(),
        }
    }

    fn surface(&self) -> Surface<'_> {
        Surface { positions: &self.positions, normals: &self.normals, uvs: &self.uvs, tangents: &self.tangents, indices: &self.indices }
    }
}

enum Source {
    Document(Arc<Mesh>),
    Export(Geometry),
}

impl Source {
    fn surface(&self) -> Surface<'_> {
        match self {
            Source::Document(m) => Surface::of_mesh(m),
            Source::Export(g) => g.surface(),
        }
    }
}

/// A mesh ready to bake on: its geometry, the layout, the tangent frame per layout vertex (object space of the
/// geometry) and where the baked maps read their uvs.
struct Prepared {
    source: Source,
    layout: Layout,
    frame: Vec<Vec4>,
    mesh: usize,
    uv_set: usize,
}

fn bits3(c: Rgb) -> [u32; 3] {
    [c.r.to_bits(), c.g.to_bits(), c.b.to_bits()]
}

fn byte(v: f32) -> u8 {
    (v.clamp(0.0, 1.0) * 255.0 + 0.5) as u8
}

fn enc(v: f32) -> f32 {
    srgb_encode(v.clamp(0.0, 1.0))
}

fn maps_mut(m: &mut ExportMaterial) -> [&mut Option<ExportMap>; 13] {
    [
        &mut m.base_colour_map,
        &mut m.metallic_roughness_map,
        &mut m.occlusion_map,
        &mut m.normal_map,
        &mut m.emissive_map,
        &mut m.specular_map,
        &mut m.specular_colour_map,
        &mut m.transmission_map,
        &mut m.clearcoat_map,
        &mut m.clearcoat_roughness_map,
        &mut m.clearcoat_normal_map,
        &mut m.sheen_colour_map,
        &mut m.sheen_roughness_map,
    ]
}

fn has_maps(m: &ExportMaterial) -> bool {
    let mut c = m.clone();
    maps_mut(&mut c).iter().any(|x| x.is_some())
}

/// Linear map of triangle `from` onto triangle `to` applied to `v`: in-plane parts follow the edges, the normal part
/// follows the normal scaled as a similarity would scale it.
fn carry(from: [Vec3; 3], to: [Vec3; 3], v: Vec3) -> Vec3 {
    let (e1, e2) = (from[1] - from[0], from[2] - from[0]);
    let (f1, f2) = (to[1] - to[0], to[2] - to[0]);
    let n = e1.cross(e2);
    let m = f1.cross(f2);
    let d = n.dot(n);
    let (ln, lm) = (n.length(), m.length());
    if !(d > 0.0 && lm > 0.0 && d.is_finite()) {
        return v;
    }
    let a = v.cross(e2).dot(n) / d;
    let b = e1.cross(v).dot(n) / d;
    let c = v.dot(n) / d;
    f1 * a + f2 * b + m * (c * (ln / lm).sqrt())
}

fn v3(a: [f32; 3]) -> Vec3 {
    Vec3::new(a[0], a[1], a[2])
}

fn export_triangle(em: &ExportMesh, t: usize) -> Option<[Vec3; 3]> {
    let c = em.indices.get(t * 3..t * 3 + 3)?;
    let p = [em.positions.get(c[0] as usize)?, em.positions.get(c[1] as usize)?, em.positions.get(c[2] as usize)?];
    Some(p.map(|q| v3(*q)))
}

/// Tangents per layout vertex carried between the geometry's object space and the export mesh's (towards the export
/// mesh when `to_export`), through a triangle using each vertex.
fn carry_frame(src: &Surface, em: &ExportMesh, layout: &Layout, frame: &[Vec4], same: bool, to_export: bool) -> Vec<Vec4> {
    let mut tri_of = vec![u32::MAX; layout.uvs.len()];
    for (t, c) in layout.indices.as_chunks::<3>().0.iter().enumerate() {
        for &v in c {
            if let Some(s) = tri_of.get_mut(v as usize).filter(|s| **s == u32::MAX) {
                *s = t as u32;
            }
        }
    }
    frame
        .iter()
        .enumerate()
        .map(|(v, f)| {
            let t = Vec3::new(f.x, f.y, f.z);
            let tri = tri_of[v] as usize;
            let mapped = if same || tri_of[v] == u32::MAX {
                t
            } else {
                match (src.triangle(tri), export_triangle(em, tri)) {
                    (Some(a), Some(b)) if to_export => carry(a, b, t),
                    (Some(a), Some(b)) => carry(b, a, t),
                    _ => t,
                }
            };
            let u = unit(mapped).unwrap_or(t);
            Vec4::new(u.x, u.y, u.z, if f.w < 0.0 { -1.0 } else { 1.0 })
        })
        .collect()
}

fn arrays(v: &[Vec4]) -> Vec<[f32; 4]> {
    v.iter().map(|t| [t.x, t.y, t.z, t.w]).collect()
}

/// True when the export mesh stores v pointing down (1 - v) against the document's v up.
fn flips_v(doc: &Surface, em: &ExportMesh) -> bool {
    let (Some(d), Some(e)) = (doc.uvs.first(), em.uvs.first()) else { return false };
    if d.len() != e.len() || d.is_empty() {
        return false;
    }
    let same = d.iter().zip(e).all(|(a, b)| (a.x - b[0]).abs() < 1.0e-5 && (a.y - b[1]).abs() < 1.0e-5);
    let flipped = d.iter().zip(e).all(|(a, b)| (a.x - b[0]).abs() < 1.0e-5 && (1.0 - a.y - b[1]).abs() < 1.0e-5);
    flipped && !same
}

fn safe(s: &str) -> String {
    let t: String = s.chars().map(|c| if c.is_ascii_alphanumeric() || c == '-' || c == '_' { c } else { '_' }).collect();
    let t = t.trim_matches('_');
    if t.is_empty() {
        "material".into()
    } else {
        t.chars().take(48).collect()
    }
}

fn add_png(scene: &mut ExportScene, stem: &str, kind: &str, size: u32, channels: u8, samples: Vec<u8>, warnings: &mut Vec<String>) -> Option<usize> {
    let bytes = match Picture::new(size, size, channels, Samples::U8(samples)).and_then(|p| write_png(&p)) {
        Ok(b) => b,
        Err(e) => {
            warnings.push(format!("the baked {kind} picture of {stem} could not be encoded: {e}"));
            return None;
        }
    };
    let mut name = format!("{stem}_{kind}.png");
    let mut k = 2;
    while scene.images.iter().any(|i| i.name == name) {
        name = format!("{stem}_{kind}_{k}.png");
        k += 1;
    }
    scene.images.push(ExportImage { name, mime: "image/png".into(), bytes, width: size, height: size });
    Some(scene.images.len() - 1)
}

fn map(image: usize, uv_set: usize) -> ExportMap {
    ExportMap { uv_set, wrap_s: ExportWrap::Clamp, wrap_t: ExportWrap::Clamp, ..ExportMap::of(image) }
}

fn same_bytes(lo: [f32; 4], hi: [f32; 4], f: impl Fn(usize, f32) -> f32, channels: usize) -> bool {
    (0..channels).all(|k| byte(f(k, lo[k])) == byte(f(k, hi[k])))
}

/// Writes a bake into a material: constants where a picture is uniform at 8 bits, maps where it varies.
fn apply_bake(scene: &mut ExportScene, mi: usize, b: &Baked, uv_set: usize, stem: &str, warnings: &mut Vec<String>) {
    let size = b.size;
    let base_f = |k: usize, v: f32| if k < 3 { enc(v) } else { v };
    let (lo, hi) = b.range(Group::BaseColour);
    let opaque = byte(lo[3]) == 255;
    let base_map = if same_bytes(lo, hi, base_f, 4) {
        None
    } else {
        let ch = if opaque { 3 } else { 4 };
        let px: Vec<u8> = b.picture(Group::BaseColour).iter().flat_map(|p| (0..ch).map(move |k| byte(base_f(k, p[k])))).collect();
        add_png(scene, stem, "base", size, ch as u8, px, warnings)
    };
    let (lo, hi) = b.range(Group::Orm);
    let orm_map = if same_bytes(lo, hi, |_, v| v, 3) {
        None
    } else {
        let px: Vec<u8> = b.picture(Group::Orm).iter().flat_map(|p| [255, byte(p[1]), byte(p[2])]).collect();
        add_png(scene, stem, "orm", size, 3, px, warnings)
    };
    let (_, ehi) = b.range(Group::Emission);
    let peak = ehi[0].max(ehi[1]).max(ehi[2]).max(0.0) / EMISSIVE_NITS_PER_UNIT;
    let strength = peak.max(1.0);
    let e_f = |_: usize, v: f32| enc(v / EMISSIVE_NITS_PER_UNIT / strength);
    let (elo, ehi) = b.range(Group::Emission);
    let emission_map = if peak <= 0.0 || same_bytes(elo, ehi, e_f, 3) {
        None
    } else {
        let px: Vec<u8> = b.picture(Group::Emission).iter().flat_map(|p| (0..3).map(move |k| byte(e_f(k, p[k])))).collect();
        add_png(scene, stem, "emission", size, 3, px, warnings)
    };
    let (lo, hi) = b.range(Group::Coat);
    let coat_map = if same_bytes(lo, hi, |_, v| v, 2) {
        None
    } else {
        let px: Vec<u8> = b.picture(Group::Coat).iter().flat_map(|p| [byte(p[0]), byte(p[1]), 0]).collect();
        add_png(scene, stem, "coat", size, 3, px, warnings)
    };
    let (lo, hi) = b.range(Group::Transmission);
    let transmission_map = if same_bytes(lo, hi, |_, v| v, 1) {
        None
    } else {
        let px: Vec<u8> = b.picture(Group::Transmission).iter().map(|p| byte(p[0])).collect();
        add_png(scene, stem, "transmission", size, 1, px, warnings)
    };
    let n_f = |_: usize, v: f32| 0.5 + 0.5 * v;
    let (lo, hi) = b.range(Group::Normal);
    let flat_normal = same_bytes(lo, hi, n_f, 3) && [128, 128, 255] == [0, 1, 2].map(|k| byte(n_f(k, lo[k])));
    let normal_map = if flat_normal {
        None
    } else {
        let px: Vec<u8> = b
            .picture(Group::Normal)
            .iter()
            .flat_map(|p| {
                let n = unit(Vec3::new(p[0], p[1], p[2])).unwrap_or(Vec3::Z);
                [byte(n_f(0, n.x)), byte(n_f(1, n.y)), byte(n_f(2, n.z))]
            })
            .collect();
        add_png(scene, stem, "normal", size, 3, px, warnings)
    };

    let base = b.mean(Group::BaseColour);
    let orm = b.mean(Group::Orm);
    let em = b.mean(Group::Emission);
    let coat = b.mean(Group::Coat);
    let tr = b.mean(Group::Transmission);
    let m = &mut scene.materials[mi];
    m.base_colour = if base_map.is_some() { [1.0; 4] } else { base.map(|v| v.clamp(0.0, 1.0)) };
    if base_map.is_some() && opaque {
        m.base_colour[3] = 1.0;
    }
    m.base_colour_map = base_map.map(|i| map(i, uv_set));
    m.alpha = if opaque { ExportAlpha::Opaque } else { ExportAlpha::Blend };
    (m.roughness, m.metallic) = if orm_map.is_some() { (1.0, 1.0) } else { (orm[1].clamp(0.0, 1.0), orm[2].clamp(0.0, 1.0)) };
    m.metallic_roughness_map = orm_map.map(|i| map(i, uv_set));
    m.occlusion_map = None;
    m.occlusion_strength = 1.0;
    m.emissive_strength = strength;
    m.emissive = if emission_map.is_some() {
        [1.0; 3]
    } else if peak > 0.0 {
        [0, 1, 2].map(|k| (em[k] / EMISSIVE_NITS_PER_UNIT / strength).clamp(0.0, 1.0))
    } else {
        [0.0; 3]
    };
    m.emissive_map = emission_map.map(|i| map(i, uv_set));
    (m.clearcoat, m.clearcoat_roughness) = if coat_map.is_some() { (1.0, 1.0) } else { (coat[0].clamp(0.0, 1.0), coat[1].clamp(0.0, 1.0)) };
    m.clearcoat_map = coat_map.map(|i| map(i, uv_set));
    m.clearcoat_roughness_map = coat_map.map(|i| map(i, uv_set));
    m.clearcoat_normal_map = None;
    m.transmission = if transmission_map.is_some() { 1.0 } else { tr[0].clamp(0.0, 1.0) };
    m.transmission_map = transmission_map.map(|i| map(i, uv_set));
    m.normal_map = normal_map.map(|i| map(i, uv_set));
    m.normal_scale = 1.0;
    m.bake = None;
}

fn world_of(node: &fsh_io::export::ExportNode) -> Transform {
    Transform::from_matrix(Mat4::from_cols_array(&node.world)).unwrap_or(Transform::IDENTITY)
}

fn prepare(scene: &mut ExportScene, mesh: usize, doc_mesh: Option<Arc<Mesh>>, atlas_first: bool, size: u32, padding: u32, warnings: &mut Vec<String>) -> Option<Prepared> {
    let em = scene.meshes.get(mesh)?.clone();
    let direct = doc_mesh.filter(|d| d.indices == em.indices && d.positions.len() == em.positions.len());
    let source = match direct {
        Some(d) => Source::Document(d),
        None => {
            warnings.push(format!(
                "mesh {} was baked from its exported geometry (it no longer matches the document's), so object-space patterns may be placed differently",
                em.name
            ));
            Source::Export(Geometry::of_export(&em))
        }
    };
    let s = source.surface();
    let same = s.positions.iter().zip(&em.positions).all(|(a, b)| a.x == b[0] && a.y == b[1] && a.z == b[2]);
    let flip = flips_v(&s, &em);
    let carries_uvs = em.uvs.first().is_some_and(|u| u.len() == em.positions.len() && !u.is_empty());
    let own = if carries_uvs { own_layout(&s, size) } else { Err(UvIssue::Missing) };
    let layout = match &own {
        Ok(l) => l.clone(),
        Err(issue) => match atlas(&s, size, padding) {
            Some(l) => l,
            None => {
                let why = if *issue == UvIssue::Missing { String::new() } else { format!(" (and {issue})") };
                warnings.push(format!("mesh {} has too many triangles to lay out at {size} by {size}{why}; its materials were not baked", em.name));
                return None;
            }
        },
    };
    let em_tangents = em.tangents.len() == em.positions.len() && !em.tangents.is_empty();
    let frame: Vec<Vec4> = if em_tangents {
        let given: Vec<Vec4> = layout.source.iter().map(|&v| em.tangents[v as usize]).map(|t| Vec4::new(t[0], t[1], t[2], t[3])).collect();
        carry_frame(&s, &em, &layout, &given, same, false)
    } else if s.tangents.len() == s.positions.len() && !s.tangents.is_empty() {
        layout.source.iter().map(|&v| s.tangents[v as usize]).collect()
    } else {
        layout_tangents(&s, &layout)
    };
    let carried = arrays(&carry_frame(&s, &em, &layout, &frame, same, true));
    if own.is_ok() {
        if !em_tangents {
            scene.meshes[mesh].tangents = carried;
        }
        return Some(Prepared { source, layout, frame, mesh, uv_set: 0 });
    }
    let pick = |src: &[[f32; 3]]| -> Vec<[f32; 3]> {
        if src.len() == em.positions.len() {
            layout.source.iter().map(|&v| src[v as usize]).collect()
        } else {
            Vec::new()
        }
    };
    let mut uvs: Vec<Vec<[f32; 2]>> = em
        .uvs
        .iter()
        .filter(|set| set.len() == em.positions.len())
        .map(|set| layout.source.iter().map(|&v| set[v as usize]).collect())
        .collect();
    let new_set: Vec<[f32; 2]> = layout.uvs.iter().map(|u| [u.x, if flip { 1.0 - u.y } else { u.y }]).collect();
    let uv_set = if atlas_first { 0 } else { uvs.len() };
    uvs.insert(uv_set, new_set);
    let tangents = if em_tangents { layout.source.iter().map(|&v| em.tangents[v as usize]).collect() } else { carried };
    let colours = if em.colours.len() == em.positions.len() { layout.source.iter().map(|&v| em.colours[v as usize]).collect() } else { Vec::new() };
    scene.meshes.push(ExportMesh {
        name: format!("{} baked", em.name),
        positions: pick(&em.positions),
        normals: pick(&em.normals),
        uvs,
        tangents,
        colours,
        indices: layout.indices.clone(),
    });
    Some(Prepared { source, layout, frame, mesh: scene.meshes.len() - 1, uv_set })
}

/// Bakes every material of `scene` whose `bake` is set, from `doc` (the document the scene was built from): the
/// material is compiled to its program, the parts wearing it (own slot or a variant) are grouped by mesh, part tint
/// and, when the program reads world-space values, placement; each group is baked at `size` on the mesh's own uv set
/// 0 when it can carry a bake, else on an atlas written as a new mesh (shared by every baked group on that mesh) that
/// the group's nodes are moved to. The first group keeps the material, later ones get copies. Pictures are 8-bit PNGs
/// (base colour and emission sRGB, the rest linear); uniform ones become constants. `textures` loads a texture list
/// (the session's cache). Returns sentences on what could not be baked.
pub fn bake_export(
    doc: &Document,
    scene: &mut ExportScene,
    size: u32,
    threads: usize,
    textures: &mut dyn FnMut(&[RenderTexture]) -> TextureSet,
) -> Vec<String> {
    let size = size.clamp(MIN_SIZE, MAX_SIZE);
    let padding = default_padding(size);
    let mut warnings = Vec::new();
    let mut prepared: Vec<Option<Prepared>> = Vec::new();
    let mut prepared_for: Vec<usize> = Vec::new();
    let targets: Vec<usize> = (0..scene.materials.len()).filter(|&i| scene.materials[i].bake.is_some()).collect();
    for mi in targets {
        let name = scene.materials[mi].name.clone();
        let Some(material) = doc.material(MaterialKey::new(scene.materials[mi].source_key)) else {
            warnings.push(format!("material {name} is not in the document; it was exported unbaked"));
            scene.materials[mi].bake = None;
            continue;
        };
        let mut table = TextureTable::new(doc.textures());
        let program = match compile_material(material, &mut table) {
            Ok(p) => p,
            Err(e) => {
                warnings.push(format!("material {name} could not be compiled ({e}); it was exported unbaked"));
                scene.materials[mi].bake = None;
                continue;
            }
        };
        let set = textures(&table.list);
        let world_dependent = reads_world(&program);
        let mut groups: Vec<(Key, Vec<Wearer>)> = Vec::new();
        for (ni, node) in scene.nodes.iter().enumerate() {
            let Some(mesh) = node.mesh else { continue };
            let mut slots: Vec<Slot> = Vec::new();
            if node.material == Some(mi) {
                slots.push(Slot::Own);
            }
            slots.extend(node.variants.iter().enumerate().filter(|(_, (_, m))| *m == mi).map(|(k, _)| Slot::Variant(k)));
            if slots.is_empty() {
                continue;
            }
            let id = NodeId::new(node.source_id);
            let dn = doc.node(id).filter(|n| matches!(n.kind, NodeKind::Part { .. }));
            let tint = dn.and_then(|n| n.colour);
            let world = dn.and_then(|_| doc.world_transform(id).ok()).unwrap_or_else(|| world_of(node));
            let key = Key { mesh, tint: tint.map(bits3), world: world_dependent.then(|| world.m.to_cols_array().map(f32::to_bits)) };
            let at = match groups.iter().position(|(k, _)| *k == key) {
                Some(i) => i,
                None => {
                    groups.push((key, Vec::new()));
                    groups.len() - 1
                }
            };
            for slot in slots {
                groups[at].1.push(Wearer { node: ni, slot, tint, world });
            }
        }
        if groups.is_empty() {
            warnings.push(format!("material {name} is worn by no exported part; it was exported unbaked"));
            scene.materials[mi].bake = None;
            continue;
        }
        let template = scene.materials[mi].clone();
        for (gi, (key, wearers)) in groups.iter().enumerate() {
            let slot = match prepared_for.iter().position(|&m| m == key.mesh) {
                Some(i) => i,
                None => {
                    let doc_mesh = wearers.iter().find_map(|w| {
                        let id = NodeId::new(scene.nodes[w.node].source_id);
                        match doc.node(id).map(|n| &n.kind) {
                            Some(NodeKind::Part { mesh, .. }) => doc.mesh(*mesh).cloned(),
                            _ => None,
                        }
                    });
                    let atlas_first = !scene.nodes.iter().filter(|n| n.mesh == Some(key.mesh)).any(|n| {
                        n.material.into_iter().chain(n.variants.iter().map(|v| v.1)).any(|m| {
                            scene.materials.get(m).is_some_and(|x| x.bake.is_none() && has_maps(x))
                        })
                    });
                    let p = prepare(scene, key.mesh, doc_mesh, atlas_first, size, padding, &mut warnings);
                    prepared.push(p);
                    prepared_for.push(key.mesh);
                    prepared.len() - 1
                }
            };
            let Some(p) = &prepared[slot] else {
                scene.materials[mi].bake = None;
                continue;
            };
            let w0 = &wearers[0];
            let job = BakeJob {
                program: &program,
                textures: &set,
                surface: p.source.surface(),
                placement: Placement { transform: w0.world, tint: w0.tint },
                layout: &p.layout,
                frame: &p.frame,
            };
            let baked = bake(&job, &BakeOptions { size, padding, threads });
            let target = if gi == 0 {
                mi
            } else {
                let mut copy = template.clone();
                copy.name = format!("{} {}", template.name, gi + 1);
                scene.materials.push(copy);
                scene.materials.len() - 1
            };
            if p.layout.atlas && p.uv_set == 0 {
                for m in maps_mut(&mut scene.materials[target]).into_iter().flatten() {
                    m.uv_set += 1;
                }
            }
            let mesh_name = scene.meshes.get(key.mesh).map(|m| m.name.clone()).unwrap_or_default();
            let stem = if groups.len() > 1 { safe(&format!("{name}_{mesh_name}_{}", gi + 1)) } else { safe(&name) };
            apply_bake(scene, target, &baked, p.uv_set, &stem, &mut warnings);
            for w in wearers {
                let node = &mut scene.nodes[w.node];
                if p.layout.atlas {
                    node.mesh = Some(p.mesh);
                }
                match w.slot {
                    Slot::Own => node.material = Some(target),
                    Slot::Variant(k) => {
                        if let Some(v) = node.variants.get_mut(k) {
                            v.1 = target;
                        }
                    }
                }
            }
        }
    }
    warnings
}
