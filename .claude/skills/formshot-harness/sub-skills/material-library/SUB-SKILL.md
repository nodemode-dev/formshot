---
name: material-library
description: "Changes formshot's material library: the preset files and generated index in assets/library (format 1, measured and published sources, licences), the library.* engine commands in fsh-commands/src/ext/library (locating the library, strict reading, search, apply with scopes and reuse, favourites, recent, user presets, the CPU thumbnail worker and its cache), the thumbnail routes in backend/app/routers/library.py, the Tauri bundle resource, and the Library panel in frontend/src/ui/library. Load for any preset, library command, thumbnail or panel change."
---

# Material Library

## Purpose

Own `assets/library/`, `native/crates/fsh-commands/src/ext/library.rs` and `ext/library/`, `backend/app/routers/library.py`, the library entry of `src-tauri/tauri.conf.json`'s bundle resources, and `frontend/src/ui/library.ts` with `frontend/src/ui/library/`. Hands back a library where every number is traceable to a source, a bad file is a warning and never a crash, and applying a preset is one undo step.

## Preconditions

`docs/LIBRARY.md` describes the format, sources, commands, thumbnails and panel; `assets/library/README.md` the sources and how numbers were made; `native/HASHOUT_LOG.md` § fsh-commands (library entries), `backend/HASHOUT_LOG.md` and `frontend/HASHOUT_LOG.md` § The material library the decisions and what ran. 249 presets in twelve categories. Presets use the material types of `docs/MATERIALS.md`; wood, stone and metallic paint need their type graph, which the path tracers do not evaluate yet, so their thumbnails show the average tone.

## Procedure

1. Read the docs above, then the file you touch.
2. Presets are data, not UI strings: names are not translated. Every `params` key is a `SurfaceParams` field, colours are ACEScg, numbers rounded to 4 places, `emission_color` normalised to luminance 1. Every number is covered by `source.kind` (measured or published, with `reference` and `urls`) or listed in `source.authored` with the reasoning in `notes`.
3. Data: CC0 or public facts only (refractiveindex.info is CC0; cite the original paper too). Never take a preset, name, description or number from another renderer's library. Presets are Apache-2.0, our own work.
4. Ids `[folder]/[slug]` are permanent: favourites, thumbnails and documents refer to them. Add, never rename.
5. The index is generated; a hand-added preset needs its entry with the file's SHA-256 in category then name order, and the tree stays under 2 MB.
6. Commands are ext commands in `ext/library/`; apply builds defaults, then the type preset, then `params`, then the tuned type graph, reuses an identical material, and runs inside one history group at Region level. Reading stays strict and failures become warnings in `library.list`.
7. Thumbnails render on the background worker with their own document and renderer; never block dispatch or hold the session lock for a render (the service polls). Change the thumbnail scene only with a new `ball-N` look string in `thumbs.rs`, so old pictures are dropped.
8. The panel keeps a fixed pool of tile nodes, requests thumbnails only for tiles in view, and uses `preset.*` window command ids (Home owns `library.*`).
9. Studio presets live in `assets/library/studios/[id].json` (format `formshot.studio` version 1, docs/LIGHTING.md), named by their permanent id, listed by `studio.list` through the same locator (`ext/library/locate.rs`) together with the user's `[user data]/formshot/library/studios/`. They are our own work, tuned by rendering them on two sample products and undoing each apply; use only light shapes and environments every engine renders, and re-tune by rendering when a preset starts using spread, softness or pins, since those change the exposure. Record a new preset in `assets/library/README.md`.

## Gate

Done when the library validates (every file parses, ids, categories, types, params and tags valid, the index lists every file with its hash), `library.list` over `FORMSHOT_LIBRARY=assets/library` through `formshot-engine dispatch` answers 249 (or the new count) with no warnings, a changed preset was applied, undone and its thumbnail looked at, `cargo clippy -p fsh-commands --all-targets -- -D warnings` is clean, and a panel change was seen in a browser with no layout shift.

## Hands back

The presets touched with their sources, the list and apply output, the thumbnails looked at, and what was not run (the desktop bundle, Tauri).

## Owned resources

None bundled. Related: `sub-skills/materials/SUB-SKILL.md`, `sub-skills/command-registry/SUB-SKILL.md`, `sub-skills/ui-shell/SUB-SKILL.md`.
