//! Lens types, apertures, picking focus and saved cameras (0.7.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_f32, num};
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

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "camera.pick_focus",
    description: "Focus the active camera on the part under an image point (fractions 0..1 of the rendered image): traces the pinhole ray the viewport picks with and sets focus_distance to the hit's depth along the view axis, as one undo step. Answers the distance and the part, or ok false with a reason when nothing is there.",
    level: ChangeLevel::Full,
    mutates: true,
    read_only: false,
    schema: pick_focus_args,
}];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "camera.pick_focus" => Some(pick_focus(engine, st, args)),
        _ => None,
    }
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
