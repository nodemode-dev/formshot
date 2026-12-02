---
name: cpu-tracer
description: "Changes formshot's CPU rendering path: fsh-accel (two-level SAH BVH, watertight triangle test, Intersector) and fsh-render-cpu (tiles on rayon, next-event estimation, MIS, roulette, environment importance sampling, sky, analytic lights, shadow-catcher ground, thin lens, progressive passes, develop and tone maps, the a-trous denoiser). Load for any change to how a picture is made, its speed or its determinism."
---

# CPU Tracer

## Purpose

Own the specification engine. The CPU picture is the reference the planned GPU tracer (0.3.0) must match, so correctness and determinism come before speed. Hands back a change with a measured picture.

## Preconditions

State at 0.2.0: fsh-accel is built and measured (about 1.6 Mrays/s on 2 threads for a 200k-triangle sphere instanced 100 times, 0 leaks in the watertight probe). The renderer's own state is in `native/HASHOUT_LOG.md` § fsh-render-cpu; read it before assuming a feature exists.

## Procedure

1. Read `native/HASHOUT_LOG.md` § fsh-accel and § fsh-render-cpu.
2. Rays: rebuild hit points from the triangle corners (`Scene::hit_point`), not `ray.at(t)`; spawn secondary rays with `Ray::spawn` so the offset rule holds.
3. Samples: draw every random number from fsh-core's sampler at the dimension `bounce_dim` gives. Do not add a thread-local RNG: the exit test is a picture identical byte for byte across thread counts.
4. Materials come only through `fsh_materials::Bsdf`; delta lobes are never MIS-weighted.
5. Lights and the sky use `SCENE_UNITS_PER_NIT` from fsh-scene for photometry.
6. A change that alters pictures gets a CHANGELOG line written for a person ("glass edges are less noisy"), not a formula.

## Gate

Done when `cargo check` is clean for the touched crates, and `./formshot render` on a sample scene ran at two thread counts with identical output bytes, plus a before and after timing if speed was the point.

## Hands back

The pictures' paths, the hashes, the timings and what was not run.

## Owned resources

None bundled. Related: `sub-skills/materials/SUB-SKILL.md`, `sub-skills/engine-core/SUB-SKILL.md`, `sub-skills/verification/SUB-SKILL.md`.
