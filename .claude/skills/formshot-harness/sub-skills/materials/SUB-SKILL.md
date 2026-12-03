---
name: materials
description: "Changes fsh-materials, formshot's layered surface BSDF: SurfaceInputs, EON diffuse, anisotropic GGX with visible-normal sampling, dielectric and F82-tint conductor Fresnel, coat, rough transmission, fuzz, lobe selection, and the directional-albedo tables for energy compensation; and the material system: types, texture slots, graphs and node kinds, the compiler, the material program and its interpreter, procedural patterns, texture filtering and preview maps. Load for any change to how a surface reflects or transmits light or how a material is described or compiled."
---

# Materials

## Purpose

Own `native/crates/fsh-materials`. One surface model, with field meanings that follow the OpenPBR Surface specification, serves every material. Hands back a lobe change that still passes the white furnace and agrees with its own pdf.

## Preconditions

State at 0.2.0: built and measured with a scratch program (white furnace 0.98 to 1.07 across nine presets, sample against pdf agreement within 0.003). Not built: subsurface and coat darkening (planned with advanced transport). Thin film (Belcour and Barla's Airy reflectance, `film.rs`) and dispersion (a Cauchy law and one hero colour channel per path, `optics.rs`) are built, per material and constant, applied after the program in both tracers. Since then the material system landed, described in `docs/MATERIALS.md`: 18 types as presets of the one model (`fsh-scene/src/types.rs`), texture slots (`slots.rs`), graphs with 18 node kinds (`graph.rs`), the compiler (`compile.rs`) to a `Program` of 24 opcodes (`fsh-materials/src/program.rs`), the interpreter (`interp.rs`), texture pixel types and the `TextureSampler` seam (`texture.rs`), ten procedural patterns in Rust (`procedural/`) and WGSL (`fsh-render-gpu/src/shaders/procedural.wgsl`, not yet included in the kernel), and the preview bake (`preview.rs`). Labels (`fsh-scene/src/labels.rs`, opcode 24) compile after slots and graph. Both tracers run programs: the CPU through `Program::evaluate` in fsh-render-cpu's `Geometry::shade`, the GPU through `program.wgsl` with textures packed by `texpack.rs`; textures are decoded by `fsh_io::decode_image` and loaded by `fsh-commands/src/textures.rs`, sampled by `sample.rs` and `texture.wgsl` identically. `material.preview_maps` samples the session's texture cache too. Images named by path in commands are embedded into the project when the command runs (`textures::embed_command_path`); program-changed normals are clamped in both integrators (`clamp_bent_normal`); procedural Normal outputs compile through a NormalMap step.

## Procedure

1. Read `native/HASHOUT_LOG.md` § fsh-materials: which paper each lobe follows, the layering formula and the table sizes.
2. Directions are world space, unit, pointing away from the surface. `eval` returns value including the cosine.
3. A new lobe needs eval, sample and pdf that agree, an entry in lobe selection, and an albedo for the layer above to scale by.
4. Tables are computed by our own integration at first use; never paste a published table. Keep them deterministic for any thread count.
5. `eval`, `sample` and `pdf` must not allocate.
6. `fsh-scene`'s `SurfaceParams` holds the stored fields; a new stored field changes the document, so load `sub-skills/scene-document/SUB-SKILL.md` too.
7. A constant material must stay a constant program whose `base` is bit-identical to `surface_inputs(params, None)`: the zero-cost path and the identity of older renders depend on it.
8. A new opcode changes `Op`, the encoder, the disassembler, `fold` if it is pure, the interpreter, and later the WGSL interpreter; keep every integer in the encoded blob below 2^24 (the GPU reads it from a float buffer) and update `docs/MATERIALS.md`.
9. A new node kind adds a `GraphOp`, its entry in `graph_kinds()` (sockets, defaults, settings), its compile arm and conversion rules; a procedural kind adds the Rust body and the WGSL port with the same pcg3d hashing, checked against each other on a software GPU (floats within 1e-4) and anti-aliased by the footprint.
10. A type's defaults are data the library builds on: change a type only with `docs/MATERIALS.md` and check that the presets of that type (`assets/library`) still mean what they say.

## Gate

Done when `cargo check -p fsh-materials` is clean and a scratch program outside the repo printed the white furnace range and the sample against pdf agreement for the changed lobe. For the material system: every type creates, compiles and round-trips; old projects load and resave byte-identically and render byte-identically; `material.program` disassembles the changed case; a procedural change compares CPU and WGSL over thousands of points.

## Hands back

The furnace and pdf numbers before and after.

## Owned resources

None bundled. Related: `sub-skills/cpu-tracer/SUB-SKILL.md`.
