use crate::error::Result;
use crate::raw::{RawLight, RawLightKind, RawMaterial, RawMaterialExtra, RawNative, RawScene};
use crate::watch::{Stage, Watch};
use fsh_core::{DocKey, MaterialKey, Mat4, MeshKey, NodeId, Rgb, TextureKey, Vec3};
use fsh_scene::{
    Command, Document, GraphNode, GraphOp, Import, ImportMaterial, ImportMesh, ImportNode, ImportPayload, ImportTexture,
    Light, LightColour, LightShape, Material, MaterialGraph, MaterialInput, MathOp, Mesh, Node, NodeKind, PowerUnit,
    SceneError, SocketValue, SurfaceParams, TextureRef, TextureSlot, Trs,
};
use std::collections::BTreeMap;
use std::sync::Arc;

/// Opacity of a masked material (glTF alphaMode MASK) as a graph: the opacity slot's texture alpha times `factor`,
/// fully opaque from `cutoff` up and fully clear below it (`clamp((a - cutoff + 1e-4) * 1e4, 0, 1)`).
fn cutoff_graph(slot: &TextureSlot, factor: f32, cutoff: f32) -> MaterialGraph {
    let mut g = MaterialGraph::new();
    let tex = g.add(GraphNode::new(GraphOp::Texture {
        texture: Some(slot.texture),
        projection: slot.projection,
        transform: slot.transform,
        wrap: slot.wrap,
        filter: slot.filter,
        colour_space: slot.colour_space,
        fallback: slot.fallback.unwrap_or([1.0; 4]),
    }));
    let math = |op, b: f32| GraphNode::new(GraphOp::Math { op }).with("b", SocketValue::Float(b));
    let scaled = g.add(math(MathOp::Multiply, factor));
    let shifted = g.add(math(MathOp::Subtract, cutoff - 1.0e-4));
    let steep = g.add(math(MathOp::Multiply, 1.0e4));
    let step = g.add(math(MathOp::Clamp, 0.0).with("c", SocketValue::Float(1.0)));
    g.link(tex, "alpha", scaled, "a");
    g.link(scaled, "value", shifted, "a");
    g.link(shifted, "value", steep, "a");
    g.link(steep, "value", step, "a");
    g.output(MaterialInput::GeometryOpacity, step, "value");
    for (n, x) in [(scaled, 200.0), (shifted, 400.0), (steep, 600.0), (step, 800.0)] {
        g.nodes.entry(n).and_modify(|node| node.position = [x, 0.0]);
    }
    g
}

/// Luminance in nits given to an emissive colour of 1 (glTF emissiveFactor times strength).
pub const EMISSIVE_NITS_PER_UNIT: f32 = 100.0;

/// Node metadata key set on parts whose mesh carries vertex colours; its value says how the material uses them.
pub const VERTEX_COLOURS_KEY: &str = "material.vertex_colours";

/// The value of [`VERTEX_COLOURS_KEY`]: the vertex colour multiplies the material's base colour.
pub const VERTEX_COLOURS_MULTIPLY: &str = "multiply";

/// Node metadata key set on parts whose material is masked (glTF alphaMode MASK): the alpha cutoff, kept for a
/// later hard-cutoff opcode while coverage stays soft.
pub const ALPHA_CUTOFF_KEY: &str = "material.alpha_cutoff";

/// A drawn mesh and its one vertex colour, if it has one (see [`uniform_colour`]).
type MeshColour = (usize, Option<[f32; 3]>);

/// One colour for every vertex of a mesh (linear sRGB), when it is not white: the import folds it into the part's
/// material, because the renderers read the material's base colour and not vertex colours.
fn uniform_colour(colours: &[fsh_core::Vec4]) -> Option<[f32; 3]> {
    let first = *colours.first()?;
    let near = |a: f32, b: f32| (a - b).abs() <= 1.0 / 1024.0;
    if !colours.iter().all(|c| near(c.x, first.x) && near(c.y, first.y) && near(c.z, first.z)) {
        return None;
    }
    let c = [first.x, first.y, first.z];
    (c.iter().all(|v| v.is_finite()) && !c.iter().all(|&v| v >= 0.999)).then_some(c)
}

