//! An export scene as a USD stage: Xforms, Meshes, Materials with a preview surface and an OpenPBR MaterialX shader,
//! cameras and lights, and the AR conventions for USDZ (0.12.0).

#[path = "build_material.rs"]
mod material;

use super::{Files, Prim, Property, PropertyKind, Reference, Specifier, Stage, Value};
use crate::error::{IoError, Result};
use crate::export::{ExportCamera, ExportLight, ExportLightKind, ExportMaterial, ExportMesh, ExportScene};
use fsh_core::{Mat4, Vec3};
use std::collections::{HashMap, HashSet};

/// USD writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct UsdOptions {
    /// AR conventions for USDZ: metres, Y up, the product standing on the ground centred at the origin, shared meshes
    /// as instanced prototypes, preview surface materials only.
    pub ar: bool,
}

/// Radius in metres of the sphere a point or spot light is written as (with `treatAsPoint`).
pub const POINT_LIGHT_RADIUS: f32 = 0.01;

/// Triangles above which an AR mesh without UVs and with a plain colour material is coloured by `displayColor`.
pub const AR_DENSE_TRIANGLES: usize = 40_000;

/// Clip range a camera gets when its own is not usable: 1 mm to 100 km.
pub const DEFAULT_CLIPPING: [f32; 2] = [0.001, 100_000.0];

#[derive(Default)]
pub(super) struct Names(HashSet<String>);

impl Names {
    pub(super) fn take(&mut self, name: &str) -> bool {
        self.0.insert(name.to_string())
    }

    pub(super) fn unique(&mut self, base: &str) -> String {
        let base = identifier(base, "Prim");
        if self.take(&base) {
            return base;
        }
        let mut n = 1;
        loop {
            let candidate = format!("{base}_{n}");
            if self.take(&candidate) {
                return candidate;
            }
            n += 1;
        }
    }
}

/// A valid USD identifier from a display name: other characters become underscores, a leading digit gets one before
/// it, and an empty name becomes `fallback`.
pub(super) fn identifier(name: &str, fallback: &str) -> String {
    let mut s: String = name.trim().chars().map(|c| if c.is_ascii_alphanumeric() || c == '_' { c } else { '_' }).collect();
    if s.trim_matches('_').is_empty() {
        s = fallback.to_string();
    }
    if s.starts_with(|c: char| c.is_ascii_digit()) {
        s.insert(0, '_');
    }
    s
}

pub(super) fn attr(name: &str, ty: &str, v: Value) -> Property {
    Property {
        name: name.into(),
        kind: PropertyKind::Attribute {
            type_name: ty.into(),
            value: Some(v),
            samples: Vec::new(),
            connections: Vec::new(),
            uniform: false,
            custom: false,
        },
        metadata: Vec::new(),
    }
}

pub(super) fn uniform(name: &str, ty: &str, v: Value) -> Property {
    let mut p = attr(name, ty, v);
    if let PropertyKind::Attribute { uniform, .. } = &mut p.kind {
        *uniform = true;
    }
    p
}

pub(super) fn output(name: &str, ty: &str) -> Property {
    let mut p = attr(name, ty, Value::Bool(false));
    if let PropertyKind::Attribute { value, .. } = &mut p.kind {
        *value = None;
    }
    p
}

pub(super) fn connect(name: &str, ty: &str, target: String) -> Property {
    let mut p = output(name, ty);
    if let PropertyKind::Attribute { connections, .. } = &mut p.kind {
        connections.push(target);
    }
    p
}

pub(super) fn with_meta(mut p: Property, key: &str, v: Value) -> Property {
    p.metadata.push((key.into(), v));
    p
}

fn rel(name: &str, target: String) -> Property {
    Property { name: name.into(), kind: PropertyKind::Relationship { targets: vec![target] }, metadata: Vec::new() }
}

fn api(prim: &mut Prim, schema: &str) {
    match prim.metadata.iter_mut().find(|(n, _)| n == "apiSchemas") {
        Some((_, Value::TokenArray(a))) => a.push(schema.into()),
        _ => prim.metadata.push(("apiSchemas".into(), Value::TokenArray(vec![schema.into()]))),
    }
}

fn finite(v: f32, fallback: f32) -> f32 {
    if v.is_finite() {
        v
    } else {
        fallback
    }
}

