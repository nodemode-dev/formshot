use fsh_core::math::PI;
use fsh_core::{Frame, Rgb, Vec3};
use fsh_scene::{RenderLight, RenderLightShape, RenderSnapshot};

use std::sync::Arc;

use fsh_render_cpu::lamp_extras::{ies_mean, LampExtras};
use fsh_scene::lighting::IesTable;

use crate::env::EnvTables;
use crate::layout::{
    Light, LF_CAMERA, LF_LIGHTS_SURFACES, LF_SHADOWS, LF_SPECULAR, LF_TWO_SIDED, LIGHT_DIRECTIONAL, LIGHT_DISC,
    LIGHT_EMISSIVE, LIGHT_POINT, LIGHT_RECT, LIGHT_SPHERE, LIGHT_SPOT, LIGHT_SUN,
};

#[derive(Clone, Copy, Debug, PartialEq)]
enum Shape {
    Rect { centre: Vec3, u: Vec3, v: Vec3, normal: Vec3, area: f32 },
    Disc { centre: Vec3, u: Vec3, v: Vec3, normal: Vec3, area: f32 },
    Point { position: Vec3 },
    Sphere { centre: Vec3, radius: f32 },
    Spot { position: Vec3, direction: Vec3, cos_inner: f32, cos_outer: f32 },
    Directional { to_light: Vec3 },
    Sun { to_light: Vec3, cos_half: f32, frame: Frame, limb: f32 },
}

/// One lamp prepared exactly as the CPU engine prepares it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LampSpec {
    shape: Shape,
    emission: Rgb,
    camera: bool,
    specular: bool,
    lights_surfaces: bool,
    shadows: bool,
    two_sided: bool,
}

impl LampSpec {
    fn from_render(l: &RenderLight) -> Option<Self> {
        let shape = match l.shape {
            RenderLightShape::Rect { centre, u, v, normal, area } => {
                if area.is_nan() || area <= 0.0 {
                    return None;
                }
                Shape::Rect { centre, u, v, normal: normal.normalize_or(Vec3::Y), area }
            }
            RenderLightShape::Disc { centre, u, v, normal, area } => {
                if area.is_nan() || area <= 0.0 {
                    return None;
                }
                Shape::Disc { centre, u, v, normal: normal.normalize_or(Vec3::Y), area }
            }
            RenderLightShape::Sphere { centre, radius } => {
                if radius > 1.0e-5 {
                    Shape::Sphere { centre, radius }
                } else {
                    Shape::Point { position: centre }
                }
            }
            RenderLightShape::Spot { position, direction, cos_inner, cos_outer, .. } => Shape::Spot {
                position,
                direction: direction.normalize_or(-Vec3::Y),
                cos_inner: cos_inner.max(cos_outer + 1.0e-4),
                cos_outer,
            },
            RenderLightShape::Sun { direction, cos_half_angle } => {
                return Some(Self::sun(-direction.normalize_or(-Vec3::Y), cos_half_angle, l.emission, l));
            }
        };
        let emission = match shape {
            Shape::Sphere { radius, .. } => l.emission / (PI * radius * radius),
            _ => l.emission,
        };
        Some(Self {
            shape,
            emission,
            camera: l.camera,
            specular: l.specular,
            lights_surfaces: l.diffuse || l.specular,
            shadows: l.shadows,
            two_sided: l.two_sided,
        })
    }

    fn sun(to_light: Vec3, cos_half: f32, irradiance: Rgb, l: &RenderLight) -> Self {
        let cos_half = cos_half.clamp(-1.0, 1.0);
        let shape = if cos_half > 1.0 - 1.0e-7 {
            Shape::Directional { to_light }
        } else {
            Shape::Sun { to_light, cos_half, frame: Frame::from_normal(to_light), limb: 0.0 }
        };
        let emission = match shape {
            Shape::Sun { .. } => irradiance / (2.0 * PI * (1.0 - cos_half)),
            _ => irradiance,
        };
        Self { shape, emission, camera: l.camera, specular: l.specular, lights_surfaces: l.diffuse || l.specular, shadows: l.shadows, two_sided: false }
    }

