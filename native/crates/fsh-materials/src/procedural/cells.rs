use super::common::{aa, footprint, hash, lerp, mode, num, pcg3d, position, seed_of, splat, unit, V4};
use std::f32::consts::TAU;

const FAR: f32 = 1.0e30;

const MEAN: [[[f32; 3]; 3]; 2] = [
    [[0.4801, 0.7027, 0.2227], [0.7498, 1.0003, 0.2498], [0.3749, 0.6250, 0.2501]],
    [[0.5205, 0.7171, 0.1963], [0.7659, 1.0520, 0.2866], [0.4205, 0.5793, 0.1585]],
];

pub(super) struct Nearest {
    pub f1: f32,
    pub f2: f32,
    pub cell: [i32; 3],
    pub point: [f32; 3],
    pub hash: [u32; 3],
}

fn distance(d: [f32; 3], metric: u32) -> f32 {
    let (x, y, z) = (d[0].abs(), d[1].abs(), d[2].abs());
    match metric {
        1 => x + y + z,
        2 => x.max(y).max(z),
        _ => (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt(),
    }
}

pub(super) fn nearest(p: [f32; 3], seed: u32, randomness: f32, metric: u32) -> Nearest {
    let fl = [p[0].floor(), p[1].floor(), p[2].floor()];
    let i = [fl[0] as i32, fl[1] as i32, fl[2] as i32];
    let f = [p[0] - fl[0], p[1] - fl[1], p[2] - fl[2]];
    let mut best = Nearest { f1: FAR, f2: FAR, cell: i, point: [0.5; 3], hash: [0; 3] };
    for dz in -1i32..=1 {
        for dy in -1i32..=1 {
            for dx in -1i32..=1 {
                let c = [i[0].wrapping_add(dx), i[1].wrapping_add(dy), i[2].wrapping_add(dz)];
                let h = hash(c, seed);
                let pt = [
                    dx as f32 + 0.5 + randomness * (unit(h[0]) - 0.5),
                    dy as f32 + 0.5 + randomness * (unit(h[1]) - 0.5),
                    dz as f32 + 0.5 + randomness * (unit(h[2]) - 0.5),
                ];
                let d = distance([pt[0] - f[0], pt[1] - f[1], pt[2] - f[2]], metric);
                if d < best.f1 {
                    best.f2 = best.f1;
                    best.f1 = d;
                    best.cell = c;
                    best.point = pt;
                    best.hash = h;
                } else if d < best.f2 {
                    best.f2 = d;
                }
            }
        }
    }
    best.point = [fl[0] + best.point[0], fl[1] + best.point[1], fl[2] + best.point[2]];
    best
}

pub(super) fn flakes(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let density = num(at(2)[0]).clamp(0.0, 1.0);
    let spread = num(at(3)[0]).clamp(0.0, 1.0);
    let seed = seed_of(at(4)[0]);
    let t = aa(footprint(v) * scale.abs());
    let n = nearest(position(v, scale), seed, 1.0, 0);
    let h = pcg3d(n.hash);
    let on = unit(h[0]) < density;
    let mask = lerp(density, if on { 1.0 } else { 0.0 }, t);
    let tilt = if on {
        let cos_t = 1.0 - unit(h[1]) * spread;
        let sin_t = (1.0 - cos_t * cos_t).max(0.0).sqrt();
        let phi = TAU * unit(h[2]);
        [sin_t * phi.cos(), sin_t * phi.sin(), cos_t]
    } else {
        [0.0, 0.0, 1.0]
    };
    let m = [tilt[0] * t, tilt[1] * t, lerp(1.0, tilt[2], t)];
    let len = (m[0] * m[0] + m[1] * m[1] + m[2] * m[2]).sqrt();
    let m = if len > 0.0 { [m[0] / len, m[1] / len, m[2] / len] } else { [0.0, 0.0, 1.0] };
    match output {
        1 => splat(mask),
        2 => [0.5 + 0.5 * m[0], 0.5 + 0.5 * m[1], 0.5 + 0.5 * m[2], 1.0],
        _ => [m[0], m[1], m[2], 0.0],
    }
}

pub(super) fn voronoi(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let randomness = num(at(2)[0]).clamp(0.0, 1.0);
    let settings = at(3);
    let seed = seed_of(settings[0]);
    let metric = mode(settings[1], 2);
    let feature = mode(settings[2], 2);
    let t = aa(footprint(v) * scale.abs());
    let n = nearest(position(v, scale), seed, randomness, metric);
    match output {
        1 => {
            let h = pcg3d(n.hash);
            [lerp(0.5, unit(h[0]), t), lerp(0.5, unit(h[1]), t), lerp(0.5, unit(h[2]), t), 1.0]
        }
        2 => {
            if scale == 0.0 {
                return v;
            }
            let w = [n.point[0] / scale, n.point[1] / scale, n.point[2] / scale];
            [lerp(v[0], w[0], t), lerp(v[1], w[1], t), lerp(v[2], w[2], t), v[3]]
        }
        _ => {
            let d = match feature {
                1 => n.f2,
                2 => n.f2 - n.f1,
                _ => n.f1,
            };
            let mean = lerp(MEAN[0][metric as usize][feature as usize], MEAN[1][metric as usize][feature as usize], randomness);
            splat(lerp(mean, d, t))
        }
    }
}
