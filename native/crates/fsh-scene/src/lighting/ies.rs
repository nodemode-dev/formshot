use fsh_core::math::{safe_acos, PI, TWO_PI};
use fsh_core::Vec3;

/// Vertical samples of an [`IesTable`]: the angle from the light's axis, 0 to 180 degrees in steps of 0.5.
pub const IES_VERTICAL: u32 = 361;
/// Horizontal samples of a table that is not symmetric about the axis: 0 to 359 degrees in steps of 1.
pub const IES_HORIZONTAL: u32 = 360;

/// A photometric profile resampled onto a fixed grid for the tracers: relative intensity `D` in 0..1 (the largest
/// value is exactly 1 unless every value is zero) over the vertical angle `gamma` from the light's axis (local -Z) and
/// the horizontal angle `C` about it (0 along local +X, 90 degrees along local +Y).
#[derive(Clone, Debug, PartialEq)]
pub struct IesTable {
    /// 1 for a profile symmetric about the axis, else [`IES_HORIZONTAL`].
    pub horizontal: u32,
    /// `horizontal * IES_VERTICAL` values, row `h` (C = h degrees) holding gamma = 0, 0.5, ..., 180 degrees.
    pub values: Vec<f32>,
    /// Absolute intensity in candela where `D` = 1, after the file's candela multiplier and ballast factors.
    pub peak_candela: f32,
    /// Integral of `D` over the sphere in steradians: lumens per candela of peak.
    pub flux_per_peak: f32,
}

impl IesTable {
    /// Builds a table from relative values; refuses a wrong length, a horizontal count other than 1 or
    /// [`IES_HORIZONTAL`], and values outside 0..1.
    pub fn new(horizontal: u32, values: Vec<f32>, peak_candela: f32) -> Result<Self, String> {
        if horizontal != 1 && horizontal != IES_HORIZONTAL {
            return Err(format!("a table has 1 or {IES_HORIZONTAL} horizontal samples, not {horizontal}"));
        }
        if values.len() != (horizontal * IES_VERTICAL) as usize {
            return Err(format!("a table of {horizontal} rows holds {} values, not {}", horizontal * IES_VERTICAL, values.len()));
        }
        if values.iter().any(|v| !(0.0..=1.0).contains(v)) {
            return Err("table values must lie in 0..1".into());
        }
        if !peak_candela.is_finite() || peak_candela < 0.0 {
            return Err("the peak intensity must be finite and not negative".into());
        }
        let flux_per_peak = Self::integrate(horizontal, &values);
        Ok(Self { horizontal, values, peak_candela, flux_per_peak })
    }

    /// The same intensity in every direction (D = 1, 1 cd peak, 4 pi steradians): the stand-in for a profile that
    /// cannot be loaded, which leaves a lumen or candela light exactly as bright as without a profile.
    pub fn uniform() -> Self {
        Self { horizontal: 1, values: vec![1.0; IES_VERTICAL as usize], peak_candela: 1.0, flux_per_peak: 4.0 * PI }
    }

    /// `sum_v omega_v * mean_h D[h][v]`, where `omega_v = 2 pi (cos a - cos b)` is the solid angle of the band from
    /// `a = max(0, gamma_v - step/2)` to `b = min(pi, gamma_v + step/2)`.
    pub fn integrate(horizontal: u32, values: &[f32]) -> f32 {
        let vn = IES_VERTICAL as usize;
        let hn = horizontal.max(1) as usize;
        let step = PI / (vn - 1) as f32;
        let mut total = 0.0f64;
        for v in 0..vn {
            let g = v as f32 * step;
            let a = (g - 0.5 * step).max(0.0);
            let b = (g + 0.5 * step).min(PI);
            let omega = TWO_PI as f64 * (a.cos() as f64 - b.cos() as f64);
            let mut sum = 0.0f64;
            for h in 0..hn {
                sum += values.get(h * vn + v).copied().unwrap_or(0.0) as f64;
            }
            total += omega * sum / hn as f64;
        }
        total as f32
    }

    /// Relative intensity at vertical angle `gamma` (radians, clamped to 0..pi) and horizontal angle `c` (radians,
    /// wrapped), bilinear in both.
    pub fn relative(&self, gamma: f32, c: f32) -> f32 {
        let vn = IES_VERTICAL as usize;
        let fv = gamma.clamp(0.0, PI) / PI * (vn - 1) as f32;
        let v0 = (fv.floor() as usize).min(vn - 2);
        let t = (fv - v0 as f32).clamp(0.0, 1.0);
        let row = |h: usize| {
            let r = &self.values[h * vn..(h + 1) * vn];
            r[v0] * (1.0 - t) + r[v0 + 1] * t
        };
        if self.horizontal <= 1 {
            return row(0);
        }
        let hn = self.horizontal as usize;
        let wrapped = c - TWO_PI * (c / TWO_PI).floor();
        let fc = wrapped / TWO_PI * hn as f32;
        let base = fc.floor();
        let s = (fc - base).clamp(0.0, 1.0);
        let h0 = (base as i64).rem_euclid(hn as i64) as usize;
        let h1 = (h0 + 1) % hn;
        row(h0) * (1.0 - s) + row(h1) * s
    }

    /// Relative intensity toward a unit direction in the light's local frame (the light emits along -Z), with the
    /// profile turned by `rotation` radians about the axis: `gamma = acos(-d.z)`, `C = atan2(d.y, d.x) - rotation`.
    pub fn relative_local(&self, d: Vec3, rotation: f32) -> f32 {
        let gamma = safe_acos(-d.z);
        let c = d.y.atan2(d.x) - rotation;
        self.relative(gamma, c)
    }
}
