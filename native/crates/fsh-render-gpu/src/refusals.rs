use core::fmt;

use fsh_scene::RenderSnapshot;

use crate::context::LimitsReport;
use crate::layout::{AccumPixel, BvhNode, Instance, Light, Material, Triangle, Vertex, TRACE_STACK};

/// Largest image side, as on the CPU engine.
pub const MAX_SIDE: u32 = 16384;

/// Why a refusal happens.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RefusalKind {
    /// The GPU path does not run this feature yet; the CPU engine does.
    Feature,
    /// The scene or the frame does not fit the device's limits.
    Limit,
}

/// One reason the GPU engine will not render a snapshot.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Refusal {
    /// Kind.
    pub kind: RefusalKind,
    /// Stable snake_case code.
    pub code: &'static str,
    /// One sentence for people.
    pub message: String,
}

impl fmt::Display for Refusal {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{} ({})", self.message, self.code)
    }
}

/// Everything in a snapshot the GPU engine refuses, computed before anything is uploaded.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Refusals {
    /// The refusals, features first.
    pub list: Vec<Refusal>,
}

/// Upper bounds of the bytes a snapshot needs on the device, per buffer.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct SizeEstimate {
    /// BVH nodes (upper bound: two per triangle plus the top level).
    pub nodes: u64,
    /// Triangles.
    pub triangles: u64,
    /// Vertex normals.
    pub vertices: u64,
    /// Instance records.
    pub instances: u64,
    /// Material records.
    pub materials: u64,
    /// Light records.
    pub lights: u64,
    /// Whole accumulation buffer.
    pub accum: u64,
    /// One film row.
    pub accum_row: u64,
}

impl SizeEstimate {
    /// Bounds for a snapshot.
    pub fn of(s: &RenderSnapshot) -> Self {
        let mut tris = 0u64;
        let mut verts = 0u64;
        let mut seen: Vec<usize> = Vec::new();
        for inst in &s.instances {
            let k = inst.mesh.index();
            if seen.contains(&k) {
                continue;
            }
            seen.push(k);
            if let Some(m) = s.meshes.get(k) {
                tris += (m.indices.len() / 3) as u64;
                if m.has_normals() {
                    verts += m.normals.len() as u64;
                }
            }
        }
        let n_inst = s.instances.len() as u64;
        let row = s.render.width as u64 * std::mem::size_of::<AccumPixel>() as u64;
        Self {
            nodes: (2 * tris + 2 * n_inst + 1) * std::mem::size_of::<BvhNode>() as u64,
            triangles: tris * std::mem::size_of::<Triangle>() as u64,
            vertices: verts * std::mem::size_of::<Vertex>() as u64,
            instances: n_inst * std::mem::size_of::<Instance>() as u64,
            materials: (s.materials.len() as u64 + 1) * std::mem::size_of::<Material>() as u64,
            lights: (s.lights.len() as u64 + 1) * std::mem::size_of::<Light>() as u64,
            accum: row * s.render.height as u64,
            accum_row: row,
        }
    }
}

impl Refusals {
    /// Checks a snapshot against what the GPU path runs and, when given, the device's limits.
    pub fn check(s: &RenderSnapshot, limits: Option<&LimitsReport>) -> Self {
        let mut list = Vec::new();
        let feature = |code: &'static str, message: String| Refusal { kind: RefusalKind::Feature, code, message };
        let limit = |code: &'static str, message: String| Refusal { kind: RefusalKind::Limit, code, message };
        list.push(feature("integrator", "the GPU integrator is not written yet; only the plumbing kernel runs".into()));
        list.push(feature(
            "bsdf_tables",
            "fsh-materials does not export its energy-compensation tables yet, so GPU shading cannot match the CPU".into(),
        ));
        let (w, h) = (s.render.width, s.render.height);
        if w == 0 || h == 0 || w > MAX_SIDE || h > MAX_SIDE {
            list.push(limit("resolution", format!("{w} x {h} is outside 1..{MAX_SIDE} on a side")));
        }
        if let Some(l) = limits {
            let e = SizeEstimate::of(s);
            let bind = l.max_storage_buffer_binding_size;
            for (code, name, bytes) in [
                ("nodes", "BVH nodes", e.nodes),
                ("triangles", "triangles", e.triangles),
                ("vertices", "vertex normals", e.vertices),
                ("instances", "instance records", e.instances),
                ("materials", "material records", e.materials),
                ("lights", "light records", e.lights),
            ] {
                if bytes > bind {
                    list.push(limit(code, format!("{name} need up to {bytes} bytes, the device binds at most {bind}")));
                }
            }
            if e.accum_row > bind {
                list.push(limit("frame_width", format!("one film row needs {} bytes, the device binds at most {bind}", e.accum_row)));
            }
            if e.accum > l.max_buffer_size {
                list.push(limit("frame_size", format!("the film needs {} bytes, the device allows buffers of {}", e.accum, l.max_buffer_size)));
            }
        }
        Self { list }
    }

    /// The stack bound of a built BVH against the kernel's traversal stack.
    pub fn stack(bound: u32) -> Option<Refusal> {
        (bound > TRACE_STACK).then(|| Refusal {
            kind: RefusalKind::Limit,
            code: "bvh_depth",
            message: format!("the BVH needs a traversal stack of {bound} entries, the kernel holds {TRACE_STACK}"),
        })
    }

    /// True when nothing is refused.
    pub fn is_empty(&self) -> bool {
        self.list.is_empty()
    }

    /// Refusals that block uploading at all (limits); feature refusals still let the plumbing kernel run.
    pub fn blocking(&self) -> Vec<Refusal> {
        self.list.iter().filter(|r| r.kind == RefusalKind::Limit).cloned().collect()
    }

    /// Refusal codes.
    pub fn codes(&self) -> Vec<&'static str> {
        self.list.iter().map(|r| r.code).collect()
    }
}