fn transform(prim: &mut Prim, local: &[f32; 16]) {
    if Mat4::from_cols_array(local) == Mat4::IDENTITY {
        return;
    }
    let m: [f64; 16] = local.map(|v| finite(v, 0.0) as f64);
    prim.properties.push(attr("xformOp:transform", "matrix4d", Value::Matrix4d(m)));
    prim.properties.push(uniform("xformOpOrder", "token[]", Value::TokenArray(vec!["xformOp:transform".into()])));
}

/// How a mesh prim is coloured in AR when it is dense, has no UVs and wears a plain colour.
#[derive(Clone, Copy, PartialEq, Eq, Hash)]
enum Dense {
    No,
    Constant,
    Vertex,
}

fn mesh_prim(name: &str, mesh: &ExportMesh, mat: Option<&ExportMaterial>, dense: Dense) -> Prim {
    let mut p = Prim::new("Mesh", name);
    let n = mesh.positions.len();
    let tris = mesh.indices.len() / 3;
    let (mut lo, mut hi) = ([f32::INFINITY; 3], [f32::NEG_INFINITY; 3]);
    for q in &mesh.positions {
        for k in 0..3 {
            if q[k].is_finite() {
                lo[k] = lo[k].min(q[k]);
                hi[k] = hi[k].max(q[k]);
            }
        }
    }
    if lo[0] > hi[0] {
        (lo, hi) = ([0.0; 3], [0.0; 3]);
    }
    let vertex = |p: Property| with_meta(p, "interpolation", Value::Token("vertex".into()));
    p.properties.push(attr("extent", "float3[]", Value::Float3Array(vec![lo, hi])));
    p.properties.push(attr("faceVertexCounts", "int[]", Value::IntArray(vec![3; tris])));
    p.properties.push(attr(
        "faceVertexIndices",
        "int[]",
        Value::IntArray(mesh.indices[..tris * 3].iter().map(|&i| i.min(i32::MAX as u32) as i32).collect()),
    ));
    p.properties.push(attr("points", "point3f[]", Value::Float3Array(mesh.positions.clone())));
    if mesh.normals.len() == n && n > 0 {
        p.properties.push(vertex(attr("normals", "normal3f[]", Value::Float3Array(mesh.normals.clone()))));
    }
    for (k, set) in mesh.uvs.iter().enumerate().filter(|(_, s)| s.len() == n && n > 0) {
        let name = if k == 0 { "primvars:st".to_string() } else { format!("primvars:st{k}") };
        p.properties.push(vertex(attr(&name, "texCoord2f[]", Value::Float2Array(set.clone()))));
    }
    let base = mat.map(|m| m.base_colour).unwrap_or([0.8, 0.8, 0.8, 1.0]);
    let colours: Option<Vec<[f32; 4]>> = match dense {
        Dense::Vertex => Some(mesh.colours.iter().map(|c| [c[0] * base[0], c[1] * base[1], c[2] * base[2], c[3] * base[3]]).collect()),
        _ if mesh.colours.len() == n && n > 0 => Some(mesh.colours.clone()),
        _ => None,
    };
    if let Some(c) = colours {
        p.properties.push(vertex(attr("primvars:displayColor", "color3f[]", Value::Float3Array(c.iter().map(|c| [c[0], c[1], c[2]]).collect()))));
        if c.iter().any(|c| c[3] < 1.0) {
            p.properties.push(vertex(attr("primvars:displayOpacity", "float[]", Value::FloatArray(c.iter().map(|c| c[3]).collect()))));
        }
    } else if dense == Dense::Constant {
        let constant = |p: Property| with_meta(p, "interpolation", Value::Token("constant".into()));
        p.properties.push(constant(attr("primvars:displayColor", "color3f[]", Value::Float3Array(vec![[base[0], base[1], base[2]]]))));
        if base[3] < 1.0 {
            p.properties.push(constant(attr("primvars:displayOpacity", "float[]", Value::FloatArray(vec![base[3]]))));
        }
    }
    p.properties.push(uniform("doubleSided", "bool", Value::Bool(mat.is_some_and(|m| m.double_sided))));
    p.properties.push(uniform("subdivisionScheme", "token", Value::Token("none".into())));
    p
}

