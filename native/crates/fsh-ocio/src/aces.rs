use crate::colorimetry::{self as cm, Chromaticities, M3};

const HALF_MIN: f64 = 5.960_464_48e-8;
const HALF_MAX: f64 = 65504.0;

/// ACES matrices used by the reference rendering and output transforms.
pub struct AcesMatrices {
    pub ap0_to_ap1: M3,
    pub ap1_to_ap0: M3,
    pub ap1_to_xyz: M3,
    pub xyz_to_ap1: M3,
    pub rrt_sat: M3,
    pub odt_sat: M3,
    pub d60_to_d65: M3,
}

impl AcesMatrices {
    pub fn new() -> Self {
        let ap1_to_xyz = cm::rgb_to_xyz(&cm::AP1);
        let ap0_to_ap1 = cm::mul(&cm::xyz_to_rgb(&cm::AP1), &cm::rgb_to_xyz(&cm::AP0));
        let ap1_y = ap1_to_xyz[1];
        Self {
            ap0_to_ap1,
            ap1_to_ap0: cm::invert(&ap0_to_ap1).expect("AP0 to AP1"),
            ap1_to_xyz,
            xyz_to_ap1: cm::xyz_to_rgb(&cm::AP1),
            rrt_sat: cm::saturation(0.96, ap1_y),
            odt_sat: cm::saturation(0.93, ap1_y),
            d60_to_d65: cm::adaptation(cm::WHITE_ACES, cm::WHITE_D65, &cm::BRADFORD),
        }
    }
}

/// A segmented quadratic B-spline in log10-log10 space, as the ACES tone scales define it.
#[derive(Clone, Debug)]
pub struct Spline {
    lo: Vec<f64>,
    hi: Vec<f64>,
    knots: usize,
    min: [f64; 2],
    mid: [f64; 2],
    max: [f64; 2],
    slope_low: f64,
    slope_high: f64,
}

#[inline]
fn quad(c: &[f64], t: f64) -> f64 {
    let a = 0.5 * c[0] - c[1] + 0.5 * c[2];
    let b = -c[0] + c[1];
    let k = 0.5 * c[0] + 0.5 * c[1];
    (a * t + b) * t + k
}

impl Spline {
    #[allow(clippy::too_many_arguments)]
    fn new(lo: &[f64], hi: &[f64], knots: usize, min: [f64; 2], mid: [f64; 2], max: [f64; 2], slope_low: f64, slope_high: f64) -> Self {
        let l = |p: [f64; 2]| [p[0].log10(), p[1].log10()];
        Self { lo: lo.to_vec(), hi: hi.to_vec(), knots, min: l(min), mid: l(mid), max: l(max), slope_low, slope_high }
    }

    /// Evaluates the curve at linear `x`.
    #[inline]
    pub fn eval(&self, x: f64) -> f64 {
        let lx = x.max(HALF_MIN).log10();
        let n = (self.knots - 1) as f64;
        let ly = if lx <= self.min[0] {
            lx * self.slope_low + (self.min[1] - self.slope_low * self.min[0])
        } else if lx < self.mid[0] {
            let k = n * (lx - self.min[0]) / (self.mid[0] - self.min[0]);
            let j = (k as usize).min(self.knots - 2);
            quad(&self.lo[j..j + 3], k - j as f64)
        } else if lx < self.max[0] {
            let k = n * (lx - self.mid[0]) / (self.max[0] - self.mid[0]);
            let j = (k as usize).min(self.knots - 2);
            quad(&self.hi[j..j + 3], k - j as f64)
        } else {
            lx * self.slope_high + (self.max[1] - self.slope_high * self.max[0])
        };
        10f64.powf(ly)
    }

