//! The geometry block of `tables`: the snapshot's cutaways (shape, placement, cap, which instances each cuts and
//! caps) and the rounded-edge radius of every material record, read by `cutaway.wgsl` and `edges.wgsl`.
//!
//! Layout, every offset relative to the block start G (`Frame.geometry`) and stored as an exact float:
//!
//! ```text
//! G + 0   header, 8 floats: [version 1, cut_count, cut_offset, instance_offset, edge_offset (0 = none), instance_count, 0, 0]
//! cut records, 32 floats each:
//!         [inv row 0 (4), inv row 1 (4), inv row 2 (4),
//!          shape (0 plane, 1 box, 2 sphere, 3 cylinder), invert (0|1), cap (0 none, 1 part material, 2 colour), capped_count,
//!          size x / radius, size y / height, size z, capped_offset,
//!          colour r, g, b, specular weight, capped bounds min (3), eta, capped bounds max (3), 0]
//! capped lists: GPU instance indices, snapshot order
//! instance records, 8 floats per GPU instance: [cut bits 0..15, cut bits 16..31, padded world bounds min (3), max (3)]
//! edge records, 2 floats per material record: [radius (0 = off), round into other parts (0|1)]
//! ```

use std::sync::Arc;

use fsh_accel::Scene;
use fsh_core::{Aabb, Transform};
use fsh_render_cpu::{is_closed, surface_inputs, surface_optics};
use fsh_scene::{CapMode, CutawayShape, Mesh, RenderCutaway, RenderSnapshot, SurfaceParams};

use crate::layout::NONE;

/// Version word of the block.
pub const GEO_VERSION: f32 = 1.0;
/// Floats of the header.
pub const GEO_HEADER: usize = 8;
/// Floats of one cut record.
pub const CUT_FLOATS: usize = 32;
/// Floats of one instance record.
pub const GEO_INSTANCE_FLOATS: usize = 8;
/// Floats of one edge record.
pub const EDGE_FLOATS: usize = 2;
/// Most cutaways the kernel tracks (two 16-bit words per instance); a snapshot with more is refused.
pub const MAX_GPU_CUTAWAYS: usize = 32;
/// Shape codes.
pub const SHAPE_PLANE: f32 = 0.0;
/// Shape codes.
pub const SHAPE_BOX: f32 = 1.0;
/// Shape codes.
pub const SHAPE_SPHERE: f32 = 2.0;
/// Shape codes.
pub const SHAPE_CYLINDER: f32 = 3.0;
/// Cap codes.
pub const CAP_NONE: f32 = 0.0;
/// Cap codes.
pub const CAP_PART: f32 = 1.0;
/// Cap codes.
pub const CAP_COLOUR: f32 = 2.0;

/// The geometry block as last appended, with the closed-mesh answers kept across rebuilds.
#[derive(Clone)]
pub struct GeoBlock {
    /// Float offset of the block in `tables`, `NONE` when the scene has neither cutaways nor rounded edges.
    pub offset: u32,
    /// Cut records written (the kernel's cutaway code runs when above 0).
    pub cuts: u32,
    /// Some part wears a material that rounds edges (the kernel's edge code runs).
    pub edges: bool,
    closed: Vec<(Arc<Mesh>, bool)>,
}

impl Default for GeoBlock {
    fn default() -> Self {
        Self { offset: NONE, cuts: 0, edges: false, closed: Vec::new() }
    }
}

fn finite(t: &Transform) -> bool {
    t.m.m.iter().chain(t.inv.m.iter()).all(|r| r.iter().all(|x| x.is_finite()))
}

/// The cutaways the CPU tracer applies (those with a finite placement), in snapshot order.
pub fn usable_cutaways(snap: &RenderSnapshot) -> impl Iterator<Item = &RenderCutaway> {
    snap.cutaways.iter().filter(|c| finite(&c.transform))
}

fn instance_params(snap: &RenderSnapshot, i: usize) -> Option<&SurfaceParams> {
    let inst = snap.instances.get(i)?;
    let m = snap.materials.get(inst.material.index()).or_else(|| snap.materials.get(snap.default_material.index()))?;
    Some(&m.params)
}

