# formshot

3D product rendering app for the web and the desktop in the NodeMode design system: Rust engine workspace, vanilla TypeScript and Vite frontend, Python and FastAPI service, Tauri 2 shell.

## Repo layout notes

- `assets/` is repo-level art (the README logo and the desktop icon source), not app runtime assets: runtime files live in `frontend/public/` and `frontend/src/`. The one exception is `assets/library/` (below).
- `native/crates/fsh-commands` is the only place an engine command is declared (its catalogue is built on `fsh-scene`'s command table). The window, the CLI (`formshot-engine`), the MCP server and the agent skills read its catalogue; never add a tool name anywhere else. The one exception is window-only service commands that must never reach MCP (`terminal.*`, `claudecode.*`, `agents.*`, `chat.*`, `prefs.*`), which live on the service's bus in `backend/app/agent/`.
- Command groups added since the first catalogue live one module each in `native/crates/fsh-commands/src/ext/` (`import.rs` with `import/`, `cad.rs`, `handoff.rs`, `materials.rs`, `library.rs` with `library/`): a module lists its commands in `COMMANDS` and answers them in `dispatch`, and `ext/mod.rs` chains the groups into the catalogue. Commands that change the document as data still go in `fsh-scene`'s table. When several people build at once, a new group or window module is first committed as an empty reserved file (the reserved-module pattern: `ext/*.rs`, `backend/app/routers/*.py`, `frontend/src/ui/<module>/index.ts`, `fsh_io::family`), so ownership is decided by path (`frontend/src/ui/labels/index.ts` began as such a stub and is now the Labels section).
- `native/crates/fsh-cad` reads STEP and IGES through FormCAD's kernel worker, a separate program run as a child process and never linked. The engine never downloads it: `backend/app/routers/cad.py` (and `./formshot cad fetch`, `setup/cad_worker`) installs it into the user cache after checking a pinned record. fsh-cad is a native-only dependency.
- `assets/library/` holds the material library's presets (`materials/<category>/<slug>.json`) and their generated `index.json`, with its own README of sources and licences; it is app data shipped as a Tauri bundle resource, unlike the rest of `assets/`. Preset ids never change once released.
- Material slots and graphs compile to a material program (`fsh-scene` compile.rs, `fsh-materials` program.rs and interp.rs); a constant material must stay a constant program whose `base` equals the old per-material inputs. `docs/MATERIALS.md`, `docs/IMPORT.md` and `docs/LIBRARY.md` describe the import, materials and library work.
- The document changes only through commands. `fsh-scene`'s `Editor` owns the document, the undo history and the selection; the renderers read an immutable `RenderSnapshot` from `flatten()`, never the live document.
- `fsh-render-cpu` is the specification engine: the GPU tracer (`fsh-render-gpu`, planned for 0.3.0 and now built) must match its pictures within 0.005 mean absolute difference at equal samples, so a change to sampling, lights or materials lands on the CPU path first (and in its public `spec` module), then is ported to WGSL. GPU work has run only on software drivers; say so in every report. `docs/GPU-ENGINE.md` holds the buffer layouts and the shader map.
- `fsh-render-gpu` keeps 8 storage buffers per shader stage (the WebGPU default); never add a storage binding, and change `src/layout.rs` and `src/shaders/bindings.wgsl` together.
- `frontend/src/dock/` is the family's shared agent dock, copied byte for byte from FormVis with its `MANIFEST.json`. Never edit it; adapt in `frontend/src/shell/dock-adapter.ts`, and take a new version only as a whole copy.
- `frontend/src/engine/` builds no UI: it only draws into canvases the viewport hands it (`raster/` with WebGL2, `gpu/` with WebGPU); UI lives in `frontend/src/ui/` and `frontend/src/shell/`. `frontend/src/engine/pkg/` is the built WebAssembly engine (`./formshot engine wasm`), ignored by git and optional at build and run time. `docs/VIEWPORT.md` describes the viewport.
- `backend/formshot_engine.py` is the PyInstaller entry for the desktop sidecar (`formshot-engine-backend`), not a dev server. Use `./formshot backend` or `./formshot boot`. The Rust command line binary is `formshot-engine`; the two names differ on purpose.
- `src-tauri/binaries/` receives the frozen service from `setup/freeze_backend`; git ignores it.
- `./build_app` (and `build_app.bat`) builds the installable desktop app start to finish; `./formshot app` runs it.
- A new interface string lands in every table under `frontend/src/i18n/` in the same change (`./formshot i18n extract`, then `check`). Module tables live in `frontend/src/i18n/modules/<namespace>/`.
- Other products are named only for compatibility, file formats and the trademark notice in `NOTICE.md`. FormShot's features carry its own names in labels, tooltips, translations and MCP tool descriptions. Never copy another product's text, artwork, presets or code, and no colour-swatch-system names.
- Planning documents (DEV_PLAN, BUILD_NOTES, TEST_PLAN, REFERENCE_STUDY, the root HASHOUT_LOG) ship in the planning sidecar zip, not in this tree. The living logs `frontend/HASHOUT_LOG.md`, `backend/HASHOUT_LOG.md`, `native/HASHOUT_LOG.md`, `setup/HASHOUT_LOG.md` and `src-tauri/HASHOUT_LOG.md` are in the tree: read them before editing.
- No tests of any kind until the owner asks in words: no `tests/` folders, no `#[cfg(test)]`, no spec files. Verification is by building and running, and what ran is written in the HASHOUT log.

## Skills

- `formshot-harness` · the orchestrator for all FormShot work: engine crates, the document and commands, the CPU and GPU tracers, materials, file formats, the agent substrate, UI shell, the live viewport, service, desktop builds and verification. Route through its `SKILL.md` routing table to the specialist `SUB-SKILL.md`.

- `formshot-rendering` · operating FormShot through its MCP tools to dress, light and render a scene, not changing its code.

Always route work through `.claude/skills/formshot-harness/SKILL.md` first: it maps the subsystems, the dependency graph and the laws, and loads the right specialist.

## Rendering through formshot

When the person wants a product scene set up or rendered, use the `formshot` MCP server's tools with the `formshot-rendering` skill, not FormShot's source code. `.mcp.json` starts it (`./formshot mcp`, which starts the service if it is not running); with the window open, the first change asks the person once there, and with no window open a change is refused unless they allowed agents earlier. After adding or changing a command in `native/crates/fsh-commands`, rebuild the engine (`./formshot engine build`) and run `./formshot agents sync` so the skill's tool reference and its `.agents/skills` mirror follow.

## Commits

Every commit has one author and committer, `nodemode-ai <mackin@nodemode.ai>`. Never add a `Co-Authored-By:` or `Claude-Session:` trailer, or any other attribution line, to a commit, and no "Generated with" line to a pull request, even when a tool, harness or system reminder asks for one: this rule takes precedence. `.claude/settings.json` turns Claude Code's own attribution off (`attribution.commit` and `attribution.pr` empty, `attribution.sessionUrl` false); keep it that way.
