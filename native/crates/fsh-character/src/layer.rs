//! The base layer some bodies of the base mesh pack wear: part of the body's surface, drawn as opaque cloth and never
//! as skin. Nothing takes it off.

use std::collections::{BTreeMap, BTreeSet};
use std::path::Path;

use frg_basemesh::{BaseMesh, Part};
use frg_core::Mesh;
use serde_json::Value;

use crate::read;

/// The bodies that are never shown without their base layer; a pack that does not mark it is refused.
const DRESSED: [&str; 2] = ["body-female-stylized", "body-female-primitive-stylized"];

pub struct Layer {
    /// Linear sRGB.
    pub colour: [f32; 3],
    /// Per part of the mesh, the triangles that are the layer.
    pub triangles: Vec<BTreeSet<u32>>,
}

fn in_set(part: &Part, level: u32, set: Option<u16>) -> Result<BTreeSet<u32>, String> {
    let faces = part.at_level(level, &[])?;
    let mut out = BTreeSet::new();
    let mut at = 0u32;
    for (f, size) in faces.sizes.iter().enumerate() {
        let count = size.saturating_sub(2);
        if set.is_none_or(|s| faces.face_sets.get(f) == Some(&s)) {
            out.extend(at..at + count);
        }
        at += count;
    }
    Ok(out)
}

pub fn layer(pack: &Path, mesh: &BaseMesh, level: u32) -> Result<Option<Layer>, String> {
    let index: Value = serde_json::from_slice(&read(&pack.join("index.json"))?).map_err(|e| format!("the base mesh list does not read ({e})"))?;
    let row = index["entries"].as_array().and_then(|l| l.iter().find(|r| r["id"] == mesh.id.as_str())).unwrap_or(&Value::Null);
    let missing = || format!("{} wears a base layer that this Human base meshes pack does not have; update the pack", mesh.name);
    if row["base_layer"] != true {
        return if DRESSED.contains(&mesh.id.as_str()) { Err(missing()) } else { Ok(None) };
    }
    let parts = row["base_layer_parts"].as_object().ok_or_else(missing)?;
    let tint = &row["base_layer_color"];
    let colour = [0, 1, 2].map(|k| tint[k].as_f64().map(|v| v as f32));
    let [Some(r), Some(g), Some(b)] = colour else { return Err(missing()) };
    if parts.is_empty() || parts.keys().any(|k| !mesh.parts.iter().any(|p| p.name == *k)) {
        return Err(missing());
    }
    let triangles = mesh
        .parts
        .iter()
        .map(|p| match parts.get(&p.name) {
            None => Ok(BTreeSet::new()),
            Some(set) => {
                let set = if set.is_null() { None } else { Some(set.as_u64().and_then(|s| u16::try_from(s).ok()).ok_or_else(missing)?) };
                let found = in_set(p, level, set)?;
                if found.is_empty() { Err(missing()) } else { Ok(found) }
            }
        })
        .collect::<Result<_, String>>()?;
    Ok(Some(Layer { colour: [r, g, b], triangles }))
}

/// The triangles of `mesh` that `keep` names, with only the points they use.
pub fn only(mesh: &Mesh, name: &str, keep: impl Fn(u32) -> bool) -> Mesh {
    let mut of: BTreeMap<u32, u32> = BTreeMap::new();
    let mut used: Vec<usize> = Vec::new();
    let mut indices = Vec::new();
    for (_, t) in mesh.indices.as_chunks::<3>().0.iter().enumerate().filter(|(f, _)| keep(*f as u32)) {
        for v in t {
            indices.push(*of.entry(*v).or_insert_with(|| {
                used.push(*v as usize);
                used.len() as u32 - 1
            }));
        }
    }
    let mut out = Mesh { name: name.into(), indices, ..Mesh::default() };
    out.positions = used.iter().map(|v| mesh.positions[*v]).collect();
    out.normals = used.iter().filter_map(|v| mesh.normals.get(*v).copied()).collect();
    out.uvs = used.iter().filter_map(|v| mesh.uvs.get(*v).copied()).collect();
    out.skin = mesh.skin.clone();
    for set in &mut out.skin {
        set.joints = used.iter().map(|v| set.joints[*v]).collect();
        set.weights = used.iter().map(|v| set.weights[*v]).collect();
    }
    out
}