fn camera_prim(name: &str, c: &ExportCamera) -> Prim {
    let mut p = Prim::new("Camera", name);
    let aspect = if c.aspect.is_finite() && c.aspect > 0.0 { c.aspect } else { 1.5 };
    let near = if c.znear.is_finite() && c.znear > 0.0 { c.znear } else { DEFAULT_CLIPPING[0] };
    let far = if c.zfar.is_finite() && c.zfar > near { c.zfar } else { DEFAULT_CLIPPING[1].max(near * 2.0) };
    let (projection, v_ap, focal) = if c.orthographic {
        ("orthographic", 20.0 * finite(c.ymag, 1.0).abs().max(1e-6), 50.0 / 100.0)
    } else {
        let f = if c.focal_length_mm.is_finite() && c.focal_length_mm > 0.0 { c.focal_length_mm } else { 50.0 };
        let v = if c.yfov.is_finite() && c.yfov > 0.0 && c.yfov < std::f32::consts::PI {
            2.0 * f * (c.yfov * 0.5).tan()
        } else if c.sensor_height_mm > 0.0 {
            c.sensor_height_mm
        } else {
            24.0
        };
        ("perspective", v / 100.0, f / 100.0)
    };
    p.properties.push(attr("clippingRange", "float2", Value::Float2([near, far])));
    p.properties.push(attr("focalLength", "float", Value::Float(focal)));
    if c.focus_distance > 0.0 && c.f_stop > 0.0 && c.focus_distance.is_finite() && c.f_stop.is_finite() {
        p.properties.push(attr("focusDistance", "float", Value::Float(c.focus_distance)));
        p.properties.push(attr("fStop", "float", Value::Float(c.f_stop)));
    }
    p.properties.push(attr("horizontalAperture", "float", Value::Float(v_ap * aspect)));
    p.properties.push(attr("projection", "token", Value::Token(projection.into())));
    p.properties.push(attr("verticalAperture", "float", Value::Float(v_ap)));
    p
}

fn light_prim(name: &str, l: &ExportLight) -> Prim {
    let intensity = finite(l.intensity, 0.0).max(0.0);
    let area = std::f32::consts::PI * POINT_LIGHT_RADIUS * POINT_LIGHT_RADIUS;
    let (ty, value) = match l.kind {
        ExportLightKind::Point | ExportLightKind::Spot { .. } => ("SphereLight", intensity / area),
        ExportLightKind::Directional => ("DistantLight", intensity),
        ExportLightKind::Rect { .. } => ("RectLight", intensity),
        ExportLightKind::Disc { .. } => ("DiskLight", intensity),
    };
    let mut p = Prim::new(ty, name);
    p.properties.push(attr("inputs:color", "color3f", Value::Float3(l.colour.map(|c| finite(c, 1.0).max(0.0)))));
    p.properties.push(attr("inputs:intensity", "float", Value::Float(value)));
    match l.kind {
        ExportLightKind::Point => {
            p.properties.push(attr("inputs:radius", "float", Value::Float(POINT_LIGHT_RADIUS)));
            p.properties.push(attr("treatAsPoint", "bool", Value::Bool(true)));
        }
        ExportLightKind::Spot { inner, outer } => {
            api(&mut p, "ShapingAPI");
            let outer = finite(outer, 0.5).clamp(1e-4, std::f32::consts::FRAC_PI_2);
            let inner = finite(inner, 0.0).clamp(0.0, outer);
            p.properties.push(attr("inputs:radius", "float", Value::Float(POINT_LIGHT_RADIUS)));
            p.properties.push(attr("inputs:shaping:cone:angle", "float", Value::Float(outer.to_degrees())));
            p.properties.push(attr("inputs:shaping:cone:softness", "float", Value::Float((outer - inner) / outer)));
            p.properties.push(attr("treatAsPoint", "bool", Value::Bool(true)));
        }
        ExportLightKind::Directional => {
            p.properties.push(attr("inputs:angle", "float", Value::Float(0.53)));
            p.properties.push(attr("inputs:normalize", "bool", Value::Bool(true)));
        }
        ExportLightKind::Rect { width, height } => {
            p.properties.push(attr("inputs:height", "float", Value::Float(finite(height, 1.0).abs())));
            p.properties.push(attr("inputs:width", "float", Value::Float(finite(width, 1.0).abs())));
        }
        ExportLightKind::Disc { radius } => {
            p.properties.push(attr("inputs:radius", "float", Value::Float(finite(radius, 0.5).abs())));
        }
    }
    p
}

struct Builder<'a> {
    scene: &'a ExportScene,
    ar: bool,
    root_path: String,
    material_paths: Vec<String>,
    uses: Vec<usize>,
    prototypes: Vec<Prim>,
    proto_names: Names,
    proto_paths: HashMap<(usize, bool, Dense), String>,
    visited: Vec<bool>,
}

