//! Material templates: rules that put library materials on imported parts by name (0.9.0).

mod model;
mod store;

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use serde_json::Value;

pub(super) static COMMANDS: &[ExtCommand] = &[];

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, _name: &str, _args: &Value) -> Option<Result<Value>> {
    None
}
