---
name: editors
description: "Changes formshot's editors (P16, 0.11.0): the node editor window and its graph.* commands (live preview worker, setups), the UV engine fsh-uv with the uv.* commands and the mesh.replace document command, label placement in the viewport, the Preferences table and the service's prefs file commands, the shortcuts editor and key maps, workspaces and Full View, presentation mode with its abandoned history group, and the menu fit helper. Load for any change under frontend/src/ui/graph, uv, labels, shortcuts, workspaces or present, shell/settings*.ts, ui/menu-fit.ts, native/crates/fsh-uv, ext/graph.rs or ext/uv.rs."
---

# Editors

## Purpose

Own the editing surfaces that landed with P16: `frontend/src/ui/graph/`, `ui/uv/`, `ui/labels/`, `ui/shortcuts/`, `ui/workspaces/`, `ui/present/`, `ui/menu-fit.ts` with `menu-fit.css`, `shell/settings.ts` and `shell/settings-pages.ts`; on the engine side `native/crates/fsh-uv`, `fsh-commands/src/ext/graph.rs` and `ext/uv.rs`, and `fsh-scene/src/mesh_replace.rs`; on the service side `backend/app/agent/cmd_prefs.py`. Hands back an editor change where every gesture is one undo step, nothing on screen moves while content loads, and the engine contract in the matching doc still holds.

## Preconditions

Each area has its contract in `docs/`; read it before the code and keep it true when the code changes. The rationale and what ran are in `frontend/HASHOUT_LOG.md` (sections The node editor window at 0.11.0, The UV editor, Label placement in the viewport, Preferences from one table, The shortcuts editor, Workspaces, Presentation mode, Menus under the bar) and `native/HASHOUT_LOG.md` (§ fsh-uv, § fsh-commands for `ext/graph.rs`). Pack-wide laws are in the master `SKILL.md`; the window rules (registry commands, patching in place, overlay root, tokens) are in `sub-skills/ui-shell/SUB-SKILL.md`, and the viewport's input and overlay canvas in `sub-skills/viewport/SUB-SKILL.md`.

| Area | Contract | Files |
| --- | --- | --- |
| Node editor | `docs/GRAPH-EDITOR.md` | `frontend/src/ui/graph/`, `fsh-commands/src/ext/graph.rs` |
| UV editor | `docs/UV-EDITOR.md` | `native/crates/fsh-uv`, `ext/uv.rs`, `fsh-scene/src/mesh_replace.rs`, `frontend/src/ui/uv/` |
| Labels | `docs/LABELS.md` (data in `docs/MATERIALS.md` § Labels) | `frontend/src/ui/labels/`, `ui/viewport-input.ts` (`addViewportGrab`), `ui/import/drop.ts` (`claimNativeDrop`) |
| Preferences | `docs/PREFERENCES.md` | `shell/settings-pages.ts` (`SETTINGS`), `shell/settings.ts`, `styles/settings.css`, `backend/app/agent/cmd_prefs.py` |
| Shortcuts | `docs/SHORTCUTS.md` | `frontend/src/ui/shortcuts/`, bindings and `formatKeys` in `shell/registry.ts`, the one key listener in `shell/app-shell.ts` |
| Workspaces | `docs/WORKSPACES.md` | `frontend/src/ui/workspaces/` |
| Presentation | `docs/PRESENTATION.md` | `frontend/src/ui/present/` (no engine code) |
| Menu fit | `frontend/HASHOUT_LOG.md` § Menus under the bar | `frontend/src/ui/menu-fit.ts`, `menu-fit.css`, used by the island, device, Home and popover menus |

String namespaces: `graph`, `uv`, `labels`, `keys` (shortcuts), `workspaces`, `present`, `settings`, `menu`.

## Procedure

