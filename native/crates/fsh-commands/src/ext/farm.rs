//! The render farm's commands: workers, the token and batches sent to other machines (0.14.0). Native only;
//! in the browser build the group is empty.

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use serde_json::Value;

pub(super) static COMMANDS: &[ExtCommand] = &[];

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, _name: &str, _args: &Value) -> Option<Result<Value>> {
    None
}
