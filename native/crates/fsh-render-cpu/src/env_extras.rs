use fsh_core::math::{dir_from_equirect_uv, equirect_uv_from_dir, PI};
use fsh_core::{Rgb, Vec2, Vec3};
use fsh_materials::{Filter, TextureImage, Wrap};
use fsh_scene::lighting::eval::pins_radiance;
use fsh_scene::lighting::RenderPin;

use crate::env::EnvSample;
use crate::integrator::Ctx;

/// Sub-samples per side used to measure a pin's mean weight over one table texel.
pub const PIN_PAINT_GRID: usize = 4;
/// Smallest share of a pin's luminance painted into a texel its outline may touch.
pub const PIN_PAINT_FLOOR: f32 = 1.0 / 16.0;

/// A sampling table with pins painted in: `func` is absolute luminance (brightness applied) times sin(theta).
#[derive(Clone, Debug, PartialEq)]
pub struct PaintedTable {
    /// Per texel, (luminance times brightness plus painted pin luminance) times sin(theta).
    pub func: Vec<f32>,
    /// Per row, `w + 1` conditional CDF values.
    pub cond: Vec<f32>,
    /// `h + 1` marginal CDF values.
    pub marg: Vec<f32>,
    /// `marg[h]`.
    pub total: f32,
    /// Rough irradiance of environment and pins, used to weigh the environment against lamps.
    pub irradiance: f32,
}

fn to_world(d: Vec3, cos_r: f32, sin_r: f32) -> Vec3 {
    Vec3::new(cos_r * d.x + sin_r * d.z, d.y, -sin_r * d.x + cos_r * d.z)
}

fn to_local(d: Vec3, cos_r: f32, sin_r: f32) -> Vec3 {
    Vec3::new(cos_r * d.x - sin_r * d.z, d.y, sin_r * d.x + cos_r * d.z)
}

/// Angle from a pin's direction that bounds its outline.
pub fn pin_reach(pin: &RenderPin) -> f32 {
    let quarter = 0.5 * PI - 1.0e-4;
    if pin.disc {
        return pin.half_width.clamp(0.0, PI);
    }
    if pin.half_width >= quarter || pin.half_height >= quarter {
        return 0.5 * PI;
    }
    let (a, b) = (pin.half_width.max(0.0).tan(), pin.half_height.max(0.0).tan());
    (a * a + b * b).sqrt().atan()
}

