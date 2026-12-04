//! Cutaways on the CPU tracer: every ray query skips the surface of a cut part inside an enabled cutaway's removed
//! volume and goes on past it, and draws the cut face (the cap) of a closed part where the volume's boundary passes
//! through the part's inside.
//!
//! A cap is returned as an ordinary `Hit` of the cut part: `prim` is `CAP_PRIM | cut << 1 | flip`, `u` and `v` are 0,
//! and `ng` holds the world point on the boundary (the geometry layer turns it back into a point and a normal).

use std::collections::HashMap;
use std::ops::Deref;
use std::sync::Arc;

use fsh_accel::{Hit, Instance, Intersector, Scene, MASK_ALL};
use fsh_core::{orthonormal_basis, Aabb, Ray, Transform, Vec3};
use fsh_materials::{Bsdf, HitContext, Optics};
use fsh_scene::{CapMode, CutawayShape, Mesh, RenderCutaway, RenderSnapshot, SurfaceParams};

use crate::fibres::FibredScene;
use crate::geometry::{surface_inputs, CachedMesh, Geometry, InstanceData, SurfacePoint};

/// First `prim` number of a cap hit; caps use `CAP_PRIM..2 * CAP_PRIM` only.
pub(crate) const CAP_PRIM: u32 = 1 << 30;
/// Most removed surfaces one query steps past before it gives up and reports no hit.
const MAX_CUT_SKIPS: u32 = 64;

/// True when a hit's `prim` marks a cap.
#[inline]
pub(crate) fn is_cap(prim: u32) -> bool {
    (CAP_PRIM..CAP_PRIM << 1).contains(&prim)
}

struct Cut {
    transform: Transform,
    shape: CutawayShape,
    invert: bool,
    colour: Option<InstanceData>,
    capped: Vec<u32>,
    capped_bounds: Aabb,
}

struct Solo {
    scene: Scene,
    accel: u32,
    mask: u32,
    bounds: Aabb,
}

type Span = (f32, f32);

impl Cut {
    fn local(&self, p: Vec3) -> Vec3 {
        self.transform.inv.transform_point(p)
    }

    fn removes(&self, p: Vec3) -> bool {
        cutaway_removes(self.shape, self.invert, self.local(p))
    }

    /// Parts of the ray's whole line (in its own t) the cut removes.
    fn removed(&self, ray: &Ray) -> [Option<Span>; 2] {
        cutaway_spans(self.shape, self.invert, self.local(ray.origin), self.transform.inv.transform_vector(ray.direction))
    }

    /// Unit world normal of the boundary at world point `p` on it.
    fn normal(&self, p: Vec3) -> Vec3 {
        let l = self.local(p);
        let n = match self.shape {
            CutawayShape::Plane => Vec3::Z,
            CutawayShape::Box { size } => {
                let r = [l.x.abs() / size.x, l.y.abs() / size.y, l.z.abs() / size.z];
                if r[0] >= r[1] && r[0] >= r[2] {
                    Vec3::new(l.x.signum(), 0.0, 0.0)
                } else if r[1] >= r[2] {
                    Vec3::new(0.0, l.y.signum(), 0.0)
                } else {
                    Vec3::new(0.0, 0.0, l.z.signum())
                }
            }
            CutawayShape::Sphere { .. } => l,
            CutawayShape::Cylinder { radius, height } => {
                let rho = (l.x * l.x + l.z * l.z).sqrt();
                if (l.y.abs() - 0.5 * height).abs() < (rho - radius).abs() {
                    Vec3::new(0.0, l.y.signum(), 0.0)
                } else {
                    Vec3::new(l.x, 0.0, l.z)
                }
            }
        };
        self.transform.normal(n).try_normalize().filter(|v| v.is_finite()).unwrap_or(Vec3::Z)
    }
}

/// Reference rule: true when a cutaway of `shape` removes the point `p` given in the cutaway's own space (its inside,
/// or its outside when `invert`; a plane removes local z > 0).
pub fn cutaway_removes(shape: CutawayShape, invert: bool, p: Vec3) -> bool {
    inside(shape, p) != invert
}

