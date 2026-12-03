use super::grade::MID_GREY;
use fsh_core::color::ACESCG_LUMINANCE;
use fsh_scene::ImageStyle;

/// Runs `f(row, pixels)` on each row of `data`, on rayon's pool natively and in order on WebAssembly.
pub(crate) fn rows_mut<T: Send>(data: &mut [T], width: usize, f: impl Fn(usize, &mut [T]) + Sync + Send) {
    if width == 0 {
        return;
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        use rayon::prelude::*;
        data.par_chunks_mut(width).enumerate().for_each(|(y, row)| f(y, row));
    }
    #[cfg(target_arch = "wasm32")]
    {
        data.chunks_mut(width).enumerate().for_each(|(y, row)| f(y, row));
    }
}

pub(crate) trait Px: Copy + Send + Sync {
    const ZERO: Self;
    fn mad(self, v: Self, w: f32) -> Self;
}

impl Px for f32 {
    const ZERO: Self = 0.0;
    #[inline]
    fn mad(self, v: Self, w: f32) -> Self {
        self + v * w
    }
}

impl Px for [f32; 3] {
    const ZERO: Self = [0.0; 3];
    #[inline]
    fn mad(self, v: Self, w: f32) -> Self {
        [self[0] + v[0] * w, self[1] + v[1] * w, self[2] + v[2] * w]
    }
}

fn kernel(sigma: f32) -> Vec<f32> {
    let r = (3.0 * sigma).ceil().max(1.0) as i32;
    let mut k: Vec<f32> = (-r..=r).map(|i| (-((i * i) as f32) / (2.0 * sigma * sigma)).exp()).collect();
    let s: f32 = k.iter().sum();
    k.iter_mut().for_each(|v| *v /= s);
    k
}

fn blur_direct<T: Px>(src: &[T], w: usize, h: usize, sigma: f32) -> Vec<T> {
    if sigma <= 0.0 || w == 0 || h == 0 {
        return src.to_vec();
    }
    let k = kernel(sigma);
    let r = (k.len() / 2) as isize;
    let mut tmp = vec![T::ZERO; w * h];
    let ru = r as usize;
    rows_mut(&mut tmp, w, |y, row| {
        let line = &src[y * w..(y + 1) * w];
        for (x, out) in row.iter_mut().enumerate() {
            let mut acc = T::ZERO;
            if x >= ru && x + ru < w {
                for (v, wt) in line[x - ru..=x + ru].iter().zip(&k) {
                    acc = acc.mad(*v, *wt);
                }
            } else {
                for (i, wt) in k.iter().enumerate() {
                    let sx = (x as isize + i as isize - r).clamp(0, w as isize - 1) as usize;
                    acc = acc.mad(line[sx], *wt);
                }
            }
            *out = acc;
        }
    });
    let mut out = vec![T::ZERO; w * h];
    rows_mut(&mut out, w, |y, row| {
        for (i, wt) in k.iter().enumerate() {
            let sy = (y as isize + i as isize - r).clamp(0, h as isize - 1) as usize;
            let line = &tmp[sy * w..(sy + 1) * w];
            for (o, v) in row.iter_mut().zip(line) {
                *o = o.mad(*v, *wt);
            }
        }
    });
    out
}

fn half<T: Px>(src: &[T], w: usize, h: usize) -> (Vec<T>, usize, usize) {
    let (hw, hh) = (w.div_ceil(2), h.div_ceil(2));
    let mut out = vec![T::ZERO; hw * hh];
    rows_mut(&mut out, hw, |y, row| {
        let (y0, y1) = (2 * y, (2 * y + 1).min(h - 1));
        for (x, o) in row.iter_mut().enumerate() {
            let (x0, x1) = (2 * x, (2 * x + 1).min(w - 1));
            *o = T::ZERO.mad(src[y0 * w + x0], 0.25).mad(src[y0 * w + x1], 0.25).mad(src[y1 * w + x0], 0.25).mad(src[y1 * w + x1], 0.25);
        }
    });
    (out, hw, hh)
}

