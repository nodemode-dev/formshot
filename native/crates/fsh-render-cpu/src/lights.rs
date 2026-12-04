use fsh_core::math::{smoothstep, PI};
use fsh_core::sampling::{concentric_disk, uniform_cone, uniform_cone_pdf};
use fsh_core::{Frame, Ray, Rgb, Vec2, Vec3};
use fsh_scene::{RenderLight, RenderLightShape};

use crate::emissive::EmissiveSet;
use crate::hosek::sun_limb;
use crate::lamp_extras::{ies_mean, LampExtras, LampTables};
use crate::spec::{lamp_flags, LampKind, LampRecord, LightTable, ENV_SHARE_MAX, ENV_SHARE_MIN};
use crate::spectral::LampSpectrum;

#[derive(Clone, Copy, Debug)]
pub(crate) enum Shape {
    Rect { centre: Vec3, u: Vec3, v: Vec3, normal: Vec3, area: f32 },
    Disc { centre: Vec3, u: Vec3, v: Vec3, normal: Vec3, area: f32 },
    Point { position: Vec3 },
    Sphere { centre: Vec3, radius: f32 },
    Spot { position: Vec3, direction: Vec3, cos_inner: f32, cos_outer: f32 },
    Directional { to_light: Vec3 },
    Sun { to_light: Vec3, cos_half: f32, frame: Frame, limb: f32 },
}

/// A light ready for sampling: `emission` is radiance (area, sphere, sun disc), intensity (point, spot) or irradiance (directional).
#[derive(Clone, Copy, Debug)]
pub(crate) struct Lamp {
    pub shape: Shape,
    pub emission: Rgb,
    pub camera: bool,
    pub specular: bool,
    pub lights_surfaces: bool,
    pub shadows: bool,
    pub two_sided: bool,
    pub extras: LampExtras,
    pub spectrum: LampSpectrum,
}

#[derive(Clone, Copy, Debug)]
pub(crate) struct LampSample {
    pub wi: Vec3,
    pub radiance: Rgb,
    pub pdf: f32,
    pub delta: bool,
    pub target: Option<Vec3>,
}

impl Lamp {
    pub(crate) fn from_render(l: &RenderLight) -> Option<Self> {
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
            extras: LampExtras::of(l),
            spectrum: LampSpectrum::Unset,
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
        Self {
            shape,
            emission,
            camera: l.camera,
            specular: l.specular,
            lights_surfaces: l.diffuse || l.specular,
            shadows: l.shadows,
            two_sided: false,
            extras: LampExtras { links: l.links, ..LampExtras::default() },
            spectrum: LampSpectrum::Unset,
        }
    }