fn flag_colours(node: &mut Node, mi: usize, scene: &RawScene, source: usize, folded: bool) {
    if !folded && !scene.meshes[source].colours.is_empty() {
        node.metadata.insert(VERTEX_COLOURS_KEY.to_string(), VERTEX_COLOURS_MULTIPLY.to_string());
    }
    if let Some(c) = scene.meshes[mi].material.and_then(|m| scene.extras.get(m)).and_then(|x| x.alpha_cutoff) {
        node.metadata.insert(ALPHA_CUTOFF_KEY.to_string(), format!("{c}"));
    }
}

fn apply_extra(p: &mut SurfaceParams, x: &RawMaterialExtra) {
    if let Some(c) = x.specular_colour {
        p.specular_color = colour(c);
    }
    if let Some(v) = x.coat_ior.filter(|v| v.is_finite()) {
        p.coat_ior = v.clamp(1.0, 3.0);
    }
    if let Some((c, r)) = x.sheen {
        let peak = c.iter().copied().filter(|v| v.is_finite()).fold(0.0f32, f32::max);
        if peak > 0.0 {
            p.fuzz_weight = unit(peak, 0.0);
            p.fuzz_color = colour(c.map(|v| v / peak));
            p.fuzz_roughness = unit(r, 0.5);
        }
    }
    if let Some(c) = x.transmission_colour {
        p.transmission_color = colour(c);
    }
    if let Some((c, d)) = x.attenuation {
        if d.is_finite() && d > 0.0 {
            p.transmission_color = colour(c);
            p.transmission_depth = d;
        }
    }
    if let Some(t) = x.thin_walled {
        p.geometry_thin_walled = t;
    }
    if let Some([w, ior, thick]) = x.thin_film {
        p.thin_film_weight = unit(w, 0.0);
        p.thin_film_ior = if ior.is_finite() { ior.clamp(1.0, 3.0) } else { 1.3 };
        p.thin_film_thickness = if thick.is_finite() { thick.clamp(0.0, 10.0) } else { 0.4 };
    }
    if let Some(v) = x.abbe.filter(|v| v.is_finite() && *v > 0.0) {
        p.transmission_dispersion_scale = 1.0;
        p.transmission_dispersion_abbe_number = v.clamp(1.0, 200.0);
    }
    if let Some(a) = x.anisotropy {
        p.specular_roughness_anisotropy = unit(a, 0.0);
    }
}

/// Where and how an import lands in the document.
#[derive(Clone, Debug, Default)]
pub struct ImportOptions {
    /// Existing node to import under; root level when absent.
    pub parent: Option<NodeId>,
    /// Put everything under one group named after the scene when there is more than one root.
    pub wrap_in_group: bool,
}

fn unit(v: f32, default: f32) -> f32 {
    if v.is_finite() {
        v.clamp(0.0, 1.0)
    } else {
        default
    }
}

fn colour(c: [f32; 3]) -> Rgb {
    let c = [unit(c[0], 0.0), unit(c[1], 0.0), unit(c[2], 0.0)];
    let r = Rgb::from_linear_srgb(c);
    Rgb::new(r.r.clamp(0.0, 1.0), r.g.clamp(0.0, 1.0), r.b.clamp(0.0, 1.0))
}

/// Maps a raw metallic-roughness material onto the layered surface parameters (colours to ACEScg).
pub fn surface_params(m: &RawMaterial) -> SurfaceParams {
    let mut p = SurfaceParams {
        base_color: colour(m.base_colour),
        base_metalness: unit(m.metallic, 0.0),
        specular_roughness: unit(m.roughness, 0.5),
        specular_weight: unit(m.specular, 1.0),
        specular_ior: if m.ior.is_finite() { m.ior.clamp(1.0, 4.0) } else { 1.5 },
        transmission_weight: unit(m.transmission, 0.0),
        coat_weight: unit(m.clearcoat, 0.0),
        coat_roughness: unit(m.clearcoat_roughness, 0.0),
        geometry_opacity: unit(m.opacity, 1.0),
        ..SurfaceParams::default()
    };
    let strength = if m.emissive_strength.is_finite() { m.emissive_strength.max(0.0) } else { 1.0 };
    let e = m.emissive.map(|v| if v.is_finite() { v.max(0.0) * strength } else { 0.0 });
    let peak = e[0].max(e[1]).max(e[2]);
    if peak > 0.0 && peak.is_finite() {
        p.emission_color = colour([e[0] / peak, e[1] / peak, e[2] / peak]);
        p.emission_luminance = peak * EMISSIVE_NITS_PER_UNIT;
    }
    p
}

