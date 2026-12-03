//! The configurator's link to material variants, model sets and shots (`variants::apply_variant`,
//! `variants::apply_model_set`, `shots::apply_shot`), so a choice changes them inside the configurator's own step.

use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::Result;
use crate::tx::Tx;

/// Makes `variant` the active variant of `set` through the transaction.
pub(crate) fn apply_variant(tx: &mut Tx, set: &str, variant: &str) -> Result<ChangeLevel> {
    crate::variants::apply_variant(tx, set, variant)
}

/// Shows the model set `id` and hides the nodes of the other model sets through the transaction.
pub(crate) fn apply_model_set(tx: &mut Tx, id: &str) -> Result<ChangeLevel> {
    crate::variants::apply_model_set(tx, id)
}

/// Applies the shot `id` through the transaction.
pub(crate) fn apply_shot(tx: &mut Tx, id: &str) -> Result<ChangeLevel> {
    crate::shots::apply_shot(tx, id)
}

/// Whether a variant exists.
pub(crate) fn has_variant(doc: &Document, set: &str, variant: &str) -> Option<bool> {
    Some(doc.d.variants.set(set).is_some_and(|s| s.variants.iter().any(|v| v.id == variant)))
}

/// Whether a model set exists.
pub(crate) fn has_model_set(doc: &Document, id: &str) -> Option<bool> {
    Some(doc.d.variants.model_set(id).is_some())
}

/// Whether a shot exists.
pub(crate) fn has_shot(doc: &Document, id: &str) -> Option<bool> {
    Some(doc.d.shots.get(id).is_some())
}

/// Names of the active variants, one per variant set in set order, for the `{variant}` file name token.
pub fn active_variant_names(doc: &Document) -> Vec<String> {
    doc.d
        .variants
        .sets
        .iter()
        .filter_map(|s| s.active.as_deref().and_then(|a| s.variants.iter().find(|v| v.id == a)).map(|v| v.name.clone()))
        .collect()
}
