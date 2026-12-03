use fsh_core::color::{srgb_encode, ACESCG_TO_LINEAR_SRGB};
use fsh_render_cpu::{aces_encode, white_balance_matrix, MID_GREY, NEUTRAL_KELVIN, TONE_STOPS};
use fsh_scene::{ImageStyle, ToneMap};

type M3 = [[f64; 3]; 3];
type M3f = [[f32; 3]; 3];
pub type Col3 = [[f32; 4]; 3];

pub const TONE_NEUTRAL: u32 = 0;
pub const TONE_AGX: u32 = 1;
pub const TONE_ACES: u32 = 2;
pub const TONE_SRGB: u32 = 3;
pub const TONE_RAW: u32 = 4;
pub const TONE_LUT: u32 = 5;

pub const GRADE_WB: u32 = 1;
pub const GRADE_TONES: u32 = 2;
pub const GRADE_SATURATION: u32 = 4;
pub const GRADE_CONTRAST: u32 = 8;

pub const FX_CA: u32 = 1;
pub const FX_VIGNETTE: u32 = 2;
pub const FX_BLOOM: u32 = 4;
pub const FX_SHARPEN: u32 = 8;

const AP0: [[f64; 2]; 4] = [[0.7347, 0.2653], [0.0, 1.0], [0.0001, -0.077], [0.32168, 0.33767]];
const AP1: [[f64; 2]; 4] = [[0.713, 0.293], [0.165, 0.830], [0.128, 0.044], [0.32168, 0.33767]];
const REC709: [[f64; 2]; 4] = [[0.64, 0.33], [0.30, 0.60], [0.15, 0.06], [0.3127, 0.3290]];
const REC2020: [[f64; 2]; 4] = [[0.708, 0.292], [0.170, 0.797], [0.131, 0.046], [0.3127, 0.3290]];
const BRADFORD: M3 = [[0.8951, 0.2664, -0.1614], [-0.7502, 1.7135, 0.0367], [0.0389, -0.0685, 1.0296]];

const AGX_INSET: M3 = [
    [0.856_627_153_315_983, 0.095_121_240_538_158_8, 0.048_251_606_145_858_3],
    [0.137_318_972_929_847, 0.761_241_990_602_591, 0.101_439_036_467_562],
    [0.111_898_212_999_95, 0.076_799_418_603_190_3, 0.811_302_368_396_859],
];
const AGX_OUTSET_INVERSE: M3 = [
    [0.899_796_955_911_611, 0.087_199_619_202_835_1, 0.013_003_424_885_555],
    [0.111_420_988_957_48, 0.875_575_586_156_966, 0.013_003_424_885_554_8],
    [0.111_420_988_957_48, 0.087_199_619_202_834_9, 0.801_379_391_839_686],
];

/// Matrices, curve constants and 8-bit thresholds shared by every frame (group 0 binding 4).
#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
pub struct Spaces {
    pub acescg_to_srgb: Col3,
    pub ap1_to_rec2020: Col3,
    pub rec2020_to_rec709: Col3,
    pub agx_inset: Col3,
    pub agx_outset: Col3,
    pub ap1_to_ap0: Col3,
    pub ap0_to_ap1: Col3,
    pub ap1_to_xyz: Col3,
    pub odt_to_rec709: Col3,
    pub rrt_sat: Col3,
    pub odt_sat: Col3,
    pub ap1_y: [f32; 4],
    pub agx: [f32; 4],
    pub rrt_k: [f32; 4],
    pub rrt_k2: [f32; 4],
    pub odt_k: [f32; 4],
    pub odt_k2: [f32; 4],
    pub srgb_q: [[f32; 4]; 64],
    pub aces_q: [[f32; 4]; 64],
}