    /// Sun disc from the procedural sky, limb-darkened when `limb_darkened`.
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
            extras: LampExtras::default(),
            spectrum: LampSpectrum::Unset,
        }
    }

    pub(crate) fn record(&self) -> LampRecord {
        let a = |v: Vec3| [v.x, v.y, v.z];
        let z = [0.0; 3];
        let flags = [
            (self.camera, lamp_flags::CAMERA),
            (self.specular, lamp_flags::SPECULAR),
            (self.lights_surfaces, lamp_flags::LIGHTS_SURFACES),
            (self.shadows, lamp_flags::SHADOWS),
            (self.two_sided, lamp_flags::TWO_SIDED),
        ]
        .iter()
        .filter(|f| f.0)
        .fold(0, |acc, f| acc | f.1);
        let (kind, position, u, v, normal, params) = match self.shape {
            Shape::Rect { centre, u, v, normal, area } => (LampKind::Rect, a(centre), a(u), a(v), a(normal), [area, 0.0, 0.0, 0.0]),
            Shape::Disc { centre, u, v, normal, area } => (LampKind::Disc, a(centre), a(u), a(v), a(normal), [area, 0.0, 0.0, 0.0]),
            Shape::Point { position } => (LampKind::Point, a(position), z, z, z, [0.0; 4]),
            Shape::Sphere { centre, radius } => (LampKind::Sphere, a(centre), z, z, z, [radius, 0.0, 0.0, 0.0]),
            Shape::Spot { position, direction, cos_inner, cos_outer } => {
                (LampKind::Spot, a(position), z, z, a(direction), [cos_inner, cos_outer, 0.0, 0.0])
            }
            Shape::Directional { to_light } => (LampKind::Directional, z, z, z, a(to_light), [0.0; 4]),
            Shape::Sun { to_light, cos_half, frame, limb } => (LampKind::Sun, z, a(frame.t), a(frame.b), a(to_light), [cos_half, limb, 0.0, 0.0]),
        };
        LampRecord { kind, flags, emission: [self.emission.r, self.emission.g, self.emission.b], position, u, v, normal, params }
    }

    /// Irradiance this lamp would give a surface at `centre`, `radius` from the scene centre, used for selection.
    pub(crate) fn importance(&self, centre: Vec3, radius: f32, tables: &LampTables) -> f32 {
        self.plain_importance(centre, radius) * self.flux_weight(tables)
    }

    /// Flux of the shaped lamp over the flux of the plain lamp of the same emission (exactly 1 when unshaped).
    fn flux_weight(&self, tables: &LampTables) -> f32 {
        match self.shape {
            Shape::Rect { .. } => self.extras.area_weight(true),
            Shape::Disc { .. } => self.extras.area_weight(false),
            Shape::Point { .. } | Shape::Sphere { .. } | Shape::Spot { .. } => {
                self.extras.ies.map_or(1.0, |r| ies_mean(&r, tables.table(r.profile)))
            }
            _ => 1.0,
        }
    }

    fn plain_importance(&self, centre: Vec3, radius: f32) -> f32 {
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

    fn facing(&self, normal: Vec3, w_from_light: Vec3) -> f32 {
        let c = normal.dot(w_from_light);
        if c > 0.0 {
            c
        } else if self.two_sided {
            -c
        } else {
            0.0
        }
    }

    /// Samples incident light at `p`.
    pub(crate) fn sample(&self, p: Vec3, u: Vec2) -> Option<LampSample> {
        match self.shape {
            Shape::Rect { centre, u: eu, v: ev, normal, area } => {
                let q = centre + eu * (u.x - 0.5) + ev * (u.y - 0.5);
                let ls = self.area_sample(p, q, normal, area)?;
                if !self.extras.shaped() {
                    return Some(ls);
                }
                let f = self.extras.rect_factor((u.x - 0.5) * 2.0, (u.y - 0.5) * 2.0, self.facing(normal, -ls.wi));
                (f > 0.0).then(|| LampSample { radiance: ls.radiance * f, ..ls })
            }
            Shape::Disc { centre, u: eu, v: ev, normal, area } => {
                let d = concentric_disk(u);
                let q = centre + eu * d.x + ev * d.y;
                let ls = self.area_sample(p, q, normal, area)?;
                if !self.extras.shaped() {
                    return Some(ls);
                }
                let f = self.extras.disc_factor((d.x * d.x + d.y * d.y).sqrt(), self.facing(normal, -ls.wi));
                (f > 0.0).then(|| LampSample { radiance: ls.radiance * f, ..ls })
            }
            Shape::Point { position } => {
                let d = position - p;
                let d2 = d.length_squared();
                if d2.is_nan() || d2 <= 0.0 {
                    return None;
                }
                let wi = d / d2.sqrt();
                Some(LampSample { wi, radiance: self.emission / d2, pdf: 1.0, delta: true, target: Some(position) })
            }
            Shape::Spot { position, direction, cos_inner, cos_outer } => {
                let d = position - p;
                let d2 = d.length_squared();
                if d2.is_nan() || d2 <= 0.0 {
                    return None;
                }
                let wi = d / d2.sqrt();
                let fall = smoothstep(cos_outer, cos_inner, (-wi).dot(direction));
                if fall <= 0.0 {
                    return None;
                }
                Some(LampSample { wi, radiance: self.emission * (fall / d2), pdf: 1.0, delta: true, target: Some(position) })
            }
            Shape::Sphere { centre, radius } => {
                let d = centre - p;
                let dist2 = d.length_squared();
                if dist2 <= radius * radius * 1.0001 {
                    return None;
                }
                let dist = dist2.sqrt();
                let axis = d / dist;
                let cos_max = (1.0 - radius * radius / dist2).max(0.0).sqrt();
                let local = uniform_cone(u, cos_max);
                let wi = Frame::from_normal(axis).to_world(local).normalize();
                let t = sphere_hit(p, wi, centre, radius).unwrap_or(dist - radius);
                Some(LampSample {
                    wi,
                    radiance: self.emission,
                    pdf: uniform_cone_pdf(cos_max),
                    delta: false,
                    target: Some(p + wi * t),
                })
            }
            Shape::Directional { to_light } => {
                Some(LampSample { wi: to_light, radiance: self.emission, pdf: 1.0, delta: true, target: None })
            }
            Shape::Sun { to_light, cos_half, frame, limb } => {
                let wi = frame.to_world(uniform_cone(u, cos_half)).normalize();
                let radiance = if limb > 0.0 { self.emission * sun_limb(wi.cross(to_light).length_squared(), limb) } else { self.emission };
                Some(LampSample { wi, radiance, pdf: uniform_cone_pdf(cos_half), delta: false, target: None })
            }
        }
    }

    fn area_sample(&self, p: Vec3, q: Vec3, normal: Vec3, area: f32) -> Option<LampSample> {
        let d = q - p;
        let d2 = d.length_squared();
        if d2.is_nan() || d2 <= 1.0e-12 {
            return None;
        }
        let dist = d2.sqrt();
        let wi = d / dist;
        let cos = self.facing(normal, -wi);
        if cos <= 1.0e-6 {
            return None;
        }
        Some(LampSample { wi, radiance: self.emission, pdf: d2 / (cos * area), delta: false, target: Some(q) })
    }

    /// Ray hit with the lamp's emitting surface before `tmax`: (t, radiance, solid-angle pdf of `sample`).
    pub(crate) fn intersect(&self, ray: &Ray, tmax: f32) -> Option<(f32, Rgb, f32)> {
        let o = ray.origin;
        let d = ray.direction;
        let dl = d.length();
        if dl.is_nan() || dl <= 0.0 {
            return None;
        }
        match self.shape {
            Shape::Rect { centre, u, v, normal, area } | Shape::Disc { centre, u, v, normal, area } => {
                let denom = d.dot(normal);
                if denom.abs() < 1.0e-9 {
                    return None;
                }
                let t = (centre - o).dot(normal) / denom;
                if t.is_nan() || t <= ray.tmin || t >= tmax {
                    return None;
                }
                let q = o + d * t - centre;
                let a = q.dot(u) / u.length_squared();
                let b = q.dot(v) / v.length_squared();
                let inside = match self.shape {
                    Shape::Rect { .. } => a.abs() <= 0.5 && b.abs() <= 0.5,
                    _ => a * a + b * b <= 1.0,
                };
                if !inside {
                    return None;
                }
                let wd = d / dl;
                let cos = self.facing(normal, -wd);
                if cos <= 1.0e-6 {
                    return None;
                }
                let dist = t * dl;
                if !self.extras.shaped() {
                    return Some((t, self.emission, dist * dist / (cos * area)));
                }
                let f = match self.shape {
                    Shape::Rect { .. } => self.extras.rect_factor(a * 2.0, b * 2.0, cos),
                    _ => self.extras.disc_factor((a * a + b * b).sqrt(), cos),
                };
                (f > 0.0).then(|| (t, self.emission * f, dist * dist / (cos * area)))
            }
            Shape::Sphere { centre, radius } => {
                let wd = d / dl;
                let ts = sphere_hit(o, wd, centre, radius)?;
                let t = ts / dl;
                if t.is_nan() || t <= ray.tmin || t >= tmax {
                    return None;
                }
                let dist2 = (centre - o).length_squared();
                let cos_max = (1.0 - radius * radius / dist2).max(0.0).sqrt();
                Some((t, self.emission, uniform_cone_pdf(cos_max)))
            }
            Shape::Sun { to_light, cos_half, limb, .. } => {
                if tmax.is_finite() {
                    return None;
                }
                if (d / dl).dot(to_light) >= cos_half {
                    let radiance = if limb > 0.0 { self.emission * sun_limb((d / dl).cross(to_light).length_squared(), limb) } else { self.emission };
                    Some((f32::INFINITY, radiance, uniform_cone_pdf(cos_half)))
                } else {
                    None
                }
            }
            _ => None,
        }
    }
}

