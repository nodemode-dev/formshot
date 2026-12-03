use super::observer::{mul, observer, Observer};
use super::{LAMBDA_MIN, LAMBDA_SPAN};

/// Largest magnitude of the constant coefficient: the sigmoid of a flat 0 or 1 reflectance.
pub const SIGMOID_LIMIT: f32 = 1.0e4;

const MAX_ITERATIONS: usize = 40;
const TOLERANCE: f64 = 1.0e-6;
const STEP: f64 = 1.0e-6;

/// A smooth reflectance spectrum `s(x) = 1/2 + x / (2 sqrt(1 + x^2))` of the quadratic `x = c0 t^2 + c1 t + c2` in
/// `t = (lambda - 360 nm) / 470 nm` (Jakob and Hanika, A Low-Dimensional Function Space for Efficient Spectral
/// Upsampling, 2019); always within 0..1.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Sigmoid(pub [f32; 3]);

impl Sigmoid {
    /// The flat 0 reflectance.
    pub const ZERO: Self = Self([0.0, 0.0, -SIGMOID_LIMIT]);
    /// The flat 1 reflectance.
    pub const ONE: Self = Self([0.0, 0.0, SIGMOID_LIMIT]);

    /// The flat reflectance `v` (0..1), exactly.
    pub fn flat(v: f32) -> Self {
        if v.is_nan() || v <= 0.0 {
            return Self::ZERO;
        }
        if v >= 1.0 {
            return Self::ONE;
        }
        let v = v as f64;
        let x = (2.0 * v - 1.0) / (2.0 * (v * (1.0 - v)).sqrt());
        Self([0.0, 0.0, (x as f32).clamp(-SIGMOID_LIMIT, SIGMOID_LIMIT)])
    }

    /// Value at normalised wavelength `t`.
    pub fn at(&self, t: f32) -> f32 {
        let c = self.0;
        let x = (c[0] * t + c[1]) * t + c[2];
        let s = 0.5 + 0.5 * x / (1.0 + x * x).sqrt();
        if s.is_finite() {
            s
        } else if x > 0.0 {
            1.0
        } else {
            0.0
        }
    }

    /// Value at `lambda_nm` nanometres.
    pub fn eval(&self, lambda_nm: f32) -> f32 {
        self.at((lambda_nm - LAMBDA_MIN) / LAMBDA_SPAN)
    }
}

fn sigmoid64(c: &[f64; 3], t: f64) -> f64 {
    let x = (c[0] * t + c[1]) * t + c[2];
    let s = 0.5 + 0.5 * x / (1.0 + x * x).sqrt();
    if s.is_finite() {
        s
    } else if x > 0.0 {
        1.0
    } else {
        0.0
    }
}

fn lab(o: &Observer, xyz: [f64; 3]) -> [f64; 3] {
    let f = |v: f64| {
        let d = 6.0 / 29.0;
        if v > d * d * d {
            v.cbrt()
        } else {
            v / (3.0 * d * d) + 4.0 / 29.0
        }
    };
    let [fx, fy, fz] = [0, 1, 2].map(|k| f(xyz[k] / o.white_xyz[k]));
    [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)]
}

/// XYZ of the reflectance `c` lit by the working white.
fn reflected_xyz(o: &Observer, c: &[f64; 3]) -> [f64; 3] {
    let n = o.cmf.len();
    let mut xyz = [0.0f64; 3];
    for (i, (m, w)) in o.cmf.iter().zip(&o.white).enumerate() {
        let s = sigmoid64(c, i as f64 / (n - 1) as f64) * w;
        for k in 0..3 {
            xyz[k] += m[k] * s;
        }
    }
    xyz
}

/// The ACEScg colour of the reflectance `s` lit by the working white (what `solve_sigmoid` matches).
pub fn sigmoid_rgb(s: &Sigmoid) -> [f64; 3] {
    let o = observer();
    let xyz = reflected_xyz(o, &s.0.map(f64::from));
    super::observer::invert(&o.rgb_to_xyz).map_or([0.0; 3], |m| mul(&m, xyz))
}

fn residual(o: &Observer, c: &[f64; 3], target: &[f64; 3]) -> [f64; 3] {
    let l = lab(o, reflected_xyz(o, c));
    [l[0] - target[0], l[1] - target[1], l[2] - target[2]]
}

fn norm(r: &[f64; 3]) -> f64 {
    (r[0] * r[0] + r[1] * r[1] + r[2] * r[2]).sqrt()
}

fn solve3(j: &[[f64; 3]; 3], r: &[f64; 3]) -> Option<[f64; 3]> {
    let inv = super::observer::invert(j)?;
    let d = mul(&inv, *r);
    d.iter().all(|v| v.is_finite()).then_some([-d[0], -d[1], -d[2]])
}

/// The three coefficients of the sigmoid whose reflectance, lit by the working white (the ACES white's daylight
/// spectrum) and seen by the CIE 1931 2 degree observer, has the ACEScg colour `rgb` (clamped to 0..1), found by
/// Gauss-Newton on the CIELAB difference from `init`. Returns the coefficients (normalised wavelength, as
/// `Sigmoid`) and the remaining CIELAB distance; colours a reflectance cannot reach end at the nearest one found.
pub fn solve_sigmoid(rgb: [f64; 3], init: [f64; 3]) -> ([f64; 3], f64) {
    let o = observer();
    let rgb = rgb.map(|v| if v.is_finite() { v.clamp(0.0, 1.0) } else { 0.0 });
    let target = lab(o, mul(&o.rgb_to_xyz, rgb));
    let mut c = if init.iter().all(|v| v.is_finite()) { init } else { [0.0; 3] };
    let mut r = residual(o, &c, &target);
    let mut e = norm(&r);
    for _ in 0..MAX_ITERATIONS {
        if e < TOLERANCE {
            break;
        }
        let mut j = [[0.0f64; 3]; 3];
        for k in 0..3 {
            let h = STEP * (1.0 + c[k].abs());
            let mut ck = c;
            ck[k] += h;
            let rk = residual(o, &ck, &target);
            for row in 0..3 {
                j[row][k] = (rk[row] - r[row]) / h;
            }
        }
        let Some(d) = solve3(&j, &r) else { break };
        let mut step = 1.0;
        let mut moved = false;
        for _ in 0..12 {
            let cn = [c[0] + d[0] * step, c[1] + d[1] * step, c[2] + d[2] * step];
            let rn = residual(o, &cn, &target);
            let en = norm(&rn);
            if en < e {
                c = cn;
                r = rn;
                e = en;
                moved = true;
                break;
            }
            step *= 0.5;
        }
        if !moved {
            break;
        }
    }
    (c, e)
}
