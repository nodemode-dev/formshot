use fsh_core::math::{INV_PI, PI};
use fsh_core::{Frame, Vec2, Vec3};

/// Anisotropy below which the phase function is treated as isotropic.
const G_ISOTROPIC: f32 = 1e-3;
/// Largest |g| used, so the lobe stays finite.
const G_MAX: f32 = 0.99;

/// One direction drawn from a phase function.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PhaseSample {
    /// New propagation direction, unit.
    pub wi: Vec3,
    /// Solid-angle pdf of `wi`, equal to the phase function value (the sampling is exact).
    pub pdf: f32,
}

/// Henyey-Greenstein phase function (Henyey and Greenstein 1941) with anisotropy `g` in -1..1: positive scatters
/// forward. `cos_theta` is the cosine between the propagation direction before and after the scattering event.
pub fn henyey_greenstein(cos_theta: f32, g: f32) -> f32 {
    let g = g.clamp(-G_MAX, G_MAX);
    if g.abs() < G_ISOTROPIC {
        return 0.25 * INV_PI;
    }
    let denom = (1.0 + g * g - 2.0 * g * cos_theta.clamp(-1.0, 1.0)).max(1e-8);
    0.25 * INV_PI * (1.0 - g * g) / (denom * denom.sqrt())
}

/// Draws a new propagation direction after scattering a ray travelling along unit `d`, by inverting the
/// Henyey-Greenstein cumulative distribution of the cosine.
pub fn sample_henyey_greenstein(d: Vec3, g: f32, u: Vec2) -> PhaseSample {
    let g = g.clamp(-G_MAX, G_MAX);
    let cos = if g.abs() < G_ISOTROPIC {
        1.0 - 2.0 * u.x
    } else {
        let s = (1.0 - g * g) / (1.0 - g + 2.0 * g * u.x);
        (1.0 + g * g - s * s) / (2.0 * g)
    }
    .clamp(-1.0, 1.0);
    let sin = (1.0 - cos * cos).max(0.0).sqrt();
    let phi = 2.0 * PI * u.y;
    let local = Vec3::new(sin * phi.cos(), sin * phi.sin(), cos);
    let wi = Frame::from_normal(d).to_world(local).normalize_or(d);
    PhaseSample { wi, pdf: henyey_greenstein(cos, g) }
}
