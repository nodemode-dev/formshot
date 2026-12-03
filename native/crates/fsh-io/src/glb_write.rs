use crate::error::{IoError, Result};
use crate::raw::{RawMaterial, RawScene};
use fsh_core::{Aabb, Mat4};
use serde_json::{json, Map, Value};
use std::collections::BTreeMap;

struct Bin {
    data: Vec<u8>,
    views: Vec<Value>,
    accessors: Vec<Value>,
}

impl Bin {
    fn push(&mut self, bytes: &[u8], target: u32, accessor: Value) -> usize {
        while !self.data.len().is_multiple_of(4) {
            self.data.push(0);
        }
        self.views.push(json!({"buffer": 0, "byteOffset": self.data.len(), "byteLength": bytes.len(), "target": target}));
        self.data.extend_from_slice(bytes);
        let mut a = accessor;
        a["bufferView"] = json!(self.views.len() - 1);
        self.accessors.push(a);
        self.accessors.len() - 1
    }

    fn floats(&mut self, v: &[f32], kind: &str, count: usize, extra: Option<(Vec<f32>, Vec<f32>)>) -> usize {
        let bytes: Vec<u8> = v.iter().flat_map(|f| f.to_le_bytes()).collect();
        let mut a = json!({"componentType": 5126, "count": count, "type": kind});
        if let Some((min, max)) = extra {
            a["min"] = json!(min);
            a["max"] = json!(max);
        }
        self.push(&bytes, 34962, a)
    }
}

fn material_json(m: &RawMaterial) -> (Value, Vec<&'static str>) {
    let mut used = Vec::new();
    let mut ext = Map::new();
    if m.transmission > 0.0 {
        ext.insert("KHR_materials_transmission".into(), json!({"transmissionFactor": m.transmission}));
        used.push("KHR_materials_transmission");
    }
    if m.ior != 1.5 {
        ext.insert("KHR_materials_ior".into(), json!({"ior": m.ior}));
        used.push("KHR_materials_ior");
    }
    if m.clearcoat > 0.0 {
        ext.insert(
            "KHR_materials_clearcoat".into(),
            json!({"clearcoatFactor": m.clearcoat, "clearcoatRoughnessFactor": m.clearcoat_roughness}),
        );
        used.push("KHR_materials_clearcoat");
    }
    if m.emissive_strength != 1.0 {
        ext.insert("KHR_materials_emissive_strength".into(), json!({"emissiveStrength": m.emissive_strength}));
        used.push("KHR_materials_emissive_strength");
    }
    if m.specular != 1.0 {
        ext.insert("KHR_materials_specular".into(), json!({"specularFactor": m.specular}));
        used.push("KHR_materials_specular");
    }
    let c = m.base_colour;
    let mut v = json!({
        "name": m.name,
        "pbrMetallicRoughness": {
            "baseColorFactor": [c[0], c[1], c[2], m.opacity],
            "metallicFactor": m.metallic,
            "roughnessFactor": m.roughness,
        },
        "emissiveFactor": m.emissive,
        "doubleSided": m.double_sided,
    });
    if m.opacity < 1.0 {
        v["alphaMode"] = json!("BLEND");
    }
    if !ext.is_empty() {
        v["extensions"] = Value::Object(ext);
    }
    (v, used)
}

