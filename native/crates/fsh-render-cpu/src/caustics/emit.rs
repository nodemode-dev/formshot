use fsh_core::math::PI;
use fsh_core::sampling::{concentric_disk, uniform_cone, uniform_cone_pdf, uniform_sphere, uniform_sphere_pdf, uniform_triangle};
use fsh_core::{Frame, Ray, Rgb, Vec2, Vec3};

use super::specular_inputs;
use crate::geometry::{Geometry, M_GLOSSY, M_TRANSMISSION};
use crate::integrator::Ctx;
use crate::lights::{LightChoice, Shape};

/// Where photons are sent: the bounding sphere of every part whose constant inputs are specular, and the scene's
/// bounding sphere (to start parallel photons outside everything).
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Target {
    pub centre: Vec3,
    pub radius: f32,
    pub scene_centre: Vec3,
    pub scene_radius: f32,
}

impl Target {
    /// The target of the scene, `None` when no part can focus light (no photon pass is needed).
    pub(crate) fn of(geo: &Geometry) -> Option<Self> {
        let mut lo = Vec3::splat(f32::INFINITY);
        let mut hi = Vec3::splat(f32::NEG_INFINITY);
        for inst in geo.scene.instances() {
            let Some(data) = geo.instances.get(inst.id() as usize) else { continue };
            let seen = inst.mask() & (M_GLOSSY | M_TRANSMISSION) != 0;
            let subsurface = data.medium.subsurface.is_some() && !data.inputs.thin_walled;
            if !seen || subsurface || data.inputs.opacity <= 0.0 || !specular_inputs(&data.inputs) {
                continue;
            }
            let b = inst.world_bounds();
            if b.is_empty() || !b.min.is_finite() || !b.max.is_finite() {
                continue;
            }
            lo = lo.min(b.min);
            hi = hi.max(b.max);
        }
        if !(lo.x <= hi.x && lo.y <= hi.y && lo.z <= hi.z) {
            return None;
        }
        let centre = (lo + hi) * 0.5;
        let radius = ((hi - lo).length() * 0.5).max(1.0e-4);
        let (scene_centre, scene_radius) = geo.scene.bounding_sphere();
        let scene_radius = if scene_radius.is_finite() { scene_radius.max(radius) } else { radius };
        let scene_centre = if scene_centre.is_finite() { scene_centre } else { centre };
        Some(Self { centre, radius, scene_centre, scene_radius })
    }

    /// A direction from `o` toward the target sphere, uniform in the cone it subtends (uniform over all directions
    /// from inside it), with its solid-angle density.
    fn toward(&self, o: Vec3, u: Vec2) -> Option<(Vec3, f32)> {
        let d = self.centre - o;
        let dist2 = d.length_squared();
        if !dist2.is_finite() {
            return None;
        }
        if dist2 <= self.radius * self.radius * 1.0001 {
            return Some((uniform_sphere(u), uniform_sphere_pdf()));
        }
        let axis = d / dist2.sqrt();
        let cos_max = (1.0 - self.radius * self.radius / dist2).max(0.0).sqrt();
        let w = Frame::from_normal(axis).to_world(uniform_cone(u, cos_max)).normalize();
        Some((w, uniform_cone_pdf(cos_max)))
    }

    /// A ray of direction `dir` through a uniform point of the target's cross section, starting outside the scene,
    /// and the cross section's area.
    fn parallel(&self, dir: Vec3, u: Vec2) -> (Ray, f32) {
        let f = Frame::from_normal(dir);
        let d = concentric_disk(u) * self.radius;
        let far = (self.centre - self.scene_centre).length() + self.scene_radius + self.radius + 1.0;
        let o = self.centre + f.t * d.x + f.b * d.y - dir * far;
        (Ray::new(o, dir), PI * self.radius * self.radius)
    }
}

/// A photon leaving a light: its first ray and its power in ACEScg (before the light's selection probability and
/// the photon count).
pub(crate) struct Emitted {
    pub ray: Ray,
    pub power: Rgb,
}