/// The image style of one frame (group 0 binding 0).
#[repr(C)]
#[derive(Clone, Copy, Default, bytemuck::Pod, bytemuck::Zeroable)]
pub struct Look {
    pub gain: f32,
    pub tone: u32,
    pub transparent: u32,
    pub premultiply: u32,
    pub width: u32,
    pub height: u32,
    pub grade: u32,
    pub effects: u32,
    pub wb: Col3,
    pub tones: [f32; 4],
    pub grading: [f32; 4],
    pub lens: [f32; 4],
    pub vig: [f32; 4],
    pub shaper: [f32; 4],
    pub bloom: [f32; 4],
    pub sharp: [f32; 4],
}

fn mul(a: &M3, b: &M3) -> M3 {
    let mut m = [[0.0; 3]; 3];
    for (i, row) in m.iter_mut().enumerate() {
        for (j, v) in row.iter_mut().enumerate() {
            *v = a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j];
        }
    }
    m
}

fn apply(m: &M3, v: [f64; 3]) -> [f64; 3] {
    [
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    ]
}

fn inverse(m: &M3) -> M3 {
    let c = |r0: usize, c0: usize, r1: usize, c1: usize| m[r0][c0] * m[r1][c1] - m[r0][c1] * m[r1][c0];
    let det = m[0][0] * c(1, 1, 2, 2) - m[0][1] * c(1, 0, 2, 2) + m[0][2] * c(1, 0, 2, 1);
    let d = 1.0 / det;
    [
        [c(1, 1, 2, 2) * d, -c(0, 1, 2, 2) * d, c(0, 1, 1, 2) * d],
        [-c(1, 0, 2, 2) * d, c(0, 0, 2, 2) * d, -c(0, 0, 1, 2) * d],
        [c(1, 0, 2, 1) * d, -c(0, 0, 2, 1) * d, c(0, 0, 1, 1) * d],
    ]
}

fn to_f32(m: &M3) -> M3f {
    m.map(|r| r.map(|v| v as f32))
}

fn xy_to_xyz(x: f64, y: f64) -> [f64; 3] {
    [x / y, 1.0, (1.0 - x - y) / y]
}

fn rgb_to_xyz(p: &[[f64; 2]; 4]) -> M3 {
    let cols = [xy_to_xyz(p[0][0], p[0][1]), xy_to_xyz(p[1][0], p[1][1]), xy_to_xyz(p[2][0], p[2][1])];
    let pm = [[cols[0][0], cols[1][0], cols[2][0]], [cols[0][1], cols[1][1], cols[2][1]], [cols[0][2], cols[1][2], cols[2][2]]];
    let s = apply(&inverse(&pm), xy_to_xyz(p[3][0], p[3][1]));
    [
        [pm[0][0] * s[0], pm[0][1] * s[1], pm[0][2] * s[2]],
        [pm[1][0] * s[0], pm[1][1] * s[1], pm[1][2] * s[2]],
        [pm[2][0] * s[0], pm[2][1] * s[1], pm[2][2] * s[2]],
    ]
}

fn cat(src_xy: [f64; 2], dst_xy: [f64; 2]) -> M3 {
    let s = apply(&BRADFORD, xy_to_xyz(src_xy[0], src_xy[1]));
    let d = apply(&BRADFORD, xy_to_xyz(dst_xy[0], dst_xy[1]));
    let k = [[d[0] / s[0], 0.0, 0.0], [0.0, d[1] / s[1], 0.0], [0.0, 0.0, d[2] / s[2]]];
    mul(&inverse(&BRADFORD), &mul(&k, &BRADFORD))
}

fn conversion(src: &[[f64; 2]; 4], dst: &[[f64; 2]; 4]) -> M3 {
    mul(&inverse(&rgb_to_xyz(dst)), &mul(&cat(src[3], dst[3]), &rgb_to_xyz(src)))
}

/// Column-major, each column padded to four floats: a WGSL `mat3x3<f32>` acting like `m` on column vectors.
pub fn cols(m: &M3f) -> Col3 {
    std::array::from_fn(|j| [m[0][j], m[1][j], m[2][j], 0.0])
}

fn sat_matrix(s: f32, y: [f32; 3]) -> M3f {
    let mut m = [[0.0; 3]; 3];
    for (i, row) in m.iter_mut().enumerate() {
        for (j, v) in row.iter_mut().enumerate() {
            *v = (1.0 - s) * y[j] + if i == j { s } else { 0.0 };
        }
    }
    m
}

