use fsh_core::math::PI;
use fsh_core::Rgb;

const SENS_AMP: [f32; 3] = [8.465_900e-1, 1.000_221_9, 1.001_122_5];
const SENS_A: [f32; 3] = [1.056_203_4e1, 1.128_020_3e1, 1.387_578_6e1];
const SENS_B: [f32; 3] = [1.708_547e-1, 3.673_309e-1, 2.610_352_4e-1];
const SENS_X2_AMP: f32 = 1.538_683e-1;
const SENS_X2_A: f32 = 1.407_370_7e1;
const SENS_X2_B: f32 = 1.787_661_7e-1;

const XYZ_TO_ACESCG_E: [[f32; 3]; 3] = [
    [1.593_588_8, -0.367_700_6, -0.226_282_92],
    [-0.690_467_15, 1.672_178_1, 0.018_214_02],
    [0.011_094_39, -0.006_686_05, 0.994_471_8],
];

/// A thin film as a built BSDF holds it: iors relative to the medium above the film (the coat mix) and to the exterior.
#[derive(Clone, Copy, Debug)]
pub(crate) struct FilmLayer {
    pub weight: f32,
    pub d: f32,
    pub n2_front: f32,
    pub n2_ext: f32,
    pub metal_n: Rgb,
    pub metal_k: Rgb,
}

impl FilmLayer {
    pub const NONE: Self =
        Self { weight: 0.0, d: 0.0, n2_front: 1.0, n2_ext: 1.0, metal_n: Rgb::WHITE, metal_k: Rgb::BLACK };
}

const ORDERS: u32 = 3;
const THIN_LIMIT: f32 = 0.03;

fn sensitivity(opd: f32, shift: f32) -> [f32; 3] {
    let x2 = opd * opd;
    let mut s: [f32; 3] =
        core::array::from_fn(|c| SENS_AMP[c] * (SENS_A[c] * opd + shift).cos() * (-SENS_B[c] * x2).exp());
    s[0] += SENS_X2_AMP * (SENS_X2_A * opd + shift).cos() * (-SENS_X2_B * x2).exp();
    s
}

fn dielectric_sp(ct1: f32, n1: f32, n2: f32) -> ([f32; 2], [f32; 2]) {
    let st1 = 1.0 - ct1 * ct1;
    let nr = n1 / n2;
    let nr2 = nr * nr;
    if nr2 * st1 > 1.0 {
        let s = (st1 - 1.0 / nr2).max(0.0).sqrt();
        let c = ct1.max(1e-7);
        return ([1.0, 1.0], [2.0 * (-nr2 * s / c).atan(), 2.0 * (-s / c).atan()]);
    }
    let ct2 = (1.0 - nr2 * st1).max(0.0).sqrt();
    let rp = (n2 * ct1 - n1 * ct2) / (n2 * ct1 + n1 * ct2);
    let rs = (n1 * ct1 - n2 * ct2) / (n1 * ct1 + n2 * ct2);
    let phi = |r: f32| if r < 0.0 { PI } else { 0.0 };
    ([rp * rp, rs * rs], [phi(rp), phi(rs)])
}

fn conductor_sp(ct1: f32, n1: f32, n: f32, k: f32) -> ([f32; 2], [f32; 2]) {
    if k <= 0.0 {
        return dielectric_sp(ct1, n1, n);
    }
    let nk2 = n * n - k * k;
    let a = nk2 - n1 * n1 * (1.0 - ct1 * ct1);
    let b = (a * a + 4.0 * n * n * k * k).sqrt();
    let u = (0.5 * (a + b)).max(0.0).sqrt();
    let v = (0.5 * (b - a)).max(0.0).sqrt();
    let n1c = n1 * ct1;
    let rs = ((n1c - u) * (n1c - u) + v * v) / ((n1c + u) * (n1c + u) + v * v);
    let phis = (2.0 * n1 * v * ct1).atan2(u * u + v * v - n1c * n1c) + PI;
    let x = nk2 * ct1;
    let y = 2.0 * n * k * ct1;
    let rp = ((x - n1 * u) * (x - n1 * u) + (y - n1 * v) * (y - n1 * v))
        / ((x + n1 * u) * (x + n1 * u) + (y + n1 * v) * (y + n1 * v));
    let w = (n * n + k * k) * ct1;
    let phip = (2.0 * n1 * ct1 * (2.0 * n * k * u - nk2 * v)).atan2(w * w - n1 * n1 * (u * u + v * v));
    ([rp, rs], [phip, phis])
}

