use std::f32::consts::{LN_2, LOG2_E, SQRT_2};

/// Base-2 logarithm by exponent extraction and the atanh series of the mantissa reduced to [sqrt(1/2), sqrt(2)):
/// absolute error under 3e-7 for positive finite input; 0 gives -infinity, negative and NaN give NaN.
#[inline]
pub fn log2(x: f32) -> f32 {
    if x == 0.0 {
        return f32::NEG_INFINITY;
    }
    if x < 0.0 || x.is_nan() {
        return f32::NAN;
    }
    if x == f32::INFINITY {
        return f32::INFINITY;
    }
    if x < f32::MIN_POSITIVE {
        return log2_normal(x * 8_388_608.0) - 23.0;
    }
    log2_normal(x)
}

/// `log2` without the edge cases, for positive normal finite input only (branch-free, so loops vectorise).
#[inline]
pub fn log2_normal(x: f32) -> f32 {
    let bits = x.to_bits();
    let e = ((bits >> 23) & 0xff) as i32 - 127;
    let m = f32::from_bits((bits & 0x007f_ffff) | 0x3f80_0000);
    let big = m > SQRT_2;
    let m = if big { m * 0.5 } else { m };
    let e = e + big as i32;
    let t = (m - 1.0) / (m + 1.0);
    let t2 = t * t;
    let ln_m = t * (2.0 + t2 * (2.0 / 3.0 + t2 * (2.0 / 5.0 + t2 * (2.0 / 7.0 + t2 * (2.0 / 9.0)))));
    e as f32 + ln_m * LOG2_E
}

/// 2^x by splitting x into an integer (built in the exponent bits) and a fraction in [-1/2, 1/2] (degree 6 Taylor
/// polynomial of e^(f ln 2)): relative error under 3e-7; below -126 gives 0, from 127.5 up infinity, NaN gives NaN.
/// Rounds by truncating conversions, since `f32::round` is a library call on baseline x86-64.
#[inline]
pub fn exp2(x: f32) -> f32 {
    if x.is_nan() {
        return x;
    }
    if x >= 128.0 {
        return f32::INFINITY;
    }
    if x < -126.0 {
        return 0.0;
    }
    exp2_in_range(x)
}

/// `exp2` for x in -126..127.5 only (branch-free, so loops vectorise).
#[inline]
pub fn exp2_in_range(x: f32) -> f32 {
    let i = (x + if x < 0.0 { -0.5 } else { 0.5 }) as i32;
    let f = (x - i as f32) * LN_2;
    let p = 1.0 + f * (1.0 + f * (0.5 + f * (1.0 / 6.0 + f * (1.0 / 24.0 + f * (1.0 / 120.0 + f * (1.0 / 720.0))))));
    p * f32::from_bits(((i + 127) as u32) << 23)
}
