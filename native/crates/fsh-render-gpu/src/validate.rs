use std::mem::{offset_of, size_of};

use naga::valid::{Capabilities, ValidationFlags, Validator};

use fsh_materials::Op;

use crate::layout::{
    AccumPixel, Band, BvhNode, Frame, Instance, Light, Material, Sobol, Triangle, Vertex, MEDIUM_STACK, MED_INTERIOR, MED_NESTS,
    MED_NULL, MED_SCATTERS, MED_SOLID, MED_SSS,
};
use crate::refusals::{GPU_OPCODES, OP_LABEL};
use crate::shaders::{assemble, assemble_variant, SOURCES};

/// Result of validating one assembled WGSL file.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ShaderReport {
    /// File name.
    pub name: String,
    /// Parsed and validated.
    pub ok: bool,
    /// Entry points found, or the error text.
    pub message: String,
}

fn parse(text: &str) -> Result<naga::Module, String> {
    naga::front::wgsl::parse_str(text).map_err(|e| e.emit_to_string(text))
}

fn check(name: String, text: Result<String, String>, caps: Capabilities) -> ShaderReport {
    let r = text.and_then(|text| {
        let module = parse(&text)?;
        let mut v = Validator::new(ValidationFlags::all(), caps);
        v.validate(&module).map_err(|e| e.emit_to_string(&text))?;
        let entries: Vec<String> = module.entry_points.iter().map(|e| format!("{:?} {}", e.stage, e.name)).collect();
        Ok(format!("{} lines, entry points [{}]", text.lines().count(), entries.join(", ")))
    });
    match r {
        Ok(m) => ShaderReport { name, ok: true, message: m },
        Err(m) => ShaderReport { name, ok: false, message: m },
    }
}

/// Assembles every file of `src/shaders/` on its own and validates it with naga (every capability allowed), then the
/// kernels as the engine builds them: the software variant with no ray-query capability, the hardware variant with
/// only the ray-query capability added.
pub fn validate_all() -> Vec<ShaderReport> {
    let mut out: Vec<ShaderReport> =
        SOURCES.iter().map(|(name, _)| check((*name).into(), assemble(name).map_err(|e| e.to_string()), Capabilities::all())).collect();
    let base = Capabilities::default();
    for entry in [crate::KERNEL_ENTRY, crate::ADAPTIVE_ENTRY] {
        let sw = assemble_variant(entry, false).map_err(|e| e.to_string());
        out.push(check(format!("{entry} (software, no ray-query capability)"), sw, base));
    }
    let hw = assemble_variant(crate::KERNEL_ENTRY, true).map_err(|e| e.to_string());
    out.push(check(format!("{} (hardware, ray-query capability)", crate::KERNEL_ENTRY), hw, base | Capabilities::RAY_QUERY));
    out
}

/// Checks program.wgsl against the refusal list: every opcode `GPU_OPCODES` admits (opcode 0, `Nop`, writes zero
/// without a constant, as on the CPU) must have an `OP_<NAME>` constant of the contract's value; opcodes outside the
/// mask are reported as refused (`material_program`). Returns one line per finding.
pub fn program_report() -> (bool, Vec<String>) {
    let module = match assemble("program.wgsl").map_err(|e| e.to_string()).and_then(|t| parse(&t)) {
        Ok(m) => m,
        Err(e) => return (false, vec![e]),
    };
    let value = |name: &str| -> Option<u32> {
        let (_, c) = module.constants.iter().find(|(_, c)| c.name.as_deref() == Some(name))?;
        match module.global_expressions[c.init] {
            naga::Expression::Literal(naga::Literal::U32(v)) => Some(v),
            _ => None,
        }
    };
    let mut names: Vec<(u32, String)> =
        Op::ALL.iter().filter(|o| **o != Op::Nop).map(|o| (*o as u32, format!("OP_{}", o.name().to_uppercase()))).collect();
    if !names.iter().any(|(n, _)| *n == OP_LABEL) {
        names.push((OP_LABEL, "OP_LABEL".into()));
    }
    let mut ok = true;
    let mut lines = Vec::new();
    for (n, name) in names {
        match (GPU_OPCODES & (1 << n) != 0, value(&name)) {
            (true, Some(v)) if v == n => {}
            (true, Some(v)) => {
                ok = false;
                lines.push(format!("{name} is {v} in program.wgsl, the contract says {n}"));
            }
            (true, None) => {
                ok = false;
                lines.push(format!("{name} ({n}) is admitted by GPU_OPCODES but program.wgsl has no such constant"));
            }
            (false, _) => lines.push(format!("{name} ({n}) is refused as material_program")),
        }
    }
    lines.insert(0, format!("program.wgsl: {} opcodes admitted, constants {}", GPU_OPCODES.count_ones(), if ok { "match" } else { "MISMATCH" }));
    (ok, lines)
}

macro_rules! fields {
    ($t:ty, $($f:ident),+) => {
        (stringify!($t), size_of::<$t>(), vec![$((stringify!($f), offset_of!($t, $f))),+])
    };
}

type HostLayout = (&'static str, usize, Vec<(&'static str, usize)>);

