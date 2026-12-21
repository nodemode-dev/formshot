//! FormShot GPU path tracer on wgpu (Vulkan, Metal, Direct3D 12, GL and WebGPU): adapter choice, flat scene
//! buffers, accumulation, WGSL modules and the engine API shaped like fsh-render-cpu's.

mod accum;
mod bsdf_tables;
mod context;
#[cfg(not(target_arch = "wasm32"))]
mod denoise;
mod emissive;
mod env;
mod error;
pub mod fibres;
pub mod geo;
mod host;
#[cfg(not(target_arch = "wasm32"))]
mod hwaccel;
pub mod layout;
pub mod lighting;
mod lights;
pub mod media;
mod pipeline;
mod refusals;
mod renderer;
mod scene;
pub mod shaders;
mod sky;
pub mod spectral;
pub mod texpack;
mod traversal;
pub mod transport;
#[cfg(feature = "validate")]
pub mod validate;

pub use accum::{
    accumulation_fits, film_layout_entries, pass_records, rows_per_band, rows_per_band_records, Accumulator, GpuFramebuffer, RETIRED_BIT,
};
pub use bsdf_tables::BsdfTables;
pub use context::{AdapterReport, ContextOptions, GpuContext, LimitsReport};
#[cfg(not(target_arch = "wasm32"))]
pub use denoise::{DenoiseTable, DeviceDenoise, GpuDenoiser, DENOISE_SOURCE};
pub use emissive::{instance_inputs, EmissiveTable};
pub use env::{build_environment, EnvTables};
pub use error::{GpuError, Result};
pub use host::{append_programs, build_materials, material_record, mesh_attributes, set_camera, set_settings, sobol_table, HostScene};
#[cfg(not(target_arch = "wasm32"))]
pub use hwaccel::{hw_layout_entries, HwAccel};
pub use lights::{LampSpec, LightTable};
pub use pipeline::{cache_file, CacheStatus, Constants, Kernel};
pub use refusals::{
    program_refusal, Refusal, RefusalKind, Refusals, SizeEstimate, GPU_OPCODES, GPU_PROCEDURALS, MAX_SIDE, OP_LABEL,
};
pub use renderer::{
    develop_means, Features, GpuRenderer, RendererOptions, ADAPTIVE_ENTRY, DEFAULT_TIME_BUDGET, KERNEL_ENTRY, PASS_MEMORY,
};
pub use scene::{scene_layout_entries, Changes, GpuScene, TEXTURE_MEMORY};
pub use traversal::{AccelReport, GpuStats, Traversal, TraversalMode, TraversalReport, TRAVERSAL_ENV};

/// Plan phases still ahead of the GPU engine.
pub const ARRIVES_IN: &str = "P3 GPU tracer";

/// What the GPU engine does not do yet or has not been shown to do, each with the plan phase it belongs to.
pub fn refusals() -> Vec<&'static str> {
    vec![
        "material programs (textures, procedurals, graphs, labels) run in a WGSL interpreter; a program that fails its \
         check or names a procedural without a WGSL port is refused (material_program) and renders on the CPU \
         (P7 Materials)",
        "texture footprints follow one ray cone per path (no curvature spread at bounces), so mip choices after a \
         bounce are approximate (P7 Materials)",
        "hardware ray-query traversal has run only on a software Vulkan implementation, never on ray-tracing hardware; \
         the software BVH traversal is the fallback everywhere (P3 GPU tracer)",
        "no ray queries in WebAssembly: WebGPU offers none, so the browser engine always uses the software traversal \
         (P4 Live viewport)",
        "the megakernel has not run in a browser here: software WebGPU runs out of memory compiling it (P4 Live viewport)",
        "the GPU denoiser runs natively only; the browser engine and films split into several bands are denoised on \
         the CPU (P12 Denoise)",
        "no GPU nested media, subsurface or volumes (P15 Advanced transport)",
        "scenes with moving parts (motion blur) always trace with the software traversal: ray-query structures hold \
         still instances (P14 Animation)",
    ]
}

/// True when some adapter here can run the engine (enumerates adapters; native only).
#[cfg(not(target_arch = "wasm32"))]
pub fn available() -> bool {
    GpuContext::adapters(&ContextOptions::default()).iter().any(|r| r.usable)
}
