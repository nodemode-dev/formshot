---
name: io-formats
description: "Changes formshot's file handling: fsh-io (glTF/GLB, OBJ with MTL, STL and PLY readers to a raw scene, the clean-up pass, a GLB writer, PNG and HDR readers and writers, an EXR writer) and fsh-format (the .fshot stored ZIP with manifest, scene JSON, material JSON and binary meshes, deterministic save, validated load, atomic write, the JSONL command journal and recovery). Load for any import, export or project file change."
---

# IO Formats

## Purpose

Own the bytes that enter and leave the engine. Hands back a format change that opens every older file and saves byte-identical output for identical documents.

## Preconditions

State at 0.2.0: the `.fshot` layout is described in `docs/FILE-FORMAT.md` when that file is present, and in `native/HASHOUT_LOG.md` § fsh-format. glTF/GLB, OBJ, STL and PLY readers exist in fsh-io (`native/HASHOUT_LOG.md` § fsh-io); more importers (3MF, FBX) are planned for 0.5.0 to 0.6.0, STEP and IGES through FormCAD's kernel worker for the same turn, and image and scene exporters for later turns.

## Procedure

1. Read `native/HASHOUT_LOG.md` § fsh-io and § fsh-format.
2. Readers produce a neutral raw scene and never touch the document directly; the result enters through the `scene.import` command, so an import is one undo step.
3. The clean-up pass (weld, normals, units, up axis, stand on floor) is the place for fixes, not the readers.
4. `.fshot` saves are stored (no compression), entries in a fixed order with fixed timestamps, so identical documents give identical bytes. A new entry gets a manifest version bump and a loader that still opens the older version.
5. Writes go to a temporary file and are renamed into place. Loads validate everything and refuse with a readable error; they never panic.
6. Never read outside the file's own folder for side files.

## Gate

Done when `cargo check` is clean for the touched crates, a save, reopen and save of a sample gave identical bytes (compare hashes), and an older sample still opened.

## Hands back

The hashes, the samples used, and what was not run.

## Owned resources

None bundled. Related: `sub-skills/scene-document/SUB-SKILL.md`.