fn edge_radius(p: &SurfaceParams) -> f32 {
    if p.edge_radius.is_finite() && p.edge_radius > 0.0 {
        p.edge_radius
    } else {
        0.0
    }
}

/// Why the GPU cannot draw the snapshot's cutaways as the CPU does, or `None` when it can.
pub fn cutaway_refusal(snap: &RenderSnapshot) -> Option<String> {
    let n = usable_cutaways(snap).count();
    if n > MAX_GPU_CUTAWAYS {
        return Some(format!("the scene has {n} cutaways and the GPU engine tracks at most {MAX_GPU_CUTAWAYS}"));
    }
    for c in usable_cutaways(snap) {
        if !matches!(c.cap, CapMode::Colour { .. }) {
            continue;
        }
        let film = (0..snap.instances.len())
            .filter(|&i| c.cuts(i as u32))
            .filter_map(|i| instance_params(snap, i))
            .any(|p| surface_optics(p).film_weight > 0.0);
        if film {
            return Some("a cutaway caps a part with a thin film in a flat colour, which only the CPU engine draws".into());
        }
    }
    None
}

/// Why the GPU cannot round the snapshot's edges as the CPU does, or `None` when it can.
pub fn edges_refusal(snap: &RenderSnapshot) -> Option<String> {
    fsh_render_cpu::edges::rounded_material(snap)?;
    let capping: Vec<&RenderCutaway> = usable_cutaways(snap).filter(|c| c.cap != CapMode::None).collect();
    let capped = |i: usize| capping.iter().any(|c| c.cuts(i as u32));
    let any_capped = (0..snap.instances.len()).any(capped);
    (0..snap.instances.len()).find_map(|i| {
        let p = instance_params(snap, i)?;
        let rounds = edge_radius(p) > 0.0 && (capped(i) || (p.edge_other_parts && any_capped));
        let m = snap.materials.get(snap.instances[i].material.index()).or_else(|| snap.materials.get(snap.default_material.index()))?;
        rounds.then(|| format!("material \"{}\" rounds edges next to cutaway caps, which only the CPU engine renders", m.name))
    })
}

fn push_bounds(out: &mut Vec<f32>, b: &Aabb) {
    out.extend_from_slice(&[b.min.x, b.min.y, b.min.z, b.max.x, b.max.y, b.max.z]);
}

impl GeoBlock {
    fn closed(&mut self, mesh: &Arc<Mesh>, previous: &[(Arc<Mesh>, bool)]) -> bool {
        if let Some((_, c)) = self.closed.iter().find(|(m, _)| Arc::ptr_eq(m, mesh)) {
            return *c;
        }
        let c = previous.iter().find(|(m, _)| Arc::ptr_eq(m, mesh)).map_or_else(|| is_closed(mesh), |e| e.1);
        self.closed.push((Arc::clone(mesh), c));
        c
    }

