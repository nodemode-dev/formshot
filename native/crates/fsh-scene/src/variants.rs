//! Material variants and model sets: alternative looks and alternative parts of one product, kept in the document.

use serde::{Deserialize, Serialize};

/// The document's material variants and model sets.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Variants {}

impl Variants {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }
}
