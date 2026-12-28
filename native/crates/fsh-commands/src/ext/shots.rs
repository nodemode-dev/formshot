//! Shots: rendering and listing named views of the scene (0.9.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use super::output::{queue_documents, Queued};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_str};
use fsh_scene::shots::shot_document;
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::collections::BTreeMap;

fn list_schema() -> Value {
    json!({"type": "object", "properties": {
        "id": {"type": "string", "description": "Only this shot"},
        "full": {"type": "boolean", "default": false, "description": "Add each shot's captured state (camera, image style, environment, ground, render settings, lights, visibility, variants) under state"}
    }, "additionalProperties": false})
}

/// File name template of shot renders when the arguments give none.
const SHOT_NAME: &str = "{project}_{shot}_{pass}";

fn render_schema() -> Value {
    let mut s = super::output::add_schema();
    if let Some(p) = s.get_mut("properties").and_then(Value::as_object_mut) {
        p.remove("project");
        p.insert(
            "ids".into(),
            json!({"type": "array", "items": {"type": "string"}, "uniqueItems": true, "description": "Shots to render, in this order; every shot in list order when absent"}),
        );
        p.insert(
            "name".into(),
            json!({"type": "string", "description": "File name template without extension; tokens {project} {shot} {camera} {pass} {date} {time} {frame} {job} {width} {height} {samples} {config} {variant}; default {project}_{shot}_{pass}"}),
        );
        p.insert("label".into(), json!({"type": "string", "description": "Free text shown in the list; \"Shot: <name>\" when absent"}));
    }
    s
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "shot.list",
        description: "The document's shots in order: each one's id, name, include flags, a short summary of what it restores, whether the document matches it now, and the nodes it names that are gone (skipped when applied). id lists one shot; full adds the captured state.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: list_schema,
    },
    ExtCommand {
        name: "shot.render",
        description: "Queue one final render per shot (the given ids, or every shot), each of a copy of the document with that shot applied, at the time shown (anim.seek); the document itself is not changed. Takes render.queue_add's output, size, samples, passes, camera and device arguments; the file name's {shot} token is the shot's name (default name {project}_{shot}_{pass}). Answers the new jobs and the queue.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: render_schema,
    },
];

fn render(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    if args.get("project").is_some() {
        return Err(EngineError::args("shot.render renders the open document's shots; it takes no project"));
    }
    let doc = st.editor.document();
    let ids: Vec<String> = match args.get("ids") {
        None | Some(Value::Null) => doc.data().shots.list.iter().map(|s| s.id.clone()).collect(),
        Some(Value::String(s)) => vec![s.clone()],
        Some(Value::Array(a)) => a
            .iter()
            .map(|v| v.as_str().map(str::to_string).ok_or_else(|| EngineError::args("ids must be shot id strings")))
            .collect::<Result<_>>()?,
        Some(_) => return Err(EngineError::args("ids must be a list of shot ids")),
    };
    if ids.is_empty() {
        return Err(EngineError::args("there is no shot to render (shot.add saves one)"));
    }
    let label = get_str(args, "label").filter(|l| !l.trim().is_empty());
    let mut items = Vec::new();
    for id in &ids {
        let shot = doc.data().shots.get(id).ok_or_else(|| EngineError::args(format!("no shot has the id \"{id}\"")))?;
        let mut tokens = BTreeMap::new();
        tokens.insert("shot", shot.name.clone());
        let label = label.map_or_else(|| format!("Shot: {}", shot.name), str::to_string);
        items.push(Queued { doc: shot_document(doc, id)?, label, tokens, time: st.editor.time(), measure: None });
    }
    let mut a = args.clone();
    if let Some(o) = a.as_object_mut() {
        o.remove("ids");
        o.entry("name").or_insert_with(|| Value::String(SHOT_NAME.into()));
    }
    queue_documents(engine, st, &a, items)
}

fn list(st: &State, args: &Value) -> Result<Value> {
    let doc = st.editor.document();
    let only = get_str(args, "id");
    if let Some(id) = only.filter(|id| doc.data().shots.get(id).is_none()) {
        return Err(EngineError::args(format!("no shot has the id \"{id}\"")));
    }
    let full = get_bool(args, "full").unwrap_or(false);
    let shots: Vec<Value> = doc
        .data()
        .shots
        .list
        .iter()
        .filter(|s| only.is_none_or(|id| s.id == id))
        .map(|s| {
            let mut v = json!({
                "id": s.id,
                "name": s.name,
                "include": s.include,
                "included": s.include.names(),
                "summary": s.summary(),
                "matches": s.matches(doc),
                "missing": s.missing(doc).iter().map(|n| n.raw().to_string()).collect::<Vec<_>>(),
                "camera": s.camera.name,
            });
            if full {
                v["state"] = serde_json::to_value(s).unwrap_or(Value::Null);
            }
            v
        })
        .collect();
    Ok(json!({"count": shots.len(), "shots": shots}))
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "shot.list" => Some(list(st, args)),
        "shot.render" => Some(render(engine, st, args)),
        _ => None,
    }
}
