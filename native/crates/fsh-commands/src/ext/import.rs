//! Import options, progress, cancel and re-import (0.5.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::get_str;
use fsh_io::Watch;
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

mod options;
mod probe;
mod run;

use options::ImportArgs;

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "import.probe",
    description: "Read a model file without changing the document: {format, units_declared, units_guess, unit_guessed, up_axis, bounds: {min, max, size} in file units, triangles, meshes, nodes, materials, warnings}.",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: probe_schema,
}];

fn probe_schema() -> Value {
    let mut p = serde_json::Map::new();
    p.insert("path".into(), json!({"type": "string", "description": "Model file to read"}));
    object(p, &["path"])
}

fn need_path(args: &Value, command: &str) -> Result<PathBuf> {
    get_str(args, "path").filter(|p| !p.is_empty()).map(PathBuf::from).ok_or_else(|| EngineError::args(format!("{command} needs path")))
}

fn object(props: serde_json::Map<String, Value>, required: &[&str]) -> Value {
    json!({"type": "object", "properties": props, "required": required})
}

/// The `file.import` argument schema (the catalogue's engine table asks for it).
pub(crate) fn file_import_schema() -> Value {
    object(options::properties(), &["path"])
}

/// `file.import` (and `file.open` of a model): reads the options, imports now, one undo step.
pub(crate) fn import_now(engine: &Engine, st: &mut State, path: &Path, args: &Value, frame: Option<bool>) -> Result<Value> {
    let a = ImportArgs::parse(args, frame)?;
    let prepared = run::prepare(path, &a, st.editor.document(), &Watch::new())?;
    run::apply(engine, st, prepared, &a)
}

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "import.probe" => need_path(args, name).and_then(|p| probe::probe(&p)),
        _ => return None,
    })
}