    /// The inverse of `eval` inside the curve's range, clamped at its ends.
    pub fn inverse(&self, y: f64) -> f64 {
        let ly = y.max(1e-10).log10();
        let n = self.knots;
        let solve = |c: &[f64], j: usize, base: f64, inc: f64| {
            let a = 0.5 * c[0] - c[1] + 0.5 * c[2];
            let b = -c[0] + c[1];
            let k = 0.5 * c[0] + 0.5 * c[1] - ly;
            let d = (b * b - 4.0 * a * k).max(0.0).sqrt();
            let t = (2.0 * k) / (-d - b);
            base + (t + j as f64) * inc
        };
        let seg = |coefs: &[f64]| {
            let mut j = 0;
            for i in 0..n - 1 {
                if ly > (coefs[i] + coefs[i + 1]) / 2.0 {
                    j = i;
                }
            }
            j
        };
        let lx = if ly <= self.min[1] {
            self.min[0]
        } else if ly <= self.mid[1] {
            let j = seg(&self.lo);
            solve(&self.lo[j..j + 3], j, self.min[0], (self.mid[0] - self.min[0]) / (n - 1) as f64)
        } else if ly < self.max[1] {
            let j = seg(&self.hi);
            solve(&self.hi[j..j + 3], j, self.mid[0], (self.max[0] - self.mid[0]) / (n - 1) as f64)
        } else {
            self.max[0]
        };
        10f64.powf(lx)
    }
}

/// The ACES 1.0 RRT tone scale (segmented spline C5).
pub fn rrt_spline() -> Spline {
    Spline::new(
        &[-4.0, -4.0, -3.157_376_577_3, -0.485_249_995_8, 1.847_732_470_6, 1.847_732_470_6],
        &[-0.718_548_242_5, 2.081_030_717_2, 3.668_124_123_7, 4.0, 4.0, 4.0],
        4,
        [0.18 * 2f64.powf(-15.0), 0.0001],
        [0.18, 4.8],
        [0.18 * 2f64.powf(18.0), 10000.0],
        0.0,
        0.0,
    )
}

/// The ACES 1.0 48-nit ODT tone scale (segmented spline C9), whose knots sit on the RRT curve.
pub fn odt48_spline(rrt: &Spline) -> Spline {
    Spline::new(
        &[-1.698_970_004_3, -1.698_970_004_3, -1.4779, -1.2291, -0.8648, -0.448, 0.005_18, 0.451_108_033_4, 0.911_374_441_4, 0.911_374_441_4],
        &[0.515_438_696_5, 0.847_043_778_3, 1.1358, 1.3802, 1.5197, 1.5985, 1.6467, 1.674_609_135_7, 1.687_873_339, 1.687_873_339],
        8,
        [rrt.eval(0.18 * 2f64.powf(-6.5)), 0.02],
        [rrt.eval(0.18), 4.8],
        [rrt.eval(0.18 * 2f64.powf(6.5)), 48.0],
        0.0,
        0.04,
    )
}

fn interp2(t: [[f64; 2]; 2], x: f64) -> f64 {
    let ([x0, y0], [x1, y1]) = (t[0], t[1]);
    if x <= x0 {
        y0
    } else if x >= x1 {
        y1
    } else {
        y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    }
}

