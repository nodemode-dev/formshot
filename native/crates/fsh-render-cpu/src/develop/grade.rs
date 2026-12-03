use super::colour::{cat, inverse, matrices, mul, to_f32, M3f, AP1, BRADFORD};
use super::fastmath as fast;
use fsh_core::color::{planckian_xy, ACESCG_LUMINANCE};
use fsh_scene::ImageStyle;

/// Stops added per unit of highlights, shadows, whites and blacks.
pub const TONE_STOPS: f32 = 1.25;
/// Mid grey, the pivot of the tone masks and of contrast.
pub const MID_GREY: f32 = 0.18;
/// Temperature that leaves white balance unchanged: the ACES white.
pub const NEUTRAL_KELVIN: f32 = 6000.0;
/// Delta uv (CIE 1960) per unit of tint.
pub const TINT_DUV: f64 = 3.0e-4;

/// The grade of an image style, prepared once per develop.
#[derive(Clone, Debug)]
pub struct Grade {
    white_balance: Option<M3f>,
    tones: Option<[f32; 4]>,
    saturation: Option<f32>,
    contrast: Option<f32>,
}

fn uv(xy: (f64, f64)) -> (f64, f64) {
    let d = -2.0 * xy.0 + 12.0 * xy.1 + 3.0;
    (4.0 * xy.0 / d, 6.0 * xy.1 / d)
}

fn xy(uv: (f64, f64)) -> [f64; 2] {
    let d = 2.0 * uv.0 - 8.0 * uv.1 + 4.0;
    [3.0 * uv.0 / d, 2.0 * uv.1 / d]
}

fn planck_uv(kelvin: f64) -> (f64, f64) {
    let (x, y) = planckian_xy(kelvin as f32);
    uv((x as f64, y as f64))
}

/// Chromaticity of the white that becomes neutral: the Planckian locus moved to pass through the ACES white at
/// 6000 K, plus `tint` times `TINT_DUV` along the locus normal (positive toward green).
pub fn chosen_white(kelvin: f32, tint: f32) -> [f64; 2] {
    let k = (kelvin as f64).clamp(1667.0, 25000.0);
    let aces = uv((AP1[3][0], AP1[3][1]));
    let p = planck_uv(k);
    let p0 = planck_uv(NEUTRAL_KELVIN as f64);
    let (a, b) = (planck_uv(k * 0.999), planck_uv(k * 1.001));
    let (tu, tv) = (b.0 - a.0, b.1 - a.1);
    let len = (tu * tu + tv * tv).sqrt().max(1.0e-12);
    let (mut nu, mut nv) = (-tv / len, tu / len);
    if nv < 0.0 {
        nu = -nu;
        nv = -nv;
    }
    let t = tint as f64 * TINT_DUV;
    xy((aces.0 + p.0 - p0.0 + t * nu, aces.1 + p.1 - p0.1 + t * nv))
}

/// ACEScg to ACEScg white balance: Bradford adaptation from the chosen white to the ACES white (D60).
pub fn white_balance_matrix(kelvin: f32, tint: f32) -> M3f {
    let m = matrices();
    let adapt = cat(chosen_white(kelvin, tint), AP1[3], &BRADFORD);
    to_f32(&mul(&inverse(&m.ap1_to_xyz), &mul(&adapt, &m.ap1_to_xyz)))
}

#[inline]
fn smoothstep(e0: f32, inv_width: f32, x: f32) -> f32 {
    let t = ((x - e0) * inv_width).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

/// The four tone masks at `ev` stops from mid grey: blacks, shadows, highlights, whites (with the midtones they
/// sum to one). Smoothsteps over -8..-4, -2.5..0, 0..2.5 and 3..7 stops.
#[inline]
pub fn tone_masks(ev: f32) -> [f32; 4] {
    let bs = smoothstep(-8.0, 0.25, ev);
    let sm = smoothstep(-2.5, 0.4, ev);
    let mh = smoothstep(0.0, 0.4, ev);
    let hw = smoothstep(3.0, 0.25, ev);
    [1.0 - bs, bs - sm, mh - hw, hw]
}

impl Grade {
    /// Prepares the grade; `None` parts are identities and are skipped.
    pub fn new(style: &ImageStyle) -> Self {
        let wb = style.temperature != NEUTRAL_KELVIN || style.tint != 0.0;
        let tones = [style.blacks, style.shadows, style.highlights, style.whites];
        Self {
            white_balance: wb.then(|| white_balance_matrix(style.temperature, style.tint)),
            tones: tones.iter().any(|v| *v != 0.0).then(|| tones.map(|v| v * TONE_STOPS)),
            saturation: (style.saturation != 1.0).then_some(style.saturation),
            contrast: (style.contrast != 1.0).then_some(style.contrast),
        }
    }

    /// True when nothing would change.
    pub fn is_identity(&self) -> bool {
        self.white_balance.is_none() && self.tones.is_none() && self.saturation.is_none() && self.contrast.is_none()
    }

    /// Grades a row in place, stage by stage over the whole row (the same arithmetic as `apply`, in loops the
    /// compiler can vectorise).
    pub fn apply_row(&self, row: &mut [[f32; 3]]) {
        if let Some(m) = &self.white_balance {
            row.iter_mut().for_each(|c| *c = super::colour::apply_f(m, *c));
        }
        if let Some(a) = &self.tones {
            for c in row.iter_mut() {
                *c = tones(a, *c);
            }
        }
        if let Some(s) = self.saturation {
            for c in row.iter_mut() {
                let y = lum(*c);
                *c = c.map(|v| y + s * (v - y));
            }
        }
        if let Some(g) = self.contrast {
            for v in row.as_flattened_mut() {
                *v = contrast(g, *v);
            }
        }
    }

    /// Grades one ACEScg colour (after exposure): white balance, tones, saturation, contrast.
    #[inline]
    pub fn apply(&self, c: [f32; 3]) -> [f32; 3] {
        let mut c = c;
        if let Some(m) = &self.white_balance {
            c = super::colour::apply_f(m, c);
        }
        if let Some(a) = &self.tones {
            c = tones(a, c);
        }
        if let Some(s) = self.saturation {
            let y = lum(c);
            c = c.map(|v| y + s * (v - y));
        }
        if let Some(g) = self.contrast {
            c = c.map(|v| contrast(g, v));
        }
        c
    }
}

#[inline]
fn tones(a: &[f32; 4], c: [f32; 3]) -> [f32; 3] {
    let y = lum(c);
    let ev = fast::log2_normal(y.max(1.0e-30) * (1.0 / MID_GREY));
    let ev = if y > 1.0e-30 { ev } else { -100.0 };
    let m = tone_masks(ev);
    let k = fast::exp2_in_range(a[0] * m[0] + a[1] * m[1] + a[2] * m[2] + a[3] * m[3]);
    c.map(|v| v * k)
}

#[inline]
fn contrast(g: f32, v: f32) -> f32 {
    let e = (g * fast::log2_normal(v.max(1.0e-30) * (1.0 / MID_GREY))).clamp(-126.0, 127.0);
    if v > 0.0 {
        MID_GREY * fast::exp2_in_range(e)
    } else {
        0.0
    }
}

#[inline]
fn lum(c: [f32; 3]) -> f32 {
    ACESCG_LUMINANCE[0] * c[0] + ACESCG_LUMINANCE[1] * c[1] + ACESCG_LUMINANCE[2] * c[2]
}
