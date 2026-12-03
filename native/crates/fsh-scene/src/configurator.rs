//! The configurator: options a customer chooses between, each choice naming variants, model sets or shots, and the
//! rules that keep combinations valid.

use serde::{Deserialize, Serialize};

/// The document's configurator.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Configurator {}

impl Configurator {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }
}
