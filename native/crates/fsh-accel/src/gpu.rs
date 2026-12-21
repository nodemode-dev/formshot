use std::sync::Arc;

use fsh_core::Transform;

use crate::build::Node;
use crate::error::{AccelError, Result};
use crate::mesh::MeshBvh;
use crate::scene::Scene;

/// Marks an absent index in exported records.
pub const GPU_NONE: u32 = u32::MAX;
/// Low byte of `GpuNode::meta`: triangle or instance count of a leaf, 0 for an interior node.
pub const GPU_COUNT_MASK: u32 = 0xFF;
/// Shift of the compressed visibility mask stored in the upper 24 bits of a top-level node's `meta`.
pub const GPU_MASK_SHIFT: u32 = 8;
/// Instance flag: the transform swaps handedness.
pub const GPU_INSTANCE_FLIP: u32 = 1 << 0;
/// Instance flag: the instance has finite, non-empty world bounds and sits in the top tree.
pub const GPU_INSTANCE_IN_TREE: u32 = 1 << 1;

/// One BVH node as the GPU reads it (32 bytes, same field order as the CPU node).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct GpuNode {
    /// Box minimum.
    pub min: [f32; 3],
    /// Interior: absolute index of the right child (the left child is the next node). Bottom leaf: absolute index of
    /// the first triangle. Top leaf: instance index.
    pub data: u32,
    /// Box maximum.
    pub max: [f32; 3],
    /// Bits 0..7: leaf count (0 for interior). Top-level nodes only: bits 8..31 the compressed visibility mask.
    pub meta: u32,
}

/// One triangle in leaf order (48 bytes): three object-space corners, each followed by a caller-defined word.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct GpuTriangle {
    /// Corner 0.
    pub c0: [f32; 3],
    /// Word 0 (FormShot: vertex index of corner 0 within its mesh).
    pub w0: u32,
    /// Corner 1.
    pub c1: [f32; 3],
    /// Word 1 (FormShot: vertex index of corner 1).
    pub w1: u32,
    /// Corner 2.
    pub c2: [f32; 3],
    /// Word 2 (FormShot: vertex index of corner 2).
    pub w2: u32,
}

/// The geometric part of one instance record.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct GpuInstanceGeometry {
    /// Rows 0..2 of the local-to-world matrix (column 3 is the translation).
    pub world: [[f32; 4]; 3],
    /// Rows 0..2 of the world-to-local matrix.
    pub inv: [[f32; 4]; 3],
    /// Absolute node index of the mesh root, or `GPU_NONE` for an empty mesh.
    pub root: u32,
    /// Index into `GpuBvh::meshes`.
    pub mesh: u32,
    /// Full visibility mask.
    pub mask: u32,
    /// `GPU_INSTANCE_FLIP` and `GPU_INSTANCE_IN_TREE`.
    pub flags: u32,
}

/// Where one unique mesh landed in the flat arrays.
#[derive(Clone, Debug, PartialEq)]
pub struct GpuMeshRange {
    /// The mesh tree this range was exported from.
    pub bvh: Arc<MeshBvh>,
    /// First node.
    pub node_base: u32,
    /// Nodes.
    pub node_count: u32,
    /// First triangle.
    pub tri_base: u32,
    /// Triangles.
    pub tri_count: u32,
    /// Depth of the deepest leaf (root 1).
    pub depth: u32,
}

/// A curve BVH flattened for a GPU (`CurveBvh::gpu_export`).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct GpuCurves {
    /// Nodes in tree order: interior `data` is the right child (the left child is the next node), a leaf's `data` its
    /// first slot and `meta` its segment count (0 for interior nodes).
    pub nodes: Vec<GpuNode>,
    /// Segments in slot order.
    pub segments: Vec<crate::curve::CurveSegment>,
    /// Source segment index of each slot.
    pub ids: Vec<u32>,
    /// Depth of the deepest leaf (root 1, empty 0).
    pub depth: u32,
}

/// Two-level BVH flattened for storage buffers.
#[derive(Clone, Debug, PartialEq)]
pub struct GpuBvh {
    /// Top-level nodes in `[0, top_capacity)`, then every mesh's nodes.
    pub nodes: Vec<GpuNode>,
    /// Triangles of every mesh in leaf order.
    pub triangles: Vec<GpuTriangle>,
    /// One record per scene instance, in instance order.
    pub instances: Vec<GpuInstanceGeometry>,
    /// Unique meshes in order of first use.
    pub meshes: Vec<GpuMeshRange>,
    /// Global triangle slot to source triangle index within its mesh (host side, for reporting hits).
    pub slot_prims: Vec<u32>,
    /// Top-level nodes in use (0 when no instance is in the tree).
    pub top_count: u32,
    /// Slots reserved for top-level nodes (at least 1, at least `2 * instances - 1`).
    pub top_capacity: u32,
    /// Depth of the top tree (root 1, empty 0).
    pub top_depth: u32,
    /// Stack entries an ordered traversal can need: top depth plus the deepest mesh tree.
    pub stack_bound: u32,
}

/// Compresses a 32-bit visibility mask to the 24 bits a top-level node holds: bits 0..22 kept, bit 23 set when any of
/// bits 23..31 is. Apply the same function to the ray mask; the test is then conservative and exact on bits 0..22.
pub fn gpu_mask24(mask: u32) -> u32 {
    (mask & 0x007F_FFFF) | if mask >> 23 != 0 { 1 << 23 } else { 0 }
}