fn host_layouts() -> Vec<HostLayout> {
    vec![
        fields!(Frame, cam_position, cam_projection, cam_right, cam_tan_x, cam_up, cam_tan_y, cam_forward, cam_aperture,
            cam_focus, cam_half_w, cam_half_h, cam_shift_x, cam_shift_y, cam_aspect, cam_fish_fov, cam_fish_edge, cam_blades,
            cam_blade_rot, cam_squeeze, emissive, width, height, film_w, film_h, seed, max_bounces, max_transmission,
            roulette_start, indirect_clamp, roughness_floor, filter_kind, filter_param, background, ground_on, ground_height,
            ground_reflection, background_colour, ground_material, env_w, env_h, env_total, env_scale, env_cos_r, env_sin_r,
            env_black, env_pixels, env_func, env_cond, env_marg, light_count, env_prob, lamp_total, instance_count,
            material_count, top_count, node_count, triangle_count, stack_bound, bsdf_cond, bsdf_cond_avg, bsdf_diel,
            bsdf_sheen, flags, revision, samples, pass_index, region_x0, region_y0, region_x1, region_y1, textures, lighting,
            walk_steps, transport, geometry, fibres, pad4, pad5),
        fields!(Sobol, v),
        fields!(BvhNode, min, data, max, info),
        fields!(Triangle, c0, i0, c1, i1, c2, i2),
        fields!(Vertex, v),
        fields!(Instance, world, inv, tint, material, root, vertex_base, mask, flags),
        fields!(Material, base_color, base_weight, specular_color, base_metalness, transmission_color,
            base_diffuse_roughness, coat_color, specular_weight, fuzz_color, specular_roughness, emission, specular_ior,
            specular_anisotropy, transmission_weight, coat_weight, coat_roughness, coat_ior, fuzz_weight, fuzz_roughness,
            opacity, thin_walled, eta, program, flags, film_weight, film_thickness, film_ior, dispersion, interior_a,
            interior_g, interior_s, medium_ior, sss_a, sss_g, sss_s, sss_weight, medium_flags, medium_priority, medium_pad0,
            medium_pad1),
        fields!(Light, kind, flags, prob, cdf, emission, area, p, radius, u, cos_inner, v, cos_outer, n, importance),
        fields!(Band, y0, rows, width, first_pixel, row_step, row_phase, adapt_warmup, adapt_on, adapt_threshold,
            adapt_revive, adapt_floor, pass_mask, pass_stride, ao_distance, pad0, pad1),
        fields!(AccumPixel, radiance, alpha, albedo, lum_sq, normal, depth, hits, count, spare0, spare1),
    ]
}

/// Compares every shared struct of `bindings.wgsl` with its Rust twin member by member (name, order, offset) and by
/// size; returns one line per struct checked and one per mismatch.
pub fn layout_report() -> (bool, Vec<String>) {
    let mut lines = Vec::new();
    let module = match assemble("bindings.wgsl").map_err(|e| e.to_string()).and_then(|t| parse(&t)) {
        Ok(m) => m,
        Err(e) => return (false, vec![e]),
    };
    let mut ok = true;
    for (name, size, host) in host_layouts() {
        let found = module.types.iter().find(|(_, t)| t.name.as_deref() == Some(name));
        let Some((_, ty)) = found else {
            ok = false;
            lines.push(format!("{name}: missing from bindings.wgsl"));
            continue;
        };
        let naga::TypeInner::Struct { members, span } = &ty.inner else {
            ok = false;
            lines.push(format!("{name}: not a struct in WGSL"));
            continue;
        };
        let mut bad = Vec::new();
        if *span as usize != size {
            bad.push(format!("size wgsl {span} host {size}"));
        }
        if members.len() != host.len() {
            bad.push(format!("members wgsl {} host {}", members.len(), host.len()));
        }
        for (m, (hn, ho)) in members.iter().zip(host.iter()) {
            let mn = m.name.as_deref().unwrap_or("?");
            if mn != *hn || m.offset as usize != *ho {
                bad.push(format!("{mn}@{} vs {hn}@{ho}", m.offset));
            }
        }
        if bad.is_empty() {
            lines.push(format!("{name}: {} members, {size} bytes, match", host.len()));
        } else {
            ok = false;
            lines.push(format!("{name}: MISMATCH {}", bad.join(", ")));
        }
    }
    (ok, lines)
}

/// Checks the medium constants the host and media.wgsl (with bindings.wgsl) must share: the `MED_*` material flags
/// and the stack depth the `media_depth` refusal assumes. Returns one line per constant.
pub fn media_report() -> (bool, Vec<String>) {
    let module = match assemble("media.wgsl").map_err(|e| e.to_string()).and_then(|t| parse(&t)) {
        Ok(m) => m,
        Err(e) => return (false, vec![e]),
    };
    let value = |name: &str| -> Option<u32> {
        let (_, c) = module.constants.iter().find(|(_, c)| c.name.as_deref() == Some(name))?;
        match module.global_expressions[c.init] {
            naga::Expression::Literal(naga::Literal::U32(v)) => Some(v),
            _ => None,
        }
    };
    let host = [
        ("MED_SOLID", MED_SOLID),
        ("MED_NESTS", MED_NESTS),
        ("MED_INTERIOR", MED_INTERIOR),
        ("MED_SCATTERS", MED_SCATTERS),
        ("MED_NULL", MED_NULL),
        ("MED_SSS", MED_SSS),
        ("MEDIUM_STACK", MEDIUM_STACK),
    ];
    let mut ok = true;
    let mut lines = Vec::new();
    for (name, v) in host {
        match value(name) {
            Some(w) if w == v => lines.push(format!("{name}: {v}, match")),
            found => {
                ok = false;
                lines.push(format!("{name}: MISMATCH host {v}, wgsl {found:?}"));
            }
        }
    }
    (ok, lines)
}
