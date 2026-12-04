//! JSON Schemas of the `config.*` document commands, for the catalogue.

use serde_json::{json, Map, Value};

fn obj(props: Vec<(&str, Value)>, required: &[&str]) -> Value {
    let mut p = Map::new();
    for (k, v) in props {
        p.insert(k.to_string(), v);
    }
    json!({"type": "object", "properties": p, "required": required, "additionalProperties": false})
}

fn id(desc: &str) -> Value {
    json!({"type": "string", "minLength": 1, "maxLength": 64, "description": format!("{desc} (letters, digits, _, - and .)")})
}

fn text(desc: &str) -> Value {
    json!({"type": "string", "description": desc})
}

fn index(desc: &str) -> Value {
    json!({"type": "integer", "minimum": 0, "description": desc})
}

fn nodes() -> Value {
    json!({"type": "array", "minItems": 1, "items": {"type": ["integer", "string"]}, "description": "Node ids"})
}

/// Schema of one choice action.
pub fn action_schema() -> Value {
    let kind = |k: &str| json!({"const": k});
    json!({"oneOf": [
        {"type": "object", "properties": {"kind": kind("variant"), "set": id("Variant set id"), "variant": id("Variant id in the set")}, "required": ["kind", "set", "variant"], "additionalProperties": false, "description": "Make a material variant the active one of its set"},
        {"type": "object", "properties": {"kind": kind("model_set"), "model_set": id("Model set id")}, "required": ["kind", "model_set"], "additionalProperties": false, "description": "Show a model set and hide the nodes of the other model sets"},
        {"type": "object", "properties": {"kind": kind("shot"), "shot": id("Shot id")}, "required": ["kind", "shot"], "additionalProperties": false, "description": "Apply a shot"},
        {"type": "object", "properties": {"kind": kind("show"), "nodes": nodes()}, "required": ["kind", "nodes"], "additionalProperties": false, "description": "Show nodes"},
        {"type": "object", "properties": {"kind": kind("hide"), "nodes": nodes()}, "required": ["kind", "nodes"], "additionalProperties": false, "description": "Hide nodes"},
        {"type": "object", "properties": {"kind": kind("material"), "material": {"type": ["integer", "string", "null"], "description": "Material key; null for the default material"}, "nodes": nodes()}, "required": ["kind", "nodes"], "additionalProperties": false, "description": "Put a material on every part under the nodes"}
    ]})
}

fn actions(desc: &str) -> Value {
    json!({"type": "array", "items": action_schema(), "description": desc})
}

fn choice_schema() -> Value {
    obj(vec![("id", id("Choice id; choice<n> when absent")), ("name", text("Name shown to the customer")), ("actions", actions("What choosing it does, in order"))], &[])
}

/// The argument schema of a `config.*` document command.
pub fn command_schema(name: &str) -> Option<Value> {
    let opt_ref = || id("Option id");
    let choice_ref = || id("Choice id");
    Some(match name {
        "config.add_option" => obj(
            vec![
                ("id", id("Option id; option<n> with the lowest free number when absent")),
                ("name", text("Name shown to the customer; Option <n> when empty")),
                ("index", index("Position in the list; last when absent")),
                ("choices", json!({"type": "array", "items": choice_schema(), "description": "Choices to start with"})),
                ("default", id("Choice in force while nothing is selected; the first choice when absent")),
            ],
            &[],
        ),
        "config.set_option" => obj(
            vec![
                ("option", opt_ref()),
                ("name", text("New name")),
                ("default", json!({"type": ["string", "null"], "description": "New default choice id; null clears it"})),
            ],
            &["option"],
        ),
        "config.remove_option" => obj(vec![("option", opt_ref())], &["option"]),
        "config.move_option" => obj(vec![("option", opt_ref()), ("index", index("New position (clamped)"))], &["option", "index"]),
        "config.add_choice" => obj(
            vec![
                ("option", opt_ref()),
                ("id", id("Choice id; choice<n> with the lowest free number in the option when absent")),
                ("name", text("Name shown to the customer; Choice <n> when empty")),
                ("index", index("Position in the option; last when absent")),
                ("actions", actions("What choosing it does, in order")),
            ],
            &["option"],
        ),
        "config.set_choice" => obj(
            vec![("option", opt_ref()), ("choice", choice_ref()), ("name", text("New name")), ("actions", actions("New action list; replaces the old one"))],
            &["option", "choice"],
        ),
        "config.remove_choice" => obj(vec![("option", opt_ref()), ("choice", choice_ref())], &["option", "choice"]),
        "config.move_choice" => obj(
            vec![("option", opt_ref()), ("choice", choice_ref()), ("index", index("New position in the option (clamped)"))],
            &["option", "choice", "index"],
        ),
        "config.add_rule" => obj(
            vec![
                ("id", id("Rule id; rule<n> with the lowest free number when absent")),
                ("kind", json!({"type": "string", "enum": ["requires", "excludes"], "default": "requires", "description": "requires: target must be on one of choices; excludes: on none of them"})),
                ("option", id("Option whose choice triggers the rule")),
                ("choice", id("The triggering choice")),
                ("target", id("Option the rule restricts (another option)")),
                ("choices", json!({"type": "array", "minItems": 1, "items": {"type": "string"}, "description": "Choices of the target option"})),
            ],
            &["option", "choice", "target", "choices"],
        ),
        "config.remove_rule" => obj(vec![("rule", id("Rule id"))], &["rule"]),
        "config.select" => obj(vec![("option", opt_ref()), ("choice", choice_ref())], &["option", "choice"]),
        "config.apply" => obj(
            vec![("selection", json!({"type": "object", "additionalProperties": {"type": "string"}, "description": "Choice id per option id"}))],
            &["selection"],
        ),
        _ => return None,
    })
}