/// The environment sampling table of a `w` by `h` map (`pixels` before brightness `scale`, rotation as cosine and
/// sine) with every pin painted in conservatively: each texel whose centre lies within the pin's bounding cone
/// widened by half a texel diagonal gets the pin's luminance times its mean weight (the mean of its four corner
/// weights, shared with its neighbours, when all four are inside the outline; else over a 4 by 4 grid of the
/// texel), and at least `PIN_PAINT_FLOOR` of it. Radiance stays analytic, so any painting keeps the estimate
/// unbiased.
pub fn paint_pins(w: usize, h: usize, pixels: &[Rgb], scale: f32, cos_r: f32, sin_r: f32, pins: &[RenderPin]) -> PaintedTable {
    let mut extra = vec![0.0f32; w * h];
    let texel = 0.5 * ((PI / h as f32).powi(2) + (2.0 * PI / w as f32).powi(2)).sqrt();
    let g = PIN_PAINT_GRID;
    for pin in pins {
        let lum = pin.radiance.luminance();
        if !lum.is_finite() || lum <= 0.0 {
            continue;
        }
        let pl = to_local(pin.direction, cos_r, sin_r);
        let reach = (pin_reach(pin) + texel).min(PI);
        let cos_reach = reach.cos();
        let theta = pl.y.clamp(-1.0, 1.0).acos();
        let j0 = (((theta - reach) / PI * h as f32).floor().max(0.0) as usize).min(h - 1);
        let j1 = (((theta + reach) / PI * h as f32).ceil().max(0.0) as usize).min(h - 1);
        let corners = |j: usize| -> Vec<f32> {
            (0..=w).map(|i| pin.weight(to_world(dir_from_equirect_uv(Vec2::new(i as f32 / w as f32, j as f32 / h as f32)), cos_r, sin_r))).collect()
        };
        let mut top = corners(j0);
        for j in j0..=j1 {
            let bottom = corners(j + 1);
            for i in 0..w {
                let c = dir_from_equirect_uv(Vec2::new((i as f32 + 0.5) / w as f32, (j as f32 + 0.5) / h as f32));
                if c.dot(pl) < cos_reach {
                    continue;
                }
                let k = [top[i], top[i + 1], bottom[i], bottom[i + 1]];
                let mean = if k.iter().all(|&v| v > 0.0) {
                    (k[0] + k[1] + k[2] + k[3]) * 0.25
                } else {
                    let mut sum = 0.0f32;
                    for b in 0..g {
                        for a in 0..g {
                            let uv = Vec2::new(
                                (i as f32 + (a as f32 + 0.5) / g as f32) / w as f32,
                                (j as f32 + (b as f32 + 0.5) / g as f32) / h as f32,
                            );
                            sum += pin.weight(to_world(dir_from_equirect_uv(uv), cos_r, sin_r));
                        }
                    }
                    sum / (g * g) as f32
                };
                extra[j * w + i] += lum * mean.max(PIN_PAINT_FLOOR);
            }
            top = bottom;
        }
    }
    let mut func = vec![0.0f32; w * h];
    let mut cond = vec![0.0f32; (w + 1) * h];
    let mut marg = vec![0.0f32; h + 1];
    let mut irr = 0.0f64;
    for j in 0..h {
        let st = ((j as f32 + 0.5) / h as f32 * PI).sin();
        let solid = (2.0 * PI / w as f32) * (PI / h as f32) * st;
        let c = &mut cond[j * (w + 1)..(j + 1) * (w + 1)];
        c[0] = 0.0;
        for i in 0..w {
            let l = pixels[j * w + i].luminance().max(0.0) * scale + extra[j * w + i];
            let v = l * st;
            func[j * w + i] = v;
            c[i + 1] = c[i] + v / w as f32;
            irr += (l * solid) as f64;
        }
        marg[j + 1] = marg[j] + c[w] / h as f32;
    }
    let total = marg[h];
    PaintedTable { func, cond, marg, total, irradiance: (irr * 0.25) as f32 }
}

/// Bilinear radiance of an equirectangular picture toward world direction `d` turned by `cos_r`, `sin_r` the way the
/// environment turns (u = 0.5 toward -Z, row 0 at the zenith; repeat across, clamped at the poles; level 0,
/// converted to ACEScg), the environment map's own lookup arithmetic.
pub fn equirect_picture(img: &TextureImage, d: Vec3, cos_r: f32, sin_r: f32) -> Option<Rgb> {
    let lv = img.levels.first().filter(|l| l.is_valid())?;
    let (w, h) = (lv.width as usize, lv.height as usize);
    let uv = equirect_uv_from_dir(to_local(d, cos_r, sin_r));
    if !uv.x.is_finite() || !uv.y.is_finite() {
        return None;
    }
    let srgb = img.stores_srgb();
    let x = uv.x * w as f32 - 0.5;
    let y = (uv.y * h as f32 - 0.5).clamp(0.0, (h - 1) as f32);
    let (xf, yf) = (x.floor(), y.floor());
    let (fx, fy) = (x - xf, y - yf);
    let i0 = (xf as i64).rem_euclid(w as i64) as usize;
    let i1 = (i0 + 1) % w;
    let j0 = (yf as usize).min(h - 1);
    let j1 = (j0 + 1).min(h - 1);
    let (a, b, c, e) = (lv.texel(i0, j0, srgb), lv.texel(i1, j0, srgb), lv.texel(i0, j1, srgb), lv.texel(i1, j1, srgb));
    let v = [0, 1, 2, 3].map(|k| (a[k] * (1.0 - fx) + b[k] * fx) * (1.0 - fy) + (c[k] * (1.0 - fx) + e[k] * fx) * fy);
    let s = img.colour_space.to_shading(v);
    Some(Rgb::new(s[0], s[1], s[2]))
}

