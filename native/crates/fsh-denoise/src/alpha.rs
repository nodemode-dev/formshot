use crate::exec::rows;
use crate::params::{EPS_LUM, KERNEL3};
use crate::prepare::clean;
use crate::{DenoiseOptions, Quality};

/// Coverage-only filter: 3 x 3 a-trous levels whose taps are weighted by how close their coverage is, relative to the
/// local standard deviation. Pixels at exactly 0 or 1 keep their value; the rest blend with the raw value by strength.
pub(crate) fn filter(alpha: &[f32], width: u32, height: u32, options: &DenoiseOptions, parallel: bool) -> Vec<f32> {
    let (w, h) = (width as usize, height as usize);
    let n = w * h;
    let mut raw: Vec<f32> = alpha.iter().take(n).copied().collect();
    raw.resize(n, 0.0);
    let s = if options.strength.is_finite() { options.strength.clamp(0.0, 1.0) } else { 0.0 };
    if n == 0 || s <= 0.0 {
        return raw;
    }
    let levels = match options.quality {
        Quality::Fast => 2,
        Quality::Balanced | Quality::High => 3,
    };
    let mut cur: Vec<f32> = raw.iter().map(|a| clean(*a).min(1.0)).collect();
    let mut var = vec![0.0f32; n];
    {
        let src = &cur;
        rows(&mut var, w, parallel, |y, row| {
            for (x, o) in row.iter_mut().enumerate() {
                let (mut m1, mut m2, mut ws) = (0.0f32, 0.0f32, 0.0f32);
                for dy in -1isize..=1 {
                    let yy = y as isize + dy;
                    if yy < 0 || yy >= h as isize {
                        continue;
                    }
                    for dx in -1isize..=1 {
                        let xx = x as isize + dx;
                        if xx < 0 || xx >= w as isize {
                            continue;
                        }
                        let v = src[yy as usize * w + xx as usize];
                        m1 += v;
                        m2 += v * v;
                        ws += 1.0;
                    }
                }
                let (m1, m2) = (m1 / ws, m2 / ws);
                *o = (m2 - m1 * m1).max(0.0);
            }
        });
    }
    for level in 0..levels {
        let step = 1isize << level;
        let src = &cur;
        let sv = &var;
        let mut next = vec![0.0f32; n];
        rows(&mut next, w, parallel, |y, row| {
            for (x, o) in row.iter_mut().enumerate() {
                let i = y * w + x;
                let ai = src[i];
                let inv = 1.0 / (4.0 * sv[i].sqrt() + EPS_LUM);
                let (mut sum, mut ws) = (0.0f32, 0.0f32);
                for (ky, hy) in KERNEL3.iter().enumerate() {
                    let yy = y as isize + (ky as isize - 1) * step;
                    if yy < 0 || yy >= h as isize {
                        continue;
                    }
                    for (kx, hx) in KERNEL3.iter().enumerate() {
                        let xx = x as isize + (kx as isize - 1) * step;
                        if xx < 0 || xx >= w as isize {
                            continue;
                        }
                        let aj = src[yy as usize * w + xx as usize];
                        let k = hx * hy * (-(aj - ai).abs() * inv).exp();
                        sum += k * aj;
                        ws += k;
                    }
                }
                *o = if ws > 0.0 { sum / ws } else { ai };
            }
        });
        cur = next;
    }
    raw.iter()
        .zip(&cur)
        .map(|(r, f)| {
            if *r == 0.0 || *r == 1.0 {
                return *r;
            }
            let c = clean(*r).min(1.0);
            let o = c * (1.0 - s) + f * s;
            if o.is_finite() {
                o.clamp(0.0, 1.0)
            } else {
                c
            }
        })
        .collect()
}
