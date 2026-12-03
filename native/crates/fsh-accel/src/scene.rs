use std::sync::Arc;

use fsh_core::{Aabb, MotionPath, Ray, Transform, Vec3};
use rayon::prelude::*;

use crate::build::{self, Node, PrimRef, STACK};
use crate::error::{AccelError, Result};
use crate::mesh::{LocalHit, MeshBvh};
use crate::tri::{triangle_area, RayPre};

/// Visibility bit for camera rays.
pub const MASK_CAMERA: u32 = 1 << 0;
/// Visibility bit for shadow rays.
pub const MASK_SHADOW: u32 = 1 << 1;
/// Every visibility bit; bits 2..31 are free for callers.
pub const MASK_ALL: u32 = u32::MAX;

/// A ray hit. The point is best rebuilt from the triangle corners and `barycentrics()`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Hit {
    /// Ray parameter of the hit (same in world and object space).
    pub t: f32,
    /// Index of the instance in the scene.
    pub instance: u32,
    /// Caller id of the instance.
    pub instance_id: u32,
    /// Source triangle index in the instance's mesh.
    pub prim: u32,
    /// Barycentric weight of corner 1.
    pub u: f32,
    /// Barycentric weight of corner 2.
    pub v: f32,
    /// Unit geometric normal in world space, following the winding (corner1 - corner0) x (corner2 - corner0).
    pub ng: Vec3,
}

impl Hit {
    /// Weights of corners 0, 1 and 2.
    #[inline]
    pub fn barycentrics(&self) -> [f32; 3] {
        [1.0 - self.u - self.v, self.u, self.v]
    }

    /// Hit point rebuilt from the triangle's corners.
    #[inline]
    pub fn point_from_corners(&self, c: &[Vec3; 3]) -> Vec3 {
        let w = self.barycentrics();
        c[0] * w[0] + c[1] * w[1] + c[2] * w[2]
    }

    /// Interpolates any per-corner attribute with the hit's barycentrics.
    #[inline]
    pub fn interpolate(&self, a: Vec3, b: Vec3, c: Vec3) -> Vec3 {
        self.point_from_corners(&[a, b, c])
    }
}

/// Ray queries against geometry.
pub trait Intersector {
    /// Nearest hit with `tmin < t < tmax` among geometry whose mask shares a bit with `mask`.
    fn closest_hit(&self, ray: &Ray, mask: u32) -> Option<Hit>;
    /// True when any such hit exists (stops at the first one found).
    fn occluded(&self, ray: &Ray, mask: u32) -> bool;
}

pub(crate) fn ray_is_valid(r: &Ray) -> bool {
    r.origin.is_finite()
        && r.direction.is_finite()
        && r.direction != Vec3::ZERO
        && !r.tmin.is_nan()
        && !r.tmax.is_nan()
        && r.tmin < r.tmax
}

fn in_tree(b: &Aabb) -> bool {
    !b.is_empty() && b.min.is_finite() && b.max.is_finite()
}

fn transform_is_finite(t: &Transform) -> bool {
    t.m.m.iter().chain(t.inv.m.iter()).all(|row| row.iter().all(|x| x.is_finite()))
}

/// One placement of a shared mesh BVH in the world.
#[derive(Clone, Debug)]
pub struct Instance {
    mesh: Arc<MeshBvh>,
    transform: Transform,
    id: u32,
    mask: u32,
    flip: bool,
    world_bounds: Aabb,
    motion: Option<Arc<MotionPath>>,
}

impl Instance {
    /// Places `mesh` with a local-to-world transform, caller id and visibility mask.
    pub fn new(mesh: Arc<MeshBvh>, transform: Transform, id: u32, mask: u32) -> Result<Self> {
        if !transform_is_finite(&transform) {
            return Err(AccelError::NonFiniteTransform);
        }
        let world_bounds = transform.aabb(&mesh.bounds());
        Ok(Self { flip: transform.swaps_handedness(), mesh, transform, id, mask, world_bounds, motion: None })
    }

