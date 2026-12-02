//! Import options, progress, cancel and re-import (0.5.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use fsh_io::Watch;
use serde_json::Value;
use std::path::Path;

mod options;
mod run;

use options::ImportArgs;

pub(super) static COMMANDS: &[ExtCommand] = &[];

fn object(props: serde_json::Map<String, Value>, required: &[&str]) -> Value {
    serde_json::json!({"type": "object", "properties": props, "required": required})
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

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, _name: &str, _args: &Value) -> Option<Result<Value>> {
    None
}
