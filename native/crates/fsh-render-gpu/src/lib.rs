//! FormShot GPU path tracer: not written yet. Every image comes from fsh-render-cpu until P3; this crate only states what is missing.

/// Plan phase in which the GPU engine starts to exist at all.
pub const ARRIVES_IN: &str = "P3 GPU tracer";

/// What the GPU engine does not do yet, each with the plan phase it arrives in. Today that is everything.
pub fn refusals() -> Vec<&'static str> {
    vec![
        "no GPU tracing at all: compute megakernel over the shared BVH (P3 GPU tracer)",
        "no bytecode material interpreter or pipeline cache (P3 GPU tracer)",
        "no hardware ray-query path (P3 GPU tracer)",
        "no agreement check against the CPU specification engine (P3 GPU tracer)",
        "no WebAssembly and WebGPU viewport, no solid, wireframe or material-preview modes (P4 Live viewport)",
        "no GPU node-graph materials (P7 Materials)",
        "no GPU denoiser (P12 Denoise)",
        "no GPU nested media, subsurface, volumes or spectral mode (P15 Advanced transport)",
    ]
}

/// Always false: there is no GPU renderer in this build.
pub fn available() -> bool {
    false
}
