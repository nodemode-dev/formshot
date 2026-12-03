use super::colour::{apply_f, inverse, matrices, to_f32, M3, M3f};
use fsh_core::srgb_encode;
use std::sync::OnceLock;

const INSET: M3 = [
    [0.856_627_153_315_983, 0.095_121_240_538_158_8, 0.048_251_606_145_858_3],
    [0.137_318_972_929_847, 0.761_241_990_602_591, 0.101_439_036_467_562],
    [0.111_898_212_999_95, 0.076_799_418_603_190_3, 0.811_302_368_396_859],
];

const OUTSET_INVERSE: M3 = [
    [0.899_796_955_911_611, 0.087_199_619_202_835_1, 0.013_003_424_885_555],
    [0.111_420_988_957_48, 0.875_575_586_156_966, 0.013_003_424_885_554_8],
    [0.111_420_988_957_48, 0.087_199_619_202_834_9, 0.801_379_391_839_686],
];

const LOG2_MIN: f32 = -10.0;
const LOG2_MAX: f32 = 6.5;
const MID_GREY: f32 = 0.18;
const SLOPE: f32 = 2.4;
const POWER: f32 = 1.5;
const HUE_MIX: f32 = 0.4;

struct Agx {
    inset: M3f,
    outset: M3f,
    px: f32,
    py: f32,
    scale_toe: f32,
    scale_shoulder: f32,
}

fn scale(lx: f32, ly: f32, tx: f32, ty: f32) -> f32 {
    let a = (SLOPE * (lx - tx)).powf(-POWER);
    let b = (SLOPE * (lx - tx) / (ly - ty)).powf(POWER) - 1.0;
    (a * b).powf(-1.0 / POWER)
}

fn params() -> &'static Agx {
    static P: OnceLock<Agx> = OnceLock::new();
    P.get_or_init(|| {
        let px = -LOG2_MIN / (LOG2_MAX - LOG2_MIN);
        let py = MID_GREY.powf(1.0 / 2.4);
        Agx {
            inset: to_f32(&INSET),
            outset: to_f32(&inverse(&OUTSET_INVERSE)),
            px,
            py,
            scale_toe: -scale(1.0, 1.0, 1.0 - px, 1.0 - py),
            scale_shoulder: scale(1.0, 1.0, px, py),
        }
    })
}

/// The tunable sigmoid (toe and shoulder powers 1.5, fulcrum slope 2.4 through (10 / 16.5, 0.18^(1 / 2.4))) on the
/// normalised log2 value.
pub fn agx_sigmoid(x: f32) -> f32 {
    let p = params();
    let curve = |scale: f32| {
        let z = SLOPE * (x - p.px) / scale;
        scale * (z / (1.0 + z.powf(POWER)).powf(1.0 / POWER)) + p.py
    };
    if x < p.px {
        curve(p.scale_toe)
    } else {
        curve(p.scale_shoulder)
    }
}

fn hue(c: [f32; 3]) -> Option<f32> {
    let mx = c[0].max(c[1]).max(c[2]);
    let d = mx - c[0].min(c[1]).min(c[2]);
    if d <= 0.0 {
        return None;
    }
    let h = if c[0] == mx {
        (c[1] - c[2]) / d
    } else if c[1] == mx {
        2.0 + (c[2] - c[0]) / d
    } else {
        4.0 + (c[0] - c[1]) / d
    };
    Some((h / 6.0).rem_euclid(1.0))
}

fn with_hue(c: [f32; 3], h: f32) -> [f32; 3] {
    let v = c[0].max(c[1]).max(c[2]);
    let mn = c[0].min(c[1]).min(c[2]);
    if v <= 0.0 {
        return c;
    }
    let s = (v - mn) / v;
    let h6 = h.rem_euclid(1.0) * 6.0;
    let i = (h6.floor() as i32).rem_euclid(6);
    let f = h6 - h6.floor();
    let (p, q, t) = (v * (1.0 - s), v * (1.0 - s * f), v * (1.0 - s * (1.0 - f)));
    match i {
        0 => [v, t, p],
        1 => [q, v, p],
        2 => [p, v, t],
        3 => [p, q, v],
        4 => [t, p, v],
        _ => [v, p, q],
    }
}

/// AgX base on linear Rec.2020 (D65) scene light: linear Rec.2020 display light in 0..1.
pub fn agx_rec2020(c: [f32; 3]) -> [f32; 3] {
    let p = params();
    let inset = apply_f(&p.inset, c.map(|v| v.max(0.0)));
    let pre_hue = hue(inset);
    let range = LOG2_MAX - LOG2_MIN;
    let formed = inset.map(|v| {
        let log = (((v.max(1.0e-10) / MID_GREY).log2() - LOG2_MIN) / range).clamp(0.0, 1.0);
        agx_sigmoid(log).clamp(0.0, 1.0).powf(2.4)
    });
    let mixed = match (pre_hue, hue(formed)) {
        (Some(h1), Some(h2)) => {
            let mut h2 = h2;
            if h2 - h1 > 0.5 {
                h2 -= 1.0;
            } else if h2 - h1 < -0.5 {
                h2 += 1.0;
            }
            with_hue(formed, h1 + HUE_MIX * (h2 - h1))
        }
        _ => formed,
    };
    apply_f(&p.outset, mixed).map(|v| v.clamp(0.0, 1.0))
}

/// AgX for an sRGB display from linear sRGB: Rec.2020 base, then Rec.709 and the sRGB encoding.
pub fn agx(c: [f32; 3]) -> [f32; 3] {
    agx_display(apply_f(&matrices().rec709_to_rec2020, c))
}

/// AgX for an sRGB display from linear Rec.2020.
pub fn agx_display(rec2020: [f32; 3]) -> [f32; 3] {
    let lin = apply_f(&matrices().rec2020_to_rec709, agx_rec2020(rec2020));
    lin.map(|v| srgb_encode(v.clamp(0.0, 1.0)))
}
