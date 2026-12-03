//! Adapter to the variants contract (SEAMS.md: `VariantChoice`, `Variants::choice`, `variants::apply_choice`).
//! Until variants.rs carries them, the choice is defined here with the contract's fields and the two calls answer
//! "nothing chosen" and "nothing to change"; connecting them is swapping the three items below for the real ones.

use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::Result;
use crate::tx::Tx;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

/// What is chosen: the active variant per variant set and the active model set.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct VariantChoice {
    /// Variant set id to the id of its active variant.
    #[serde(skip_serializing_if = "BTreeMap::is_empty")]
    pub variants: BTreeMap<String, String>,
    /// Active model set id.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub model_set: Option<String>,
}

impl VariantChoice {
    /// True when nothing is chosen.
    pub fn is_default(&self) -> bool {
        *self == Self::default()
    }
}

/// The document's current choice (`doc.data().variants.choice()` once variants lands).
pub(crate) fn current(_doc: &Document) -> VariantChoice {
    VariantChoice::default()
}

/// Applies a choice through the transaction (`crate::variants::apply_choice` once variants lands).
pub(crate) fn apply(_tx: &mut Tx, _c: &VariantChoice) -> Result<ChangeLevel> {
    Ok(ChangeLevel::None)
}
