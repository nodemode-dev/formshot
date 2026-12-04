use fsh_core::math::PI;
use fsh_core::sampling::{concentric_disk, uniform_cone, uniform_sphere, uniform_triangle};
use fsh_core::{Aabb, Frame, Ray, Rgb, Vec2, Vec3};

use super::specular_inputs;
use crate::geometry::{Geometry, InstanceData, M_GLOSSY, M_TRANSMISSION};
use crate::integrator::Ctx;
use crate::lights::{LightChoice, Shape};

/// Most caster spheres aimed at separately; a scene with more aims at one sphere around them all.
const MAX_CASTERS: usize = 16;

/// A bounding sphere.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Ball {
    c: Vec3,
    r: f32,
}

impl Ball {
    /// The cone of directions from `o` that meet the ball: its axis, cosine and solid angle (the whole sphere of
    /// directions from inside, with a zero axis).
    fn cone(&self, o: Vec3) -> Option<(Vec3, f32, f32)> {
        let d = self.c - o;
        let dist2 = d.length_squared();
        if !dist2.is_finite() {
            return None;
        }
        if dist2 <= self.r * self.r * 1.0001 {
            return Some((Vec3::ZERO, -1.0, 4.0 * PI));
        }
        let cos_max = (1.0 - self.r * self.r / dist2).max(0.0).sqrt();
        Some((d / dist2.sqrt(), cos_max, 2.0 * PI * (1.0 - cos_max)))
    }
}

/// The bounding sphere of a caster: the sphere about the centre of its mesh's bounds through its farthest vertex,
/// placed by its transform; a moving part takes the sphere of its world bounds over the shutter.
fn caster_ball(geo: &Geometry, data: &InstanceData, bounds: Aabb) -> Option<Ball> {
    let positions = geo.meshes.get(data.mesh).map(|m| &m.mesh.positions)?;
    if data.motion.is_some() || positions.is_empty() {
        if bounds.is_empty() || !bounds.min.is_finite() || !bounds.max.is_finite() {
            return None;
        }
        return Some(Ball { c: bounds.centroid(), r: (bounds.diagonal().length() * 0.5).max(1.0e-4) });
    }
    let local = Aabb::from_points(positions);
    let c = local.centroid();
    let r = positions.iter().fold(0.0f32, |m, p| m.max((*p - c).length_squared())).sqrt();
    let t = &data.transform;
    let s = t.vector(Vec3::X).length().max(t.vector(Vec3::Y).length()).max(t.vector(Vec3::Z).length());
    let ball = Ball { c: t.point(c), r: (r * s).max(1.0e-4) };
    (ball.c.is_finite() && ball.r.is_finite()).then_some(ball)
}

/// Where photons are sent: the bounding spheres of the parts whose constant inputs are specular (one sphere around
/// them all when there are more than `MAX_CASTERS`), and the scene's bounding sphere (to start parallel photons
/// outside everything).
#[derive(Clone, Debug, PartialEq)]
pub(crate) struct Target {
    balls: Vec<Ball>,
    /// The casters' centre, weighted by cross section (where suns and the environment are sampled from).
    pub centre: Vec3,
    /// Radius of a disc of the casters' summed cross sections, for the automatic gather radius.
    pub radius: f32,
    scene_centre: Vec3,
    scene_radius: f32,
}

impl Target {
    /// The target of the scene, `None` when no part can focus light (no photon pass is needed).
    pub(crate) fn of(geo: &Geometry) -> Option<Self> {
        let mut balls = Vec::new();
        for inst in geo.scene.instances() {
            let Some(data) = geo.instances.get(inst.id() as usize) else { continue };
            let seen = inst.mask() & (M_GLOSSY | M_TRANSMISSION) != 0;
            let subsurface = data.medium.subsurface.is_some() && !data.inputs.thin_walled;
            if !seen || subsurface || data.inputs.opacity <= 0.0 || !specular_inputs(&data.inputs) {
                continue;
            }
            balls.extend(caster_ball(geo, data, inst.world_bounds()));
        }
        if balls.is_empty() {
            return None;
        }
        if balls.len() > MAX_CASTERS {
            let b = balls.iter().fold(Aabb::EMPTY, |a, b| a.union(&Aabb::new(b.c - Vec3::splat(b.r), b.c + Vec3::splat(b.r))));
            let c = b.centroid();
            let r = balls.iter().fold(0.0f32, |m, b| m.max((b.c - c).length() + b.r));
            balls = vec![Ball { c, r }];
        }
        let area: f32 = balls.iter().map(|b| b.r * b.r).sum();
        let radius = area.sqrt();
        let centre = balls.iter().fold(Vec3::ZERO, |s, b| s + b.c * (b.r * b.r / area));
        let (scene_centre, scene_radius) = geo.scene.bounding_sphere();
        let reach = balls.iter().fold(0.0f32, |m, b| m.max((b.c - scene_centre).length() + b.r));
        let scene_radius = if scene_radius.is_finite() { scene_radius.max(reach) } else { reach };
        let scene_centre = if scene_centre.is_finite() { scene_centre } else { balls[0].c };
        Some(Self { balls, centre, radius, scene_centre, scene_radius })
    }