/// Reference rule: the parameter spans `(start, end)` of the whole line `o + t d` (cutaway space, `d` not normalised)
/// that a cutaway removes, at most two (an inverted shape removes both sides); unbounded ends are infinite. A ray
/// leaving a span at `end` crosses the boundary where a cap may be drawn.
pub fn cutaway_spans(shape: CutawayShape, invert: bool, o: Vec3, d: Vec3) -> [Option<(f32, f32)>; 2] {
    let span = shape_span(shape, o, d);
    if !invert {
        return [span, None];
    }
    match span {
        None => [Some((f32::NEG_INFINITY, f32::INFINITY)), None],
        Some((a, b)) => [
            (a > f32::NEG_INFINITY).then_some((f32::NEG_INFINITY, a)),
            (b < f32::INFINITY).then_some((b, f32::INFINITY)),
        ],
    }
}

fn inside(shape: CutawayShape, p: Vec3) -> bool {
    match shape {
        CutawayShape::Plane => p.z > 0.0,
        CutawayShape::Box { size } => p.x.abs() < 0.5 * size.x && p.y.abs() < 0.5 * size.y && p.z.abs() < 0.5 * size.z,
        CutawayShape::Sphere { radius } => p.dot(p) < radius * radius,
        CutawayShape::Cylinder { radius, height } => p.y.abs() < 0.5 * height && p.x * p.x + p.z * p.z < radius * radius,
    }
}

fn slab(o: f32, d: f32, half: f32, span: Span) -> Option<Span> {
    if d == 0.0 {
        return (o.abs() < half).then_some(span);
    }
    let (a, b) = ((-half - o) / d, (half - o) / d);
    let (a, b) = if a < b { (a, b) } else { (b, a) };
    let s = (span.0.max(a), span.1.min(b));
    (s.0 < s.1).then_some(s)
}

fn quadratic(a: f32, b: f32, c: f32) -> Option<Span> {
    if a == 0.0 {
        return (c < 0.0).then_some((f32::NEG_INFINITY, f32::INFINITY));
    }
    let disc = b * b - a * c;
    if disc.is_nan() || disc <= 0.0 {
        return None;
    }
    let s = disc.sqrt();
    Some(((-b - s) / a, (-b + s) / a))
}

/// The ray's span inside the shape (local origin `o`, local direction `d`), over the whole line.
fn shape_span(shape: CutawayShape, o: Vec3, d: Vec3) -> Option<Span> {
    let all = (f32::NEG_INFINITY, f32::INFINITY);
    let span = match shape {
        CutawayShape::Plane => {
            if d.z == 0.0 {
                (o.z > 0.0).then_some(all)
            } else {
                let t = -o.z / d.z;
                Some(if d.z > 0.0 { (t, f32::INFINITY) } else { (f32::NEG_INFINITY, t) })
            }
        }
        CutawayShape::Box { size } => {
            slab(o.x, d.x, 0.5 * size.x, all).and_then(|s| slab(o.y, d.y, 0.5 * size.y, s)).and_then(|s| slab(o.z, d.z, 0.5 * size.z, s))
        }
        CutawayShape::Sphere { radius } => quadratic(d.dot(d), o.dot(d), o.dot(o) - radius * radius),
        CutawayShape::Cylinder { radius, height } => {
            quadratic(d.x * d.x + d.z * d.z, o.x * d.x + o.z * d.z, o.x * o.x + o.z * o.z - radius * radius)
                .and_then(|s| slab(o.y, d.y, 0.5 * height, s))
        }
    };
    span.filter(|s| !s.0.is_nan() && !s.1.is_nan())
}

/// One id per corner, shared by corners closer than a millionth of the mesh's size (seams, split normals).
fn weld(positions: &[Vec3], bounds: Aabb) -> Vec<u32> {
    let eps = (1.0e-6 * bounds.diagonal().length()).max(1.0e-9);
    let cell = |p: Vec3| [(p.x / eps).floor() as i64, (p.y / eps).floor() as i64, (p.z / eps).floor() as i64];
    let mut grid: HashMap<[i64; 3], Vec<u32>> = HashMap::with_capacity(positions.len());
    let mut out = Vec::with_capacity(positions.len());
    for (i, p) in positions.iter().enumerate() {
        let c = cell(*p);
        let mut found = None;
        'search: for dx in -1..=1 {
            for dy in -1..=1 {
                for dz in -1..=1 {
                    let Some(list) = grid.get(&[c[0] + dx, c[1] + dy, c[2] + dz]) else { continue };
                    if let Some(&r) = list.iter().find(|&&r| (positions[r as usize] - *p).length() <= eps) {
                        found = Some(r);
                        break 'search;
                    }
                }
            }
        }
        out.push(found.unwrap_or_else(|| {
            grid.entry(c).or_default().push(i as u32);
            i as u32
        }));
    }
    out
}

