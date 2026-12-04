use std::sync::OnceLock;

use super::cie::{CMF, CMF_FIRST_NM, DAYLIGHT, DAYLIGHT_STEP_NM};

/// ACES white chromaticity (SMPTE ST 2065-1), the white of ACEScg.
pub const ACES_WHITE_XY: [f64; 2] = [0.32168, 0.33767];

/// AP1 primaries (the ACEScg R, G and B chromaticities, Academy S-2014-004).
pub const AP1_XY: [[f64; 3]; 2] = [[0.713, 0.165, 0.128], [0.293, 0.830, 0.044]];

/// The white `Rgb::from_kelvin` adapts from (D65, the white of linear sRGB) to the ACES white.
pub const D65_XY: [f64; 2] = [0.3127, 0.3290];

/// The CIE 1931 observer at 1 nm, the working white's illuminant and the matrices between XYZ and ACEScg.
pub(crate) struct Observer {
    pub cmf: Vec<[f64; 3]>,
    pub white: Vec<f64>,
    pub adapt: Vec<f64>,
    pub white_xyz: [f64; 3],
    pub rgb_to_xyz: [[f64; 3]; 3],
    pub unit: f32,
    pub cmf32: Vec<[f32; 3]>,
    pub white32: Vec<f32>,
    pub xyz_to_rgb32: [[f32; 3]; 3],
}

pub(crate) fn mul(m: &[[f64; 3]; 3], v: [f64; 3]) -> [f64; 3] {
    [0, 1, 2].map(|r| m[r][0] * v[0] + m[r][1] * v[1] + m[r][2] * v[2])
}

pub(crate) fn invert(m: &[[f64; 3]; 3]) -> Option<[[f64; 3]; 3]> {
    let c = |r: usize, k: usize| m[(r + 1) % 3][(k + 1) % 3] * m[(r + 2) % 3][(k + 2) % 3] - m[(r + 1) % 3][(k + 2) % 3] * m[(r + 2) % 3][(k + 1) % 3];
    let det = m[0][0] * c(0, 0) + m[0][1] * c(0, 1) + m[0][2] * c(0, 2);
    if !det.is_finite() || det.abs() < 1.0e-300 {
        return None;
    }
    Some([0, 1, 2].map(|r| [0, 1, 2].map(|k| c(k, r) / det)))
}

/// The CIE daylight spectrum through chromaticity `xy` (CIE 015:2018, M1 and M2 unrounded), at 1 nm from 360 nm.
fn daylight(xy: [f64; 2]) -> Vec<f64> {
    let (x, y) = (xy[0], xy[1]);
    let m = 0.0241 + 0.2562 * x - 0.7341 * y;
    let m1 = (-1.3515 - 1.7703 * x + 5.9114 * y) / m;
    let m2 = (0.0300 - 31.4424 * x + 30.0717 * y) / m;
    let at = |k: usize| {
        let d = DAYLIGHT[k.min(DAYLIGHT.len() - 1)];
        d[0] as f64 + m1 * d[1] as f64 + m2 * d[2] as f64
    };
    let step = DAYLIGHT_STEP_NM as usize;
    (0..CMF.len())
        .map(|i| {
            let (k, f) = (i / step, (i % step) as f64 / step as f64);
            at(k) * (1.0 - f) + at(k + 1) * f
        })
        .collect()
}

fn build() -> Observer {
    let cmf: Vec<[f64; 3]> = CMF.iter().map(|c| c.map(f64::from)).collect();
    let mut white = daylight(ACES_WHITE_XY);
    let y: f64 = cmf.iter().zip(&white).map(|(c, w)| c[1] * w).sum();
    for w in white.iter_mut() {
        *w /= y;
    }
    let mut white_xyz = [0.0f64; 3];
    for (c, w) in cmf.iter().zip(&white) {
        for k in 0..3 {
            white_xyz[k] += c[k] * w;
        }
    }
    let p: [[f64; 3]; 3] = [0, 1, 2].map(|r| {
        [0, 1, 2].map(|k| {
            let (x, y) = (AP1_XY[0][k], AP1_XY[1][k]);
            [x / y, 1.0, (1.0 - x - y) / y][r]
        })
    });
    let identity = [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]];
    let s = invert(&p).map_or([1.0; 3], |pi| mul(&pi, white_xyz));
    let rgb_to_xyz = [0, 1, 2].map(|r| [0, 1, 2].map(|k| p[r][k] * s[k]));
    let xyz_to_rgb = invert(&rgb_to_xyz).unwrap_or(identity);
    let adapt = daylight(ACES_WHITE_XY).iter().zip(daylight(D65_XY)).map(|(a, b)| if b > 0.0 { a / b } else { 1.0 }).collect();
    Observer {
        unit: cmf.iter().map(|c| c[1]).sum::<f64>() as f32,
        adapt,
        cmf32: CMF.to_vec(),
        white32: white.iter().map(|&w| w as f32).collect(),
        xyz_to_rgb32: xyz_to_rgb.map(|r| r.map(|v| v as f32)),
        cmf,
        white,
        white_xyz,
        rgb_to_xyz,
    }
}

/// The shared observer, built at first use.
pub(crate) fn observer() -> &'static Observer {
    static O: OnceLock<Observer> = OnceLock::new();
    O.get_or_init(build)
}

impl Observer {
    fn lerp_index(lambda_nm: f32) -> (usize, f32) {
        let x = (lambda_nm - CMF_FIRST_NM).clamp(0.0, (CMF.len() - 1) as f32);
        let i = (x as usize).min(CMF.len() - 2);
        (i, x - i as f32)
    }

    /// x-bar, y-bar, z-bar at `lambda_nm`, linearly interpolated.
    pub fn cmf_at(&self, lambda_nm: f32) -> [f32; 3] {
        let (i, f) = Self::lerp_index(lambda_nm);
        let (a, b) = (self.cmf32[i], self.cmf32[i + 1]);
        [0, 1, 2].map(|k| a[k] + (b[k] - a[k]) * f)
    }

    /// The ratio of the ACES white's daylight spectrum to D65's at `lambda_nm`: the spectral form of the adaptation
    /// from D65 to the ACES white that `Rgb::from_kelvin` applies.
    pub fn adapt_at(&self, lambda_nm: f32) -> f32 {
        let (i, f) = Self::lerp_index(lambda_nm);
        let (a, b) = (self.adapt[i], self.adapt[i + 1]);
        (a + (b - a) * f as f64) as f32
    }

    /// The working white's illuminant at `lambda_nm`, scaled so its luminance (the integral against y-bar) is 1.
    pub fn white_at(&self, lambda_nm: f32) -> f32 {
        let (i, f) = Self::lerp_index(lambda_nm);
        let (a, b) = (self.white32[i], self.white32[i + 1]);
        a + (b - a) * f
    }
}
