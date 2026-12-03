use std::sync::Arc;

use crate::aces::{self, GamutCompress, OutputTransform};
use crate::colorimetry::{self as cm, Chromaticities, M3};
use crate::error::{OcioError, Result};
use crate::ops::{MonCurve, Op, PixelFn};
use crate::processor::Step;
use crate::transform::{Direction, NegativeStyle};

enum Piece {
    Affine(M3, [f64; 3]),
    Ops(Op, Op),
    Func(&'static str, PixelFn, Option<PixelFn>),
}

fn matrix(m: M3) -> Piece {
    Piece::Affine(m, [0.0; 3])
}

fn per_channel(name: &'static str, f: fn(f64) -> f64, inv: fn(f64) -> f64) -> Piece {
    let fwd: PixelFn = Arc::new(move |p: [f32; 3]| p.map(|v| f(v as f64) as f32));
    let back: PixelFn = Arc::new(move |p: [f32; 3]| p.map(|v| inv(v as f64) as f32));
    Piece::Func(name, fwd, Some(back))
}

fn power(gamma: f64, mirror: bool) -> Piece {
    let style = if mirror { NegativeStyle::Mirror } else { NegativeStyle::Clamp };
    let g = gamma as f32;
    Piece::Ops(Op::Power { exp: [1.0 / g; 3], style }, Op::Power { exp: [g; 3], style })
}

fn srgb_curve(mirror: bool) -> Piece {
    let p = [MonCurve::new(2.4, 0.055); 3];
    Piece::Ops(Op::MonCurve { decode: false, p, mirror }, Op::MonCurve { decode: true, p, mirror })
}

fn xyz_d65_to(prims: &Chromaticities) -> M3 {
    if prims.w == cm::WHITE_D65 {
        cm::xyz_to_rgb(prims)
    } else {
        cm::mul(&cm::xyz_to_rgb(prims), &cm::adaptation(cm::WHITE_D65, prims.w, &cm::BRADFORD))
    }
}

fn to_ap0(prims: &Chromaticities, cone: &M3) -> M3 {
    cm::rgb_to_rgb(prims, &cm::AP0, cone)
}

fn transpose(m: M3) -> M3 {
    [[m[0][0], m[1][0], m[2][0]], [m[0][1], m[1][1], m[2][1]], [m[0][2], m[1][2], m[2][2]]]
}

const PQ_M1: f64 = 0.159_301_757_812_5;
const PQ_M2: f64 = 78.843_75;
const PQ_C1: f64 = 0.835_937_5;
const PQ_C2: f64 = 18.851_562_5;
const PQ_C3: f64 = 18.6875;

fn pq_encode(nits_over_100: f64) -> f64 {
    let l = nits_over_100.abs() / 100.0;
    let lm = l.powf(PQ_M1);
    let n = ((PQ_C1 + PQ_C2 * lm) / (1.0 + PQ_C3 * lm)).powf(PQ_M2);
    if nits_over_100 < 0.0 {
        -n
    } else {
        n
    }
}

fn pq_decode(n: f64) -> f64 {
    let np = n.abs().min(1.0).powf(1.0 / PQ_M2);
    let l = (np - PQ_C1).max(0.0) / (PQ_C2 - PQ_C3 * np);
    let y = l.powf(1.0 / PQ_M1) * 100.0;
    if n < 0.0 {
        -y
    } else {
        y
    }
}

const HLG_A: f64 = 0.178_832_77;
const HLG_B: f64 = 0.284_668_92;
const HLG_C: f64 = 0.559_910_73;

fn hlg_oetf(e: f64) -> f64 {
    let a = e.abs();
    let v = if a <= 1.0 / 12.0 { (3.0 * a).sqrt() } else { HLG_A * (12.0 * a - HLG_B).ln() + HLG_C };
    v.copysign(e)
}

fn hlg_oetf_inverse(v: f64) -> f64 {
    let a = v.abs();
    let e = if a <= 0.5 { a * a / 3.0 } else { (((a - HLG_C) / HLG_A).exp() + HLG_B) / 12.0 };
    e.copysign(v)
}

fn hlg_curve(x: f64) -> f64 {
    hlg_oetf(x / 3.0)
}

fn hlg_curve_inverse(v: f64) -> f64 {
    hlg_oetf_inverse(v) * 3.0
}

fn acescct_decode(v: f64) -> f64 {
    if v > 0.155_251_141_552_511 {
        2f64.powf(v * 17.52 - 9.72)
    } else {
        (v - 0.072_905_534_195_835_5) / 10.540_237_741_654_5
    }
}

fn acescct_encode(x: f64) -> f64 {
    if x <= 0.0078125 {
        10.540_237_741_654_5 * x + 0.072_905_534_195_835_5
    } else {
        (x.log2() + 9.72) / 17.52
    }
}

fn acescc_decode(v: f64) -> f64 {
    if v < -0.301_369_863_0 {
        (2f64.powf(v * 17.52 - 9.72) - 2f64.powf(-16.0)) * 2.0
    } else if v < (65504f64.log2() + 9.72) / 17.52 {
        2f64.powf(v * 17.52 - 9.72)
    } else {
        65504.0
    }
}

fn acescc_encode(x: f64) -> f64 {
    if x <= 0.0 {
        (2f64.powf(-16.0).log2() + 9.72) / 17.52
    } else if x < 2f64.powf(-15.0) {
        ((2f64.powf(-16.0) + x * 0.5).log2() + 9.72) / 17.52
    } else {
        (x.log2() + 9.72) / 17.52
    }
}

fn proxy_decode(v: f64) -> f64 {
    2f64.powf(((v * 1023.0).clamp(64.0, 940.0) - 425.0) / 50.0 - 2.5)
}

fn proxy_encode(x: f64) -> f64 {
    let cv = if x <= 2f64.powf(-9.72) { 64.0 } else { ((x.log2() + 2.5) * 50.0 + 425.0).clamp(64.0, 940.0) };
    cv / 1023.0
}

const APPLE_R0: f64 = -0.056_410_88;
const APPLE_RT: f64 = 0.01;
const APPLE_C: f64 = 47.287_112_36;
const APPLE_BETA: f64 = 0.009_640_52;
const APPLE_GAMMA: f64 = 0.085_504_79;
const APPLE_DELTA: f64 = 0.693_369_45;

fn apple_decode(p: f64) -> f64 {
    let pt = APPLE_C * (APPLE_RT - APPLE_R0) * (APPLE_RT - APPLE_R0);
    if p >= pt {
        2f64.powf((p - APPLE_DELTA) / APPLE_GAMMA) - APPLE_BETA
    } else if p >= 0.0 {
        (p / APPLE_C).sqrt() + APPLE_R0
    } else {
        APPLE_R0
    }
}

fn apple_encode(r: f64) -> f64 {
    if r >= APPLE_RT {
        APPLE_GAMMA * (r + APPLE_BETA).log2() + APPLE_DELTA
    } else if r >= APPLE_R0 {
        APPLE_C * (r - APPLE_R0) * (r - APPLE_R0)
    } else {
        0.0
    }
}

fn clog2_decode(v: f64) -> f64 {
    if v < 0.092_864_125 {
        -(10f64.powf((0.092_864_125 - v) / 0.241_360_77) - 1.0) / 87.099_375
    } else {
        (10f64.powf((v - 0.092_864_125) / 0.241_360_77) - 1.0) / 87.099_375
    }
}

fn clog2_encode(x: f64) -> f64 {
    if x < 0.0 {
        -0.241_360_77 * (1.0 - 87.099_375 * x).log10() + 0.092_864_125
    } else {
        0.241_360_77 * (87.099_375 * x + 1.0).log10() + 0.092_864_125
    }
}

fn clog3_decode(v: f64) -> f64 {
    if v < 0.097_465_473 {
        -(10f64.powf((0.127_839_01 - v) / 0.367_268_45) - 1.0) / 14.983_25
    } else if v <= 0.152_778_91 {
        (v - 0.125_122_19) / 1.975_479_8
    } else {
        (10f64.powf((v - 0.122_405_37) / 0.367_268_45) - 1.0) / 14.983_25
    }
}

fn clog3_encode(x: f64) -> f64 {
    if x < -0.014 {
        -0.367_268_45 * (1.0 - 14.983_25 * x).log10() + 0.127_839_01
    } else if x <= 0.014 {
        1.975_479_8 * x + 0.125_122_19
    } else {
        0.367_268_45 * (14.983_25 * x + 1.0).log10() + 0.122_405_37
    }
}

fn clog2_decode_09(v: f64) -> f64 {
    0.9 * clog2_decode(v.clamp(0.0, 1.0))
}

fn clog2_encode_09(x: f64) -> f64 {
    clog2_encode(x / 0.9).clamp(0.0, 1.0)
}

fn clog3_decode_09(v: f64) -> f64 {
    0.9 * clog3_decode(v.clamp(0.0, 1.0))
}

fn clog3_encode_09(x: f64) -> f64 {
    clog3_encode(x / 0.9).clamp(0.0, 1.0)
}

fn logc3_decode(v: f64) -> f64 {
    let (cut, a, b, c, d, e, f) = (0.010_591, 5.555_556, 0.052_272, 0.247_190, 0.385_537, 5.367_655, 0.092_809);
    if v > e * cut + f {
        (10f64.powf((v - d) / c) - b) / a
    } else {
        (v - f) / e
    }
}

fn logc3_encode(x: f64) -> f64 {
    let (cut, a, b, c, d, e, f) = (0.010_591, 5.555_556, 0.052_272, 0.247_190, 0.385_537, 5.367_655, 0.092_809);
    if x > cut {
        c * (a * x + b).log10() + d
    } else {
        e * x + f
    }
}

fn logc4_consts() -> (f64, f64, f64, f64, f64) {
    let a = (2f64.powf(18.0) - 16.0) / 117.45;
    let b = (1023.0 - 95.0) / 1023.0;
    let c = 95.0 / 1023.0;
    let s = (7.0 * 2f64.ln() * 2f64.powf(7.0 - 14.0 * c / b)) / (a * b);
    let t = (2f64.powf(14.0 * (-c / b) + 6.0) - 64.0) / a;
    (a, b, c, s, t)
}

fn logc4_decode(v: f64) -> f64 {
    let (a, b, c, s, t) = logc4_consts();
    if v >= 0.0 {
        (2f64.powf(14.0 * (v - c) / b + 6.0) - 64.0) / a
    } else {
        v * s + t
    }
}

fn logc4_encode(x: f64) -> f64 {
    let (a, b, c, s, t) = logc4_consts();
    if x >= t {
        ((a * x + 64.0).log2() - 6.0) / 14.0 * b + c
    } else {
        (x - t) / s
    }
}

fn vlog_decode(v: f64) -> f64 {
    if v < 0.181 {
        (v - 0.125) / 5.6
    } else {
        10f64.powf((v - 0.598_206) / 0.241_514) - 0.008_73
    }
}

fn vlog_encode(x: f64) -> f64 {
    if x < 0.01 {
        5.6 * x + 0.125
    } else {
        0.241_514 * (x + 0.008_73).log10() + 0.598_206
    }
}

fn log3g10_decode(v: f64) -> f64 {
    let out = if v < 0.0 { v / 15.1927 } else { (10f64.powf(v / 0.224_282) - 1.0) / 155.975_327 };
    out - 0.01
}

fn log3g10_encode(x: f64) -> f64 {
    let y = x + 0.01;
    if y < 0.0 {
        y * 15.1927
    } else {
        0.224_282 * (y * 155.975_327 + 1.0).log10()
    }
}

fn redlogfilm_decode(v: f64) -> f64 {
    let black = 10f64.powf((95.0 - 685.0) / 300.0);
    (10f64.powf((1023.0 * v - 685.0) / 300.0) - black) / (1.0 - black)
}

fn redlogfilm_encode(x: f64) -> f64 {
    let black = 10f64.powf((95.0 - 685.0) / 300.0);
    (685.0 + 300.0 * (x * (1.0 - black) + black).max(f32::MIN_POSITIVE as f64).log10()) / 1023.0
}

fn slog3_decode(v: f64) -> f64 {
    if v >= 171.210_294_692_9 / 1023.0 {
        10f64.powf((v * 1023.0 - 420.0) / 261.5) * (0.18 + 0.01) - 0.01
    } else {
        (v * 1023.0 - 95.0) * 0.011_25 / (171.210_294_692_9 - 95.0)
    }
}

fn slog3_encode(x: f64) -> f64 {
    if x >= 0.011_25 {
        (420.0 + ((x + 0.01) / (0.18 + 0.01)).log10() * 261.5) / 1023.0
    } else {
        (x * (171.210_294_692_9 - 95.0) / 0.011_25 + 95.0) / 1023.0
    }
}

fn prims(r: [f64; 2], g: [f64; 2], b: [f64; 2], w: [f64; 2]) -> Chromaticities {
    Chromaticities { r, g, b, w }
}

fn adx(sixteen: bool) -> Piece {
    let cdd_to_cid = transpose([[0.75573, 0.05901, 0.16134], [0.22197, 0.96928, 0.07406], [0.02230, -0.02829, 0.76460]]);
    let exp_to_aces = transpose([[0.72286, 0.11923, 0.01427], [0.12630, 0.76418, 0.08213], [0.15084, 0.11659, 0.90359]]);
    let table: [[f64; 2]; 11] = [
        [-0.19, -6.0],
        [0.01, -2.721_718_645],
        [0.028, -2.521_718_645],
        [0.054, -2.321_718_645],
        [0.095, -2.121_718_645],
        [0.145, -1.921_718_645],
        [0.22, -1.721_718_645],
        [0.3, -1.521_718_645],
        [0.4, -1.321_718_645],
        [0.5, -1.121_718_645],
        [0.6, -0.926_545_676_714_876],
    ];
    let ref_pt = (7120.0 - 1520.0) / 8000.0 * (100.0 / 55.0) - 0.18f64.log10();
    let f = move |p: [f32; 3]| {
        let cdd = p.map(|v| if sixteen { (v as f64 * 65535.0 - 1520.0) / 8000.0 } else { (v as f64 * 1023.0 - 95.0) / 500.0 });
        let cid = cm::apply(&cdd_to_cid, cdd);
        let e = cid.map(|c| {
            let log_e = if c <= 0.6 {
                if c <= table[0][0] {
                    table[0][1]
                } else {
                    let i = table.iter().rposition(|t| t[0] <= c).unwrap_or(0).min(9);
                    let (a, b) = (table[i], table[i + 1]);
                    a[1] + (b[1] - a[1]) * (c - a[0]) / (b[0] - a[0])
                }
            } else {
                (100.0 / 55.0) * c - ref_pt
            };
            10f64.powf(log_e)
        });
        cm::apply(&exp_to_aces, e).map(|v| v as f32)
    };
    Piece::Func(if sixteen { "adx16" } else { "adx10" }, Arc::new(f), None)
}

fn xyz_to_display(target: &Chromaticities) -> Piece {
    matrix(xyz_d65_to(target))
}

const OUTPUT_PREFIX: &str = "ACES-OUTPUT - ACES2065-1_to_CIE-XYZ-D65 - ";

fn pieces(style: &str) -> Result<Vec<Piece>> {
    let ap1_to_ap0 = cm::rgb_to_rgb(&cm::AP1, &cm::AP0, &cm::BRADFORD);
    let ap0_xyz65 = cm::mul(&cm::adaptation(cm::WHITE_ACES, cm::WHITE_D65, &cm::BRADFORD), &cm::rgb_to_xyz(&cm::AP0));
    let ap1_xyz65 = cm::mul(&cm::adaptation(cm::WHITE_ACES, cm::WHITE_D65, &cm::BRADFORD), &cm::rgb_to_xyz(&cm::AP1));
    let awg3 = prims([0.684, 0.313], [0.221, 0.848], [0.0861, -0.102], cm::WHITE_D65);
    let awg4 = prims([0.7347, 0.2653], [0.1424, 0.8576], [0.0991, -0.0308], cm::WHITE_D65);
    let sgamut3 = prims([0.73, 0.28], [0.14, 0.855], [0.1, -0.05], cm::WHITE_D65);
    let sgamut3_cine = prims([0.766, 0.275], [0.225, 0.8], [0.089, -0.087], cm::WHITE_D65);
    let venice_sg3 = prims(
        [0.740_464_264_304_292, 0.279_364_374_750_66],
        [0.089_241_145_423_286, 0.893_809_528_608_105],
        [0.110_488_236_673_827, -0.052_579_333_080_476],
        cm::WHITE_D65,
    );
    let venice_sg3_cine = prims(
        [0.775_901_871_567_345, 0.274_502_392_854_799],
        [0.188_682_902_773_355, 0.828_684_937_020_288],
        [0.101_337_382_499_301, -0.089_187_517_306_263],
        cm::WHITE_D65,
    );
    let vgamut = prims([0.73, 0.28], [0.165, 0.84], [0.1, -0.03], cm::WHITE_D65);
    let rwg = prims([0.780_308, 0.304_253], [0.121_595, 1.493_994], [0.095_612, -0.084_589], cm::WHITE_D65);
    let pq = || per_channel("pq_encode", pq_encode, pq_decode);
    Ok(match style {
        "IDENTITY" => vec![],
        "UTILITY - ACES-AP0_to_CIE-XYZ-D65_BFD" => vec![matrix(ap0_xyz65)],
        "UTILITY - ACES-AP1_to_CIE-XYZ-D65_BFD" => vec![matrix(ap1_xyz65)],
        "UTILITY - ACES-AP1_to_LINEAR-REC709_BFD" => vec![matrix(cm::rgb_to_rgb(&cm::AP1, &cm::REC709, &cm::BRADFORD))],
        "CURVE - ACEScct-LOG_to_LINEAR" => vec![per_channel("acescct_decode", acescct_decode, acescct_encode)],
        "ACEScct_to_ACES2065-1" => vec![per_channel("acescct_decode", acescct_decode, acescct_encode), matrix(ap1_to_ap0)],
        "ACEScc_to_ACES2065-1" => vec![per_channel("acescc_decode", acescc_decode, acescc_encode), matrix(ap1_to_ap0)],
        "ACEScg_to_ACES2065-1" => vec![matrix(ap1_to_ap0)],
        "ACESproxy10i_to_ACES2065-1" => vec![per_channel("acesproxy_decode", proxy_decode, proxy_encode), matrix(ap1_to_ap0)],
        "ADX10_to_ACES2065-1" => vec![adx(false)],
        "ADX16_to_ACES2065-1" => vec![adx(true)],
        "ACES-LMT - BLUE_LIGHT_ARTIFACT_FIX" => vec![matrix(transpose([
            [0.940_437_268_3, 0.008_378_696_9, 0.000_547_126_1],
            [-0.018_306_878_7, 0.828_659_993_9, -0.000_883_374_6],
            [0.077_869_610_4, 0.162_961_309_2, 1.000_336_248_6],
        ]))],
        "ACES-LMT - ACES 1.3 Reference Gamut Compression" => {
            let g = Arc::new(GamutCompress::reference());
            let gi = g.clone();
            let f: PixelFn = Arc::new(move |p: [f32; 3]| g.eval(p.map(f64::from), false).map(|v| v as f32));
            let i: PixelFn = Arc::new(move |p: [f32; 3]| gi.eval(p.map(f64::from), true).map(|v| v as f32));
            vec![Piece::Func("aces_gamut_compress", f, Some(i))]
        }
        s if s.starts_with(OUTPUT_PREFIX) => {
            let name = &s[OUTPUT_PREFIX.len()..];
            if name.ends_with("_2.0") {
                return Err(OcioError::Unsupported(format!(
                    "built-in {s:?}: the ACES 2.0 output transforms are not implemented (the ACES 1.0 and 1.1 ones are)"
                )));
            }
            let spec = aces::output_spec(name).ok_or_else(|| OcioError::Unsupported(format!("unknown built-in transform {s:?}")))?;
            let t = Arc::new(OutputTransform::new(spec));
            let ti = t.clone();
            let f: PixelFn = Arc::new(move |p: [f32; 3]| t.eval(p.map(f64::from)).map(|v| v as f32));
            let i: PixelFn = Arc::new(move |p: [f32; 3]| ti.eval_inverse(p.map(f64::from)).map(|v| v as f32));
            vec![Piece::Func("aces_output", f, Some(i))]
        }
        "APPLE_LOG_to_ACES2065-1" => {
            vec![per_channel("apple_log_decode", apple_decode, apple_encode), matrix(to_ap0(&cm::REC2020, &cm::BRADFORD))]
        }
        "CURVE - APPLE_LOG_to_LINEAR" => vec![per_channel("apple_log_decode", apple_decode, apple_encode)],
        "ARRI_ALEXA-LOGC-EI800-AWG_to_ACES2065-1" => {
            vec![per_channel("logc3_decode", logc3_decode, logc3_encode), matrix(to_ap0(&awg3, &cm::CAT02))]
        }
        "ARRI_LOGC4_to_ACES2065-1" => vec![per_channel("logc4_decode", logc4_decode, logc4_encode), matrix(to_ap0(&awg4, &cm::CAT02))],
        "CANON_CLOG2-CGAMUT_to_ACES2065-1" => {
            vec![per_channel("clog2_decode", clog2_decode_09, clog2_encode_09), matrix(to_ap0(&cm::CANON_CGAMUT, &cm::CAT02))]
        }
        "CURVE - CANON_CLOG2_to_LINEAR" => vec![per_channel("clog2_decode", clog2_decode_09, clog2_encode_09)],
        "CANON_CLOG3-CGAMUT_to_ACES2065-1" => {
            vec![per_channel("clog3_decode", clog3_decode_09, clog3_encode_09), matrix(to_ap0(&cm::CANON_CGAMUT, &cm::CAT02))]
        }
        "CURVE - CANON_CLOG3_to_LINEAR" => vec![per_channel("clog3_decode", clog3_decode_09, clog3_encode_09)],
        "PANASONIC_VLOG-VGAMUT_to_ACES2065-1" => {
            vec![per_channel("vlog_decode", vlog_decode, vlog_encode), matrix(to_ap0(&vgamut, &cm::BRADFORD))]
        }
        "RED_REDLOGFILM-RWG_to_ACES2065-1" => {
            vec![per_channel("redlogfilm_decode", redlogfilm_decode, redlogfilm_encode), matrix(to_ap0(&rwg, &cm::BRADFORD))]
        }
        "RED_LOG3G10-RWG_to_ACES2065-1" => {
            vec![per_channel("log3g10_decode", log3g10_decode, log3g10_encode), matrix(to_ap0(&rwg, &cm::BRADFORD))]
        }
        "SONY_SLOG3-SGAMUT3_to_ACES2065-1" => {
            vec![per_channel("slog3_decode", slog3_decode, slog3_encode), matrix(to_ap0(&sgamut3, &cm::CAT02))]
        }
        "SONY_SLOG3-SGAMUT3.CINE_to_ACES2065-1" => {
            vec![per_channel("slog3_decode", slog3_decode, slog3_encode), matrix(to_ap0(&sgamut3_cine, &cm::CAT02))]
        }
        "SONY_SLOG3-SGAMUT3-VENICE_to_ACES2065-1" => {
            vec![per_channel("slog3_decode", slog3_decode, slog3_encode), matrix(to_ap0(&venice_sg3, &cm::CAT02))]
        }
        "SONY_SLOG3-SGAMUT3.CINE-VENICE_to_ACES2065-1" => {
            vec![per_channel("slog3_decode", slog3_decode, slog3_encode), matrix(to_ap0(&venice_sg3_cine, &cm::CAT02))]
        }
        "DISPLAY - CIE-XYZ-D65_to_REC.1886-REC.709" => vec![xyz_to_display(&cm::REC709), power(2.4, false)],
        "DISPLAY - CIE-XYZ-D65_to_REC.1886-REC.709 - MIRROR NEGS" => vec![xyz_to_display(&cm::REC709), power(2.4, true)],
        "DISPLAY - CIE-XYZ-D65_to_REC.1886-REC.2020" => vec![xyz_to_display(&cm::REC2020), power(2.4, false)],
        "DISPLAY - CIE-XYZ-D65_to_REC.1886-REC.2020 - MIRROR NEGS" => vec![xyz_to_display(&cm::REC2020), power(2.4, true)],
        "DISPLAY - CIE-XYZ-D65_to_G2.2-REC.709" => vec![xyz_to_display(&cm::REC709), power(2.2, false)],
        "DISPLAY - CIE-XYZ-D65_to_G2.2-REC.709 - MIRROR NEGS" => vec![xyz_to_display(&cm::REC709), power(2.2, true)],
        "DISPLAY - CIE-XYZ-D65_to_sRGB" => vec![xyz_to_display(&cm::REC709), srgb_curve(false)],
        "DISPLAY - CIE-XYZ-D65_to_sRGB - MIRROR NEGS" => vec![xyz_to_display(&cm::REC709), srgb_curve(true)],
        "DISPLAY - CIE-XYZ-D65_to_G2.6-P3-DCI-BFD" => vec![xyz_to_display(&cm::P3_DCI), power(2.6, false)],
        "DISPLAY - CIE-XYZ-D65_to_G2.6-P3-D65" => vec![xyz_to_display(&cm::P3_D65), power(2.6, false)],
        "DISPLAY - CIE-XYZ-D65_to_G2.6-P3-D65 - MIRROR NEGS" => vec![xyz_to_display(&cm::P3_D65), power(2.6, true)],
        "DISPLAY - CIE-XYZ-D65_to_G2.6-P3-D60-BFD" => vec![xyz_to_display(&cm::P3_D60), power(2.6, false)],
        "DISPLAY - CIE-XYZ-D65_to_DCDM-D65" => {
            vec![matrix([[48.0 / 52.37, 0.0, 0.0], [0.0, 48.0 / 52.37, 0.0], [0.0, 0.0, 48.0 / 52.37]]), power(2.6, false)]
        }
        "DISPLAY - CIE-XYZ-D65_to_DisplayP3" | "DISPLAY - CIE-XYZ-D65_to_DisplayP3-HDR" => {
            vec![xyz_to_display(&cm::P3_D65), srgb_curve(true)]
        }
        "CURVE - ST-2084_to_LINEAR" => vec![per_channel("pq_decode", pq_decode, pq_encode)],
        "CURVE - LINEAR_to_ST-2084" => vec![pq()],
        "DISPLAY - CIE-XYZ-D65_to_REC.2100-PQ" => vec![xyz_to_display(&cm::REC2020), pq()],
        "DISPLAY - CIE-XYZ-D65_to_ST2084-P3-D65" => vec![xyz_to_display(&cm::P3_D65), pq()],
        "DISPLAY - CIE-XYZ-D65_to_ST2084-DCDM-D65" => vec![pq()],
        "CURVE - HLG-OETF" => vec![per_channel("hlg_oetf", hlg_curve, hlg_curve_inverse)],
        "CURVE - HLG-OETF-INVERSE" => vec![per_channel("hlg_oetf_inverse", hlg_curve_inverse, hlg_curve)],
        "DISPLAY - CIE-XYZ-D65_to_REC.2100-HLG-1000nit" => vec![xyz_to_display(&cm::REC2020), hlg_display(1000.0)],
        other => {
            return Err(OcioError::Unsupported(format!(
                "built-in transform {other:?} is not implemented (see the fsh-ocio part file for the supported list)"
            )))
        }
    })
}

fn hlg_display(peak: f64) -> Piece {
    let gamma = 1.2 + 0.42 * (peak / 1000.0).log10();
    let w = [0.2627, 0.6780, 0.0593];
    let f = move |p: [f32; 3]| {
        let d = p.map(|v| v as f64 * 100.0 / peak);
        let yd = w[0] * d[0] + w[1] * d[1] + w[2] * d[2];
        let k = if yd > 0.0 { yd.powf((1.0 - gamma) / gamma) } else { 0.0 };
        d.map(|v| hlg_oetf(v * k) as f32)
    };
    let inv = move |p: [f32; 3]| {
        let s = p.map(|v| hlg_oetf_inverse(v as f64));
        let ys = w[0] * s[0] + w[1] * s[1] + w[2] * s[2];
        let k = if ys > 0.0 { ys.powf(gamma - 1.0) } else { 0.0 };
        s.map(|v| (v * k * peak / 100.0) as f32)
    };
    Piece::Func("hlg_display", Arc::new(f), Some(Arc::new(inv)))
}

/// Compiles a BuiltinTransform style.
pub(crate) fn compile(style: &str, dir: Direction, steps: &mut Vec<Step>) -> Result<()> {
    let ps = pieces(style.trim())?;
    if dir == Direction::Forward {
        for p in ps {
            steps.push(match p {
                Piece::Affine(m, o) => Step::Affine { m, offset: o },
                Piece::Ops(f, _) => Step::Op(f),
                Piece::Func(name, f, _) => Step::Op(Op::Func(name, f)),
            });
        }
        return Ok(());
    }
    for p in ps.into_iter().rev() {
        steps.push(match p {
            Piece::Affine(m, o) => Step::inverse_affine(&m, o).ok_or_else(|| OcioError::Unsupported(format!("inverse of {style:?}")))?,
            Piece::Ops(_, i) => Step::Op(i),
            Piece::Func(name, _, Some(i)) => Step::Op(Op::Func(name, i)),
            Piece::Func(..) => return Err(OcioError::Unsupported(format!("the inverse of built-in {style:?}"))),
        });
    }
    Ok(())
}

/// Compiles a FixedFunctionTransform style (the ACES gamut compression, dark to dim and the XYZ to xyY family).
pub(crate) fn fixed_function(style: &str, params: &[f64], dir: Direction, steps: &mut Vec<Step>) -> Result<()> {
    let inverse = dir == Direction::Inverse;
    let f: PixelFn = match style {
        "ACES_GamutComp13" | "ACES_GAMUT_COMP_13" | "aces_gamutcomp13" => {
            if params.len() != 7 {
                return Err(OcioError::Unsupported("ACES_GamutComp13 needs 7 params".into()));
            }
            let g = GamutCompress::new([params[0], params[1], params[2]], [params[3], params[4], params[5]], params[6]);
            Arc::new(move |p: [f32; 3]| g.eval(p.map(f64::from), inverse).map(|v| v as f32))
        }
        "ACES_DarkToDim10" | "ACES_DARK_TO_DIM_10" | "aces_darktodim10" => {
            let m = aces::AcesMatrices::new();
            let g = if inverse { 1.0 / 0.9811 } else { 0.9811 };
            Arc::new(move |p: [f32; 3]| aces::dark_to_dim(&m, p.map(f64::from), g).map(|v| v as f32))
        }
        "XYZ_TO_xyY" | "xyz_to_xyy" => Arc::new(move |p: [f32; 3]| {
            if !inverse {
                let s = p[0] + p[1] + p[2];
                let s = if s == 0.0 { 1e-10 } else { s };
                [p[0] / s, p[1] / s, p[1]]
            } else {
                let y = if p[1] == 0.0 { 1e-10 } else { p[1] };
                [p[0] * p[2] / y, p[2], (1.0 - p[0] - p[1]) * p[2] / y]
            }
        }),
        other => {
            return Err(OcioError::Unsupported(format!(
                "FixedFunctionTransform style {other:?} (ACES_GamutComp13, ACES_DarkToDim10 and XYZ_TO_xyY are supported)"
            )))
        }
    };
    steps.push(Step::Op(Op::Func("fixed_function", f)));
    Ok(())
}