    /// Places `mesh` moving through `keys`, local-to-world transforms evenly spaced over the open shutter (the first
    /// at ray time 0, the last at 1); `transform` stands for the instance where no time is given. Fewer than two
    /// keys is a still instance. The world bounds cover the whole motion.
    pub fn with_motion(mesh: Arc<MeshBvh>, transform: Transform, keys: &[Transform], id: u32, mask: u32) -> Result<Self> {
        let mut inst = Self::new(mesh, transform, id, mask)?;
        if !keys.iter().all(transform_is_finite) {
            return Err(AccelError::NonFiniteTransform);
        }
        if let Some(path) = MotionPath::new(keys) {
            inst.world_bounds = path.bounds(&inst.mesh.bounds());
            inst.motion = Some(Arc::new(path));
        }
        Ok(inst)
    }

    /// The motion over the shutter, when the instance moves.
    pub fn motion(&self) -> Option<&MotionPath> {
        self.motion.as_deref()
    }

    /// Local-to-world transform at shutter time `time` (the still transform when the instance does not move).
    #[inline]
    pub fn transform_at(&self, time: f32) -> Transform {
        match &self.motion {
            Some(m) => m.at(time),
            None => self.transform,
        }
    }

    /// The shared mesh BVH.
    pub fn mesh(&self) -> &Arc<MeshBvh> {
        &self.mesh
    }

    /// Local-to-world transform (with inverse).
    pub fn transform(&self) -> &Transform {
        &self.transform
    }

    /// Caller id.
    pub fn id(&self) -> u32 {
        self.id
    }

    /// Visibility mask.
    pub fn mask(&self) -> u32 {
        self.mask
    }

    /// World-space bounds.
    pub fn world_bounds(&self) -> Aabb {
        self.world_bounds
    }

    fn set_transform(&mut self, t: Transform) {
        self.transform = t;
        self.flip = t.swaps_handedness();
        self.world_bounds = t.aabb(&self.mesh.bounds());
        self.motion = None;
    }

    fn world_normal(&self, tri: &[Vec3; 3]) -> Vec3 {
        let n = self.transform.normal((tri[1] - tri[0]).cross(tri[2] - tri[0]));
        let n = if self.flip { -n } else { n };
        n.normalize()
    }

    fn world_normal_at(&self, tri: &[Vec3; 3], time: f32) -> Vec3 {
        if self.motion.is_none() {
            return self.world_normal(tri);
        }
        let t = self.transform_at(time);
        let n = t.normal((tri[1] - tri[0]).cross(tri[2] - tri[0]));
        let n = if t.swaps_handedness() { -n } else { n };
        n.normalize()
    }

    fn world_triangle(&self, tri: &[Vec3; 3]) -> [Vec3; 3] {
        [self.transform.point(tri[0]), self.transform.point(tri[1]), self.transform.point(tri[2])]
    }

    fn world_triangle_at(&self, tri: &[Vec3; 3], time: f32) -> [Vec3; 3] {
        if self.motion.is_none() {
            return self.world_triangle(tri);
        }
        let t = self.transform_at(time);
        [t.point(tri[0]), t.point(tri[1]), t.point(tri[2])]
    }
}

/// Top-level BVH over instances; queries transform rays into each instance's object space.
#[derive(Clone, Debug, Default)]
pub struct Scene {
    instances: Vec<Instance>,
    pub(crate) nodes: Vec<Node>,
    pub(crate) masks: Vec<u32>,
}

impl Scene {
    /// Builds the top-level tree over `instances`; instances with empty meshes are kept but never hit.
    pub fn new(instances: Vec<Instance>) -> Result<Self> {
        if instances.len() >= u32::MAX as usize {
            return Err(AccelError::TooLarge(instances.len()));
        }
        let mut s = Self { instances, nodes: Vec::new(), masks: Vec::new() };
        s.rebuild_top();
        Ok(s)
    }

    /// Rebuilds the top-level tree from the current instances (the mesh trees are untouched).
    pub fn rebuild_top(&mut self) {
        let mut refs: Vec<PrimRef> = self
            .instances
            .iter()
            .enumerate()
            .filter(|(_, i)| in_tree(&i.world_bounds))
            .map(|(k, i)| PrimRef::new(i.world_bounds, k as u32))
            .collect();
        let mut nodes = build::build(&mut refs, 1).nodes;
        for n in nodes.iter_mut().filter(|n| n.meta != 0) {
            n.data = refs[n.data as usize].id;
        }
        self.nodes = nodes;
        self.masks = vec![0; self.nodes.len()];
        self.refit_nodes();
    }

