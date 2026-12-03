//! Measurements: distances, dimensions and angles placed on the model and kept in the document.

use serde::{Deserialize, Serialize};

/// The document's measurements.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Measurements {}

impl Measurements {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }
}