    pub(crate) fn sky_sun(to_light: Vec3, size: f32, irradiance: Rgb, limb_darkened: bool) -> Self {
        let cos_half = (size.max(1.0e-4) * 0.5).cos();
        let frame = Frame::from_normal(to_light);
        let limb = if limb_darkened { (size.max(1.0e-4) * 0.5).sin().powi(2) } else { 0.0 };
        Self {
            shape: Shape::Sun { to_light, cos_half, frame, limb },
            emission: irradiance / (2.0 * PI * (1.0 - cos_half)),
            camera: true,
            specular: true,
            lights_surfaces: true,
            shadows: true,
            two_sided: false,
        }
    }

    fn importance(&self, centre: Vec3, radius: f32) -> f32 {
        let r2 = (radius * radius).max(1.0e-4);
        let lum = self.emission.luminance().max(0.0);
        let d2 = |p: Vec3| (p - centre).length_squared().max(r2);
        match self.shape {
            Shape::Rect { centre: c, area, .. } | Shape::Disc { centre: c, area, .. } => {
                lum * area * if self.two_sided { 2.0 } else { 1.0 } / d2(c)
            }
            Shape::Point { position } => lum / d2(position),
            Shape::Sphere { centre: c, radius } => lum * PI * radius * radius / d2(c),
            Shape::Spot { position, .. } => lum / d2(position),
            Shape::Directional { .. } => lum,
            Shape::Sun { cos_half, .. } => lum * 2.0 * PI * (1.0 - cos_half),
        }
    }

    fn flux_weight(&self, extras: &LampExtras, ies: &[Arc<IesTable>]) -> f32 {
        match self.shape {
            Shape::Rect { .. } => extras.area_weight(true),
            Shape::Disc { .. } => extras.area_weight(false),
            Shape::Point { .. } | Shape::Sphere { .. } | Shape::Spot { .. } => {
                let uniform = IesTable::uniform();
                extras.ies.map_or(1.0, |r| ies_mean(&r, crate::lighting::ies_table(ies, r.profile, &uniform)))
            }
            _ => 1.0,
        }
    }

    fn record(&self, prob: f32, cdf: f32, importance: f32) -> Light {
        let mut flags = 0;
        for (on, bit) in [
            (self.camera, LF_CAMERA),
            (self.specular, LF_SPECULAR),
            (self.lights_surfaces, LF_LIGHTS_SURFACES),
            (self.shadows, LF_SHADOWS),
            (self.two_sided, LF_TWO_SIDED),
        ] {
            if on {
                flags |= bit;
            }
        }
        let mut r = Light { flags, prob, cdf, importance, emission: self.emission.to_array(), ..Light::default() };
        match self.shape {
            Shape::Rect { centre, u, v, normal, area } | Shape::Disc { centre, u, v, normal, area } => {
                r.kind = if matches!(self.shape, Shape::Rect { .. }) { LIGHT_RECT } else { LIGHT_DISC };
                r.p = centre.to_array();
                r.u = u.to_array();
                r.v = v.to_array();
                r.n = normal.to_array();
                r.area = area;
            }
            Shape::Point { position } => {
                r.kind = LIGHT_POINT;
                r.p = position.to_array();
            }
            Shape::Sphere { centre, radius } => {
                r.kind = LIGHT_SPHERE;
                r.p = centre.to_array();
                r.radius = radius;
            }
            Shape::Spot { position, direction, cos_inner, cos_outer } => {
                r.kind = LIGHT_SPOT;
                r.p = position.to_array();
                r.n = direction.to_array();
                r.cos_inner = cos_inner;
                r.cos_outer = cos_outer;
            }
            Shape::Directional { to_light } => {
                r.kind = LIGHT_DIRECTIONAL;
                r.n = to_light.to_array();
            }
            Shape::Sun { to_light, cos_half, frame, limb } => {
                r.kind = LIGHT_SUN;
                r.n = to_light.to_array();
                r.u = frame.t.to_array();
                r.v = frame.b.to_array();
                r.cos_outer = cos_half;
                r.cos_inner = limb;
            }
        }
        r
    }
}