    /// Appends the block for `snap` to `tables` (`accel` the scene the GPU records came from, `ids` the snapshot index
    /// of each of its instances, `materials` the number of material records) and remembers its offset; appends
    /// nothing and sets the offset to `NONE` when the scene has no cutaway and no rounded edge.
    pub fn append(&mut self, snap: &RenderSnapshot, accel: &Scene, ids: &[u32], materials: usize, tables: &mut Vec<f32>) {
        let previous = std::mem::take(&mut self.closed);
        let cuts: Vec<&RenderCutaway> = usable_cutaways(snap).take(MAX_GPU_CUTAWAYS).collect();
        let edges = fsh_render_cpu::edges::rounded_material(snap).is_some();
        self.cuts = cuts.len() as u32;
        self.edges = edges;
        if cuts.is_empty() && !edges {
            self.offset = NONE;
            return;
        }
        let n = accel.instances().len();
        let mut bits = vec![0u32; n];
        let mut bounds = vec![Aabb::EMPTY; n];
        let mut records: Vec<f32> = Vec::with_capacity(cuts.len() * CUT_FLOATS);
        let mut lists: Vec<Vec<u32>> = Vec::with_capacity(cuts.len());
        for (ci, c) in cuts.iter().enumerate() {
            let mut capped = Vec::new();
            let mut capped_bounds = Aabb::EMPTY;
            for (g, inst) in accel.instances().iter().enumerate() {
                let i = ids.get(g).copied().unwrap_or(inst.id());
                if !c.cuts(i) {
                    continue;
                }
                bits[g] |= 1 << ci;
                if c.cap == CapMode::None {
                    continue;
                }
                let Some(mesh) = snap.instances.get(i as usize).and_then(|s| snap.meshes.get(s.mesh.index())) else { continue };
                if !self.closed(mesh, &previous) || instance_params(snap, i as usize).is_some_and(|p| p.geometry_thin_walled) {
                    continue;
                }
                let b = inst.world_bounds();
                let b = b.expand(1.0e-4 * (1.0 + b.diagonal().length()));
                bounds[g] = b;
                capped_bounds = capped_bounds.union(&b);
                capped.push(g as u32);
            }
            let inv = c.transform.inv.m;
            for row in inv.iter().take(3) {
                records.extend_from_slice(row);
            }
            let (shape, size) = match c.shape {
                CutawayShape::Plane => (SHAPE_PLANE, [0.0; 3]),
                CutawayShape::Box { size } => (SHAPE_BOX, [size.x, size.y, size.z]),
                CutawayShape::Sphere { radius } => (SHAPE_SPHERE, [radius, 0.0, 0.0]),
                CutawayShape::Cylinder { radius, height } => (SHAPE_CYLINDER, [radius, height, 0.0]),
            };
            let (cap, colour, weight, eta) = match c.cap {
                CapMode::None => (CAP_NONE, [0.0; 3], 0.0, 0.0),
                CapMode::PartMaterial => (CAP_PART, [0.0; 3], 0.0, 0.0),
                CapMode::Colour { colour } => {
                    let s = surface_inputs(&SurfaceParams { base_color: colour, specular_weight: 0.0, ..SurfaceParams::default() }, None);
                    (CAP_COLOUR, s.base_color.to_array(), s.specular_weight, fsh_materials::Bsdf::relative_ior(&s, 1.0))
                }
            };
            records.extend_from_slice(&[shape, f32::from(u8::from(c.invert)), cap, capped.len() as f32]);
            records.extend_from_slice(&size);
            records.push(0.0);
            records.extend_from_slice(&colour);
            records.push(weight);
            let b = if capped.is_empty() { Aabb { min: fsh_core::Vec3::ZERO, max: fsh_core::Vec3::ZERO } } else { capped_bounds };
            records.extend_from_slice(&[b.min.x, b.min.y, b.min.z, eta, b.max.x, b.max.y, b.max.z, 0.0]);
            lists.push(capped);
        }
        let cut_offset = GEO_HEADER;
        let mut list_offset = cut_offset + records.len();
        for (ci, l) in lists.iter().enumerate() {
            records[ci * CUT_FLOATS + 19] = list_offset as f32;
            list_offset += l.len();
        }
        let instance_offset = list_offset;
        let edge_offset = if edges { instance_offset + n * GEO_INSTANCE_FLOATS } else { 0 };
        let start = tables.len();
        tables.extend_from_slice(&[GEO_VERSION, cuts.len() as f32, cut_offset as f32, instance_offset as f32, edge_offset as f32, n as f32, 0.0, 0.0]);
        tables.extend_from_slice(&records);
        for l in &lists {
            tables.extend(l.iter().map(|&g| g as f32));
        }
        for (g, b) in bounds.iter().enumerate() {
            tables.extend_from_slice(&[(bits[g] & 0xffff) as f32, (bits[g] >> 16) as f32]);
            if b.is_empty() {
                tables.extend_from_slice(&[0.0; 6]);
            } else {
                push_bounds(tables, b);
            }
        }
        if edges {
            for k in 0..materials {
                let p = snap.materials.get(k).map(|m| &m.params);
                tables.extend_from_slice(&[p.map_or(0.0, edge_radius), f32::from(u8::from(p.is_some_and(|p| p.edge_other_parts)))]);
            }
        }
        self.offset = start as u32;
    }
}
