use fsh_core::{Aabb, Ray, Vec3};

use crate::build::{self, Node, PrimRef, STACK};
use crate::error::{AccelError, Result};
use crate::tri::RayPre;

/// Most segments stored in one curve BVH leaf.
pub const MAX_LEAF_SEGMENTS: usize = 4;

/// Most segments of a polyline kept together as one reference of the tree.
const WHOLE_SEGMENTS: usize = 9;

const NO_SLOT: u32 = u32::MAX;

/// One round piece of a fibre: a truncated cone from `p0` (radius `r0`) to `p1` (radius `r1`), without end caps.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CurveSegment {
    /// Start of the axis (toward the root).
    pub p0: Vec3,
    /// Radius at `p0`.
    pub r0: f32,
    /// End of the axis (toward the tip).
    pub p1: Vec3,
    /// Radius at `p1`.
    pub r1: f32,
}

/// Where a ray met a segment.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SegmentHit {
    /// Ray parameter.
    pub t: f32,
    /// Position along the axis, 0 at `p0` to 1 at `p1`.
    pub along: f32,
    /// Position across the fibre as the ray sees it, -1..1 (0 through the axis); the sign follows
    /// `axis x direction`.
    pub across: f32,
    /// Unit outward direction from the axis to the hit point, perpendicular to the axis.
    pub normal: Vec3,
}

impl CurveSegment {
    /// True when the segment has a finite, non-zero axis and finite, non-negative radii with one above zero.
    pub fn is_valid(&self) -> bool {
        let a = self.p1 - self.p0;
        self.p0.is_finite()
            && self.p1.is_finite()
            && self.r0.is_finite()
            && self.r1.is_finite()
            && self.r0 >= 0.0
            && self.r1 >= 0.0
            && self.r0.max(self.r1) > 0.0
            && a.length_squared() > 0.0
            && a.length_squared().is_finite()
    }

    /// Bounds of the segment with its thickness.
    pub fn bounds(&self) -> Aabb {
        let e0 = Vec3::splat(self.r0);
        let e1 = Vec3::splat(self.r1);
        Aabb { min: (self.p0 - e0).min(self.p1 - e1), max: (self.p0 + e0).max(self.p1 + e1) }
    }

    /// Radius at `along` (0..1).
    pub fn radius(&self, along: f32) -> f32 {
        self.r0 + (self.r1 - self.r0) * along
    }

    /// Point on the axis at `along` (0..1).
    pub fn axis_point(&self, along: f32) -> Vec3 {
        self.p0 + (self.p1 - self.p0) * along
    }

    /// First entering hit of the ray `o + t d` with `tmin < t < tmax` on the cone's side wall. The quadric
    /// `|q|^2 = (r0 + k s)^2` (s the distance along the axis, q the offset from it, k the radius slope) is solved in
    /// double precision after moving the origin to the ray's closest approach to the segment's middle, so a fibre far
    /// from the origin keeps its precision. Only points where the ray enters the wall count: a ray starting inside the
    /// fibre (a ray leaving a fibre hit through it) passes out freely.
    pub fn intersect(&self, o: Vec3, d: Vec3, tmin: f32, tmax: f32) -> Option<SegmentHit> {
        let v = |x: Vec3| [x.x as f64, x.y as f64, x.z as f64];
        let dot = |a: [f64; 3], b: [f64; 3]| a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
        let (p0, p1, d) = (v(self.p0), v(self.p1), v(d));
        let a = [p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]];
        let len = dot(a, a).sqrt();
        if len <= 0.0 || !len.is_finite() {
            return None;
        }
        let w = [a[0] / len, a[1] / len, a[2] / len];
        let (r0, r1) = (self.r0 as f64, self.r1 as f64);
        let k = (r1 - r0) / len;
        let dd = dot(d, d);
        if dd <= 0.0 {
            return None;
        }
        let o = v(o);
        let mid = [p0[0] + 0.5 * a[0] - o[0], p0[1] + 0.5 * a[1] - o[1], p0[2] + 0.5 * a[2] - o[2]];
        let tc = dot(mid, d) / dd;
        let oc = [o[0] + d[0] * tc - p0[0], o[1] + d[1] * tc - p0[1], o[2] + d[2] * tc - p0[2]];
        let dw = dot(d, w);
        let ow = dot(oc, w);
        let ro = r0 + k * ow;
        let qa = dd - dw * dw * (1.0 + k * k);
        if qa <= dd * 1.0e-12 {
            return None;
        }
        let qb = dot(oc, d) - ow * dw - ro * k * dw;
        let qc = dot(oc, oc) - ow * ow - ro * ro;
        let disc = qb * qb - qa * qc;
        if disc < 0.0 {
            return None;
        }
        let sq = disc.sqrt();
        for root in [(-qb - sq) / qa, (-qb + sq) / qa] {
            let t = root + tc;
            if t <= tmin as f64 || t >= tmax as f64 {
                continue;
            }
            let s = ow + root * dw;
            if !(0.0..=len).contains(&s) {
                continue;
            }
            let r = r0 + k * s;
            if r <= 0.0 {
                continue;
            }
            let q = [oc[0] + d[0] * root - s * w[0], oc[1] + d[1] * root - s * w[1], oc[2] + d[2] * root - s * w[2]];
            let ql = dot(q, q).sqrt();
            if ql <= 0.0 {
                continue;
            }
            if dot(q, d) / ql - k * dw >= 0.0 {
                continue;
            }
            let n = [q[0] / ql, q[1] / ql, q[2] / ql];
            let b = [w[1] * d[2] - w[2] * d[1], w[2] * d[0] - w[0] * d[2], w[0] * d[1] - w[1] * d[0]];
            let bl = dot(b, b).sqrt();
            let across = if bl > 0.0 { (dot(n, b) / bl).clamp(-1.0, 1.0) } else { 0.0 };
            let t = t as f32;
            if t <= tmin || t >= tmax {
                continue;
            }
            return Some(SegmentHit {
                t,
                along: (s / len) as f32,
                across: across as f32,
                normal: Vec3::new(n[0] as f32, n[1] as f32, n[2] as f32),
            });
        }
        None
    }
}

