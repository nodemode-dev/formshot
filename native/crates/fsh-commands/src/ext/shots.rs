//! Shots: rendering and listing named views of the scene (0.9.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};

fn list_schema() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "shot.list",
    description: "The document's shots in order: each one's id, name, include flags, a short summary of what it restores, whether the document matches it now, and the nodes it names that are gone (skipped when applied).",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: list_schema,
}];

fn list(st: &State) -> Value {
    let doc = st.editor.document();
    let shots: Vec<Value> = doc
        .data()
        .shots
        .list
        .iter()
        .map(|s| {
            json!({
                "id": s.id,
                "name": s.name,
                "include": s.include,
                "included": s.include.names(),
                "summary": s.summary(),
                "matches": s.matches(doc),
                "missing": s.missing(doc).iter().map(|n| n.raw().to_string()).collect::<Vec<_>>(),
                "camera": s.camera.name,
            })
        })
        .collect();
    json!({"count": shots.len(), "shots": shots})
}

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, _args: &Value) -> Option<Result<Value>> {
    match name {
        "shot.list" => Some(Ok(list(st))),
        _ => None,
    }
}
