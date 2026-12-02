use fsh_core::{Aabb, Ray, Vec3};
use rayon::prelude::*;

use crate::build::{self, Node, PrimRef, STACK};
use crate::error::{AccelError, Result};
use crate::scene::{ray_is_valid, Hit, Intersector};
use crate::tri::{triangle_area, RayPre};

/// Most triangles stored in one BVH leaf.
pub const MAX_LEAF_TRIANGLES: usize = 4;

const NO_SLOT: u32 = u32::MAX;

/// Bottom-level BVH over one triangle mesh, holding its own copy of the triangles in leaf order.
#[derive(Clone, Debug, PartialEq)]
pub struct MeshBvh {
    pub(crate) nodes: Vec<Node>,
    pub(crate) tris: Vec<[Vec3; 3]>,
    pub(crate) prims: Vec<u32>,
    slots: Vec<u32>,
    bounds: Aabb,
    depth: u32,
}

#[derive(Clone, Copy)]
pub(crate) struct LocalHit {
    pub t: f32,
    pub slot: u32,
    pub u: f32,
    pub v: f32,
}

impl Default for MeshBvh {
    fn default() -> Self {
        Self { nodes: Vec::new(), tris: Vec::new(), prims: Vec::new(), slots: Vec::new(), bounds: Aabb::EMPTY, depth: 0 }
    }
}

impl MeshBvh {
    /// Builds over positions and u32 triangle indices; invalid, non-finite and zero-area triangles are skipped.
    pub fn build(positions: &[Vec3], indices: &[u32]) -> Result<Self> {
        if !indices.len().is_multiple_of(3) {
            return Err(AccelError::IndexCount(indices.len()));
        }
        let count = indices.len() / 3;
        if count >= NO_SLOT as usize {
            return Err(AccelError::TooLarge(count));
        }
        let corner = |i: u32| positions.get(i as usize).copied().filter(|p| p.is_finite());
        let mut refs: Vec<PrimRef> = indices
            .par_chunks_exact(3)
            .enumerate()
            .filter_map(|(id, ix)| {
                let (a, b, c) = (corner(ix[0])?, corner(ix[1])?, corner(ix[2])?);
                let n2 = (b - a).cross(c - a).length_squared();
                if n2 > 0.0 && n2.is_finite() {
                    Some(PrimRef::new(Aabb::from_point(a).union_point(b).union_point(c), id as u32))
                } else {
                    None
                }
            })
            .collect();
        let built = build::build(&mut refs, MAX_LEAF_TRIANGLES);
        let tris: Vec<[Vec3; 3]> = refs
            .par_iter()
            .map(|r| {
                let k = r.id as usize * 3;
                [positions[indices[k] as usize], positions[indices[k + 1] as usize], positions[indices[k + 2] as usize]]
            })
            .collect();
        let prims: Vec<u32> = refs.iter().map(|r| r.id).collect();
        let mut slots = vec![NO_SLOT; count];
        for (s, &p) in prims.iter().enumerate() {
            slots[p as usize] = s as u32;
        }
        let bounds = built.nodes.first().map_or(Aabb::EMPTY, Node::bounds);
        Ok(Self { nodes: built.nodes, tris, prims, slots, bounds, depth: built.depth })
    }

    /// Triangles in the source index buffer.
    pub fn source_triangle_count(&self) -> usize {
        self.slots.len()
    }

    /// Triangles stored in the tree.
    pub fn triangle_count(&self) -> usize {
        self.tris.len()
    }

    /// Source triangles that were skipped as invalid or degenerate.
    pub fn skipped_count(&self) -> usize {
        self.slots.len() - self.tris.len()
    }

    /// True when the tree holds no triangle.
    pub fn is_empty(&self) -> bool {
        self.tris.is_empty()
    }

    /// Number of BVH nodes.
    pub fn node_count(&self) -> usize {
        self.nodes.len()
    }

    /// Depth of the deepest leaf (root is 1, empty tree is 0).
    pub fn depth(&self) -> u32 {
        self.depth
    }

