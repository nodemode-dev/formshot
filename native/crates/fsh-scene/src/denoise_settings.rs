use serde::{Deserialize, Serialize};

use crate::error::{range, Result};

/// Which denoiser runs when `RenderSettings::denoise` is on.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Denoiser {
    /// FormShot's own edge-aware filter (fsh-denoise), on every platform.
    #[default]
    Own,
    /// Open Image Denoise, where the engine has it installed.
    Oidn,
}

/// How much work the denoiser does.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Quality {
    /// Interactive speed.
    Fast,
    /// The balance of speed and detail.
    #[default]
    Balanced,
    /// Final frames.
    High,
}

/// Denoiser choice, quality for the viewport and for final renders, and the blend with the raw picture. Every field
/// is defaulted, and the whole block is left out of the document when it equals the default.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct DenoiseSettings {
    /// Which denoiser runs.
    pub denoiser: Denoiser,
    /// Quality while the viewport refines.
    pub quality_viewport: Quality,
    /// Quality of stills and other final renders.
    pub quality_final: Quality,
    /// Blend with the raw picture, 0 (raw) to 1 (fully denoised).
    pub strength: f32,
}

impl Eq for DenoiseSettings {}

impl Default for DenoiseSettings {
    fn default() -> Self {
        Self { denoiser: Denoiser::Own, quality_viewport: Quality::Fast, quality_final: Quality::High, strength: 1.0 }
    }
}

impl DenoiseSettings {
    /// True when every field has its default value (the block is then not written).
    pub fn is_default(&self) -> bool {
        *self == Self::default()
    }

    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        range("render.denoising.strength", self.strength, 0.0, 1.0)
    }
}
