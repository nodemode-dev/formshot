use fsh_core::Rgb;

use crate::film::{film_conductor, film_dielectric};

/// Fraunhofer F (486.1327 nm) and C (656.2725 nm) lines: `1/lambda_F^2 - 1/lambda_C^2` in inverse square micrometres.
pub const ABBE_SPAN: f32 = 1.909_624_6;

/// Representative wavelengths of the ACEScg R, G and B channels in micrometres: for each channel the wavelength whose
/// Cauchy ior is the channel-sensitivity-weighted mean ior, `(integral r_c lambda^-2 / integral r_c)^-1/2` over the
/// positive part of the channel's colour-matching function (CIE 1931, ACES white).
pub const CHANNEL_WAVELENGTHS: [f32; 3] = [0.5882, 0.5422, 0.4526];

/// `1/lambda_c^2 - 1/lambda_d^2` for each channel, lambda_d = 587.5618 nm (the d line), inverse square micrometres.
pub const CHANNEL_DISPERSION: [f32; 3] = [-6.282_304_6e-3, 5.049_531e-1, 1.985_068_8];

/// Wavelength-dependent optics of a surface beyond `SurfaceInputs`: thin-film iridescence and dispersion (OpenPBR 1.1).
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Optics {
    /// Thin-film coverage, 0..1; 0 is no film.
    pub film_weight: f32,
    /// Film thickness in micrometres.
    pub film_thickness: f32,
    /// Film index of refraction.
    pub film_ior: f32,
    /// Cauchy slope per unit of `(ior_d - 1)`: `B = (ior_d - 1) * dispersion`, square micrometres; 0 is no dispersion.
    pub dispersion: f32,
}

fn finite_or(v: f32, d: f32) -> f32 {
    if v.is_finite() {
        v
    } else {
        d
    }
}

impl Optics {
    /// No film and no dispersion.
    pub const NONE: Self = Self { film_weight: 0.0, film_thickness: 0.0, film_ior: 1.0, dispersion: 0.0 };

    /// From the OpenPBR parameters (thickness in micrometres), sanitized; a scale or Abbe number of 0 turns dispersion off.
    pub fn new(film_weight: f32, film_thickness: f32, film_ior: f32, dispersion_scale: f32, abbe: f32) -> Self {
        let weight = finite_or(film_weight, 0.0).clamp(0.0, 1.0);
        let thickness = finite_or(film_thickness, 0.5).clamp(0.0, 10.0);
        let ior = finite_or(film_ior, 1.4).clamp(1.0, 4.0);
        let scale = finite_or(dispersion_scale, 0.0).clamp(0.0, 1.0);
        let abbe = finite_or(abbe, 0.0);
        let dispersion = if scale > 0.0 && abbe > 0.0 { scale / (abbe * ABBE_SPAN) } else { 0.0 };
        Self { film_weight: weight, film_thickness: thickness, film_ior: ior, dispersion }
    }

    /// True when a film is present.
    pub fn has_film(&self) -> bool {
        self.film_weight > 0.0
    }

    /// True when the ior varies with wavelength.
    pub fn is_dispersive(&self) -> bool {
        self.dispersion > 0.0
    }

    /// Ior at channel `c`'s representative wavelength from the ior at the d line (Cauchy two-term fit).
    pub fn channel_ior(&self, ior_d: f32, c: usize) -> f32 {
        ior_d + (ior_d - 1.0) * self.dispersion * CHANNEL_DISPERSION[c.min(2)]
    }

    /// Ior at wavelength `lambda_nm` (nanometres) from the ior at the d line: the Cauchy law `n = A + B / lambda^2`
    /// through n_d whose `n_F - n_C` gives the material's Abbe number, for spectral rendering.
    pub fn wavelength_ior(&self, ior_d: f32, lambda_nm: f32) -> f32 {
        let um = (lambda_nm * 1.0e-3).max(0.1);
        ior_d + (ior_d - 1.0) * self.dispersion * (1.0 / (um * um) - D_LINE_INV_SQ)
    }
}

/// `1/lambda_d^2` for the d line (587.5618 nm), inverse square micrometres.
const D_LINE_INV_SQ: f32 = 2.896_629;

/// Channel picked by a uniform number in [0, 1): 0, 1 or 2, each with probability one third.
pub fn dispersion_channel(u: f32) -> usize {
    let c = (u * 3.0) as usize;
    c.min(2)
}

/// Reflectance in ACEScg of a film (`film_ior`, `thickness` micrometres) over a dielectric (`base_ior`), both iors
/// relative to the medium above, at incidence cosine `cos`: Belcour and Barla's Airy summation, no blending by weight.
pub fn thin_film_dielectric(cos: f32, film_ior: f32, thickness: f32, base_ior: f32) -> Rgb {
    film_dielectric(cos, film_ior, base_ior, thickness)
}

/// As `thin_film_dielectric` over a conductor of complex ior `n + i k` per channel.
pub fn thin_film_conductor(cos: f32, film_ior: f32, thickness: f32, n: Rgb, k: Rgb) -> Rgb {
    film_conductor(cos, film_ior, n, k, thickness)
}
