//! Argument schemas of the keyed animation commands, for the catalogue.

use super::{material_params, Interpolation};
use serde_json::{json, Value};

/// JSON Schema of a track target.
pub fn target_schema() -> Value {
    let params: Vec<String> = material_params().into_iter().map(|(k, _)| k).collect();
    let node = json!({"anyOf": [{"type": "integer", "minimum": 1}, {"type": "string"}], "description": "Node id"});
    json!({
        "description": "What the key drives",
        "oneOf": [
            {"type": "object", "properties": {
                "kind": {"const": "transform"},
                "node": node,
                "field": {"type": "string", "enum": ["translation", "rotation", "scale"], "description": "Rotation keys a quaternion [x, y, z, w] (or Euler degrees [x, y, z]) and interpolates by slerp"}
            }, "required": ["kind", "node", "field"], "additionalProperties": false},
            {"type": "object", "properties": {
                "kind": {"const": "camera"},
                "camera": {"type": "integer", "minimum": 0, "description": "Camera index"},
                "field": {"type": "string", "enum": ["position", "target", "orientation", "focal_length", "fov", "focus_distance", "aperture"], "description": "orientation is a quaternion (looking along local -Z, keeping the target distance); fov is the horizontal field of view in degrees; aperture is the f-number"}
            }, "required": ["kind", "camera", "field"], "additionalProperties": false},
            {"type": "object", "properties": {
                "kind": {"const": "material"},
                "material": {"anyOf": [{"type": "integer", "minimum": 1}, {"type": "string"}], "description": "Material key"},
                "param": {"type": "string", "enum": params, "description": "Surface parameter (numbers and colours)"}
            }, "required": ["kind", "material", "param"], "additionalProperties": false},
            {"type": "object", "properties": {
                "kind": {"const": "light"},
                "node": node,
                "field": {"type": "string", "enum": ["power", "colour", "temperature", "spread", "visible"], "description": "visible is whether the camera sees the emitter (stepped)"}
            }, "required": ["kind", "node", "field"], "additionalProperties": false},
            {"type": "object", "properties": {
                "kind": {"const": "visibility"},
                "node": node
            }, "required": ["kind", "node"], "additionalProperties": false}
        ]
    })
}

fn value() -> Value {
    json!({"description": "A number; true or false for switches; [x, y, z] for vectors; [r, g, b] (ACEScg) or an sRGB hex string for colours; [x, y, z, w] or Euler degrees [x, y, z] for rotations",
        "anyOf": [{"type": "number"}, {"type": "boolean"}, {"type": "string"}, {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 4}]})
}

fn interpolation() -> Value {
    json!({"type": "string", "enum": Interpolation::NAMES, "description": "To the next key: step holds, linear goes straight, smooth is a monotone cubic through the keys (no overshoot), ease stops at both keys"})
}

fn seconds(desc: &str) -> Value {
    json!({"type": "number", "description": desc})
}

fn id(desc: &str) -> Value {
    json!({"type": "string", "description": desc})
}

fn object(props: Vec<(&str, Value)>, required: &[&str]) -> Value {
    let p: serde_json::Map<String, Value> = props.into_iter().map(|(k, v)| (k.to_string(), v)).collect();
    json!({"type": "object", "properties": p, "required": required, "additionalProperties": false})
}

fn key_ref(mut extra: Vec<(&'static str, Value)>, required: &[&str]) -> Value {
    let mut props = vec![
        ("track", id("Track id (or give target)")),
        ("target", target_schema()),
        ("key", id("Key id (or give at)")),
        ("at", seconds("Time of the key, within half a frame (instead of key)")),
    ];
    props.append(&mut extra);
    object(props, required)
}

/// The schema of one animation command, or `None` for another name.
pub(crate) fn command_schema(name: &str) -> Option<Value> {
    Some(match name {
        "anim.set" => object(
            vec![
                ("fps", json!({"type": "number", "exclusiveMinimum": 0, "maximum": super::MAX_FPS, "description": "Frames per second (default 30)"})),
                ("start", seconds("Start of the timeline, seconds")),
                ("end", seconds("End of the timeline (its last frame), seconds")),
            ],
            &[],
        ),
        "anim.key" => object(
            vec![
                ("target", target_schema()),
                ("time", seconds("Seconds")),
                ("value", value()),
                ("interpolation", interpolation()),
                ("track", id("Track id for a new track; chosen when absent")),
                ("id", id("Key id; the key at that time, or a new id, when absent")),
            ],
            &["target", "time"],
        ),
        "anim.set_key" => key_ref(vec![("time", seconds("New time, seconds")), ("value", value()), ("interpolation", interpolation())], &[]),
        "anim.remove_key" => key_ref(Vec::new(), &[]),
        "anim.move_key" => key_ref(vec![("time", seconds("New time, seconds"))], &["time"]),
        "anim.remove_track" => object(vec![("track", id("Track id (or give target)")), ("target", target_schema())], &[]),
        "anim.set_track" => object(
            vec![
                ("target", target_schema()),
                (
                    "keys",
                    json!({"type": "array", "minItems": 1, "maxItems": super::commands::MAX_TRACK_KEYS, "description": "Every key of the track, replacing the keys it had", "items": {
                        "type": "object",
                        "properties": {"time": seconds("Seconds"), "value": value(), "interpolation": interpolation()},
                        "required": ["time", "value"],
                        "additionalProperties": false
                    }}),
                ),
                ("track", id("Track id for a new track; the target's track, or a new id, when absent")),
            ],
            &["target", "keys"],
        ),
        "anim.clear" => object(vec![("all", json!({"type": "boolean", "description": "Also remove the rigs and reset the timeline"}))], &[]),
        _ => return None,
    })
}