fn type_id(m: &RawMaterial) -> &'static str {
    if m.transmission > 0.5 {
        "glass"
    } else if m.metallic > 0.5 {
        "metal"
    } else {
        "generic"
    }
}

fn trs_or_hidden(m: &Mat4) -> (Trs, bool) {
    match Trs::from_matrix(m) {
        Ok(t) if t.validate().is_ok() => (t, true),
        _ => (Trs::from_translation(Vec3::new(m.m[0][3], m.m[1][3], m.m[2][3])), false),
    }
}

fn native_material(n: &RawNative, tex_key: &[Option<TextureKey>]) -> Option<Material> {
    let mut m: Material = serde_json::from_str(&n.material).ok()?;
    let map: BTreeMap<u64, TextureKey> = n.textures.iter().filter_map(|(k, ti, _)| tex_key.get(*ti).copied().flatten().map(|t| (*k, t))).collect();
    m.map_textures(|k| map.get(&k.raw()).copied());
    m.validate().ok()?;
    Some(m)
}

fn raw_light(l: &RawLight) -> Option<Light> {
    let (shape, unit) = match l.kind {
        RawLightKind::Point => (LightShape::Point { radius: 0.0 }, PowerUnit::Candela),
        RawLightKind::Spot { inner, outer } => {
            let blend = if outer > 0.0 { (1.0 - inner / outer).clamp(0.0, 1.0) } else { 0.0 };
            (LightShape::Spot { radius: 0.0, cone_angle: (2.0 * outer).min(std::f32::consts::PI - 1.0e-3), blend }, PowerUnit::Candela)
        }
        RawLightKind::Directional => (LightShape::Sun { angular_diameter: 0.0 }, PowerUnit::Lux),
    };
    let light = Light {
        shape,
        unit,
        power: l.intensity,
        colour: LightColour::Rgb { rgb: Rgb::from_linear_srgb(l.colour).non_negative() },
        ..Light::default()
    };
    light.validate().is_ok().then_some(light)
}

fn node_light(scene: &RawScene, i: usize) -> Option<(String, Light)> {
    let l = scene.node_extras.get(i).and_then(|x| x.light).and_then(|l| scene.lights.get(l))?;
    let native = l.native.as_deref().and_then(|j| serde_json::from_str::<Light>(j).ok()).filter(|n| n.validate().is_ok());
    native.or_else(|| raw_light(l)).map(|light| (l.name.clone(), light))
}

fn dress(node: &mut Node, scene: &RawScene, i: usize) {
    if let Some(x) = scene.node_extras.get(i) {
        node.visible &= x.visible;
        node.metadata.extend(x.metadata.iter().map(|(k, v)| (k.clone(), v.clone())));
    }
}

fn variant_metadata(node: &mut Node, scene: &RawScene, mi: usize, mat_key: &[Option<MaterialKey>]) {
    let list = scene.variant_materials.get(mi).map(Vec::as_slice).unwrap_or(&[]);
    let pairs: serde_json::Map<String, serde_json::Value> = list
        .iter()
        .filter_map(|&(v, m)| Some((scene.variants.get(v)?.clone(), serde_json::Value::from(mat_key.get(m).copied().flatten()?.raw().to_string()))))
        .collect();
    if !pairs.is_empty() {
        node.metadata.insert(VARIANTS_KEY.to_string(), serde_json::Value::Object(pairs).to_string());
    }
}

/// Node metadata key set on imported parts whose file gives them a material per variant: a JSON object from variant
/// name to the material key (as a string) the part wears in it.
pub const VARIANTS_KEY: &str = "material.variants";

struct Keys(u64);

impl Keys {
    fn next<K: DocKey>(&mut self) -> K {
        let k = K::from_raw(self.0);
        self.0 += 1;
        k
    }
}

