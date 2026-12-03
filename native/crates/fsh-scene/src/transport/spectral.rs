use serde::{Deserialize, Serialize};

use crate::error::Result;

/// Spectral rendering settings.
#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Spectral {}

impl Spectral {
    /// True when every field has its default value.
    pub fn is_default(&self) -> bool {
        *self == Self::default()
    }

    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        Ok(())
    }
}