impl Builder<'_> {
    fn dense(&self, mesh: &ExportMesh, mat: Option<&ExportMaterial>) -> Dense {
        if !self.ar || !mesh.uvs.iter().all(|s| s.is_empty()) || mesh.indices.len() / 3 <= AR_DENSE_TRIANGLES {
            return Dense::No;
        }
        match mat {
            Some(m) if !material::plain(m) => Dense::No,
            _ if mesh.colours.len() == mesh.positions.len() && !mesh.colours.is_empty() => Dense::Vertex,
            _ => Dense::Constant,
        }
    }

    fn bind(&self, prim: &mut Prim, material: Option<usize>) {
        if let Some(path) = material.and_then(|m| self.material_paths.get(m)) {
            api(prim, "MaterialBindingAPI");
            prim.properties.push(rel("material:binding", path.clone()));
        }
    }

    fn geometry(&mut self, name: &str, mesh_index: usize, material: Option<usize>) -> Option<Prim> {
        let mesh = self.scene.meshes.get(mesh_index)?;
        let mat = material.and_then(|m| self.scene.materials.get(m));
        let dense = self.dense(mesh, mat);
        let bound = if dense == Dense::Vertex { None } else { material };
        if self.ar && self.uses.get(mesh_index).copied().unwrap_or(0) > 1 {
            let key = (mesh_index, mat.is_some_and(|m| m.double_sided), dense);
            let path = match self.proto_paths.get(&key) {
                Some(p) => p.clone(),
                None => {
                    let pname = self.proto_names.unique(&format!("{}_proto", identifier(&mesh.name, "Mesh")));
                    let mut proto = Prim::new("Xform", &pname);
                    proto.children.push(mesh_prim("Mesh", mesh, mat, dense));
                    self.prototypes.push(proto);
                    let path = format!("{}/Prototypes/{pname}", self.root_path);
                    self.proto_paths.insert(key, path.clone());
                    path
                }
            };
            let mut inst = Prim::new("Xform", name);
            inst.metadata.push(("instanceable".into(), Value::Bool(true)));
            inst.metadata.push(("references".into(), Value::References(vec![Reference { asset: String::new(), prim: path }])));
            self.bind(&mut inst, bound);
            return Some(inst);
        }
        let mut p = mesh_prim(name, mesh, mat, dense);
        self.bind(&mut p, bound);
        Some(p)
    }

    fn node(&mut self, index: usize, siblings: &mut Names, depth: usize) -> Option<Prim> {
        if depth > 1000 || *self.visited.get(index)? {
            return None;
        }
        self.visited[index] = true;
        let node = self.scene.nodes.get(index)?;
        let name = siblings.unique(&node.name);
        let mesh = node.mesh.filter(|&m| m < self.scene.meshes.len());
        let camera = node.camera.and_then(|c| self.scene.cameras.get(c));
        let light = if self.ar { None } else { node.light.and_then(|l| self.scene.lights.get(l)) };
        let own = mesh.is_some() as usize + camera.is_some() as usize + light.is_some() as usize;
        let mut prim = if own == 1 && node.children.is_empty() {
            if let Some(m) = mesh {
                self.geometry(&name, m, node.material)?
            } else if let Some(c) = camera {
                camera_prim(&name, c)
            } else {
                light_prim(&name, light?)
            }
        } else {
            let mut x = Prim::new("Xform", &name);
            let mut inner = Names::default();
            if let Some(m) = mesh {
                let n = inner.unique(&format!("{name}_geometry"));
                x.children.extend(self.geometry(&n, m, node.material));
            }
            if let Some(c) = camera {
                let n = inner.unique(&format!("{name}_camera"));
                x.children.push(camera_prim(&n, c));
            }
            if let Some(l) = light {
                let n = inner.unique(&format!("{name}_light"));
                x.children.push(light_prim(&n, l));
            }
            for &c in &node.children {
                if let Some(child) = self.node(c, &mut inner, depth + 1) {
                    x.children.push(child);
                }
            }
            x
        };
        let mut local = Vec::with_capacity(prim.properties.len() + 2);
        let mut head = Prim::default();
        transform(&mut head, &node.local);
        local.append(&mut head.properties);
        if !node.visible {
            local.push(attr("visibility", "token", Value::Token("invisible".into())));
        }
        local.append(&mut prim.properties);
        prim.properties = local;
        let mut data = vec![("formshotId".to_string(), Value::Int64(node.source_id.min(i64::MAX as u64) as i64))];
        if !node.metadata.is_empty() {
            data.push((
                "attributes".into(),
                Value::Dictionary(node.metadata.iter().map(|(k, v)| (k.clone(), Value::String(v.clone()))).collect()),
            ));
        }
        prim.metadata.push(("customData".into(), Value::Dictionary(data)));
        Some(prim)
    }
}