fn smoothstep(e0: f32, e1: f32, x: f32) -> f32 {
    let t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

/// Airy reflectance of a film (`n2`, `d` micrometres) over a base (`n3 + i k3`), all relative to the medium above,
/// integrated against the CIE 1931 observer: the unpolarised mean (DC) term and the XYZ of the oscillating terms.
fn airy(ct1: f32, n2: f32, n3: f32, k3: f32, d: f32) -> Option<(f32, [f32; 3])> {
    let ct1 = ct1.clamp(0.0, 1.0);
    let eta2 = 1.0 + (n2 - 1.0) * smoothstep(0.0, THIN_LIMIT, d);
    let s2 = (1.0 - ct1 * ct1) / (eta2 * eta2);
    if s2 >= 1.0 {
        return None;
    }
    let ct2 = (1.0 - s2).sqrt();
    let (r12, phi12) = dielectric_sp(ct1, 1.0, eta2);
    let (r23, phi23) = conductor_sp(ct2, eta2, n3, k3);
    let opd = 2.0 * eta2 * d * ct2;
    let mut dc = 0.0;
    let mut xyz = [0.0f32; 3];
    for p in 0..2 {
        let t121 = 1.0 - r12[p];
        let r123 = r12[p] * r23[p];
        let rs = if 1.0 - r123 > 1e-7 { t121 * t121 * r23[p] / (1.0 - r123) } else { 0.0 };
        dc += 0.5 * (r12[p] + rs);
        let phi2 = PI - phi12[p] + phi23[p];
        let root = r123.max(0.0).sqrt();
        let mut cm = rs - t121;
        for m in 1..=ORDERS {
            cm *= root;
            let mf = m as f32;
            for (x, s) in xyz.iter_mut().zip(sensitivity(mf * opd, mf * phi2)) {
                *x += cm * s;
            }
        }
    }
    Some((dc, xyz))
}

fn to_acescg(row: usize, xyz: &[f32; 3]) -> f32 {
    let m = &XYZ_TO_ACESCG_E[row];
    m[0] * xyz[0] + m[1] * xyz[1] + m[2] * xyz[2]
}

/// Reflectance in ACEScg of a film of relative ior `n2` and thickness `d` (micrometres) over a dielectric of relative ior `n3`.
pub(crate) fn film_dielectric(ct1: f32, n2: f32, n3: f32, d: f32) -> Rgb {
    match airy(ct1, n2, n3, 0.0, d) {
        Some((dc, xyz)) => {
            let f = |c: usize| (dc + to_acescg(c, &xyz)).clamp(0.0, 1.0);
            Rgb::new(f(0), f(1), f(2))
        }
        None => Rgb::WHITE,
    }
}

/// As `film_dielectric` over a conductor with a complex ior per channel, each channel taken from its own evaluation.
pub(crate) fn film_conductor(ct1: f32, n2: f32, n3: Rgb, k3: Rgb, d: f32) -> Rgb {
    let mut out = Rgb::WHITE;
    for c in 0..3 {
        if let Some((dc, xyz)) = airy(ct1, n2, n3[c], k3[c], d) {
            out[c] = (dc + to_acescg(c, &xyz)).clamp(0.0, 1.0);
        }
    }
    out
}

/// Complex ior (n, k) reproducing normal reflectance `r` with edge tint `g` (Gulbrandsen 2014).
pub(crate) fn gulbrandsen(r: f32, g: f32) -> (f32, f32) {
    let r = r.clamp(0.0, 0.99);
    let g = g.clamp(0.0, 1.0);
    let sr = r.sqrt();
    let n = g * (1.0 - r) / (1.0 + r) + (1.0 - g) * (1.0 + sr) / (1.0 - sr);
    let k2 = (r * (n + 1.0) * (n + 1.0) - (n - 1.0) * (n - 1.0)) / (1.0 - r);
    (n, k2.max(0.0).sqrt())
}
