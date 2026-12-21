//! The fibre block of `tables`: grown fibres and authored strands as curve BVHs per instance, the hair and fibre BSDF's
//! inputs, roots and strand colours, read by `fibres.wgsl`.
//!
//! Layout from the block start F (`Frame.fibres`). Every stored number is a count or an index below 2^24, kept as an
//! exact float; the kernel derives the section offsets from the counts:
//!
//! ```text
//! F + 0   header, 8 floats: [version 1, layer_count, node_count, slot_count, root_count, point_count, 0, 0]
//! layer records, 20 floats each:
//!         [GPU instance, root node, first slot, segments per fibre, first root (-1 none), first point (-1 none),
//!          own colour (0|1), roughness, own r, g, b, radial roughness,
//!          world bounds min (3), 0, world bounds max (3), 0]
//! nodes, 8 floats each: [min (3), data, max (3), count]: interior data is the right child's node index, a leaf's data
//!         its first slot, both over the whole block; count 0 for interior nodes
//! segments, 8 floats per slot: [p0 (3), r0, p1 (3), r1], object space, slot order
//! ids, 1 float per slot: the segment's index in its layer's fibres (fibre * segments per fibre + k)
//! roots, 3 floats per fibre: [GPU triangle slot (-1 none), weight of corner 1, weight of corner 2]
//! colours, 3 floats per point: ACEScg, fibre * (segments + 1) + k
//! ```

use std::collections::HashMap;
use std::sync::Arc;

use fsh_accel::{CurveBvh, GpuBvh, GpuCurves, Scene};
use fsh_scene::fibres::FibreCurves;
use fsh_scene::RenderSnapshot;

use crate::layout::{NONE, TRACE_STACK};

/// Version word of the block.
pub const FIBRE_VERSION: f32 = 1.0;
/// Floats of the header.
pub const FIBRE_HEADER: usize = 8;
/// Floats of one layer record.
pub const LAYER_FLOATS: usize = 20;
/// Floats of one node.
pub const NODE_FLOATS: usize = 8;
/// Floats of one segment.
pub const SEGMENT_FLOATS: usize = 8;
/// Largest index the block stores as an exact float.
pub const EXACT_LIMIT: usize = 1 << 24;

/// The fibre block as last appended, with the curve trees kept across rebuilds.
#[derive(Clone)]
pub struct FibreBlock {
    /// Float offset of the block in `tables`, `NONE` when the scene has no fibres.
    pub offset: u32,
    /// Layers written.
    pub layers: u32,
    trees: Vec<(Arc<FibreCurves>, Arc<GpuCurves>)>,
}

impl Default for FibreBlock {
    fn default() -> Self {
        Self { offset: NONE, layers: 0, trees: Vec::new() }
    }
}

fn tree(curves: &Arc<FibreCurves>, previous: &[(Arc<FibreCurves>, Arc<GpuCurves>)]) -> Option<Arc<GpuCurves>> {
    if let Some((_, t)) = previous.iter().find(|(c, _)| Arc::ptr_eq(c, curves)) {
        return Some(Arc::clone(t));
    }
    let per = curves.segments as usize + 1;
    let bvh = CurveBvh::from_polylines_with(&curves.points, per, |k, j| curves.point_radius(k, j as u32)).ok()?;
    Some(Arc::new(bvh.gpu_export()))
}

/// Why the GPU cannot draw the snapshot's fibres as the CPU does, or `None` when it can (or there are none).
pub fn refusal(snap: &RenderSnapshot) -> Option<String> {
    if snap.fibres.is_empty() {
        return None;
    }
    if crate::geo::usable_cutaways(snap).next().is_some() {
        return Some("the scene has fibres or strands together with cutaways, which only the CPU engine renders".into());
    }
    if fsh_render_cpu::edges::rounded_material(snap).is_some() {
        return Some("the scene has fibres or strands together with rounded edges, which only the CPU engine renders".into());
    }
    let mut slots = 0usize;
    let mut points = 0usize;
    for f in &snap.fibres {
        slots += f.curves.segment_count();
        points += f.curves.points.len();
    }
    if slots >= EXACT_LIMIT || points >= EXACT_LIMIT {
        return Some(format!("the scene's fibres have {slots} segments, more than the GPU engine's fibre block indexes ({EXACT_LIMIT})"));
    }
    None
}

fn root_slots(bvh: &GpuBvh, mesh: u32) -> HashMap<u32, u32> {
    let mut out = HashMap::new();
    if let Some(r) = bvh.meshes.get(mesh as usize) {
        for s in r.tri_base..r.tri_base + r.tri_count {
            if let Some(&p) = bvh.slot_prims.get(s as usize) {
                out.entry(p).or_insert(s);
            }
        }
    }
    out
}

