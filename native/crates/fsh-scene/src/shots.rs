//! Shots: named views of the scene (camera, look, lighting, visibility and output) kept in the document.

use serde::{Deserialize, Serialize};

/// The document's shots.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Shots {}

impl Shots {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }
}
