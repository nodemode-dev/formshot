use crate::exec::rows;
use crate::params::{Params, EPS_DEPTH, EPS_LUM};
use crate::prepare::{luma, Planes};
use crate::variance::normal_weight;

/// One a-trous level over the working buffer (demodulated rgb in 0..3, variance in 3). Level `level` spaces the taps
/// 2^level pixels apart. A surface pixel becomes the weighted mean of its same-class taps, the variance the sum of
/// squared weights times variance over the squared weight sum; background pixels are copied.
pub(crate) fn level(p: &Planes, src: &[[f32; 4]], gvar: &[f32], level: u32, params: &Params, parallel: bool) -> Vec<[f32; 4]> {
    let (w, h) = (p.w, p.h);
    let kernel = params.kernel();
    let half = (kernel.len() / 2) as isize;
    let step = 1isize << level;
    let inv_sa = 1.0 / params.sigma_a;
    let mut out = src.to_vec();
    rows(&mut out, w, parallel, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            if !p.surface[i] {
                continue;
            }
            let c = src[i];
            let li = luma([c[0], c[1], c[2]]);
            let inv_sl = 1.0 / (params.sigma_l * gvar[i].max(0.0).sqrt() + EPS_LUM);
            let (mut s0, mut s1, mut s2, mut sv, mut ws) = (0.0f32, 0.0f32, 0.0f32, 0.0f32, 0.0f32);
            for (ky, hy) in kernel.iter().enumerate() {
                let dy = (ky as isize - half) * step;
                let yy = y as isize + dy;
                if yy < 0 || yy >= h as isize {
                    continue;
                }
                for (kx, hx) in kernel.iter().enumerate() {
                    let dx = (kx as isize - half) * step;
                    let xx = x as isize + dx;
                    if xx < 0 || xx >= w as isize {
                        continue;
                    }
                    let j = yy as usize * w + xx as usize;
                    if !p.surface[j] {
                        continue;
                    }
                    let q = src[j];
                    let mut e = (luma([q[0], q[1], q[2]]) - li).abs() * inv_sl;
                    if let Some(a) = &p.albedo {
                        let (ai, aj) = (a[i], a[j]);
                        e += ((ai[0] - aj[0]).abs() + (ai[1] - aj[1]).abs() + (ai[2] - aj[2]).abs()) * inv_sa;
                    }
                    if let Some(d) = &p.depth {
                        let dist = (dx.abs() + dy.abs()) as f32;
                        e += (d[j] - d[i]).abs() / (params.sigma_z * p.grad[i] * dist + EPS_DEPTH * d[i] + 1.0e-6);
                    }
                    let wn = match &p.normal {
                        Some(nm) => normal_weight(nm[i], nm[j], params.normal_squarings),
                        None => 1.0,
                    };
                    let k = hx * hy * wn * (-e).exp();
                    if k.is_nan() || k <= 0.0 {
                        continue;
                    }
                    s0 += k * q[0];
                    s1 += k * q[1];
                    s2 += k * q[2];
                    sv += k * k * q[3];
                    ws += k;
                }
            }
            if ws > 0.0 {
                *o = [s0 / ws, s1 / ws, s2 / ws, sv / (ws * ws)];
            }
        }
    });
    out
}