fn product_bounds(scene: &ExportScene) -> Option<([f32; 3], [f32; 3])> {
    let (mut lo, mut hi) = ([f32::INFINITY; 3], [f32::NEG_INFINITY; 3]);
    for n in scene.nodes.iter().filter(|n| n.visible) {
        let Some(mesh) = n.mesh.and_then(|m| scene.meshes.get(m)) else { continue };
        let w = Mat4::from_cols_array(&n.world);
        for p in &mesh.positions {
            let q = w.transform_point(Vec3::new(p[0], p[1], p[2]));
            for (k, v) in [q.x, q.y, q.z].into_iter().enumerate() {
                if v.is_finite() {
                    lo[k] = lo[k].min(v);
                    hi[k] = hi[k].max(v);
                }
            }
        }
    }
    (lo[0] <= hi[0]).then_some((lo, hi))
}

/// Builds the stage; returns it and the texture files it names by relative path.
pub fn stage_from_export(scene: &ExportScene, opts: &UsdOptions) -> Result<(Stage, Files)> {
    if scene.nodes.iter().enumerate().any(|(i, n)| n.parent.is_some_and(|p| p >= i)) {
        return Err(IoError::InvalidData("an export node comes before its parent".into()));
    }
    let root_name = identifier(&scene.name, "Root");
    let root_path = format!("/{root_name}");
    let mut root = Prim::new("Xform", &root_name);
    root.metadata.push(("kind".into(), Value::Token("component".into())));
    let mut top = Names::default();
    top.take("Materials");
    top.take("Prototypes");

    let mut mats = material::Materials::new(scene, opts.ar);
    let mut mat_names = Names::default();
    let mut scope = Prim::new("Scope", "Materials");
    let mut material_paths = Vec::with_capacity(scene.materials.len());
    for m in &scene.materials {
        let name = mat_names.unique(&m.name);
        let path = format!("{root_path}/Materials/{name}");
        scope.children.push(mats.prim(m, &name, &path));
        material_paths.push(path);
    }

    let mut uses = vec![0usize; scene.meshes.len()];
    for n in &scene.nodes {
        if let Some(u) = n.mesh.and_then(|m| uses.get_mut(m)) {
            *u += 1;
        }
    }
    let mut b = Builder {
        scene,
        ar: opts.ar,
        root_path: root_path.clone(),
        material_paths,
        uses,
        prototypes: Vec::new(),
        proto_names: Names::default(),
        proto_paths: HashMap::new(),
        visited: vec![false; scene.nodes.len()],
    };
    for (i, n) in scene.nodes.iter().enumerate() {
        if n.parent.is_none() {
            if let Some(p) = b.node(i, &mut top, 0) {
                root.children.push(p);
            }
        }
    }
    if opts.ar {
        if let Some((lo, hi)) = product_bounds(scene) {
            let t = [-(lo[0] + hi[0]) as f64 * 0.5, -lo[1] as f64, -(lo[2] + hi[2]) as f64 * 0.5];
            root.properties.push(attr("xformOp:translate", "double3", Value::Double3(t)));
            root.properties.push(uniform("xformOpOrder", "token[]", Value::TokenArray(vec!["xformOp:translate".into()])));
        }
    }
    if !b.prototypes.is_empty() {
        let mut protos = Prim::new("", "Prototypes");
        protos.specifier = Specifier::Class;
        protos.children = std::mem::take(&mut b.prototypes);
        root.children.push(protos);
    }
    if !scope.children.is_empty() {
        root.children.push(scope);
    }
    let mut layer_data = vec![("generator".to_string(), Value::String(scene.generator.clone()))];
    if !scene.copyright.is_empty() {
        layer_data.push(("copyright".into(), Value::String(scene.copyright.clone())));
    }
    let stage = Stage {
        metadata: vec![
            ("customLayerData".into(), Value::Dictionary(layer_data)),
            ("defaultPrim".into(), Value::Token(root_name)),
            ("doc".into(), Value::String(scene.name.clone())),
            ("metersPerUnit".into(), Value::Double(1.0)),
            ("upAxis".into(), Value::Token("Y".into())),
        ],
        roots: vec![root],
    };
    Ok((stage, mats.files))
}
