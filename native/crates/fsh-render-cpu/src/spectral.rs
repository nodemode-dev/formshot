//! Spectral rendering: hero wavelength sampling, the uplift of working-space (ACEScg) colours to spectra, emitter
//! and blackbody spectra, and the film's conversion of three spectral samples back to ACEScg.

mod cie;
mod media;
mod observer;
mod scene;
mod table;
mod uplift;

use fsh_core::Rgb;

pub(crate) use media::walk_at;
pub(crate) use scene::{LampSpectrum, SpectralScene};
pub use observer::{ACES_WHITE_XY, AP1_XY};
pub use table::{uplift_lookup, uplift_table_z, UPLIFT_TABLE_RES};
pub use uplift::{sigmoid_rgb, solve_sigmoid, Sigmoid, SIGMOID_LIMIT};

use observer::observer;

/// Shortest wavelength sampled, nanometres.
pub const LAMBDA_MIN: f32 = 360.0;
/// Longest wavelength sampled, nanometres.
pub const LAMBDA_MAX: f32 = 830.0;
/// `LAMBDA_MAX - LAMBDA_MIN`.
pub const LAMBDA_SPAN: f32 = LAMBDA_MAX - LAMBDA_MIN;

/// Second radiation constant, micrometre kelvin.
const PLANCK_C2_UM_K: f64 = 14_387.77;

/// Wavelength for a uniform number `u` from the visible-range density `0.0039398042 / cosh^2(0.0072 (lambda - 538))`
/// on 360..830 nm (Radziszewski, Boryczko and Alda, An Improved Technique for Full Spectral Rendering, 2009).
pub fn sample_visible_wavelength(u: f32) -> f32 {
    let a = (0.856_910_6 - 1.827_502 * u.clamp(0.0, 1.0)).clamp(-0.999_999, 0.999_999);
    (538.0 - 138.888_89 * a.atanh()).clamp(LAMBDA_MIN, LAMBDA_MAX)
}

/// Density of `sample_visible_wavelength` at `lambda_nm`, per nanometre.
pub fn visible_wavelength_pdf(lambda_nm: f32) -> f32 {
    if !(LAMBDA_MIN..=LAMBDA_MAX).contains(&lambda_nm) {
        return 0.0;
    }
    let c = (0.0072 * (lambda_nm - 538.0)).cosh();
    0.003_939_804 / (c * c)
}

/// The three wavelengths of one camera path: the hero in channel 0 and two more whose sample numbers are the hero's
/// rotated by a third and two thirds (Wilkie, Nawaz, Droske, Weidlich and Hanika, Hero Wavelength Spectral Sampling,
/// 2014), each marginally distributed by the visible density, so `Rgb` throughputs carry one value per wavelength.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Wavelengths {
    /// Wavelengths in nanometres; index 0 is the hero.
    pub lambda: [f32; 3],
    /// Their densities per nanometre.
    pub pdf: [f32; 3],
    t: [f32; 3],
    white: [f32; 3],
    film: [[f32; 3]; 3],
}

impl Wavelengths {
    /// The wavelengths of sample number `u`.
    pub fn sample(u: f32) -> Self {
        let o = observer();
        let lambda = [0.0f32, 1.0, 2.0].map(|k| {
            let v = u + k / 3.0;
            sample_visible_wavelength(if v >= 1.0 { v - 1.0 } else { v })
        });
        let pdf = lambda.map(visible_wavelength_pdf);
        let film = [0, 1, 2].map(|i| {
            let m = o.cmf_at(lambda[i]);
            let w = if pdf[i] > 0.0 { 1.0 / (3.0 * pdf[i] * o.unit) } else { 0.0 };
            let x = &o.xyz_to_rgb32;
            [0, 1, 2].map(|r| (x[r][0] * m[0] + x[r][1] * m[1] + x[r][2] * m[2]) * w)
        });
        let white = lambda.map(|l| o.white_at(l) * o.unit);
        Self { lambda, pdf, t: lambda.map(|l| (l - LAMBDA_MIN) / LAMBDA_SPAN), white, film }
    }

    /// A reflectance at the three wavelengths.
    pub fn reflectance(&self, s: &Sigmoid) -> Rgb {
        Rgb::new(s.at(self.t[0]), s.at(self.t[1]), s.at(self.t[2]))
    }

    /// An emitter's radiance at the three wavelengths.
    pub fn emitter(&self, e: &Emitter) -> Rgb {
        if e.scale <= 0.0 {
            return Rgb::BLACK;
        }
        let s = &e.sigmoid;
        Rgb::new(s.at(self.t[0]) * self.white[0], s.at(self.t[1]) * self.white[1], s.at(self.t[2]) * self.white[2]) * e.scale
    }

    /// A blackbody's radiance at the three wavelengths, of luminance `luminance`.
    pub fn blackbody(&self, b: &Blackbody, luminance: f32) -> Rgb {
        Rgb::new(b.eval(self.lambda[0]), b.eval(self.lambda[1]), b.eval(self.lambda[2])) * (luminance * observer().unit)
    }

    /// ACEScg of spectral radiance samples at the three wavelengths: CIE XYZ estimated as the mean over the samples of
    /// the matching functions times the value over the density, then the XYZ to AP1 matrix of the working white.
    /// Spectral radiance is carried times the width of y-bar (its integral, about 106.9 nm), so values sit at the
    /// scale of ACEScg values and the integrator's indirect clamp acts alike in both modes.
    pub fn film(&self, l: Rgb) -> Rgb {
        let f = &self.film;
        Rgb::new(
            l.r * f[0][0] + l.g * f[1][0] + l.b * f[2][0],
            l.r * f[0][1] + l.g * f[1][1] + l.b * f[2][1],
            l.r * f[0][2] + l.g * f[1][2] + l.b * f[2][2],
        )
    }
}