/// True when the mesh is closed: with nearby corners welded, every edge is used as often in one direction as in the
/// other.
pub fn is_closed(mesh: &Mesh) -> bool {
    let weld = weld(&mesh.positions, mesh.bounds());
    let mut edges: HashMap<(u32, u32), i32> = HashMap::with_capacity(mesh.indices.len());
    for tri in mesh.indices.as_chunks::<3>().0 {
        let Some(v) = tri.iter().map(|&i| weld.get(i as usize).copied()).collect::<Option<Vec<u32>>>() else { return false };
        if v[0] == v[1] || v[1] == v[2] || v[2] == v[0] {
            continue;
        }
        for (a, b) in [(v[0], v[1]), (v[1], v[2]), (v[2], v[0])] {
            if a < b {
                *edges.entry((a, b)).or_insert(0) += 1;
            } else {
                *edges.entry((b, a)).or_insert(0) -= 1;
            }
        }
    }
    !edges.is_empty() && edges.values().all(|&c| c == 0)
}

/// True when instance `i` wears a thin-walled material: a sheet with no inside, so it gets no cap.
fn thin_walled(snap: &RenderSnapshot, i: u32) -> bool {
    let Some(inst) = snap.instances.get(i as usize) else { return false };
    let m = snap.materials.get(inst.material.index()).or_else(|| snap.materials.get(snap.default_material.index()));
    m.is_some_and(|m| m.params.geometry_thin_walled)
}

/// Thin-walled instances some capping cutaway cuts, in index order.
fn thin_targets(snap: &RenderSnapshot) -> Vec<u32> {
    let capping: Vec<&RenderCutaway> = snap.cutaways.iter().filter(|c| c.cap != CapMode::None).collect();
    if capping.is_empty() {
        return Vec::new();
    }
    (0..snap.instances.len() as u32).filter(|&i| capping.iter().any(|c| c.cuts(i)) && thin_walled(snap, i)).collect()
}

fn cap_inputs(cap: CapMode) -> Option<InstanceData> {
    let CapMode::Colour { colour } = cap else { return None };
    let inputs = surface_inputs(&SurfaceParams { base_color: colour, specular_weight: 0.0, ..SurfaceParams::default() }, None);
    Some(InstanceData {
        mesh: usize::MAX,
        inputs,
        optics: Optics::NONE,
        eta: Bsdf::relative_ior(&inputs, 1.0),
        transform: Transform::IDENTITY,
        rays: 0,
        program: None,
        tint: None,
        medium: crate::media::Medium::default(),
        edges: crate::edges::EdgeRounding::default(),
        motion: None,
    })
}

/// The scene's two-level BVH and its fibres with the snapshot's cutaways applied to every query (`Intersector`);
/// everything else reads through to the fibred scene.
pub(crate) struct CutScene {
    scene: FibredScene,
    source: Vec<RenderCutaway>,
    thin: Vec<u32>,
    cuts: Vec<Cut>,
    of: Vec<Vec<u32>>,
    solo: Vec<Option<Solo>>,
    closed: Vec<(Arc<Mesh>, bool)>,
}

impl Deref for CutScene {
    type Target = FibredScene;

    fn deref(&self) -> &FibredScene {
        &self.scene
    }
}

