use std::ops::Deref;
use std::sync::Arc;

use fsh_core::{Aabb, Ray, Vec3};

use crate::build::Node;
use crate::curve::CurveBvh;
use crate::error::Result;
use crate::scene::{ray_is_valid, Hit, Intersector, Scene};
use crate::tri::RayPre;

/// Bit set in `Hit::prim` when the hit is on a fibre; the low bits are the segment index in the instance's curves.
pub const FIBRE_PRIM: u32 = 1 << 31;

/// Fibres riding on one instance of a scene: a curve BVH in the instance's object space.
#[derive(Clone, Debug)]
pub struct FibreLayer {
    /// Caller id of the instance the fibres grow on.
    pub instance_id: u32,
    /// The curves.
    pub curves: Arc<CurveBvh>,
    /// Segments per fibre (segment `s` belongs to fibre `s / segments_per_fibre`).
    pub segments_per_fibre: u32,
}

#[derive(Clone, Debug)]
struct Placed {
    layer: FibreLayer,
    instance: u32,
    bounds: Aabb,
}

/// A fibre hit in full.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FibreHit {
    /// Segment index in the layer's curves.
    pub segment: u32,
    /// Fibre index in the layer.
    pub fibre: u32,
    /// Position along the segment, 0..1.
    pub along_segment: f32,
    /// Position along the whole fibre, 0 at the root to 1 at the tip.
    pub along: f32,
    /// Position across the fibre as the ray saw it, -1..1.
    pub across: f32,
    /// Unit world tangent, root to tip, blended with the neighbouring segment's toward each joint so highlights run
    /// smoothly along a bent fibre.
    pub tangent: Vec3,
    /// Unit world normal: outward from the axis, perpendicular to it.
    pub normal: Vec3,
    /// World hit point on the fibre's surface.
    pub point: Vec3,
    /// World radius at the hit (mean scale of the instance).
    pub radius: f32,
}

/// A scene plus fibre layers: closest-hit and occlusion queries see both, with fibres sharing their instance's
/// transform and visibility mask. Fibre hits carry `FIBRE_PRIM | segment` in `prim`, the position along the segment
/// in `u`, the position across the fibre in `v` and the outward normal in `ng`; `fibre_hit` expands them.
#[derive(Clone, Debug, Default)]
pub struct FibreScene {
    scene: Scene,
    placed: Vec<Placed>,
}

impl Deref for FibreScene {
    type Target = Scene;
    fn deref(&self) -> &Scene {
        &self.scene
    }
}

fn slab(r: &RayPre, b: &Aabb, tmin: f32, tmax: f32) -> bool {
    let n = Node { min: b.min.to_array(), data: 0, max: b.max.to_array(), meta: 0 };
    r.slab(&n, tmin, tmax) != f32::INFINITY
}

impl FibreScene {
    /// A scene without fibres.
    pub fn plain(scene: Scene) -> Self {
        Self { scene, placed: Vec::new() }
    }

    /// Places each layer on the scene instance with its caller id; empty layers, layers without segments per fibre and
    /// layers whose instance is missing are dropped, so one bad layer never fails the scene.
    pub fn new(scene: Scene, layers: Vec<FibreLayer>) -> Result<Self> {
        let mut placed = Vec::with_capacity(layers.len());
        for layer in layers {
            if layer.curves.is_empty() || layer.segments_per_fibre == 0 {
                continue;
            }
            let Some(k) = scene.instances().iter().position(|i| i.id() == layer.instance_id) else { continue };
            let bounds = scene.instances()[k].transform().aabb(&layer.curves.bounds());
            placed.push(Placed { layer, instance: k as u32, bounds });
        }
        Ok(Self { scene, placed })
    }

    /// The scene without its fibres.
    pub fn scene(&self) -> &Scene {
        &self.scene
    }

    /// True when any layer is placed.
    pub fn has_fibres(&self) -> bool {
        !self.placed.is_empty()
    }

    /// The placed layers.
    pub fn layers(&self) -> impl Iterator<Item = &FibreLayer> {
        self.placed.iter().map(|p| &p.layer)
    }

