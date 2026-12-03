//! JSON Schemas of the rig commands, for the catalogue.

use serde_json::{json, Map, Value};

fn obj(props: Vec<(&str, Value)>, required: &[&str]) -> Value {
    let mut p = Map::new();
    for (k, v) in props {
        p.insert(k.to_string(), v);
    }
    json!({"type": "object", "properties": p, "required": required, "additionalProperties": false})
}

fn num(desc: &str) -> Value {
    json!({"type": "number", "description": desc})
}

fn fraction(desc: &str) -> Value {
    json!({"type": "number", "minimum": 0.0, "maximum": 1.0, "description": desc})
}

fn id(desc: &str) -> Value {
    json!({"type": "string", "pattern": "^[A-Za-z0-9_-]{1,64}$", "description": desc})
}

fn camera() -> Value {
    json!({"type": "integer", "minimum": 0, "description": "Camera index; the active camera when absent"})
}

fn node(desc: &str) -> Value {
    json!({"type": "integer", "minimum": 1, "description": desc})
}

fn direction() -> Value {
    json!({"type": "string", "enum": ["ccw", "cw"], "description": "Direction seen from above: ccw (counterclockwise, default) or cw"})
}

fn points() -> Value {
    json!({
        "type": "array",
        "items": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3},
        "description": "Control points [x, y, z] in metres; the curve passes through each (2 or more, 3 or more when closed)"
    })
}

fn look_at() -> Value {
    json!({
        "anyOf": [
            {"type": "object", "properties": {"point": {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}}, "required": ["point"], "additionalProperties": false},
            {"type": "object", "properties": {"node": {"type": "integer", "minimum": 1}}, "required": ["node"], "additionalProperties": false},
            {"type": "null"}
        ],
        "description": "What the camera looks at: {\"point\": [x, y, z]} or {\"node\": id} (its centre, following it); the product's centre when absent"
    })
}

fn timing() -> Vec<(&'static str, Value)> {
    vec![
        ("start", num("Start time in seconds; the animation's start when absent")),
        ("end", num("End time in seconds; when absent the animation's end, one frame past it for motion that loops")),
        ("ease_in", fraction("Share of the run spent speeding up from rest (0, the default, starts at full speed)")),
        ("ease_out", fraction("Share of the run spent slowing down to rest; ease_in + ease_out at most 1")),
    ]
}

fn common(kind: &str) -> Vec<(&'static str, Value)> {
    vec![
        ("kind", json!({"type": "string", "const": kind})),
        ("id", id("Rig id; the kind's prefix with the lowest free number when absent")),
        ("name", json!({"type": "string", "description": "Display name"})),
    ]
}

fn turntable_props() -> Vec<(&'static str, Value)> {
    vec![
        ("node", node("Node turned with everything under it; the whole product when absent")),
        ("turns", num("Full turns from start to end; fractions allowed (default 1)")),
        ("direction", direction()),
        ("start_angle", num("Degrees already turned at the start (default 0)")),
    ]
}

fn orbit_props() -> Vec<(&'static str, Value)> {
    vec![("camera", camera()), ("turns", num("Full turns from start to end (default 1)")), ("direction", direction())]
}

fn path_props() -> Vec<(&'static str, Value)> {
    vec![
        ("camera", camera()),
        ("points", points()),
        ("closed", json!({"type": "boolean", "description": "The curve returns smoothly to its first point"})),
        ("look_at", look_at()),
        ("roll", num("Roll in degrees about the viewing direction; positive banks to the right")),
    ]
}

fn rig_of(kind: &str, extra: Vec<(&'static str, Value)>) -> Value {
    let mut p = common(kind);
    p.extend(extra);
    p.extend(timing());
    obj(p, &["kind"])
}

fn rig() -> Value {
    json!({
        "anyOf": [
            rig_of("turntable", turntable_props()),
            rig_of("orbit", orbit_props()),
            rig_of("camera_path", path_props()),
        ],
        "description": "A rig with its kind: turntable, orbit or camera_path; fields left out take their defaults"
    })
}

fn values() -> Value {
    let mut p = Map::new();
    for (k, v) in turntable_props().into_iter().chain(orbit_props()).chain(path_props()).chain(timing()) {
        p.insert(k.to_string(), v);
    }
    p.insert("name".into(), json!({"type": "string", "description": "Display name"}));
    json!({"type": "object", "properties": p, "description": "Fields to change; null clears an optional one"})
}

/// The argument schema of a rig command, or `None` for other names.
pub(crate) fn command_schema(name: &str) -> Option<Value> {
    Some(match name {
        "anim.add_rig" => obj(
            vec![("rig", rig()), ("index", json!({"type": "integer", "minimum": 0, "description": "Position in the rig list; last when absent"}))],
            &["rig"],
        ),
        "anim.set_rig" => obj(vec![("id", id("Rig id")), ("values", values())], &["id", "values"]),
        "anim.remove_rig" => obj(vec![("id", id("Rig id"))], &["id"]),
        "anim.turntable" => obj(
            vec![
                ("node", node("Node to turn; the whole product when absent")),
                ("turns", num("Full turns over the loop (default 1)")),
                ("frames", json!({"type": "integer", "minimum": 2, "description": "Frames in the loop: the range becomes exactly this many frames and the turn spans one more, so the loop is seamless"})),
                ("fps", json!({"type": "number", "minimum": 1, "maximum": 1000, "description": "Frames per second; the animation's when absent"})),
                ("seconds", json!({"type": "number", "exclusiveMinimum": 0, "description": "Loop length in seconds when frames is absent (rounded to whole frames)"})),
                ("direction", direction()),
                ("id", id("Id of the new rig; turntable<n> when absent")),
            ],
            &[],
        ),
        "anim.orbit" => {
            let mut p = orbit_props();
            p.extend(timing());
            p.push(("id", id("Id of the new rig; orbit<n> when absent")));
            obj(p, &[])
        }
        "anim.camera_path" => {
            let mut p = path_props();
            p.extend(timing());
            p.push(("id", id("Id of the new rig; path<n> when absent")));
            obj(p, &["points"])
        }
        _ => return None,
    })
}