fn ssts_params(y_min: f64, y_max: f64, shift: f64) -> Spline {
    let l = f64::log10;
    let aces_min = 0.18 * 2f64.powf(interp2([[l(0.0001), -15.0], [l(0.02), -6.5]], l(y_min)));
    let aces_max = 0.18 * 2f64.powf(interp2([[l(48.0), 6.5], [l(10000.0), 18.0]], l(y_max)));
    let (min, mid, max) = ([aces_min, y_min, 0.0], [0.18, 4.8, 1.55], [aces_max, y_max, 0.0]);
    let k_lo = (l(mid[0]) - l(min[0])) / 3.0;
    let k_hi = (l(max[0]) - l(mid[0])) / 3.0;
    let f = |p: [f64; 3], d: f64| p[2] * (l(p[0]) + d) + (l(p[1]) - p[2] * l(p[0]));
    let p_lo = interp2([[-15.0, 0.18], [-6.5, 0.35]], (min[0] / 0.18).log2());
    let p_hi = interp2([[6.5, 0.89], [18.0, 0.90]], (max[0] / 0.18).log2());
    let c2_lo = l(min[1]) + p_lo * (l(mid[1]) - l(min[1]));
    let c2_hi = l(mid[1]) + p_hi * (l(max[1]) - l(mid[1]));
    let lo = [f(min, -0.5 * k_lo), f(min, 0.5 * k_lo), c2_lo, f(mid, -0.5 * k_lo), f(mid, 0.5 * k_lo), f(mid, 0.5 * k_lo)];
    let hi = [f(mid, -0.5 * k_hi), f(mid, 0.5 * k_hi), c2_hi, f(max, -0.5 * k_hi), f(max, 0.5 * k_hi), f(max, 0.5 * k_hi)];
    let s = |x: f64| 2f64.powf(x.log2() - shift);
    Spline::new(&lo, &hi, 4, [s(min[0]), min[1]], [s(mid[0]), mid[1]], [s(max[0]), max[1]], min[2], max[2])
}

/// The ACES 1.1 single-stage tone scale for a black, mid-grey and peak luminance in nits.
pub fn ssts(y_min: f64, y_mid: f64, y_max: f64) -> Spline {
    let base = ssts_params(y_min, y_max, 0.0);
    let shift = base.inverse(y_mid).log2() - 0.18f64.log2();
    ssts_params(y_min, y_max, shift)
}

fn saturation_of(rgb: [f64; 3]) -> f64 {
    let mx = rgb[0].max(rgb[1]).max(rgb[2]);
    let mn = rgb[0].min(rgb[1]).min(rgb[2]);
    (mx.max(1e-10) - mn.max(1e-10)) / mx.max(1e-2)
}

fn yc(rgb: [f64; 3]) -> f64 {
    let [r, g, b] = rgb;
    let chroma = (b * (b - g) + g * (g - r) + r * (r - b)).max(0.0).sqrt();
    (b + g + r + 1.75 * chroma) / 3.0
}

fn sigmoid_shaper(x: f64) -> f64 {
    let t = (1.0 - (x / 2.0).abs()).max(0.0);
    let s = if x > 0.0 {
        1.0
    } else if x < 0.0 {
        -1.0
    } else {
        0.0
    };
    (1.0 + s * (1.0 - t * t)) / 2.0
}

fn glow_fwd(yc_in: f64, gain: f64, mid: f64) -> f64 {
    if yc_in <= 2.0 / 3.0 * mid {
        gain
    } else if yc_in >= 2.0 * mid {
        0.0
    } else {
        gain * (mid / yc_in - 0.5)
    }
}

fn hue(rgb: [f64; 3]) -> Option<f64> {
    let [r, g, b] = rgb;
    if r == g && g == b {
        return None;
    }
    let h = (3f64.sqrt() * (g - b)).atan2(2.0 * r - g - b).to_degrees();
    Some(if h < 0.0 { h + 360.0 } else { h })
}

fn cubic_basis_shaper(x: f64, w: f64) -> f64 {
    let knots = [-w / 2.0, -w / 4.0, 0.0, w / 4.0, w / 2.0];
    if !(x > knots[0] && x < knots[4]) {
        return 0.0;
    }
    let k = (x - knots[0]) * 4.0 / w;
    let j = k as usize;
    let t = k - j as f64;
    let (t2, t3) = (t * t, t * t * t);
    let y = match j {
        3 => -t3 / 6.0 + t2 / 2.0 - t / 2.0 + 1.0 / 6.0,
        2 => t3 / 2.0 - t2 + 2.0 / 3.0,
        1 => -t3 / 2.0 + t2 / 2.0 + t / 2.0 + 1.0 / 6.0,
        0 => t3 / 6.0,
        _ => 0.0,
    };
    y * 1.5
}