fn agx_scale(lx: f32, ly: f32, tx: f32, ty: f32) -> f32 {
    let a = (2.4 * (lx - tx)).powf(-1.5);
    let b = (2.4 * (lx - tx) / (ly - ty)).powf(1.5) - 1.0;
    (a * b).powf(-1.0 / 1.5)
}

struct Spline<const N: usize> {
    coefs_low: [f32; N],
    coefs_high: [f32; N],
    min: (f32, f32),
    mid: (f32, f32),
    max: (f32, f32),
    slope_low: f32,
    slope_high: f32,
}

const RRT: Spline<6> = Spline {
    coefs_low: [-4.0, -4.0, -3.157_376_6, -0.485_25, 1.847_732_5, 1.847_732_5],
    coefs_high: [-0.718_548_24, 2.081_030_6, 3.668_124, 4.0, 4.0, 4.0],
    min: (0.18 / 32768.0, 0.0001),
    mid: (0.18, 4.8),
    max: (0.18 * 262_144.0, 10000.0),
    slope_low: 0.0,
    slope_high: 0.0,
};

impl<const N: usize> Spline<N> {
    fn fwd(&self, x: f32) -> f32 {
        let knots = (N - 2) as f32;
        let logx = x.max(5.960_464_5e-8).log10();
        let (lmin, lmid, lmax) = (self.min.0.log10(), self.mid.0.log10(), self.max.0.log10());
        let quad = |coefs: &[f32; N], lo: f32, hi: f32| {
            let kc = (knots - 1.0) * (logx - lo) / (hi - lo);
            let j = (kc as usize).min(N - 3);
            let t = kc - j as f32;
            let (c0, c1, c2) = (coefs[j], coefs[j + 1], coefs[j + 2]);
            t * t * (0.5 * c0 - c1 + 0.5 * c2) + t * (-c0 + c1) + (0.5 * c0 + 0.5 * c1)
        };
        let logy = if logx <= lmin {
            logx * self.slope_low + (self.min.1.log10() - self.slope_low * lmin)
        } else if logx < lmid {
            quad(&self.coefs_low, lmin, lmid)
        } else if logx < lmax {
            quad(&self.coefs_high, lmid, lmax)
        } else {
            logx * self.slope_high + (self.max.1.log10() - self.slope_high * lmax)
        };
        10f32.powf(logy)
    }

    fn constants(&self) -> ([f32; 4], [f32; 4]) {
        (
            [self.min.0.log10(), self.mid.0.log10(), self.max.0.log10(), self.min.1.log10()],
            [self.max.1.log10(), self.slope_low, self.slope_high, 0.0],
        )
    }
}

fn odt_spline() -> Spline<10> {
    Spline {
        coefs_low: [-1.698_97, -1.698_97, -1.477_9, -1.229_1, -0.864_8, -0.448, 0.005_18, 0.451_108_03, 0.911_374_4, 0.911_374_4],
        coefs_high: [0.515_438_7, 0.847_043_8, 1.135_8, 1.380_2, 1.519_7, 1.598_5, 1.646_7, 1.674_609_1, 1.687_873_3, 1.687_873_3],
        min: (RRT.fwd(0.18 * 2f32.powf(-6.5)), 0.02),
        mid: (RRT.fwd(0.18), 4.8),
        max: (RRT.fwd(0.18 * 2f32.powf(6.5)), 48.0),
        slope_low: 0.0,
        slope_high: 0.04,
    }
}

fn quant(v: f32) -> u8 {
    (v * 255.0 + 0.5).clamp(0.0, 255.0) as u8
}

