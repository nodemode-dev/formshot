---
name: exchange
description: "Changes how formshot documents leave and arrive (P17, 0.12.0): the export scene (fsh_io::export::ExportScene) built by fsh-commands/src/exchange, the bake hook and fsh-bake, the GLB, OBJ, STL and PLY writers, the USD Stage with its usda text and usdc crate forms and USDZ packages, export.model and export.formats, the web configurator (export.web) and the spin viewer (export.spin), the 3DM, IFC and USD readers, MaterialX and PBR texture set import (material.probe_import, import_mtlx, import_maps) and the native import option. Load for any export, bake, exchange format or material import change."
---

# Exchange

## Purpose

Own the P17 exchange layer: `native/crates/fsh-commands/src/exchange/` (`build.rs`, `maps.rs`, `bake.rs`), `fsh-commands/src/ext/exchange.rs`, `ext/web.rs` with `ext/web/`, `ext/spin.rs` with `ext/spin/`, `ext/matimport.rs` with `ext/matimport/`; `native/crates/fsh-bake`; and in fsh-io `src/export/`, `src/usd/`, `src/rhino/`, `src/ifc/`, `src/mtlx.rs` with `src/mtlx/`, and `src/mapset.rs`. Hands back an exchange change whose files are byte-identical for an identical document, open cleanly in the outside tool that defines the format, and come back into FormShot with the losses the doc lists and no others.

## Preconditions

Every format has its contract in `docs/`: read it before the code and keep it true.

| Area | Contract | Code |
| --- | --- | --- |
| Export command, export scene, GLB, reopening | `docs/EXPORT.md` | `exchange/build.rs`, `maps.rs`, `ext/exchange.rs`, `fsh-io/src/export/` |
| Baking for export | `docs/BAKE.md` | `exchange/bake.rs`, `native/crates/fsh-bake` |
| USD text, the stage, export and import | `docs/USD.md` | `fsh-io/src/usd/` (`stage.rs`, `usda*.rs`, `build*.rs`, `import*.rs`) |
| usdc crate and USDZ | `docs/USDZ.md` | `fsh-io/src/usd/usdc.rs`, `usdc/`, `usdz.rs` |
| Web configurator | `docs/WEB-CONFIGURATOR.md` | `ext/web.rs`, `ext/web/` (`model.rs`, `light.rs`, `shadow.rs`, `viewer.js`, `index.html`, `viewer.css`) |
| Spin viewer | `docs/SPIN-VIEWER.md` | `ext/spin.rs`, `ext/spin/` (`assemble.rs`, `spin.js`, `index.html`, `spin.css`) |
| Rhino 3DM import | `docs/RHINO.md` | `fsh-io/src/rhino/` |
| IFC import | `docs/IFC.md` | `fsh-io/src/ifc/` |
| MaterialX and texture sets | `docs/MATERIAL-IMPORT.md` | `fsh-io/src/mtlx.rs`, `mtlx/`, `mapset.rs`, `ext/matimport.rs`, `ext/matimport/apply.rs` |

The rationale and what ran are in `native/HASHOUT_LOG.md` (§ fsh-io, § fsh-io · Rhino 3DM, § fsh-bake, § exchange: GLB export and the round trip, § Material import, and the fsh-commands entries for `ext/web.rs` and `ext/spin.rs`). Import options, jobs and the clean-up pass are `sub-skills/io-formats/SUB-SKILL.md`; adding a command is `sub-skills/command-registry/SUB-SKILL.md`.

## Procedure

