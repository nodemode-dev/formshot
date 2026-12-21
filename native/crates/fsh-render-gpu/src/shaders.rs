use crate::error::{GpuError, Result};

/// Every WGSL file of `src/shaders/`, embedded at build time, by file name.
pub const SOURCES: &[(&str, &str)] = &[
    ("bindings.wgsl", include_str!("shaders/bindings.wgsl")),
    ("bindings_hw.wgsl", include_str!("shaders/bindings_hw.wgsl")),
    ("sampler.wgsl", include_str!("shaders/sampler.wgsl")),
    ("plumbing.wgsl", include_str!("shaders/plumbing.wgsl")),
    ("traverse_common.wgsl", include_str!("shaders/traverse_common.wgsl")),
    ("traverse_sw.wgsl", include_str!("shaders/traverse_sw.wgsl")),
    ("math.wgsl", include_str!("shaders/math.wgsl")),
    ("bsdf_tables.wgsl", include_str!("shaders/bsdf_tables.wgsl")),
    ("bsdf.wgsl", include_str!("shaders/bsdf.wgsl")),
    ("camera.wgsl", include_str!("shaders/camera.wgsl")),
    ("env.wgsl", include_str!("shaders/env.wgsl")),
    ("trace.wgsl", include_str!("shaders/trace.wgsl")),
    ("traverse_hw.wgsl", include_str!("shaders/traverse_hw.wgsl")),
    ("trace_hw.wgsl", include_str!("shaders/trace_hw.wgsl")),
    ("texture.wgsl", include_str!("shaders/texture.wgsl")),
    ("procedural.wgsl", include_str!("shaders/procedural.wgsl")),
    ("program.wgsl", include_str!("shaders/program.wgsl")),
    ("cutaway.wgsl", include_str!("shaders/cutaway.wgsl")),
    ("fibres.wgsl", include_str!("shaders/fibres.wgsl")),
    ("edges.wgsl", include_str!("shaders/edges.wgsl")),
    ("surface.wgsl", include_str!("shaders/surface.wgsl")),
    ("lighting.wgsl", include_str!("shaders/lighting.wgsl")),
    ("lights.wgsl", include_str!("shaders/lights.wgsl")),
    ("env_extras.wgsl", include_str!("shaders/env_extras.wgsl")),
    ("catcher.wgsl", include_str!("shaders/catcher.wgsl")),
    ("features.wgsl", include_str!("shaders/features.wgsl")),
    ("media.wgsl", include_str!("shaders/media.wgsl")),
    ("integrator.wgsl", include_str!("shaders/integrator.wgsl")),
    ("kernel.wgsl", include_str!("shaders/kernel.wgsl")),
    ("adaptive.wgsl", include_str!("shaders/adaptive.wgsl")),
    ("motion.wgsl", include_str!("shaders/motion.wgsl")),
    ("spectral.wgsl", include_str!("shaders/spectral.wgsl")),
];

/// Entry modules: each assembles into one compute shader with entry point `main`.
pub const KERNELS: &[&str] = &["kernel.wgsl", "adaptive.wgsl", "plumbing.wgsl"];

/// The embedded text of one file.
pub fn source(name: &str) -> Option<&'static str> {
    SOURCES.iter().find(|(n, _)| *n == name).map(|(_, s)| *s)
}

/// Assembles `entry` from the embedded files.
pub fn assemble(entry: &str) -> Result<String> {
    assemble_with(entry, &|n| source(n).map(str::to_owned))
}

/// The module every kernel includes for `trace_closest` and `trace_occluded` (software BVH traversal).
pub const TRACE_MODULE: &str = "trace.wgsl";
/// The module that replaces `TRACE_MODULE` in the hardware variant (ray queries, bind group 2).
pub const TRACE_HW_MODULE: &str = "trace_hw.wgsl";

/// The file name a lookup reads for `name` in the software (`hardware` false) or hardware kernel variant.
pub fn variant_name(name: &str, hardware: bool) -> &str {
    if hardware && name == TRACE_MODULE {
        TRACE_HW_MODULE
    } else {
        name
    }
}

/// Assembles `entry` from the embedded files as the software or the hardware traversal variant.
pub fn assemble_variant(entry: &str, hardware: bool) -> Result<String> {
    assemble_with(entry, &|n| source(variant_name(n, hardware)).map(str::to_owned))
}

/// Assembles `entry` with a caller's file lookup: `#include "name"` lines are replaced by that file once per module
/// (later includes of the same file are dropped), and `enable` directives from any file move to the top.
pub fn assemble_with(entry: &str, lookup: &dyn Fn(&str) -> Option<String>) -> Result<String> {
    let mut done: Vec<String> = Vec::new();
    let mut enables: Vec<String> = Vec::new();
    let mut body = String::new();
    expand(entry, lookup, &mut done, &mut Vec::new(), &mut enables, &mut body)?;
    let mut out = String::with_capacity(body.len() + 64);
    for e in &enables {
        out.push_str(e);
        out.push('\n');
    }
    out.push_str(&body);
    Ok(out)
}

fn include_target(line: &str) -> Option<&str> {
    let rest = line.trim().strip_prefix("#include")?.trim();
    rest.strip_prefix('"')?.strip_suffix('"')
}

fn expand(
    name: &str,
    lookup: &dyn Fn(&str) -> Option<String>,
    done: &mut Vec<String>,
    stack: &mut Vec<String>,
    enables: &mut Vec<String>,
    out: &mut String,
) -> Result<()> {
    if done.iter().any(|d| d == name) {
        return Ok(());
    }
    if stack.iter().any(|d| d == name) {
        return Err(GpuError::Shader(format!("include cycle through {name}")));
    }
    let text = lookup(name).ok_or_else(|| GpuError::Shader(format!("no shader file {name}")))?;
    stack.push(name.to_owned());
    for line in text.lines() {
        if let Some(target) = include_target(line) {
            expand(target, lookup, done, stack, enables, out)?;
        } else if line.trim_start().starts_with("enable ") {
            let e = line.trim().to_owned();
            if !enables.contains(&e) {
                enables.push(e);
            }
        } else {
            out.push_str(line);
            out.push('\n');
        }
    }
    stack.pop();
    done.push(name.to_owned());
    Ok(())
}

/// 64-bit FNV-1a hash of an assembled shader, for cache keys.
pub fn shader_hash(text: &str) -> u64 {
    fsh_core::sampler::hash_bytes(text.as_bytes())
}
