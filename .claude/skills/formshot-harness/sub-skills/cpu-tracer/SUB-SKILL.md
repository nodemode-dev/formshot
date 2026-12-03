---
name: cpu-tracer
description: "Changes formshot's CPU rendering path: fsh-accel (two-level SAH BVH, watertight triangle test, Intersector) and fsh-render-cpu (tiles on rayon, next-event estimation, MIS, roulette, environment importance sampling, the simple and Hosek-Wilkie skies, analytic lights with spread, IES and links, shadow-catcher ground, every camera projection, progressive and render passes, develop with grade, effects and display transforms, OpenColorIO through fsh-ocio, the fsh-denoise and fsh-oidn denoisers). Load for any change to how a picture is made, its speed or its determinism."
---

# CPU Tracer

## Purpose

Own the specification engine. The CPU picture is the reference the GPU tracer (planned for 0.3.0, now built in fsh-render-gpu) must match within 0.005 mean absolute difference, so correctness and determinism come before speed. Hands back a change with a measured picture.

## Preconditions

State at 0.2.0: fsh-accel is built and measured (about 1.6 Mrays/s on 2 threads for a 200k-triangle sphere instanced 100 times, 0 leaks in the watertight probe). The renderer's own state is in `native/HASHOUT_LOG.md` § fsh-render-cpu; read it before assuming a feature exists. Since then the renderer gained inline execution (forced on wasm32), an installable clock, reduced-resolution passes with upscaling, adaptive sampling, region resets with `update_materials`, first-hit instance ids, emissive surfaces sampled as lights, and the public `spec` module that the GPU port reads.

## Procedure

1. Read `native/HASHOUT_LOG.md` § fsh-accel and § fsh-render-cpu.
2. Rays: rebuild hit points from the triangle corners (`Scene::hit_point`), not `ray.at(t)`; spawn secondary rays with `Ray::spawn` so the offset rule holds.
3. Samples: draw every random number from fsh-core's sampler at the dimension `bounce_dim` gives. Do not add a thread-local RNG: the exit test is a picture identical byte for byte across thread counts.
4. Materials come only through `fsh_materials::Bsdf`; delta lobes are never MIS-weighted.
5. Lights and the sky use `SCENE_UNITS_PER_NIT` from fsh-scene for photometry.
6. A change that alters pictures gets a CHANGELOG line written for a person ("glass edges are less noisy"), not a formula.
7. A new draw, light, table or integrator step is recorded in `src/spec.rs` (`DRAW_ORDER` and the exported tables), then ported to the GPU through `sub-skills/gpu-tracer/SUB-SKILL.md`; until it is ported, the GPU engine must refuse the feature so the job stays on the CPU.
8. Never call `std::time::Instant` or spawn threads on a path that runs on wasm32: use the renderer's clock and `Execution::Inline`.
9. At a hit the order is fixed and the GPU copies it: shaded inputs (the program through `Geometry::shade` with the ray-cone footprint, else the constant `program.base` with the tint), regularisation, opacity, then the dispersion hero channel on the evaluated ior, then `Bsdf::new_optics` when the instance has a film. Constant materials never run the interpreter and must render byte-identically to earlier builds. Textures reach the renderer only through `Renderer::set_textures`.
10. Lighting, cameras, passes: every new document field has a neutral value that takes the old arithmetic path (spread 180, softness 0, no IES, no links, `Sky.model` simple, no passes), so prove byte identity on the templates for scenes that do not use a feature. Formulas come from `fsh_scene::lighting::eval` (the reference code) and docs/LIGHTING.md; IES tables reach the renderer through `Renderer::set_ies`; the camera still draws only the `DIM_LENS` pair. A contribution added to the beauty must also be fed to the pass classifier (`PassSample`) so the nine light passes keep summing to the beauty.
11. Develop: `fsh_render_cpu::develop` is the one develop for every picture (the GPU renderer and the window's WGSL port follow it); grade and effects must be skipped entirely at their defaults so a default style stays byte-identical, and 8-bit codes come from `Quantizer`. OpenColorIO goes only through the `OcioBackend` adapter (`install_ocio` links fsh-ocio). The denoiser is fsh-denoise; change its algorithm there, keep `exp_neg` and the tap order (the GPU port must match within 1e-3), and check bit identity across thread counts. docs/IMAGE.md and docs/DENOISE.md describe both.

## Gate

Done when `cargo check` is clean for the touched crates (and for wasm32 when the change touches the renderer), `./formshot render` on a sample scene ran at two thread counts with identical output bytes, plus a before and after timing if speed was the point, and `formshot-engine bench` on a software Vulkan or GL adapter still shows the GPU within tolerance of the CPU.

## Hands back

The pictures' paths, the hashes, the timings and what was not run.

## Owned resources

None bundled. Related: `sub-skills/materials/SUB-SKILL.md`, `sub-skills/engine-core/SUB-SKILL.md`, `sub-skills/verification/SUB-SKILL.md`.
