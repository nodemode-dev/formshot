use crate::error::{EngineError, Result};
use crate::util::{base64, num};
use fsh_core::sampler::hash_bytes;
use fsh_core::{DocKey, MeshKey, NodeId, Rgb};
use fsh_scene::{Document, Editor, Mesh, NodeKind};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::sync::Arc;

/// What `scene.meshes` last reported: a fingerprint of the instance list, the meshes it named with the revision at
/// which each last changed, and the scene revision. The revision moves only when that content changes.
#[derive(Default)]
pub(crate) struct MeshView {
    print: Option<u64>,
    revision: u64,
    meshes: BTreeMap<u64, (Arc<Mesh>, u64)>,
}

fn display_colour(c: Rgb) -> Value {
    let s = c.to_srgb();
    Value::Array(s.iter().map(|x| num(x.clamp(0.0, 1.0))).collect())
}

fn walk(ed: &Editor, id: NodeId, out: &mut Vec<Value>, used: &mut BTreeMap<u64, Arc<Mesh>>) {
    let doc = ed.document();
    let Some(n) = doc.node(id) else { return };
    if let NodeKind::Part { mesh, material } = &n.kind {
        if let Some(m) = doc.mesh(*mesh) {
            used.insert(mesh.raw(), Arc::clone(m));
            let world = doc.world_transform(id).map(|t| t.m.m).unwrap_or([[0.0; 4]; 4]);
            let material = *material;
            let params = material.and_then(|k| doc.material(k)).map(|m| m.params).unwrap_or_default();
            let colour = display_colour(n.colour.unwrap_or(params.base_color));
            let (metalness, roughness) = (num(params.base_metalness.clamp(0.0, 1.0)), num(params.specular_roughness.clamp(0.0, 1.0)));
            let sel = ed.selection().nodes();
            out.push(json!({
                "node": id.raw().to_string(),
                "mesh": mesh.raw().to_string(),
                "world": world.iter().flatten().map(|x| num(*x)).collect::<Vec<_>>(),
                "material": material.map(|k| Value::String(k.raw().to_string())).unwrap_or(Value::Null),
                "color": colour,
                "metalness": metalness,
                "roughness": roughness,
                "material_params": {"base_color": colour, "metalness": metalness, "roughness": roughness},
                "visible": doc.is_visible(id),
                "selected": sel.iter().any(|s| doc.is_same_or_ancestor(*s, id)),
            }));
        }
    }
    for c in &n.children {
        walk(ed, *c, out, used);
    }
}

fn le_f32(values: impl Iterator<Item = f32>) -> String {
    let bytes: Vec<u8> = values.flat_map(f32::to_le_bytes).collect();
    base64(&bytes)
}

/// `{key, vertices, indices, positions_b64, normals_b64, indices_b64}`: little-endian f32 xyz positions and normals
/// (computed when the mesh has none) and u32 indices.
pub(crate) fn mesh_data(doc: &Document, key: u64) -> Result<Value> {
    let mesh = doc
        .mesh(MeshKey::from_raw(key))
        .ok_or_else(|| EngineError::Scene { code: "unknown_mesh", message: format!("no mesh {key}") })?;
    let computed;
    let m: &Mesh = if mesh.normals.len() == mesh.positions.len() {
        mesh
    } else {
        let mut c = (**mesh).clone();
        c.compute_normals();
        computed = c;
        &computed
    };
    let indices: Vec<u8> = m.indices.iter().flat_map(|i| i.to_le_bytes()).collect();
    Ok(json!({
        "key": key.to_string(),
        "vertices": m.positions.len(),
        "indices": m.indices.len(),
        "positions_b64": le_f32(m.positions.iter().flat_map(|p| [p.x, p.y, p.z])),
        "normals_b64": le_f32(m.normals.iter().flat_map(|n| [n.x, n.y, n.z])),
        "indices_b64": base64(&indices),
    }))
}

impl MeshView {
    /// `{meshes, instances, revision}` for every part, hidden ones included with `visible: false`.
    pub(crate) fn listing(&mut self, ed: &Editor) -> Value {
        let mut instances = Vec::new();
        let mut used = BTreeMap::new();
        for r in ed.document().roots() {
            walk(ed, *r, &mut instances, &mut used);
        }
        let instances = Value::Array(instances);
        let print = hash_bytes(instances.to_string().as_bytes());
        let same_meshes = used.len() == self.meshes.len()
            && used.iter().all(|(k, m)| self.meshes.get(k).is_some_and(|(old, _)| Arc::ptr_eq(old, m)));
        if self.print != Some(print) || !same_meshes {
            self.revision += 1;
            let rev = self.revision;
            let old = std::mem::take(&mut self.meshes);
            self.meshes = used
                .into_iter()
                .map(|(k, m)| {
                    let r = match old.get(&k) {
                        Some((o, r)) if Arc::ptr_eq(o, &m) => *r,
                        _ => rev,
                    };
                    (k, (m, r))
                })
                .collect();
            self.print = Some(print);
        }
        let meshes: Vec<Value> = self
            .meshes
            .iter()
            .map(|(k, (m, r))| json!({"key": k.to_string(), "vertices": m.vertex_count(), "triangles": m.triangle_count(), "revision": r}))
            .collect();
        json!({"meshes": meshes, "instances": instances, "revision": self.revision})
    }
}