    /// World bounds of the scene and its fibres.
    pub fn bounds_with_fibres(&self) -> Aabb {
        self.placed.iter().fold(self.scene.bounds(), |b, p| b.union(&p.bounds))
    }

    /// True when `hit` is on a fibre.
    pub fn is_fibre(hit: &Hit) -> bool {
        hit.prim & FIBRE_PRIM != 0
    }

    /// Expands a fibre hit (`None` for a surface hit or a stale one).
    pub fn fibre_hit(&self, hit: &Hit) -> Option<FibreHit> {
        if !Self::is_fibre(hit) {
            return None;
        }
        let p = self.placed.iter().find(|p| p.instance == hit.instance)?;
        let segment = hit.prim & !FIBRE_PRIM;
        let seg = p.layer.curves.segment(segment)?;
        let inst = self.scene.instance(hit.instance)?;
        let tr = inst.transform();
        let per = p.layer.segments_per_fibre;
        let k = segment % per;
        let dir = |s: u32| p.layer.curves.segment(s).and_then(|c| (c.p1 - c.p0).try_normalize());
        let own = (seg.p1 - seg.p0).try_normalize()?;
        let neighbour = if hit.u < 0.5 && k > 0 {
            dir(segment - 1).map(|d| (d, 0.5 - hit.u))
        } else if hit.u >= 0.5 && k + 1 < per {
            dir(segment + 1).map(|d| (d, hit.u - 0.5))
        } else {
            None
        };
        let local_t = neighbour.map_or(own, |(d, w)| (own * (1.0 - w) + d * w).normalize_or(own));
        let tangent = tr.vector(local_t).try_normalize()?;
        let local_n = tr.m.transform_vector_transposed(hit.ng).try_normalize()?;
        let scale = (tr.vector(Vec3::X).length() + tr.vector(Vec3::Y).length() + tr.vector(Vec3::Z).length()) / 3.0;
        let r = seg.radius(hit.u);
        let point = tr.point(seg.axis_point(hit.u) + local_n * r);
        let fibre = segment / per;
        let along = ((segment % per) as f32 + hit.u) / per as f32;
        Some(FibreHit {
            segment,
            fibre,
            along_segment: hit.u,
            along,
            across: hit.v,
            tangent,
            normal: hit.ng,
            point,
            radius: r * scale,
        })
    }

    fn fibres<const ANY: bool>(&self, ray: &Ray, mask: u32, tmax: f32) -> Option<Hit> {
        let top = RayPre::new(ray.origin, ray.direction);
        let mut best: Option<Hit> = None;
        let mut tmax = tmax;
        for p in &self.placed {
            let Some(inst) = self.scene.instance(p.instance) else { continue };
            if inst.mask() & mask == 0 || !slab(&top, &p.bounds, ray.tmin, tmax) {
                continue;
            }
            let tr = inst.transform();
            let o = tr.inv.transform_point(ray.origin);
            let d = tr.inv.transform_vector(ray.direction);
            let Some(h) = p.layer.curves.traverse::<ANY>(o, d, ray.tmin, tmax) else { continue };
            let ng = tr.normal(h.hit.normal).try_normalize().unwrap_or(h.hit.normal);
            tmax = h.hit.t;
            best = Some(Hit {
                t: h.hit.t,
                instance: p.instance,
                instance_id: inst.id(),
                prim: FIBRE_PRIM | h.segment,
                u: h.hit.along,
                v: h.hit.across,
                ng,
            });
            if ANY {
                return best;
            }
        }
        best
    }
}

impl Intersector for FibreScene {
    fn closest_hit(&self, ray: &Ray, mask: u32) -> Option<Hit> {
        let surface = self.scene.closest_hit(ray, mask);
        if self.placed.is_empty() || !ray_is_valid(ray) {
            return surface;
        }
        let tmax = surface.map_or(ray.tmax, |h| h.t);
        self.fibres::<false>(ray, mask, tmax).or(surface)
    }

    fn occluded(&self, ray: &Ray, mask: u32) -> bool {
        if self.scene.occluded(ray, mask) {
            return true;
        }
        !self.placed.is_empty() && ray_is_valid(ray) && self.fibres::<true>(ray, mask, ray.tmax).is_some()
    }
}