/// Turns a cleaned raw scene into one `scene.import` command with keys reserved from the document's counter.
pub fn to_import_command(scene: &RawScene, doc: &Document, opts: &ImportOptions, watch: &Watch) -> Result<Command> {
    watch.step(Stage::Converting, 0.0)?;
    if let Some(p) = opts.parent {
        if doc.node(p).is_none() {
            return Err(SceneError::UnknownNode(p).into());
        }
    }
    let nm = scene.meshes.len();
    let source = |mi: usize| -> (usize, Mat4) {
        match scene.meshes[mi].instance_of {
            Some((s, off)) if s < nm => (s, off),
            _ => (mi, Mat4::IDENTITY),
        }
    };
    let drawable = |mi: usize| mi < nm && (!scene.meshes[source(mi).0].indices.is_empty() || !scene.meshes[source(mi).0].strands.is_empty());
    let mut emit_mesh = vec![false; nm];
    let mut used_mat = vec![false; scene.materials.len()];
    for n in &scene.nodes {
        for &mi in n.meshes.iter().filter(|&&mi| drawable(mi)) {
            emit_mesh[source(mi).0] = true;
            if let Some(m) = scene.meshes[mi].material.filter(|&m| m < used_mat.len()) {
                used_mat[m] = true;
            }
            for &(_, m) in scene.variant_materials.get(mi).map(Vec::as_slice).unwrap_or(&[]) {
                if let Some(u) = used_mat.get_mut(m) {
                    *u = true;
                }
            }
        }
    }
    let mut native_ref: Vec<Option<TextureRef>> = vec![None; scene.textures.len()];
    for (_, x) in scene.extras.iter().enumerate().filter(|(i, _)| used_mat.get(*i).copied().unwrap_or(false)) {
        for (_, ti, r) in x.native.as_ref().map(|n| n.textures.as_slice()).unwrap_or(&[]) {
            if let (Some(slot), Ok(r)) = (native_ref.get_mut(*ti), serde_json::from_str::<TextureRef>(r)) {
                *slot = Some(r);
            }
        }
    }
    let mut used_tex = vec![false; scene.textures.len()];
    for (i, m) in scene.materials.iter().enumerate() {
        if used_mat[i] {
            for &t in &m.textures {
                if let Some(u) = used_tex.get_mut(t) {
                    *u = true;
                }
            }
        }
    }

    let mut keys = Keys(doc.next_key().max(1));
    let mut payload = ImportPayload::default();
    let mut mesh_key: Vec<Option<MeshKey>> = vec![None; nm];
    for mi in 0..nm {
        if !emit_mesh[mi] {
            continue;
        }
        if mi % 64 == 0 {
            watch.step(Stage::Converting, mi as f32 / nm.max(1) as f32 * 0.8)?;
        }
        let r = &scene.meshes[mi];
        let mut mesh = if r.strands.is_empty() {
            Mesh::new(r.name.clone(), r.positions.clone(), r.indices.clone())?
        } else {
            Mesh::strands(r.name.clone(), r.positions.clone(), r.strands.clone(), r.radii.clone())?
        };
        mesh.normals = r.normals.clone();
        mesh.uvs = r.uvs.clone();
        mesh.colours = r.colours.clone();
        if let Some(t) = scene.tangents.get(mi).filter(|t| t.len() == r.positions.len()) {
            mesh.tangents = t.clone();
        }
        mesh.validate()?;
        let key: MeshKey = keys.next();
        mesh_key[mi] = Some(key);
        payload.meshes.push(ImportMesh { key, mesh: Arc::new(mesh) });
    }
    let mut tex_key: Vec<Option<TextureKey>> = vec![None; scene.textures.len()];
    for (i, t) in scene.textures.iter().enumerate() {
        if !used_tex[i] || t.uri.trim().is_empty() {
            continue;
        }
        let key: TextureKey = keys.next();
        tex_key[i] = Some(key);
        let texture = match native_ref[i].clone() {
            Some(r) => TextureRef { path: t.uri.clone(), ..r },
            None => TextureRef { path: t.uri.clone(), role: t.role, uv_set: t.uv_set, colour_space: Some(t.colour_space.to_string()) },
        };
        payload.textures.push(ImportTexture { key, texture });
    }
    let mut mat_key: Vec<Option<MaterialKey>> = vec![None; scene.materials.len()];
    for (i, m) in scene.materials.iter().enumerate() {
        if !used_mat[i] {
            continue;
        }
        let key: MaterialKey = keys.next();
        mat_key[i] = Some(key);
        let mut params = surface_params(m);
        if let Some(x) = scene.extras.get(i) {
            apply_extra(&mut params, x);
        }
        let mut material = Material::new(m.name.clone(), type_id(m), params);
        material.textures = m.textures.iter().filter_map(|&t| tex_key.get(t).copied().flatten()).collect();
        material.textures.dedup();
        for rs in scene.extras.get(i).map(|x| x.slots.as_slice()).unwrap_or(&[]) {
            let Some(key) = tex_key.get(rs.texture).copied().flatten() else { continue };
            if material.slots.contains_key(&rs.input) {
                continue;
            }
            let slot = TextureSlot { texture: key, ..rs.slot.clone() };
            if slot.validate(rs.input).is_ok() {
                if !material.textures.contains(&key) {
                    material.textures.push(key);
                }
                material.slots.insert(rs.input, slot);
            }
        }
        if let Some(c) = scene.extras.get(i).and_then(|x| x.alpha_cutoff) {
            if let Some(slot) = material.slots.remove(&MaterialInput::GeometryOpacity) {
                material.graph = Some(Box::new(cutoff_graph(&slot, material.params.geometry_opacity, c)));
            }
        }
        if let Some(native) = scene.extras.get(i).and_then(|x| x.native.as_ref()).and_then(|n| native_material(n, &tex_key)) {
            material = native;
        }
        payload.materials.push(ImportMaterial { key, material });
    }
    let mut users: BTreeMap<usize, Vec<MeshColour>> = BTreeMap::new();
    for mi in (0..nm).filter(|&mi| drawable(mi)) {
        if let Some(m) = scene.meshes[mi].material.filter(|&m| mat_key.get(m).copied().flatten().is_some()) {
            users.entry(m).or_default().push((mi, uniform_colour(&scene.meshes[source(mi).0].colours)));
        }
    }
    let mut tint: Vec<Option<MaterialKey>> = vec![None; nm];
    let mut folded = vec![false; nm];
    for (m, list) in &users {
        let native = scene.extras.get(*m).and_then(|x| x.native.as_ref()).is_some();
        let Some(base) = mat_key[*m] else { continue };
        let Some(at) = payload.materials.iter().position(|x| x.key == base) else { continue };
        if native || list.iter().all(|(_, c)| c.is_none()) {
            continue;
        }
        let raw = &scene.materials[*m];
        let tinted = |c: [f32; 3]| colour([raw.base_colour[0] * c[0], raw.base_colour[1] * c[1], raw.base_colour[2] * c[2]]);
        let mut distinct: Vec<[u32; 3]> = list.iter().filter_map(|(_, c)| c.map(|c| c.map(f32::to_bits))).collect();
        distinct.sort_unstable();
        distinct.dedup();
        if distinct.len() == 1 && list.iter().all(|(_, c)| c.is_some()) {
            let c = list[0].1.unwrap_or([1.0; 3]);
            payload.materials[at].material.params.base_color = tinted(c);
            for (mi, _) in list {
                folded[*mi] = true;
            }
            continue;
        }
        let every = list.iter().all(|(_, c)| c.is_some());
        let mut made: BTreeMap<[u32; 3], MaterialKey> = BTreeMap::new();
        for (mi, c) in list {
            let Some(c) = *c else { continue };
            let bits = c.map(f32::to_bits);
            let key = match made.get(&bits) {
                Some(&k) => k,
                None if every && made.is_empty() => {
                    payload.materials[at].material.params.base_color = tinted(c);
                    made.insert(bits, base);
                    base
                }
                None => {
                    let mut material = payload.materials[at].material.clone();
                    material.params.base_color = tinted(c);
                    material.name = format!("{} {}", material.name, made.len() + if every { 1 } else { 2 });
                    let key: MaterialKey = keys.next();
                    payload.materials.push(ImportMaterial { key, material });
                    made.insert(bits, key);
                    key
                }
            };
            tint[*mi] = Some(key);
            folded[*mi] = true;
        }
    }
    let mut fold_all: Vec<Option<bool>> = vec![None; nm];
    for mi in (0..nm).filter(|&mi| drawable(mi)) {
        let s = source(mi).0;
        fold_all[s] = Some(fold_all[s].unwrap_or(true) && folded[mi]);
    }
    for (s, all) in fold_all.iter().enumerate() {
        let white = !scene.meshes[s].colours.is_empty() && scene.meshes[s].colours.iter().all(|c| [c.x, c.y, c.z].iter().all(|&v| (v - 1.0).abs() <= 1.0 / 1024.0));
        if *all != Some(true) && !white {
            continue;
        }
        if let Some(m) = mesh_key[s].and_then(|k| payload.meshes.iter_mut().find(|x| x.key == k)) {
            Arc::make_mut(&mut m.mesh).colours.clear();
        }
    }

    let roots = scene.nodes.iter().filter(|n| n.parent.is_none()).count();
    let wrap = if opts.wrap_in_group && roots > 1 {
        let id: NodeId = keys.next();
        payload.nodes.push(ImportNode { id, node: Node::new(scene.name.clone(), NodeKind::Group) });
        Some(id)
    } else {
        None
    };
    let mut has_child = vec![false; scene.nodes.len()];
    for n in &scene.nodes {
        if let Some(p) = n.parent.filter(|&p| p < has_child.len()) {
            has_child[p] = true;
        }
    }
    let mut node_id: Vec<Option<NodeId>> = vec![None; scene.nodes.len()];
    for (i, n) in scene.nodes.iter().enumerate() {
        let parts: Vec<usize> = n.meshes.iter().copied().filter(|&mi| drawable(mi)).collect();
        let light = node_light(scene, i);
        if parts.is_empty() && !has_child[i] && light.is_none() {
            continue;
        }
        let parent = match n.parent {
            Some(p) => match node_id.get(p).copied().flatten() {
                Some(id) => Some(id),
                None => continue,
            },
            None => wrap,
        };
        let part_of = |mi: usize| -> NodeKind {
            let (src, _) = source(mi);
            NodeKind::Part {
                mesh: mesh_key[src].unwrap_or(MeshKey::NONE),
                material: tint[mi].or_else(|| scene.meshes[mi].material.and_then(|m| mat_key.get(m).copied().flatten())),
            }
        };
        if parts.is_empty() && !has_child[i] {
            if let Some((_, l)) = light.clone() {
                let (t, ok) = trs_or_hidden(&n.transform);
                let mut node = Node::new(n.name.clone(), NodeKind::Light { light: l });
                node.transform = t;
                node.visible = ok;
                node.parent = parent;
                dress(&mut node, scene, i);
                let id: NodeId = keys.next();
                node_id[i] = Some(id);
                payload.nodes.push(ImportNode { id, node });
            }
            continue;
        }
        if parts.len() == 1 && !has_child[i] && light.is_none() {
            let mi = parts[0];
            let (_, off) = source(mi);
            let (t, ok) = trs_or_hidden(&(n.transform * off));
            let mut node = Node::new(n.name.clone(), part_of(mi));
            flag_colours(&mut node, mi, scene, source(mi).0, folded[mi]);
            variant_metadata(&mut node, scene, mi, &mat_key);
            node.transform = t;
            node.visible = ok;
            node.parent = parent;
            dress(&mut node, scene, i);
            let id: NodeId = keys.next();
            node_id[i] = Some(id);
            payload.nodes.push(ImportNode { id, node });
            continue;
        }
        let (t, ok) = trs_or_hidden(&n.transform);
        let mut group = Node::new(n.name.clone(), NodeKind::Group);
        group.transform = t;
        group.visible = ok;
        group.parent = parent;
        dress(&mut group, scene, i);
        let gid: NodeId = keys.next();
        node_id[i] = Some(gid);
        payload.nodes.push(ImportNode { id: gid, node: group });
        for mi in parts {
            let (_, off) = source(mi);
            let mut node = Node::new(scene.meshes[mi].name.clone(), part_of(mi));
            flag_colours(&mut node, mi, scene, source(mi).0, folded[mi]);
            variant_metadata(&mut node, scene, mi, &mat_key);
            let (t, ok) = trs_or_hidden(&off);
            node.transform = t;
            node.visible = ok;
            node.parent = Some(gid);
            let id: NodeId = keys.next();
            payload.nodes.push(ImportNode { id, node });
        }
        if let Some((name, l)) = light {
            let mut node = Node::new(name, NodeKind::Light { light: l });
            node.parent = Some(gid);
            let id: NodeId = keys.next();
            payload.nodes.push(ImportNode { id, node });
        }
    }
    watch.step(Stage::Converting, 1.0)?;
    Ok(Command::Import(Import { parent: opts.parent, payload }))
}
