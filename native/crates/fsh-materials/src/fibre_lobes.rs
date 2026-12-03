//! The pieces of the fibre scattering model of Chiang, Bitterli, Tappan and Burley (A Practical and Controllable Hair
//! and Fur Model for Production Path Tracing, 2016): d'Eon et al.'s energy-conserving longitudinal lobe, a trimmed
//! logistic azimuthal lobe, Fresnel and absorption attenuation per scattering order, and the colour to absorption
//! mapping.

use fsh_core::math::{PI, TWO_PI};
use fsh_core::Rgb;

use crate::fresnel::dielectric;

/// Scattering orders modelled explicitly (R, TT, TRT); the rest is one residual lobe.
pub(crate) const P_MAX: usize = 3;

fn sq(x: f32) -> f32 {
    x * x
}

/// Modified Bessel function of the first kind, order zero (ten terms of its series).
fn bessel_i0(x: f32) -> f32 {
    let x2 = x * x;
    let mut val = 0.0f32;
    let mut term = 1.0f32;
    for i in 0..10 {
        if i > 0 {
            term *= x2 / (4.0 * (i * i) as f32);
        }
        val += term;
    }
    val
}

fn log_bessel_i0(x: f32) -> f32 {
    if x > 12.0 {
        x + 0.5 * (-(TWO_PI).ln() + (1.0 / x).ln() + 1.0 / (8.0 * x))
    } else {
        bessel_i0(x).ln()
    }
}

/// Longitudinal lobe of d'Eon et al. (An Energy-Conserving Hair Reflectance Model, 2011): normalised so that its
/// integral against `cos(theta_i) d theta_i` is one for every outgoing angle; computed in log space for narrow lobes.
pub(crate) fn mp(cos_i: f32, cos_o: f32, sin_i: f32, sin_o: f32, v: f32) -> f32 {
    let a = cos_i * cos_o / v;
    let b = sin_i * sin_o / v;
    let m = if v <= 0.1 {
        (log_bessel_i0(a) - b - 1.0 / v + std::f32::consts::LN_2 + (1.0 / (2.0 * v)).ln()).exp()
    } else {
        ((-b).exp() * bessel_i0(a)) / ((1.0 / v).sinh() * 2.0 * v)
    };
    if m.is_finite() {
        m.max(0.0)
    } else {
        0.0
    }
}

fn logistic(x: f32, s: f32) -> f32 {
    let x = x.abs();
    let e = (-x / s).exp();
    e / (s * sq(1.0 + e))
}

fn logistic_cdf(x: f32, s: f32) -> f32 {
    1.0 / (1.0 + (-x / s).exp())
}

fn trimmed_logistic(x: f32, s: f32, a: f32, b: f32) -> f32 {
    logistic(x, s) / (logistic_cdf(b, s) - logistic_cdf(a, s))
}

/// Samples the logistic of scale `s` trimmed to `a..b`.
pub(crate) fn sample_trimmed_logistic(u: f32, s: f32, a: f32, b: f32) -> f32 {
    let k = logistic_cdf(b, s) - logistic_cdf(a, s);
    let x = -s * (1.0 / (u * k + logistic_cdf(a, s)) - 1.0).ln();
    if x.is_finite() {
        x.clamp(a, b)
    } else {
        0.0
    }
}

/// Azimuthal deflection of order `p` for the entry offset angle `gamma_o` and refracted angle `gamma_t`.
pub(crate) fn phi(p: usize, gamma_o: f32, gamma_t: f32) -> f32 {
    2.0 * p as f32 * gamma_t - 2.0 * gamma_o + p as f32 * PI
}

fn wrap(mut x: f32) -> f32 {
    while x > PI {
        x -= TWO_PI;
    }
    while x < -PI {
        x += TWO_PI;
    }
    x
}

/// Azimuthal lobe of order `p`: a logistic of scale `s` about the deflection, trimmed to one turn.
pub(crate) fn np(dphi: f32, p: usize, s: f32, gamma_o: f32, gamma_t: f32) -> f32 {
    trimmed_logistic(wrap(dphi - phi(p, gamma_o, gamma_t)), s, -PI, PI)
}

/// Attenuation of orders R, TT, TRT and the residual for a fibre of relative index `eta` seen at `cos_theta_o`,
/// entered at offset `h`, with transmittance `t` across one chord.
pub(crate) fn ap(cos_theta_o: f32, eta: f32, h: f32, t: Rgb) -> [Rgb; P_MAX + 1] {
    let cos_gamma_o = (1.0 - h * h).max(0.0).sqrt();
    let f = dielectric(cos_theta_o * cos_gamma_o, eta);
    let a0 = Rgb::splat(f);
    let a1 = t * sq(1.0 - f);
    let a2 = a1 * t * f;
    let denom = (Rgb::WHITE - t * f).max(Rgb::splat(1.0e-6));
    let a3 = a2 * t * f / denom;
    [a0, a1, a2, a3]
}

/// Longitudinal variances of the lobes for longitudinal roughness `beta_m` (Chiang et al., equation 7).
pub(crate) fn variances(beta_m: f32) -> [f32; P_MAX + 1] {
    let b = beta_m.clamp(0.0, 1.0);
    let v0 = sq(0.726 * b + 0.812 * b * b + 3.7 * b.powi(20)).max(1.0e-4);
    [v0, 0.25 * v0, 4.0 * v0, 4.0 * v0]
}

/// Logistic scale for azimuthal roughness `beta_n` (Chiang et al., equation 8).
pub(crate) fn azimuthal_scale(beta_n: f32) -> f32 {
    let b = beta_n.clamp(0.0, 1.0);
    ((PI / 8.0).sqrt() * (0.265 * b + 1.194 * b * b + 5.372 * b.powi(22))).max(1.0e-3)
}

/// Absorption coefficient (per unit radius) giving a fibre of azimuthal roughness `beta_n` roughly the colour `c`
/// after multiple scattering (Chiang et al., equation 9).
pub(crate) fn sigma_a_from_colour(c: Rgb, beta_n: f32) -> Rgb {
    let b = beta_n.clamp(0.0, 1.0);
    let d = 5.969 - 0.215 * b + 2.532 * b.powi(2) - 10.73 * b.powi(3) + 5.574 * b.powi(4) + 0.245 * b.powi(5);
    let one = |x: f32| sq(x.clamp(1.0e-4, 1.0).ln() / d);
    Rgb::new(one(c.r), one(c.g), one(c.b))
}
