use crate::util::{num, rgb_json, vec3_json};
use fsh_core::{NodeId, TextureKey};
use fsh_scene::lighting::{env_to_world, PinDirection};
use fsh_scene::{BackgroundMode, Camera, Document, Editor, EnvironmentSource, LightShape, NodeKind, ToneMap};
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
        ToneMap::Ocio(_) => "ocio",
    }
}

fn matrix(m: &[[f32; 4]; 4]) -> Value {
    Value::Array(m.iter().flatten().map(|x| num(*x)).collect())
}

/// Shape name and size in local space (metres, radians): the window's outlines draw lights from these.
fn light_size(shape: &LightShape) -> (&'static str, Value) {
    match *shape {
        LightShape::AreaRect { width, height } => ("area_rect", json!({"width": num(width), "height": num(height)})),
        LightShape::AreaDisc { radius } => ("area_disc", json!({"radius": num(radius), "width": num(2.0 * radius), "height": num(2.0 * radius)})),
        LightShape::Point { radius } => ("point", json!({"radius": num(radius)})),
        LightShape::Spot { radius, cone_angle, blend } => ("spot", json!({"radius": num(radius), "cone_angle": num(cone_angle), "blend": num(blend)})),
        LightShape::Sun { angular_diameter } => ("sun", json!({"angular_diameter": num(angular_diameter)})),
    }
}

/// The frustum numbers of a camera at the document's aspect: fields of view, sensor, clip-free projection data.
fn camera_entry(c: &Camera, index: usize, active: bool, aspect: f32) -> Value {
    json!({
        "index": index,
        "name": c.name,
        "active": active,
        "position": vec3_json(c.position),
        "target": vec3_json(c.target),
        "up": vec3_json(c.up),
        "projection": c.projection,
        "focal_length_mm": num(c.focal_length_mm),
        "sensor_width_mm": num(c.sensor_width_mm),
        "sensor_height_mm": num(c.sensor_width_mm / aspect.max(1.0e-6)),
        "aspect": num(aspect),
        "fov_x": num(c.horizontal_fov()),
        "fov_y": num(c.vertical_fov(aspect)),
        "ortho_height": num(c.ortho_height),
        "ortho_width": num(c.ortho_height * aspect),
        "focus_distance_m": num(c.focus()),
        "f_number": num(c.f_number),
        "depth_of_field": c.depth_of_field,
        "lens": c.projection.has_lens(),
        "aperture_radius_m": num(c.aperture_radius()),
        "shift_x": num(c.shift_x),
        "shift_y": num(c.shift_y),
        "fisheye_mapping": c.fisheye_mapping,
        "fisheye_fov_deg": num(c.fisheye_fov_deg),
        "fisheye_crop": c.fisheye_crop,
        "aperture_shape": c.aperture_shape,
        "aperture_blades": c.aperture_blades,
        "aperture_rotation_deg": num(c.aperture_rotation_deg),
        "anamorphic_squeeze": num(c.anamorphic_squeeze),
        "keep_focus": c.keep_focus,
        "coverage_deg": c.coverage(aspect).map_or(Value::Null, |(h, v)| json!([num(h.to_degrees()), num(v.to_degrees())])),
    })
}

