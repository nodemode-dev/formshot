use fsh_core::sampling::uniform_triangle;
use fsh_core::{Rgb, Vec2, Vec3};
use fsh_materials::{Bsdf, ShadingFrame, TextureSet};
use fsh_scene::RayVisibility;

use crate::geometry::{Geometry, SurfacePoint};

/// One triangle of a uniformly emissive instance, in world space.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct EmissiveTriangle {
    /// World-space corners in mesh winding order.
    pub corners: [Vec3; 3],
    /// Unit geometric normal, normalise((c1 - c0) x (c2 - c0)), the side that emits unless `two_sided`.
    pub normal: Vec3,
    /// World-space area.
    pub area: f32,
    /// Nominal emitted radiance (ACEScg, scene units) times the material opacity.
    pub emission: Rgb,
    /// Snapshot instance index.
    pub instance: u32,
    /// Source triangle index in the instance's mesh.
    pub prim: u32,
    /// Thin-walled material: emits from both sides.
    pub two_sided: bool,
}

impl EmissiveTriangle {
    /// Selection weight within the emissive group: luminance times area times emitting sides.
    pub fn power(&self) -> f32 {
        let p = self.emission.luminance().max(0.0) * self.area * if self.two_sided { 2.0 } else { 1.0 };
        if p.is_finite() {
            p
        } else {
            0.0
        }
    }
}

/// A sampled point on an emissive triangle, seen from a shading point.
#[derive(Clone, Copy, Debug)]
pub(crate) struct EmissiveSample {
    pub wi: Vec3,
    pub radiance: Rgb,
    pub pdf: f32,
    pub target: Vec3,
}

/// Every emissive triangle with a power-proportional selection table.
#[derive(Clone, Debug, Default)]
pub(crate) struct EmissiveSet {
    pub tris: Vec<EmissiveTriangle>,
    pub pmf: Vec<f32>,
    pub cdf: Vec<f32>,
    pub first: Vec<u32>,
    pub importance: f32,
}

const ALL_INDIRECT: u8 = RayVisibility::DIFFUSE | RayVisibility::GLOSSY | RayVisibility::TRANSMISSION;

impl EmissiveSet {
    /// Collects triangles of instances whose material emits and which every indirect ray type can see.
    pub(crate) fn build(geo: &Geometry, centre: Vec3, radius: f32) -> Self {
        let mut set = Self { first: vec![u32::MAX; geo.instances.len()], ..Self::default() };
        let r2 = (radius * radius).max(1.0e-4);
        for inst in geo.scene.instances() {
            let idx = inst.id() as usize;
            let Some(data) = geo.instances.get(idx) else { continue };
            let e = data.inputs.emission * data.inputs.opacity;
            if e.is_black() || !e.is_finite() || data.rays & ALL_INDIRECT != ALL_INDIRECT {
                continue;
            }
            let Some(cm) = geo.meshes.get(data.mesh) else { continue };
            let n = cm.mesh.indices.len() / 3;
            if n == 0 || set.first[idx] != u32::MAX {
                continue;
            }
            set.first[idx] = set.tris.len() as u32;
            for prim in 0..n as u32 {
                let corners = match inst.mesh().triangle(prim) {
                    Some(t) => [data.transform.point(t[0]), data.transform.point(t[1]), data.transform.point(t[2])],
                    None => [Vec3::ZERO; 3],
                };
                let c = (corners[1] - corners[0]).cross(corners[2] - corners[0]);
                let len = c.length();
                let ok = len.is_finite() && len > 0.0;
                set.tris.push(EmissiveTriangle {
                    corners,
                    normal: if ok { c / len } else { Vec3::Y },
                    area: if ok { 0.5 * len } else { 0.0 },
                    emission: e,
                    instance: idx as u32,
                    prim,
                    two_sided: data.inputs.thin_walled,
                });
            }
        }
        let mut total = 0.0f64;
        let mut importance = 0.0f64;
        for t in &set.tris {
            let p = t.power();
            total += p as f64;
            let centroid = (t.corners[0] + t.corners[1] + t.corners[2]) * (1.0 / 3.0);
            importance += (p / (centroid - centre).length_squared().max(r2)) as f64;
        }
        set.cdf = Vec::with_capacity(set.tris.len() + 1);
        set.cdf.push(0.0);
        let mut acc = 0.0f64;
        for t in &set.tris {
            let p = if total > 0.0 { t.power() as f64 / total } else { 0.0 };
            set.pmf.push(p as f32);
            acc += p;
            set.cdf.push(acc as f32);
        }
        if let Some(last) = set.cdf.last_mut() {
            if total > 0.0 {
                *last = 1.0;
            }
        }
        set.importance = if importance.is_finite() { importance as f32 } else { 0.0 };
        if total.is_nan() || total <= 0.0 {
            set.tris.clear();
            set.pmf.clear();
            set.cdf = vec![0.0];
            set.first.iter_mut().for_each(|f| *f = u32::MAX);
            set.importance = 0.0;
        }
        set
    }