fn sphere_hit(o: Vec3, d: Vec3, c: Vec3, r: f32) -> Option<f32> {
    let oc = o - c;
    let b = oc.dot(d);
    let cc = oc.length_squared() - r * r;
    let disc = b * b - cc;
    if disc < 0.0 {
        return None;
    }
    let s = disc.sqrt();
    let t0 = -b - s;
    let t1 = -b + s;
    if t0 > 0.0 {
        Some(t0)
    } else if t1 > 0.0 {
        Some(t1)
    } else {
        None
    }
}

/// What one light-selection draw chose.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum LightChoice {
    Env,
    Lamp(usize),
    Emissive(usize),
}

/// All lights with a selection distribution: the environment first (probability `env_prob`), then one slot per
/// lamp, then one slot for the whole emissive-triangle group, inside which a triangle is chosen by power.
pub(crate) struct LightSet {
    pub lamps: Vec<Lamp>,
    pub emissive: EmissiveSet,
    cdf: Vec<f32>,
    probs: Vec<f32>,
    env_prob: f32,
    tables: LampTables,
}

fn rescale(u: f32, lo: f32, width: f32) -> f32 {
    if width > 0.0 {
        ((u - lo) / width).clamp(0.0, ONE_MINUS_EPSILON)
    } else {
        0.5
    }
}

