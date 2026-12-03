use crate::exec::rows;
use crate::params::{exp_neg, normal_weight, Params, EPS_DEPTH, EPS_LUM, MAX_EXPONENT};
use crate::prepare::{luma, Planes};

/// One a-trous level over the working buffer (demodulated rgb in 0..3, variance in 3). Level `level` spaces the taps
/// 2^level pixels apart. A surface pixel becomes the weighted mean of its same-class taps, the variance the sum of
/// squared weights times variance over the squared weight sum; background pixels are copied.
pub(crate) fn level(p: &Planes, src: &[[f32; 4]], gvar: &[f32], level: u32, params: &Params, parallel: bool) -> Vec<[f32; 4]> {
    match (p.albedo.is_some(), p.normal.is_some(), p.depth.is_some()) {
        (false, false, false) => level_with::<false, false, false>(p, src, gvar, level, params, parallel),
        (false, false, true) => level_with::<false, false, true>(p, src, gvar, level, params, parallel),
        (false, true, false) => level_with::<false, true, false>(p, src, gvar, level, params, parallel),
        (false, true, true) => level_with::<false, true, true>(p, src, gvar, level, params, parallel),
        (true, false, false) => level_with::<true, false, false>(p, src, gvar, level, params, parallel),
        (true, false, true) => level_with::<true, false, true>(p, src, gvar, level, params, parallel),
        (true, true, false) => level_with::<true, true, false>(p, src, gvar, level, params, parallel),
        (true, true, true) => level_with::<true, true, true>(p, src, gvar, level, params, parallel),
    }
}

struct Tap {
    dx: isize,
    dy: isize,
    k: f32,
    ax: usize,
    ay: usize,
}

fn level_with<const A: bool, const N: bool, const Z: bool>(
    p: &Planes,
    src: &[[f32; 4]],
    gvar: &[f32],
    level: u32,
    params: &Params,
    parallel: bool,
) -> Vec<[f32; 4]> {
    let (w, h) = (p.w, p.h);
    let empty3: &[[f32; 3]] = &[];
    let empty1: &[f32] = &[];
    let alb = p.albedo.as_deref().unwrap_or(empty3);
    let nrm = p.normal.as_deref().unwrap_or(empty3);
    let dep = p.depth.as_deref().unwrap_or(empty1);
    let g: Vec<[f32; 8]> = (0..w * h)
        .map(|i| {
            let q = src[i];
            let a = if A { alb[i] } else { [0.0; 3] };
            let nn = if N { nrm[i] } else { [0.0; 3] };
            let z = if Z { dep[i] } else { 0.0 };
            let s = if p.surface[i] { luma([q[0], q[1], q[2]]) } else { f32::INFINITY };
            [s, a[0], a[1], a[2], nn[0], nn[1], nn[2], z]
        })
        .collect();
    let kernel = params.kernel();
    let half = (kernel.len() / 2) as isize;
    let step = 1isize << level;
    let inv_sa = 1.0 / params.sigma_a;
    let reach = half * step;
    let mut taps = Vec::with_capacity(kernel.len() * kernel.len());
    for (ky, hy) in kernel.iter().enumerate() {
        for (kx, hx) in kernel.iter().enumerate() {
            let (ox, oy) = (kx as isize - half, ky as isize - half);
            taps.push(Tap { dx: ox * step, dy: oy * step, k: hx * hy, ax: ox.unsigned_abs(), ay: oy.unsigned_abs() });
        }
    }
    let mut out = src.to_vec();
    rows(&mut out, w, parallel, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            if !p.surface[i] {
                continue;
            }
            let gi = g[i];
            let inv_sl = 1.0 / (params.sigma_l * gvar[i].max(0.0).sqrt() + EPS_LUM);
            let mut inv_z = [[0.0f32; 3]; 3];
            if Z {
                let [gx, gy] = p.grad[i];
                for (ax, col) in inv_z.iter_mut().enumerate() {
                    for (ay, v) in col.iter_mut().enumerate() {
                        let plane = gx * (ax as isize * step) as f32 + gy * (ay as isize * step) as f32;
                        *v = 1.0 / (params.sigma_z * plane + EPS_DEPTH * gi[7] + 1.0e-6);
                    }
                }
            }
            let (mut s0, mut s1, mut s2, mut sv, mut ws) = (0.0f32, 0.0f32, 0.0f32, 0.0f32, 0.0f32);
            let inside = x as isize >= reach && y as isize >= reach && x as isize + reach < w as isize && y as isize + reach < h as isize;
            for t in &taps {
                let (xx, yy) = (x as isize + t.dx, y as isize + t.dy);
                if !inside && (xx < 0 || yy < 0 || xx >= w as isize || yy >= h as isize) {
                    continue;
                }
                let j = yy as usize * w + xx as usize;
                let gj = g[j];
                let mut e = (gj[0] - gi[0]).abs() * inv_sl;
                if A {
                    e += ((gi[1] - gj[1]).abs() + (gi[2] - gj[2]).abs() + (gi[3] - gj[3]).abs()) * inv_sa;
                }
                if Z {
                    e += (gj[7] - gi[7]).abs() * inv_z[t.ax][t.ay];
                }
                if e.is_nan() || e >= MAX_EXPONENT {
                    continue;
                }
                let wn = if N { normal_weight([gi[4], gi[5], gi[6]], [gj[4], gj[5], gj[6]]) } else { 1.0 };
                let k = t.k * wn * exp_neg(e);
                if k <= 0.0 {
                    continue;
                }
                let q = src[j];
                s0 += k * q[0];
                s1 += k * q[1];
                s2 += k * q[2];
                sv += k * k * q[3];
                ws += k;
            }
            if ws > 0.0 {
                *o = [s0 / ws, s1 / ws, s2 / ws, sv / (ws * ws)];
            }
        }
    });
    out
}
