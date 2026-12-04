//! Light transport options of a render that are not tied to one material or one part: spectral rendering and
//! caustics.

mod caustics;
mod spectral;

pub use caustics::{Caustics, CausticsMode, DEFAULT_PHOTONS, DEFAULT_SHRINK, MAX_PHOTONS, MAX_RADIUS, MIN_PHOTONS};
pub use spectral::Spectral;

use serde::{Deserialize, Serialize};

use crate::error::Result;

/// Light transport options. Every field is defaulted, and the block is left out of the document when it equals the
/// default.
#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Transport {
    /// Spectral rendering.
    #[serde(skip_serializing_if = "Spectral::is_default")]
    pub spectral: Spectral,
    /// Caustics.
    #[serde(skip_serializing_if = "Caustics::is_default")]
    pub caustics: Caustics,
}

impl Transport {
    /// True when every field has its default value.
    pub fn is_default(&self) -> bool {
        *self == Self::default()
    }

    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        self.spectral.validate()?;
        self.caustics.validate()
    }
}
