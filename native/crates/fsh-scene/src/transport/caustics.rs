use serde::{Deserialize, Serialize};

use crate::error::{range, Result, SceneError};

/// Photons traced per render pass when the document does not say.
pub const DEFAULT_PHOTONS: u32 = 200_000;
/// Fewest photons per pass accepted.
pub const MIN_PHOTONS: u32 = 1_000;
/// Most photons per pass accepted: with every photon stored (32 bytes each), one pass's map stays near 64 MB.
pub const MAX_PHOTONS: u32 = 2_000_000;
/// Default share each pass keeps of the new photons' weight (the alpha of progressive photon mapping).
pub const DEFAULT_SHRINK: f32 = 0.7;
/// Largest gather radius accepted, in metres.
pub const MAX_RADIUS: f32 = 100.0;

/// How the CPU path tracer renders caustics: light from small lights focused by glass, liquids and polished metal
/// onto diffuse surfaces.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CausticsMode {
    /// Path tracing alone, as before: caustics from small lights are blurred by roughness regularisation or missing.
    #[default]
    Off,
    /// Progressive photon mapping of caustic paths: every pass traces photons from the lights through glass and
    /// polished surfaces, and camera paths gather them on diffuse surfaces.
    Photons,
}

impl CausticsMode {
    fn is_off(&self) -> bool {
        *self == Self::Off
    }
}

fn is_default_photons(v: &u32) -> bool {
    *v == DEFAULT_PHOTONS
}

fn is_zero(v: &f32) -> bool {
    *v == 0.0
}

fn is_default_shrink(v: &f32) -> bool {
    *v == DEFAULT_SHRINK
}

/// Caustics settings. Off (the default) renders exactly as before; photons adds a photon pass before every sample
/// pass on the CPU and the GPU path refuses the scene.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Caustics {
    /// Off or photons.
    #[serde(skip_serializing_if = "CausticsMode::is_off")]
    pub mode: CausticsMode,
    /// Photons traced from the lights per render pass.
    #[serde(skip_serializing_if = "is_default_photons")]
    pub photons: u32,
    /// Gather radius of the first pass in metres; 0 picks it from the size of the glass and metal parts and the
    /// photon count.
    #[serde(skip_serializing_if = "is_zero")]
    pub radius: f32,
    /// Share of the new photons each pass keeps as the radius shrinks (0.1 to 1; 1 never shrinks it).
    #[serde(skip_serializing_if = "is_default_shrink")]
    pub shrink: f32,
}

impl Default for Caustics {
    fn default() -> Self {
        Self { mode: CausticsMode::Off, photons: DEFAULT_PHOTONS, radius: 0.0, shrink: DEFAULT_SHRINK }
    }
}

impl Caustics {
    /// True when every field has its default value.
    pub fn is_default(&self) -> bool {
        *self == Self::default()
    }

    /// True when photons are traced.
    pub fn enabled(&self) -> bool {
        self.mode == CausticsMode::Photons
    }

    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        if !(MIN_PHOTONS..=MAX_PHOTONS).contains(&self.photons) {
            return Err(SceneError::value(
                "render.transport.caustics.photons",
                format!("{} is outside {MIN_PHOTONS}..{MAX_PHOTONS}", self.photons),
            ));
        }
        range("render.transport.caustics.radius", self.radius, 0.0, MAX_RADIUS)?;
        range("render.transport.caustics.shrink", self.shrink, 0.1, 1.0)
    }
}
