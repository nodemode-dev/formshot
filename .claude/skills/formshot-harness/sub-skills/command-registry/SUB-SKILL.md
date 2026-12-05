---
name: command-registry
description: "Adds or changes a formshot engine command end to end: the fsh-scene command table, an fsh-commands session command or a command group module in fsh-commands/src/ext, its JSON schema and change level, the catalogue, dispatch through formshot-engine and fsh_py, the MCP tool list, the palette's engine.[name] entries, agents sync and docs. Load when adding a tool, a render or document command, a menu item that runs the engine, or changing dispatch."
---

# Command Registry

## Purpose

Own `fsh-commands`, the single source of truth for every engine action. One registration yields the engine entry, the MCP tool, the palette item and the generated agent docs. Hands back a command that appears consistently on every surface.

## Preconditions

State at 0.2.0: document commands are declared in `fsh-scene`'s `commands!` table; session commands (documents, rendering, history) in `fsh-commands`. Read both before adding one. The catalogue now has 88 entries (39 document, 38 engine, 11 aliases), including the view group (`view.pick`, `view.frame`, `view.bounds`), `scene.meshes`, `scene.mesh_data`, the render device, viewport and region commands and `file.snapshot`, `file.recover_list` and `file.recover`, plus a top-level `envelope` section: every `formshot-engine dispatch` reply carries `meta: {revision, content_revision}`. After adding a command, run `./formshot agents sync`. The catalogue now has 121 entries (47 document, 38 engine, 25 ext, 11 aliases): command groups added since live one module each in `native/crates/fsh-commands/src/ext/` (`import.rs` with `import/`, `cad.rs`, `handoff.rs`, `materials.rs`, `library.rs` with `library/`), each listing `ExtCommand {name, description, level, mutates, read_only, schema}` in `COMMANDS` and answering in `dispatch` (`None` for other names); `ext::commands()` adds them to the catalogue and `Engine::dispatch_value` routes them. Window-only commands (`terminal.*`, `chat.*` and the rest) live on the service's bus and never reach the engine.

## Procedure

1. Pick the dotted name in an existing group (scene, mesh, material, texture, camera, environment, ground, image, render, units, document, history, import, cad, handoff, library, light, studio, denoise; the ext modules `lighting.rs`, `camera.rs`, `image.rs`, `output.rs` and `denoise.rs` hold the groups added with lighting, cameras, the image, output and denoising). The MCP tool name is the same dotted name. A command that changes the document as data belongs in `fsh-scene`'s table (undo, journal, merge); a read-only or session-level command of a group goes in that group's `src/ext/` module; a new group gets a new module, reserved as an empty file first when several people work at once, and a line in `ext/mod.rs`'s `commands()` and `dispatch()`.
1a. An ext module reaches the session only through the `pub(crate)` helpers of `engine.rs` (`changed`, `refresh_render`, `import`, `install_editor`, the `State` fields, `note`, `note_begin`, `note_end`, `note_sources`); a command that changes the document runs Editor commands inside them, so it stays one undo step and is journalled. Long work runs on a thread without the session lock and applies on a later dispatch, as `ext/import/jobs.rs` does.
2. Define the args struct with serde; give each field a one-line description so the schema explains itself.
3. Give the highest change level the command can produce; the window refreshes and the renderer restarts from it.
4. Mark read-only commands so the catalogue carries `annotations.readOnlyHint`; the service skips the consent prompt only for those.
5. Every mutating command is exactly one undo step.
6. Rebuild: `./formshot engine build`. Then `./formshot cli catalogue` must list it, and `./formshot agents sync` regenerates the rendering skill's `references/tools.md`, its `.agents/skills` mirror and `agents/manifest.json`. Never edit generated files by hand.
7. If the window sends the command, match the field names in `frontend/HASHOUT_LOG.md` § engine commands, or change both sides in one change.
8. Rationale in `native/HASHOUT_LOG.md`; a CHANGELOG line when a person would notice.

## Gate

Done when `formshot-engine dispatch` ran the command with valid and invalid JSON, the catalogue lists it, `/mcp` `tools/list` shows it, and `./formshot agents check` is clean.

## Hands back

The command name, files touched, and the output of each surface.

## Owned resources

None bundled. Related: `sub-skills/agent-substrate/SUB-SKILL.md`, `sub-skills/ui-shell/SUB-SKILL.md`.