/// Gaussian blur of standard deviation `sigma` pixels with clamped edges. From 4 pixels the image is halved
/// L = floor(log2(sigma / 2)) times (2x2 box, which adds a variance of (4^L - 1) / 12 square pixels), blurred there
/// with the remaining deviation (2 to 4 pixels of that level) and enlarged bilinearly, so the cost stays near
/// constant for any size.
pub(crate) fn gaussian<T: Px>(src: &[T], w: usize, h: usize, sigma: f32) -> Vec<T> {
    if sigma < 4.0 || w < 16 || h < 16 {
        return blur_direct(src, w, h, sigma);
    }
    let mut levels = (sigma / 2.0).log2().floor().max(0.0) as u32;
    while levels > 0 && (w >> levels < 4 || h >> levels < 4) {
        levels -= 1;
    }
    let scale = (1u32 << levels) as f32;
    let var_down = ((4f32).powi(levels as i32) - 1.0) / 12.0;
    let rest = (sigma * sigma - var_down).max(0.0).sqrt() / scale;
    let (mut cur, mut cw, mut ch) = (src.to_vec(), w, h);
    for _ in 0..levels {
        let (n, nw, nh) = half(&cur, cw, ch);
        cur = n;
        cw = nw;
        ch = nh;
    }
    let small = blur_direct(&cur, cw, ch, rest);
    if levels == 0 {
        return small;
    }
    enlarge(&small, cw, ch, w, h, scale)
}

fn taps(n: usize, small: usize, scale: f32) -> Vec<(usize, usize, f32)> {
    (0..n)
        .map(|i| {
            let p = ((i as f32 + 0.5) / scale - 0.5).clamp(0.0, (small - 1) as f32);
            let i0 = p as usize;
            (i0, (i0 + 1).min(small - 1), p - i0 as f32)
        })
        .collect()
}

/// Bilinear enlargement by `scale` (pixel centres at +0.5, edges clamped), as two separable passes per output row.
fn enlarge<T: Px>(small: &[T], cw: usize, ch: usize, w: usize, h: usize, scale: f32) -> Vec<T> {
    let (xs, ys) = (taps(w, cw, scale), taps(h, ch, scale));
    let mut out = vec![T::ZERO; w * h];
    rows_mut(&mut out, w, |y, row| {
        let (y0, y1, ty) = ys[y];
        let line: Vec<T> = (0..cw).map(|i| T::ZERO.mad(small[y0 * cw + i], 1.0 - ty).mad(small[y1 * cw + i], ty)).collect();
        for (o, &(x0, x1, tx)) in row.iter_mut().zip(&xs) {
            *o = T::ZERO.mad(line[x0], 1.0 - tx).mad(line[x1], tx);
        }
    });
    out
}

#[inline]
fn lum(c: [f32; 3]) -> f32 {
    ACESCG_LUMINANCE[0] * c[0] + ACESCG_LUMINANCE[1] * c[1] + ACESCG_LUMINANCE[2] * c[2]
}

/// Lateral chromatic aberration: red magnified by (1 + k) and blue by (1 - k) about the image centre.
pub fn chromatic_aberration(img: &mut [[f32; 3]], w: usize, h: usize, k: f32) {
    if k == 0.0 || w == 0 || h == 0 {
        return;
    }
    let red: Vec<f32> = img.iter().map(|c| c[0]).collect();
    let blue: Vec<f32> = img.iter().map(|c| c[2]).collect();
    let (cx, cy) = (w as f32 / 2.0, h as f32 / 2.0);
    let axis = |n: usize, c: f32, s: f32| -> Vec<(usize, usize, f32)> {
        (0..n)
            .map(|i| {
                let p = (c + (i as f32 + 0.5 - c) * s - 0.5).clamp(0.0, (n - 1) as f32);
                let i0 = p as usize;
                (i0, (i0 + 1).min(n - 1), p - i0 as f32)
            })
            .collect()
    };
    let (sr, sb) = (1.0 / (1.0 + k), 1.0 / (1.0 - k));
    let (rx, ry, bx, by) = (axis(w, cx, sr), axis(h, cy, sr), axis(w, cx, sb), axis(h, cy, sb));
    let bilinear = |src: &[f32], (x0, x1, tx): (usize, usize, f32), (y0, y1, ty): (usize, usize, f32)| {
        let a = src[y0 * w + x0] + (src[y0 * w + x1] - src[y0 * w + x0]) * tx;
        let b = src[y1 * w + x0] + (src[y1 * w + x1] - src[y1 * w + x0]) * tx;
        a + (b - a) * ty
    };
    rows_mut(img, w, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            o[0] = bilinear(&red, rx[x], ry[y]);
            o[2] = bilinear(&blue, bx[x], by[y]);
        }
    });
}

/// Vignette gain at a pixel: cos^4 falloff (1 + (r k)^2)^-2, `r` 1 in the corners on an ellipse between the frame's
/// aspect (roundness 0) and a circle (roundness 1); `k` puts the corner gain at 1 - amount.
pub fn vignette_gain(amount: f32, roundness: f32, w: usize, h: usize) -> impl Fn(f32, f32) -> f32 {
    let (hw, hh) = (w as f32 / 2.0, h as f32 / 2.0);
    let rad = (hw * hw + hh * hh).sqrt();
    let ax = hw * std::f32::consts::SQRT_2 * (1.0 - roundness) + rad * roundness;
    let ay = hh * std::f32::consts::SQRT_2 * (1.0 - roundness) + rad * roundness;
    let corner = ((hw / ax).powi(2) + (hh / ay).powi(2)).sqrt().max(1.0e-6);
    let k = ((1.0 - amount.clamp(0.0, 0.95)).powf(-0.5) - 1.0).max(0.0).sqrt();
    move |dx: f32, dy: f32| {
        let r = ((dx / ax).powi(2) + (dy / ay).powi(2)).sqrt() / corner;
        let t = 1.0 + (r * k) * (r * k);
        1.0 / (t * t)
    }
}