/// Writes a raw scene as a binary glTF (values are written in the scene's own units).
pub fn write_glb(scene: &RawScene) -> Result<Vec<u8>> {
    let mut bin = Bin { data: Vec::new(), views: Vec::new(), accessors: Vec::new() };
    let mut prim_of: Vec<Option<Value>> = vec![None; scene.meshes.len()];
    for (i, m) in scene.meshes.iter().enumerate() {
        if m.instance_of.is_some() || m.indices.is_empty() {
            continue;
        }
        let n = m.positions.len();
        let b = Aabb::from_points(&m.positions);
        let flat: Vec<f32> = m.positions.iter().flat_map(|p| [p.x, p.y, p.z]).collect();
        let mut attrs = Map::new();
        attrs.insert("POSITION".into(), json!(bin.floats(&flat, "VEC3", n, Some((b.min.to_array().to_vec(), b.max.to_array().to_vec())))));
        if !m.normals.is_empty() {
            let f: Vec<f32> = m.normals.iter().flat_map(|p| [p.x, p.y, p.z]).collect();
            attrs.insert("NORMAL".into(), json!(bin.floats(&f, "VEC3", n, None)));
        }
        for (s, set) in m.uvs.iter().enumerate() {
            let f: Vec<f32> = set.iter().flat_map(|p| [p.x, 1.0 - p.y]).collect();
            attrs.insert(format!("TEXCOORD_{s}"), json!(bin.floats(&f, "VEC2", n, None)));
        }
        if !m.colours.is_empty() {
            let f: Vec<f32> = m.colours.iter().flat_map(|p| [p.x, p.y, p.z, p.w]).collect();
            attrs.insert("COLOR_0".into(), json!(bin.floats(&f, "VEC4", n, None)));
        }
        let ib: Vec<u8> = m.indices.iter().flat_map(|i| i.to_le_bytes()).collect();
        let ia = bin.push(&ib, 34963, json!({"componentType": 5125, "count": m.indices.len(), "type": "SCALAR"}));
        let mut p = json!({"attributes": Value::Object(attrs), "indices": ia, "mode": 4});
        if let Some(mat) = m.material.filter(|&x| x < scene.materials.len()) {
            p["material"] = json!(mat);
        }
        prim_of[i] = Some(p);
    }
    let prim = |mi: usize| -> Option<(Value, Mat4)> {
        let m = scene.meshes.get(mi)?;
        let (src, off) = m.instance_of.unwrap_or((mi, Mat4::IDENTITY));
        let mut p = prim_of.get(src)?.clone()?;
        match m.material.filter(|&x| x < scene.materials.len()) {
            Some(mat) => p["material"] = json!(mat),
            None => {
                if let Some(o) = p.as_object_mut() {
                    o.remove("material");
                }
            }
        }
        Some((p, off))
    };
    let mut meshes: Vec<Value> = Vec::new();
    let mut mesh_cache: BTreeMap<Vec<usize>, usize> = BTreeMap::new();
    let mut nodes: Vec<Value> = Vec::new();
    let mut children: Vec<Vec<usize>> = Vec::new();
    let mut gl_of: Vec<usize> = Vec::with_capacity(scene.nodes.len());
    let mut roots = Vec::new();
    for (i, n) in scene.nodes.iter().enumerate() {
        let mut node = json!({"name": n.name, "matrix": n.transform.to_cols_array()});
        let parts: Vec<(usize, Value, Mat4)> = n.meshes.iter().filter_map(|&mi| prim(mi).map(|(p, o)| (mi, p, o))).collect();
        let me = nodes.len();
        let mut extra_children = Vec::new();
        if !parts.is_empty() {
            if parts.iter().all(|(_, _, o)| *o == Mat4::IDENTITY) {
                let key: Vec<usize> = parts.iter().map(|(mi, _, _)| *mi).collect();
                let mesh = *mesh_cache.entry(key).or_insert_with(|| {
                    meshes.push(json!({"name": n.name, "primitives": parts.iter().map(|(_, p, _)| p.clone()).collect::<Vec<_>>()}));
                    meshes.len() - 1
                });
                node["mesh"] = json!(mesh);
            } else {
                for (k, (mi, p, o)) in parts.into_iter().enumerate() {
                    meshes.push(json!({"name": scene.meshes[mi].name, "primitives": [p]}));
                    extra_children.push(json!({"name": format!("{} {k}", n.name), "mesh": meshes.len() - 1, "matrix": o.to_cols_array()}));
                }
            }
        }
        nodes.push(node);
        children.push(Vec::new());
        for c in extra_children {
            nodes.push(c);
            children.push(Vec::new());
            let ci = nodes.len() - 1;
            children[me].push(ci);
        }
        gl_of.push(me);
        match n.parent {
            Some(p) if p < i => children[gl_of[p]].push(me),
            _ => roots.push(me),
        }
    }
    for (n, c) in nodes.iter_mut().zip(&children) {
        if !c.is_empty() {
            n["children"] = json!(c);
        }
    }
    let mut ext_used: Vec<&str> = Vec::new();
    let materials: Vec<Value> = scene
        .materials
        .iter()
        .map(|m| {
            let (v, used) = material_json(m);
            for u in used {
                if !ext_used.contains(&u) {
                    ext_used.push(u);
                }
            }
            v
        })
        .collect();
    while !bin.data.len().is_multiple_of(4) {
        bin.data.push(0);
    }
    let mut doc = json!({
        "asset": {"version": "2.0", "generator": format!("FormShot fsh-io {}", fsh_core::ENGINE_VERSION)},
        "scene": 0,
        "scenes": [{"name": scene.name, "nodes": roots}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "accessors": bin.accessors,
        "bufferViews": bin.views,
        "buffers": [{"byteLength": bin.data.len()}],
    });
    if !ext_used.is_empty() {
        doc["extensionsUsed"] = json!(ext_used);
    }
    let mut text = serde_json::to_vec(&doc).map_err(|e| IoError::Io(e.to_string()))?;
    while !text.len().is_multiple_of(4) {
        text.push(b' ');
    }
    let total = 12 + 8 + text.len() + 8 + bin.data.len();
    if total > u32::MAX as usize {
        return Err(IoError::Unsupported("a GLB larger than 4 GiB".into()));
    }
    let mut out = Vec::with_capacity(total);
    out.extend_from_slice(b"glTF");
    out.extend_from_slice(&2u32.to_le_bytes());
    out.extend_from_slice(&(total as u32).to_le_bytes());
    out.extend_from_slice(&(text.len() as u32).to_le_bytes());
    out.extend_from_slice(&0x4E4F_534Au32.to_le_bytes());
    out.extend_from_slice(&text);
    out.extend_from_slice(&(bin.data.len() as u32).to_le_bytes());
    out.extend_from_slice(&0x004E_4942u32.to_le_bytes());
    out.extend_from_slice(&bin.data);
    Ok(out)
}
