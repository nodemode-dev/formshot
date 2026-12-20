//! A USD stage read into a raw scene: prims to groups and parts, primvars, preview surface and MaterialX materials
//! (0.12.0).

#[path = "import_material.rs"]
mod material;
#[path = "import_mesh.rs"]
mod mesh;
#[path = "import_curves.rs"]
mod curves;

use super::usda::READ_NOTES;
use super::{Prim, Property, PropertyKind, Specifier, Stage, Value};
use crate::error::Result;
use crate::watch::Stage as Step;
use crate::{RawMaterial, RawNode, RawScene, Siblings, UpAxis, Watch};
use fsh_core::{LengthUnit, Mat4, Quat, Vec3};
use std::collections::HashMap;

/// Where texture files named by the stage are found.
pub enum Assets<'a> {
    /// Nowhere: textures are left out with a warning.
    None,
    /// Inside a USDZ package, as (path, bytes).
    Package(&'a [(String, Vec<u8>)]),
    /// In the layer's own folder.
    Folder(&'a Siblings),
}

const MAX_DEPTH: usize = 256;
const MAX_ARCS: usize = 64;

fn note(notes: &mut Vec<String>, msg: impl Into<String>) {
    let msg = msg.into();
    if !notes.contains(&msg) {
        notes.push(msg);
    }
}

/// A prim seen through its same-layer composition arcs, strongest opinion first.
#[derive(Clone)]
struct View<'a> {
    name: String,
    path: String,
    layers: Vec<&'a Prim>,
}

fn attr_value(p: &Property) -> Option<&Value> {
    match &p.kind {
        PropertyKind::Attribute { value: Some(v), .. } => Some(v),
        PropertyKind::Attribute { samples, .. } => samples.first().map(|(_, v)| v),
        PropertyKind::Relationship { .. } => None,
    }
}

impl<'a> View<'a> {
    fn prop(&self, name: &str) -> Option<&'a Property> {
        self.layers.iter().find_map(|l| l.property(name))
    }

    fn value(&self, name: &str) -> Option<&'a Value> {
        self.layers.iter().filter_map(|l| l.property(name)).find_map(attr_value)
    }

    fn meta(&self, name: &str) -> Option<&'a Value> {
        self.layers.iter().find_map(|l| l.meta(name))
    }

    fn type_name(&self) -> &'a str {
        self.layers.iter().map(|l| l.type_name.as_str()).find(|t| !t.is_empty()).unwrap_or("")
    }

    fn defined(&self) -> bool {
        self.layers.iter().any(|l| l.specifier == Specifier::Def)
    }

    fn token(&self, name: &str) -> Option<&'a str> {
        match self.value(name)? {
            Value::Token(s) | Value::String(s) => Some(s.as_str()),
            _ => None,
        }
    }

    fn targets(&self, name: &str) -> Option<&'a [String]> {
        match &self.prop(name)?.kind {
            PropertyKind::Relationship { targets } => Some(targets.as_slice()),
            PropertyKind::Attribute { .. } => None,
        }
    }

    fn key(&self) -> Vec<usize> {
        self.layers.iter().map(|l| *l as *const Prim as usize).collect()
    }
}

struct Layer<'a> {
    index: HashMap<String, &'a Prim>,
    default_prim: String,
}

fn index_prims<'a>(prims: &'a [Prim], parent: &str, out: &mut HashMap<String, &'a Prim>, depth: usize) {
    if depth > MAX_DEPTH {
        return;
    }
    for p in prims {
        let path = format!("{parent}/{}", p.name);
        index_prims(&p.children, &path, out, depth + 1);
        out.entry(path).or_insert(p);
    }
}

/// An absolute prim or property path from one that may be relative to `anchor` (a prim path).
fn absolute(anchor: &str, path: &str) -> String {
    if path.starts_with('/') {
        return path.to_string();
    }
    let mut parts: Vec<&str> = anchor.split('/').filter(|s| !s.is_empty()).collect();
    for seg in path.split('/') {
        match seg {
            "" | "." => {}
            ".." => {
                parts.pop();
            }
            s => parts.push(s),
        }
    }
    format!("/{}", parts.join("/"))
}

impl<'a> Layer<'a> {
    fn expand(&self, prim: &'a Prim, out: &mut Vec<&'a Prim>, notes: &mut Vec<String>) {
        if out.len() >= MAX_ARCS || out.iter().any(|p| std::ptr::eq(*p, prim)) {
            return;
        }
        out.push(prim);
        for arc in ["inherits", "references", "payload", "specializes"] {
            let Some(Value::References(refs)) = prim.meta(arc) else { continue };
            for r in refs {
                if arc == "payload" {
                    note(notes, "payloads were not loaded");
                    continue;
                }
                if !r.asset.is_empty() {
                    note(notes, format!("references to other files were not followed ({})", r.asset));
                    continue;
                }
                let target = if r.prim.is_empty() { format!("/{}", self.default_prim) } else { r.prim.clone() };
                match self.index.get(&target) {
                    Some(t) => self.expand(t, out, notes),
                    None => note(notes, format!("a reference names missing prim {target}")),
                }
            }
        }
    }