/// A hit in a curve BVH: the source segment and where on it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct CurveHit {
    /// Source segment index.
    pub segment: u32,
    /// Where the ray met it.
    pub hit: SegmentHit,
}

/// Bottom-level BVH over round segments (fibres), holding its own copy of the segments in leaf order.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct CurveBvh {
    nodes: Vec<Node>,
    segs: Vec<CurveSegment>,
    ids: Vec<u32>,
    slots: Vec<u32>,
    bounds: Aabb,
    depth: u32,
}

impl CurveBvh {
    /// Builds over segments; invalid ones (see `CurveSegment::is_valid`) are skipped.
    pub fn build(segments: &[CurveSegment]) -> Result<Self> {
        if segments.len() >= NO_SLOT as usize {
            return Err(AccelError::TooLarge(segments.len()));
        }
        let mut refs: Vec<PrimRef> = segments
            .iter()
            .enumerate()
            .filter(|(_, s)| s.is_valid())
            .map(|(i, s)| PrimRef::new(s.bounds(), i as u32))
            .collect();
        let built = build::build(&mut refs, MAX_LEAF_SEGMENTS);
        let segs: Vec<CurveSegment> = refs.iter().map(|r| segments[r.id as usize]).collect();
        let ids: Vec<u32> = refs.iter().map(|r| r.id).collect();
        let mut slots = vec![NO_SLOT; segments.len()];
        for (s, &id) in ids.iter().enumerate() {
            slots[id as usize] = s as u32;
        }
        let bounds = built.nodes.first().map_or(Aabb::EMPTY, Node::bounds);
        Ok(Self { nodes: built.nodes, segs, ids, slots, bounds, depth: built.depth })
    }

    /// Builds over polylines that share a point count: polyline k owns `points[k * per .. (k + 1) * per]`, and point j
    /// of each has radius `radius(j)`. Segment `k * (per - 1) + j` joins points j and j + 1 of polyline k. Short
    /// polylines (fur) make one reference each, their segments tested together, which needs far fewer nodes; past
    /// `WHOLE_SEGMENTS` a polyline's box is mostly empty, so long ones (hair) make one reference per segment. What has
    /// no valid segment is left out.
    pub fn from_polylines(points: &[Vec3], per: usize, radius: impl Fn(usize) -> f32) -> Result<Self> {
        Self::from_polylines_with(points, per, |_, j| radius(j))
    }

