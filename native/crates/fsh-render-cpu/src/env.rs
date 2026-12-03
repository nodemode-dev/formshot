use fsh_core::math::{dir_from_equirect_uv, equirect_uv_from_dir, PI};
use fsh_core::{Rgb, Vec2, Vec3};
use rayon::prelude::*;

use fsh_scene::lighting::RenderPin;

use crate::env_extras::paint_pins;
use crate::error::{RenderError, Result};
use crate::spec::{invert_cdf, EnvTable};

/// An equirectangular radiance image (ACEScg, scene-linear, row 0 at the zenith, u = 0.5 toward -Z).
#[derive(Clone, Debug, PartialEq)]
pub struct EnvImage {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Row-major pixels.
    pub pixels: Vec<Rgb>,
}

impl EnvImage {
    /// Checks the size against the pixel count and rejects non-finite values by zeroing them.
    pub fn new(width: u32, height: u32, mut pixels: Vec<Rgb>) -> Result<Self> {
        if width == 0 || height == 0 || pixels.len() != width as usize * height as usize {
            return Err(RenderError::InvalidEnvironmentImage { width, height, pixels: pixels.len() });
        }
        for p in pixels.iter_mut() {
            if !p.is_finite() {
                *p = Rgb::BLACK;
            }
            *p = p.non_negative();
        }
        Ok(Self { width, height, pixels })
    }
}

/// One environment light sample.
#[derive(Clone, Copy, Debug)]
pub(crate) struct EnvSample {
    pub wi: Vec3,
    pub radiance: Rgb,
    pub pdf: f32,
}

/// Lat-long environment with a luminance times sin(theta) sampling table; pdfs are exact for the piecewise-constant density.
pub(crate) struct EnvMap {
    w: usize,
    h: usize,
    pixels: Vec<Rgb>,
    func: Vec<f32>,
    cond: Vec<f32>,
    marg: Vec<f32>,
    total: f32,
    scale: f32,
    cos_r: f32,
    sin_r: f32,
    irradiance: f32,
    painted: bool,
}

impl EnvMap {
    pub(crate) fn from_fn<F>(w: usize, h: usize, scale: f32, rotation: f32, parallel: bool, f: F) -> Self
    where
        F: Fn(Vec3) -> Rgb + Sync,
    {
        let mut pixels = vec![Rgb::BLACK; w * h];
        let row_fn = |(j, row): (usize, &mut [Rgb])| {
            for (i, p) in row.iter_mut().enumerate() {
                let uv = Vec2::new((i as f32 + 0.5) / w as f32, (j as f32 + 0.5) / h as f32);
                let v = f(dir_from_equirect_uv(uv));
                *p = if v.is_finite() { v.non_negative() } else { Rgb::BLACK };
            }
        };
        if parallel {
            pixels.par_chunks_mut(w).enumerate().for_each(row_fn);
        } else {
            pixels.chunks_mut(w).enumerate().for_each(row_fn);
        }
        Self::from_pixels(w, h, pixels, scale, rotation)
    }

    pub(crate) fn from_image(img: &EnvImage, scale: f32, rotation: f32) -> Self {
        Self::from_pixels(img.width as usize, img.height as usize, img.pixels.clone(), scale, rotation)
    }

    fn from_pixels(w: usize, h: usize, pixels: Vec<Rgb>, scale: f32, rotation: f32) -> Self {
        let scale = if scale.is_finite() { scale.max(0.0) } else { 0.0 };
        let mut func = vec![0.0f32; w * h];
        let mut cond = vec![0.0f32; (w + 1) * h];
        let mut marg = vec![0.0f32; h + 1];
        let mut irr = 0.0f64;
        for j in 0..h {
            let theta = (j as f32 + 0.5) / h as f32 * PI;
            let st = theta.sin();
            let solid = (2.0 * PI / w as f32) * (PI / h as f32) * st;
            let c = &mut cond[j * (w + 1)..(j + 1) * (w + 1)];
            c[0] = 0.0;
            for i in 0..w {
                let l = pixels[j * w + i].luminance().max(0.0);
                let v = l * st;
                func[j * w + i] = v;
                c[i + 1] = c[i] + v / w as f32;
                irr += (l * solid) as f64;
            }
            marg[j + 1] = marg[j] + c[w] / h as f32;
        }
        let total = marg[h];
        let (sin_r, cos_r) = if rotation.is_finite() { rotation.sin_cos() } else { (0.0, 1.0) };
        Self { w, h, pixels, func, cond, marg, total, scale, cos_r, sin_r, irradiance: (irr * 0.25) as f32 * scale, painted: false }
    }

