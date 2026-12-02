//! The material library: presets, search, thumbnails and drops (0.6.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use serde_json::Value;

pub(super) static COMMANDS: &[ExtCommand] = &[];

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, _name: &str, _args: &Value) -> Option<Result<Value>> {
    None
}