/// The RRT's glow and red modifier on ACES2065-1 input, then AP1 with the RRT saturation.
pub fn rrt_sweeteners(m: &AcesMatrices, input: [f64; 3]) -> [f64; 3] {
    let mut aces = input;
    let sat = saturation_of(aces);
    let s = sigmoid_shaper((sat - 0.4) / 0.2);
    let glow = 1.0 + glow_fwd(yc(aces), 0.05 * s, 0.08);
    aces = aces.map(|v| v * glow);
    if let Some(h) = hue(aces) {
        let centred = if h > 180.0 { h - 360.0 } else { h };
        let w = cubic_basis_shaper(centred, 135.0);
        aces[0] += w * sat * (0.03 - aces[0]) * (1.0 - 0.82);
    }
    let aces = aces.map(|v| v.max(0.0));
    let pre = cm::apply(&m.ap0_to_ap1, aces).map(|v| v.clamp(0.0, HALF_MAX));
    cm::apply(&m.rrt_sat, pre)
}

/// ACES 1.0 dark to dim surround compensation on linear AP1.
pub fn dark_to_dim(m: &AcesMatrices, lin: [f64; 3], gamma: f64) -> [f64; 3] {
    let xyz = cm::apply(&m.ap1_to_xyz, lin);
    let mut sum = xyz[0] + xyz[1] + xyz[2];
    if sum == 0.0 {
        sum = 1e-10;
    }
    let (x, y) = (xyz[0] / sum, xyz[1] / sum);
    let yy = xyz[1].max(0.0).powf(gamma);
    let yd = y.max(1e-10);
    cm::apply(&m.xyz_to_ap1, [x * yy / yd, yy, (1.0 - x - y) * yy / yd])
}

fn roll_white(v: f64, new_white: f64, width: f64) -> f64 {
    let x0 = -1.0;
    let x1 = x0 + width;
    let y0 = -new_white;
    let y1 = x1;
    let m1 = x1 - x0;
    let a = y0 - y1 + m1;
    let b = 2.0 * (y1 - y0) - m1;
    let c = y0;
    let t = (-v - x0) / (x1 - x0);
    if t < 0.0 {
        -(t * b + c)
    } else if t > 1.0 {
        v
    } else {
        -((t * a + b) * t + c)
    }
}

fn roll_white_rev(v: f64, new_white: f64, width: f64) -> f64 {
    let x0 = -1.0;
    let x1 = x0 + width;
    let y0 = -new_white;
    let y1 = x1;
    let m1 = x1 - x0;
    let a = y0 - y1 + m1;
    let b = 2.0 * (y1 - y0) - m1;
    if -v < y0 {
        -x0
    } else if -v > y1 {
        v
    } else {
        let c = y0 + v;
        let d = (b * b - 4.0 * a * c).max(0.0).sqrt();
        let t = (2.0 * c) / (-d - b);
        -(t * (x1 - x0) + x0)
    }
}

fn glow_inv(yc_out: f64, gain: f64, mid: f64) -> f64 {
    if yc_out <= (1.0 + gain) * 2.0 / 3.0 * mid {
        -gain / (1.0 + gain)
    } else if yc_out >= 2.0 * mid {
        0.0
    } else {
        gain * (mid / yc_out - 0.5) / (gain / 2.0 - 1.0)
    }
}