const ONE_MINUS_EPSILON: f32 = 1.0 - f32::EPSILON / 2.0;

impl LightSet {
    pub(crate) fn new(lamps: Vec<Lamp>, emissive: EmissiveSet, env_power: Option<f32>, centre: Vec3, radius: f32, tables: LampTables) -> Self {
        let mut w: Vec<f32> = lamps
            .iter()
            .map(|l| if l.lights_surfaces { l.importance(centre, radius, &tables).max(0.0) } else { 0.0 })
            .map(|x| if x.is_finite() { x } else { 0.0 })
            .collect();
        w.push(if emissive.is_empty() { 0.0 } else { emissive.importance.max(0.0) });
        let lamp_sum: f32 = w.iter().sum();
        let env_prob = match env_power {
            Some(e) if lamp_sum > 0.0 => (e / (e + lamp_sum)).clamp(ENV_SHARE_MIN, ENV_SHARE_MAX),
            Some(_) => 1.0,
            None => 0.0,
        };
        if lamp_sum > 0.0 {
            for x in w.iter_mut() {
                *x = *x / lamp_sum * (1.0 - env_prob);
            }
        }
        let mut cdf = Vec::with_capacity(w.len() + 1);
        let mut acc = 0.0;
        cdf.push(0.0);
        for x in &w {
            acc += *x;
            cdf.push(acc);
        }
        Self { lamps, emissive, cdf, probs: w, env_prob, tables }
    }

    pub(crate) fn env_prob(&self) -> f32 {
        self.env_prob
    }

    /// True when lamp `i` lights snapshot instance `instance` (its link set's lit mask).
    pub(crate) fn lights_instance(&self, i: usize, instance: u32) -> bool {
        self.tables.lights(self.lamps[i].extras.links, instance)
    }

    /// True when lamp `i`'s shadow rays are blocked only by the instances of its link set's cast mask.
    pub(crate) fn shadow_linked(&self, i: usize) -> bool {
        self.tables.shadow_linked(self.lamps[i].extras.links)
    }

    /// True when snapshot instance `instance` may block lamp `i`'s shadow rays.
    pub(crate) fn casts(&self, i: usize, instance: u32) -> bool {
        self.tables.casts(self.lamps[i].extras.links, instance)
    }

