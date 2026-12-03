//! Lens types, apertures, picking focus and saved cameras (0.7.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_f32, get_u32, num};
use crate::view;
use fsh_core::{DocKey, NodeId, Vec3};
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};

fn pick_focus_args() -> Value {
    json!({"type": "object", "properties": {
        "x": {"type": "number", "minimum": 0, "maximum": 1, "description": "Image point across, 0 at the left edge, 1 at the right"},
        "y": {"type": "number", "minimum": 0, "maximum": 1, "description": "Image point down, 0 at the top edge, 1 at the bottom"}
    }, "required": ["x", "y"], "additionalProperties": false})
}

fn get_args() -> Value {
    json!({"type": "object", "properties": {
        "index": {"type": "integer", "minimum": 0, "description": "Camera index; the active camera when absent"}
    }, "additionalProperties": false})
}

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "camera.pick_focus",
        description: "Focus the active camera on the part under an image point (fractions 0..1 of the rendered image): traces the pinhole ray the viewport picks with and sets focus_distance to the hit's depth along the view axis, as one undo step. Answers the distance and the part, or ok false with a reason when nothing is there.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: pick_focus_args,
    },
    ExtCommand {
        name: "camera.get",
        description: "One saved camera with every lens field (defaults included) and what follows from them at the document's aspect: whether the projection has a lens, whether depth of field is active, the aperture radius, the focus distance in force and the angles the picture covers.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: get_args,
    },
    ExtCommand {
        name: "camera.lens_kinds",
        description: "The projections a camera can use with the settings each one reads and whether depth of field applies, the fisheye mappings and crops, the aperture shapes and the ranges of every lens field.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "camera.pick_focus" => Some(pick_focus(engine, st, args)),
        "camera.get" => Some(get(st, args)),
        "camera.lens_kinds" => Some(Ok(lens_kinds())),
        _ => None,
    }
}

fn get(st: &State, args: &Value) -> Result<Value> {
    let doc = st.editor.document();
    let index = match get_u32(args, "index")? {
        Some(i) => i as usize,
        None => doc.active_camera_index(),
    };
    let cam = doc
        .cameras()
        .get(index)
        .ok_or_else(|| EngineError::Scene { code: "unknown_camera", message: format!("no camera at index {index}") })?;
    let aspect = doc.render_settings().aspect();
    let coverage = cam.coverage(aspect).map(|(h, v)| json!([num(h.to_degrees()), num(v.to_degrees())]));
    Ok(json!({
        "index": index,
        "active": index == doc.active_camera_index(),
        "camera": cam.to_full_json(),
        "lens": cam.projection.has_lens(),
        "depth_of_field_active": cam.aperture_radius() > 0.0,
        "aperture_radius_m": num(cam.aperture_radius()),
        "focus_distance_m": num(cam.focus()),
        "aspect": num(aspect),
        "coverage_deg": coverage.unwrap_or(Value::Null),
    }))
}