    /// Rebuilds the sampling table with the pins painted in (`paint_pins`); no change without pins.
    pub(crate) fn paint(&mut self, pins: &[RenderPin]) {
        if pins.is_empty() {
            return;
        }
        let t = paint_pins(self.w, self.h, &self.pixels, self.scale, self.cos_r, self.sin_r, pins);
        self.func = t.func;
        self.cond = t.cond;
        self.marg = t.marg;
        self.total = t.total;
        self.irradiance = t.irradiance;
        self.painted = true;
    }

    pub(crate) fn export(&self) -> EnvTable {
        EnvTable {
            width: self.w as u32,
            height: self.h as u32,
            pixels: self.pixels.iter().map(|p| [p.r, p.g, p.b]).collect(),
            func: self.func.clone(),
            conditional: self.cond.clone(),
            marginal: self.marg.clone(),
            total: self.total,
            scale: self.scale,
            rotation_cos: self.cos_r,
            rotation_sin: self.sin_r,
            power: self.irradiance,
        }
    }

    fn to_local(&self, d: Vec3) -> Vec3 {
        Vec3::new(self.cos_r * d.x - self.sin_r * d.z, d.y, self.sin_r * d.x + self.cos_r * d.z)
    }

    fn to_world(&self, d: Vec3) -> Vec3 {
        Vec3::new(self.cos_r * d.x + self.sin_r * d.z, d.y, -self.sin_r * d.x + self.cos_r * d.z)
    }

    /// Rough irradiance scale (pi times mean radiance), used to weigh the environment against lamps.
    pub(crate) fn power(&self) -> f32 {
        self.irradiance
    }

    pub(crate) fn is_black(&self) -> bool {
        self.total.is_nan() || self.total <= 0.0 || (self.scale <= 0.0 && !self.painted)
    }

    /// Bilinear radiance toward world direction `d`.
    pub(crate) fn eval(&self, d: Vec3) -> Rgb {
        if self.scale <= 0.0 {
            return Rgb::BLACK;
        }
        let uv = equirect_uv_from_dir(self.to_local(d));
        let x = uv.x * self.w as f32 - 0.5;
        let y = (uv.y * self.h as f32 - 0.5).clamp(0.0, (self.h - 1) as f32);
        let xf = x.floor();
        let yf = y.floor();
        let fx = x - xf;
        let fy = y - yf;
        let w = self.w as i64;
        let i0 = (xf as i64).rem_euclid(w) as usize;
        let i1 = (i0 + 1) % self.w;
        let j0 = (yf as usize).min(self.h - 1);
        let j1 = (j0 + 1).min(self.h - 1);
        let p = |i: usize, j: usize| self.pixels[j * self.w + i];
        let a = p(i0, j0) * (1.0 - fx) + p(i1, j0) * fx;
        let b = p(i0, j1) * (1.0 - fx) + p(i1, j1) * fx;
        (a * (1.0 - fy) + b * fy) * self.scale
    }

    /// Solid-angle pdf of `sample` producing world direction `d`.
    pub(crate) fn pdf(&self, d: Vec3) -> f32 {
        if self.is_black() {
            return 0.0;
        }
        let l = self.to_local(d);
        let uv = equirect_uv_from_dir(l);
        let st = (1.0 - l.y * l.y).max(0.0).sqrt();
        if st <= 1.0e-6 {
            return 0.0;
        }
        let i = ((uv.x * self.w as f32) as usize).min(self.w - 1);
        let j = ((uv.y * self.h as f32) as usize).min(self.h - 1);
        self.func[j * self.w + i] / self.total / (2.0 * PI * PI * st)
    }

    /// Importance-samples a direction from `u`.
    pub(crate) fn sample(&self, u: Vec2) -> Option<EnvSample> {
        let (wi, pdf) = self.sample_direction(u)?;
        Some(EnvSample { wi, radiance: self.eval(wi), pdf })
    }

    /// Importance-samples a direction from `u` without looking up its radiance: (world direction, pdf).
    pub(crate) fn sample_direction(&self, u: Vec2) -> Option<(Vec3, f32)> {
        if self.is_black() {
            return None;
        }
        let (j, dv) = invert_cdf(&self.marg, u.y * self.total);
        let row = &self.cond[j * (self.w + 1)..(j + 1) * (self.w + 1)];
        let (i, du) = invert_cdf(row, u.x * row[self.w]);
        let uv = Vec2::new((i as f32 + du) / self.w as f32, (j as f32 + dv) / self.h as f32);
        let local = dir_from_equirect_uv(uv);
        let st = (1.0 - local.y * local.y).max(0.0).sqrt();
        let f = self.func[j * self.w + i];
        if st <= 1.0e-6 || f.is_nan() || f <= 0.0 {
            return None;
        }
        let pdf = f / self.total / (2.0 * PI * PI * st);
        Some((self.to_world(local).normalize(), pdf))
    }
}
