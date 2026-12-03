use std::sync::OnceLock;

/// 8-bit code of an encoding: `code(x) == round(clamp(encode(x) * 255))` exactly as develop writes it, found by a
/// search over 255 thresholds instead of a power function. Exact because the encoding is monotone: each threshold is
/// the smallest f32 in 0..1 (bisected on the bit pattern) whose rounded code reaches its value.
pub struct Quantizer {
    t: [f32; 256],
}

#[inline]
fn quant(v: f32) -> u8 {
    (v * 255.0 + 0.5).clamp(0.0, 255.0) as u8
}

impl Quantizer {
    /// Builds the thresholds of `encode` (monotone non-decreasing on 0..1).
    pub fn new(encode: impl Fn(f32) -> f32) -> Self {
        let mut t = [f32::INFINITY; 256];
        t[0] = f32::NEG_INFINITY;
        let one = 1.0f32.to_bits();
        for (k, slot) in t.iter_mut().enumerate().skip(1) {
            if quant(encode(1.0)) < k as u8 {
                continue;
            }
            let (mut lo, mut hi) = (0u32, one);
            if quant(encode(0.0)) >= k as u8 {
                *slot = 0.0;
                continue;
            }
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
        Self { t }
    }

    /// Code of `x`, clamped to 0..1 first; NaN gives 0.
    #[inline]
    pub fn code(&self, x: f32) -> u8 {
        if x.is_nan() {
            return 0;
        }
        let x = x.clamp(0.0, 1.0);
        let mut k = 0usize;
        for step in [128, 64, 32, 16, 8, 4, 2, 1] {
            if self.t[k + step] <= x {
                k += step;
            }
        }
        k as u8
    }
}

/// The quantizer of the sRGB encoding (`fsh_core::srgb_encode`).
pub fn srgb_quantizer() -> &'static Quantizer {
    static Q: OnceLock<Quantizer> = OnceLock::new();
    Q.get_or_init(|| Quantizer::new(fsh_core::srgb_encode))
}
