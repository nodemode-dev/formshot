use crate::exec::rows;
use crate::params::{Params, ALBEDO_FLOOR};
use crate::prepare::{clean, luma, Planes};

#[inline]
pub(crate) fn normal_weight(a: [f32; 3], b: [f32; 3], squarings: u32) -> f32 {
    let mut d = (a[0] * b[0] + a[1] * b[1] + a[2] * b[2]).max(0.0);
    for _ in 0..squarings {
        d *= d;
    }
    d
}

/// Variance of each surface pixel's demodulated luminance. From the film when it gives one (divided by the
/// squared luminance of the albedo divisor); otherwise estimated from the pixel's neighbourhood: the second minus the
/// squared first moment of luminance over a (2r + 1)^2 window of same-class pixels, each weighted by its normal weight.
pub(crate) fn initial(light: &[[f32; 3]], film: Option<&[f32]>, p: &Planes, params: &Params, parallel: bool) -> Vec<f32> {
    let (w, h) = (p.w, p.h);
    let n = w * h;
    let mut out = vec![0.0f32; n];
    if let Some(v) = film.filter(|v| v.len() >= n) {
        rows(&mut out, w, parallel, |y, row| {
            for (x, o) in row.iter_mut().enumerate() {
                let i = y * w + x;
                if p.surface[i] {
                    let d = luma(p.demod[i]).max(ALBEDO_FLOOR);
                    *o = clean(v[i]) / (d * d);
                }
            }
        });
        return out;
    }
    let lum: Vec<f32> = light.iter().map(|c| luma(*c)).collect();
    let r = params.var_radius as isize;
    rows(&mut out, w, parallel, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            if !p.surface[i] {
                continue;
            }
            let (mut m1, mut m2, mut ws) = (0.0f32, 0.0f32, 0.0f32);
            for dy in -r..=r {
                let yy = y as isize + dy;
                if yy < 0 || yy >= h as isize {
                    continue;
                }
                for dx in -r..=r {
                    let xx = x as isize + dx;
                    if xx < 0 || xx >= w as isize {
                        continue;
                    }
                    let j = yy as usize * w + xx as usize;
                    if !p.surface[j] {
                        continue;
                    }
                    let k = match &p.normal {
                        Some(nm) => normal_weight(nm[i], nm[j], params.normal_squarings),
                        None => 1.0,
                    };
                    let l = lum[j];
                    m1 += k * l;
                    m2 += k * l * l;
                    ws += k;
                }
            }
            if ws > 0.0 {
                let (m1, m2) = (m1 / ws, m2 / ws);
                *o = (m2 - m1 * m1).max(0.0);
            }
        }
    });
    out
}

/// 3 x 3 binomial blur of the variance over same-class neighbours; it steers the luminance weight of one level.
pub(crate) fn blur(var: &[f32], p: &Planes, parallel: bool) -> Vec<f32> {
    const K: [f32; 3] = [0.25, 0.5, 0.25];
    let (w, h) = (p.w, p.h);
    let mut out = vec![0.0f32; w * h];
    rows(&mut out, w, parallel, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            if !p.surface[i] {
                continue;
            }
            let (mut s, mut ws) = (0.0f32, 0.0f32);
            for (ky, hy) in K.iter().enumerate() {
                let yy = y as isize + ky as isize - 1;
                if yy < 0 || yy >= h as isize {
                    continue;
                }
                for (kx, hx) in K.iter().enumerate() {
                    let xx = x as isize + kx as isize - 1;
                    if xx < 0 || xx >= w as isize {
                        continue;
                    }
                    let j = yy as usize * w + xx as usize;
                    if p.surface[j] {
                        let k = hx * hy;
                        s += k * var[j];
                        ws += k;
                    }
                }
            }
            *o = s / ws;
        }
    });
    out
}
