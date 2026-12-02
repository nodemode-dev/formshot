---
name: engine-core
description: "Changes fsh-core, formshot's std-only base crate: Vec2/3/4, Quat, Mat4, Transform, Ray, Aabb, Frame, Rgb in ACEScg and sRGB conversion, render ids and document keys, LengthUnit, the Owen-scrambled Sobol sampler with its PCG fallback, sampling warps and MIS heuristics. Load before touching any of these or the sampler's dimension layout."
---

# Engine Core

## Purpose

Own `native/crates/fsh-core`, the types every other crate shares. Hands back a change that keeps the conventions and determinism the renderers rely on.

## Preconditions

State at 0.2.0: built and checked (`cargo check -p fsh-core` clean). Conventions: right-handed, Y up, metres, radians. `Mat4` is row-major and acts on column vectors. Colours are scene-linear ACEScg (`Rgb`), a type apart from `Vec3`. The crate has no dependencies; keep it that way (serde helpers for its types live in `fsh-scene/src/ser.rs`).

## Procedure

1. Read `native/HASHOUT_LOG.md` § fsh-core first: the ray offset, the slab test widening, the lat-long convention and the colour matrices are decisions with reasons.
2. The sampler is a pure function of (pixel, sample, dimension, seed). Dimensions 0 to 5 are camera and time; each bounce takes 8 from `6 + 8*bounce`. Never take a dimension outside `bounce_dim` or reuse one, or CPU and GPU pictures drift apart.
3. Sobol direction numbers are generated at first use (`warm_up()`); they are not copied from any table. Changing the search changes every picture: say so in the CHANGELOG.
4. Public functions return `Result` on bad input instead of panicking; `Index` on vectors is the one programmer-error panic.
5. One-line `///` docs on public items only; rationale in the HASHOUT log.

## Gate

Done when `cargo check -p fsh-core` is clean, every dependent crate still checks, and a throwaway program outside the repo printed the numbers the change claims (for example identical sampler output across thread counts).

## Hands back

The symbols changed, the dependents checked, and the numbers printed.

## Owned resources

None bundled. Related: `sub-skills/cpu-tracer/SUB-SKILL.md`, `sub-skills/verification/SUB-SKILL.md`.