impl Ctx<'_> {
    /// True when misses need more than the plain environment lookup (pins or the dome).
    pub(crate) fn env_extras(&self) -> bool {
        self.lighting.dome.is_some() || !self.lighting.pins.is_empty()
    }

    /// An environment light sample seen from `p`: a direction from the table with its pdf, and the radiance through
    /// the dome plus every pin when they are present (looked up once).
    pub(crate) fn sample_env(&self, p: Vec3, u: Vec2) -> Option<EnvSample> {
        if !self.env_extras() {
            return self.env.sample(u);
        }
        let (wi, pdf) = self.env.sample_direction(u)?;
        Some(EnvSample { wi, radiance: self.env_radiance(p, wi), pdf })
    }

    fn env_through_dome(&self, o: Vec3, d: Vec3) -> Rgb {
        match &self.lighting.dome {
            Some(dome) => self.env.eval(dome.lookup(o, d)),
            None => self.env.eval(d),
        }
    }

    /// Lighting radiance of a ray from `o` along unit `d` that leaves the scene: the environment through the dome
    /// plus every pin (pins are directions and are not remapped).
    pub(crate) fn env_radiance(&self, o: Vec3, d: Vec3) -> Rgb {
        let base = self.env_through_dome(o, d);
        if self.lighting.pins.is_empty() {
            base
        } else {
            base + pins_radiance(&self.lighting.pins, d, false)
        }
    }

    /// The backplate at film position `f` (0..1, x right, y down), when it covers it: bilinear at picture position
    /// `(x, y)` (from the top-left texel as stored), sampled at `(x, 1 - y)` because fsh-materials' sampler has v
    /// up with row 0 at v = 1, clamped at the edges, level 0 only.
    pub(crate) fn backplate(&self, f: Vec2) -> Option<Rgb> {
        let bp = self.lighting.backplate?;
        let img = self.textures.get(bp.texture)?;
        let lv = img.levels.first().filter(|l| l.is_valid())?;
        let (x, y) = bp.picture_position(f.x, f.y, self.output.x, self.output.y, lv.width as f32, lv.height as f32)?;
        let v = img.sample(Vec2::new(x, 1.0 - y), 0.0, Wrap::Clamp, Filter::Bilinear)?;
        Some(Rgb::new(v[0], v[1], v[2]) * bp.intensity)
    }

    /// What a ray of the camera chain (the primary ray when `from_camera`, else after delta bounces only) sees
    /// when it leaves the scene in environment or transparent mode: the background image (through the dome) for
    /// the primary ray, and after delta bounces when it has `reflections`; otherwise the environment through the
    /// dome plus the pins (only camera-visible pins for the primary ray).
    pub(crate) fn seen_environment(&self, o: Vec3, d: Vec3, from_camera: bool) -> Rgb {
        if let Some(bg) = self.lighting.background_image.as_ref().filter(|b| from_camera || b.reflections) {
            let look = self.lighting.dome.as_ref().map_or(d, |dome| dome.lookup(o, d));
            if let Some(img) = self.textures.get(bg.texture) {
                let (s, c) = bg.rotation.sin_cos();
                if let Some(v) = equirect_picture(img, look, c, s) {
                    return v * bg.intensity;
                }
            }
        }
        let base = self.env_through_dome(o, d);
        if self.lighting.pins.is_empty() {
            base
        } else {
            base + pins_radiance(&self.lighting.pins, d, from_camera)
        }
    }
}