/// One node; `posed` is the document at the editor's time (`Editor::evaluated`), which gives `world`, so the
/// window's outline, gizmo and raster views draw what the picture shows. `transform` and `trs` stay the stored values
/// that edits change.
fn node_entry(ed: &Editor, posed: &Document, nid: NodeId, depth: usize, out: &mut Vec<Value>) {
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
    let tags: Map<String, Value> =
        n.metadata.iter().filter(|(k, _)| ["studio.", "toon.", "character."].iter().any(|p| k.starts_with(p))).map(|(k, v)| (k.clone(), json!(v))).collect();
    if !tags.is_empty() {
        e.insert("tags".into(), Value::Object(tags));
    }
    e.insert("children".into(), Value::Array(n.children.iter().map(|c| id(*c)).collect()));
    e.insert("transform".into(), n.transform.to_transform().map(|t| matrix(&t.m.m)).unwrap_or(Value::Null));
    e.insert("world".into(), posed.world_transform(nid).map(|t| matrix(&t.m.m)).unwrap_or(Value::Null));
    let t = &n.transform;
    e.insert(
        "trs".into(),
        json!({
            "translation": vec3_json(t.translation),
            "rotation": [num(t.rotation.x), num(t.rotation.y), num(t.rotation.z), num(t.rotation.w)],
            "scale": vec3_json(t.scale),
        }),
    );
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
            let (shape, size) = light_size(&light.shape);
            e.insert("shape".into(), json!(shape));
            e.insert("size".into(), size);
        }
        _ => {}
    }
    out.push(Value::Object(e));
    for c in &n.children {
        node_entry(ed, posed, *c, depth + 1, out);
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
    let doc = ed.document();
    let pins: Vec<Value> = env
        .pins
        .iter()
        .map(|p| {
            let mut v = serde_json::to_value(p).unwrap_or(Value::Null);
            let d = match p.direction {
                PinDirection::LatLong { .. } => env_to_world(p.unit_direction(), env.rotation),
                PinDirection::World { .. } => p.unit_direction(),
            };
            v["world_direction"] = vec3_json(d);
            v
        })
        .collect();
    let picture = |v: Value, key: TextureKey| {
        let mut v = v;
        v["path"] = doc.textures().get(&key).map(|t| json!(t.path)).unwrap_or(Value::Null);
        v
    };
    e["pins"] = Value::Array(pins);
    e["dome"] = env.dome.map(|d| serde_json::to_value(d).unwrap_or(Value::Null)).unwrap_or(Value::Null);
    e["backplate"] =
        env.backplate.as_ref().map(|b| picture(serde_json::to_value(b).unwrap_or(Value::Null), b.texture)).unwrap_or(Value::Null);
    e["background_image"] = env
        .background_image
        .as_ref()
        .map(|b| picture(serde_json::to_value(b).unwrap_or(Value::Null), b.texture))
        .unwrap_or(Value::Null);
    e
}

/// The `scene.summary` reply.
pub fn summary(ed: &Editor, info: &DocInfo) -> Value {
    let doc = ed.document();
    let mut nodes = Vec::new();
    let posed = ed.evaluated();
    for r in doc.roots() {
        node_entry(ed, &posed, *r, 0, &mut nodes);
    }
    let cam = doc.active_camera();
    let aspect = doc.render_settings().aspect();
    let cameras: Vec<Value> =
        doc.cameras().iter().enumerate().map(|(i, c)| camera_entry(c, i, i == doc.active_camera_index(), aspect)).collect();
    let snap = fsh_scene::flatten(&posed);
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
            "shift_x": num(cam.shift_x),
            "shift_y": num(cam.shift_y),
            "fisheye_mapping": cam.fisheye_mapping,
            "fisheye_fov_deg": num(cam.fisheye_fov_deg),
            "fisheye_crop": cam.fisheye_crop,
            "aperture_shape": cam.aperture_shape,
            "aperture_blades": cam.aperture_blades,
            "aperture_rotation_deg": num(cam.aperture_rotation_deg),
            "anamorphic_squeeze": num(cam.anamorphic_squeeze),
            "keep_focus": cam.keep_focus,
        },
        "cameras": cameras,
        "environment": environment(ed),
        "ground": serde_json::to_value(doc.ground()).unwrap_or(Value::Null),
        "image": {"exposure_ev": num(style.exposure), "tone_map": tone_map_name(style.tone_map)},
        "render": {
            "width": rs.width, "height": rs.height, "samples": rs.samples, "max_bounces": rs.max_bounces, "seed": rs.seed, "denoise": rs.denoise,
            "passes": rs.passes.iter().map(|k| k.name()).collect::<Vec<_>>(), "ao_distance": num(rs.ao_distance),
            "motion_blur": {
                "enabled": rs.motion_blur.enabled,
                "shutter": num(rs.motion_blur.shutter),
                "position": serde_json::to_value(rs.motion_blur.position).unwrap_or(Value::Null),
            },
            "transport": {
                "spectral": {"enabled": rs.transport.spectral.enabled},
                "caustics": serde_json::to_value(rs.transport.caustics).unwrap_or(Value::Null),
            },
        },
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
