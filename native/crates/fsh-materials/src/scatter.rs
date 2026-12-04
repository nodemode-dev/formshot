use fsh_core::{Rgb, Vec2, Vec3};

use crate::bsdf::{Bsdf, BsdfSample};
use crate::fibre::FibreBsdf;

/// What scatters light at a hit: the layered surface, or a fibre. Same calls as `Bsdf`.
#[derive(Clone, Copy, Debug)]
pub enum Scatter {
    /// A surface.
    Surface(Bsdf),
    /// A fibre.
    Fibre(FibreBsdf),
}

impl Scatter {
    /// The fibre when there is one, else the surface.
    pub fn pick(surface: Bsdf, fibre: Option<FibreBsdf>) -> Self {
        match fibre {
            Some(f) => Self::Fibre(f),
            None => Self::Surface(surface),
        }
    }

    /// True when every lobe is a delta lobe.
    pub fn is_delta_only(&self) -> bool {
        match self {
            Self::Surface(b) => b.is_delta_only(),
            Self::Fibre(_) => false,
        }
    }

    /// Emitted radiance toward `wo` (fibres emit nothing).
    pub fn emission(&self, wo: Vec3) -> Rgb {
        match self {
            Self::Surface(b) => b.emission(wo),
            Self::Fibre(_) => Rgb::BLACK,
        }
    }

    /// Albedo toward `wo` for denoiser guides.
    pub fn albedo(&self, wo: Vec3) -> Rgb {
        match self {
            Self::Surface(b) => b.albedo(wo),
            Self::Fibre(f) => f.albedo(),
        }
    }

    /// Scattering times the cosine at `wi`, and the pdf of sampling `wi`.
    pub fn eval(&self, wo: Vec3, wi: Vec3) -> (Rgb, f32) {
        match self {
            Self::Surface(b) => b.eval(wo, wi),
            Self::Fibre(f) => f.eval(wo, wi),
        }
    }

    /// Samples an incident direction.
    pub fn sample(&self, wo: Vec3, u_lobe: f32, u: Vec2) -> Option<BsdfSample> {
        match self {
            Self::Surface(b) => b.sample(wo, u_lobe, u),
            Self::Fibre(f) => f.sample(wo, u_lobe, u),
        }
    }
}