impl FibreBlock {
    /// Appends the block for `snap` to `tables` (`accel` the scene and `bvh` the export the GPU records came from,
    /// `ids` the snapshot index of each GPU instance) and remembers its offset; appends nothing and sets the offset
    /// to `NONE` when the scene has no fibre the GPU can place. Returns the deepest curve tree.
    pub fn append(&mut self, snap: &RenderSnapshot, accel: &Scene, bvh: &GpuBvh, ids: &[u32], tables: &mut Vec<f32>) -> u32 {
        let previous = std::mem::take(&mut self.trees);
        self.offset = NONE;
        self.layers = 0;
        if snap.fibres.is_empty() {
            return 0;
        }
        let mut layers: Vec<[f32; LAYER_FLOATS]> = Vec::new();
        let mut nodes: Vec<f32> = Vec::new();
        let mut segments: Vec<f32> = Vec::new();
        let mut slot_ids: Vec<f32> = Vec::new();
        let mut roots: Vec<f32> = Vec::new();
        let mut colours: Vec<f32> = Vec::new();
        let mut depth = 0u32;
        let mut roots_by_mesh: HashMap<u32, HashMap<u32, u32>> = HashMap::new();
        for f in &snap.fibres {
            let Some(g) = ids.iter().position(|&i| i == f.instance) else { continue };
            let Some(inst) = accel.instances().get(g) else { continue };
            let src = snap.instances.get(f.instance as usize);
            let m = src.and_then(|i| snap.materials.get(i.material.index())).or_else(|| snap.materials.get(snap.default_material.index()));
            let Some(p) = m.map(|m| &m.params) else { continue };
            let Some(t) = tree(&f.curves, &previous) else { continue };
            self.trees.push((Arc::clone(&f.curves), Arc::clone(&t)));
            if t.nodes.is_empty() || f.curves.segments == 0 {
                continue;
            }
            depth = depth.max(t.depth);
            let node_base = nodes.len() / NODE_FLOATS;
            let slot_base = segments.len() / SEGMENT_FLOATS;
            for n in &t.nodes {
                let data = if n.meta == 0 { n.data as usize + node_base } else { n.data as usize + slot_base };
                nodes.extend_from_slice(&[n.min[0], n.min[1], n.min[2], data as f32, n.max[0], n.max[1], n.max[2], n.meta as f32]);
            }
            for s in &t.segments {
                segments.extend_from_slice(&[s.p0.x, s.p0.y, s.p0.z, s.r0, s.p1.x, s.p1.y, s.p1.z, s.r1]);
            }
            slot_ids.extend(t.ids.iter().map(|&i| i as f32));
            let mut first_root = -1.0;
            if !f.curves.roots.is_empty() {
                first_root = (roots.len() / 3) as f32;
                let mesh = bvh.instances.get(g).map_or(u32::MAX, |r| r.mesh);
                let map = roots_by_mesh.entry(mesh).or_insert_with(|| root_slots(bvh, mesh));
                for r in &f.curves.roots {
                    let s = map.get(&r.prim).filter(|&&s| (s as usize) < EXACT_LIMIT).map_or(-1.0, |&s| s as f32);
                    roots.extend_from_slice(&[s, r.b1, r.b2]);
                }
            }
            let mut first_point = -1.0;
            if !f.curves.colours.is_empty() && f.curves.colours.len() == f.curves.points.len() {
                first_point = (colours.len() / 3) as f32;
                for c in &f.curves.colours {
                    colours.extend_from_slice(&[c.r, c.g, c.b]);
                }
            }
            let b = inst.transform().aabb(&t.nodes.first().map_or(fsh_core::Aabb::EMPTY, |n| fsh_core::Aabb {
                min: fsh_core::Vec3::from_array(n.min),
                max: fsh_core::Vec3::from_array(n.max),
            }));
            let own = p.fibre_color;
            layers.push([
                g as f32,
                node_base as f32,
                slot_base as f32,
                f.curves.segments.max(1) as f32,
                first_root,
                first_point,
                f32::from(u8::from(p.fibre_own_color)),
                p.fibre_roughness,
                own.r,
                own.g,
                own.b,
                p.fibre_radial_roughness,
                b.min.x,
                b.min.y,
                b.min.z,
                0.0,
                b.max.x,
                b.max.y,
                b.max.z,
                0.0,
            ]);
        }
        let counts = [nodes.len() / NODE_FLOATS, slot_ids.len(), roots.len() / 3, colours.len() / 3];
        if layers.is_empty() || depth > TRACE_STACK || counts.iter().any(|&c| c >= EXACT_LIMIT) {
            return depth;
        }
        let start = tables.len();
        tables.extend_from_slice(&[FIBRE_VERSION, layers.len() as f32, counts[0] as f32, counts[1] as f32, counts[2] as f32, counts[3] as f32, 0.0, 0.0]);
        for l in &layers {
            tables.extend_from_slice(l);
        }
        tables.extend_from_slice(&nodes);
        tables.extend_from_slice(&segments);
        tables.extend_from_slice(&slot_ids);
        tables.extend_from_slice(&roots);
        tables.extend_from_slice(&colours);
        self.offset = start as u32;
        self.layers = layers.len() as u32;
        depth
    }
}
