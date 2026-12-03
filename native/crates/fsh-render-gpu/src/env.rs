use fsh_core::math::{dir_from_equirect_uv, PI};
use fsh_core::{Rgb, Vec2, Vec3};
use fsh_render_cpu::{paint_pins, EnvImage, STUDIO_PATH};
use fsh_scene::lighting::RenderPin;
use fsh_scene::{EnvironmentSource, RenderSnapshot};

use crate::lights::LampSpec;
use crate::sky::{studio_radiance, SkyModel};

const ENV_W: usize = 1024;
const ENV_H: usize = 512;

/// The environment's pixels and sampling tables, built exactly as the CPU engine builds its map.
#[derive(Clone, Debug, PartialEq)]
pub struct EnvTables {
    /// Width.
    pub w: usize,
    /// Height.
    pub h: usize,
    /// Row-major radiance, row 0 at the zenith.
    pub pixels: Vec<Rgb>,
    /// Luminance times sin(theta) per pixel.
    pub func: Vec<f32>,
    /// Per row, `w + 1` conditional CDF values (unnormalised, starting at 0).
    pub cond: Vec<f32>,
    /// `h + 1` marginal CDF values.
    pub marg: Vec<f32>,
    /// `marg[h]`.
    pub total: f32,
    /// Brightness.
    pub scale: f32,
    /// Cosine of the rotation.
    pub cos_r: f32,
    /// Sine of the rotation.
    pub sin_r: f32,
    /// Rough irradiance, used to weigh the environment against lamps.
    pub irradiance: f32,
    /// The sampling table has pins painted in (`func` is then absolute luminance).
    pub painted: bool,
}

impl EnvTables {
    fn from_fn<F: Fn(Vec3) -> Rgb>(w: usize, h: usize, scale: f32, rotation: f32, f: F) -> Self {
        let mut pixels = vec![Rgb::BLACK; w * h];
        for (j, row) in pixels.chunks_mut(w).enumerate() {
            for (i, p) in row.iter_mut().enumerate() {
                let uv = Vec2::new((i as f32 + 0.5) / w as f32, (j as f32 + 0.5) / h as f32);
                let v = f(dir_from_equirect_uv(uv));
                *p = if v.is_finite() { v.non_negative() } else { Rgb::BLACK };
            }
        }
        Self::from_pixels(w, h, pixels, scale, rotation)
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

    /// Rebuilds the sampling table with the pins painted in, through the CPU engine's own `paint_pins`.
    pub fn paint(&mut self, pins: &[RenderPin]) {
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

    /// True when the environment gives no light (the CPU's `is_black`).
    pub fn is_black(&self) -> bool {
        self.total.is_nan() || self.total <= 0.0 || (self.scale <= 0.0 && !self.painted)
    }

    /// Floats this map occupies in the tables buffer.
    pub fn float_len(&self) -> usize {
        self.pixels.len() * 3 + self.func.len() + self.cond.len() + self.marg.len()
    }

    /// Appends pixels (r, g, b per pixel), func, cond and marg; returns their offsets in floats.
    pub fn append(&self, out: &mut Vec<f32>) -> [u32; 4] {
        let pixels = out.len() as u32;
        for p in &self.pixels {
            out.extend_from_slice(&[p.r, p.g, p.b]);
        }
        let func = out.len() as u32;
        out.extend_from_slice(&self.func);
        let cond = out.len() as u32;
        out.extend_from_slice(&self.cond);
        let marg = out.len() as u32;
        out.extend_from_slice(&self.marg);
        [pixels, func, cond, marg]
    }
}

fn rotate_to_world(d: Vec3, rotation: f32) -> Vec3 {
    let (s, c) = if rotation.is_finite() { rotation.sin_cos() } else { (0.0, 1.0) };
    Vec3::new(c * d.x + s * d.z, d.y, -s * d.x + c * d.z)
}

/// The environment map and the procedural sun lamp, as fsh-render-cpu's `build_environment` makes them.
pub fn build_environment(snap: &RenderSnapshot, image: Option<&EnvImage>) -> (EnvTables, Option<LampSpec>) {
    let e = &snap.environment;
    let scale = e.brightness;
    let rot = e.rotation;
    let (mut env, sun) = match &e.source {
        EnvironmentSource::Sky { sky } => {
            let model = SkyModel::new(sky);
            let env = EnvTables::from_fn(ENV_W, ENV_H, scale, rot, |d| model.radiance(d));
            let (dir, irr) = model.sun(sky);
            let irr = irr * scale.max(0.0);
            let sun = (irr.luminance() > 0.0 && sky.sun_size > 0.0 && irr.is_finite())
                .then(|| LampSpec::sky_sun(rotate_to_world(dir, rot), sky.sun_size, irr, model.limb_darkened()));
            (env, sun)
        }
        EnvironmentSource::Hdri { path } => match image {
            Some(img) if path != STUDIO_PATH => {
                (EnvTables::from_pixels(img.width as usize, img.height as usize, img.pixels.clone(), scale, rot), None)
            }
            _ => (EnvTables::from_fn(ENV_W, ENV_H, scale, rot, studio_radiance), None),
        },
        EnvironmentSource::Studio => (EnvTables::from_fn(ENV_W, ENV_H, scale, rot, studio_radiance), None),
        EnvironmentSource::Uniform { colour } => {
            let c = *colour;
            let (w, h) = if snap.lighting.pins.is_empty() { (64, 32) } else { (ENV_W, ENV_H) };
            (EnvTables::from_fn(w, h, scale, rot, move |_| c), None)
        }
    };
    env.paint(&snap.lighting.pins);
    (env, sun)
}
