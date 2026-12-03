//! Motion blur: how long the shutter stays open while parts, lights and the camera move.

use serde::{Deserialize, Serialize};

use crate::error::Result;

/// Motion blur settings of a render. Every field is defaulted, and the block is left out of the document when it
/// equals the default.
#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct MotionBlur {}

impl MotionBlur {
    /// True when every field has its default value.
    pub fn is_default(&self) -> bool {
        *self == Self::default()
    }

    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        Ok(())
    }
}
