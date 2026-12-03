use std::collections::{BTreeMap, HashMap};
use std::sync::Arc;

use fsh_core::{Mat4, Rgb, Vec3};
use fsh_scene::{Command, Document, Editor, Mesh, MeshAdd, Trs};
use serde_json::{json, Value};

pub struct StagedMesh {
    pub revision: u64,
    pub mesh: Arc<Mesh>,
}

#[derive(Default)]
pub struct Mirror {
    meshes: HashMap<u64, StagedMesh>,
}

fn num(v: &Value) -> Option<f64> {
    v.as_f64().or_else(|| v.as_str().and_then(|s| s.parse().ok()))
}

fn key(v: &Value) -> Option<u64> {
    v.as_u64().or_else(|| v.as_str().and_then(|s| s.parse().ok()))
}

fn vec3(v: &Value) -> Option<Vec3> {
    let a = v.as_array()?;
    Some(Vec3::new(num(a.first()?)? as f32, num(a.get(1)?)? as f32, num(a.get(2)?)? as f32))
}

fn display_rgb(v: &Value) -> Option<Rgb> {
    let c = vec3(v)?;
    Some(Rgb::from_srgb([c.x.clamp(0.0, 1.0), c.y.clamp(0.0, 1.0), c.z.clamp(0.0, 1.0)]))
}

fn preset(type_id: &str) -> Value {
    match type_id {
        "metal" => json!({"base_metalness": 1.0, "specular_roughness": 0.25}),
        "glass" => json!({"transmission_weight": 1.0, "specular_roughness": 0.0, "specular_ior": 1.5}),
        "paint" => json!({"specular_roughness": 0.45, "coat_weight": 1.0, "coat_roughness": 0.05}),
        "plastic" => json!({"specular_roughness": 0.35}),
        "rubber" => json!({"specular_roughness": 0.8}),
        _ => json!({}),
    }
}

fn copy(out: &mut serde_json::Map<String, Value>, from: &Value, pairs: &[(&str, &str)]) {
    for (src, dst) in pairs {
        if let Some(v) = from.get(*src).filter(|v| !v.is_null()) {
            out.insert((*dst).to_string(), v.clone());
        }
    }
}

impl Mirror {
    pub fn has(&self, key: u64, revision: u64) -> bool {
        self.meshes.get(&key).is_some_and(|m| m.revision == revision)
    }

    pub fn stage(&mut self, key: u64, revision: u64, positions: &[f32], normals: &[f32], indices: &[u32]) -> Result<(), String> {
        let pts: Vec<Vec3> = positions.as_chunks::<3>().0.iter().map(|p| Vec3::new(p[0], p[1], p[2])).collect();
        let mut mesh = Mesh::new(format!("Mesh {key}"), pts, indices.to_vec()).map_err(|e| e.to_string())?;
        if normals.len() == positions.len() {
            mesh.normals = normals.as_chunks::<3>().0.iter().map(|n| Vec3::new(n[0], n[1], n[2])).collect();
        }
        self.meshes.insert(key, StagedMesh { revision, mesh: Arc::new(mesh) });
        Ok(())
    }

    pub fn forget_except(&mut self, keep: &[u64]) {
        self.meshes.retain(|k, _| keep.contains(k));
    }