    fn refit_nodes(&mut self) {
        for i in (0..self.nodes.len()).rev() {
            let n = self.nodes[i];
            let (b, m) = if n.meta != 0 {
                let inst = &self.instances[n.data as usize];
                (inst.world_bounds, inst.mask)
            } else {
                let r = n.data as usize;
                (self.nodes[i + 1].bounds().union(&self.nodes[r].bounds()), self.masks[i + 1] | self.masks[r])
            };
            self.nodes[i].set_bounds(&b);
            self.masks[i] = m;
        }
    }

    /// Applies new transforms to instances and refits the top-level bounds; nothing changes on error.
    pub fn refit_instances(&mut self, updates: &[(u32, Transform)]) -> Result<()> {
        for (i, t) in updates {
            if *i as usize >= self.instances.len() {
                return Err(AccelError::InstanceOutOfRange(*i as usize));
            }
            if !transform_is_finite(t) {
                return Err(AccelError::NonFiniteTransform);
            }
        }
        let mut membership = false;
        for (i, t) in updates {
            let inst = &mut self.instances[*i as usize];
            let was = in_tree(&inst.world_bounds);
            inst.set_transform(*t);
            membership |= was != in_tree(&inst.world_bounds);
        }
        if membership {
            self.rebuild_top();
        } else {
            self.refit_nodes();
        }
        Ok(())
    }

    /// Changes one instance's visibility mask.
    pub fn set_instance_mask(&mut self, index: u32, mask: u32) -> Result<()> {
        let inst = self.instances.get_mut(index as usize).ok_or(AccelError::InstanceOutOfRange(index as usize))?;
        inst.mask = mask;
        self.refit_nodes();
        Ok(())
    }

    /// The instances, in index order.
    pub fn instances(&self) -> &[Instance] {
        &self.instances
    }

    /// One instance.
    pub fn instance(&self, index: u32) -> Option<&Instance> {
        self.instances.get(index as usize)
    }

    /// Number of top-level nodes.
    pub fn top_node_count(&self) -> usize {
        self.nodes.len()
    }

    /// World bounds of every instance.
    pub fn bounds(&self) -> Aabb {
        self.nodes.first().map_or(Aabb::EMPTY, Node::bounds)
    }

    /// Bounding sphere (centre, radius) around `bounds()`; radius 0 for an empty scene.
    pub fn bounding_sphere(&self) -> (Vec3, f32) {
        let b = self.bounds();
        if b.is_empty() {
            (Vec3::ZERO, 0.0)
        } else {
            (b.centroid(), 0.5 * b.diagonal().length())
        }
    }

    /// World-space corners of source triangle `prim` of instance `instance`.
    pub fn world_triangle(&self, instance: u32, prim: u32) -> Option<[Vec3; 3]> {
        let inst = self.instances.get(instance as usize)?;
        inst.mesh.triangle(prim).map(|t| inst.world_triangle(&t))
    }

    /// World-space corners of the triangle a hit landed on.
    pub fn hit_corners(&self, hit: &Hit) -> Option<[Vec3; 3]> {
        self.world_triangle(hit.instance, hit.prim)
    }

    /// World-space corners of source triangle `prim` of instance `instance` at shutter time `time` (as
    /// `world_triangle` for a still instance).
    pub fn world_triangle_at(&self, instance: u32, prim: u32, time: f32) -> Option<[Vec3; 3]> {
        let inst = self.instances.get(instance as usize)?;
        inst.mesh.triangle(prim).map(|t| inst.world_triangle_at(&t, time))
    }

    /// World-space corners of the triangle a hit by a ray at shutter time `time` landed on.
    pub fn hit_corners_at(&self, hit: &Hit, time: f32) -> Option<[Vec3; 3]> {
        self.world_triangle_at(hit.instance, hit.prim, time)
    }

    /// True when any instance moves over the shutter.
    pub fn has_motion(&self) -> bool {
        self.instances.iter().any(|i| i.motion.is_some())
    }