    fn view(&self, path: &str, notes: &mut Vec<String>) -> Option<View<'a>> {
        let prim = *self.index.get(path)?;
        let mut layers = Vec::new();
        self.expand(prim, &mut layers, notes);
        Some(View { name: prim.name.clone(), path: path.to_string(), layers })
    }

    fn children(&self, view: &View<'a>, notes: &mut Vec<String>) -> Vec<View<'a>> {
        let mut out: Vec<View<'a>> = Vec::new();
        for l in &view.layers {
            for c in &l.children {
                let i = match out.iter().position(|v| v.name == c.name) {
                    Some(i) => i,
                    None => {
                        out.push(View { name: c.name.clone(), path: format!("{}/{}", view.path, c.name), layers: Vec::new() });
                        out.len() - 1
                    }
                };
                let mut layers = std::mem::take(&mut out[i].layers);
                self.expand(c, &mut layers, notes);
                out[i].layers = layers;
            }
        }
        out
    }
}

fn vec3(v: &Value) -> Option<Vec3> {
    match v {
        Value::Float3(a) => Some(Vec3::new(a[0], a[1], a[2])),
        Value::Double3(a) => Some(Vec3::new(a[0] as f32, a[1] as f32, a[2] as f32)),
        Value::Float(f) | Value::Half(f) => Some(Vec3::splat(*f)),
        Value::Double(d) => Some(Vec3::splat(*d as f32)),
        _ => None,
    }
}

fn scalar(v: &Value) -> Option<f32> {
    match v {
        Value::Float(f) | Value::Half(f) => Some(*f),
        Value::Double(d) => Some(*d as f32),
        Value::Int(i) => Some(*i as f32),
        _ => None,
    }
}

fn rotation(axes: &str, deg: Vec3) -> Mat4 {
    let mut m = Mat4::IDENTITY;
    for c in axes.chars() {
        let r = match c {
            'X' => Mat4::rotation_x(deg.x.to_radians()),
            'Y' => Mat4::rotation_y(deg.y.to_radians()),
            _ => Mat4::rotation_z(deg.z.to_radians()),
        };
        m = r * m;
    }
    m
}

/// The matrix of one xformOp, or `None` when its kind or value is not understood.
fn op_matrix(kind: &str, v: &Value) -> Option<Mat4> {
    Some(match kind {
        "translate" => Mat4::translation(vec3(v)?),
        "scale" => Mat4::scale(vec3(v)?),
        "rotateX" => Mat4::rotation_x(scalar(v)?.to_radians()),
        "rotateY" => Mat4::rotation_y(scalar(v)?.to_radians()),
        "rotateZ" => Mat4::rotation_z(scalar(v)?.to_radians()),
        "rotateXYZ" | "rotateXZY" | "rotateYXZ" | "rotateYZX" | "rotateZXY" | "rotateZYX" => rotation(&kind[6..], vec3(v)?),
        "orient" => match v {
            Value::Float4(q) => Quat::new(q[0], q[1], q[2], q[3]).normalize().to_mat4(),
            Value::DoubleArray(q) if q.len() == 4 => Quat::new(q[0] as f32, q[1] as f32, q[2] as f32, q[3] as f32).normalize().to_mat4(),
            _ => return None,
        },
        "transform" => match v {
            Value::Matrix4d(m) => Mat4::from_cols_array(&m.map(|x| x as f32)),
            _ => return None,
        },
        _ => return None,
    })
}

/// The local transform of a prim from its xformOpOrder, and whether it resets the parent's transform.
fn local_transform(view: &View, notes: &mut Vec<String>) -> (Mat4, bool) {
    let Some(Value::TokenArray(order)) = view.value("xformOpOrder") else { return (Mat4::IDENTITY, false) };
    let mut m = Mat4::IDENTITY;
    let mut reset = false;
    for op in order {
        if op == "!resetXformStack!" {
            m = Mat4::IDENTITY;
            reset = true;
            continue;
        }
        let (invert, name) = match op.strip_prefix("!invert!") {
            Some(n) => (true, n),
            None => (false, op.as_str()),
        };
        let kind = name.strip_prefix("xformOp:").and_then(|k| k.split(':').next()).unwrap_or("");
        let Some(mut x) = view.value(name).and_then(|v| op_matrix(kind, v)) else {
            note(notes, format!("transform operation {name} could not be read and was left out"));
            continue;
        };
        if invert {
            x = x.inverse().unwrap_or(Mat4::IDENTITY);
        }
        m = m * x;
    }
    if !m.m.iter().flatten().all(|v| v.is_finite()) {
        note(notes, "a prim's transform was not finite and was replaced by the identity");
        m = Mat4::IDENTITY;
    }
    (m, reset)
}