    pub fn build(&self, listing: &Value, summary: &Value) -> Result<(Document, Vec<String>), String> {
        let mut notes = Vec::new();
        let title = summary.pointer("/document/title").and_then(Value::as_str).unwrap_or("Untitled");
        let doc = fsh_commands::build_template(None, title).map_err(|e| e.to_string())?;
        let mut ed = Editor::new(doc);
        let run = |ed: &mut Editor, name: &str, args: Value, notes: &mut Vec<String>| {
            if let Err(e) = ed.dispatch(name, args) {
                notes.push(format!("{name}: {e}"));
            }
        };
        let empty = Vec::new();
        let instances = listing.get("instances").and_then(Value::as_array).unwrap_or(&empty);
        let types: BTreeMap<u64, (String, String)> = summary
            .get("materials")
            .and_then(Value::as_array)
            .unwrap_or(&empty)
            .iter()
            .filter_map(|m| {
                let k = key(m.get("key")?)?;
                let name = m.get("name").and_then(Value::as_str).unwrap_or("Material").to_string();
                let ty = m.get("type_id").and_then(Value::as_str).unwrap_or("generic").to_string();
                Some((k, (name, ty)))
            })
            .collect();
        let mut added: BTreeMap<u64, u64> = BTreeMap::new();
        let mut made: BTreeMap<u64, (u64, Rgb)> = BTreeMap::new();
        for inst in instances {
            if inst.get("visible").and_then(Value::as_bool) == Some(false) {
                continue;
            }
            let (Some(node), Some(mesh)) = (inst.get("node").and_then(key), inst.get("mesh").and_then(key)) else { continue };
            let Some(staged) = self.meshes.get(&mesh) else {
                notes.push(format!("mesh {mesh} was not staged"));
                continue;
            };
            let local_mesh = match added.get(&mesh) {
                Some(k) => *k,
                None => match ed.execute(Command::MeshAdd(MeshAdd { key: None, mesh: staged.mesh.clone() })) {
                    Ok(out) if !out.created.is_empty() => {
                        added.insert(mesh, out.created[0]);
                        out.created[0]
                    }
                    Ok(_) => continue,
                    Err(e) => {
                        notes.push(format!("mesh.add {mesh}: {e}"));
                        continue;
                    }
                },
            };
            let colour = inst.get("color").and_then(display_rgb);
            let material = inst.get("material").and_then(key);
            if let Some(m) = material.filter(|m| !made.contains_key(m)) {
                let (name, ty) = types.get(&m).cloned().unwrap_or_else(|| ("Material".into(), "generic".into()));
                let mut params = preset(&ty);
                if let Some(c) = colour {
                    params["base_color"] = json!([c.r, c.g, c.b]);
                }
                let material_json = json!({"name": name, "type_id": ty, "params": params});
                match ed.dispatch("material.create", json!({"material": material_json})) {
                    Ok(out) if !out.created.is_empty() => {
                        made.insert(m, (out.created[0], colour.unwrap_or(Rgb::new(0.8, 0.8, 0.8))));
                    }
                    Ok(_) => {}
                    Err(e) => notes.push(format!("material.create: {e}")),
                }
            }
            let local_material = material.and_then(|m| made.get(&m).copied());
            let world: Vec<f32> = inst.get("world").and_then(Value::as_array).map(|a| a.iter().filter_map(num).map(|x| x as f32).collect()).unwrap_or_default();
            let trs = if world.len() == 16 {
                let rows = [
                    [world[0], world[1], world[2], world[3]],
                    [world[4], world[5], world[6], world[7]],
                    [world[8], world[9], world[10], world[11]],
                    [world[12], world[13], world[14], world[15]],
                ];
                Trs::from_matrix(&Mat4::from_rows(rows)).unwrap_or_default()
            } else {
                Trs::default()
            };
            let mut part = json!({"name": format!("Part {node}"), "transform": serde_json::to_value(trs).unwrap_or(Value::Null), "mesh": local_mesh});
            if let Some((m, _)) = local_material {
                part["material"] = json!(m);
            }
            let local_node = match ed.dispatch("scene.add_part", part) {
                Ok(out) if !out.created.is_empty() => out.created[0],
                Ok(_) => continue,
                Err(e) => {
                    notes.push(format!("scene.add_part {node}: {e}"));
                    continue;
                }
            };
            let tinted = match (colour, local_material) {
                (Some(c), Some((_, base))) => (base.r - c.r).abs() + (base.g - c.g).abs() + (base.b - c.b).abs() > 1.0e-3,
                (Some(_), None) => true,
                _ => false,
            };
            if let (true, Some(c)) = (tinted, colour) {
                run(&mut ed, "scene.set_part_colour", json!({"ids": [local_node], "colour": [c.r, c.g, c.b]}), &mut notes);
            }
        }
        if let Some(cam) = summary.get("camera") {
            let mut v = serde_json::Map::new();
            copy(
                &mut v,
                cam,
                &[
                    ("position", "position"),
                    ("target", "target"),
                    ("up", "up"),
                    ("focal_length_mm", "focal_length_mm"),
                    ("sensor_width_mm", "sensor_width_mm"),
                    ("f_number", "f_number"),
                    ("focus_distance_m", "focus_distance"),
                    ("depth_of_field", "depth_of_field"),
                    ("projection", "projection"),
                    ("ortho_height", "ortho_height"),
                    ("shift_x", "shift_x"),
                    ("shift_y", "shift_y"),
                    ("fisheye_mapping", "fisheye_mapping"),
                    ("fisheye_fov_deg", "fisheye_fov_deg"),
                    ("fisheye_crop", "fisheye_crop"),
                    ("aperture_shape", "aperture_shape"),
                    ("aperture_blades", "aperture_blades"),
                    ("aperture_rotation_deg", "aperture_rotation_deg"),
                    ("anamorphic_squeeze", "anamorphic_squeeze"),
                ],
            );
            let index = ed.document().active_camera_index();
            run(&mut ed, "camera.set", json!({"index": index, "values": Value::Object(v)}), &mut notes);
        }
        if let Some(env) = summary.get("environment") {
            let kind = env.get("source").and_then(Value::as_str).unwrap_or("studio");
            let mut source = json!({"kind": kind});
            match kind {
                "sky" => source["sky"] = env.get("sky").cloned().unwrap_or(json!({})),
                "hdri" => source["path"] = env.get("path").cloned().unwrap_or(json!("")),
                "uniform" => source["colour"] = env.get("uniform_colour").cloned().unwrap_or(json!([0.5, 0.5, 0.5])),
                _ => {}
            }
            let mut v = serde_json::Map::new();
            v.insert("source".into(), source);
            copy(&mut v, env, &[("intensity", "brightness"), ("background", "background"), ("background_colour", "background_colour")]);
            if let Some(deg) = env.get("rotation_deg").and_then(num) {
                v.insert("rotation".into(), json!(deg.to_radians()));
            }
            run(&mut ed, "environment.set", json!({"values": v}), &mut notes);
        }
        if let Some(g) = summary.get("ground").filter(|g| g.is_object()) {
            run(&mut ed, "ground.set", json!({"values": g}), &mut notes);
        }
        if let Some(i) = summary.get("image") {
            let mut v = serde_json::Map::new();
            copy(&mut v, i, &[("exposure_ev", "exposure"), ("tone_map", "tone_map")]);
            run(&mut ed, "image.set_style", json!({"values": v}), &mut notes);
        }
        if let Some(r) = summary.get("render") {
            let mut v = serde_json::Map::new();
            copy(&mut v, r, &[("width", "width"), ("height", "height"), ("samples", "samples"), ("max_bounces", "max_bounces"), ("seed", "seed"), ("denoise", "denoise")]);
            run(&mut ed, "render.set_settings", json!({"values": v}), &mut notes);
        }
        Ok((ed.into_document(), notes))
    }
}