    /// `D * scale` of lamp `i`'s IES profile toward the point `p` it lights, 1 without a profile.
    fn ies_toward(&self, i: usize, p: Vec3) -> f32 {
        let lamp = &self.lamps[i];
        let origin = match lamp.shape {
            Shape::Point { position } | Shape::Spot { position, .. } => position,
            Shape::Sphere { centre, .. } => centre,
            _ => return 1.0,
        };
        match &lamp.extras.ies {
            Some(r) => self.tables.ies_factor(r, (p - origin).normalize_or(Vec3::ZERO)),
            None => 1.0,
        }
    }

    /// `Lamp::sample` of lamp `i` with its IES profile applied.
    pub(crate) fn sample_lamp(&self, i: usize, p: Vec3, u: Vec2) -> Option<LampSample> {
        let ls = self.lamps[i].sample(p, u)?;
        if self.lamps[i].extras.ies.is_none() {
            return Some(ls);
        }
        let f = self.ies_toward(i, p);
        (f > 0.0).then(|| LampSample { radiance: ls.radiance * f, ..ls })
    }

    /// `Lamp::intersect` of lamp `i` with its IES profile applied toward the ray's origin.
    pub(crate) fn intersect_lamp(&self, i: usize, ray: &Ray, tmax: f32) -> Option<(f32, Rgb, f32)> {
        let (t, le, pdf) = self.lamps[i].intersect(ray, tmax)?;
        if self.lamps[i].extras.ies.is_none() {
            return Some((t, le, pdf));
        }
        let f = self.ies_toward(i, ray.origin);
        (f > 0.0).then(|| (t, le * f, pdf))
    }

    pub(crate) fn lamp_prob(&self, i: usize) -> f32 {
        if i < self.lamps.len() {
            self.probs[i]
        } else {
            0.0
        }
    }

    /// Probability of choosing the emissive group (before the per-triangle choice).
    pub(crate) fn emissive_prob(&self) -> f32 {
        self.probs.get(self.lamps.len()).copied().unwrap_or(0.0)
    }

    /// Plain copy of the whole selection table.
    pub(crate) fn export(&self) -> LightTable {
        LightTable {
            env_prob: self.env_prob,
            lamps: self.lamps.iter().map(Lamp::record).collect(),
            slot_probs: self.probs.clone(),
            slot_cdf: self.cdf.clone(),
            emissive: self.emissive.tris.clone(),
            emissive_pmf: self.emissive.pmf.clone(),
            emissive_cdf: self.emissive.cdf.clone(),
            emissive_first: self.emissive.first.clone(),
        }
    }

    fn slot(&self, t: f32, total: f32) -> Option<(LightChoice, f32, f32)> {
        let n = if self.emissive.is_empty() { self.lamps.len() } else { self.probs.len() };
        if n == 0 {
            return None;
        }
        let mut k = self.cdf.partition_point(|&c| c <= t).clamp(1, n) - 1;
        while k + 1 < n && self.probs[k] <= 0.0 {
            k += 1;
        }
        let p = self.probs[k];
        if p <= 0.0 || p.is_nan() {
            return None;
        }
        let ur = rescale(t, self.cdf[k], p);
        if k < self.lamps.len() {
            return Some((LightChoice::Lamp(k), p / total, ur));
        }
        let (tri, pt) = self.emissive.pick(ur)?;
        Some((LightChoice::Emissive(tri), p / total * pt, ur))
    }

    /// One light from `u`: the choice and its total probability (for a triangle, group times triangle).
    pub(crate) fn pick(&self, u: f32) -> Option<(LightChoice, f32)> {
        if u < self.env_prob {
            return Some((LightChoice::Env, self.env_prob));
        }
        let lamp_total = *self.cdf.last()?;
        if lamp_total <= 0.0 || lamp_total.is_nan() {
            return None;
        }
        self.slot((u - self.env_prob).max(0.0), 1.0).map(|(c, p, _)| (c, p))
    }

    /// A lamp or emissive triangle only (for the catcher probe), with its probability among them.
    pub(crate) fn pick_lamp(&self, u: f32) -> Option<(LightChoice, f32)> {
        let lamp_total = *self.cdf.last()?;
        if lamp_total <= 0.0 || lamp_total.is_nan() {
            return None;
        }
        self.slot(u * lamp_total, lamp_total).map(|(c, p, _)| (c, p))
    }
}
