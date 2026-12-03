---
name: gpu-tracer
description: "Changes formshot's GPU path tracer, fsh-render-gpu on wgpu 30: the WGSL megakernel and its 21 modules, the bind groups and struct layouts shared with layout.rs, the software BVH and hardware ray-query traversals, refusals, the driver (bands, time budget, scale, adaptive, readback), and the device choice and CPU fallback ladder in fsh-commands. Load for any change to how the GPU makes a picture, to its buffers or shaders, or to which device renders."
---

# GPU Tracer

## Purpose

Own `native/crates/fsh-render-gpu` and the GPU side of `fsh-commands` (`gpu.rs`, `device.rs`). The GPU picture must match the CPU picture: same sampler, draw order, BSDF and tables, so the paths are the same sample for sample. Hands back a change with a measured parity number against the CPU.

## Preconditions

State now: the megakernel renders everything the CPU path renders, with parity within 0.00006 mean absolute difference on four scenes; ray queries are refined to give the software path's hits. It has run only on software drivers: lavapipe Vulkan (with ray queries), SwiftShader Vulkan, llvmpipe OpenGL and SwiftShader WebGPU in headless Chromium. Metal, Direct3D 12 and real GPUs are untested; the full kernel does not compile in software WebGPU (out of memory). Read `docs/GPU-ENGINE.md` and `native/HASHOUT_LOG.md` § fsh-render-gpu first.

## Procedure

1. A change to sampling, lights, materials or the integrator lands on the CPU first (`sub-skills/cpu-tracer/SUB-SKILL.md`), then is ported in the same order of operations, using `fsh_render_cpu::spec` (draw order, tables) as the authority.
2. Layouts: change a struct in `src/layout.rs` and `src/shaders/bindings.wgsl` together; the `validate` feature compares them member by member. Never add a storage binding (8 per stage is the WebGPU default): pack data into `tables` or a uniform. Never use `arrayLength()` for counts.
3. WGSL: add every new file to `shaders::SOURCES`; include through `trace.wgsl`, not a traversal file, so the hardware variant still assembles. Keep one call site per heavy routine (trace, occlusion, BSDF build, BSDF sample) per loop iteration. Never write infinity, NaN or the largest float as a constant expression; use `f32_inf()` and the NaN-safe helpers in `math.wgsl`.
4. Materials stay data: a material edit must never change an override constant or compile a kernel. Run-time switches (adaptive sampling, the render region) are Frame flags, not override constants, so toggling them never compiles; the override constants are only lamps, catcher, normals, programs, passes and lighting. On WebAssembly a scene that no compiled kernel covers fails with a `Shader` error until the caller awaits `specialise_async()`.
5. Refusals: a scene the GPU cannot hold or would draw differently gets a `Refusals` entry (Limit or Feature) with a plain message, so the engine sends it to the CPU with that note.
6. Develop on software drivers: `VK_ICD_FILENAMES=<lvp_icd json> formshot-engine devices`, then `render sample out.png --device gpu` and `bench`. `RendererOptions::shader_dir` loads WGSL from a folder without rebuilding.
6a. Material programs, textures and optics: the material record is 160 bytes (program offset and `MAT_PROGRAM`, then thin film and dispersion), Frame 304 (`textures`), vertices are strided 16-byte attribute slots (normal, uv pairs, tangent by instance flags), and textures and program blobs live in `tables`. A new opcode lands in fsh-materials first, then in `program.wgsl` and `GPU_OPCODES`; a new procedural in `procedural.wgsl` and `GPU_PROCEDURALS`; the hit context and ray cone must stay exactly the CPU's (`Geometry::hit_context`). Compare interpreted values with `Program::evaluate` over many random hit contexts, not only pictures.
6b. Lighting, cameras and passes: Frame is now 336 bytes (a 108-byte camera block; `lighting` replaced pad0), Band 64 bytes (`pass_mask`, `pass_stride`, `ao_distance`), and there are six override constants (`USE_PASSES` and `USE_LIGHTING` added). Lamp extras, IES tables, link masks, pins, dome and pictures are the lighting block in `tables` (`src/lighting.rs` builds it, `shaders/lighting.wgsl` reads it; masks are indexed by GPU instance); pass records follow each pixel's record in the film, and every kernel indexes the beauty at `pixel * max(pass_stride, 1)`. A neutral scene must keep `Frame.lighting` NONE and render byte-identically. Compare against infinity on the bits (`is_inf_pos`), never with `!=`: Metal fast math may fold it. The sky sun's limb term rides in its light record's `cos_inner`. docs/GPU-ENGINE.md has every offset.
7. Rationale, measurements and what did not run go to `native/HASHOUT_LOG.md` § fsh-render-gpu.

## Gate

Done when `cargo check -p fsh-render-gpu` passes natively and for `wasm32-unknown-unknown`, naga validation (feature `validate`) passes for the software and hardware kernels, and `formshot-engine bench` (or a parity program outside the repo) shows the GPU within 0.005 mean absolute difference of the CPU on lavapipe and on llvmpipe GL. New WGSL is also compiled once in headless Chromium when the change touches the window's engine.

## Hands back

The parity numbers per scene and device, timings, and which drivers did not run.

## Owned resources

None bundled. Related: `sub-skills/cpu-tracer/SUB-SKILL.md`, `sub-skills/materials/SUB-SKILL.md`, `sub-skills/viewport/SUB-SKILL.md`, `sub-skills/verification/SUB-SKILL.md`.
