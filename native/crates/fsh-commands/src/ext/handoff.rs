//! Models and materials handed over by other Form apps (0.5.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_str};
use fsh_io::family::{self, Inspection};
use fsh_io::{RawScene, Watch};
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::path::Path;

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "handoff.inspect",
    description: "Tell what a file or folder another Form app wrote is (a GoF folder from FormSculpt or FormFabric, a FormSurface export folder of maps, a FormCAD, FormSculpt or FormFabric model) and what it holds, without changing the document.",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: inspect_schema,
}];

fn path_schema() -> Value {
    json!({"type": "string", "minLength": 1, "description": "Absolute path of the file or folder: a GoF folder (holding gof.json), a FormSurface export folder or one of its files, or a model file."})
}

fn item_schema() -> Value {
    json!({"type": ["string", "integer"], "description": "For a GoF folder: the entry's file name, id or name; the newest entry meant for FormShot (target any or formshot) when omitted."})
}

fn inspect_schema() -> Value {
    json!({
        "type": "object",
        "properties": {
            "path": path_schema(),
            "item": item_schema(),
            "read": {"type": "boolean", "default": true, "description": "Read the model too, to count meshes, triangles, materials and textures."}
        },
        "required": ["path"],
        "additionalProperties": false
    })
}

fn item_of(args: &Value) -> Option<String> {
    match args.get("item") {
        Some(Value::String(s)) if !s.trim().is_empty() => Some(s.clone()),
        Some(Value::Number(n)) => Some(n.to_string()),
        _ => None,
    }
}

fn inspection(args: &Value) -> Result<Inspection> {
    let path = get_str(args, "path").filter(|p| !p.trim().is_empty()).ok_or_else(|| EngineError::args("give path: the file or folder another Form app wrote"))?;
    Ok(family::inspect(Path::new(path), item_of(args).as_deref())?)
}

fn contents(raw: &RawScene) -> Value {
    json!({
        "meshes": raw.meshes.iter().filter(|m| !m.indices.is_empty()).count(),
        "triangles": raw.triangle_count(),
        "nodes": raw.nodes.len(),
        "materials": raw.materials.iter().map(|m| m.name.clone()).collect::<Vec<_>>(),
        "textures": raw.textures.len(),
        "unit": raw.unit.map(|u| u.as_str()),
        "up_axis": raw.up_axis.map(|a| a.as_str()),
        "warnings": raw.warnings,
    })
}

fn inspect(args: &Value) -> Result<Value> {
    let insp = inspection(args)?;
    let mut out = insp.to_json();
    if get_bool(args, "read").unwrap_or(true) && (insp.model.is_some() || insp.materials_only()) {
        out["contents"] = match insp.read(&Watch::new()) {
            Ok(raw) => contents(&raw),
            Err(e) => json!({"error": e.to_string(), "code": e.code()}),
        };
    }
    out["ok"] = json!(true);
    Ok(out)
}

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "handoff.inspect" => Some(inspect(args)),
        _ => None,
    }
}