impl CutScene {
    /// Wraps `scene` (built from `snap`'s instances, caller ids being snapshot indices) with `snap`'s cutaways; mesh
    /// closedness found for `previous` is reused for unchanged meshes.
    pub(crate) fn new(scene: FibredScene, snap: &RenderSnapshot, meshes: &[CachedMesh], previous: Option<&CutScene>) -> Self {
        let mut out = Self {
            scene,
            source: snap.cutaways.clone(),
            thin: thin_targets(snap),
            cuts: Vec::new(),
            of: Vec::new(),
            solo: Vec::new(),
            closed: Vec::new(),
        };
        if snap.cutaways.is_empty() {
            return out;
        }
        let n = snap.instances.len();
        let mut accel = vec![None; n];
        for (k, inst) in out.scene.instances().iter().enumerate() {
            if let Some(slot) = accel.get_mut(inst.id() as usize) {
                *slot = Some(k as u32);
            }
        }
        out.of = vec![Vec::new(); n];
        out.solo = (0..n).map(|_| None).collect();
        let mut closed_of: HashMap<usize, bool> = HashMap::new();
        for c in &snap.cutaways {
            let finite = c.transform.m.m.iter().chain(c.transform.inv.m.iter()).all(|r| r.iter().all(|x| x.is_finite()));
            if !finite {
                continue;
            }
            let ci = out.cuts.len() as u32;
            let mut capped = Vec::new();
            for i in 0..n as u32 {
                if !c.cuts(i) {
                    continue;
                }
                out.of[i as usize].push(ci);
                if c.cap == CapMode::None {
                    continue;
                }
                let Some(k) = accel[i as usize] else { continue };
                let mi = snap.instances[i as usize].mesh.index();
                let Some(cm) = meshes.get(mi) else { continue };
                let closed = *closed_of.entry(mi).or_insert_with(|| {
                    let known = previous.and_then(|p| p.closed.iter().find(|(m, _)| Arc::ptr_eq(m, &cm.mesh)).map(|e| e.1));
                    known.unwrap_or_else(|| is_closed(&cm.mesh))
                });
                if !out.closed.iter().any(|(m, _)| Arc::ptr_eq(m, &cm.mesh)) {
                    out.closed.push((Arc::clone(&cm.mesh), closed));
                }
                if !closed || thin_walled(snap, i) {
                    continue;
                }
                if out.solo[i as usize].is_none() {
                    let inst = &out.scene.instances()[k as usize];
                    let one = Instance::new(Arc::clone(inst.mesh()), *inst.transform(), i, MASK_ALL).and_then(|a| Scene::new(vec![a]));
                    let Ok(scene) = one else { continue };
                    let b = inst.world_bounds();
                    let pad = 1.0e-4 * (1.0 + b.diagonal().length());
                    out.solo[i as usize] = Some(Solo { scene, accel: k, mask: inst.mask(), bounds: b.expand(pad) });
                }
                capped.push(i);
            }
            let capped_bounds = capped.iter().filter_map(|&i| out.solo[i as usize].as_ref()).fold(Aabb::EMPTY, |b, s| b.union(&s.bounds));
            out.cuts.push(Cut { transform: c.transform, shape: c.shape, invert: c.invert, colour: cap_inputs(c.cap), capped, capped_bounds });
        }
        out
    }

    /// True when the cutaways are the ones of `snap` and they cap the same parts (a material edit can make a part
    /// thin-walled).
    pub(crate) fn same_cuts(&self, snap: &RenderSnapshot) -> bool {
        self.source == snap.cutaways && self.thin == thin_targets(snap)
    }

    fn removed(&self, instance: u32, p: Vec3, except: Option<u32>) -> bool {
        self.of.get(instance as usize).is_some_and(|l| l.iter().any(|&c| Some(c) != except && self.cuts[c as usize].removes(p)))
    }