impl Ctx<'_> {
    /// Emits one photon from `choice` toward `target`: `u_pos` places it on the light (or picks the direction of a
    /// sun or the environment), `u_dir` aims it (or places it on the target's cross section). Point, spot, area and
    /// emissive emitters aim within the cone of the target, so the power is the light's radiance or intensity over
    /// the densities of both draws; the light's own sampling routine gives that radiance (IES, spread, spot falloff
    /// and texture included) by sampling the light from one unit along the chosen direction.
    pub(crate) fn emit(&self, choice: LightChoice, target: &Target, u_pos: Vec2, u_dir: Vec2) -> Option<Emitted> {
        let out = match choice {
            LightChoice::Lamp(i) => {
                let lamp = self.lights.lamps.get(i)?;
                match lamp.shape {
                    Shape::Point { position } | Shape::Spot { position, .. } => {
                        let (w, pdf) = target.toward(position, u_dir)?;
                        let ls = self.lights.sample_lamp(i, position + w, u_pos)?;
                        Emitted { ray: Ray::new(position, w), power: ls.radiance / pdf }
                    }
                    Shape::Rect { centre, u, v, normal, .. } => {
                        let q = centre + u * (u_pos.x - 0.5) + v * (u_pos.y - 0.5);
                        self.area_photon(i, q, normal, target, u_pos, u_dir)?
                    }
                    Shape::Disc { centre, u, v, normal, .. } => {
                        let d = concentric_disk(u_pos);
                        let q = centre + u * d.x + v * d.y;
                        self.area_photon(i, q, normal, target, u_pos, u_dir)?
                    }
                    Shape::Sphere { centre, radius } => {
                        let n = uniform_sphere(u_pos);
                        let q = centre + n * radius;
                        let (w, pdf) = target.toward(q, u_dir)?;
                        let cos = n.dot(w);
                        if cos <= 1.0e-6 {
                            return None;
                        }
                        let ls = self.lights.sample_lamp(i, q + w * (radius * 1.0e3), u_pos)?;
                        let area = 4.0 * PI * radius * radius;
                        Emitted { ray: Ray::spawn(q, n, w), power: ls.radiance * (cos * area / pdf) }
                    }
                    Shape::Directional { .. } | Shape::Sun { .. } => {
                        let ls = self.lights.sample_lamp(i, target.centre, u_pos)?;
                        if ls.pdf.is_nan() || ls.pdf <= 0.0 {
                            return None;
                        }
                        let (ray, area) = target.parallel(-ls.wi, u_dir);
                        Emitted { ray, power: ls.radiance * (area / ls.pdf) }
                    }
                }
            }
            LightChoice::Env => {
                let es = self.sample_env(target.centre, u_pos)?;
                if es.pdf.is_nan() || es.pdf <= 0.0 {
                    return None;
                }
                let (ray, area) = target.parallel(-es.wi, u_dir);
                Emitted { ray, power: es.radiance * (area / es.pdf) }
            }
            LightChoice::Emissive(k) => {
                let tri = self.lights.emissive.tris.get(k)?;
                let b = uniform_triangle(u_pos);
                let q = tri.corners[0] * b[0] + tri.corners[1] * b[1] + tri.corners[2] * b[2];
                let (w, pdf) = target.toward(q, u_dir)?;
                let es = self.lights.emissive.sample(self.geo, self.textures, k, 1.0, q + w, u_pos)?;
                if es.pdf.is_nan() || es.pdf <= 0.0 {
                    return None;
                }
                Emitted { ray: Ray::spawn(q, tri.normal, w), power: es.radiance / (es.pdf * pdf) }
            }
        };
        (out.power.is_finite() && !out.power.is_black()).then_some(out)
    }

    /// A photon from point `q` of area lamp `i` (normal `normal`): `sample_lamp` from one unit along the aimed
    /// direction returns the radiance and the area density `1 / (cos area)` at that distance.
    fn area_photon(&self, i: usize, q: Vec3, normal: Vec3, target: &Target, u_pos: Vec2, u_dir: Vec2) -> Option<Emitted> {
        let (w, pdf) = target.toward(q, u_dir)?;
        let ls = self.lights.sample_lamp(i, q + w, u_pos)?;
        if ls.pdf.is_nan() || ls.pdf <= 0.0 {
            return None;
        }
        Some(Emitted { ray: Ray::spawn(q, normal, w), power: ls.radiance / (ls.pdf * pdf) })
    }
}