fn rows(t: &Transform, inverse: bool) -> [[f32; 4]; 3] {
    let m = if inverse { &t.inv.m } else { &t.m.m };
    [m[0], m[1], m[2]]
}

fn node(n: &Node, data: u32, meta: u32) -> GpuNode {
    GpuNode { min: n.min, data, max: n.max, meta }
}

fn top_depth(nodes: &[Node]) -> u32 {
    if nodes.is_empty() {
        return 0;
    }
    let mut best = 0;
    let mut stack = vec![(0usize, 1u32)];
    while let Some((i, d)) = stack.pop() {
        let n = &nodes[i];
        if n.meta != 0 {
            best = best.max(d);
        } else {
            stack.push((i + 1, d + 1));
            stack.push((n.data as usize, d + 1));
        }
    }
    best
}

fn fits(len: usize) -> Result<u32> {
    if len >= GPU_NONE as usize {
        Err(AccelError::TooLarge(len))
    } else {
        Ok(len as u32)
    }
}

impl Scene {
    /// Top-level nodes and instance records alone, for an update that moved instances but kept every mesh.
    /// Node indices of mesh roots follow `meshes`, the layout of an earlier `gpu_export`.
    pub fn gpu_export_top(&self, meshes: &[GpuMeshRange]) -> Result<(Vec<GpuNode>, Vec<GpuInstanceGeometry>)> {
        let mut top = Vec::with_capacity(self.nodes.len());
        for (i, n) in self.nodes.iter().enumerate() {
            let mask = gpu_mask24(self.masks[i]) << GPU_MASK_SHIFT;
            top.push(node(n, n.data, mask | n.meta.min(GPU_COUNT_MASK)));
        }
        let mut leaves = vec![false; self.instances().len()];
        for n in self.nodes.iter().filter(|n| n.meta != 0) {
            if let Some(l) = leaves.get_mut(n.data as usize) {
                *l = true;
            }
        }
        let mut out = Vec::with_capacity(self.instances().len());
        for (k, inst) in self.instances().iter().enumerate() {
            let m = meshes.iter().position(|r| Arc::ptr_eq(&r.bvh, inst.mesh())).ok_or(AccelError::InstanceOutOfRange(k))?;
            let range = &meshes[m];
            let mut flags = 0;
            if inst.transform().swaps_handedness() {
                flags |= GPU_INSTANCE_FLIP;
            }
            if leaves[k] {
                flags |= GPU_INSTANCE_IN_TREE;
            }
            out.push(GpuInstanceGeometry {
                world: rows(inst.transform(), false),
                inv: rows(inst.transform(), true),
                root: if range.node_count == 0 { GPU_NONE } else { range.node_base },
                mesh: m as u32,
                mask: inst.mask(),
                flags,
            });
        }
        Ok((top, out))
    }

    /// Flattens both levels into GPU arrays. `words(mesh, prim)` gives the three words stored beside the corners of
    /// source triangle `prim` of `mesh`. Deterministic: meshes are numbered by first use in instance order.
    pub fn gpu_export<F>(&self, words: F) -> Result<GpuBvh>
    where
        F: Fn(&Arc<MeshBvh>, u32) -> [u32; 3],
    {
        let n_inst = self.instances().len();
        let top_capacity = fits((2 * n_inst).saturating_sub(1).max(self.nodes.len()).max(1))?;
        let mut unique: Vec<Arc<MeshBvh>> = Vec::new();
        for inst in self.instances() {
            if !unique.iter().any(|u| Arc::ptr_eq(u, inst.mesh())) {
                unique.push(inst.mesh().clone());
            }
        }
        let node_total: usize = top_capacity as usize + unique.iter().map(|m| m.nodes.len()).sum::<usize>();
        let tri_total: usize = unique.iter().map(|m| m.tris.len()).sum();
        fits(node_total)?;
        fits(tri_total)?;
        let mut nodes = vec![GpuNode::default(); top_capacity as usize];
        nodes.reserve(node_total - top_capacity as usize);
        let mut triangles = Vec::with_capacity(tri_total);
        let mut slot_prims = Vec::with_capacity(tri_total);
        let mut meshes = Vec::with_capacity(unique.len());
        let mut max_depth = 0;
        for bvh in unique {
            let node_base = nodes.len() as u32;
            let tri_base = triangles.len() as u32;
            for n in &bvh.nodes {
                let data = if n.meta == 0 { n.data + node_base } else { n.data + tri_base };
                nodes.push(node(n, data, n.meta));
            }
            for (slot, t) in bvh.tris.iter().enumerate() {
                let prim = bvh.prims[slot];
                let w = words(&bvh, prim);
                triangles.push(GpuTriangle { c0: t[0].to_array(), w0: w[0], c1: t[1].to_array(), w1: w[1], c2: t[2].to_array(), w2: w[2] });
                slot_prims.push(prim);
            }
            max_depth = max_depth.max(bvh.depth());
            meshes.push(GpuMeshRange {
                node_count: bvh.nodes.len() as u32,
                tri_count: bvh.tris.len() as u32,
                depth: bvh.depth(),
                bvh,
                node_base,
                tri_base,
            });
        }
        let (top, instances) = self.gpu_export_top(&meshes)?;
        let top_count = top.len() as u32;
        nodes[..top.len()].copy_from_slice(&top);
        let top_depth = top_depth(&self.nodes);
        Ok(GpuBvh { nodes, triangles, instances, meshes, slot_prims, top_count, top_capacity, top_depth, stack_bound: top_depth + max_depth })
    }
}