    /// The nearest cap in front of `end`, as a hit.
    fn cap(&self, ray: &Ray, mask: u32, end: f32) -> Option<Hit> {
        let mut best: Option<(f32, f32, u32, u32)> = None;
        let mut segment = *ray;
        segment.tmax = end;
        for (ci, c) in self.cuts.iter().enumerate() {
            if c.capped.is_empty() || c.capped_bounds.intersect_ray(&segment).is_none() {
                continue;
            }
            for (_, b) in c.removed(ray).into_iter().flatten() {
                if b <= ray.tmin || b >= end || best.is_some_and(|x| b > x.0) {
                    continue;
                }
                let p = ray.at(b);
                for &i in &c.capped {
                    let Some(solo) = self.solo.get(i as usize).and_then(Option::as_ref) else { continue };
                    if solo.mask & mask == 0 || !solo.bounds.contains(p) || self.removed(i, p, Some(ci as u32)) {
                        continue;
                    }
                    let mut q = *ray;
                    q.tmin = b;
                    q.tmax = f32::INFINITY;
                    let Some(back) = solo.scene.closest_hit(&q, MASK_ALL) else { continue };
                    if back.ng.dot(ray.direction) <= 0.0 {
                        continue;
                    }
                    if best.is_none_or(|x| b < x.0 || (b == x.0 && back.t < x.1)) {
                        best = Some((b, back.t, ci as u32, i));
                    }
                }
            }
        }
        let (t, _, ci, i) = best?;
        let p = ray.at(t);
        let flip = u32::from(self.cuts[ci as usize].normal(p).dot(ray.direction) > 0.0);
        let accel = self.solo[i as usize].as_ref()?.accel;
        Some(Hit { t, instance: accel, instance_id: i, prim: CAP_PRIM | ci << 1 | flip, u: 0.0, v: 0.0, ng: p })
    }

    fn cut_hit(&self, ray: &Ray, mask: u32) -> Option<Hit> {
        let mut r = *ray;
        let mut kept = None;
        let mut end = ray.tmax;
        for _ in 0..MAX_CUT_SKIPS {
            match self.scene.closest_hit(&r, mask) {
                Some(h) if self.removed(h.instance_id, ray.at(h.t), None) => {
                    r.tmin = h.t;
                    end = h.t;
                }
                Some(h) => {
                    end = h.t;
                    kept = Some(h);
                    break;
                }
                None => {
                    end = ray.tmax;
                    break;
                }
            }
        }
        self.cap(ray, mask, end).or(kept)
    }
}

impl Intersector for CutScene {
    fn closest_hit(&self, ray: &Ray, mask: u32) -> Option<Hit> {
        if self.cuts.is_empty() {
            return self.scene.closest_hit(ray, mask);
        }
        self.cut_hit(ray, mask)
    }

    fn occluded(&self, ray: &Ray, mask: u32) -> bool {
        if self.cuts.is_empty() {
            return self.scene.occluded(ray, mask);
        }
        self.scene.occluded(ray, mask) && self.cut_hit(ray, mask).is_some()
    }
}

impl Geometry {
    /// The flat-colour material of a cap whose cutaway caps in a colour; `None` for every other hit.
    pub(crate) fn cap_instance(&self, hit: &Hit) -> Option<&InstanceData> {
        if !is_cap(hit.prim) {
            return None;
        }
        self.scene.cuts.get(((hit.prim - CAP_PRIM) >> 1) as usize)?.colour.as_ref()
    }

    /// Point and normal of a cap hit (the normal faces where the ray came from); `None` for every other hit.
    pub(crate) fn cap_surface(&self, hit: &Hit) -> Option<SurfacePoint> {
        if !is_cap(hit.prim) {
            return None;
        }
        let code = hit.prim - CAP_PRIM;
        let cut = self.scene.cuts.get((code >> 1) as usize)?;
        let p = hit.ng;
        let n = if code & 1 == 1 { -cut.normal(p) } else { cut.normal(p) };
        Some(SurfacePoint { p, ng: n, ns: n })
    }

    /// What a material program reads on a cap of snapshot instance `instance`: the point in world and object space,
    /// the cap normal, no uv sets and a frame around the normal.
    pub(crate) fn cap_context(&self, instance: u32, p: Vec3, ng: Vec3, ns: Vec3, footprint: f32) -> Option<HitContext> {
        let inst = self.instances.get(instance as usize)?;
        let to_object = inst.transform.inverse();
        let n_object = to_object.normal(ng).try_normalize().filter(|v| v.is_finite()).unwrap_or(Vec3::Z);
        let (dpdu, dpdv) = orthonormal_basis(ns);
        let (dpdu_object, dpdv_object) = orthonormal_basis(n_object);
        Some(HitContext { p, p_object: to_object.point(p), ng, ns, n_object, footprint, dpdu, dpdv, dpdu_object, dpdv_object, ..HitContext::default() })
    }
}
