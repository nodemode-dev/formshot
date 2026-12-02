---
name: materials
description: "Changes fsh-materials, formshot's layered surface BSDF: SurfaceInputs, EON diffuse, anisotropic GGX with visible-normal sampling, dielectric and F82-tint conductor Fresnel, coat, rough transmission, fuzz, lobe selection, and the directional-albedo tables for energy compensation. Load for any change to how a surface reflects or transmits light."
---

# Materials

## Purpose

Own `native/crates/fsh-materials`. One surface model, with field meanings that follow the OpenPBR Surface specification, serves every material. Hands back a lobe change that still passes the white furnace and agrees with its own pdf.

## Preconditions

State at 0.2.0: built and measured with a scratch program (white furnace 0.98 to 1.07 across nine presets, sample against pdf agreement within 0.003). Not built: thin film, subsurface, dispersion, coat darkening, measured metals (planned for 0.9.0 to 0.10.0 with advanced transport). Material presets and the node graph are planned for 0.5.0 to 0.6.0.

## Procedure

1. Read `native/HASHOUT_LOG.md` § fsh-materials: which paper each lobe follows, the layering formula and the table sizes.
2. Directions are world space, unit, pointing away from the surface. `eval` returns value including the cosine.
3. A new lobe needs eval, sample and pdf that agree, an entry in lobe selection, and an albedo for the layer above to scale by.
4. Tables are computed by our own integration at first use; never paste a published table. Keep them deterministic for any thread count.
5. `eval`, `sample` and `pdf` must not allocate.
6. `fsh-scene`'s `SurfaceParams` holds the stored fields; a new stored field changes the document, so load `sub-skills/scene-document/SUB-SKILL.md` too.

## Gate

Done when `cargo check -p fsh-materials` is clean and a scratch program outside the repo printed the white furnace range and the sample against pdf agreement for the changed lobe.

## Hands back

The furnace and pdf numbers before and after.

## Owned resources

None bundled. Related: `sub-skills/cpu-tracer/SUB-SKILL.md`.
