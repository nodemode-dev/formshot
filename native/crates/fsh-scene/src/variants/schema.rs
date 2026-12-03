//! Argument schemas of the variant and model set commands for the catalogue.

use serde_json::{json, Map, Value};

fn obj(props: Vec<(&str, Value)>, required: &[&str]) -> Value {
    let mut p = Map::new();
    for (k, v) in props {
        p.insert(k.to_string(), v);
    }
    json!({"type": "object", "properties": p, "required": required, "additionalProperties": false})
}

fn id(desc: &str) -> Value {
    json!({"type": ["string", "integer"], "minLength": 1, "description": desc})
}

fn name(desc: &str) -> Value {
    json!({"type": "string", "minLength": 1, "description": desc})
}

fn nodes(desc: &str) -> Value {
    json!({"type": "array", "items": {"type": ["integer", "string"]}, "description": desc})
}

fn index(desc: &str) -> Value {
    json!({"type": "integer", "minimum": 0, "description": desc})
}

const SET: &str = "Variant set id";
const PARTS: &str = "Covered nodes (ids as numbers or decimal strings); a group stands for its descendant parts";

/// The schema of one variant or model set command, or `None` for any other name.
pub(crate) fn command_schema(command: &str) -> Option<Value> {
    Some(match command {
        "variant.add_set" => obj(
            vec![
                ("id", id("Id of the new set; set1, set2, ... when absent")),
                ("name", name("Name, such as Colourway")),
                ("parts", nodes(PARTS)),
                ("index", index("Position among the sets; last when absent")),
            ],
            &["name"],
        ),
        "variant.set_set" => obj(
            vec![
                ("set", id(SET)),
                ("name", name("New name")),
                ("parts", nodes("New covered nodes; variant entries for parts no longer covered are dropped")),
            ],
            &["set"],
        ),
        "variant.remove_set" => obj(vec![("set", id(SET))], &["set"]),
        _ => return None,
    })
}
