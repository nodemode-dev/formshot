use crate::exec::rows;
use crate::params::{normal_weight, Params, KERNEL3};
use crate::prepare::{luma, Planes};

/// Final guided pass: puts back detail the filter removed but the noise cannot explain. For each surface pixel the
/// residual r = input - filtered (both demodulated) is averaged over the 3 x 3 same-class neighbours with binomial
/// weights times the normal weight, m = sum(k r) / sum(k), and its noise is s^2 = sum(k^2) max(var) / sum(k)^2 with
/// the largest input variance in the window, so pixels whose few samples happened to agree (variance 0) cannot make a
/// cluster look significant. With z = |luma(m)| / (s + eps), g = smoothstep(z_lo, z_hi, z) of the excess and the output is
/// filtered + g m.
pub(crate) fn residual(p: &Planes, input: &[[f32; 3]], var: &[f32], filtered: &mut [[f32; 4]], params: &Params, parallel: bool) {
    if params.refine_hi <= params.refine_lo {
        return;
    }
    let (w, h) = (p.w, p.h);
    let src: Vec<[f32; 4]> = filtered.to_vec();
    rows(filtered, w, parallel, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            if !p.surface[i] {
                continue;
            }
            let (mut m0, mut m1, mut m2, mut sk, mut vmax, mut ws) = (0.0f32, 0.0f32, 0.0f32, 0.0f32, 0.0f32, 0.0f32);
            for (ky, hy) in KERNEL3.iter().enumerate() {
                let yy = y as isize + ky as isize - 1;
                if yy < 0 || yy >= h as isize {
                    continue;
                }
                for (kx, hx) in KERNEL3.iter().enumerate() {
                    let xx = x as isize + kx as isize - 1;
                    if xx < 0 || xx >= w as isize {
                        continue;
                    }
                    let j = yy as usize * w + xx as usize;
                    if !p.surface[j] {
                        continue;
                    }
                    let wn = match &p.normal {
                        Some(nm) => normal_weight(nm[i], nm[j]),
                        None => 1.0,
                    };
                    let k = hx * hy * wn;
                    if k <= 0.0 {
                        continue;
                    }
                    m0 += k * (input[j][0] - src[j][0]);
                    m1 += k * (input[j][1] - src[j][1]);
                    m2 += k * (input[j][2] - src[j][2]);
                    sk += k * k;
                    vmax = vmax.max(var[j]);
                    ws += k;
                }
            }
            if ws <= 0.0 {
                continue;
            }
            let m = [m0 / ws, m1 / ws, m2 / ws];
            let s = (sk * vmax / (ws * ws)).max(0.0).sqrt();
            let z = luma(m).abs() / (s + 1.0e-6);
            let t = ((z - params.refine_lo) / (params.refine_hi - params.refine_lo)).clamp(0.0, 1.0);
            let g = t * t * (3.0 - 2.0 * t);
            if g > 0.0 {
                let c = src[i];
                *o = [(c[0] + g * m[0]).max(0.0), (c[1] + g * m[1]).max(0.0), (c[2] + g * m[2]).max(0.0), c[3]];
            }
        }
    });
}