fn unit_of(mpu: f64) -> Option<LengthUnit> {
    [LengthUnit::Millimetre, LengthUnit::Centimetre, LengthUnit::Metre, LengthUnit::Inch, LengthUnit::Foot]
        .into_iter()
        .find(|u| ((u.to_metres() - mpu) / mpu).abs() < 1e-6)
}

struct Reader<'a, 'b> {
    layer: Layer<'a>,
    assets: &'b Assets<'b>,
    watch: &'b Watch,
    scene: RawScene,
    notes: Vec<String>,
    uv_names: Vec<String>,
    materials: HashMap<String, Option<usize>>,
    colour_materials: HashMap<[u32; 4], usize>,
    textures: HashMap<(String, u8, u32, &'static str), usize>,
    images: HashMap<String, Option<String>>,
    meshes: HashMap<(Vec<usize>, Option<String>), Vec<usize>>,
    mesh_total: usize,
    mesh_done: usize,
}

const SKIPPED: [&str; 11] = [
    "Points",
    "NurbsCurves",
    "HermiteCurves",
    "NurbsPatch",
    "PointInstancer",
    "TetMesh",
    "Volume",
    "Sphere",
    "Cube",
    "Cylinder",
    "Cone",
];

impl<'a> Reader<'a, '_> {
    fn uv_set(&mut self, name: &str) -> u32 {
        match self.uv_names.iter().position(|n| n == name) {
            Some(i) => i as u32,
            None => {
                self.uv_names.push(name.to_string());
                (self.uv_names.len() - 1) as u32
            }
        }
    }

    fn binding(&mut self, view: &View<'a>) -> Option<String> {
        for rel in ["material:binding", "material:binding:full", "material:binding:preview"] {
            if let Some(t) = view.targets(rel).and_then(|t| t.first()) {
                return Some(absolute(&view.path, t));
            }
        }
        if view.layers.iter().any(|l| l.properties.iter().any(|p| p.name.starts_with("material:binding:collection"))) {
            note(&mut self.notes, "collection-based material bindings were not followed");
        }
        None
    }

    fn visit(&mut self, view: View<'a>, parent: Option<usize>, parent_world: Mat4, binding: Option<String>, depth: usize) -> Result<()> {
        if depth > MAX_DEPTH {
            note(&mut self.notes, format!("prims nested deeper than {MAX_DEPTH} levels were left out"));
            return Ok(());
        }
        if !view.defined() || matches!(view.meta("active"), Some(Value::Bool(false))) {
            return Ok(());
        }
        if view.token("visibility") == Some("invisible") {
            note(&mut self.notes, "invisible prims were left out");
            return Ok(());
        }
        if matches!(view.token("purpose"), Some("guide") | Some("proxy")) {
            return Ok(());
        }
        let ty = view.type_name();
        match ty {
            "Material" | "Shader" | "NodeGraph" | "GeomSubset" | "Skeleton" | "SkelAnimation" | "BlendShape" => return Ok(()),
            "Camera" => {
                note(&mut self.notes, "cameras in the file were ignored");
                return Ok(());
            }
            t if t.ends_with("Light") || t == "LightFilter" => {
                note(&mut self.notes, "lights in the file were ignored");
                return Ok(());
            }
            t if SKIPPED.contains(&t) || t == "Capsule" || t == "Plane" => {
                note(&mut self.notes, format!("{t} prims were skipped (only meshes and basis curves are read)"));
                return Ok(());
            }
            "SkelRoot" => note(&mut self.notes, "skinned meshes were read in their rest pose"),
            _ => {}
        }
        let binding = self.binding(&view).or(binding);
        let (local, reset) = local_transform(&view, &mut self.notes);
        let transform = if reset { parent_world.inverse().unwrap_or(Mat4::IDENTITY) * local } else { local };
        let world = parent_world * transform;
        let mut node = RawNode { name: view.name.clone(), parent, transform, meshes: Vec::new() };
        if ty == "Mesh" {
            node.meshes = self.mesh(&view, binding.as_deref())?;
        } else if ty == "BasisCurves" {
            node.meshes = self.curves(&view)?;
            if let (Some(&m), Some(mat)) = (node.meshes.first(), binding.as_deref().and_then(|b| self.material(b))) {
                self.scene.meshes[m].material = Some(mat);
            }
        }
        self.scene.nodes.push(node);
        let me = self.scene.nodes.len() - 1;
        for child in self.layer.children(&view, &mut self.notes) {
            self.visit(child, Some(me), world, binding.clone(), depth + 1)?;
        }
        Ok(())
    }

