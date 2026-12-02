# FormShot architecture

This describes FormShot 0.2.0 as it is in the repository. Parts that the plan schedules for later versions are marked planned with their version. The rationale behind each part lives in the HASHOUT logs: [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md), [`backend/HASHOUT_LOG.md`](../backend/HASHOUT_LOG.md), [`frontend/HASHOUT_LOG.md`](../frontend/HASHOUT_LOG.md), [`setup/HASHOUT_LOG.md`](../setup/HASHOUT_LOG.md) and [`src-tauri/HASHOUT_LOG.md`](../src-tauri/HASHOUT_LOG.md).

## The pieces

```text
            window (frontend/, Vite on 5300 in development)
               |  /api/engine/*  /api/render/*  /api/projects/*  /api/events
               v
            service (backend/, FastAPI on 127.0.0.1:8300)  <--  /mcp  <--  agents (./formshot mcp)
               |  fsh_py binding, or formshot-engine dispatch (JSON lines)
               v
            engine (native/, Rust): fsh-commands -> document, renderer, files
               ^
               |  formshot-engine render | info | convert | catalogue | dispatch | version
            command line (./formshot render, ./formshot cli)

desktop: src-tauri starts the frozen service (formshot-engine-backend) and opens the window on its page
```

Conventions everywhere in the engine: right-handed, Y up, metres, radians, colours in scene-linear ACEScg, triangles with u32 indices.

## The engine crates

All crates live in `native/crates/`, edition 2021, Apache-2.0, version 0.2.0. `fsh-py` and `fsh-wasm` are outside the workspace's default members, so a plain `cargo build` does not need Python or the wasm target.

| Crate | Holds | Depends on |
| --- | --- | --- |
| `fsh-core` | vectors, quaternions, `Mat4`, `Transform` with its inverse, `Ray`, `Aabb`, shading frames; `Rgb` in ACEScg with sRGB conversion and colour temperature; typed render ids and 64-bit document keys; length units; the deterministic sampler (Owen-scrambled Sobol for the first 64 dimensions, a hashed PCG beyond); sampling warps and MIS heuristics | std only |
| `fsh-scene` | the document: groups, parts, lights and cutaways over shared meshes and materials, cameras, environment, ground, image style, render settings; the command table; undo and redo with merge and groups; change levels; selection; `flatten()` to the immutable `RenderSnapshot` | fsh-core, serde, serde_json |
| `fsh-accel` | the two-level BVH (binned SAH per mesh, a top tree over instances), the watertight ray and triangle test, closest-hit and occlusion queries behind the `Intersector` trait | fsh-core, rayon |
| `fsh-materials` | the layered surface BSDF: EON diffuse, anisotropic GGX with visible-normal sampling, dielectric and F82-tint metal Fresnel, coat, rough transmission, fuzz, lobe selection and energy compensation tables built at first use | fsh-core |
| `fsh-io` | glTF/GLB, OBJ with MTL, STL and PLY readers into a neutral raw scene, the clean-up pass (validate, weld, normals, instances, units, up axis, floor and centre) and the conversion to one `scene.import` command; a GLB writer without textures; PNG (8 or 16 bit) and Radiance HDR readers and writers, an uncompressed float OpenEXR writer, and its own deflate, CRC-32 and Adler-32 | fsh-core, fsh-scene, serde_json |
| `fsh-format` | the `.fshot` project file: a stored ZIP of a manifest, the scene and material JSON and binary meshes, saved deterministically, loaded with validation, written atomically; the JSONL command journal with rotating snapshots and recovery | fsh-core, fsh-scene, serde, serde_json |
| `fsh-render-cpu` | the CPU path tracer, the specification engine: tiles on rayon, next-event estimation, MIS, Russian roulette, environment importance sampling, procedural sky and studio sweep, analytic lights, shadow-catcher ground, thin lens, a framebuffer of running sums with progressive passes and a cancel flag, the develop step (exposure; Neutral, AgX, ACES, sRGB and raw transforms) and the a-trous denoiser | fsh-core, fsh-scene, fsh-accel, fsh-materials, rayon |
| `fsh-render-gpu` | placeholder with its list of refusals; the GPU tracer is planned for 0.3.0 | fsh-core |
| `fsh-commands` | the one command catalogue (75 entries: 39 document commands from `fsh-scene`, 25 engine commands for the app, selection, history, files and rendering, and 11 aliases from its one alias table) and `dispatch(session, name, args)` over an `Engine` session that owns the document, the history, the renderer and its background render thread | every crate above |
| `fsh-cli` | the `formshot-engine` program: `render`, `info`, `convert`, `catalogue`, `dispatch` over JSON lines on stdin, `version` and `help`. Run so far: the sample scene rendered byte-identical on 1 and 2 threads, and a GLB and `.fshot` round trip (`convert` to GLB, then to `.fshot`) rendered byte-identical pictures from both files | fsh-commands |
| `fsh-py` | the PyO3 module `fsh_py`: `catalogue()` and `Session().dispatch(name, args_json)`, behind a feature so the workspace builds without Python | fsh-commands |
| `fsh-wasm` | the wasm-bindgen binding with the same two calls, for a window without the service | fsh-commands |