/// The inverse of `rrt_sweeteners`: AP1 after the RRT saturation back to ACES2065-1.
pub fn inv_rrt_sweeteners(m: &AcesMatrices, pre: [f64; 3]) -> [f64; 3] {
    let inv_sat = cm::invert(&m.rrt_sat).unwrap_or(cm::IDENTITY);
    let post = cm::apply(&inv_sat, pre).map(|v| v.clamp(0.0, HALF_MAX));
    let mut aces = cm::apply(&m.ap1_to_ap0, post).map(|v| v.clamp(0.0, HALF_MAX));
    if let Some(h) = hue(aces) {
        let centred = if h > 180.0 { h - 360.0 } else { h };
        let w = cubic_basis_shaper(centred, 135.0);
        let min_chan = if centred < 0.0 { aces[1] } else { aces[2] };
        let k = 1.0 - 0.82;
        let a = w * k - 1.0;
        let b = aces[0] - w * (0.03 + min_chan) * k;
        let c = w * 0.03 * min_chan * k;
        aces[0] = (-b - (b * b - 4.0 * a * c).max(0.0).sqrt()) / (2.0 * a);
    }
    let sat = saturation_of(aces);
    let s = sigmoid_shaper((sat - 0.4) / 0.2);
    let glow = 1.0 + glow_inv(yc(aces), 0.05 * s, 0.08);
    aces.map(|v| v * glow)
}

/// How the ACES 1.x output transform ends: its tone scale, surround, white simulation and limiting gamut.
#[derive(Clone, Debug)]
pub struct OutputSpec {
    pub hdr: Option<(f64, f64, f64)>,
    pub dim: bool,
    pub limit: Option<Chromaticities>,
    pub limit_before_cat: bool,
    pub white_sim: Option<(f64, Option<f64>)>,
    pub cat: bool,
    pub dci_display: bool,
}

/// The ACES 1.x output transforms that end in CIE XYZ (D65, 1.0 = 100 nits), by OpenColorIO built-in suffix.
pub fn output_spec(name: &str) -> Option<OutputSpec> {
    let sdr = |dim: bool| OutputSpec { hdr: None, dim, limit: None, limit_before_cat: false, white_sim: None, cat: true, dci_display: false };
    let hdr = |mid: f64, peak: f64, limit: Chromaticities| OutputSpec {
        hdr: Some((0.0001, mid, peak)),
        dim: false,
        limit: Some(limit),
        limit_before_cat: true,
        white_sim: None,
        cat: true,
        dci_display: false,
    };
    Some(match name {
        "SDR-CINEMA_1.0" => sdr(false),
        "SDR-VIDEO_1.0" => sdr(true),
        "SDR-CINEMA-REC709lim_1.1" => OutputSpec { limit: Some(cm::REC709), ..sdr(false) },
        "SDR-VIDEO-REC709lim_1.1" => OutputSpec { limit: Some(cm::REC709), ..sdr(true) },
        "SDR-VIDEO-P3lim_1.1" => OutputSpec { limit: Some(cm::P3_D65), ..sdr(true) },
        "SDR-CINEMA-D60sim-D65_1.1" => OutputSpec { white_sim: Some((0.964, None)), cat: false, ..sdr(false) },
        "SDR-VIDEO-D60sim-D65_1.0" => OutputSpec { white_sim: Some((0.955, None)), cat: false, ..sdr(true) },
        "SDR-CINEMA-D60sim-DCI_1.0" => {
            OutputSpec { white_sim: Some((0.96, Some(0.918))), cat: false, dci_display: true, ..sdr(false) }
        }
        "SDR-CINEMA-D65sim-DCI_1.1" => {
            OutputSpec { white_sim: Some((0.9575, Some(0.908))), cat: true, dci_display: true, ..sdr(false) }
        }
        "HDR-VIDEO-1000nit-15nit-REC2020lim_1.1" => hdr(15.0, 1000.0, cm::REC2020),
        "HDR-VIDEO-1000nit-15nit-P3lim_1.1" => hdr(15.0, 1000.0, cm::P3_D65),
        "HDR-VIDEO-2000nit-15nit-REC2020lim_1.1" => hdr(15.0, 2000.0, cm::REC2020),
        "HDR-VIDEO-2000nit-15nit-P3lim_1.1" => hdr(15.0, 2000.0, cm::P3_D65),
        "HDR-VIDEO-4000nit-15nit-REC2020lim_1.1" => hdr(15.0, 4000.0, cm::REC2020),
        "HDR-VIDEO-4000nit-15nit-P3lim_1.1" => hdr(15.0, 4000.0, cm::P3_D65),
        "HDR-CINEMA-108nit-7.2nit-P3lim_1.1" => hdr(7.2, 108.0, cm::P3_D65),
        _ => return None,
    })
}

