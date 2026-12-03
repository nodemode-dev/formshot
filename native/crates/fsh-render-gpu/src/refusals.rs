use core::fmt;

use fsh_materials::{Op, Program, REGISTERS};
use fsh_scene::RenderSnapshot;

use crate::context::LimitsReport;
use crate::layout::{
    vertex_stride, AccumPixel, BvhNode, Instance, Light, Material, Triangle, Vertex, MAX_GPU_UV_SETS, TRACE_STACK,
};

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
    /// Vertex attribute slots (upper bound: every normal, uv set and tangent packed).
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
                let stride = vertex_stride(m.has_normals(), m.uvs.len() as u32, !m.tangents.is_empty());
                verts += m.positions.len() as u64 * stride as u64;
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

/// Procedural kinds the WGSL port runs, bit n for `ProcKind` n (all ten: procedural.wgsl carries every kind).
pub const GPU_PROCEDURALS: u32 = 0x3ff;
/// Opcodes program.wgsl runs, bit n for opcode n: 0..=23 of the materials contract and 24 (`Label`). A program using
/// any other opcode is refused; `validate::program_report` checks the WGSL constants against this mask.
pub const GPU_OPCODES: u32 = (1 << 25) - 1;
/// Opcode number of `Label` (written by the labels compiler; not yet an `Op` variant on every branch).
pub const OP_LABEL: u32 = 24;

/// Why the GPU interpreter cannot run a material program, or `None` when it can (constant programs always can).
pub fn program_refusal(p: &Program) -> Option<String> {
    if p.is_constant() {
        return None;
    }
    if let Err(e) = p.check() {
        return Some(e.to_string());
    }
    if p.registers as usize > REGISTERS {
        return Some(format!("it uses {} registers, the GPU interpreter holds {REGISTERS}", p.registers));
    }
    for i in &p.code {
        let op = i.op as u32;
        if op >= 32 || GPU_OPCODES & (1 << op) == 0 {
            return Some(format!("opcode {} ({op}) has no GPU port", i.op.name()));
        }
        match i.op {
            Op::Proc if i.flags >= 32 || GPU_PROCEDURALS & (1u32 << i.flags) == 0 => {
                return Some(format!("procedural kind {} has no GPU port", i.flags));
            }
            Op::Input if i.flags & 15 == fsh_materials::program::input::UV && i.a >= MAX_GPU_UV_SETS => {
                return Some(format!("it reads uv set {}, the GPU vertex record carries {MAX_GPU_UV_SETS}", i.a));
            }
            _ => {}
        }
    }
    None
}

fn program_refusals(s: &RenderSnapshot, list: &mut Vec<Refusal>) {
    let mut used: Vec<usize> = s.instances.iter().map(|i| i.material.index()).collect();
    used.push(s.default_material.index());
    used.sort_unstable();
    used.dedup();
    for m in used.iter().filter_map(|&k| s.materials.get(k)) {
        if let Some(why) = program_refusal(&m.program) {
            list.push(Refusal {
                kind: RefusalKind::Feature,
                code: "material_program",
                message: format!("material \"{}\" has a program the GPU cannot run: {why}", m.name),
            });
        }
    }
}

fn media_refusals(s: &RenderSnapshot, list: &mut Vec<Refusal>) {
    let mut used: Vec<usize> = s.instances.iter().map(|i| i.material.index()).collect();
    used.push(s.default_material.index());
    used.sort_unstable();
    used.dedup();
    let materials: Vec<_> = used.iter().filter_map(|&k| s.materials.get(k)).collect();
    let uses = |p: &fsh_scene::SurfaceParams| {
        let solid = p.transmission_weight > 0.0 && !p.geometry_thin_walled;
        let scatters = solid
            && fsh_materials::medium::transmission_medium(p.transmission_color, p.transmission_depth, p.transmission_scatter, 0.0)
                .is_some_and(|c| c.scatters());
        [solid && p.medium_priority > 0, scatters, p.subsurface_weight > 0.0 && !p.geometry_thin_walled]
    };
    let checks = [
        ("nested_media", "nests transparent solids by medium priority, which the GPU engine does not trace yet"),
        ("volume", "fills its part with a scattering medium, which the GPU engine does not trace yet"),
        ("subsurface", "scatters light beneath its surface, which the GPU engine does not trace yet"),
    ];
    for (k, (code, what)) in checks.into_iter().enumerate() {
        if let Some(m) = materials.iter().find(|m| uses(&m.params)[k]) {
            list.push(Refusal { kind: RefusalKind::Feature, code, message: format!("material \"{}\" {what}", m.name) });
        }
    }
    let depth = crate::media::stack_depth(s);
    if depth > crate::layout::MEDIUM_STACK as usize {
        list.push(Refusal {
            kind: RefusalKind::Feature,
            code: "media_depth",
            message: format!(
                "{depth} transparent or subsurface parts overlap, and the GPU engine follows a path through at most {} at once",
                crate::layout::MEDIUM_STACK
            ),
        });
    }
}

fn cutaway_refusal(s: &RenderSnapshot, list: &mut Vec<Refusal>) {
    if s.cutaways.iter().any(|c| !c.instances.is_empty() || !s.instances.is_empty()) {
        list.push(Refusal {
            kind: RefusalKind::Feature,
            code: "cutaways",
            message: "the GPU engine does not draw cutaways yet, the CPU engine does".into(),
        });
    }
}

impl Refusals {
    /// Checks a snapshot against what the GPU path runs and, when given, the device's limits.
    pub fn check(s: &RenderSnapshot, limits: Option<&LimitsReport>) -> Self {
        let mut list = Vec::new();
        program_refusals(s, &mut list);
        media_refusals(s, &mut list);
        if let Some(m) = fsh_render_cpu::edges::rounded_material(s) {
            list.push(Refusal {
                kind: RefusalKind::Feature,
                code: "rounded_edges",
                message: format!("material \"{}\" rounds edges, which only the CPU engine renders so far", m.name),
            });
        }
        if s.render.transport.spectral.enabled {
            list.push(Refusal {
                kind: RefusalKind::Feature,
                code: "spectral",
                message: "spectral rendering is on, and only the CPU engine renders it".into(),
            });
        }
        if s.has_motion() {
            list.push(Refusal {
                kind: RefusalKind::Feature,
                code: "motion_blur",
                message: "parts or the camera move while the shutter is open, and the GPU engine does not render motion blur yet".into(),
            });
        }
        cutaway_refusal(s, &mut list);
        if !s.fibres.is_empty() {
            list.push(Refusal {
                kind: RefusalKind::Feature,
                code: "fibres",
                message: "the scene has parts with grown fibres, which only the CPU engine renders".into(),
            });
        }
        let limit = |code: &'static str, message: String| Refusal { kind: RefusalKind::Limit, code, message };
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
                ("vertices", "vertex attributes", e.vertices),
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

    /// Refusals that block uploading at all (limits). Feature refusals let the GPU engine run, but its picture would
    /// differ from the CPU specification: an engine that wants the reference result sends such a job to the CPU.
    pub fn blocking(&self) -> Vec<Refusal> {
        self.list.iter().filter(|r| r.kind == RefusalKind::Limit).cloned().collect()
    }

    /// Refusal codes.
    pub fn codes(&self) -> Vec<&'static str> {
        self.list.iter().map(|r| r.code).collect()
    }
}