fn lens_kinds() -> Value {
    let shared = ["position", "target", "up"];
    let lens = ["focal_length_mm", "sensor_width_mm", "depth_of_field", "f_number", "focus_distance", "keep_focus", "aperture_shape", "aperture_blades", "aperture_rotation_deg", "anamorphic_squeeze"];
    let with = |extra: &[&'static str]| -> Vec<&'static str> { shared.iter().chain(extra.iter()).copied().collect() };
    let persp = with(&lens);
    let shifted: Vec<&str> = persp.iter().copied().chain(["shift_x", "shift_y"]).collect();
    json!({
        "projections": [
            {"id": "perspective", "lens": true, "settings": persp},
            {"id": "shifted_perspective", "lens": true, "settings": shifted},
            {"id": "orthographic", "lens": false, "settings": with(&["ortho_height"])},
            {"id": "fisheye", "lens": false, "settings": with(&["fisheye_mapping", "fisheye_fov_deg", "fisheye_crop"])},
            {"id": "equirectangular", "lens": false, "settings": with(&[])},
            {"id": "cylindrical", "lens": false, "settings": with(&["focal_length_mm", "sensor_width_mm"])}
        ],
        "depth_of_field": "a thin lens on perspective and shifted_perspective only; the other projections are pinholes and keep their lens fields for when the projection changes back",
        "fisheye_mappings": ["equidistant", "equisolid"],
        "fisheye_crops": ["circular", "full_frame"],
        "aperture_shapes": ["round", "bladed"],
        "ranges": {
            "focal_length_mm": [1.0, 5000.0],
            "sensor_width_mm": [1.0, 200.0],
            "f_number": [0.5, 128.0],
            "shift_x": [-2.0, 2.0],
            "shift_y": [-2.0, 2.0],
            "fisheye_fov_deg": [1.0, 360.0],
            "aperture_blades": [3, 16],
            "aperture_rotation_deg": [-360.0, 360.0],
            "anamorphic_squeeze": [0.25, 4.0]
        }
    })
}

fn unit(args: &Value, k: &str) -> Result<f32> {
    match get_f32(args, k)? {
        Some(v) if (0.0..=1.0).contains(&v) => Ok(v),
        Some(_) => Err(EngineError::args(format!("camera.pick_focus: {k} must be between 0 and 1"))),
        None => Err(EngineError::args(format!("camera.pick_focus needs {k}"))),
    }
}

fn vec3_of(v: &Value) -> Option<Vec3> {
    let a = v.as_array()?;
    let f = |i: usize| a.get(i).and_then(Value::as_f64).map(|x| x as f32);
    Some(Vec3::new(f(0)?, f(1)?, f(2)?))
}

fn pick_focus(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let (fx, fy) = (unit(args, "x")?, unit(args, "y")?);
    let snap = st.editor.snapshot();
    let r = st.editor.document().render_settings();
    let (w, h) = (r.width.max(1) as f32, r.height.max(1) as f32);
    let hit = {
        let State { editor, picks, .. } = &mut *st;
        view::pick(editor.document(), &snap, picks, fx * w, fy * h, w, h)?
    };
    let refuse = |reason: &str| json!({"ok": false, "name": "camera.pick_focus", "change": "none", "reason": reason});
    let Some(node) = hit.get("node").and_then(Value::as_str).and_then(|s| s.parse::<u64>().ok()) else {
        let doc = st.editor.document();
        let cam = doc.active_camera();
        let reason = if cam.projection == fsh_scene::Projection::Fisheye && fsh_scene::FisheyeCrop::Circular == cam.fisheye_crop {
            "no part is under that point, or it is outside the fisheye's image circle; the focus is unchanged"
        } else {
            "no part is under that point of the image; the focus is unchanged"
        };
        return Ok(refuse(reason));
    };
    let (Some(point), Some(distance)) = (hit.get("point").and_then(vec3_of), hit.get("distance").and_then(Value::as_f64)) else {
        return Ok(refuse("the hit had no position; the focus is unchanged"));
    };
    let cam = snap.camera;
    let depth = if cam.projection.has_lens() || cam.projection == fsh_scene::Projection::Orthographic {
        (point - cam.position).dot(cam.forward)
    } else {
        distance as f32
    };
    if !(depth.is_finite() && depth > 1.0e-3) {
        return Ok(refuse("the part under that point is at or behind the lens; the focus is unchanged"));
    }
    let doc = st.editor.document();
    let index = doc.active_camera_index();
    let part = doc.node(NodeId::from_raw(node)).map(|n| n.name.clone()).unwrap_or_default();
    let active = doc.active_camera();
    let note = if !active.projection.has_lens() {
        Some("this projection has no lens, so the focus distance is stored but blurs nothing until the camera is perspective or shifted perspective")
    } else if !active.depth_of_field {
        Some("depth of field is off on this camera, so the new focus shows once it is turned on")
    } else {
        None
    };
    st.editor.barrier();
    st.note_barrier();
    let out = st.editor.dispatch("camera.set", json!({"index": index, "values": {"focus_distance": depth}}))?;
    st.note(&out);
    st.editor.barrier();
    st.note_barrier();
    let mut reply = engine.changed(st, &out, true);
    reply["name"] = json!("camera.pick_focus");
    reply["focus_distance"] = num(depth);
    reply["distance"] = num(distance as f32);
    reply["node"] = json!(node.to_string());
    reply["part"] = json!(part);
    reply["point"] = hit.get("point").cloned().unwrap_or(Value::Null);
    reply["camera"] = json!(index);
    if let Some(n) = note {
        reply["note"] = json!(n);
    }
    Ok(reply)
}