/// Multiplies by the vignette gain.
pub fn vignette(img: &mut [[f32; 3]], w: usize, h: usize, amount: f32, roundness: f32) {
    if amount == 0.0 {
        return;
    }
    let g = vignette_gain(amount, roundness, w, h);
    let (cx, cy) = (w as f32 / 2.0, h as f32 / 2.0);
    rows_mut(img, w, |y, row| {
        let dy = y as f32 + 0.5 - cy;
        for (x, o) in row.iter_mut().enumerate() {
            let f = g(x as f32 + 0.5 - cx, dy);
            *o = o.map(|v| v * f);
        }
    });
}

/// Share of a colour above the bloom threshold `t` (luminance) with a quadratic soft knee of half-width `knee`.
#[inline]
pub fn bloom_weight(y: f32, t: f32, knee: f32) -> f32 {
    if y <= 0.0 {
        return 0.0;
    }
    let hard = y - t;
    let soft = if knee > 0.0 {
        let s = (y - t + knee).clamp(0.0, 2.0 * knee);
        s * s / (4.0 * knee)
    } else {
        0.0
    };
    (soft.max(hard) / y).clamp(0.0, 1.0)
}

/// Bloom: the light above the threshold, `amount` of it spread by a Gaussian (out = c + amount (k G * b - b)), with
/// k per channel the sum of b over the sum of G * b, so the image's total light is kept exactly (clamped edges would
/// otherwise gain or lose some near the borders).
pub fn bloom(img: &mut [[f32; 3]], w: usize, h: usize, style: &ImageStyle) {
    if style.bloom <= 0.0 || w == 0 || h == 0 {
        return;
    }
    let t = MID_GREY * style.bloom_threshold.exp2();
    let knee = t * style.bloom_knee;
    let mut bright = vec![[0.0f32; 3]; w * h];
    rows_mut(&mut bright, w, |y, row| {
        for (o, c) in row.iter_mut().zip(&img[y * w..(y + 1) * w]) {
            let k = bloom_weight(lum(*c), t, knee);
            *o = c.map(|v| v * k);
        }
    });
    let sigma = style.bloom_size * w.min(h) as f32;
    let glow = gaussian(&bright, w, h, sigma);
    let sum = |v: &[[f32; 3]]| v.iter().fold([0.0f64; 3], |s, c| [s[0] + c[0] as f64, s[1] + c[1] as f64, s[2] + c[2] as f64]);
    let (sb, sg) = (sum(&bright), sum(&glow));
    let keep: [f32; 3] = std::array::from_fn(|c| if sg[c] > 0.0 { (sb[c] / sg[c]) as f32 } else { 0.0 });
    let a = style.bloom;
    rows_mut(img, w, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            for c in 0..3 {
                o[c] += a * (glow[i][c] * keep[c] - bright[i][c]);
            }
        }
    });
}

/// Unsharp mask on log luminance: c times 2^(amount (log2 Y - G * log2 Y)), the gain held to 1/4..4.
pub fn sharpen(img: &mut [[f32; 3]], w: usize, h: usize, amount: f32, radius: f32) {
    if amount <= 0.0 || w == 0 || h == 0 {
        return;
    }
    let mut l = vec![0.0f32; w * h];
    rows_mut(&mut l, w, |y, row| {
        for (o, c) in row.iter_mut().zip(&img[y * w..(y + 1) * w]) {
            *o = super::fastmath::log2_normal(lum(*c).max(1.0e-6));
        }
    });
    let b = gaussian(&l, w, h, radius);
    rows_mut(img, w, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            let g = super::fastmath::exp2_in_range((amount * (l[i] - b[i])).clamp(-2.0, 2.0));
            *o = o.map(|v| v * g);
        }
    });
}

/// Every spatial effect in order: chromatic aberration, vignette, bloom, sharpening.
pub fn apply_effects(img: &mut [[f32; 3]], w: usize, h: usize, style: &ImageStyle) {
    chromatic_aberration(img, w, h, style.chromatic_aberration);
    vignette(img, w, h, style.vignette, style.vignette_roundness);
    bloom(img, w, h, style);
    sharpen(img, w, h, style.sharpen, style.sharpen_radius);
}
