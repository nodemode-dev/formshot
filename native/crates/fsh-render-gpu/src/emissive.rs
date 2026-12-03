use fsh_accel::{GpuBvh, Scene};
use fsh_core::Vec3;
use fsh_materials::SurfaceInputs;
use fsh_render_cpu::{surface_inputs, EmissiveTriangle};
use fsh_scene::{RayVisibility, RenderSnapshot};

use crate::layout::{EMISSIVE_HEADER, EMISSIVE_STRIDE, NONE};

const ALL_INDIRECT: u8 = RayVisibility::DIFFUSE | RayVisibility::GLOSSY | RayVisibility::TRANSMISSION;

/// Every emissive triangle with the CPU engine's power table, plus where each one sits in the flat triangle array.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct EmissiveTable {
    /// Triangles in the CPU's table order (accelerated instance order, then source triangle order).
    pub tris: Vec<EmissiveTriangle>,
    /// Accelerated instance index of each triangle.
    pub accel: Vec<u32>,
    /// Global triangle slot of each triangle.
    pub slots: Vec<u32>,
    /// Power-proportional probability of each triangle.
    pub pmf: Vec<f32>,
    /// Running sums of `pmf` from 0, last entry exactly 1.
    pub cdf: Vec<f32>,
    /// Per emitting accelerated instance: (instance, first table index, mesh range index).
    pub instances: Vec<(u32, u32, u32)>,
    /// Selection weight of the whole group against lamps.
    pub importance: f32,
}

/// Sanitized surface inputs of one snapshot instance: its material program's constant block with the part tint, as
/// the CPU engine derives them (a program's per-hit values are not seen by the emissive light table).
pub fn instance_inputs(snap: &RenderSnapshot, idx: usize) -> SurfaceInputs {
    let Some(inst) = snap.instances.get(idx) else { return SurfaceInputs::default().sanitized() };
    let material = snap.materials.get(inst.material.index()).or_else(|| snap.materials.get(snap.default_material.index()));
    let Some(m) = material else { return surface_inputs(&fsh_scene::SurfaceParams::default(), inst.tint) };
    match inst.tint {
        Some(t) => SurfaceInputs { base_color: t, ..m.program.base }.sanitized(),
        None => m.program.base,
    }
}

impl EmissiveTable {
    /// Collects the triangles of instances whose material emits and which every indirect ray type sees, exactly as
    /// fsh-render-cpu's emissive set does; empty when `enabled` is false.
    pub fn build(snap: &RenderSnapshot, accel: &Scene, bvh: &GpuBvh, centre: Vec3, radius: f32, enabled: bool) -> Self {
        let mut set = Self::default();
        if !enabled {
            return set;
        }
        let r2 = (radius * radius).max(1.0e-4);
        for (k, inst) in accel.instances().iter().enumerate() {
            let idx = inst.id() as usize;
            let Some(src) = snap.instances.get(idx) else { continue };
            let inputs = instance_inputs(snap, idx);
            let e = inputs.emission * inputs.opacity;
            if e.is_black() || !e.is_finite() || src.rays & ALL_INDIRECT != ALL_INDIRECT {
                continue;
            }
            let Some(mesh) = snap.meshes.get(src.mesh.index()) else { continue };
            let n = mesh.indices.len() / 3;
            let Some(range) = bvh.instances.get(k).map(|g| g.mesh) else { continue };
            if n == 0 {
                continue;
            }
            let first = set.tris.len() as u32;
            set.instances.push((k as u32, first, range));
            for prim in 0..n as u32 {
                let corners = match inst.mesh().triangle(prim) {
                    Some(t) => [src.transform.point(t[0]), src.transform.point(t[1]), src.transform.point(t[2])],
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
                    two_sided: inputs.thin_walled,
                });
                set.accel.push(k as u32);
                set.slots.push(NONE);
            }
            let r = &bvh.meshes[range as usize];
            for s in 0..r.tri_count {
                let slot = r.tri_base + s;
                let prim = bvh.slot_prims[slot as usize];
                if let Some(e) = set.slots.get_mut((first + prim) as usize) {
                    *e = slot;
                }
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
            return Self::default();
        }
        set
    }

    /// True when no triangle emits.
    pub fn is_empty(&self) -> bool {
        self.tris.is_empty()
    }

    /// Appends the block to the `tables` contents and returns its float offset: header (count, cdf, records,
    /// instance map), the cdf, the records, one word per accelerated instance (`NONE` or its slot map), then per
    /// emitting instance a slot map (first slot, slot count, table index of each slot).
    pub fn append(&self, out: &mut Vec<f32>, bvh: &GpuBvh) -> u32 {
        let base = out.len() as u32;
        let n = self.tris.len() as u32;
        let cdf = base + EMISSIVE_HEADER;
        let records = cdf + n + 1;
        let map = records + n * EMISSIVE_STRIDE;
        let word = |v: u32| f32::from_bits(v);
        out.extend_from_slice(&[word(n), word(cdf), word(records), word(map)]);
        out.extend_from_slice(&self.cdf);
        for (i, t) in self.tris.iter().enumerate() {
            for c in &t.corners {
                out.extend_from_slice(&c.to_array());
            }
            out.extend_from_slice(&t.normal.to_array());
            out.push(t.area);
            out.extend_from_slice(&t.emission.to_array());
            out.push(self.pmf[i]);
            out.push(word(self.accel[i]));
            out.push(word(self.slots[i]));
            out.push(word(t.two_sided as u32));
        }
        let map_start = out.len();
        out.resize(map_start + bvh.instances.len(), word(NONE));
        for &(k, first, range) in &self.instances {
            let at = out.len() as u32;
            out[map_start + k as usize] = word(at);
            let r = &bvh.meshes[range as usize];
            out.push(word(r.tri_base));
            out.push(word(r.tri_count));
            for s in 0..r.tri_count {
                out.push(word(first + bvh.slot_prims[(r.tri_base + s) as usize]));
            }
        }
        base
    }
}
