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

fn materials(desc: &str) -> Value {
    let key = json!({"type": ["integer", "string", "null"], "description": "Material key; null for the default material"});
    json!({"description": format!("{desc}: one material key every covered part wears, an object from part or group id to material key (a group stands for its descendant parts), or a list of {{part, material}}"),
        "anyOf": [
            {"type": ["integer", "string"]},
            {"type": "object", "additionalProperties": key},
            {"type": "array", "items": {"type": "object", "properties": {"part": {"type": ["integer", "string"]}, "material": key}, "required": ["part"]}}
        ]})
}

const SET: &str = "Variant set id";
const MODEL: &str = "Model set id";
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
        "variant.capture" => obj(
            vec![
                ("set", id(SET)),
                ("id", id("Id of the new variant; variant1, variant2, ... within the set when absent")),
                ("name", name("Name; Variant <n> when absent")),
                ("index", index("Position in the set; last when absent")),
            ],
            &["set"],
        ),
        "variant.add" => obj(
            vec![
                ("set", id(SET)),
                ("id", id("Id of the new variant; variant1, variant2, ... within the set when absent")),
                ("name", name("Name, such as Graphite")),
                ("materials", materials("The variant's materials; absent for an empty variant")),
                ("index", index("Position in the set; last when absent")),
            ],
            &["set", "name"],
        ),
        "variant.set" => obj(
            vec![
                ("set", id(SET)),
                ("id", id("Variant id")),
                ("name", name("New name")),
                ("materials", materials("New materials, replacing the old ones")),
            ],
            &["set", "id"],
        ),
        "variant.remove" => obj(vec![("set", id(SET)), ("id", id("Variant id"))], &["set", "id"]),
        "variant.select" => obj(vec![("set", id(SET)), ("variant", id("Variant id"))], &["set", "variant"]),
        "variant.apply_choice" => obj(
            vec![
                ("variants", json!({"type": "object", "additionalProperties": {"type": "string"}, "description": "Variant id by variant set id"})),
                ("model_set", json!({"type": ["string", "null"], "description": "Model set id"})),
            ],
            &[],
        ),
        "variant.move" => obj(
            vec![
                ("set", id(SET)),
                ("id", id("Variant to move within the set; without it the set moves among the sets")),
                ("index", index("New position")),
            ],
            &["set", "index"],
        ),
        "model_set.add" => obj(
            vec![
                ("id", id("Id of the new model set; model1, model2, ... when absent")),
                ("name", name("Name, such as Open lid")),
                ("nodes", nodes("Nodes it shows; when absent, the visible part and group children of each visible root (a part root itself), leaving lights and cutaways out")),
                ("index", index("Position among the model sets; last when absent")),
            ],
            &["name"],
        ),
        "model_set.set" => obj(
            vec![("id", id(MODEL)), ("name", name("New name")), ("nodes", nodes("New list of nodes it shows"))],
            &["id"],
        ),
        "model_set.remove" => obj(vec![("id", id(MODEL))], &["id"]),
        "model_set.select" => obj(vec![("id", id(MODEL))], &["id"]),
        "model_set.move" => obj(vec![("id", id(MODEL)), ("index", index("New position"))], &["id", "index"]),
        _ => return None,
    })
}
