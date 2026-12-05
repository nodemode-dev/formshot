//! The viewer's light: the document's environment and lamps as seen from the product, prefiltered for GGX
//! reflections, projected on nine spherical harmonics for diffuse light, and the display transform as a 3D table.

use fsh_core::Rgb;
use fsh_render_cpu::spec::{lamp_flags, EnvTable, LampKind, LampRecord};
use fsh_scene::ImageStyle;
use std::f32::consts::PI;

pub(super) const SPEC_W: usize = 256;
pub(super) const SPEC_H: usize = 128;
pub(super) const LEVELS: usize = 7;
pub(super) const BACK_W: usize = 1024;
pub(super) const BACK_H: usize = 512;
pub(super) const LUT_SIZE: usize = 48;
pub(super) const LUT_LOW: f32 = -12.0;
pub(super) const LUT_HIGH: f32 = 10.0;
const BASE_W: usize = 512;
const BASE_H: usize = 256;
const SAMPLES: u32 = 96;
pub(super) const MAX_EMITTERS: usize = 48;

pub(super) type V3 = [f32; 3];

pub(super) fn add(a: V3, b: V3) -> V3 {
    [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
}

pub(super) fn sub(a: V3, b: V3) -> V3 {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

pub(super) fn mul(a: V3, k: f32) -> V3 {
    [a[0] * k, a[1] * k, a[2] * k]
}

pub(super) fn dot(a: V3, b: V3) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

pub(super) fn cross(a: V3, b: V3) -> V3 {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

pub(super) fn norm(a: V3) -> V3 {
    let l = dot(a, a).sqrt();
    if l > 0.0 {
        mul(a, 1.0 / l)
    } else {
        [0.0, 1.0, 0.0]
    }
}

pub(super) fn lum(c: V3) -> f32 {
    0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
}

pub(super) fn srgb_of(acescg: [f32; 3]) -> V3 {
    Rgb::new(acescg[0], acescg[1], acescg[2]).to_linear_srgb()
}

pub(super) fn dir_of(u: f32, v: f32) -> V3 {
    let phi = (u - 0.5) * 2.0 * PI;
    let theta = v * PI;
    let s = theta.sin();
    [s * phi.sin(), theta.cos(), -s * phi.cos()]
}

pub(super) fn uv_of(d: V3) -> (f32, f32) {
    let u = 0.5 + d[0].atan2(-d[2]) / (2.0 * PI);
    (u - u.floor(), d[1].clamp(-1.0, 1.0).acos() / PI)
}

/// A float picture in equirectangular layout, linear sRGB, world orientation.
#[derive(Clone)]
pub(super) struct Map {
    pub w: usize,
    pub h: usize,
    pub px: Vec<V3>,
}

impl Map {
    fn new(w: usize, h: usize) -> Self {
        Self { w, h, px: vec![[0.0; 3]; w * h] }
    }

    fn texel_solid_angle(&self, j: usize) -> f32 {
        let theta = (j as f32 + 0.5) / self.h as f32 * PI;
        (2.0 * PI / self.w as f32) * (PI / self.h as f32) * theta.sin().max(1.0e-4)
    }

    fn bilinear(&self, u: f32, v: f32) -> V3 {
        let x = u * self.w as f32 - 0.5;
        let y = (v * self.h as f32 - 0.5).clamp(0.0, (self.h - 1) as f32);
        let (xf, yf) = (x.floor(), y.floor());
        let (fx, fy) = (x - xf, y - yf);
        let i0 = (xf as i64).rem_euclid(self.w as i64) as usize;
        let i1 = (i0 + 1) % self.w;
        let j0 = (yf as usize).min(self.h - 1);
        let j1 = (j0 + 1).min(self.h - 1);
        let p = |i: usize, j: usize| self.px[j * self.w + i];
        let top = add(mul(p(i0, j0), 1.0 - fx), mul(p(i1, j0), fx));
        let bot = add(mul(p(i0, j1), 1.0 - fx), mul(p(i1, j1), fx));
        add(mul(top, 1.0 - fy), mul(bot, fy))
    }

    fn half(&self) -> Map {
        let (w, h) = ((self.w / 2).max(1), (self.h / 2).max(1));
        let mut out = Map::new(w, h);
        for j in 0..h {
            for i in 0..w {
                let mut s = [0.0; 3];
                for (di, dj) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
                    let (x, y) = ((2 * i + di).min(self.w - 1), (2 * j + dj).min(self.h - 1));
                    s = add(s, self.px[y * self.w + x]);
                }
                out.px[j * w + i] = mul(s, 0.25);
            }
        }
        out
    }

    fn resized(&self, w: usize, h: usize) -> Map {
        let mut out = Map::new(w, h);
        for j in 0..h {
            for i in 0..w {
                out.px[j * w + i] = self.bilinear((i as f32 + 0.5) / w as f32, (j as f32 + 0.5) / h as f32);
            }
        }
        out
    }

    fn splat(&mut self, d: V3, energy: V3) {
        let (u, v) = uv_of(d);
        let x = u * self.w as f32 - 0.5;
        let y = (v * self.h as f32 - 0.5).clamp(0.0, (self.h - 1) as f32);
        let (xf, yf) = (x.floor(), y.floor());
        let (fx, fy) = (x - xf, y - yf);
        let i0 = (xf as i64).rem_euclid(self.w as i64) as usize;
        let i1 = (i0 + 1) % self.w;
        let j0 = (yf as usize).min(self.h - 1);
        let j1 = (j0 + 1).min(self.h - 1);
        for (i, j, wgt) in [(i0, j0, (1.0 - fx) * (1.0 - fy)), (i1, j0, fx * (1.0 - fy)), (i0, j1, (1.0 - fx) * fy), (i1, j1, fx * fy)] {
            let k = wgt / self.texel_solid_angle(j);
            let p = &mut self.px[j * self.w + i];
            *p = add(*p, mul(energy, k));
        }
    }
}

/// The renderer's environment table as a lookup: world direction to linear sRGB radiance, brightness included.
pub(super) struct Env<'a> {
    t: &'a EnvTable,
}

impl<'a> Env<'a> {
    pub(super) fn new(t: &'a EnvTable) -> Self {
        Self { t }
    }

    pub(super) fn radiance(&self, d: V3) -> V3 {
        let t = self.t;
        let (w, h) = (t.width as usize, t.height as usize);
        if w == 0 || h == 0 || t.pixels.len() < w * h {
            return [0.0; 3];
        }
        let (c, s) = (t.rotation_cos, t.rotation_sin);
        let local = [c * d[0] - s * d[2], d[1], s * d[0] + c * d[2]];
        let (u, v) = uv_of(local);
        let x = u * w as f32 - 0.5;
        let y = (v * h as f32 - 0.5).clamp(0.0, (h - 1) as f32);
        let (xf, yf) = (x.floor(), y.floor());
        let (fx, fy) = (x - xf, y - yf);
        let i0 = (xf as i64).rem_euclid(w as i64) as usize;
        let i1 = (i0 + 1) % w;
        let j0 = (yf as usize).min(h - 1);
        let j1 = (j0 + 1).min(h - 1);
        let p = |i: usize, j: usize| t.pixels[j * w + i];
        let mut a = [0.0f32; 3];
        for k in 0..3 {
            let top = p(i0, j0)[k] * (1.0 - fx) + p(i1, j0)[k] * fx;
            let bot = p(i0, j1)[k] * (1.0 - fx) + p(i1, j1)[k] * fx;
            a[k] = (top * (1.0 - fy) + bot * fy) * t.scale;
        }
        srgb_of(a).map(|v| if v.is_finite() { v.max(0.0) } else { 0.0 })
    }

    fn width(&self) -> usize {
        self.t.width as usize
    }
}

/// The environment drawn into a `w` by `h` map, each texel the mean of a few lookups across it.
pub(super) fn env_map(env: &Env, w: usize, h: usize) -> Map {
    let ss = (env.width() / w).clamp(1, 4);
    let mut m = Map::new(w, h);
    for j in 0..h {
        for i in 0..w {
            let mut s = [0.0; 3];
            for a in 0..ss {
                for b in 0..ss {
                    let u = (i as f32 + (a as f32 + 0.5) / ss as f32) / w as f32;
                    let v = (j as f32 + (b as f32 + 0.5) / ss as f32) / h as f32;
                    s = add(s, env.radiance(dir_of(u, v)));
                }
            }
            m.px[j * w + i] = mul(s, 1.0 / (ss * ss) as f32);
        }
    }
    m
}

fn smoothstep(a: f32, b: f32, x: f32) -> f32 {
    if (b - a).abs() < 1.0e-6 {
        return if x >= b { 1.0 } else { 0.0 };
    }
    let t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

/// Points on a lamp's surface with the solid angle each covers from `from` (direction from `from` to the point).
pub(super) fn lamp_points(l: &LampRecord, from: V3, n: usize) -> Vec<(V3, f32, f32)> {
    let mut out = Vec::new();
    let two_sided = l.flags & lamp_flags::TWO_SIDED != 0;
    let mut push = |q: V3, area: f32, normal: Option<V3>| {
        let d = sub(q, from);
        let dist2 = dot(d, d).max(1.0e-8);
        let dir = mul(d, 1.0 / dist2.sqrt());
        let cos_l = match normal {
            Some(nrm) => {
                let c = -dot(nrm, dir);
                if two_sided {
                    c.abs()
                } else {
                    c.max(0.0)
                }
            }
            None => 1.0,
        };
        if cos_l > 0.0 {
            out.push((dir, area * cos_l / dist2, dist2.sqrt()));
        }
    };
    match l.kind {
        LampKind::Rect => {
            let a = l.params[0] / (n * n) as f32;
            for i in 0..n {
                for j in 0..n {
                    let s = (i as f32 + 0.5) / n as f32 - 0.5;
                    let t = (j as f32 + 0.5) / n as f32 - 0.5;
                    push(add(l.position, add(mul(l.u, s), mul(l.v, t))), a, Some(l.normal));
                }
            }
        }
        LampKind::Disc => {
            let a = l.params[0] / (n * n) as f32;
            for i in 0..n {
                for j in 0..n {
                    let r = ((i as f32 + 0.5) / n as f32).sqrt();
                    let phi = (j as f32 + 0.5) / n as f32 * 2.0 * PI;
                    push(add(l.position, add(mul(l.u, r * phi.cos()), mul(l.v, r * phi.sin()))), a, Some(l.normal));
                }
            }
        }
        LampKind::Sphere => {
            let r = l.params[0];
            push(l.position, PI * r * r, None);
        }
        _ => {}
    }
    out
}

/// What a lamp gives toward `from`: (direction to the light, linear sRGB irradiance at normal incidence, distance),
/// one entry per sample point.
pub(super) fn lamp_light(l: &LampRecord, from: V3, n: usize) -> Vec<(V3, V3, f32)> {
    let e = srgb_of(l.emission).map(|v| v.max(0.0));
    match l.kind {
        LampKind::Rect | LampKind::Disc | LampKind::Sphere => lamp_points(l, from, n).into_iter().map(|(d, sa, dist)| (d, mul(e, sa), dist)).collect(),
        LampKind::Point | LampKind::Spot => {
            let d = sub(l.position, from);
            let dist = dot(d, d).sqrt().max(1.0e-4);
            let dir = mul(d, 1.0 / dist);
            let mut k = 1.0 / (dist * dist);
            if l.kind == LampKind::Spot {
                k *= smoothstep(l.params[1], l.params[0], dot(l.normal, mul(dir, -1.0)));
            }
            vec![(dir, mul(e, k), dist)]
        }
        LampKind::Directional => vec![(norm(l.normal), e, f32::INFINITY)],
        LampKind::Sun => {
            let solid = 2.0 * PI * (1.0 - l.params[0].clamp(-1.0, 1.0));
            vec![(norm(l.normal), mul(e, solid), f32::INFINITY)]
        }
    }
}

fn add_lamps(m: &mut Map, lamps: &[LampRecord], centre: V3) {
    for l in lamps.iter().filter(|l| l.flags & lamp_flags::LIGHTS_SURFACES != 0) {
        let n = match l.kind {
            LampKind::Rect | LampKind::Disc => {
                let d = dot(sub(l.position, centre), sub(l.position, centre)).sqrt().max(1.0e-4);
                let size = dot(l.u, l.u).sqrt().max(dot(l.v, l.v).sqrt());
                let texel = PI / m.h as f32;
                ((size / d / texel) * 2.0).ceil().clamp(4.0, 96.0) as usize
            }
            _ => 1,
        };
        for (dir, e, _) in lamp_light(l, centre, n) {
            m.splat(dir, e);
        }
    }
}

fn basis(n: V3) -> (V3, V3) {
    let up = if n[1].abs() < 0.999 { [0.0, 1.0, 0.0] } else { [1.0, 0.0, 0.0] };
    let t = norm(cross(up, n));
    (t, cross(n, t))
}

fn hammersley(i: u32, n: u32) -> (f32, f32) {
    (i as f32 / n as f32, (i.reverse_bits() as f64 / 4_294_967_296.0) as f32)
}

fn pyramid_sample(levels: &[Map], u: f32, v: f32, lod: f32) -> V3 {
    let top = (levels.len() - 1) as f32;
    let l = lod.clamp(0.0, top);
    let a = l.floor() as usize;
    let b = (a + 1).min(levels.len() - 1);
    let f = l - a as f32;
    add(mul(levels[a].bilinear(u, v), 1.0 - f), mul(levels[b].bilinear(u, v), f))
}

fn prefilter(levels: &[Map], roughness: f32, w: usize, h: usize) -> Map {
    let alpha = (roughness * roughness).max(1.0e-4);
    let a2 = alpha * alpha;
    let omega_p = 4.0 * PI / (levels[0].w * levels[0].h) as f32;
    let mut out = Map::new(w, h);
    for j in 0..h {
        for i in 0..w {
            let n = dir_of((i as f32 + 0.5) / w as f32, (j as f32 + 0.5) / h as f32);
            let (t, b) = basis(n);
            let mut sum = [0.0; 3];
            let mut wsum = 0.0;
            for k in 0..SAMPLES {
                let (u1, u2) = hammersley(k, SAMPLES);
                let cos_h = ((1.0 - u2) / (1.0 + (a2 - 1.0) * u2)).max(0.0).sqrt();
                let sin_h = (1.0 - cos_h * cos_h).max(0.0).sqrt();
                let phi = 2.0 * PI * u1;
                let hv = add(add(mul(t, sin_h * phi.cos()), mul(b, sin_h * phi.sin())), mul(n, cos_h));
                let l = sub(mul(hv, 2.0 * cos_h), n);
                let ndl = dot(n, l);
                if ndl <= 0.0 {
                    continue;
                }
                let dd = cos_h * cos_h * (a2 - 1.0) + 1.0;
                let d = a2 / (PI * dd * dd);
                let pdf = (d * 0.25).max(1.0e-6);
                let omega_s = 1.0 / (SAMPLES as f32 * pdf);
                let lod = (0.5 * (omega_s / omega_p).log2() + 1.0).max(0.0);
                let (u, v) = uv_of(l);
                sum = add(sum, mul(pyramid_sample(levels, u, v, lod), ndl));
                wsum += ndl;
            }
            out.px[j * w + i] = if wsum > 0.0 { mul(sum, 1.0 / wsum) } else { [0.0; 3] };
        }
    }
    out
}

fn sh_basis(d: V3) -> [f32; 9] {
    let (x, y, z) = (d[0], d[1], d[2]);
    [
        0.282_095,
        0.488_603 * y,
        0.488_603 * z,
        0.488_603 * x,
        1.092_548 * x * y,
        1.092_548 * y * z,
        0.315_392 * (3.0 * z * z - 1.0),
        1.092_548 * x * z,
        0.546_274 * (x * x - y * y),
    ]
}

/// Nine coefficients whose sum against the basis at a normal gives irradiance over pi (cosine lobe applied).
fn spherical_harmonics(m: &Map) -> [V3; 9] {
    let mut c = [[0.0f32; 3]; 9];
    for j in 0..m.h {
        let sa = m.texel_solid_angle(j);
        for i in 0..m.w {
            let d = dir_of((i as f32 + 0.5) / m.w as f32, (j as f32 + 0.5) / m.h as f32);
            let y = sh_basis(d);
            let l = m.px[j * m.w + i];
            for k in 0..9 {
                c[k] = add(c[k], mul(l, y[k] * sa));
            }
        }
    }
    let band = [1.0, 2.0 / 3.0, 2.0 / 3.0, 2.0 / 3.0, 0.25, 0.25, 0.25, 0.25, 0.25];
    for k in 0..9 {
        c[k] = mul(c[k], band[k]);
    }
    c
}

/// Everything the viewer lights with.
pub(super) struct Lighting {
    /// `LEVELS` maps of `SPEC_W` by `SPEC_H`, roughness k / (LEVELS - 1).
    pub specular: Vec<Map>,
    pub sh: [V3; 9],
    pub background: Option<Map>,
}

pub(super) fn lighting(table: &EnvTable, lamps: &[LampRecord], centre: V3, background: bool) -> Lighting {
    let env = Env::new(table);
    let mut base = env_map(&env, BASE_W, BASE_H);
    let sh = spherical_harmonics(&base);
    add_lamps(&mut base, lamps, centre);
    let mut levels = vec![base];
    while levels.last().is_some_and(|m| m.w > 8) {
        let next = levels.last().map(Map::half).unwrap_or_else(|| Map::new(8, 4));
        levels.push(next);
    }
    let mut specular = Vec::with_capacity(LEVELS);
    for k in 0..LEVELS {
        let r = k as f32 / (LEVELS - 1) as f32;
        let m = match k {
            0 => levels[1].clone(),
            1 => prefilter(&levels, r, SPEC_W, SPEC_H),
            2 => prefilter(&levels, r, SPEC_W / 2, SPEC_H / 2).resized(SPEC_W, SPEC_H),
            _ => prefilter(&levels, r, SPEC_W / 4, SPEC_H / 4).resized(SPEC_W, SPEC_H),
        };
        specular.push(m);
    }
    let background = background.then(|| env_map(&env, BACK_W, BACK_H));
    Lighting { specular, sh, background }
}

/// The lamps as points for the viewer's diffuse light, at most `MAX_EMITTERS`, each `[x, y, z, kind]`,
/// `[nx, ny, nz, w]`, `[r, g, b, k]` in linear sRGB: kind 0 is a patch of an area lamp (radiance, area `k`, `w` 1
/// when two-sided), kind 1 a point (intensity; with a beam direction, `w` and `k` are the outer and inner cone
/// cosines), kind 2 a distant light (irradiance toward `x, y, z`).
pub(super) fn emitters(lamps: &[LampRecord]) -> Vec<[[f32; 4]; 3]> {
    let lit: Vec<&LampRecord> = lamps.iter().filter(|l| l.flags & lamp_flags::LIGHTS_SURFACES != 0).collect();
    let areas = lit.iter().filter(|l| matches!(l.kind, LampKind::Rect | LampKind::Disc)).count();
    let others = lit.len() - areas;
    let budget = MAX_EMITTERS.saturating_sub(others);
    let n = if areas == 0 { 1 } else { ((budget / areas) as f32).sqrt().floor().clamp(1.0, 3.0) as usize };
    let mut out = Vec::new();
    for l in lit {
        let e = srgb_of(l.emission).map(|v| v.max(0.0));
        let two = if l.flags & lamp_flags::TWO_SIDED != 0 { 1.0 } else { 0.0 };
        let p = l.position;
        match l.kind {
            LampKind::Rect | LampKind::Disc => {
                let a = l.params[0] / (n * n) as f32;
                for i in 0..n {
                    for j in 0..n {
                        let q = if l.kind == LampKind::Rect {
                            let (s, t) = ((i as f32 + 0.5) / n as f32 - 0.5, (j as f32 + 0.5) / n as f32 - 0.5);
                            add(p, add(mul(l.u, s), mul(l.v, t)))
                        } else {
                            let r = if n == 1 { 0.0 } else { ((i as f32 + 0.5) / n as f32).sqrt() };
                            let phi = (j as f32 + 0.5) / n as f32 * 2.0 * PI;
                            add(p, add(mul(l.u, r * phi.cos()), mul(l.v, r * phi.sin())))
                        };
                        out.push([[q[0], q[1], q[2], 0.0], [l.normal[0], l.normal[1], l.normal[2], two], [e[0], e[1], e[2], a]]);
                    }
                }
            }
            LampKind::Sphere => {
                let k = PI * l.params[0] * l.params[0];
                out.push([[p[0], p[1], p[2], 1.0], [0.0; 4], [e[0] * k, e[1] * k, e[2] * k, 0.0]]);
            }
            LampKind::Point => out.push([[p[0], p[1], p[2], 1.0], [0.0; 4], [e[0], e[1], e[2], 0.0]]),
            LampKind::Spot => out.push([[p[0], p[1], p[2], 1.0], [l.normal[0], l.normal[1], l.normal[2], l.params[1]], [e[0], e[1], e[2], l.params[0]]]),
            LampKind::Directional | LampKind::Sun => {
                let d = norm(l.normal);
                let k = if l.kind == LampKind::Sun { 2.0 * PI * (1.0 - l.params[0].clamp(-1.0, 1.0)) } else { 1.0 };
                out.push([[d[0], d[1], d[2], 2.0], [0.0; 4], [e[0] * k, e[1] * k, e[2] * k, 0.0]]);
            }
        }
    }
    out.truncate(MAX_EMITTERS);
    out
}

/// Shared exponent bytes (Ward's RGBE) of a map, row 0 at the zenith.
pub(super) fn rgbe(maps: &[&Map]) -> Vec<u8> {
    let mut out = Vec::with_capacity(maps.iter().map(|m| m.px.len() * 4).sum());
    for m in maps {
        for p in &m.px {
            let v = p[0].max(p[1]).max(p[2]);
            if !(v > 1.0e-32) || !v.is_finite() {
                out.extend_from_slice(&[0, 0, 0, 0]);
                continue;
            }
            let e = v.log2().floor() as i32 + 1;
            let scale = 256.0 / 2f32.powi(e);
            let q = |c: f32| (c.max(0.0) * scale).min(255.0) as u8;
            out.extend_from_slice(&[q(p[0]), q(p[1]), q(p[2]), (e + 128).clamp(0, 255) as u8]);
        }
    }
    out
}

/// The document's grade and display transform as a `LUT_SIZE` cube of 8-bit display codes, red fastest; input is
/// linear sRGB after exposure, placed by `(log2(c / 0.18) - LUT_LOW) / (LUT_HIGH - LUT_LOW)` on each axis.
pub(super) fn display_table(style: &ImageStyle) -> Vec<u8> {
    let mut s = style.clone();
    s.exposure = 0.0;
    s.bloom = 0.0;
    s.sharpen = 0.0;
    s.chromatic_aberration = 0.0;
    s.vignette = 0.0;
    let n = LUT_SIZE;
    let level = |i: usize| 0.18 * 2f32.powf(LUT_LOW + (LUT_HIGH - LUT_LOW) * i as f32 / (n - 1) as f32);
    let mut radiance = Vec::with_capacity(n * n * n);
    for b in 0..n {
        for g in 0..n {
            for r in 0..n {
                radiance.push(Rgb::from_linear_srgb([level(r), level(g), level(b)]));
            }
        }
    }
    let alpha = vec![1.0; radiance.len()];
    let img = fsh_render_cpu::develop(&radiance, &alpha, n as u32, (n * n) as u32, &s, false);
    img.rgba8.chunks_exact(4).flat_map(|p| [p[0], p[1], p[2]]).collect()
}
