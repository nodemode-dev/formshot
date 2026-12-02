use crate::util::{num, rgb_json, vec3_json};
use fsh_core::NodeId;
use fsh_scene::{BackgroundMode, Editor, EnvironmentSource, NodeKind, ToneMap};
use serde_json::{json, Map, Value};

/// Document identity the engine keeps beside the editor.
pub struct DocInfo<'a> {
    pub path: Option<&'a str>,
    pub revision: u64,
}

fn id(k: NodeId) -> Value {
    Value::String(k.raw().to_string())
}

/// Window name of a tone map ("standard" for the plain sRGB clamp).
pub fn tone_map_name(t: ToneMap) -> &'static str {
    match t {
        ToneMap::Neutral => "neutral",
        ToneMap::Agx => "agx",
        ToneMap::Aces => "aces",
        ToneMap::Srgb => "standard",
        ToneMap::Raw => "raw",
    }
}

fn node_entry(ed: &Editor, nid: NodeId, depth: usize, out: &mut Vec<Value>) {
    let doc = ed.document();
    let Some(n) = doc.node(nid) else { return };
    let mut e = Map::new();
    e.insert("id".into(), id(nid));
    e.insert("name".into(), json!(n.name));
    e.insert("kind".into(), json!(n.kind.name()));
    e.insert("parent".into(), n.parent.map(id).unwrap_or(Value::Null));
    e.insert("visible".into(), json!(n.visible));
    e.insert("locked".into(), json!(n.locked));
    e.insert("shown".into(), json!(doc.is_visible(nid)));
    e.insert("depth".into(), json!(depth));
    e.insert("children".into(), Value::Array(n.children.iter().map(|c| id(*c)).collect()));
    match &n.kind {
        NodeKind::Part { mesh, material } => {
            e.insert("mesh".into(), json!(mesh.raw().to_string()));
            e.insert("material".into(), material.map(|m| json!(m.raw().to_string())).unwrap_or(Value::Null));
            if let Some(m) = doc.mesh(*mesh) {
                e.insert("triangles".into(), json!(m.triangle_count()));
            }
        }
        NodeKind::Light { light } => {
            e.insert("light".into(), serde_json::to_value(light).unwrap_or(Value::Null));
        }
        _ => {}
    }
    out.push(Value::Object(e));
    for c in &n.children {
        node_entry(ed, *c, depth + 1, out);
    }
}

fn environment(ed: &Editor) -> Value {
    let env = ed.document().environment();
    let source = match &env.source {
        EnvironmentSource::Sky { .. } => "sky",
        EnvironmentSource::Hdri { .. } => "hdri",
        EnvironmentSource::Uniform { .. } => "uniform",
        EnvironmentSource::Studio => "studio",
    };
    let mode = match env.background {
        BackgroundMode::Colour => "color",
        BackgroundMode::Transparent => "transparent",
        BackgroundMode::Environment => source,
    };
    let mut e = json!({
        "mode": mode,
        "source": source,
        "background": env.background,
        "color": env.background_colour.to_srgb_hex(),
        "background_colour": rgb_json(env.background_colour),
        "rotation_deg": num(env.rotation.to_degrees()),
        "intensity": num(env.brightness),
    });
    match &env.source {
        EnvironmentSource::Sky { sky } => e["sky"] = serde_json::to_value(sky).unwrap_or(Value::Null),
        EnvironmentSource::Hdri { path } => e["path"] = json!(path),
        EnvironmentSource::Uniform { colour } => e["uniform_colour"] = rgb_json(*colour),
        EnvironmentSource::Studio => {}
    }
    e
}

/// The `scene.summary` reply.
pub fn summary(ed: &Editor, info: &DocInfo) -> Value {
    let doc = ed.document();
    let mut nodes = Vec::new();
    for r in doc.roots() {
        node_entry(ed, *r, 0, &mut nodes);
    }
    let cam = doc.active_camera();
    let cameras: Vec<Value> = doc
        .cameras()
        .iter()
        .enumerate()
        .map(|(i, c)| json!({"index": i, "name": c.name, "active": i == doc.active_camera_index()}))
        .collect();
    let snap = fsh_scene::flatten(doc);
    let bounds = if snap.bounds.is_empty() {
        Value::Null
    } else {
        json!({"min": vec3_json(snap.bounds.min), "max": vec3_json(snap.bounds.max)})
    };
    let rs = doc.render_settings();
    let style = doc.image_style();
    let h = ed.history();
    let materials: Vec<Value> = doc
        .materials()
        .iter()
        .map(|(k, m)| json!({"key": k.raw().to_string(), "name": m.name, "type_id": m.type_id}))
        .collect();
    let parts = doc.nodes().values().filter(|n| matches!(n.kind, NodeKind::Part { .. })).count();
    let dirty = h.is_dirty();
    json!({
        "revision": info.revision,
        "document": {
            "title": doc.info().name,
            "path": info.path,
            "dirty": dirty,
            "author": doc.info().author,
            "unit": doc.display_unit().as_str(),
        },
        "nodes": nodes,
        "roots": doc.roots().iter().map(|r| id(*r)).collect::<Vec<_>>(),
        "selection": ed.selection().nodes().iter().map(|n| id(*n)).collect::<Vec<_>>(),
        "selection_active": ed.selection().active().map(id).unwrap_or(Value::Null),
        "selection_level": ed.selection().level(),
        "camera": {
            "index": doc.active_camera_index(),
            "name": cam.name,
            "position": vec3_json(cam.position),
            "target": vec3_json(cam.target),
            "up": vec3_json(cam.up),
            "focal_length_mm": num(cam.focal_length_mm),
            "sensor_width_mm": num(cam.sensor_width_mm),
            "f_number": num(cam.f_number),
            "focus_distance_m": num(cam.focus()),
            "depth_of_field": cam.depth_of_field,
            "projection": cam.projection,
            "ortho_height": num(cam.ortho_height),
        },
        "cameras": cameras,
        "environment": environment(ed),
        "ground": serde_json::to_value(doc.ground()).unwrap_or(Value::Null),
        "image": {"exposure_ev": num(style.exposure), "tone_map": tone_map_name(style.tone_map)},
        "render": {"width": rs.width, "height": rs.height, "samples": rs.samples, "max_bounces": rs.max_bounces, "seed": rs.seed, "denoise": rs.denoise},
        "materials": materials,
        "bounds": bounds,
        "counts": {"nodes": doc.nodes().len(), "parts": parts, "meshes": doc.meshes().len(), "materials": doc.materials().len(), "triangles": snap.triangle_count()},
        "can_undo": h.can_undo(),
        "can_redo": h.can_redo(),
        "history": {
            "depth": h.depth(),
            "redo_depth": h.redo_depth(),
            "undo_label": h.undo_label(),
            "redo_label": h.redo_label(),
            "group_depth": h.group_depth(),
        },
        "dirty": dirty,
    })
}