/// A tone scale sampled densely in log2-log2 space over the whole half-float range, read with linear interpolation.
struct ToneTable {
    data: Vec<f32>,
}

const TONE_LO: f64 = -26.0;
const TONE_HI: f64 = 17.0;
const TONE_N: usize = 8192;

impl ToneTable {
    fn new(f: impl Fn(f64) -> f64) -> Self {
        let step = (TONE_HI - TONE_LO) / (TONE_N - 1) as f64;
        let data = (0..TONE_N).map(|i| f(2f64.powf(TONE_LO + i as f64 * step)).log2() as f32).collect();
        Self { data }
    }

    #[inline]
    fn eval(&self, x: f64) -> f64 {
        let u = (x.max(1e-30).log2() - TONE_LO) / (TONE_HI - TONE_LO) * (TONE_N - 1) as f64;
        let p = u.clamp(0.0, (TONE_N - 1) as f64);
        let i = (p as usize).min(TONE_N - 2);
        let t = (p - i as f64) as f32;
        let a = self.data[i];
        let v = a + (self.data[i + 1] - a) * t;
        2f64.powf(v as f64)
    }
}

/// A compiled ACES 1.x output transform: ACES2065-1 in, CIE XYZ (D65 white, 1.0 = 100 nits) out.
pub struct OutputTransform {
    m: AcesMatrices,
    tone: ToneTable,
    splines: (Spline, Option<Spline>),
    spec: OutputSpec,
    lin_range: (f64, f64),
    out_scale: f64,
    limit: Option<(M3, M3)>,
    final_m: M3,
}

impl OutputTransform {
    pub fn new(spec: OutputSpec) -> Self {
        let m = AcesMatrices::new();
        let rrt = rrt_spline();
        let (tone, splines, lin_range, out_scale) = match spec.hdr {
            Some((lo, mid, hi)) => {
                let s = ssts(lo, mid, hi);
                (ToneTable::new(|x| s.eval(x)), (s, None), (lo, hi), hi / 100.0)
            }
            None => {
                let odt = odt48_spline(&rrt);
                (ToneTable::new(|x| odt.eval(rrt.eval(x))), (odt, Some(rrt)), (0.02, 48.0), 1.0)
            }
        };
        let limit = spec.limit.map(|p| (cm::xyz_to_rgb(&p), cm::rgb_to_xyz(&p)));
        let mut final_m = cm::IDENTITY;
        if spec.cat {
            final_m = m.d60_to_d65;
        }
        if spec.dci_display {
            final_m = cm::mul(&cm::adaptation(cm::WHITE_DCI, cm::WHITE_D65, &cm::BRADFORD), &final_m);
        }
        Self { m, tone, splines, spec, lin_range, out_scale, limit, final_m }
    }

    /// Undoes the transform as the ACES inverse output transforms do: limiting and clipping are not undone.
    pub fn eval_inverse(&self, xyz_in: [f64; 3]) -> [f64; 3] {
        let xyz = xyz_in.map(|v| v / self.out_scale);
        let xyz = cm::apply(&cm::invert(&self.final_m).unwrap_or(cm::IDENTITY), xyz);
        let mut lin = cm::apply(&self.m.xyz_to_ap1, xyz);
        if self.spec.dim {
            let inv_sat = cm::invert(&self.m.odt_sat).unwrap_or(cm::IDENTITY);
            lin = dark_to_dim(&self.m, cm::apply(&inv_sat, lin), 1.0 / 0.9811);
        }
        if let Some((scale, roll)) = self.spec.white_sim {
            lin = match roll {
                Some(w) => lin.map(|v| roll_white_rev(v / scale, w, 0.5)),
                None => lin.map(|v| v / scale),
            };
        }
        let (lo, hi) = self.lin_range;
        let post = lin.map(|v| v * (hi - lo) + lo);
        let pre = match &self.splines {
            (s, None) => post.map(|v| s.inverse(v)),
            (odt, Some(rrt)) => post.map(|v| rrt.inverse(odt.inverse(v))),
        };
        inv_rrt_sweeteners(&self.m, pre)
    }