/// The snapshot light behind each of `records` GPU light records, in record order (`None` for the sky's sun and the
/// emissive group).
pub(crate) fn lamp_sources(snap: &RenderSnapshot, records: usize) -> Vec<Option<usize>> {
    let mut s: Vec<Option<usize>> =
        snap.lights.iter().enumerate().filter(|(_, l)| LampSpec::from_render(l).is_some()).map(|(i, _)| Some(i)).collect();
    s.resize(records, None);
    s
}

/// Lamp records with the selection distribution of the CPU engine's light set.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct LightTable {
    /// One record per lamp, in the CPU's order (snapshot lights, then the sky's sun).
    pub records: Vec<Light>,
    /// Probability of picking the environment.
    pub env_prob: f32,
    /// Last CDF value over lamps (`cdf[n]`).
    pub lamp_total: f32,
}

impl LightTable {
    /// Centre and radius of the scene bounds the CPU engine weighs lights with.
    pub fn bounds_sphere(snap: &RenderSnapshot) -> (Vec3, f32) {
        if snap.bounds.is_empty() || !snap.bounds.min.is_finite() || !snap.bounds.max.is_finite() {
            (Vec3::ZERO, 1.0)
        } else {
            (snap.bounds.centroid(), (snap.bounds.diagonal().length() * 0.5).max(1.0e-3))
        }
    }

    /// Builds the table from the snapshot's lights, the sky's sun, the environment and the emissive group's weight
    /// (`None` when no triangle emits), as fsh-render-cpu does; the group, when present, is the last record.
    pub fn build(snap: &RenderSnapshot, env: &EnvTables, sun: Option<LampSpec>, emissive: Option<f32>, ies: &[Arc<IesTable>]) -> Self {
        let mut lamps: Vec<LampSpec> = snap.lights.iter().filter_map(LampSpec::from_render).collect();
        let mut weights: Vec<f32> =
            snap.lights.iter().filter_map(|l| LampSpec::from_render(l).map(|s| s.flux_weight(&LampExtras::of(l), ies))).collect();
        if let Some(s) = sun {
            lamps.push(s);
            weights.push(1.0);
        }
        let (centre, radius) = Self::bounds_sphere(snap);
        let env_power = (!env.is_black()).then_some(env.irradiance);
        let mut raw: Vec<f32> = lamps
            .iter()
            .zip(&weights)
            .map(|(l, w)| if l.lights_surfaces { (l.importance(centre, radius) * w).max(0.0) } else { 0.0 })
            .map(|x| if x.is_finite() { x } else { 0.0 })
            .collect();
        raw.push(emissive.map_or(0.0, |e| e.max(0.0)));
        let mut w = raw.clone();
        let lamp_sum: f32 = w.iter().sum();
        let env_prob = match env_power {
            Some(e) if lamp_sum > 0.0 => (e / (e + lamp_sum)).clamp(0.2, 0.8),
            Some(_) => 1.0,
            None => 0.0,
        };
        if lamp_sum > 0.0 {
            for x in w.iter_mut() {
                *x = *x / lamp_sum * (1.0 - env_prob);
            }
        }
        let mut records = Vec::with_capacity(lamps.len());
        let mut acc = 0.0f32;
        for (k, l) in lamps.iter().enumerate() {
            records.push(l.record(w[k], acc, raw[k]));
            acc += w[k];
        }
        let n = lamps.len();
        if emissive.is_some() {
            records.push(Light { kind: LIGHT_EMISSIVE, prob: w[n], cdf: acc, importance: raw[n], ..Light::default() });
        }
        acc += w[n];
        Self { records, env_prob, lamp_total: acc }
    }
}
