---
name: io-formats
description: "Changes formshot's file handling: fsh-io (glTF/GLB, OBJ with MTL, STL, PLY, 3MF and FBX readers to a raw scene with texture slots, the clean-up pass with tangents, probe, a GLB writer, PNG and HDR readers and writers, an EXR writer, the IES reader, the layered PNG, JPEG, TIFF, OpenEXR and PSD writers of fsh_io::write), the render queue's files and name templates, import options, jobs, reimport and texture embedding in fsh-commands/src/ext/import and fsh-format (the .fshot stored ZIP with manifest, scene JSON, material JSON and binary meshes, deterministic save, validated load, atomic write, the JSONL command journal and recovery). Load for any import, export or project file change."
---

# IO Formats

## Purpose

Own the bytes that enter and leave the engine. Hands back a format change that opens every older file and saves byte-identical output for identical documents.

## Preconditions

State at 0.2.0: the `.fshot` layout is described in `docs/FILE-FORMAT.md` when that file is present, and in `native/HASHOUT_LOG.md` § fsh-format. glTF/GLB, OBJ, STL and PLY readers exist in fsh-io (`native/HASHOUT_LOG.md` § fsh-io); image and scene exporters are planned for later turns. Since then: 3MF (roxmltree and an own ZIP reader) and FBX (ufbx, native only) readers, ear clipping, MikkTSpace tangents in `RawScene::tangents`, instancing under rotation and mirroring, unit guesses with a confidence, `probe`, reader texture slots in the side tables `RawScene::extras` and `RawScene::images`, uvs stored v up by every reader; import options, jobs, re-import and texture embedding in `fsh-commands/src/ext/import/`; texture members named by SHA-256 (old names still load) and kept CAD sources under `sources/` in fsh-format. `docs/IMPORT.md` and `docs/FILE-FORMAT.md` describe them; STEP and IGES belong to `sub-skills/cad-and-handoffs/SUB-SKILL.md`.

## Procedure

1. Read `native/HASHOUT_LOG.md` § fsh-io and § fsh-format.
2. Readers produce a neutral raw scene and never touch the document directly; the result enters through the `scene.import` command, so an import is one undo step.
3. The clean-up pass (weld, normals, units, up axis, stand on floor) is the place for fixes, not the readers.
4. `.fshot` saves are stored (no compression), entries in a fixed order with fixed timestamps, so identical documents give identical bytes. A new entry gets a manifest version bump and a loader that still opens the older version.
5. Writes go to a temporary file and are renamed into place. Loads validate everything and refuse with a readable error; they never panic.
6. Never read outside the file's own folder for side files.
7. `RawMesh`, `RawMaterial` and `RawTexture` are built by full struct literals in fsh-commands/src/export.rs and fsh-io/src/family/handoff.rs; put new reader data in a side table on `RawScene` (as `tangents`, `extras` and `images` are) rather than a new field, or change every literal in the same change.
8. Uvs are stored v up (the image's first row at v = 1): a new reader converts on read, `write_glb` converts back. Tangents follow the stored uvs.
9. An import must stay one undo step and must not touch the document before `apply`: reading, cleaning, converting and embedding happen in `prepare`, which also runs on a job thread. Every reader polls `Watch` so cancel works.
10. Add a new material field to `fsh_scene::MATERIAL_FIELDS`, or fsh-format reloads it as a preserved unknown field. A new member kind keeps older files byte-identical on resave and says in `docs/FILE-FORMAT.md` what older engines do with it.
11. Output files go through `fsh_io::write` (`LayeredImage`, `WriteOptions`, `encode`, `write_file` through a `.part` file): integer formats take display-referred values, EXR and float TIFF scene-linear ones, and nothing there colour-manages. The render queue (`fsh-commands/src/ext/output/`) plans files per format, expands name templates (`naming.rs`), writes part files and renames them only when the whole job is written; its final denoise goes through the one helper `ext/output/denoise.rs`. docs/OUTPUT.md is the contract the window and agents code against. IES files are read by `fsh_io::ies` and never panic.

## Gate

Done when `cargo check` is clean for the touched crates (and `--target wasm32-unknown-unknown` for fsh-io, fsh-format and fsh-commands), a save, reopen and save of a sample gave identical bytes (compare hashes), an older sample still opened, and for a reader change every file of a corpus kept outside the repository imported, saved, was moved to a fresh folder, reopened with its textures and resaved identically, and truncated or bit-flipped copies gave errors, not panics.

## Hands back

The hashes, the samples used, and what was not run.

## Owned resources

None bundled. Related: `sub-skills/scene-document/SUB-SKILL.md`.