    pub(crate) fn is_empty(&self) -> bool {
        self.tris.is_empty()
    }

    /// Table index of (snapshot instance, source triangle), when that triangle is a light.
    pub(crate) fn index_of(&self, instance: u32, prim: u32) -> Option<usize> {
        let f = *self.first.get(instance as usize)?;
        if f == u32::MAX {
            return None;
        }
        let k = f as usize + prim as usize;
        let t = self.tris.get(k)?;
        (t.instance == instance && t.prim == prim).then_some(k)
    }

    /// Picks a triangle by power with `u` in [0, 1): (index, probability).
    pub(crate) fn pick(&self, u: f32) -> Option<(usize, f32)> {
        let n = self.pmf.len();
        if n == 0 {
            return None;
        }
        let mut k = self.cdf.partition_point(|&c| c <= u).clamp(1, n) - 1;
        while k + 1 < n && self.pmf[k] <= 0.0 {
            k += 1;
        }
        let p = self.pmf[k];
        (p > 0.0).then_some((k, p))
    }

    /// Radiance leaving triangle `k` at barycentrics (b1, b2) toward `wo` (unit, pointing away from the light),
    /// evaluated by the same BSDF emission the path sees when it hits the triangle.
    #[allow(clippy::too_many_arguments)]
    fn radiance(&self, geo: &Geometry, textures: &TextureSet, k: usize, q: Vec3, b1: f32, b2: f32, wo: Vec3) -> Rgb {
        let t = &self.tris[k];
        let Some(data) = geo.instances.get(t.instance as usize) else { return Rgb::BLACK };
        let ns = geo.shading_normal(t.instance, t.prim, b1, b2).unwrap_or(t.normal);
        let sp = SurfacePoint { p: q, ng: t.normal, ns };
        if data.program.is_some() {
            if let Some(sh) = geo.shade(t.instance, t.prim, b1, b2, sp.p, sp.ng, sp.ns, 0.0, textures) {
                let frame = ShadingFrame { shading_normal: sh.ns, geometric_normal: sp.ng, tangent: Vec3::ZERO };
                return Bsdf::new(&sh.inputs, &frame, sh.eta).emission(wo) * sh.inputs.opacity;
            }
        }
        let frame = ShadingFrame { shading_normal: sp.ns, geometric_normal: sp.ng, tangent: Vec3::ZERO };
        Bsdf::new(&data.inputs, &frame, data.eta).emission(wo) * data.inputs.opacity
    }

    /// Samples triangle `k` uniformly by area as seen from `p`; `pdf` is the solid-angle density including `pick_prob`.
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn sample(&self, geo: &Geometry, textures: &TextureSet, k: usize, pick_prob: f32, p: Vec3, u: Vec2) -> Option<EmissiveSample> {
        let t = self.tris.get(k)?;
        let b = uniform_triangle(u);
        let q = t.corners[0] * b[0] + t.corners[1] * b[1] + t.corners[2] * b[2];
        let d = q - p;
        let d2 = d.length_squared();
        if d2.is_nan() || d2 <= 1.0e-12 || t.area.is_nan() || t.area <= 0.0 {
            return None;
        }
        let wi = d / d2.sqrt();
        let cos = t.normal.dot(wi).abs();
        if cos <= 1.0e-6 {
            return None;
        }
        let radiance = self.radiance(geo, textures, k, q, b[1], b[2], -wi);
        if radiance.is_black() {
            return None;
        }
        let pdf = pick_prob * d2 / (cos * t.area);
        Some(EmissiveSample { wi, radiance, pdf, target: q })
    }

    /// Solid-angle density with which `sample` (given `pick_prob` for the group) produces a hit on triangle `k`
    /// at distance `dist` along unit direction `wi`.
    pub(crate) fn pdf(&self, k: usize, group_prob: f32, dist: f32, wi: Vec3) -> f32 {
        let Some(t) = self.tris.get(k) else { return 0.0 };
        let cos = t.normal.dot(wi).abs();
        if cos <= 1.0e-6 || t.area.is_nan() || t.area <= 0.0 {
            return 0.0;
        }
        group_prob * self.pmf[k] * dist * dist / (cos * t.area)
    }
}