The planned crates and features arrive by phase: the GPU tracer with our own BVH in compute shaders and hardware ray queries (0.3.0), the WebGPU viewport with a native streamed fallback (0.4.0), more importers and CAD through FormCAD's kernel worker, material presets and the node graph, and the library (0.5.0 to 0.6.0), lighting, cameras, output and the denoisers (0.7.0 to 0.8.0), shots, animation and advanced transport (0.9.0 to 0.10.0), editors and exchange (0.11.0 to 0.12.0), and agents, the render farm and the release (0.13.0 to 0.14.0).

## The document and the command registry

The document changes only through commands. A command is a dotted name with JSON arguments, for example `scene.add_primitive`, `material.set_params` or `render.set_settings`.

- **One table.** Document commands are generated by a `commands!` macro in `fsh-scene/src/command.rs` from one table of name, highest change level and one-sentence description. `fsh-scene/src/catalogue.rs` gives each a JSON Schema, inferring the schema of large blocks from their defaults so the defaults appear in it. `fsh-commands` adds the session commands (documents, rendering, history) and builds the one catalogue every surface reads.
- **Resolve, then apply.** `Editor::execute` resolves a command once: it fills ids that were left out from the document's single monotonic key counter, and merges partial `values` onto the current block. History stores the resolved command, so redo and journal replay recreate exactly the same ids and values.
- **Undo.** Each step keeps the old value of everything it touched, recorded on first touch. Undo restores those values; redo applies the resolved command again. A command that fails halfway is rolled back.
- **Merge and groups.** Commands with a merge key (a transform, a light, a material's parameters, a camera, the environment and so on) fold into the previous step while the chain is open, so a drag is one undo step. `begin_group` and `end_group` gather several commands into one step; `abandon_group` reverts them.
- **Change levels.** Every command reports the level it actually caused: `none`, `display` (re-develop only, keep the samples), `region` or `full` (restart accumulation). The window refreshes and the renderer restarts from this, never from the command's name.
- **The snapshot.** Renderers never read the live document. `flatten()` produces a `RenderSnapshot` (behind an `Arc`) of meshes, instances with world transforms and ray masks, materials, lights with emission in scene units, cutaways, environment, ground, camera, settings and bounds. Unchanged meshes keep their identity across snapshots.
- **One door.** The window, the command line, the MCP server and Python all reach the engine through `dispatch(name, args)`. The window-only commands of the service (`terminal.*`, `claudecode.*`, `agents.*`, `chat.*`, `prefs.*`) never reach the engine.

How each surface gets to the catalogue:

| Surface | Path |
| --- | --- |
| Window | `GET /api/engine/catalogue`; each entry is registered in the command registry as `engine.<name>` and appears in the palette; edits go through `POST /api/engine/dispatch` |
| MCP | `POST /mcp` `tools/list` returns the catalogue as tools with the same dotted names; `tools/call` dispatches through consent |
| Command line | `formshot-engine catalogue` (or `./formshot cli catalogue`) prints all 75 entries; `formshot-engine dispatch` reads `{"id","name","args"}` lines and answers each |
| Agent skills | `./formshot agents sync` writes `.claude/skills/formshot-rendering/references/tools.md`, mirrors the skill into `.agents/skills` and writes `agents/manifest.json` |

## The project file

A `.fshot` file is a stored (uncompressed) ZIP holding a manifest, the scene as JSON, the materials as JSON and the meshes as binary entries. Entries are written in a fixed order with fixed metadata, so saving the same document twice gives the same bytes. Saves go to a temporary file that replaces the old one only when complete. Loading validates the whole tree (every child exists, parent links match, nothing is listed twice or unreachable, part references resolve, every block is in range) and refuses with a readable error. A session keeps an origin copy of the document, a journal of JSON lines recording each resolved command after it, and four rotating snapshots, so a crashed session can be recovered from the journal, a snapshot plus the journal, or the newest snapshot. See `docs/FILE-FORMAT.md` when it is present for the byte layout.

In the projects library each project is a folder `<projects>/<name>/` holding `project.fshot`, `info.json`, `thumb.webp` and, when a model was imported, `mesh.<ext>`. The service moves these bytes and never opens the ZIP.

## The service

`backend/` is a FastAPI app on 127.0.0.1:8300, laid out like FormSurface's service, with FormSculpt's engine bridge and HTTP MCP endpoint.

- **Guards.** A local guard refuses any Host or Origin that is not this computer. A window key is created at each start and claimed once by the window; every non-read route needs it in `x-formshot-window-key`, and streams and images take a one-time ticket instead. `/api/agent` and `/mcp` are open but go through consent.
- **Engine bridge.** `backend/app/engine.py` tries the `fsh_py` binding first, then runs a `formshot-engine dispatch` child found by `FORMSHOT_ENGINE`, the frozen bundle or `native/target`. Calls are serialised. Errors keep their meaning: refused 422, crashed 502, not built 503, timed out 504, each with a sentence. Nothing is faked when the engine is missing.
- **Render routes.** `/api/render/start`, `status`, `frame` and `stop` pass through to the engine's render commands; `frame` answers the latest PNG, or 204 before the first.
- **Projects.** `/api/projects` and its Trash, templates and library settings serve Home. Every path goes through a check that refuses anything outside the projects folder.
- **Consent.** Outside agents' changing calls raise a request in the window (deny, once or always). With no live window the request is refused at once. Read-only commands and the app's own dock tabs skip the prompt; Blocked refuses everyone.
- **Agent bus.** `/api/commands` and `/api/events` carry the dock's terminals, Claude Code, Codex, Cursor and Antigravity tabs, Chat and preferences.
- **Folders.** Data in `FORMSHOT_DATA` (else `~/FormShot` when frozen, else `<repo>/workspace`); projects in `FORMSHOT_PROJECTS` (else `~/Documents/FormShot`).

## The window

`frontend/` is vanilla TypeScript on Vite, `server.host` false, port 5300 (preview 5301), with `/api` proxied to the service.

- **Frame.** `index.html` holds every slot with a fixed id and a pre-paint script that applies the theme, accent and layout before the first frame. The app stays hidden until every module has mounted, then appears once.
- **Registry.** `src/shell/registry.ts` holds commands, menus, panels, inspector pages, settings pages and top bar buttons. Menus, the palette, shortcuts and `data-cmd` buttons all run commands. Each slot has one owner.
- **Modules.** `src/modules.ts` lists the entry modules: the workspace (`src/ui/workspace.ts`), Preferences (`src/shell/settings.ts`), menus and the top bar (`src/shell/topbar.ts`), the dock (`src/shell/dock-adapter.ts`) and Home (`src/shell/home.ts`).
- **Engine client.** `src/engine/client.ts` reads the catalogue, dispatches, tracks the engine's state (connecting, ready, unavailable, offline) and keeps the scene summary; `src/engine/render.ts` runs the preview loop over the render routes. The engine folder never touches the DOM.
- **Viewport.** The window draws no scene pixels itself: the viewport shows the engine's frames and sends camera moves at most once per animation frame. Solid, wireframe and material preview modes arrive with the WebGPU viewport (0.4.0).
- **Dock.** `src/dock/` is the family's shared agent dock 2.2.1, copied unchanged from FormVis; `src/shell/dock-adapter.ts` connects it to the service.
- **Languages.** English source strings with 25 more tables, 23 of them translated (`es-MX` and `fr-CA` hold only their differences); each module keeps its own tables under `src/i18n/modules/<namespace>/`.

## The desktop shell

`src-tauri/` is a Tauri 2 app, identifier `ai.nodemode.formshot`. It shows the splash (`frontend/public/splash.html`), starts the frozen service `formshot-engine-backend` with `FORMSHOT_PORT`, `FORMSHOT_PARENT_PID` and `FORMSHOT_WINDOW_KEY_STDOUT=1`, reads the window key and the address from its output, and opens the main window on the service's own page with the key handed only to that origin. It holds the quit hand-shake, opened files and the `.fshot` association, one instance per data folder, and the updater commands (inactive until a signing key is set). On Windows a job object ends the service with the app.

## Ports and processes

| Port or name | What |
| --- | --- |
| 5300 | Vite development server for the window |
| 5301 | Vite preview of the built window |
| 8300 | the service on 127.0.0.1 |
| `formshot-engine` | the Rust command line program (`fsh-cli`) |
| `formshot-engine-backend` | the frozen service, the desktop sidecar |
| `fsh_py` | the engine as a Python module inside the service |
