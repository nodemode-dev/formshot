use fsh_core::Rgb;
use rayon::prelude::*;

use crate::film::PixelMean;

const KERNEL: [f32; 5] = [1.0 / 16.0, 1.0 / 4.0, 3.0 / 8.0, 1.0 / 4.0, 1.0 / 16.0];
const LEVELS: usize = 5;
const SIGMA_NORMAL: i32 = 64;
const SIGMA_LUM: f32 = 4.0;
const SIGMA_DEPTH: f32 = 1.0;
const ALBEDO_FLOOR: f32 = 0.03;

/// Edge-aware a-trous wavelet filter guided by albedo, normal and depth; returns a filtered copy blended by `strength`.
pub fn denoise(means: &[PixelMean], width: u32, height: u32, strength: f32) -> Vec<Rgb> {
    denoise_with(means, width, height, strength, true)
}

/// `denoise` on rayon rows when `parallel`, or on the calling thread alone; the result is the same.
pub fn denoise_with(means: &[PixelMean], width: u32, height: u32, strength: f32, parallel: bool) -> Vec<Rgb> {
    let (w, h) = (width as usize, height as usize);
    let n = w * h;
    let raw: Vec<Rgb> = means.iter().map(|m| m.radiance).collect();
    let strength = if strength.is_finite() { strength.clamp(0.0, 1.0) } else { 0.0 };
    if n == 0 || means.len() != n || strength <= 0.0 {
        return raw;
    }
    let hit: Vec<bool> = means.iter().map(|m| m.hit_fraction > 0.5).collect();
    let albedo: Vec<Rgb> = means.iter().map(|m| m.albedo.max(Rgb::splat(ALBEDO_FLOOR))).collect();
    let mut light: Vec<Rgb> = (0..n).map(|i| if hit[i] { raw[i] / albedo[i] } else { raw[i] }).collect();
    let mut var: Vec<f32> = (0..n)
        .map(|i| {
            let a = albedo[i].luminance().max(ALBEDO_FLOOR);
            if hit[i] {
                means[i].variance / (a * a)
            } else {
                means[i].variance
            }
        })
        .collect();
    let grad: Vec<f32> = (0..n)
        .map(|i| {
            if !hit[i] {
                return 0.0;
            }
            let (x, y) = (i % w, i / w);
            let d = means[i].depth;
            let mut g = 0.0f32;
            let mut probe = |j: usize| {
                if hit[j] {
                    g = g.max((means[j].depth - d).abs());
                }
            };
            if x > 0 {
                probe(i - 1);
            }
            if x + 1 < w {
                probe(i + 1);
            }
            if y > 0 {
                probe(i - w);
            }
            if y + 1 < h {
                probe(i + w);
            }
            g
        })
        .collect();
    let mut next_light = vec![Rgb::BLACK; n];
    let mut next_var = vec![0.0f32; n];
    for level in 0..LEVELS {
        let step = 1isize << level;
        let src_l = &light;
        let src_v = &var;
        let row_fn = |(y, (row_l, row_v)): (usize, (&mut [Rgb], &mut [f32]))| {
            for x in 0..w {
                let i = y * w + x;
                if !hit[i] {
                    row_l[x] = src_l[i];
                    row_v[x] = src_v[i];
                    continue;
                }
                let c = src_l[i];
                let lc = c.luminance();
                let nc = means[i].normal;
                let dc = means[i].depth;
                let sigma_l = SIGMA_LUM * src_v[i].max(0.0).sqrt() + 1.0e-4;
                let mut sum = Rgb::BLACK;
                let mut sum_v = 0.0f32;
                let mut wsum = 0.0f32;
                for (ky, hy) in KERNEL.iter().enumerate() {
                    let yy = y as isize + (ky as isize - 2) * step;
                    if yy < 0 || yy >= h as isize {
                        continue;
                    }
                    for (kx, hx) in KERNEL.iter().enumerate() {
                        let xx = x as isize + (kx as isize - 2) * step;
                        if xx < 0 || xx >= w as isize {
                            continue;
                        }
                        let j = yy as usize * w + xx as usize;
                        if !hit[j] {
                            continue;
                        }
                        let q = src_l[j];
                        let wn = nc.dot(means[j].normal).max(0.0).powi(SIGMA_NORMAL);
                        let dist = ((kx as f32 - 2.0).abs() + (ky as f32 - 2.0).abs()) * step as f32;
                        let wz = (-(means[j].depth - dc).abs() / (SIGMA_DEPTH * grad[i] * dist + 1.0e-3 * dc.max(1.0e-3))).exp();
                        let wl = (-(q.luminance() - lc).abs() / sigma_l).exp();
                        let wk = hx * hy * wn * wz * wl;
                        if wk.is_nan() || wk <= 0.0 || !wk.is_finite() {
                            continue;
                        }
                        sum += q * wk;
                        sum_v += wk * wk * src_v[j];
                        wsum += wk;
                    }
                }
                if wsum > 0.0 {
                    row_l[x] = sum / wsum;
                    row_v[x] = sum_v / (wsum * wsum);
                } else {
                    row_l[x] = c;
                    row_v[x] = src_v[i];
                }
            }
        };
        if parallel {
            next_light.par_chunks_mut(w).zip(next_var.par_chunks_mut(w)).enumerate().for_each(row_fn);
        } else {
            next_light.chunks_mut(w).zip(next_var.chunks_mut(w)).enumerate().for_each(row_fn);
        }
        core::mem::swap(&mut light, &mut next_light);
        core::mem::swap(&mut var, &mut next_var);
    }
    (0..n)
        .map(|i| {
            if !hit[i] {
                return raw[i];
            }
            let f = light[i] * albedo[i];
            let v = raw[i] * (1.0 - strength) + f * strength;
            if v.is_finite() {
                v
            } else {
                raw[i]
            }
        })
        .collect()
}
