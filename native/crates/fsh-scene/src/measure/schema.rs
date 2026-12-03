//! Argument schemas of the measurement commands for the catalogue.

use super::{DistanceAxis, SizeFrame, MAX_PRECISION};
use serde_json::{json, Map, Value};

fn obj(props: Vec<(&str, Value)>, required: &[&str]) -> Value {
    let mut p = Map::new();
    for (k, v) in props {
        p.insert(k.to_string(), v);
    }
    json!({"type": "object", "properties": p, "required": required, "additionalProperties": false})
}

fn anchor(desc: &str) -> Value {
    json!({
        "type": "object",
        "description": format!("{desc}: a point pinned to a node (it follows the node when it moves) or free in the world when node is absent"),
        "properties": {
            "node": {"type": ["integer", "string"], "description": "Node the point is pinned to (view.pick and measure.pick answer it)"},
            "point": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": "The point in metres"},
            "space": {"type": "string", "enum": ["world", "local"], "default": "world", "description": "world (as picked) or the node's own space"}
        },
        "required": ["point"],
        "additionalProperties": false
    })
}

fn label() -> Value {
    json!({
        "type": "object",
        "description": "Label options; give only the ones to change",
        "properties": {
            "precision": {"type": ["integer", "null"], "minimum": 0, "maximum": MAX_PRECISION, "description": "Digits after the decimal point; the document's when null"},
            "show_name": {"type": "boolean", "default": false, "description": "Put the measurement's name before its value"},
            "hidden": {"type": "boolean", "default": false, "description": "Hide the label and keep the lines"}
        },
        "additionalProperties": false
    })
}

fn common(prefix: &str, word: &str) -> Vec<(&'static str, Value)> {
    vec![
        ("id", json!({"type": "string", "minLength": 1, "maxLength": super::commands::MAX_ID, "description": format!("Id; the lowest free {prefix}<n> when absent")})),
        ("name", json!({"type": "string", "minLength": 1, "description": format!("Name; {word} <n> when absent")})),
        ("visible", json!({"type": "boolean", "default": true, "description": "Shown in the viewport and in renders that draw measurements"})),
        ("label", label()),
        ("index", json!({"type": "integer", "minimum": 0, "description": "Position in the list; last when absent"})),
    ]
}

fn axis() -> Value {
    json!({"type": "string", "enum": DistanceAxis::NAMES, "default": "direct", "description": "direct (the straight line) or only the part along the world x, y (up) or z axis"})
}

fn frame() -> Value {
    json!({"type": "string", "enum": SizeFrame::NAMES, "default": "world", "description": "world axes (width x, height y, depth z) or the first node's own axes"})
}

fn nodes() -> Value {
    json!({"type": "array", "items": {"type": ["integer", "string"]}, "minItems": 1, "description": "Nodes measured together; a group stands for its parts"})
}

fn id() -> Value {
    json!({"type": "string", "minLength": 1, "description": "Measurement id (measure.list lists them)"})
}

/// The schema of a `measure.*` document command, `None` for other names.
pub fn command_schema(name: &str) -> Option<Value> {
    Some(match name {
        "measure.add_distance" => {
            let mut p = common(super::commands::DISTANCE_PREFIX, "Distance");
            p.push(("a", anchor("First point")));
            p.push(("b", anchor("Second point")));
            p.push(("axis", axis()));
            obj(p, &["a", "b"])
        }
        "measure.add_size" => {
            let mut p = common(super::commands::SIZE_PREFIX, "Size");
            p.push(("nodes", nodes()));
            p.push(("frame", frame()));
            obj(p, &["nodes"])
        }
        "measure.add_angle" => {
            let mut p = common(super::commands::ANGLE_PREFIX, "Angle");
            p.push(("vertex", anchor("Corner of the angle")));
            p.push(("a", anchor("End of the first arm")));
            p.push(("b", anchor("End of the second arm")));
            obj(p, &["vertex", "a", "b"])
        }
        "measure.set" => obj(
            vec![
                ("id", json!({"type": "string", "minLength": 1, "description": "Measurement to change; absent to change the document's precision"})),
                ("name", json!({"type": "string", "minLength": 1, "description": "New name"})),
                ("visible", json!({"type": "boolean", "description": "Show or hide"})),
                ("label", label()),
                ("a", anchor("New first point (distance, angle)")),
                ("b", anchor("New second point (distance, angle)")),
                ("vertex", anchor("New corner (angle)")),
                ("axis", axis()),
                ("nodes", nodes()),
                ("frame", frame()),
                ("precision", json!({"type": "integer", "minimum": 0, "maximum": MAX_PRECISION, "description": "Without id: digits after the decimal point of every label that does not set its own (default 1)"})),
            ],
            &[],
        ),
        "measure.remove" => obj(vec![("id", id())], &["id"]),
        "measure.clear" => obj(
            vec![("keep_precision", json!({"type": "boolean", "default": true, "description": "Keep the document's precision; false resets it to 1"}))],
            &[],
        ),
        _ => return None,
    })
}