/// For each 8-bit code k the smallest f32 x in 0..1 whose `round(clamp(encode(x)) * 255)` reaches k (bisected on the
/// bit pattern, as fsh-render-cpu's `Quantizer`), 2 for codes never reached; four to a vector.
pub fn thresholds(encode: impl Fn(f32) -> f32) -> [[f32; 4]; 64] {
    let mut t = [2.0f32; 256];
    t[0] = -1.0;
    let one = 1.0f32.to_bits();
    for (k, slot) in t.iter_mut().enumerate().skip(1) {
        if quant(encode(1.0)) < k as u8 {
            continue;
        }
        if quant(encode(0.0)) >= k as u8 {
            *slot = 0.0;
            continue;
        }
        let (mut lo, mut hi) = (0u32, one);
        while hi - lo > 1 {
            let mid = lo + (hi - lo) / 2;
            if quant(encode(f32::from_bits(mid))) >= k as u8 {
                hi = mid;
            } else {
                lo = mid;
            }
        }
        *slot = f32::from_bits(hi);
    }
    std::array::from_fn(|i| [t[4 * i], t[4 * i + 1], t[4 * i + 2], t[4 * i + 3]])
}

impl Spaces {
    /// Every constant the develop shader reads, computed as fsh-render-cpu's develop computes them.
    pub fn new() -> Self {
        let ap1_to_xyz = rgb_to_xyz(&AP1);
        let ap0_to_xyz = rgb_to_xyz(&AP0);
        let ap1_y = [ap1_to_xyz[1][0] as f32, ap1_to_xyz[1][1] as f32, ap1_to_xyz[1][2] as f32];
        let px = 10.0f32 / 16.5;
        let py = MID_GREY.powf(1.0 / 2.4);
        let (rrt_k, rrt_k2) = RRT.constants();
        let (odt_k, odt_k2) = odt_spline().constants();
        Spaces {
            acescg_to_srgb: cols(&ACESCG_TO_LINEAR_SRGB),
            ap1_to_rec2020: cols(&to_f32(&conversion(&AP1, &REC2020))),
            rec2020_to_rec709: cols(&to_f32(&conversion(&REC2020, &REC709))),
            agx_inset: cols(&to_f32(&AGX_INSET)),
            agx_outset: cols(&to_f32(&inverse(&AGX_OUTSET_INVERSE))),
            ap1_to_ap0: cols(&to_f32(&mul(&inverse(&ap0_to_xyz), &ap1_to_xyz))),
            ap0_to_ap1: cols(&to_f32(&mul(&inverse(&ap1_to_xyz), &ap0_to_xyz))),
            ap1_to_xyz: cols(&to_f32(&ap1_to_xyz)),
            odt_to_rec709: cols(&to_f32(&mul(&inverse(&rgb_to_xyz(&REC709)), &cat(AP0[3], REC709[3])))),
            rrt_sat: cols(&sat_matrix(0.96, ap1_y)),
            odt_sat: cols(&sat_matrix(0.93, ap1_y)),
            ap1_y: [ap1_y[0], ap1_y[1], ap1_y[2], 0.0],
            agx: [px, py, -agx_scale(1.0, 1.0, 1.0 - px, 1.0 - py), agx_scale(1.0, 1.0, px, py)],
            rrt_k,
            rrt_k2,
            odt_k,
            odt_k2,
            srgb_q: thresholds(srgb_encode),
            aces_q: thresholds(aces_encode),
        }
    }
}

/// Display transform code of a style; an OpenColorIO choice is `TONE_LUT` only when its table is ready.
pub fn tone_code(t: ToneMap, lut_ready: bool) -> u32 {
    match t {
        ToneMap::Neutral => TONE_NEUTRAL,
        ToneMap::Ocio(_) if lut_ready => TONE_LUT,
        ToneMap::Ocio(_) => TONE_NEUTRAL,
        ToneMap::Agx => TONE_AGX,
        ToneMap::Aces => TONE_ACES,
        ToneMap::Srgb => TONE_SRGB,
        ToneMap::Raw => TONE_RAW,
    }
}

