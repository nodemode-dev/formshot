//! The configurator's link to material variants, model sets and shots, written against the Turn 5 contract
//! (`variants::apply_variant`, `variants::apply_model_set`, `shots::apply_shot`, `Variants::choice`). Until those land,
//! each function answers that the feature is not available; connecting them changes only this file.

use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::tx::Tx;

fn unavailable(what: &str) -> SceneError {
    SceneError::InvalidArguments(format!("{what} are not available in this build yet, so a choice cannot apply them"))
}

/// Makes `variant` the active variant of `set` through the transaction.
pub(crate) fn apply_variant(_tx: &mut Tx, _set: &str, _variant: &str) -> Result<ChangeLevel> {
    Err(unavailable("material variants"))
}

/// Shows the model set `id` and hides the nodes of the other model sets through the transaction.
pub(crate) fn apply_model_set(_tx: &mut Tx, _id: &str) -> Result<ChangeLevel> {
    Err(unavailable("model sets"))
}

/// Applies the shot `id` through the transaction.
pub(crate) fn apply_shot(_tx: &mut Tx, _id: &str) -> Result<ChangeLevel> {
    Err(unavailable("shots"))
}

/// Whether a variant exists: `None` while variants are not connected.
pub(crate) fn has_variant(_doc: &Document, _set: &str, _variant: &str) -> Option<bool> {
    None
}

/// Whether a model set exists: `None` while model sets are not connected.
pub(crate) fn has_model_set(_doc: &Document, _id: &str) -> Option<bool> {
    None
}

/// Whether a shot exists: `None` while shots are not connected.
pub(crate) fn has_shot(_doc: &Document, _id: &str) -> Option<bool> {
    None
}

/// Names of the active variants, one per variant set in set order, for the `{variant}` file name token.
pub fn active_variant_names(_doc: &Document) -> Vec<String> {
    Vec::new()
}