/// Largest channel of the reflectance an emitter colour is uplifted as: half way up, where the uplift reaches
/// more saturated colours than at 1 and the table stays clear of its flat-white corner.
pub const EMITTER_PEAK: f32 = 0.5;

/// An emitted spectrum from a working-space colour: the reflectance sigmoid of the colour scaled to a largest
/// channel of `EMITTER_PEAK`, times the working white's illuminant, times `scale`; a white emitter is the illuminant.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Emitter {
    /// Shape.
    pub sigmoid: Sigmoid,
    /// The colour's largest channel over `EMITTER_PEAK`.
    pub scale: f32,
}

impl Emitter {
    /// No emission.
    pub const BLACK: Self = Self { sigmoid: Sigmoid::ZERO, scale: 0.0 };

    fn parts(c: Rgb) -> Option<(f32, [f32; 3])> {
        if !c.is_finite() {
            return None;
        }
        let c = c.non_negative();
        let m = c.r.max(c.g).max(c.b) / EMITTER_PEAK;
        (m > 0.0).then(|| (m, [c.r / m, c.g / m, c.b / m]))
    }

    /// From the uplift table (for colours that change per hit or per direction).
    pub fn lookup(c: Rgb) -> Self {
        Self::parts(c).map_or(Self::BLACK, |(m, n)| Self { sigmoid: uplift_lookup(n), scale: m })
    }

    /// Solved exactly (for constant colours).
    pub fn solve(c: Rgb) -> Self {
        Self::parts(c).map_or(Self::BLACK, |(m, n)| Self { sigmoid: reflectance(n), scale: m })
    }
}

/// The reflectance sigmoid of an ACEScg colour (clamped to 0..1), solved from the table's estimate; greys are exact.
pub fn reflectance(rgb: [f32; 3]) -> Sigmoid {
    let c = rgb.map(|v| if v.is_finite() { v.clamp(0.0, 1.0) } else { 0.0 });
    if c[0] == c[1] && c[1] == c[2] {
        return Sigmoid::flat(c[0]);
    }
    let guess = uplift_lookup(c);
    let (solved, err) = solve_sigmoid(c.map(f64::from), guess.0.map(f64::from));
    if err.is_finite() && solved.iter().all(|v| v.is_finite()) {
        Sigmoid(solved.map(|v| v as f32))
    } else {
        guess
    }
}

/// A blackbody spectrum (Planck's law) at `kelvin`, times the ratio of the ACES white's daylight to D65 (the
/// adaptation RGB mode gives Kelvin colours, so a light keeps its look across modes), scaled to luminance 1.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Blackbody {
    /// Temperature in kelvin.
    pub kelvin: f32,
    norm: f32,
}

fn planck(lambda_nm: f64, kelvin: f64) -> f64 {
    let um = lambda_nm * 1.0e-3;
    let x = PLANCK_C2_UM_K / (um * kelvin);
    if x > 700.0 {
        return 0.0;
    }
    1.0 / (um.powi(5) * x.exp_m1())
}

impl Blackbody {
    /// The spectrum at `kelvin` (clamped to 500..100000).
    pub fn new(kelvin: f32) -> Self {
        let k = (kelvin as f64).clamp(500.0, 1.0e5);
        let o = observer();
        let y: f64 = o.cmf.iter().zip(&o.adapt).enumerate().map(|(i, (c, a))| c[1] * a * planck(LAMBDA_MIN as f64 + i as f64, k)).sum();
        Self { kelvin: k as f32, norm: if y > 0.0 { (1.0 / y) as f32 } else { 0.0 } }
    }

    /// Relative spectral radiance at `lambda_nm`.
    pub fn eval(&self, lambda_nm: f32) -> f32 {
        planck(lambda_nm as f64, self.kelvin as f64) as f32 * observer().adapt_at(lambda_nm) * self.norm
    }

    /// The temperature whose `Rgb::from_kelvin` colour a light colour is (the colour a Kelvin light keeps in the
    /// snapshot), when one matches within 1e-4 per channel after normalising luminance; `None` for other colours.
    pub fn detect(emission: Rgb) -> Option<Self> {
        let y = emission.luminance();
        if !(y > 0.0 && y.is_finite()) {
            return None;
        }
        let c = emission / y;
        let err = |k: f32| {
            let d = Rgb::from_kelvin(k) - c;
            d.r * d.r + d.g * d.g + d.b * d.b
        };
        let (lo, hi) = (1667.0f32.ln(), 25000.0f32.ln());
        let steps = 64;
        let at = |i: usize| (lo + (hi - lo) * i as f32 / steps as f32).exp();
        let best = (0..=steps).min_by(|&a, &b| err(at(a)).total_cmp(&err(at(b))))?;
        let (mut a, mut b) = (at(best.saturating_sub(1)).ln(), at((best + 1).min(steps)).ln());
        let g = 0.618_034f32;
        for _ in 0..48 {
            let (x1, x2) = (b - g * (b - a), a + g * (b - a));
            if err(x1.exp()) < err(x2.exp()) {
                b = x2;
            } else {
                a = x1;
            }
        }
        let k = (0.5 * (a + b)).exp();
        let k = [k, k.round(), (k / 10.0).round() * 10.0, (k / 100.0).round() * 100.0].into_iter().min_by(|&x, &y| err(x).total_cmp(&err(y)))?;
        let d = Rgb::from_kelvin(k) - c;
        (d.r.abs().max(d.g.abs()).max(d.b.abs()) < 1.0e-4).then(|| Self::new(k))
    }
}
