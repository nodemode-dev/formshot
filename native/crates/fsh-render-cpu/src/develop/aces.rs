use super::colour::{apply_f, matrices, M3f};
use super::fastmath as fast;
use std::sync::OnceLock;

const HALF_MIN: f32 = 5.960_464_5e-8;
const HALF_MAX: f32 = 65504.0;
const TINY: f32 = 1.0e-10;

const RRT_GLOW_GAIN: f32 = 0.05;
const RRT_GLOW_MID: f32 = 0.08;
const RRT_RED_SCALE: f32 = 0.82;
const RRT_RED_PIVOT: f32 = 0.03;
const RRT_RED_WIDTH: f32 = 135.0;
const RRT_SAT_FACTOR: f32 = 0.96;
/// tan(67.5 degrees): outside +-67.5 degrees of red the red modifier's shaper is 0, so its hue (an atan2) is skipped.
const RED_HALF_WIDTH_TAN: f32 = 2.414_213_6;
const ODT_SAT_FACTOR: f32 = 0.93;
const CINEMA_WHITE: f32 = 48.0;
const CINEMA_BLACK: f32 = 0.02;
const DIM_SURROUND_GAMMA: f32 = 0.9811;

struct Spline<const N: usize> {
    coefs_low: [f32; N],
    coefs_high: [f32; N],
    min: (f32, f32),
    mid: (f32, f32),
    max: (f32, f32),
    slope_low: f32,
    slope_high: f32,
}

const RRT_PARAMS: Spline<6> = Spline {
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
        let logx = x.max(HALF_MIN).log10();
        let (lmin, lmid, lmax) = (self.min.0.log10(), self.mid.0.log10(), self.max.0.log10());
        let quad = |coefs: &[f32; N], lo: f32, hi: f32| {
            let kc = (knots - 1.0) * (logx - lo) / (hi - lo);
            let j = (kc as usize).min(N - 3);
            let t = kc - j as f32;
            let (c0, c1, c2) = (coefs[j], coefs[j + 1], coefs[j + 2]);
            let a = 0.5 * c0 - c1 + 0.5 * c2;
            let b = -c0 + c1;
            let c = 0.5 * c0 + 0.5 * c1;
            t * t * a + t * b + c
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
}

struct Tables {
    odt: Spline<10>,
    rrt_sat: M3f,
    odt_sat: M3f,
    pair: Vec<f32>,
    moncurve: (f32, f32),
}

const PAIR_LO: f32 = -18.0;
const PAIR_HI: f32 = 16.0;
const PAIR_STEPS: f32 = 128.0;

fn sat_matrix(s: f32, y: [f32; 3]) -> M3f {
    let mut m = [[0.0; 3]; 3];
    for (i, row) in m.iter_mut().enumerate() {
        for (j, v) in row.iter_mut().enumerate() {
            *v = (1.0 - s) * y[j] + if i == j { s } else { 0.0 };
        }
    }
    m
}

fn tables() -> &'static Tables {
    static T: OnceLock<Tables> = OnceLock::new();
    T.get_or_init(|| {
        let m = matrices();
        let odt = Spline {
            coefs_low: [-1.698_97, -1.698_97, -1.477_9, -1.229_1, -0.864_8, -0.448, 0.005_18, 0.451_108_03, 0.911_374_4, 0.911_374_4],
            coefs_high: [0.515_438_7, 0.847_043_8, 1.135_8, 1.380_2, 1.519_7, 1.598_5, 1.646_7, 1.674_609_1, 1.687_873_3, 1.687_873_3],
            min: (RRT_PARAMS.fwd(0.18 * 2f32.powf(-6.5)), 0.02),
            mid: (RRT_PARAMS.fwd(0.18), 4.8),
            max: (RRT_PARAMS.fwd(0.18 * 2f32.powf(6.5)), 48.0),
            slope_low: 0.0,
            slope_high: 0.04,
        };
        let n = ((PAIR_HI - PAIR_LO) * PAIR_STEPS) as usize + 1;
        let pair = (0..n).map(|i| odt.fwd(RRT_PARAMS.fwd((PAIR_LO + i as f32 / PAIR_STEPS).exp2())).log2()).collect();
        let (g, o) = (2.4f32, 0.055f32);
        let moncurve = ((o * g / ((g - 1.0) * (1.0 + o))).powf(g), ((g - 1.0) / o).powf(g - 1.0) * ((1.0 + o) / g).powf(g));
        Tables { odt, rrt_sat: sat_matrix(RRT_SAT_FACTOR, m.ap1_y), odt_sat: sat_matrix(ODT_SAT_FACTOR, m.ap1_y), pair, moncurve }
    })
}

