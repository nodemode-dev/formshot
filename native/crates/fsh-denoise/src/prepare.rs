use crate::exec::rows;
use crate::params::{Params, ALBEDO_FLOOR, SURFACE_NORMAL};
use crate::DenoiseInput;

/// Luminance weights of ACEScg (AP1 primaries), FormShot's working space.
pub(crate) const LUMA: [f32; 3] = [0.272_228_72, 0.674_081_77, 0.053_689_52];

#[inline]
pub(crate) fn luma(c: [f32; 3]) -> f32 {
    LUMA[0] * c[0] + LUMA[1] * c[1] + LUMA[2] * c[2]
}

#[inline]
pub(crate) fn clean(v: f32) -> f32 {
    if v.is_finite() {
        v.max(0.0)
    } else {
        0.0
    }
}

#[inline]
fn clean3(c: [f32; 3]) -> [f32; 3] {
    [clean(c[0]), clean(c[1]), clean(c[2])]
}

/// Optional film statistics beyond the shared input: the variance of each pixel's mean luminance and the camera
/// distance of its first hit (0 where nothing was hit).
#[derive(Clone, Copy, Debug, Default)]
pub struct FilmStats<'a> {
    /// Variance of the mean luminance (sample variance over the sample count).
    pub variance: Option<&'a [f32]>,
    /// First-hit camera distance.
    pub depth: Option<&'a [f32]>,
}

/// The guide planes every filter step reads, after cleaning and the optional prefilter.
pub(crate) struct Planes {
    pub w: usize,
    pub h: usize,
    pub surface: Vec<bool>,
    pub albedo: Option<Vec<[f32; 3]>>,
    pub normal: Option<Vec<[f32; 3]>>,
    pub depth: Option<Vec<f32>>,
    pub grad: Vec<[f32; 2]>,
    pub demod: Vec<[f32; 3]>,
}

fn full<T>(s: Option<&[T]>, n: usize) -> Option<&[T]> {
    s.filter(|s| s.len() >= n).map(|s| &s[..n])
}

/// Builds the guide planes. A pixel is a surface when its normal is longer than 0.5 (with a normal guide), when its
/// albedo luminance is above 0 (albedo only), or always (no guides). Albedo is clamped to 0..1 and normals are made
/// unit length on surfaces and zero elsewhere; noisy guides get one 3 x 3 binomial pass over same-class neighbours.
pub(crate) fn planes(input: &DenoiseInput, film: &FilmStats, prefilter: bool, parallel: bool) -> Planes {
    let (w, h) = (input.width as usize, input.height as usize);
    let n = w * h;
    let albedo_in = full(input.albedo, n);
    let normal_in = full(input.normal, n);
    let depth_in = full(film.depth, n);
    let mut albedo: Option<Vec<[f32; 3]>> = albedo_in.map(|a| {
        a.iter()
            .map(|c| {
                let c = clean3(*c);
                [c[0].min(1.0), c[1].min(1.0), c[2].min(1.0)]
            })
            .collect()
    });
    let mut normal: Option<Vec<[f32; 3]>> = normal_in.map(|s| {
        s.iter()
            .map(|v| {
                let v = [if v[0].is_finite() { v[0] } else { 0.0 }, if v[1].is_finite() { v[1] } else { 0.0 }, if v[2].is_finite() { v[2] } else { 0.0 }];
                let len = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).sqrt();
                if len > SURFACE_NORMAL {
                    [v[0] / len, v[1] / len, v[2] / len]
                } else {
                    [0.0, 0.0, 0.0]
                }
            })
            .collect()
    });
    let surface: Vec<bool> = match (&normal, &albedo) {
        (Some(nm), _) => nm.iter().map(|v| v[0] != 0.0 || v[1] != 0.0 || v[2] != 0.0).collect(),
        (None, Some(a)) => a.iter().map(|c| luma(*c) > 0.0).collect(),
        (None, None) => vec![true; n],
    };
    if prefilter {
        if let Some(a) = &albedo {
            let mut out = a.clone();
            rows(&mut out, w, parallel, |y, row| {
                for (x, o) in row.iter_mut().enumerate() {
                    *o = smooth3(a, &surface, w, h, x, y);
                }
            });
            albedo = Some(out);
        }
        if let Some(nm) = &normal {
            let mut out = nm.clone();
            rows(&mut out, w, parallel, |y, row| {
                for (x, o) in row.iter_mut().enumerate() {
                    let v = smooth3(nm, &surface, w, h, x, y);
                    let len = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).sqrt();
                    *o = if surface[y * w + x] && len > 0.0 { [v[0] / len, v[1] / len, v[2] / len] } else { [0.0, 0.0, 0.0] };
                }
            });
            normal = Some(out);
        }
    }
    let depth: Option<Vec<f32>> = depth_in.map(|d| d.iter().map(|v| clean(*v)).collect());
    let mut grad = vec![[0.0f32; 2]; n];
    if let Some(d) = &depth {
        rows(&mut grad, w, parallel, |y, row| {
            for (x, g) in row.iter_mut().enumerate() {
                let i = y * w + x;
                if !surface[i] {
                    continue;
                }
                let side = |j: Option<usize>| j.filter(|j| surface[*j]).map(|j| (d[j] - d[i]).abs());
                let least = |a: Option<f32>, b: Option<f32>| match (a, b) {
                    (Some(a), Some(b)) => a.min(b),
                    (Some(a), None) | (None, Some(a)) => a,
                    (None, None) => 0.0,
                };
                let gx = least(side((x > 0).then(|| i - 1)), side((x + 1 < w).then_some(i + 1)));
                let gy = least(side((y > 0).then(|| i - w)), side((y + 1 < h).then_some(i + w)));
                *g = [gx, gy];
            }
        });
    }
    let demod: Vec<[f32; 3]> = match &albedo {
        Some(a) => a
            .iter()
            .zip(&surface)
            .map(|(c, s)| if *s { [c[0].max(ALBEDO_FLOOR), c[1].max(ALBEDO_FLOOR), c[2].max(ALBEDO_FLOOR)] } else { [1.0, 1.0, 1.0] })
            .collect(),
        None => vec![[1.0, 1.0, 1.0]; n],
    };
    Planes { w, h, surface, albedo, normal, depth, grad, demod }
}