    fn colour_material(&mut self, c: [f32; 4]) -> usize {
        let key = c.map(f32::to_bits);
        if let Some(&i) = self.colour_materials.get(&key) {
            return i;
        }
        self.scene.materials.push(RawMaterial {
            name: "Display colour".into(),
            base_colour: [c[0], c[1], c[2]],
            opacity: c[3],
            ..RawMaterial::default()
        });
        let i = self.scene.materials.len() - 1;
        self.colour_materials.insert(key, i);
        i
    }
}

/// Drops nodes with no mesh at or below them (material scopes, emptied camera and light groups).
fn prune(scene: &mut RawScene) {
    let n = scene.nodes.len();
    let mut keep: Vec<bool> = scene.nodes.iter().map(|x| !x.meshes.is_empty()).collect();
    for i in (0..n).rev() {
        if let Some(p) = scene.nodes[i].parent.filter(|&p| p < i && keep[i]) {
            keep[p] = true;
        }
    }
    if keep.iter().all(|&k| k) {
        return;
    }
    let mut map = vec![usize::MAX; n];
    let mut kept = Vec::with_capacity(n);
    for (i, node) in std::mem::take(&mut scene.nodes).into_iter().enumerate() {
        if keep[i] {
            map[i] = kept.len();
            kept.push(RawNode { parent: node.parent.map(|p| map[p]).filter(|&p| p != usize::MAX), ..node });
        }
    }
    scene.nodes = kept;
}

/// Reads a stage into a raw scene.
pub fn raw_from_stage(stage: &Stage, name: &str, assets: &Assets<'_>, watch: &Watch) -> Result<RawScene> {
    watch.step(Step::Reading, 0.0)?;
    let mut index = HashMap::new();
    index_prims(&stage.roots, "", &mut index, 0);
    let default_prim = match stage.meta("defaultPrim") {
        Some(Value::Token(s) | Value::String(s)) => s.trim_start_matches('/').to_string(),
        _ => String::new(),
    };
    let mut notes = Vec::new();
    if let Some(Value::StringArray(n)) = stage.meta(READ_NOTES) {
        notes.extend(n.iter().cloned());
    }
    if matches!(stage.meta("subLayers"), Some(Value::AssetArray(a)) if !a.is_empty()) {
        note(&mut notes, "sublayers were not loaded");
    }
    let mut scene = RawScene::named(name);
    let mut scale = 1.0f32;
    if let Some(mpu) = stage.meta("metersPerUnit").and_then(scalar).map(f64::from).filter(|v| v.is_finite() && *v > 0.0) {
        match unit_of(mpu) {
            Some(u) => scene.unit = Some(u),
            None => {
                scene.unit = Some(LengthUnit::Metre);
                scale = mpu as f32;
                note(&mut notes, format!("metersPerUnit {mpu} has no matching unit; the scene was scaled to metres"));
            }
        }
    }
    if let Some(Value::Token(a) | Value::String(a)) = stage.meta("upAxis") {
        match a.as_str() {
            "Y" | "y" => scene.up_axis = Some(UpAxis::Y),
            "Z" | "z" => scene.up_axis = Some(UpAxis::Z),
            other => note(&mut notes, format!("upAxis {other:?} is not Y or Z and was ignored")),
        }
    }
    let layer = Layer { index, default_prim };
    let mesh_total = layer.index.values().filter(|p| p.type_name == "Mesh").count();
    let mut r = Reader {
        layer,
        assets,
        watch,
        scene,
        notes,
        uv_names: Vec::new(),
        materials: HashMap::new(),
        colour_materials: HashMap::new(),
        textures: HashMap::new(),
        images: HashMap::new(),
        meshes: HashMap::new(),
        mesh_total,
        mesh_done: 0,
    };
    let root_scale = Mat4::scale(Vec3::splat(scale));
    for root in &stage.roots {
        let path = format!("/{}", root.name);
        let Some(view) = r.layer.view(&path, &mut r.notes) else { continue };
        let first = r.scene.nodes.len();
        r.visit(view, None, Mat4::IDENTITY, None, 0)?;
        if scale != 1.0 {
            if let Some(n) = r.scene.nodes.get_mut(first) {
                n.transform = root_scale * n.transform;
            }
        }
    }
    let mut scene = r.scene;
    prune(&mut scene);
    scene.warnings.extend(r.notes);
    if scene.meshes.is_empty() {
        let overs = !stage.roots.is_empty() && stage.roots.iter().all(|p| p.specifier != Specifier::Def);
        scene.warnings.push(if overs {
            "the stage holds no mesh FormShot can draw: its root prims are overs or classes, which only change prims another layer defines".into()
        } else {
            "the stage holds no mesh FormShot can draw".into()
        });
    }
    watch.step(Step::Reading, 1.0)?;
    Ok(scene)
}
