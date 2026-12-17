# Architecture

- `native/` is one Cargo workspace. `fsh-core` holds maths, colour and the sampler; `fsh-scene` the document and its commands; `fsh-accel` the BVH; `fsh-materials` the surface model; `fsh-io` and `fsh-format` the files (with 3MF and FBX readers and the Form family's hand-off formats); `fsh-cad` STEP and IGES through FormCAD's kernel worker, a separate program; `fsh-render-cpu` the CPU path tracer, which is the specification; `fsh-render-gpu` the GPU path tracer on wgpu compute shaders, held to the CPU's picture; `fsh-commands` the command registry, `dispatch`, device choice, the render queue and the crash journal; `fsh-cli` the `formshot-engine` program; `fsh-ocio` FormShot's own OpenColorIO evaluator; `fsh-denoise` the own denoiser; `fsh-oidn` the loader of Intel Open Image Denoise, downloaded only on request; `fsh-uv` the UV engine (unwrapping, relaxing, packing, stretch and layout pictures); `fsh-bake` material baking for model export; `fsh-farm` the render farm's bundles, wire format, token, dispatcher and worker. `fsh-py` and `fsh-wasm` bind the same registry for Python and the browser, and `fsh-wasm` also runs the GPU tracer in the window on WebGPU.
- Every command is declared once: at 0.24.0 the catalogue holds 280 commands (113 document commands, 38 engine commands, 114 extension commands and 15 aliases, as the README counts them); `./formshot cli catalogue` prints the live list. The command groups added with import, CAD, hand-offs, materials, the library, lighting, cameras, the image, output, denoising, shots, variants, animation, export, live links and the farm live in their own modules under `native/crates/fsh-commands/src/ext/`. Material slots and graphs compile to one small program that both tracers run, and the material library's presets live in `assets/library/`. The window, the command line, the MCP server and the agent skills read the same catalogue.
- `frontend/` is a vanilla TypeScript app on Vite. The engine client builds no UI; the shell renders once and patches text and attributes in place. The viewport draws Solid, Wireframe and Material preview itself with WebGL2 and shows the path tracer as streamed frames from the engine, or through WebGPU in the window when that works.
- `backend/` is the FastAPI service. It serves the built frontend, the projects library, the engine bridge (with the engine's crash journal in the data folder), the binary mesh and project snapshot routes for the viewport, and `/mcp`.
- `src-tauri/` is the Tauri 2 shell: a splash window, the frozen service started as the sidecar formshot-engine-backend (frozen into `src-tauri/binaries/`), the main window opened on the service's page, the service stopped on exit. On Linux and Windows it draws FormShot's own titlebar (`src-tauri/src/titlebar.rs`).
- `android/` is the Kotlin shell: Chaquopy runs the same service with the engine built as the `fsh_py` module, and a WebView shows the window. See [Android](Android).
- `mcp/server.py` is the MCP bridge on stdio to the service's `/mcp`; `.claude/skills/` and `.agents/skills/` hold the agent skills. See [Agents and MCP](Agents-and-MCP).

## Top-level folders

| Path | What lives there |
|---|---|
| `native/` | The Rust engine workspace (`native/Cargo.toml`, crates in `native/crates/`) and its log `native/HASHOUT_LOG.md` |
| `frontend/` | The window: `frontend/src/shell/` (app shell, menus, Home, settings), `frontend/src/ui/` (viewport, inspector, editors), `frontend/src/engine/` (engine client, raster modes, WebGPU), `frontend/src/dock/` (the agent dock), `frontend/src/i18n/` |
| `backend/` | The FastAPI service: `backend/app/main.py`, the engine bridge `backend/app/engine.py`, routers in `backend/app/routers/`, MCP tools in `backend/app/mcptools/`, the agent dock's programs in `backend/app/agent/`, the scripting channel in `backend/app/scripting/`, plugins in `backend/app/plugins/`; tests in `backend/tests/` |
| `src-tauri/` | Tauri 2 desktop shell |
| `android/` | Android app (Gradle, Kotlin, Chaquopy) |
| `setup/` | Every script behind the `./formshot` launcher (`formshot.bat` on Windows) |
| `mcp/` | The MCP stdio bridge |
| `agents/` | `agents/manifest.json`, the family agent manifest written by `./formshot agents sync` |
| `python/` | The Python client `python/formshot/` and `python/examples/` |
| `plugins/` | Five example plugins and `plugins/template/` |
| `integrations/` | The Blender add-on in `integrations/blender/` |
| `assets/` | App icon, material library (`assets/library/`), studios and the five demo projects (`assets/demos/`) |
| `docs/` | User-facing descriptions of every feature, with pictures in `docs/images/` |

## How an action flows

1. The window, the command line, an MCP client, a Python script or a plugin names a catalogue command and its JSON arguments.
2. The window and agents send it to the service on 127.0.0.1:8300; the command line (`formshot-engine`, through `./formshot cli`) calls the engine directly.
3. `backend/app/engine.py` hands it to the engine: through the `fsh_py` module when it is installed (always on Android and in the frozen desktop service), or else to a `formshot-engine dispatch` process over JSON lines, with the crash journal in the data folder.
4. `fsh-commands` validates the arguments against the catalogue, runs the command against the document in `fsh-scene` (a change is recorded for undo), and returns JSON.
5. The service sends a change event to the window, which patches its panels in place; the viewport fetches mesh and snapshot data through binary routes and either rasterises it with WebGL2 or shows frames streamed from the path tracer.

## The contract

- A new capability is a catalogue command first. The window, MCP, Python and the console reach it from there; no surface gets a private code path.
- The CPU path tracer is the specification. A GPU change must keep the self-test parity (`formshot-engine selftest`).
- Agent-facing files (skill tool reference, `python/formshot/commands.md`, `agents/manifest.json`) are generated by `./formshot agents sync` and checked by `./formshot agents check` in CI; never edit them by hand.

The full description is `docs/ARCHITECTURE.md` in the repository, with `docs/GPU-ENGINE.md`, `docs/VIEWPORT.md`, `docs/LIGHTING.md`, `docs/IMAGE.md`, `docs/OUTPUT.md` and `docs/DENOISE.md` beside it; the editors are in `docs/GRAPH-EDITOR.md`, `docs/UV-EDITOR.md`, `docs/LABELS.md`, `docs/PREFERENCES.md`, `docs/SHORTCUTS.md`, `docs/WORKSPACES.md` and `docs/PRESENTATION.md`.