    fn limit(&self, xyz: [f64; 3]) -> [f64; 3] {
        match &self.limit {
            Some((to, from)) => cm::apply(from, cm::apply(to, xyz).map(|v| v.clamp(0.0, 1.0))),
            None => xyz,
        }
    }

    /// Applies the transform to one ACES2065-1 colour.
    pub fn eval(&self, aces: [f64; 3]) -> [f64; 3] {
        let pre = rrt_sweeteners(&self.m, aces);
        let post = pre.map(|v| self.tone.eval(v));
        let (lo, hi) = self.lin_range;
        let mut lin = post.map(|v| (v - lo) / (hi - lo));
        if let Some((scale, roll)) = self.spec.white_sim {
            lin = match roll {
                Some(w) => lin.map(|v| roll_white(v, w, 0.5).min(w) * scale),
                None => lin.map(|v| v.min(1.0) * scale),
            };
        }
        if self.spec.dim {
            lin = cm::apply(&self.m.odt_sat, dark_to_dim(&self.m, lin, 0.9811));
        }
        let mut xyz = cm::apply(&self.m.ap1_to_xyz, lin);
        if self.spec.limit_before_cat {
            xyz = self.limit(xyz);
        }
        xyz = cm::apply(&self.final_m, xyz);
        if !self.spec.limit_before_cat {
            xyz = self.limit(xyz);
        }
        xyz.map(|v| v * self.out_scale)
    }
}

/// The ACES 1.3 reference gamut compression on ACES2065-1, with its thresholds, limits and power.
pub struct GamutCompress {
    m: AcesMatrices,
    lim: [f64; 3],
    thr: [f64; 3],
    pwr: f64,
}

impl GamutCompress {
    pub fn new(lim: [f64; 3], thr: [f64; 3], pwr: f64) -> Self {
        Self { m: AcesMatrices::new(), lim, thr, pwr }
    }

    pub fn reference() -> Self {
        Self::new([1.147, 1.264, 1.312], [0.815, 0.803, 0.880], 1.2)
    }

    fn scale(&self, c: usize) -> f64 {
        let (lim, thr, p) = (self.lim[c], self.thr[c], self.pwr);
        (lim - thr) / (((1.0 - thr) / (lim - thr)).powf(-p) - 1.0).powf(1.0 / p)
    }

    fn compress(&self, d: f64, c: usize, inverse: bool) -> f64 {
        let (thr, p) = (self.thr[c], self.pwr);
        if d < thr {
            return d;
        }
        let s = self.scale(c);
        if !inverse {
            let nd = (d - thr) / s;
            thr + s * nd / (1.0 + nd.powf(p)).powf(1.0 / p)
        } else {
            let lim = thr + s;
            if d >= lim {
                return d;
            }
            let nd = (d - thr) / s;
            thr + s * (-(nd.powf(p) / (nd.powf(p) - 1.0))).powf(1.0 / p)
        }
    }

    /// Applies the compression (or its inverse) to one ACES2065-1 colour.
    pub fn eval(&self, aces: [f64; 3], inverse: bool) -> [f64; 3] {
        let lin = cm::apply(&self.m.ap0_to_ap1, aces);
        let ach = lin[0].max(lin[1]).max(lin[2]);
        if ach == 0.0 {
            return aces;
        }
        let a = ach.abs();
        let mut out = [0.0; 3];
        for c in 0..3 {
            let d = (ach - lin[c]) / a;
            out[c] = ach - self.compress(d, c, inverse) * a;
        }
        cm::apply(&self.m.ap1_to_ap0, out)
    }
}