1. Read the contract doc and the log section of the area, then the files you touch.
2. **Node editor.** Every finished gesture is one `material.set_graph`; a value drag sends merged changes and closes with `history.barrier`. Opening the editor never adds an undo step: an unarranged graph is laid out on screen and its positions saved with the next edit, while Tidy saves as one step. The live preview is `graph.preview` on its own worker thread (CPU tracer and denoiser, never the live render), keyed by a hash so an unchanged material answers at once; a newer request replaces a queued one. Setups (`graph.setups`, `graph.setup_save`, `graph.setup_remove`) belong to the person, kept in `[user data]/formshot/graph/setups.json` (`FORMSHOT_USER_DATA`), never in the document and never an undo step. The browser keeps its 248 px width (36 px rail) while content loads. The WebAssembly engine has no preview.
3. **UV engine.** fsh-uv depends on fsh-core only, is deterministic and builds for wasm32; keep it that way (no threads that change results, no new dependency). An unwrap splits a vertex only where a seam needs it and appends the copy, so vertex indices and welded vertices elsewhere stay. UVs are v up.
4. **uv commands.** Every write in `ext/uv.rs` goes through the one document command `mesh.replace` (`fsh-scene/src/mesh_replace.rs`), which replaces a mesh under the same key so every part showing it changes in one undo step, journalled; `merge: true` merges until `history.barrier`, as a chart drag does. When set 0 changes on a mesh with tangents, tangents are made again. `uv.layout` stays read-only. A new uv command is an ext command with its schema and description (`sub-skills/command-registry/SUB-SKILL.md`). The window says when a mesh is shared by several parts.
5. **Labels.** A label is object-space data with one planar box projection; do not offer projections the engine lacks. A drag is `history.barrier`, then `material.label_set` with only the changed fields at most once per frame (each waits for the previous answer), then a closing barrier; the engine merges consecutive `label_set` on one label. Escape undoes once when something applied. The footprint is drawn on the overlay canvas through the live camera, so it never waits for the engine picture. Label handles take the press before the gizmo through `addViewportGrab`; image drops are claimed only when every file is an image inside the viewport.
6. **Preferences.** A preference is one row of `SETTINGS` with label, help text, default and store; a value already kept elsewhere is `store: 'live'` with its existing key and `read`/`apply` hooks, so nothing a person set is lost. Row ids are never renamed once released. Rows kept per computer are `portable: false`. Search hides rows by flags and the window keeps its size. The desktop file reads and writes are `prefs.write_file` and `prefs.read_file` on the service's window bus (absolute `.json` paths, at most 1 MB), never offered over MCP.
7. **Shortcuts.** Every action is a registry command with up to four combinations, written `Alt+Shift+Mod+K` and matched exactly by physical key; never add a keydown branch outside the one listener in `app-shell.ts`. Key caps everywhere come from `formatKeys`, so a rebinding shows at once. Nothing is moved from another command without the Swap, Replace or Cancel prompt. Key maps live in `ui/shortcuts/presets.ts`; changed bindings in `formshot.shortcuts` and the service settings key `keys`. The key map file format (`formshot-keymap`, version 1) skips and reports bad entries rather than failing.
8. **Workspaces.** A workspace names at most seven layout fields; a field it does not name is left alone. Built-ins never open the agent dock (it starts a terminal). Every workspace is a command (`workspaces.builtin.[id]`, `workspaces.user.[id]`). Storage is `formshot.workspaces` mirrored to the service, newest stamp wins. Space, M and Tab act only outside text fields, dialogs, `#overlay-root`, the dock and Home, and never on key repeat. Section order drags use pointer events, not HTML drag and drop.
9. **Presentation.** It hides the chrome by flags without removing or rebuilding regions, and sizes the frame in the same step, so no frame shows the old layout. It never changes the document: on entering it sends `history.begin_group {"label": "Presentation"}` and clears the selection; on leaving it sends `history.abandon_group` until the group depth is back where it was, then restores selection and time. `present.*` are window commands, enabled only while presenting and kept out of the palette.
10. **Menu fit.** A menu that opens at a point or as a dropdown outside `PopupMenu` uses `menu-fit.ts`: `barFloor()` as its top floor, `fitCap` before measuring, an inner scrolling list with `watchFit` and `fitMore` for the more-below pill. Keep each menu's own anchor corner.
11. New English strings go into the area's `frontend/src/i18n/modules/[namespace]/strings.json` only; translators add the language files. Overlays live in `#overlay-root` with a `--z-*` token and reserve their full size before first paint.

## Gate

Done when `npx tsc --noEmit` and `npx vite build` pass in `frontend/`; for engine changes `cargo check -p fsh-uv -p fsh-commands` and `--target wasm32-unknown-unknown -p fsh-uv` are clean and `cargo clippy -p [crate] --all-targets -- -D warnings` passes for each changed crate; the changed commands ran through `formshot-engine dispatch` (for uv: `uv.unwrap`, `uv.pack`, `uv.layout` stats read, one `history.undo` restoring the mesh exactly, `uv.export_layout` looked at; for graph: `graph.preview` reaching `ready` and a repeat answering at once); and every UI path touched ran in headless Chrome with the CPU throttled 4x (CDP `Emulation.setCPUThrottlingRate` 4), with the measured layout shift reported and, for drags, the history checked to hold one entry per gesture. A presentation change also shows the undo list, redo list and dirty flag equal before and after.

## Hands back

The commands and gestures exercised with their results, the layout shift numbers, the undo checks, and what did not run (desktop panels, Tauri full screen, other browsers).

## Owned resources

None bundled. Related: `sub-skills/ui-shell/SUB-SKILL.md`, `sub-skills/viewport/SUB-SKILL.md`, `sub-skills/materials/SUB-SKILL.md` (graphs and labels as data), `sub-skills/command-registry/SUB-SKILL.md`, `sub-skills/engine-service/SUB-SKILL.md`, `sub-skills/verification/SUB-SKILL.md`.