fn saturation(c: [f32; 3]) -> f32 {
    let (mx, mn) = (c[0].max(c[1]).max(c[2]), c[0].min(c[1]).min(c[2]));
    (mx.max(TINY) - mn.max(TINY)) / mx.max(1.0e-2)
}

fn yc(c: [f32; 3]) -> f32 {
    let (r, g, b) = (c[0], c[1], c[2]);
    let chroma = (b * (b - g) + g * (g - r) + r * (r - b)).max(0.0).sqrt();
    (b + g + r + 1.75 * chroma) / 3.0
}

fn hue(c: [f32; 3]) -> f32 {
    if c[0] == c[1] && c[1] == c[2] {
        return f32::NAN;
    }
    let h = (3f32.sqrt() * (c[1] - c[2])).atan2(2.0 * c[0] - c[1] - c[2]).to_degrees();
    if h < 0.0 {
        h + 360.0
    } else {
        h
    }
}

fn sigmoid_shaper(x: f32) -> f32 {
    let t = (1.0 - (x / 2.0).abs()).max(0.0);
    let sign = if x > 0.0 {
        1.0
    } else if x < 0.0 {
        -1.0
    } else {
        0.0
    };
    (1.0 + sign * (1.0 - t * t)) / 2.0
}

fn glow_fwd(yc_in: f32, gain: f32, mid: f32) -> f32 {
    if yc_in <= 2.0 / 3.0 * mid {
        gain
    } else if yc_in >= 2.0 * mid {
        0.0
    } else {
        gain * (mid / yc_in - 0.5)
    }
}

fn cubic_basis_shaper(x: f32, w: f32) -> f32 {
    const M: [[f32; 4]; 4] = [
        [-1.0 / 6.0, 3.0 / 6.0, -3.0 / 6.0, 1.0 / 6.0],
        [3.0 / 6.0, -6.0 / 6.0, 3.0 / 6.0, 0.0],
        [-3.0 / 6.0, 0.0, 3.0 / 6.0, 0.0],
        [1.0 / 6.0, 4.0 / 6.0, 1.0 / 6.0, 0.0],
    ];
    if !(x > -w / 2.0 && x < w / 2.0) {
        return 0.0;
    }
    let kc = (x + w / 2.0) * 4.0 / w;
    let j = kc as usize;
    let t = kc - j as f32;
    let col = match j {
        3 => 0,
        2 => 1,
        1 => 2,
        0 => 3,
        _ => return 0.0,
    };
    let y = t * t * t * M[0][col] + t * t * M[1][col] + t * M[2][col] + M[3][col];
    y * 1.5
}

fn center_hue(h: f32) -> f32 {
    if h < -180.0 {
        h + 360.0
    } else if h > 180.0 {
        h - 360.0
    } else {
        h
    }
}

fn clamp3(c: [f32; 3], lo: f32, hi: f32) -> [f32; 3] {
    c.map(|v| v.clamp(lo, hi))
}

fn dark_to_dim(lin: [f32; 3]) -> [f32; 3] {
    let y = matrices().ap1_y;
    let big_y = y[0] * lin[0] + y[1] * lin[1] + y[2] * lin[2];
    if big_y <= 0.0 {
        return [0.0; 3];
    }
    let k = big_y.powf(DIM_SURROUND_GAMMA - 1.0);
    lin.map(|v| v * k)
}

fn moncurve_r(y: f32, gamma: f32, offs: f32) -> f32 {
    let yb = (offs * gamma / ((gamma - 1.0) * (1.0 + offs))).powf(gamma);
    let rs = ((gamma - 1.0) / offs).powf(gamma - 1.0) * ((1.0 + offs) / gamma).powf(gamma);
    if y >= yb {
        (1.0 + offs) * y.powf(1.0 / gamma) - offs
    } else {
        y * rs
    }
}

/// ACES 1.3 Reference Rendering Transform: ACES2065-1 (AP0) scene values to OCES (AP0).
pub fn rrt(aces: [f32; 3]) -> [f32; 3] {
    apply_f(&matrices().ap1_to_ap0, sweeteners(aces).map(|v| RRT_PARAMS.fwd(v)))
}