impl Look {
    /// The frame's style for a `width` x `height` film, as fsh-render-cpu's `develop` prepares it.
    pub fn new(style: &ImageStyle, width: u32, height: u32, transparent: bool, premultiply: bool, tone: u32) -> Self {
        let gain = if style.exposure.is_finite() { 2.0f32.powf(style.exposure.clamp(-20.0, 20.0)) } else { 1.0 };
        let mut grade = 0;
        let mut wb = cols(&[[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]);
        if style.temperature != NEUTRAL_KELVIN || style.tint != 0.0 {
            grade |= GRADE_WB;
            wb = cols(&white_balance_matrix(style.temperature, style.tint));
        }
        let tones = [style.blacks, style.shadows, style.highlights, style.whites];
        if tones.iter().any(|v| *v != 0.0) {
            grade |= GRADE_TONES;
        }
        if style.saturation != 1.0 {
            grade |= GRADE_SATURATION;
        }
        if style.contrast != 1.0 {
            grade |= GRADE_CONTRAST;
        }
        let mut effects = 0;
        if style.chromatic_aberration != 0.0 {
            effects |= FX_CA;
        }
        if style.vignette != 0.0 {
            effects |= FX_VIGNETTE;
        }
        if style.bloom > 0.0 {
            effects |= FX_BLOOM;
        }
        if style.sharpen > 0.0 {
            effects |= FX_SHARPEN;
        }
        let k = style.chromatic_aberration;
        let (hw, hh) = (width as f32 / 2.0, height as f32 / 2.0);
        let rad = (hw * hw + hh * hh).sqrt();
        let rho = style.vignette_roundness;
        let ax = hw * std::f32::consts::SQRT_2 * (1.0 - rho) + rad * rho;
        let ay = hh * std::f32::consts::SQRT_2 * (1.0 - rho) + rad * rho;
        let corner = ((hw / ax).powi(2) + (hh / ay).powi(2)).sqrt().max(1.0e-6);
        let vk = ((1.0 - style.vignette.clamp(0.0, 0.95)).powf(-0.5) - 1.0).max(0.0).sqrt();
        let t = MID_GREY * style.bloom_threshold.exp2();
        Look {
            gain,
            tone,
            transparent: transparent as u32,
            premultiply: premultiply as u32,
            width,
            height,
            grade,
            effects,
            wb,
            tones: tones.map(|v| v * TONE_STOPS),
            grading: [style.saturation, style.contrast, 0.0, 0.0],
            lens: [1.0 / (1.0 + k), 1.0 / (1.0 - k), 0.0, 0.0],
            vig: [ax, ay, corner, vk],
            shaper: [0.0; 4],
            bloom: [t, t * style.bloom_knee, style.bloom, 0.0],
            sharp: [style.sharpen, 0.0, 0.0, 0.0],
        }
    }
}

/// Normalised Gaussian taps of fsh-render-cpu's effects (radius ceil(3 sigma), at least 1), centre at index radius.
pub fn kernel(sigma: f32) -> Vec<f32> {
    let r = (3.0 * sigma).ceil().max(1.0) as i32;
    let mut k: Vec<f32> = (-r..=r).map(|i| (-((i * i) as f32) / (2.0 * sigma * sigma)).exp()).collect();
    let s: f32 = k.iter().sum();
    k.iter_mut().for_each(|v| *v /= s);
    k
}

/// How a Gaussian of `sigma` pixels over a `w` x `h` plane is made, as fsh-render-cpu's `gaussian`: `levels` 2x2 box
/// halvings (sizes listed), then a direct blur of `rest` at the smallest size, enlarged bilinearly by `scale`.
pub struct Pyramid {
    pub levels: u32,
    pub sizes: Vec<(u32, u32)>,
    pub rest: f32,
    pub scale: f32,
}

pub fn pyramid(w: u32, h: u32, sigma: f32) -> Pyramid {
    if sigma < 4.0 || w < 16 || h < 16 {
        return Pyramid { levels: 0, sizes: vec![(w, h)], rest: sigma, scale: 1.0 };
    }
    let mut levels = (sigma / 2.0).log2().floor().max(0.0) as u32;
    while levels > 0 && (w >> levels < 4 || h >> levels < 4) {
        levels -= 1;
    }
    let scale = (1u32 << levels) as f32;
    let var_down = (4f32.powi(levels as i32) - 1.0) / 12.0;
    let rest = (sigma * sigma - var_down).max(0.0).sqrt() / scale;
    let mut sizes = vec![(w, h)];
    for _ in 0..levels {
        let (cw, ch) = *sizes.last().unwrap_or(&(w, h));
        sizes.push((cw.div_ceil(2), ch.div_ceil(2)));
    }
    Pyramid { levels, sizes, rest, scale }
}

pub const BUF_IMG: u32 = 0;
pub const BUF_TMP: u32 = 1;
pub const BUF_PYR: u32 = 2;
pub const MODE_PLAIN: u32 = 0;
pub const MODE_BRIGHT: u32 = 1;
pub const MODE_LOG_LUM: u32 = 2;
const MAX_TAPS: usize = 63;

/// One dispatch's parameters (group 0 binding 5, at a dynamic offset).
#[repr(C)]
#[derive(Clone, Copy, Default, bytemuck::Pod, bytemuck::Zeroable)]
pub struct Step {
    pub src: u32,
    pub dst: u32,
    pub aux: u32,
    pub mode: u32,
    pub w: u32,
    pub h: u32,
    pub sw: u32,
    pub sh: u32,
    pub radius: u32,
    pub levels: u32,
    pub partial: u32,
    pub keep: u32,
    pub scale: f32,
    pub src_buf: u32,
    pub dst_buf: u32,
    pub aux_buf: u32,
    pub weights: [[f32; 4]; 16],
}

/// Entry points after the resolve, in the order a frame may run them.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Stage {
    Lens,
    Halve,
    BlurH,
    BlurV,
    Sums,
    Reduce,
    Bloom,
    Sharpen,
    Display,
}