    /// A direction from `o` toward a caster: `u_sel` picks a caster by the solid angle it subtends, `u` a direction
    /// uniform in its cone (uniform over all directions from inside it). The density is the number of cones that
    /// hold the direction over their summed solid angle.
    fn toward(&self, o: Vec3, u_sel: f32, u: Vec2) -> Option<(Vec3, f32)> {
        let total: f32 = self.balls.iter().filter_map(|b| b.cone(o)).map(|c| c.2).sum();
        if total.is_nan() || total <= 0.0 {
            return None;
        }
        let mut at = u_sel * total;
        let mut pick = None;
        for (k, b) in self.balls.iter().enumerate() {
            let Some(cone) = b.cone(o) else { continue };
            pick = Some((k, cone));
            if at < cone.2 {
                break;
            }
            at -= cone.2;
        }
        let (k, (axis, cos_max, _)) = pick?;
        let w = if cos_max <= -1.0 { uniform_sphere(u) } else { Frame::from_normal(axis).to_world(uniform_cone(u, cos_max)).normalize() };
        let covering = 1 + self
            .balls
            .iter()
            .enumerate()
            .filter(|&(j, b)| j != k && b.cone(o).is_some_and(|(a, cm, _)| cm <= -1.0 || w.dot(a) >= cm))
            .count();
        Some((w, covering as f32 / total))
    }

    /// A ray of direction `dir` through the casters' cross sections, starting outside the scene: `u_sel` picks a
    /// caster by its cross-section area, `u` a uniform point of its disc. Also returns the area per unit density,
    /// the summed area over the number of discs the ray passes through.
    fn parallel(&self, dir: Vec3, u_sel: f32, u: Vec2) -> (Ray, f32) {
        let total: f32 = self.balls.iter().map(|b| PI * b.r * b.r).sum();
        let mut at = u_sel * total;
        let mut k = self.balls.len() - 1;
        for (j, b) in self.balls.iter().enumerate() {
            let a = PI * b.r * b.r;
            if at < a {
                k = j;
                break;
            }
            at -= a;
        }
        let b = self.balls[k];
        let f = Frame::from_normal(dir);
        let d = concentric_disk(u) * b.r;
        let x = b.c + f.t * d.x + f.b * d.y;
        let covering = 1 + self
            .balls
            .iter()
            .enumerate()
            .filter(|&(j, o)| {
                let v = o.c - x;
                j != k && (v - dir * v.dot(dir)).length_squared() <= o.r * o.r
            })
            .count();
        let far = (x - self.scene_centre).length() + self.scene_radius + 1.0;
        (Ray::new(x - dir * far, dir), total / covering as f32)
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
    /// sun or the environment), `u_sel` picks the caster aimed at and `u_dir` aims at it (or places the photon on
    /// that caster's cross section). Point, spot, area and emissive emitters aim within the casters' cones, so the
    /// power is the light's radiance or intensity over the densities of both draws; the light's own sampling routine
    /// gives that radiance (IES, spread, spot falloff and texture included) by sampling the light from one unit
    /// along the chosen direction.
    pub(crate) fn emit(&self, choice: LightChoice, target: &Target, u_pos: Vec2, u_sel: f32, u_dir: Vec2) -> Option<Emitted> {
        let out = match choice {
            LightChoice::Lamp(i) => {
                let lamp = self.lights.lamps.get(i)?;
                match lamp.shape {
                    Shape::Point { position } | Shape::Spot { position, .. } => {
                        let (w, pdf) = target.toward(position, u_sel, u_dir)?;
                        let ls = self.lights.sample_lamp(i, position + w, u_pos)?;
                        Emitted { ray: Ray::new(position, w), power: ls.radiance / pdf }
                    }
                    Shape::Rect { centre, u, v, normal, .. } => {
                        let q = centre + u * (u_pos.x - 0.5) + v * (u_pos.y - 0.5);
                        self.area_photon(i, q, normal, target, u_pos, u_sel, u_dir)?
                    }
                    Shape::Disc { centre, u, v, normal, .. } => {
                        let d = concentric_disk(u_pos);
                        let q = centre + u * d.x + v * d.y;
                        self.area_photon(i, q, normal, target, u_pos, u_sel, u_dir)?
                    }
                    Shape::Sphere { centre, radius } => {
                        let n = uniform_sphere(u_pos);
                        let q = centre + n * radius;
                        let (w, pdf) = target.toward(q, u_sel, u_dir)?;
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
                        let (ray, area) = target.parallel(-ls.wi, u_sel, u_dir);
                        Emitted { ray, power: ls.radiance * (area / ls.pdf) }
                    }
                }
            }
            LightChoice::Env => {
                let es = self.sample_env(target.centre, u_pos)?;
                if es.pdf.is_nan() || es.pdf <= 0.0 {
                    return None;
                }
                let (ray, area) = target.parallel(-es.wi, u_sel, u_dir);
                Emitted { ray, power: es.radiance * (area / es.pdf) }
            }
            LightChoice::Emissive(k) => {
                let tri = self.lights.emissive.tris.get(k)?;
                let b = uniform_triangle(u_pos);
                let q = tri.corners[0] * b[0] + tri.corners[1] * b[1] + tri.corners[2] * b[2];
                let (w, pdf) = target.toward(q, u_sel, u_dir)?;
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
    #[allow(clippy::too_many_arguments)]
    fn area_photon(&self, i: usize, q: Vec3, normal: Vec3, target: &Target, u_pos: Vec2, u_sel: f32, u_dir: Vec2) -> Option<Emitted> {
        let (w, pdf) = target.toward(q, u_sel, u_dir)?;
        let ls = self.lights.sample_lamp(i, q + w, u_pos)?;
        if ls.pdf.is_nan() || ls.pdf <= 0.0 {
            return None;
        }
        Some(Emitted { ray: Ray::spawn(q, normal, w), power: ls.radiance / (ls.pdf * pdf) })
    }
}