/// 3 x 3 binomial mean over the same-class neighbours of (x, y).
fn smooth3(src: &[[f32; 3]], surface: &[bool], w: usize, h: usize, x: usize, y: usize) -> [f32; 3] {
    const K: [f32; 3] = [0.25, 0.5, 0.25];
    let i = y * w + x;
    let mut s = [0.0f32; 3];
    let mut ws = 0.0f32;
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
            if surface[j] != surface[i] {
                continue;
            }
            let k = hx * hy;
            s[0] += k * src[j][0];
            s[1] += k * src[j][1];
            s[2] += k * src[j][2];
            ws += k;
        }
    }
    [s[0] / ws, s[1] / ws, s[2] / ws]
}

/// Cleaned colour divided by the albedo divisor: the irradiance the filter smooths.
pub(crate) fn demodulate(colour: &[[f32; 3]], p: &Planes) -> Vec<[f32; 3]> {
    colour
        .iter()
        .zip(&p.demod)
        .map(|(c, d)| {
            let c = clean3(*c);
            [c[0] / d[0], c[1] / d[1], c[2] / d[2]]
        })
        .collect()
}

/// Scales a surface pixel down to `k` times the luminance of its brightest same-class 8-neighbour when it exceeds it.
pub(crate) fn clamp_fireflies(light: &mut [[f32; 3]], p: &Planes, params: &Params, parallel: bool) {
    if params.firefly <= 0.0 {
        return;
    }
    let (w, h) = (p.w, p.h);
    let src = light.to_vec();
    let k = params.firefly;
    rows(light, w, parallel, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            if !p.surface[i] {
                continue;
            }
            let mut m = -1.0f32;
            for dy in -1isize..=1 {
                let yy = y as isize + dy;
                if yy < 0 || yy >= h as isize {
                    continue;
                }
                for dx in -1isize..=1 {
                    let xx = x as isize + dx;
                    if (dx == 0 && dy == 0) || xx < 0 || xx >= w as isize {
                        continue;
                    }
                    let j = yy as usize * w + xx as usize;
                    if p.surface[j] {
                        m = m.max(luma(src[j]));
                    }
                }
            }
            if m < 0.0 {
                continue;
            }
            let l = luma(src[i]);
            let lim = k * m;
            if l > lim && l > 0.0 {
                let s = lim / l;
                *o = [src[i][0] * s, src[i][1] * s, src[i][2] * s];
            }
        }
    });
}