impl Stage {
    pub const ALL: [Stage; 9] = [Stage::Lens, Stage::Halve, Stage::BlurH, Stage::BlurV, Stage::Sums, Stage::Reduce, Stage::Bloom, Stage::Sharpen, Stage::Display];

    pub fn entry(self) -> &'static str {
        match self {
            Stage::Lens => "lens",
            Stage::Halve => "halve",
            Stage::BlurH => "blur_h",
            Stage::BlurV => "blur_v",
            Stage::Sums => "sums",
            Stage::Reduce => "reduce",
            Stage::Bloom => "bloom",
            Stage::Sharpen => "sharpen",
            Stage::Display => "display",
        }
    }
}

pub struct Dispatch {
    pub stage: Stage,
    pub step: Step,
    pub groups: (u32, u32),
}

/// The frame after the resolve: dispatches, and the elements of the pyramid buffer they need.
pub struct Plan {
    pub dispatches: Vec<Dispatch>,
    pub pyr: u32,
    pub planes: u32,
    pub tmp: bool,
}

fn groups(w: u32, h: u32) -> (u32, u32) {
    (w.div_ceil(8), h.div_ceil(8))
}

fn taps(sigma: f32) -> (u32, [[f32; 4]; 16]) {
    let mut k = kernel(sigma);
    if k.len() > MAX_TAPS {
        k = kernel((MAX_TAPS / 2) as f32 / 3.0);
    }
    let mut w = [[0.0f32; 4]; 16];
    for (i, v) in k.iter().enumerate() {
        w[i / 4][i % 4] = *v;
    }
    ((k.len() / 2) as u32, w)
}