1. **The export scene is the contract.** `fsh_io::export::ExportScene` sits between the document and every model writer: `exchange::build_scene` (with `BuildOptions`) is the only code that reads the document, and writers never do. Conventions are fixed in `docs/EXPORT.md` (metres, Y up, linear sRGB, column-major matrices, parents before children, one `ExportMesh` per document mesh, uvs v up, map transforms in `KHR_texture_transform` terms). A new writer reads the export scene and flips what its format needs; a new document feature is mapped in the builder once, or left out with a sentence in `warnings`.
2. **The bake hook.** When a material cannot be carried as mapped, the builder sets its `bake` with a `BakeReason` (Graph, Labels, Projection, MapSettings). With the `bake` option, `build_scene` calls `exchange::bake::apply`, which runs `fsh_bake::bake_export` on the evaluated document with textures from the session cache, replaces the maps with pictures, may add atlas meshes, and clears `bake` so no writer bakes twice. A baked texel is the material program evaluated as the CPU tracer's hit context builds it; change the program or hit context and the bake must follow.
3. **Writers.** GLB (`export/glb.rs`, `write_glb_scene`, with `KHR_materials_variants`, `KHR_lights_punctual`, `KHR_node_visibility` and the material extensions), OBJ with MTL and pictures, STL and PLY (binary or `ascii`), usda and usdc (`write_usd`, one `Stage` serialised by either form), and USDZ (`write_usdz`, AR mode: stored ZIP, layer first, data on 64-byte boundaries, preview surface only, no lights). `export.model` writes through a part file and rename; a writer naming a side file outside the export's folder is refused; it changes nothing in the document (level none) but is not read-only, so agents ask first. `file.export_model` and `formshot-engine convert` stay on GLB with the defaults.
4. **The USD Stage.** `fsh-io/src/usd/stage.rs` (`Stage`, `Prim`, `Property`, `Value`) is the neutral layer model shared by the text form, the crate form, the export builder (`stage_from_export`) and the importer (`raw_from_stage`); a new value or field is added to the stage once and mapped in both forms, so both hand the importer the same values. Losses through the stage are listed in `docs/USDZ.md`; do not add silent ones.
5. **Readers.** 3DM, IFC and USD are detected by their bytes in `fsh_io::read_model_bytes` and go through the shared clean-up and `file.import`, like every model. Each reader is FormShot's own (no openNURBS, IfcOpenShell or Pixar code linked); keep it that way and add no crate without the brief's leave and a `NOTICE.md` row. What is not read is counted in one warning per kind, never dropped quietly.
6. **Web and spin exports.** `export.web` writes a static folder that opens from `file://` with no server and no fetch: classic scripts only, binary data inlined as base64, pictures swapped only after decode. Its product is one GLB whose material variants are the valid configurations, with a per-configuration GLB fallback reported in warnings. `export.spin` queues one ordinary render job per view on a copy of the document (the open document, its history and dirty flag never change), assembles in a staging folder and renames it into place only when complete. Both answer `unsupported` on the WebAssembly engine, as `export.model` cannot write there. Their pages are FormShot's own code with no library and reserve their size before first paint.
7. **Material import.** `material.probe_import` reads without changing the document; `material.import_mtlx` and `material.import_maps` add materials in one undo step with images embedded by content (`fshot:textures/[sha256-32].[ext]`) and assign them to nothing. A bad input degrades per material, per connection or per image with a warning; only a missing path, a wrong file kind or nothing importable is an error.
8. **The native option.** A FormShot export carries each material's FormShot JSON (GLB `extras.formshot` with `native`, USD `customData.formshotMaterial` outside AR) and, in GLB, each light's (`formshot.light` in the glTF light's extras, so area lights and light sizes survive), and the import restores them exactly; `file.import {native: false}` (default true) calls `RawScene::drop_native` to read the file's own materials instead. Keep the JSON's `format` and `version` and the texture remapping in step with the reader.
9. **Determinism.** The same document gives the same bytes: GLB numbers in shortest `f32` form and fixed key order, usda written, parsed and written again identically, USDZ with a fixed date, the bake and its atlas in fixed order and independent of thread count. Any new map, set or hash iteration in a writer must be ordered.
10. **Damaged input never panics.** Every count and offset is checked before allocation, nesting and reference loops are bounded, decompression stops at the declared size, and checksums are checked where the format has them (Rhino CRC-32, ZIP CRCs, zlib Adler-32). A damaged record is skipped and counted; a file whose content all fails is `malformed`; an unknown version or value type is `unsupported` with what was not understood named.

## Gate

Done when `cargo check -p fsh-io -p fsh-bake -p fsh-commands` and `cargo check --target wasm32-unknown-unknown -p fsh-io -p fsh-commands` are clean, `cargo clippy -p [crate] --all-targets -- -D warnings` passes for each changed crate, and the changed path ran against the outside tool that defines it, from a scratch folder outside the repository:

- GLB: the Khronos glTF validator (npm `gltf-validator`) with 0 errors, then the round trip of `docs/EXPORT.md` (reimport, CPU render, mean absolute difference against the original, with and without the FormShot JSON), and the same document exported twice with equal hashes.
- USD and USDZ: Pixar's library (usd-core in a venv) opens the file with the written values, UsdValidation and the compliance checker with ARKit rules report 0 errors, Pixar-written files read back with equal bounds, and a written, parsed and rewritten layer gives identical bytes.
- Bake: a scratch program comparing baked pictures with the tracer's passes at the same points, and two runs with 1 and 2 threads giving identical pictures.
- 3DM: files written by rhino3dm in each archive version read with the expected nodes, materials and units; IFC: element bounds against ifcopenshell; MaterialX: MaterialX's published example documents probed and imported.
- Web and spin: the folder opened from `file://` in headless Chrome with the CPU throttled 4x (no console errors, layout shift measured, every configuration or view shown), and `export.web_status` or `export.spin_status` followed to done and a cancel checked.
- Every reader or decoder touched: thousands of truncated, bit-flipped or shuffled copies give errors or partial scenes, never a panic.

## Hands back

The outside tools and their versions, the hashes, the round-trip numbers, the warnings each export gave, and what was not run (Safari, a real GPU, platforms other than Linux).

## Owned resources

None bundled. Related: `sub-skills/io-formats/SUB-SKILL.md`, `sub-skills/materials/SUB-SKILL.md`, `sub-skills/command-registry/SUB-SKILL.md`, `sub-skills/verification/SUB-SKILL.md`.
