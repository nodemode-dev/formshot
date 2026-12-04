# FormShot architecture

This describes FormShot 0.2.0 as it is in the repository. Parts that the plan schedules for later versions are marked planned with their version. The rationale behind each part lives in the HASHOUT logs: [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md), [`backend/HASHOUT_LOG.md`](../backend/HASHOUT_LOG.md), [`frontend/HASHOUT_LOG.md`](../frontend/HASHOUT_LOG.md), [`setup/HASHOUT_LOG.md`](../setup/HASHOUT_LOG.md) and [`src-tauri/HASHOUT_LOG.md`](../src-tauri/HASHOUT_LOG.md).

Since 0.2.0 the repository has gained the GPU engine, the live viewport and a crash journal the engine actually writes; the sections [The GPU engine](#the-gpu-engine), [The live viewport](#the-live-viewport) and [The crash journal](#the-crash-journal) describe them, with the detail in [`GPU-ENGINE.md`](GPU-ENGINE.md) and [`VIEWPORT.md`](VIEWPORT.md). GPU rendering has run only on software Vulkan, software OpenGL and software WebGPU, never on a physical graphics card.

The import, CAD, materials and library work added a crate (`fsh-cad`), command groups in their own modules, background import jobs, a material program, and a library of presets; [Command groups](#command-groups), [Import](#import), [CAD and family hand-offs](#cad-and-family-hand-offs), [Materials from the document to the tracers](#materials-from-the-document-to-the-tracers) and [The material library](#the-material-library) describe them, with the detail in [`IMPORT.md`](IMPORT.md), [`MATERIALS.md`](MATERIALS.md) and [`LIBRARY.md`](LIBRARY.md).

The lighting, camera, image, output and denoise work added three crates (`fsh-ocio`, `fsh-denoise`, `fsh-oidn`), five command groups, studio presets in the library, a render queue and two service routers; [Lighting, cameras and the image](#lighting-cameras-and-the-image) and [Output and denoising](#output-and-denoising) outline them, with the detail in [`LIGHTING.md`](LIGHTING.md), [`IMAGE.md`](IMAGE.md), [`OUTPUT.md`](OUTPUT.md) and [`DENOISE.md`](DENOISE.md).

## The pieces

```text
            window (frontend/, Vite on 5300 in development)
               |  raster modes in WebGL2; optional engine in the window (fsh-wasm on WebGPU)
               |  /api/engine/*  /api/render/*  /api/projects/*  /api/events
               v
            service (backend/, FastAPI on 127.0.0.1:8300)  <--  /mcp  <--  agents (./formshot mcp)
               |  fsh_py binding, or formshot-engine dispatch --journal (JSON lines)
               v
            engine (native/, Rust): fsh-commands -> document, CPU or GPU renderer, files, crash journal
               ^
               |  formshot-engine render | info | convert | devices | bench | catalogue | dispatch | version
            command line (./formshot render, ./formshot cli)

desktop: src-tauri starts the frozen service (formshot-engine-backend) and opens the window on its page
```

Conventions everywhere in the engine: right-handed, Y up, metres, radians, colours in scene-linear ACEScg, triangles with u32 indices.

## The engine crates

All crates live in `native/crates/`, edition 2021, Apache-2.0, version 0.10.0. `fsh-py` and `fsh-wasm` are outside the workspace's default members, so a plain `cargo build` does not need Python or the wasm target; `fsh-render-gpu` is a default member, so a plain build compiles wgpu.

| Crate | Holds | Depends on |
| --- | --- | --- |
| `fsh-core` | vectors, quaternions, `Mat4`, `Transform` with its inverse, `Ray`, `Aabb`, shading frames; `Rgb` in ACEScg with sRGB conversion and colour temperature; typed render ids and 64-bit document keys; length units; the deterministic sampler (Owen-scrambled Sobol for the first 64 dimensions, a hashed PCG beyond); sampling warps and MIS heuristics | std only |
| `fsh-scene` | the document: groups, parts, lights and cutaways over shared meshes and materials, cameras (six projections, bladed and anamorphic apertures), environment (sky model, pins, finite dome, backplate, background image), ground, image style (grade, effects, display transform), render settings (passes, denoise settings); light spread, edge softness, IES profiles and links, and their reference evaluation (`lighting/`); studio presets with their apply and capture; the 18 material types, texture slots and material graphs, and the compiler that turns them into material programs; the command table; undo and redo with merge and groups; change levels; selection; `flatten()` to the immutable `RenderSnapshot` | fsh-core, fsh-materials, serde, serde_json |
| `fsh-accel` | the two-level BVH (binned SAH per mesh, a top tree over instances), the watertight ray and triangle test, closest-hit and occlusion queries behind the `Intersector` trait | fsh-core, rayon |
| `fsh-materials` | the layered surface BSDF: EON diffuse, anisotropic GGX with visible-normal sampling, dielectric and F82-tint metal Fresnel, coat, rough transmission, fuzz, lobe selection and energy compensation tables built at first use; the material program (25 opcodes), its interpreter, the texture pixel types, mips and sampler, the ten procedural patterns, and thin-film iridescence and the dispersion law (`Optics`) | fsh-core, serde |
| `fsh-io` | glTF/GLB, OBJ with MTL, STL, PLY, 3MF and FBX readers into a neutral raw scene with texture slots, the clean-up pass (validate, weld, normals, tangents, instances under rotation and mirroring, units with a confidence, up axis, floor and centre) and the conversion to one `scene.import` command; `probe`; readers for what the other Form apps hand over (`family/`); a GLB writer without textures; PNG (8 or 16 bit) and Radiance HDR readers and writers, an OpenEXR reader (scanline; NONE, RLE, ZIP, PIZ, PXR24) and uncompressed float writer, a JPEG reader, one `decode_image` for textures, and its own deflate, ZIP reader, CRC-32 and Adler-32; the IES LM-63 reader (`ies`); `write`, layered image writers of its own for PNG, JPEG, TIFF, OpenEXR (half or float, ZIP and PIZ, multi-layer) and PSD | fsh-core, fsh-scene, serde_json, roxmltree, bevy_mikktspace, zune-jpeg; ufbx natively only |
| `fsh-format` | the `.fshot` project file: a stored ZIP of a manifest, the scene and material JSON, binary meshes, embedded textures (named by SHA-256) and kept CAD sources, saved deterministically, loaded with validation, written atomically; the JSONL command journal with rotating snapshots and recovery | fsh-core, fsh-scene, serde, serde_json |
| `fsh-cad` | STEP and IGES through FormCAD's kernel worker, a child process speaking JSON lines: finding it, talking to it with cancel and timeouts, quality presets, reading its tessellation files, colours and shared shapes into a raw scene, and reading STEP and IGES headers and colours from the file itself | fsh-core, fsh-io, serde_json |
| `fsh-render-cpu` | the CPU path tracer, the specification engine: tiles on rayon, next-event estimation, MIS, Russian roulette, environment importance sampling, procedural and physical (Hosek-Wilkie) skies and the studio sweep, analytic lights with spread, edge softness, IES profiles and light and shadow links, shadow-catcher ground, every camera projection with round or bladed thin-lens apertures, material programs and textures at every hit with ray-cone footprints, thin film and dispersion, a framebuffer of running sums with progressive passes, 23 render passes with Cryptomatte, and a cancel flag, and the develop step (exposure, grade, spatial effects; PBR Neutral, AgX, ACES 1.3, sRGB, raw and OpenColorIO through fsh-ocio; exact 8-bit quantizers), which denoises through fsh-denoise | fsh-core, fsh-scene, fsh-accel, fsh-materials, fsh-ocio, fsh-denoise, rayon |
| `fsh-ocio` | FormShot's own OpenColorIO version 2 evaluator: a YAML subset parser, configs (roles, colour spaces, displays, views, looks, named transforms, file and viewing rules), the transform types, LUT files, the ACES 1.x and camera built-ins, and processors; compiles for wasm32 (files only through `Config::from_file`) | std only |
| `fsh-denoise` | the own edge-aware denoiser: an a-trous wavelet filter on albedo-demodulated light, guided by albedo, normal, depth and film variance, with Fast, Balanced and High qualities, deterministic on every platform; and a coverage filter | rayon natively |
| `fsh-oidn` | Intel Open Image Denoise loaded at run time from the user cache, beside the program or `FORMSHOT_OIDN`, never linked: hand-written bindings, devices, cached filters, the same input types as fsh-denoise; native only | fsh-denoise, libloading |
| `fsh-render-gpu` | the GPU path tracer on wgpu 30 compute: adapters and refusals, the flat scene buffers, one WGSL megakernel with a software BVH traversal and a ray-query variant, the material program interpreter and textures packed into its tables buffer, thin film and dispersion, the lighting block (lamp extras, IES tables, link masks, pins, dome, pictures), every camera projection, render passes in the accumulation buffer, the film in row bands, adaptive sampling, reduced-resolution passes and readback through the CPU's develop step (see [`GPU-ENGINE.md`](GPU-ENGINE.md)) | fsh-core, fsh-scene, fsh-accel, fsh-materials, fsh-render-cpu, wgpu, bytemuck, pollster (native), naga (validation feature only) |
| `fsh-commands` | the one command catalogue (241 entries: 112 document commands from `fsh-scene`, 38 engine commands for the app, selection, history, files, viewing and rendering, 76 commands of the import, cad, handoff, materials, library, lighting, camera, image, output, denoise, shots, variants, configurator, templates, measure, anim, video and transport groups in `src/ext/`, and 15 aliases from its one alias table) and `dispatch(session, name, args)` over an `Engine` session that owns the document, the history, the selected renderer (CPU or GPU behind one `PreviewRenderer` trait), its background render thread, the render queue and its worker thread, import jobs, the library's thumbnail worker and the crash journal | every crate above; fsh-render-gpu, fsh-cad, fsh-oidn and pollster natively only |
| `fsh-cli` | the `formshot-engine` program: `render` (with `--device`, and `--passes`, `--format`, `--depth` and `--float` through the render queue), `info`, `convert` (these three with import options), `probe`, `reimport`, `devices`, `bench`, `catalogue`, `dispatch` over JSON lines on stdin (with `--journal`), `version` and `help`. Run so far: the sample scene rendered byte-identical on 1 and 2 threads, a GLB and `.fshot` round trip rendered byte-identical pictures from both files, and `bench` rendered the sample on the CPU, software Vulkan and software OpenGL within 0.00001 of each other | fsh-commands, fsh-io |
| `fsh-py` | the PyO3 module `fsh_py`: `catalogue()` and `Session(journal=None).dispatch(name, args_json)`, behind a feature so the workspace builds without Python | fsh-commands |
| `fsh-wasm` | the wasm-bindgen package for the window: the document and commands in a `Session`, a mirror of the service's document, and `create_viewport`, which runs `fsh-render-gpu` on WebGPU, develops the film on the GPU like the engine's develop (grade, effects, display transforms, an OpenColorIO table) and presents to a canvas; the WebGPU self-check against the CPU tracer | fsh-commands, fsh-ocio, fsh-render-cpu; on wasm32 also fsh-render-gpu, wgpu (WebGPU), js-sys, web-sys, wasm-bindgen-futures |

The planned crates and features arrive by phase. The GPU tracer with our own BVH in compute shaders and hardware ray queries (0.3.0) and the WebGPU viewport with a native streamed fallback (0.4.0) are in the tree, with the limits named below. Import of 3MF and FBX, CAD through FormCAD's kernel worker, family hand-offs, material types, texture slots, the node graph and the library are in the tree too, with the limits their sections name, as are labels, thin film and dispersion, and textures and material programs in both path tracers. Lighting, cameras, the image, output and the denoisers are in the tree too, with the limits [Lighting, cameras and the image](#lighting-cameras-and-the-image) and [Output and denoising](#output-and-denoising) name. Shots, animation and advanced light transport (0.9.0 and 0.10.0) are in the tree, with the limits their own sections and [`TRANSPORT.md`](TRANSPORT.md) name. Still to come: editors and exchange (0.11.0 to 0.12.0), and agents, the render farm and the release (0.13.0 to 0.14.0).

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
| Command line | `formshot-engine catalogue` (or `./formshot cli catalogue`) prints all 241 entries; `formshot-engine dispatch` reads `{"id","name","args"}` lines and answers each with `{id, result}` or `{id, error}` plus `meta: {revision, content_revision}` |
| Agent skills | `./formshot agents sync` writes `.claude/skills/formshot-rendering/references/tools.md`, mirrors the skill into `.agents/skills` and writes `agents/manifest.json` |

## The project file

A `.fshot` file is a stored (uncompressed) ZIP holding a manifest, the scene as JSON, the materials as JSON and the meshes as binary entries. Entries are written in a fixed order with fixed metadata, so saving the same document twice gives the same bytes. Saves go to a temporary file that replaces the old one only when complete. Loading validates the whole tree (every child exists, parent links match, nothing is listed twice or unreachable, part references resolve, every block is in range) and refuses with a readable error. A session keeps an origin copy of the document, a journal of JSON lines recording each resolved command after it, and four rotating snapshots, so a crashed session can be recovered from the journal, a snapshot plus the journal, or the newest snapshot. Materials may carry texture slots and a graph, imported textures travel inside the file as members named by their SHA-256, and STEP or IGES sources are kept under `sources/` so CAD parts can be tessellated again. See [`FILE-FORMAT.md`](FILE-FORMAT.md) for the byte layout and what older engines do with newer files.

In the projects library each project is a folder `<projects>/<name>/` holding `project.fshot`, `info.json`, `thumb.webp` and, for projects whose model was stored before the import module existed, `mesh.<ext>`. Models uploaded from a browser now live in `<projects>/.imports/<id>/` (kept for Reimport, swept after 24 hours), and images uploaded for slots in `<projects>/.textures/<id>/`. The service moves these bytes and never opens the ZIP.

## The service

`backend/` is a FastAPI app on 127.0.0.1:8300, laid out like FormSurface's service, with FormSculpt's engine bridge and HTTP MCP endpoint.

- **Guards.** A local guard refuses any Host or Origin that is not this computer. A window key is created at each start and claimed once by the window; every non-read route needs it in `x-formshot-window-key`, and streams and images take a one-time ticket instead. `/api/agent` and `/mcp` are open but go through consent.
- **Engine bridge.** `backend/app/engine.py` tries the `fsh_py` binding first, then runs a `formshot-engine dispatch` child found by `FORMSHOT_ENGINE`, the frozen bundle or `native/target`. Calls are serialised. Errors keep their meaning: refused 422, crashed 502, not built 503, timed out 504, each with a sentence. Nothing is faked when the engine is missing.
- **Render routes.** `/api/render/start`, `status`, `frame` and `stop` pass through to the engine's render commands; `frame` answers the latest PNG, or 204 before the first.
- **Byte routes for the viewport.** `GET /api/engine/mesh/{key}` answers one mesh as binary (`FSHM` version 1, with flags in the high half of the version word for optional uv0 and tangent sections) for the raster modes, and `GET /api/engine/snapshot` answers the current document as `.fshot` bytes with its content revision in a header, for the engine in the window. Both need the window key or a one-use ticket.
- **Engine sessions.** Each time an engine session starts, the stored Rendering preferences (device, viewport quality, adaptive sampling) are sent to it, and the engine keeps its crash journal in `<data>/sessions`.
- **Projects.** `/api/projects` and its Trash, templates and library settings serve Home. Every path goes through a check that refuses anything outside the projects folder.
- **Consent.** Outside agents' changing calls raise a request in the window (deny, once or always). With no live window the request is refused at once. Read-only commands and the app's own dock tabs skip the prompt; Blocked refuses everyone.
- **Agent bus.** `/api/commands` and `/api/events` carry the dock's terminals, Claude Code, Codex, Cursor and Antigravity tabs, Chat and preferences. Engine commands that outside agents send through `/api/agent` or MCP are relayed on `/api/events` as `scene.changed`, `selection.changed`, `history.changed` or `document.changed` (`Engine.dispatch_outside`), so the window follows them at once.
- **Import, CAD, hand-off, texture and library routes.** `/api/imports` takes model uploads and expands dropped folders; `/api/cad/worker` reports and fetches the CAD worker with a pinned, hash-checked record; `/api/handoff/*` watches the family's hand-off folders and holds each arrival for the person's answer; `/api/textures` takes slot images and IES light profiles; `/api/library/*` serves preset thumbnails from the engine's cache without holding the engine lock. All writes need the window key.
- **Denoiser and output routes.** `/api/denoise/oidn` reports Intel Open Image Denoise and `/oidn/fetch` downloads it against a pinned, hash-checked record into the user cache (`./formshot oidn fetch` runs the same code); `/api/output/files`, `/thumbnail` and `/open` list a render folder's finished files, serve thumbnails the engine decodes, and open the folder in the system's file browser.
- **Folders.** Data in `FORMSHOT_DATA` (else `~/FormShot` when frozen, else `<repo>/workspace`); projects in `FORMSHOT_PROJECTS` (else `~/Documents/FormShot`).

## The window

`frontend/` is vanilla TypeScript on Vite, `server.host` false, port 5300 (preview 5301), with `/api` proxied to the service.

- **Frame.** `index.html` holds every slot with a fixed id and a pre-paint script that applies the theme, accent and layout before the first frame. The app stays hidden until every module has mounted, then appears once.
- **Registry.** `src/shell/registry.ts` holds commands, menus, panels, inspector pages, settings pages and top bar buttons. Menus, the palette, shortcuts and `data-cmd` buttons all run commands. Each slot has one owner.
- **Modules.** `src/modules.ts` lists the entry modules: the workspace (`src/ui/workspace.ts`), Preferences (`src/shell/settings.ts`), menus and the top bar (`src/shell/topbar.ts`), the dock (`src/shell/dock-adapter.ts`), Home (`src/shell/home.ts`), import (`src/ui/import/`), hand-offs (`src/ui/handoff/`) and CAD (`src/ui/cad/`). The workspace mounts the Material inspector page (`src/ui/pages/material.ts` over `src/ui/material/`), the graph editor window (`src/ui/graph/`), the library panel (`src/ui/library/`), the Lighting and Environment pages (`src/ui/pages/lighting.ts`, `environment.ts` over `src/ui/lighting/`), the Camera page (`src/ui/camera/`) and the Image page (`src/ui/image/`); the render module (`src/ui/render/`) adds the Final Render window and the render queue.
- **Engine client.** `src/engine/client.ts` reads the catalogue, dispatches, tracks the engine's state (connecting, ready, unavailable, offline) and keeps the scene summary; `src/engine/render.ts` runs the streamed preview over the render routes; `src/engine/raster/` is the WebGL2 renderer and `src/engine/gpu/` the optional WebGPU engine. The engine folder draws only into canvases it is given and never builds UI.
- **Viewport.** Rendered mode shows the path tracer; Solid, Wireframe and Material preview (the modes planned for 0.4.0) are drawn in the window with WebGL2; picking, the selection outline, the gizmo, navigation presets, framing and guides work in every mode. See [The live viewport](#the-live-viewport).
- **Dock.** `src/dock/` is the family's shared agent dock 2.2.1, copied unchanged from FormVis; `src/shell/dock-adapter.ts` connects it to the service.
- **Languages.** English source strings with 25 more tables, 23 of them translated (`es-MX` and `fr-CA` hold only their differences); each module keeps its own tables under `src/i18n/modules/<namespace>/`.

## The desktop shell

`src-tauri/` is a Tauri 2 app, identifier `ai.nodemode.formshot`. It shows the splash (`frontend/public/splash.html`), starts the frozen service `formshot-engine-backend` with `FORMSHOT_PORT`, `FORMSHOT_PARENT_PID` and `FORMSHOT_WINDOW_KEY_STDOUT=1`, reads the window key and the address from its output, and opens the main window on the service's own page with the key handed only to that origin. It holds the quit hand-shake, opened files and the `.fshot` association, one instance per data folder, and the updater commands (inactive until a signing key is set). On Windows a job object ends the service with the app. The desktop build has not been run.

## The GPU engine

`fsh-render-gpu` is a second renderer behind the same snapshot. [`GPU-ENGINE.md`](GPU-ENGINE.md) has the buffer layouts and the shader map; the outline:

- **Megakernel.** One WGSL compute kernel in which one invocation is one pixel taking its samples. Materials are parameter records in a buffer, so a material edit never compiles a shader. Override constants leave out lamps, the shadow catcher or authored normals when a scene has none; up to four variants are kept; natively a missing variant compiles when the scene changes, and on WebAssembly a caller compiles it with `specialise_async`. Adaptive sampling is a flag in the frame uniform, so switching it never compiles a kernel.
- **Render region.** `render.region` limits passes and statistics to a rectangle of the image on the GPU engine (the pixels outside keep their samples, and the whole picture is still developed); the CPU engine answers that regions are not supported on that device yet and renders the whole image.
- **Two traversal paths.** One `trace_closest` and `trace_occluded` interface, implemented by a software walk of FormShot's own two-level BVH (flattened from `fsh-accel` into storage buffers, so it runs wherever compute runs: Vulkan, Metal, Direct3D 12, OpenGL and WebGPU) and by hardware ray queries over driver-built structures where the adapter offers them. A closest hit found by ray queries is refined with the software path's watertight test, so both give the same hits. A missing feature or a failed build drops to the software path with a note; `FORMSHOT_GPU_TRAVERSAL` forces either.
- **Parity rule.** `fsh-render-cpu` is the specification: same sampler and draw dimensions, same BSDF (with the same energy tables uploaded), same light, environment and emissive tables. The two engines trace the same paths, and their pictures must agree within a mean absolute difference of 0.005 at equal samples; on the four test scenes they agree within 0.00006. Changes to sampling, lights or materials land on the CPU first.
- **Refusals and the fallback ladder.** Before upload, the scene is checked against the adapter's limits; a refused scene renders on the CPU with a note. A device that fails to open, or is lost or errors during a pass, hands the job to the CPU in place and is listed as unavailable for the rest of the session. Every rung shows a plain note in `render.status`, `render.set_device` and the command line.
- **Device selection.** `render.devices` lists `cpu` and each `gpu:<n>`; `render.set_device`, the command line's `--device` and Preferences > Rendering take `cpu`, `gpu` (the preferred adapter: discrete first, OpenGL last) or `gpu:<n>`. Stills and the live preview both go through the selected device.

## The live viewport

[`VIEWPORT.md`](VIEWPORT.md) has the whole story; the outline:

- **Raster modes in WebGL2.** Solid, Wireframe and Material preview are drawn in the window from `scene.meshes` and the binary mesh route, with 4x multisampling, a contact shadow and an id buffer that serves picking, box selection and the selection outline. They redraw only when something they show changes.
- **The path tracer in the window.** When `./formshot engine wasm` has built the package and the browser has WebGPU, the window runs `fsh-render-gpu` itself through `fsh-wasm`, on a mirror of the service's document loaded from the snapshot route. A guard gives the first kernel compile and first pass 45 s; on timeout, error or device loss the window falls back to streamed frames and says why. It has not drawn a frame on any machine yet: software WebGPU runs out of memory compiling the kernel, and no browser with a real GPU was available.
- **Streamed frames, the fallback.** The engine renders natively (CPU or GPU) and the window shows its frames from `/api/render/*`. This is the working path today.
- **Interaction regimes.** `render.interaction` tells the engine the camera is moving: 1-sample passes at a reduced resolution sized to the frame budget (Viewport quality: 16, 33 or 66 ms), then a ladder of 0.25, 0.5 and full resolution 150 ms after the last move, then accumulation until settled.
- **Invalidation levels.** Commands report `none`, `display` (re-develop, keep samples), `region` (both engines clear only the screen rectangle of the parts using an edited material, padded by 6 pixels, and keep every other pixel's samples; this holds also when the edit adds a material, as `library.apply` does: the CPU through `changed_instances`, the GPU through `GpuRenderer::update_region`) or `full`; camera moves write only the camera block. `scene.summary` carries a `content_revision` that camera moves do not change.

## The crash journal

The engine now drives `fsh-format`'s journal. The service starts it with `<data>/sessions` (`formshot-engine dispatch --journal`, or `fsh_py.Session(journal)`); every editor mutation is recorded after it applies, with snapshots every 100 entries. `file.recover_list` lists sessions left behind with their command counts and any journal error, and `file.recover {session}` restores the document and its undo history from the journal, a snapshot plus the journal, or the newest snapshot. Killing the engine mid-session and recovering through these commands has been run; the window has no recovery dialog yet, so recovery goes through the palette, MCP or the command line. The window's WebAssembly session keeps no journal.

## Command groups

Commands added from the import work on live in `native/crates/fsh-commands/src/ext/`, one module per group, so that groups can be written side by side without touching the same lines:

| Module | Commands |
| --- | --- |
| `ext/import.rs` and `ext/import/` | `import.probe`, `import.start`, `import.status`, `import.cancel`, `file.reimport`; the schemas of `file.import` and `file.open` |
| `ext/cad.rs` | `cad.status`, `cad.parts`, `scene.retessellate` |
| `ext/handoff.rs` | `handoff.inspect`, `handoff.open` |
| `ext/materials.rs` | `material.types`, `material.node_kinds`, `material.program`, `material.preview_maps`, `material.labels`, `material.get` |
| `ext/library.rs` and `ext/library/` | `library.list`, `library.get`, `library.favorite`, `library.recent`, `library.apply`, `library.save`, `library.remove`, `library.thumbnail`, `library.thumbnails` |
| `ext/lighting.rs` and `ext/lighting/` | `light.ies_info`, `light.load_ies`, `environment.load_image`, `studio.list`, `studio.apply`, `studio.capture` |
| `ext/camera.rs` | `camera.pick_focus`, `camera.get`, `camera.lens_kinds` |
| `ext/image.rs` | `image.display_transforms`, `image.ocio_info` |
| `ext/output.rs` and `ext/output/` | `render.passes`, `render.queue_add`, `render.queue_list`, `render.queue_cancel`, `render.queue_remove`, `render.queue_move`, `render.queue_clear`, `render.queue_pause`, `render.output_formats`, `render.output_thumbnail` |
| `ext/denoise.rs` | `denoise.status`, `denoise.oidn_status`, `denoise.oidn_device`, `denoise.oidn_release`; the denoiser choice and the Open Image Denoise route |

The document commands of the same work are in `fsh-scene`'s table: `light.set_ies`, `light.set_links`, `environment.add_pin`, `environment.set_pin`, `environment.remove_pin`, `environment.set_image`, `studio.apply_preset`, `camera.duplicate`, `camera.rename` and `image.set`.

Each module fills `COMMANDS` (name, description, change level, mutates, read only, a schema function) and answers its names in `dispatch`, returning `None` for any other; `ext::commands()` chains the groups into the catalogue after the engine commands, and `Engine::dispatch_value` routes their names to `ext::dispatch`. A group reaches the session through a few `pub(crate)` helpers of `engine.rs`: `changed` (apply an outcome's change level), `refresh_render`, `import`, `install_editor`, the `State` fields and the journal notes. Commands that change the document as data (`material.set_slot`, `material.set_graph`, `scene.set_part_mesh` and the rest) stay in `fsh-scene`'s table, so they are undoable and journalled like every other edit. Each module was reserved as an empty file before its owner started, so ownership was decided by path.

## Import

[`IMPORT.md`](IMPORT.md) has the detail. The flow:

1. **Read.** `fsh_io::read_any` picks a reader by content, then extension (glTF/GLB, OBJ, STL, PLY, 3MF, FBX natively); STEP and IGES go to `fsh-cad` instead. Readers give a `RawScene`: nodes, meshes, materials with texture slots, images inside the file.
2. **Clean.** The shared pass validates, welds, makes normals and MikkTSpace tangents, finds repeated parts (also rotated or mirrored), resolves units (option, declared, else a guess with a confidence) and the up axis, and stands the model on the floor.
3. **Prepare.** `ext/import/run.rs::prepare` converts to one `scene.import` payload, wraps or merges the top nodes, records `source.path`, `source.node` and `source.options` in node metadata, and embeds the textures it can read as `fshot:textures/...` members. It never touches the document.
4. **Apply.** `apply` runs the payload, the root rename and framing in one history group, so an import is one undo step and one journal command, then reports the change.

`file.import` runs all four at once. `import.start` runs steps 1 to 3 on a worker thread against an empty document (CAD reads included, with cancel killing the worker) and answers `{job}`; the next engine call applies a finished job unless a history group is open; `import.status` reports stage and fraction; `import.cancel` and a document change (new, open, close, recover) leave the document untouched. `file.reimport` reads the sources again and matches parts by `source.node`, a unique name, then a unique shape, swapping meshes with `scene.set_part_mesh` so part ids stay. In the window the import module probes, shows the sheet, uploads in a browser (`/api/imports`) or passes the real path on the desktop, and polls the job.

## CAD and family hand-offs

STEP and IGES are read by FormCAD's kernel worker (OpenCascade), started as a child process by `fsh-cad` and spoken to in JSON lines; the engine never downloads it. It is found through `FORMSHOT_CAD_WORKER`, beside the program, or in `<user cache>/formshot/workers/<tag>/`, where the service's `POST /api/cad/worker/fetch` or `./formshot cad fetch` puts it after checking every file against a pinned record. CAD imports keep their source in the project, tag parts with `cad.*` metadata, and `scene.retessellate` rebuilds their meshes at another quality without changing part ids.

FormSculpt and FormFabric hand over through GoF folders, FormSurface through map folders, and FormCAD through its GLB and 3MF exports; `fsh_io::family` recognises each. The service watches the GoF folder and FormSurface's exports while the window is open, holds each arrival, and the window asks the person (decline, open once, always allow that app); `handoff.open` then brings it in as one undo step, with FormSurface's maps as document textures. Outside agents reach the same commands through MCP and its consent.

## Materials from the document to the tracers

[`MATERIALS.md`](MATERIALS.md) has the detail. The pipeline:

1. **Document.** A `Material` holds a type id (one of 18 presets of one OpenPBR-style surface model), `params`, optional texture `slots` keyed by material input, and an optional `graph` of nodes (textures, mapping, maths, ramps, normal map, bump and ten procedural patterns), and an ordered list of `labels` (images projected onto the part).
2. **Compile.** `fsh_scene::compile_material` turns slots and graph into a `fsh_materials::Program`: graph outputs win over slots, slots over constants; pure operations are folded, dead code dropped, at most 32 vec4 registers allocated. A material with nothing that varies compiles to a constant program whose `base` is exactly the old per-material inputs.
3. **Snapshot.** `flatten()` gives each `RenderMaterial` its `Arc<Program>` and lists the textures programs sample as `RenderTexture`s, deduplicated by path and colour space.
4. **Textures.** `fsh_commands::textures` decodes each `RenderTexture` once (fsh-io's `decode_image`: PNG, JPEG, HDR, EXR), builds mips, and hands the resulting `TextureSet` to the running renderer through `PreviewRenderer::set_textures` when the list or a file changes, restarting the picture; missing images sample their slot's fallback with a warning in `render.status`.
5. **Tracers.** The CPU tracer builds a `HitContext` per hit (with a ray-cone footprint) and calls `Program::evaluate` with the `TextureSet`; constant materials take `program.base` and never run the interpreter. The GPU tracer packs the same set and every program's `encode_f32()` blob into its existing `tables` buffer (no new binding), runs the same opcodes in `program.wgsl` (with `procedural.wgsl` and `texture.wgsl`), and leaves the interpreter out of the kernel when no material needs it; a program it cannot run, or textures that do not fit, send the job to the CPU. Thin film and dispersion are per-material constants applied after the program in both.
6. **Preview.** `material.preview_maps` bakes a program on a 1 m square into base colour, roughness, metalness and normal maps, which the window's Material preview mode samples by mesh uv0, sampling the engine's loaded textures through the same cache.

The window edits materials through the Material page (types, parameters, slots) and the graph editor, both by document commands, so every edit is undoable.

## The material library

[`LIBRARY.md`](LIBRARY.md) has the detail. 249 presets live as JSON files in `assets/library/materials/<category>/` with a generated `index.json` that lists each file's SHA-256; every number is traced to measured data (refractiveindex.info, CC0), a published table, or an authored choice named in the file. The engine's `library.*` commands find the library (`FORMSHOT_LIBRARY`, the app's bundled resources, or `assets/library` above the program), check the index against every file, search and rank, keep favourites, recent presets and the user's own presets in the user data folder, and apply a preset as one undo step (type defaults, then the preset's values, then the type's graph tuned to it). Thumbnails are rendered by the CPU tracer on FormShot's own material ball on a background thread and cached by preset hash; the service serves them, and the window's virtual grid asks only for tiles in view.

## Lighting, cameras and the image

[`LIGHTING.md`](LIGHTING.md) and [`IMAGE.md`](IMAGE.md) have the detail. The outline:

- **Lights.** Area lights gain a spread (a `cos^n` beam) and soft edges; point and spot lights take IES LM-63 profiles, read by `fsh_io::ies`, kept in the project as `.ies` texture members and resampled onto one grid both tracers read; any lamp can be linked to the parts it lights and the parts that shadow it. Defaults take the old arithmetic, so old scenes render byte-identically.
- **Environment.** The sky has a model choice: the simple sky of earlier versions (default) or the Hosek-Wilkie physical sky with a limb-darkened sun, baked into the same tables on both tracers. Pins (lights painted into the environment), a finite dome, a backplate and a background image are in the document and the GPU's lighting block, and both tracers render them (LIGHTING.md has the rules).
- **Studio presets.** A `formshot.studio` JSON file holds lights, environment, ground, cameras, views, image style and render settings for a reference product; `studio.apply_preset` fits it to the real product in one undo step. Seven built-in presets ship in `assets/library/studios/`, and the user's own live beside the user's material presets.
- **Cameras.** Shifted perspective, two fisheye mappings, equirectangular and cylindrical projections join perspective and orthographic; apertures can be round or bladed and anamorphic; `camera.pick_focus` focuses on the part under a point of the image, and keep focus keeps the focal plane's offset as the camera moves. The raster modes still draw the new projections as perspective.
- **The image.** One develop step (`fsh_render_cpu::develop`) grades (white balance, tones, saturation, contrast), applies spatial effects (chromatic aberration, vignette, energy-conserving bloom, sharpening) and a display transform (PBR Neutral, AgX, ACES 1.3 from the Academy's CTL, sRGB, raw, or OpenColorIO through `fsh-ocio`), with exact 8-bit quantizers; style edits are display-level, so samples are kept. The window's WebGPU viewport runs a WGSL port of the same develop.

## Output and denoising

[`OUTPUT.md`](OUTPUT.md) and [`DENOISE.md`](DENOISE.md) have the detail. The outline:

- **Passes.** 23 render passes in four classes (nine light passes that sum to the beauty, data passes, two ids, and Cryptomatte by object and material), the same on both tracers; on the GPU they follow the beauty in the accumulation buffer, with no new binding.
- **Writers.** `fsh_io::write` writes PNG, JPEG, TIFF, OpenEXR and PSD with no image library: one layered EXR or PSD per job, or one file per pass.
- **The render queue.** `render.queue_*` renders jobs one at a time on their own thread and renderer while the viewport keeps refining; a job captures the document when it is added, writes part files and renames them when every file is done, and names files from a template. The service lists outputs and thumbnails them; the window's Final Render window drives it.
- **Denoisers.** The own denoiser (`fsh-denoise`) runs in every denoised develop, guided by the film's albedo, normal, depth and variance, at Fast, Balanced or High. Intel Open Image Denoise is optional: the service downloads it against a pinned record, `fsh-oidn` loads it at run time, and the document's `render.denoising` chooses it; any failure falls back to the own denoiser with a note. The GPU tracer runs the own denoiser on the device natively (fsh-render-gpu `denoise.rs`), the CPU filter otherwise.

## Shots, animation and light transport

The detail is in [`SHOTS.md`](SHOTS.md), [`CONFIGURATOR.md`](CONFIGURATOR.md), [`TEMPLATES.md`](TEMPLATES.md), [`MEASURE.md`](MEASURE.md), [`ANIMATION.md`](ANIMATION.md), [`VIDEO.md`](VIDEO.md) and [`TRANSPORT.md`](TRANSPORT.md). The outline:

- **Document blocks.** Each of these is a block of `DocumentData` in `fsh-scene`, left out of the saved file while it is empty or at its default, so older projects load unchanged and save byte for byte: `shots` (`shots.rs`, `shots/`), `variants` (material variants and model sets, `variants.rs`, `variants/`), `configurator` (`configurator.rs`, `configurator/`), `measurements` (`measure.rs`, `measure/`) and `animation` (`animation/`: tracks, keys, rigs, the timeline). Render settings gained `motion_blur` and `transport` (spectral and caustics settings in `transport/`); materials gained the medium, edge and fibre fields; cutaway nodes gained `invert`. Their commands are in the `commands!` table and so are undoable and journalled; `scene.remove`, `scene.duplicate`, `camera.remove` and `material.remove` keep these blocks consistent (a removed node leaves shots, variants, cutaway targets, rigs and configurator actions).
- **Command groups.** The engine-side commands of each live in `fsh-commands/src/ext/`: `shots.rs` (`shot.list`, `shot.render`), `variants.rs` (`variant.list`, `model_set.list`, `variant.diff`), `configurator.rs` (`config.get`, `config.check`, `config.list`, `config.render_all`), `templates.rs` and `templates/` (`template.*`), `measure.rs` and `measure/` (`measure.list`, `measure.pick`, `measure.render`, and the drawing of measurements into renders), `anim.rs` (`anim.seek`, `anim.status`, `anim.sample`), `video.rs` and `video/` (`anim.render`, `video.encode`, `video.ffmpeg`) and `transport.rs` (`transport.features`).
- **Editor time and motion.** `Editor::set_time` sets the time the snapshot shows; `Editor::evaluated` is the document laid over by its keys and rigs at that time (`animation::evaluate`), and is the same document when nothing moves. The snapshot of a document with motion blur on carries each moving part's and the camera's motion over the shutter (`motion.rs`), which both tracers read; `anim.seek` is the one command that sets the time.
- **`queue_documents`.** `ext/output.rs` has one function that queues jobs for documents prepared by a command: a copy of the open document with a shot applied (`shot.render`), a configuration applied (`config.render_all`), a frame's time evaluated (`anim.render`), or the document as it is with measurements drawn (`measure.render`). They take `render.queue_add`'s output, settings, camera and device arguments plus `measurements`, and the open document and its history never change. A movie job follows the frame jobs of `anim.render` and runs ffmpeg as a separate program (`video/`). The window reaches all of them through one route, `render.source`, which opens Final Render with the source and sends its own options along (see [`OUTPUT.md`](OUTPUT.md)).
- **The CPU tracer.** The tracer's scene is layered: `geometry.rs` holds a `CutScene` (cutaway filtering and caps, `cutaway.rs`) over a `FibredScene` (the instances' two-level BVH from `fsh-accel` plus each material's grown fibres as curve BVHs, `fibres.rs`) over the plain accel scene; every closest-hit and occlusion query goes through the cut first. With no cutaways and no fibres each layer answers directly, which is why such scenes render exactly as before. Inside the path loop, `media.rs` holds a path's medium stack, the free-flight sampling and the `Closure` that says what scatters at a point: the material's BSDF (or a fibre's), the subsurface variant, or the exit of a subsurface walk. `edges.rs` rounds normals, `spectral.rs` and `spectral/` hold wavelength sampling, the CIE tables and the uplift table, and `caustics.rs` and `caustics/` hold the photon passes. The GPU port of each of these is in [`GPU-ENGINE.md`](GPU-ENGINE.md); a scene it cannot draw is refused with a code and the CPU draws it.

## Ports and processes

| Port or name | What |
| --- | --- |
| 5300 | Vite development server for the window |
| 5301 | Vite preview of the built window |
| 8300 | the service on 127.0.0.1 |
| `formshot-engine` | the Rust command line program (`fsh-cli`) |
| `formshot-engine-backend` | the frozen service, the desktop sidecar |
| `fsh_py` | the engine as a Python module inside the service |
| `fsh_wasm` | the engine as a WebAssembly package in the window, built by `./formshot engine wasm` into `frontend/src/engine/pkg` |