/// Dispatches for a Gaussian of `sigma` of plane `plane` read in `mode`, appending pyramid levels from `pyr`; returns
/// the step fields that read the blurred result back at full size (`glow_at`) and the pyramid elements used.
fn gaussian(out: &mut Vec<Dispatch>, w: u32, h: u32, plane: u32, mode: u32, sigma: f32, pyr: u32) -> (Step, u32) {
    let p = pyramid(w, h, sigma);
    if p.levels == 0 {
        let (radius, weights) = taps(sigma);
        let s = Step { src: plane, mode, w, h, radius, src_buf: BUF_IMG, dst_buf: BUF_TMP, weights, ..Step::default() };
        out.push(Dispatch { stage: Stage::BlurH, step: s, groups: groups(w, h) });
        return (Step { levels: 0, aux: 0, aux_buf: BUF_TMP, radius, weights, ..Step::default() }, pyr);
    }
    let mut off = pyr;
    let (mut src_buf, mut src, mut src_mode) = (BUF_IMG, plane, mode);
    for l in 1..=p.levels as usize {
        let (sw, sh) = p.sizes[l - 1];
        let (nw, nh) = p.sizes[l];
        let s = Step { src, mode: src_mode, src_buf, sw, sh, w: nw, h: nh, dst: off, dst_buf: BUF_PYR, ..Step::default() };
        out.push(Dispatch { stage: Stage::Halve, step: s, groups: groups(nw, nh) });
        (src_buf, src, src_mode) = (BUF_PYR, off, MODE_PLAIN);
        off += nw * nh;
    }
    let (cw, ch) = p.sizes[p.levels as usize];
    let (half_blur, blurred) = (off, off + cw * ch);
    off += 2 * cw * ch;
    let (radius, weights) = taps(p.rest);
    let base = Step { w: cw, h: ch, radius, weights, src_buf: BUF_PYR, dst_buf: BUF_PYR, ..Step::default() };
    out.push(Dispatch { stage: Stage::BlurH, step: Step { src, dst: half_blur, ..base }, groups: groups(cw, ch) });
    out.push(Dispatch { stage: Stage::BlurV, step: Step { src: half_blur, dst: blurred, ..base }, groups: groups(cw, ch) });
    (Step { levels: p.levels, aux: blurred, aux_buf: BUF_PYR, sw: cw, sh: ch, scale: p.scale, ..Step::default() }, off)
}

/// The dispatches of fsh-render-cpu's `apply_effects` order (chromatic aberration and vignette, bloom, sharpening)
/// over planes 0 and `w * h` of the image buffer, then the display. `effects` is the `Look` bit set.
pub fn plan(style: &ImageStyle, effects: u32, w: u32, h: u32) -> Plan {
    let n = w * h;
    let mut out = Vec::new();
    let mut cur = 0;
    let mut pyr = 0;
    let full = groups(w, h);
    if effects & (FX_CA | FX_VIGNETTE) != 0 {
        out.push(Dispatch { stage: Stage::Lens, step: Step { src: cur, dst: n - cur, ..Step::default() }, groups: full });
        cur = n - cur;
    }
    if effects & FX_BLOOM != 0 {
        let (glow, used) = gaussian(&mut out, w, h, cur, MODE_BRIGHT, style.bloom_size * w.min(h) as f32, 0);
        let count = full.0 * full.1;
        let (partial, keep) = (used, used + 2 * count);
        out.push(Dispatch { stage: Stage::Sums, step: Step { src: cur, partial, ..glow }, groups: full });
        out.push(Dispatch { stage: Stage::Reduce, step: Step { w: count, partial, keep, ..Step::default() }, groups: (1, 1) });
        out.push(Dispatch { stage: Stage::Bloom, step: Step { src: cur, dst: n - cur, keep, ..glow }, groups: full });
        cur = n - cur;
        pyr = pyr.max(keep + 1);
    }
    if effects & FX_SHARPEN != 0 {
        let (glow, used) = gaussian(&mut out, w, h, cur, MODE_LOG_LUM, style.sharpen_radius, 0);
        out.push(Dispatch { stage: Stage::Sharpen, step: Step { src: cur, dst: n - cur, ..glow }, groups: full });
        cur = n - cur;
        pyr = pyr.max(used);
    }
    let planes = if out.is_empty() { 1 } else { 2 };
    let tmp = out.iter().any(|d| d.step.dst_buf == BUF_TMP && d.stage == Stage::BlurH);
    out.push(Dispatch { stage: Stage::Display, step: Step { src: cur, ..Step::default() }, groups: full });
    Plan { dispatches: out, pyr: pyr.max(1), planes, tmp }
}
