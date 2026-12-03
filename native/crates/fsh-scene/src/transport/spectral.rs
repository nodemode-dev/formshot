use serde::{Deserialize, Serialize};

use crate::error::Result;

/// Spectral rendering settings. Off (the default) renders in the working colour space (ACEScg) as before; on, the
/// CPU path tracer carries three wavelengths per path (a hero and two rotations) and the GPU path refuses the scene.
#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Spectral {
    /// Render spectrally on the CPU.
    pub enabled: bool,
}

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