fn sweeteners(aces: [f32; 3]) -> [f32; 3] {
    let m = matrices();
    let t = tables();
    let mut a = aces;
    let sat = saturation(a);
    let s = sigmoid_shaper((sat - 0.4) / 0.2);
    let glow = 1.0 + glow_fwd(yc(a), RRT_GLOW_GAIN * s, RRT_GLOW_MID);
    a = a.map(|v| v * glow);
    let (u, v) = (2.0 * a[0] - a[1] - a[2], 3f32.sqrt() * (a[1] - a[2]));
    if u > 0.0 && v.abs() < RED_HALF_WIDTH_TAN * u {
        let hw = cubic_basis_shaper(center_hue(hue(a)), RRT_RED_WIDTH);
        a[0] += hw * sat * (RRT_RED_PIVOT - a[0]) * (1.0 - RRT_RED_SCALE);
    }
    a = a.map(|v| v.max(0.0));
    let pre = clamp3(apply_f(&m.ap0_to_ap1, a), 0.0, HALF_MAX);
    apply_f(&t.rrt_sat, pre)
}

fn odt_tail(post: [f32; 3]) -> [f32; 3] {
    let m = matrices();
    let t = tables();
    let lin = post.map(|y| (y - CINEMA_BLACK) / (CINEMA_WHITE - CINEMA_BLACK));
    let y = m.ap1_y[0] * lin[0] + m.ap1_y[1] * lin[1] + m.ap1_y[2] * lin[2];
    let lin = if y > 0.0 {
        let k = fast::exp2((DIM_SURROUND_GAMMA - 1.0) * fast::log2(y));
        lin.map(|v| v * k)
    } else {
        [0.0; 3]
    };
    let lin = apply_f(&t.odt_sat, lin);
    let xyz = apply_f(&m.ap1_to_xyz_f, lin);
    clamp3(apply_f(&m.odt_xyz_to_rec709, xyz), 0.0, 1.0)
}

/// The ODT's display encoding: the CTL's `moncurve_r` with gamma 2.4 and offset 0.055.
pub fn aces_encode(v: f32) -> f32 {
    let t = tables();
    if v >= t.moncurve.0 {
        1.055 * v.powf(1.0 / 2.4) - 0.055
    } else {
        v * t.moncurve.1
    }
}

/// `aces_srgb` before the display encoding: linear Rec.709 display light in 0..1.
pub fn aces_srgb_linear(acescg: [f32; 3]) -> [f32; 3] {
    let t = tables();
    let pre = sweeteners(apply_f(&matrices().ap1_to_ap0, acescg));
    odt_tail(pre.map(|v| spline_pair(t, v)))
}

#[inline]
fn spline_pair(t: &Tables, x: f32) -> f32 {
    let p = ((fast::log2_normal(x.max(HALF_MIN)) - PAIR_LO) * PAIR_STEPS).max(0.0);
    let last = t.pair.len() - 1;
    let i = (p as usize).min(last - 1);
    let f = (p - i as f32).min(1.0);
    fast::exp2_in_range(t.pair[i] + (t.pair[i + 1] - t.pair[i]) * f)
}

/// ACES 1.3 Output Device Transform for an sRGB display of 100 nits in a dim surround: OCES (AP0) to encoded sRGB.
pub fn odt_srgb_100(oces: [f32; 3]) -> [f32; 3] {
    let m = matrices();
    let t = tables();
    let pre = apply_f(&m.ap0_to_ap1, oces);
    let post = pre.map(|v| t.odt.fwd(v));
    let lin = post.map(|y| (y - CINEMA_BLACK) / (CINEMA_WHITE - CINEMA_BLACK));
    let lin = dark_to_dim(lin);
    let lin = apply_f(&t.odt_sat, lin);
    let xyz = apply_f(&m.ap1_to_xyz_f, lin);
    let out = clamp3(apply_f(&m.odt_xyz_to_rec709, xyz), 0.0, 1.0);
    out.map(|v| moncurve_r(v, 2.4, 0.055))
}

/// `rrt` then `odt_srgb_100` exactly as the CTL runs them, from ACEScg; the reference for `aces_srgb`.
pub fn aces_srgb_reference(acescg: [f32; 3]) -> [f32; 3] {
    odt_srgb_100(rrt(apply_f(&matrices().ap1_to_ap0, acescg)))
}

/// The ACES 1.3 sRGB 100 nit output transform (RRT then ODT) of an ACEScg colour; encoded sRGB in 0..1. The two
/// per-channel splines (RRT c5 then ODT c9, between which the CTL's AP1 to AP0 to AP1 round trip is the identity)
/// are read from a table of log2 output at 1/128 stop steps, linearly interpolated, and the dim-surround power uses
/// the polynomial log2 and exp2 (2.5e-7); every other step is the CTL's. Within 2.1e-6 of `aces_srgb_reference`.
pub fn aces_srgb(acescg: [f32; 3]) -> [f32; 3] {
    aces_srgb_linear(acescg).map(aces_encode)
}