    /// Hit point rebuilt from the world-space corners (falls back to the ray when the hit is stale).
    pub fn hit_point(&self, hit: &Hit, ray: &Ray) -> Vec3 {
        self.hit_corners(hit).map_or_else(|| ray.at(hit.t), |c| hit.point_from_corners(&c))
    }

    /// World-space area of one triangle of one instance (zero when missing).
    pub fn world_triangle_area(&self, instance: u32, prim: u32) -> f32 {
        self.world_triangle(instance, prim).map_or(0.0, |t| triangle_area(t[0], t[1], t[2]))
    }

    /// Total world-space surface area of one instance.
    pub fn instance_surface_area(&self, instance: u32) -> f32 {
        let Some(inst) = self.instances.get(instance as usize) else {
            return 0.0;
        };
        let m = &inst.mesh;
        (0..m.triangle_count() as u32)
            .into_par_iter()
            .map(|s| {
                let t = inst.world_triangle(&m.slot_triangle(s));
                triangle_area(t[0], t[1], t[2]) as f64
            })
            .sum::<f64>() as f32
    }

    fn traverse<const ANY: bool>(&self, ray: &Ray, mask: u32) -> Option<(u32, LocalHit)> {
        let nodes = &self.nodes[..];
        let root = nodes.first()?;
        if self.masks[0] & mask == 0 {
            return None;
        }
        let top = RayPre::new(ray.origin, ray.direction);
        let tmin = ray.tmin;
        let mut tmax = ray.tmax;
        if top.slab(root, tmin, tmax) == f32::INFINITY {
            return None;
        }
        let mut best: Option<(u32, LocalHit)> = None;
        let mut stack = [(0u32, 0f32); STACK];
        let mut sp = 0usize;
        let mut node = 0usize;
        loop {
            let n = &nodes[node];
            if n.meta != 0 {
                let inst = &self.instances[n.data as usize];
                let moved;
                let inv = match &inst.motion {
                    None => &inst.transform.inv,
                    Some(m) => {
                        moved = m.at(ray.time);
                        &moved.inv
                    }
                };
                let r = RayPre::new(inv.transform_point(ray.origin), inv.transform_vector(ray.direction));
                if let Some(h) = inst.mesh.traverse::<ANY>(&r, tmin, tmax) {
                    tmax = h.t;
                    best = Some((n.data, h));
                    if ANY {
                        return best;
                    }
                }
            } else {
                let li = node + 1;
                let ri = n.data as usize;
                let tl = if self.masks[li] & mask != 0 { top.slab(&nodes[li], tmin, tmax) } else { f32::INFINITY };
                let tr = if self.masks[ri] & mask != 0 { top.slab(&nodes[ri], tmin, tmax) } else { f32::INFINITY };
                let hl = tl != f32::INFINITY;
                let hr = tr != f32::INFINITY;
                if hl && hr {
                    let (near, far, tf) = if tl <= tr { (li, ri, tr) } else { (ri, li, tl) };
                    stack[sp] = (far as u32, tf);
                    sp += 1;
                    node = near;
                    continue;
                } else if hl {
                    node = li;
                    continue;
                } else if hr {
                    node = ri;
                    continue;
                }
            }
            loop {
                if sp == 0 {
                    return best;
                }
                sp -= 1;
                let (i, t) = stack[sp];
                if t <= tmax {
                    node = i as usize;
                    break;
                }
            }
        }
    }
}

impl Intersector for Scene {
    fn closest_hit(&self, ray: &Ray, mask: u32) -> Option<Hit> {
        if !ray_is_valid(ray) {
            return None;
        }
        let (k, h) = self.traverse::<false>(ray, mask)?;
        let inst = &self.instances[k as usize];
        let tri = inst.mesh.slot_triangle(h.slot);
        Some(Hit {
            t: h.t,
            instance: k,
            instance_id: inst.id,
            prim: inst.mesh.slot_prim(h.slot),
            u: h.u,
            v: h.v,
            ng: inst.world_normal_at(&tri, ray.time),
        })
    }

    fn occluded(&self, ray: &Ray, mask: u32) -> bool {
        ray_is_valid(ray) && self.traverse::<true>(ray, mask).is_some()
    }
}