    /// `from_polylines` with a radius per point of each polyline: `radius(k, j)` for point j of polyline k.
    pub fn from_polylines_with(points: &[Vec3], per: usize, radius: impl Fn(usize, usize) -> f32) -> Result<Self> {
        if per < 2 {
            return Self::build(&[]);
        }
        let n = per - 1;
        let lines = points.len() / per;
        if lines * n >= NO_SLOT as usize {
            return Err(AccelError::TooLarge(lines * n));
        }
        let mut src = Vec::with_capacity(lines * n);
        for (k, line) in points.chunks_exact(per).enumerate() {
            for j in 0..n {
                src.push(CurveSegment { p0: line[j], r0: radius(k, j), p1: line[j + 1], r1: radius(k, j + 1) });
            }
        }
        if n > WHOLE_SEGMENTS {
            return Self::build(&src);
        }
        let mut refs: Vec<PrimRef> = src
            .chunks_exact(n)
            .enumerate()
            .filter_map(|(k, s)| {
                let b = s.iter().filter(|s| s.is_valid()).fold(Aabb::EMPTY, |b, s| b.union(&s.bounds()));
                (!b.is_empty()).then(|| PrimRef::new(b, k as u32))
            })
            .collect();
        let mut built = build::build(&mut refs, 1);
        for node in built.nodes.iter_mut().filter(|x| x.meta != 0) {
            node.data *= n as u32;
            node.meta *= n as u32;
        }
        let mut segs = Vec::with_capacity(refs.len() * n);
        let mut ids = Vec::with_capacity(refs.len() * n);
        for r in &refs {
            for j in 0..n {
                let id = r.id as usize * n + j;
                segs.push(src[id]);
                ids.push(id as u32);
            }
        }
        let mut slots = vec![NO_SLOT; src.len()];
        for (s, &id) in ids.iter().enumerate() {
            slots[id as usize] = s as u32;
        }
        let bounds = built.nodes.first().map_or(Aabb::EMPTY, Node::bounds);
        Ok(Self { nodes: built.nodes, segs, ids, slots, bounds, depth: built.depth })
    }

    /// Segments in the source list.
    pub fn source_segment_count(&self) -> usize {
        self.slots.len()
    }

    /// Segments stored in the tree.
    pub fn segment_count(&self) -> usize {
        self.segs.len()
    }

    /// True when the tree holds no segment.
    pub fn is_empty(&self) -> bool {
        self.segs.is_empty()
    }

    /// Number of BVH nodes.
    pub fn node_count(&self) -> usize {
        self.nodes.len()
    }

    /// Depth of the deepest leaf (root is 1, empty tree is 0).
    pub fn depth(&self) -> u32 {
        self.depth
    }

    /// Bounds in object space.
    pub fn bounds(&self) -> Aabb {
        self.bounds
    }

    /// Approximate heap memory held, in bytes.
    pub fn memory_bytes(&self) -> usize {
        self.nodes.len() * std::mem::size_of::<Node>()
            + self.segs.len() * std::mem::size_of::<CurveSegment>()
            + (self.ids.len() + self.slots.len()) * 4
    }

    /// The tree flattened for a GPU: nodes as stored (interior `data` is the right child, a leaf's `data` its first
    /// slot and `meta` its segment count), the segments in slot order and the source segment of each slot.
    pub fn gpu_export(&self) -> crate::gpu::GpuCurves {
        crate::gpu::GpuCurves {
            nodes: self.nodes.iter().map(|n| crate::gpu::GpuNode { min: n.min, data: n.data, max: n.max, meta: n.meta }).collect(),
            segments: self.segs.clone(),
            ids: self.ids.clone(),
            depth: self.depth,
        }
    }

    /// Source segment `id`, or `None` when it was skipped or is out of range.
    pub fn segment(&self, id: u32) -> Option<CurveSegment> {
        let s = *self.slots.get(id as usize)?;
        self.segs.get(s as usize).copied()
    }

    pub(crate) fn traverse<const ANY: bool>(&self, o: Vec3, d: Vec3, tmin: f32, tmax: f32) -> Option<CurveHit> {
        let nodes = &self.nodes[..];
        let root = nodes.first()?;
        let r = RayPre::new(o, d);
        if r.slab(root, tmin, tmax) == f32::INFINITY {
            return None;
        }
        let mut best: Option<CurveHit> = None;
        let mut tmax = tmax;
        let mut stack = [(0u32, 0f32); STACK];
        let mut sp = 0usize;
        let mut node = 0usize;
        loop {
            let n = &nodes[node];
            if n.meta != 0 {
                let start = n.data as usize;
                let end = start + n.meta as usize;
                for (k, seg) in self.segs[start..end].iter().enumerate() {
                    if let Some(h) = seg.intersect(o, d, tmin, tmax) {
                        tmax = h.t;
                        best = Some(CurveHit { segment: self.ids[start + k], hit: h });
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

    /// Nearest entering hit of `ray` in object space.
    pub fn closest(&self, ray: &Ray) -> Option<CurveHit> {
        crate::scene::ray_is_valid(ray).then(|| self.traverse::<false>(ray.origin, ray.direction, ray.tmin, ray.tmax)).flatten()
    }

    /// True when `ray` enters any segment in object space.
    pub fn any(&self, ray: &Ray) -> bool {
        crate::scene::ray_is_valid(ray) && self.traverse::<true>(ray.origin, ray.direction, ray.tmin, ray.tmax).is_some()
    }
}
