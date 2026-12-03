//! A shot's link to material variants and model sets: what is chosen now, and choosing it again.

use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::Result;
use crate::tx::Tx;

pub use crate::variants::VariantChoice;

/// The document's current choice.
pub(crate) fn current(doc: &Document) -> VariantChoice {
    doc.d.variants.choice()
}

/// Applies a choice through the transaction.
pub(crate) fn apply(tx: &mut Tx, c: &VariantChoice) -> Result<ChangeLevel> {
    crate::variants::apply_choice(tx, c)
}