    /// Bounds of the stored triangles in object space.
    pub fn bounds(&self) -> Aabb {
        self.bounds
    }

    /// Approximate heap memory held, in bytes.
    pub fn memory_bytes(&self) -> usize {
        self.nodes.len() * std::mem::size_of::<Node>()
            + self.tris.len() * std::mem::size_of::<[Vec3; 3]>()
            + (self.prims.len() + self.slots.len()) * 4
    }

    /// Object-space corners of source triangle `prim`, or `None` if it was skipped or is out of range.
    pub fn triangle(&self, prim: u32) -> Option<[Vec3; 3]> {
        let s = *self.slots.get(prim as usize)?;
        self.tris.get(s as usize).copied()
    }

    /// Object-space area of source triangle `prim` (zero when skipped).
    pub fn triangle_area(&self, prim: u32) -> f32 {
        self.triangle(prim).map_or(0.0, |t| triangle_area(t[0], t[1], t[2]))
    }

    /// Object-space areas indexed by source triangle (zero for skipped ones).
    pub fn triangle_areas(&self) -> Vec<f32> {
        (0..self.slots.len() as u32).into_par_iter().map(|p| self.triangle_area(p)).collect()
    }

    /// Total object-space surface area of the stored triangles.
    pub fn surface_area(&self) -> f32 {
        self.tris.par_iter().map(|t| triangle_area(t[0], t[1], t[2]) as f64).sum::<f64>() as f32
    }

    pub(crate) fn slot_triangle(&self, slot: u32) -> [Vec3; 3] {
        self.tris.get(slot as usize).copied().unwrap_or([Vec3::ZERO; 3])
    }

    pub(crate) fn slot_prim(&self, slot: u32) -> u32 {
        self.prims.get(slot as usize).copied().unwrap_or(NO_SLOT)
    }

    pub(crate) fn traverse<const ANY: bool>(&self, r: &RayPre, tmin: f32, tmax: f32) -> Option<LocalHit> {
        let nodes = &self.nodes[..];
        let root = nodes.first()?;
        if r.slab(root, tmin, tmax) == f32::INFINITY {
            return None;
        }
        let mut best: Option<LocalHit> = None;
        let mut tmax = tmax;
        let mut stack = [(0u32, 0f32); STACK];
        let mut sp = 0usize;
        let mut node = 0usize;
        loop {
            let n = &nodes[node];
            if n.meta != 0 {
                let start = n.data as usize;
                let end = start + n.meta as usize;
                for (k, tri) in self.tris[start..end].iter().enumerate() {
                    if let Some((t, u, v)) = r.triangle(tri, tmin, tmax) {
                        tmax = t;
                        best = Some(LocalHit { t, slot: (start + k) as u32, u, v });
                        if ANY {
                            return best;
                        }
                    }
                }
            } else {
                let li = node + 1;
                let ri = n.data as usize;
                let tl = r.slab(&nodes[li], tmin, tmax);
                let tr = r.slab(&nodes[ri], tmin, tmax);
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

    fn local_to_hit(&self, h: LocalHit) -> Hit {
        let t = self.slot_triangle(h.slot);
        Hit {
            t: h.t,
            instance: 0,
            instance_id: 0,
            prim: self.slot_prim(h.slot),
            u: h.u,
            v: h.v,
            ng: (t[1] - t[0]).cross(t[2] - t[0]).normalize(),
        }
    }
}

impl Intersector for MeshBvh {
    fn closest_hit(&self, ray: &Ray, _mask: u32) -> Option<Hit> {
        if !ray_is_valid(ray) {
            return None;
        }
        let r = RayPre::new(ray.origin, ray.direction);
        self.traverse::<false>(&r, ray.tmin, ray.tmax).map(|h| self.local_to_hit(h))
    }

    fn occluded(&self, ray: &Ray, _mask: u32) -> bool {
        if !ray_is_valid(ray) {
            return false;
        }
        let r = RayPre::new(ray.origin, ray.direction);
        self.traverse::<true>(&r, ray.tmin, ray.tmax).is_some()
    }
}
