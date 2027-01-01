---
name: formshot-harness
description: "Guides work on formshot, the Form-family 3D product renderer by nodemode-ai. Use whenever a task touches its Rust engine (fsh-*), CPU or GPU (wgpu, WGSL) path tracers, the live viewport (WebGL2, WebAssembly on WebGPU), layered materials, the .fshot file, MCP tools and profiles, the headless service, the scripting channel, the Python client, plugins, live links, the Blender add-on, the agent guide, the render farm (fsh-farm, workers, token, bundles), the FastAPI service, Tauri desktop or Android app: the document, commands, BVH, BSDFs, model import (glTF, OBJ, 3MF, FBX, STEP, IGES, 3DM, IFC, USD), hand-offs, material graphs, the library, MCP consent, the agent dock, providers and Chat, the titlebar and menus, editors, export, doctor and notices runs, version bumps, or any file under native/, frontend/src, backend/, python/, plugins/, integrations/, src-tauri, android/ or setup/. Enforces project laws (SEDO, zero DOM flicker, z-index tokens, tests only where the owner asked). Not for formsculpt or formsurface."
license: Apache-2.0
metadata:
  nodemode.author: nodemode-ai
  nodemode.pack-version: "0.38.0"
---

# Formshot Harness

formshot is the Form family's 3D product renderer by nodemode-ai (Apache-2.0): open a model, drag materials onto parts, light it, watch a physically based picture converge, then render stills, animations and variants. It is modeled on its siblings formsurface (shell and service), formsculpt (launcher, setup and engine bridge) and formvis (the shared dock). Current state: 0.38.0 on `main`; the newest release is 0.37.0, through FormCompiler. The history: at 0.2.0 the shell, the document and project file, the CPU path tracer and the command line render exist; everything else is planned with the version the plan gives it, and the sub-skills mark it planned. Since then the GPU path tracer (fsh-render-gpu, held to the CPU picture), device choice with a fallback to the CPU, the live viewport (WebGL2 raster modes, picking, gizmo, interaction regimes, an optional WebAssembly engine on WebGPU with a streamed fallback) and the engine-driven crash journal have landed. GPU work has run only on software drivers (lavapipe, SwiftShader, llvmpipe), and the path tracer in the window has not drawn a frame yet. After that came import (3MF, FBX, background jobs, reimport, embedded textures), STEP and IGES through FormCAD's kernel worker (fsh-cad), family hand-offs, material types, texture slots, graphs compiled to a material program, and the material library; both path tracers run material programs with textures (loaded by `fsh-commands/src/textures.rs`), image labels, thin film and dispersion. Then lighting (light spread, edge softness, IES profiles, light and shadow links, the Hosek-Wilkie physical sky, studio presets; pins, finite dome, backplate and background image are in the document but still being rendered), cameras (six projections, bladed and anamorphic apertures, pick focus), the image (grade, effects, AgX, ACES 1.3, OpenColorIO through fsh-ocio), 23 render passes with Cryptomatte, image writers in fsh-io, the render queue, and the denoisers (fsh-denoise, optional Open Image Denoise through fsh-oidn) landed; the GPU port of the denoiser is still being merged. At 0.9.0 shots, material variants and model sets, the configurator with rules, material templates and measurements (document blocks in fsh-scene with groups in fsh-commands), keyed animation with rigs, motion blur on the CPU (the GPU refuses moving scenes), and frame sequences and movies through a separate ffmpeg program landed, with their window pages and the timeline. At 0.10.0 advanced light transport landed on the CPU (nested media, volumes, subsurface, spectral rendering with dispersion, photon caustics, cutaways with caps, rounded edges, fibres) and the GPU ports of media, motion blur, spectral, cutaways and rounded edges; the GPU still refuses caustics, fibres, more than 4 overlapping media and more than 32 cutaways, and `transport.features` says which engine renders what. P16 (0.11.0) brought the editors: node editor preview and setups, the UV editor over fsh-uv, label placement, one Preferences table, shortcuts, workspaces, presentation mode and menus that fit under the bar. P17 (0.12.0) brought exchange: one export scene for GLB, OBJ, STL, PLY, USD and USDZ with fsh-bake for what a format cannot carry, web configurator and spin viewer folders, 3DM, IFC and USD import, and MaterialX and texture set import. P18 (0.13.0) brought agents: a headless service with its own consent and folder rules, MCP profiles with curated `formshot_*` tools, the agent guide in the engine (`help.guide`), a local scripting channel with a Python client, plugins run as processes, live links (`link.*`) with a Blender add-on, Keep in sync for hand-offs, a console in the window, and render setups and a self-test in `formshot-engine`. P19 (0.14.0) brought the render farm: the crate `fsh-farm` (token, sealed wire, bundles, worker, dispatcher; native only, no engine), the `farm.*` commands, `formshot-engine worker` and `farm`, and the Render Farm window; it has run as processes on loopback addresses, not yet on two separate machines in the builders' logs. 0.15.0 was a showcase pass with no engine change: five demo projects in `assets/demos` replace Home's templates (the four built-in templates stay behind New project, imports and `file.new`), the README took the Form family layout with screenshots and renders (the full feature list and the limits are in `docs/FEATURES.md`), and the app wears the owner's two-bottle icon. 0.15.1 fixed the Windows install (`backend/oc_install` activates `venv/Scripts/activate` when there is no `venv/bin/activate`). 0.15.2 gave every MCP tool and catalogue command all four hints, with destructive meaning a change undo cannot take back (`catalogue::DESTRUCTIVE`), and added the test suites the owner asked for (`backend/tests/`, and `tests/` in fsh-accel, fsh-farm and fsh-commands) with a CI job that runs them and the self-test. 0.35.0 added materials and shapes drawn by a separate program the person downloads, and 0.36.0 named them FormMaterials, with a maker for the person's own presets, and 0.37.0 brought them to 3,000 (`docs/FORMMATERIALS.md`); its window, installer, routes and presets are family files, the same bytes in FormSurface, FormSculpt and FormCraft. 0.38.0 reads rigged glTF posed, at a moment of a clip when asked (`fsh-io/src/gltf_pose.rs`, `clip` and `clip_time` of `file.import`). Read the code before trusting a claim here.

This pack exists so that an agent entering the repo cold edits the right layer, in the right order, under the project laws, and proves the result.

## Layout

```
formshot-harness/
  SKILL.md                      this file, the router
  references/evals.md           eight evaluations and the trigger list
  sub-skills/[skill-name]/SUB-SKILL.md
    engine-core  scene-document  cpu-tracer  gpu-tracer  materials  io-formats
    cad-and-handoffs  material-library  command-registry  agent-substrate
    ui-shell  viewport  engine-service  desktop-shell  verification
    editors  exchange  render-farm
```

Sub-skill paths resolve as `sub-skills/[skill-name]/SUB-SKILL.md` from this folder.

## Subsystem map

| Area | Location | Role |
| --- | --- | --- |
| Rust engine | `native/` (one Cargo workspace, edition 2021, all crates 0.38.0) | everything that knows about scenes, rays and pixels |
| fsh-core | `native/crates/fsh-core` | maths, Transform, Ray, Aabb, Rgb in ACEScg, typed ids and document keys, units, the deterministic sampler, warps and MIS heuristics; std only |
| fsh-scene | `native/crates/fsh-scene` | the document, the command enum and its table, undo and redo with merge and groups, change levels, selection, `flatten()` to `RenderSnapshot`; the 18 material types, texture slots, material graphs, the compiler to programs and the preview bake; `lighting/` (IES table, link masks, pins, dome, pictures, reference evaluation, studio presets), camera lens fields, the image style, passes and `denoise_settings.rs`; the document blocks `shots`, `variants` (with model sets), `configurator`, `measure` and `animation` (tracks, keys, rigs), and `motion.rs` (motion blur settings and the shutter flatten); `mesh_replace.rs` (`mesh.replace`, a mesh's data replaced under the same key, the UV editor's one write) |
| fsh-accel | `native/crates/fsh-accel` | two-level binned-SAH BVH, watertight triangle test, `Intersector` |
| fsh-materials | `native/crates/fsh-materials` | the layered surface BSDF (diffuse, GGX, coat, transmission, fuzz) with energy compensation tables; thin film and dispersion (`film.rs`, `optics.rs`); the material program (25 opcodes, 24 the label projection), the texture sampler and mips, its interpreter, texture pixel types and the ten procedural patterns; media and phase functions (`medium.rs`, `phase.rs`, `scatter.rs`) and fibre shading (`fibre.rs`, `fibre_lobes.rs`) |
| fsh-io | `native/crates/fsh-io` | glTF/GLB, OBJ, STL, PLY, 3MF and FBX (ufbx, native only) readers to a raw scene with texture slots, clean-up with tangents, `probe`, the Form family hand-off readers (`family/`), PNG and HDR or EXR writers; the IES LM-63 reader (`ies.rs`); `write/`, layered writers for PNG, JPEG, TIFF, OpenEXR and PSD; `export/` (`ExportScene`, GLB, OBJ, STL, PLY writers); `usd/` (the `Stage`, usda, usdc, USDZ, build and import); `rhino/` (3DM) and `ifc/` readers; `mtlx.rs` and `mapset.rs` (MaterialX, texture sets) |
| fsh-cad | `native/crates/fsh-cad` | STEP and IGES through FormCAD's kernel worker (a child process, JSON lines): locate, client, quality, `.mesh` parsing, colours and shared shapes, file scans; native only |
| fsh-format | `native/crates/fsh-format` | the `.fshot` stored ZIP, deterministic save, validated load, atomic write, embedded textures named by SHA-256, kept CAD sources, the command journal and recovery |
| fsh-render-cpu | `native/crates/fsh-render-cpu` | the CPU path tracer (the specification engine), progressive passes and the 23 render passes, the physical sky (`hosek.rs`), lamp shaping and links (`lamp_extras.rs`), every camera projection, develop (`develop/`: grade, effects, AgX, ACES, quantizers, the OpenColorIO adapter), denoising through fsh-denoise; motion blur (`motion.rs`), media and subsurface (`media.rs`), spectral rendering (`spectral/`), photon caustics (`caustics/`), cutaways (`cutaway.rs`), rounded edges (`edges.rs`) and fibres (`fibres.rs`) |
| fsh-ocio | `native/crates/fsh-ocio` | FormShot's own OpenColorIO v2 evaluator (YAML, configs, transforms, LUTs, ACES built-ins); std only, wasm32-safe |
| fsh-denoise | `native/crates/fsh-denoise` | the own a-trous denoiser (Fast, Balanced, High), deterministic everywhere; the specification a GPU port matches |
| fsh-oidn | `native/crates/fsh-oidn` | Intel Open Image Denoise loaded at run time with libloading, never linked; native only |
| fsh-render-gpu | `native/crates/fsh-render-gpu` | the GPU path tracer on wgpu 30: one WGSL megakernel, software BVH and ray-query traversal, refusals, bands, readback, the lighting block (`lighting.rs`, `lighting.wgsl`), pass records in the film, the transport and geometry blocks (`media.rs`, `spectral.rs`, `transport.rs`, `geo.rs`) behind per-feature kernel overrides; held to fsh-render-cpu's picture (the planned-for-0.3.0 tracer, now built) |
| fsh-uv | `native/crates/fsh-uv` | the UV engine: charts, seams, conformal unwrap, relax, pack, symmetry, measures, layout pictures; fsh-core only, deterministic, wasm32-safe |
| fsh-bake | `native/crates/fsh-bake` | `bake_export`: materials baked into pictures for export on own uvs or an atlas; deterministic for any thread count |
| fsh-farm | `native/crates/fsh-farm` | the render farm, no engine: `token.rs` (the farm token, 0600), `wire.rs` with `wire/` (handshake and sealed records), `msg.rs`, `bundle.rs` with `bundle/` (pack, archive, cache, refs, ocio), `worker.rs` (`serve`, the `JobRunner` trait), `dispatch.rs` with `dispatch/` (`Farm`, run, names, output); native only; depends on fsh-format and the crypto crates |
| fsh-character | `native/crates/fsh-character` | characters from form3d's data packs, no document: `lib.rs` (`Recipe`, `Figure`, `Piece`), `body.rs`, `ellie.rs`, `hair.rs`, `look.rs`, `marks.rs`, `garment.rs` with FormFabric's `settle.rs`; native only; written into the document by `ext/character` (`character.*`), packs installed by `backend/app/routers/packs.py` |
| fsh-commands | `native/crates/fsh-commands` | the one catalogue (280 entries at 0.14.0; `formshot-engine catalogue` prints 276, without four aliases), the texture loader (`textures.rs`) and `dispatch(session, name, args)` over an engine session; device choice and the GPU fallback ladder, interaction regimes, render jobs and the render region, picking and framing, the crash journal; `src/exchange/` (export scene builder, bake hook); command groups in `src/ext/` (import with jobs and reimport, cad, handoff, materials, library with its thumbnail worker, lighting with studio presets, camera, image, output with the render queue, denoise with the Open Image Denoise route, shots, variants, configurator, templates, measure, anim with frame sequences, video with the ffmpeg finder and movie jobs, transport with its feature table, graph, uv, exchange, web, spin, matimport, `ext/guide.rs` with its Markdown pages in `ext/guide/` (`help.guide`), `ext/link.rs` with `ext/link/` (`link.hello`, `link.sync`, `link.camera`, `link.status`, `link.forget`), `ext/farm.rs` with `ext/farm/` (`farm.workers`, `farm.add_worker`, `farm.remove_worker`, `farm.token`, `farm.submit`, `farm.status`, `farm.cancel`; native only, empty on wasm32)) |
| fsh-cli | `native/crates/fsh-cli` | `formshot-engine`: render (`--device`, `--frames`, `--turntable`, movie outputs, and by name `--camera`, `--shot`, `--config`, `--studio`, `--all-shots`, `--all-configs`, `--name`, `--skip-existing` in `setups.rs`), info, convert, devices, bench, `selftest` (`selftest.rs`), `guide` (`guide.rs`), catalogue, dispatch (`--journal`) over stdin JSON lines, and the farm: `worker` (`worker_cli.rs`, the `JobRunner` over `setups::render`, with two hooks in `main.rs`) and `farm token|workers|submit` (`farm_cli.rs`, `farm_cli/submit.rs`) |
| fsh-py, fsh-wasm | `native/crates/fsh-py`, `fsh-wasm` | PyO3 module `fsh_py` and the wasm-bindgen package (session, service mirror, `create_viewport` on WebGPU, the GPU develop in `present.rs`, `develop.wgsl`, `effects.wgsl`, OpenColorIO tables, the WebGPU self-check in `check.rs`), both outside the default members |
| Frontend | `frontend/` (vanilla TypeScript, Vite, port 5300) | `src/shell/` frame, registry, menus, Home, Preferences from one table (`settings.ts`, `settings-pages.ts`), dock adapter; `src/ui/` workspace and viewport, `import/`, `cad/`, `handoff/`, the Material page (`pages/material.ts`, `material/`), the editors (`graph/`, `uv/`, `labels/`, `shortcuts/`, `workspaces/`, `present/`, `menu-fit.ts`), the library panel (`library/`), the Lighting and Environment pages (`lighting/`), the Camera page (`camera/`), the Image page (`image/`), the Final Render window and queue (`render/`), the Shots and Configurator pages (`shots/`, `configurator/`), material templates (`templates/`), the measure tool (`measure/`), the timeline (`timeline/`), Render Animation (`movie/`), the light transport controls (`transport/`), the console (`console/`), the Plugins window with plugin panels (`plugins/`) and the Render Farm window with Render on farm in Final Render (`farm/`); `src/engine/` client, streamed render loop, `raster/` (WebGL2), `gpu/` (WebGPU engine), `pkg/` (built wasm, ignored); `src/dock/` shared dock |
| Backend | `backend/app/` (FastAPI, 127.0.0.1:8300) | window key and local guard, projects library, engine bridge (with the journal folder), render routes, mesh and snapshot byte routes, `/mcp` (`routers/mcp.py` over `mcptools/`: `curated.py`, `profiles.py`, `places.py`), consent (`agent/consent.py`) and the folders a headless service allows (`agent/paths.py`), the agent bus (with the Preferences file commands in `agent/cmd_prefs.py`), the scripting channel (`scripting/`: `channel.py`, `discovery.py`, `observe.py`), plugins (`plugins/`: `host.py`, `manifest.py`, `materials.py`, `routes.py`), Keep in sync (`handoff_watch.py`); `routers/` imports (uploads, sweep), cad (worker fetch), handoff (watcher, offers, the sync routes), textures (images and `.ies`), library (thumbnails), denoise (Open Image Denoise fetch), output (render files, thumbnails, open folder) |
| Python client and plugins | `python/formshot/`, `plugins/`, `python/examples/` | `client.py` (discovery, connect, commands made from the catalogue, batches, events, link helpers), `plugin.py` (the author API) and `plugin_host.py` (the process that runs one plugin), `commands.md` (generated by `agents sync`, never edited by hand); `plugins/template/` and five example plugins; standard library only |
| Blender add-on | `integrations/blender/formshot_link/` | the live link client for Blender 4.2 and later (`channel.py` and `sync.py` use the standard library only, `blender.py` is the one module that imports `bpy`); Apache-2.0 |
| Material presets | `assets/library/` | 311 preset JSON files and the generated `materials/index.json`, and seven studio presets in `studios/`, bundled as a Tauri resource |
| Demo projects | `assets/demos/` | five `.fshot` projects with `thumb.webp` previews and `index.json` (order, names, tags, credits), Home's templates since 0.15.0 through `backend/app/project_library.py` (`demos`, `demo:[id]` templates copied on create); credits in `assets/demos/README.md` and NOTICE.md; bundled as the Tauri resource `demos` |
| Sidecar entry | `backend/formshot_engine.py` | PyInstaller entry, frozen as `formshot-engine-backend` |
| Desktop | `src-tauri/` (Tauri 2) | splash, sidecar start, window key, main window, `.fshot` association, updater; the own titlebar on Linux and Windows (`titlebar.rs`) |
| Android | `android/`, `backend/formshot_android.py`, `setup/build_android`, `setup/android_wheels.py` | FormPDF's shell: Chaquopy runs the service with `fsh_py` built for arm64, a WebView shows the window; what Android does not do is in `backend/app/android.py` |
| Dispatcher | `./formshot`, `./build_app` and `setup/` | one script per task; `serve --headless`, `mcp` (`mcp/server.py`, `setup/mcp_stdio.py`), `script` (`setup/script.py`), `agents` (`setup/agents.py` with `agents_guide.py` and `agents_python.py`) |

## Dependency graph

```
fsh-core  <-  fsh-scene, fsh-accel, fsh-materials
fsh-scene  ->  fsh-materials (the program types; re-exported as fsh_scene::fsh_materials)
fsh-io, fsh-format  ->  fsh-core, fsh-scene
fsh-cad  ->  fsh-core, fsh-io (and FormCAD's kernel worker as a child process, never linked)
fsh-ocio  ->  std only;  fsh-denoise  ->  rayon (natively);  fsh-oidn  ->  fsh-denoise, libloading (native only)
fsh-uv  ->  fsh-core only
fsh-bake  ->  fsh-core, fsh-scene, fsh-materials, fsh-io
fsh-render-cpu  ->  fsh-core, fsh-scene, fsh-accel, fsh-materials, fsh-ocio, fsh-denoise (rayon)
fsh-render-gpu  ->  fsh-core, fsh-scene, fsh-accel, fsh-materials, fsh-render-cpu (wgpu, bytemuck; pollster natively)
fsh-farm  ->  fsh-format and the crypto crates only (chacha20poly1305, x25519-dalek, hkdf, hmac, sha2, getrandom, zeroize); it never links an engine, the worker renders through its `JobRunner` trait
fsh-commands  ->  every crate above (fsh-render-gpu, fsh-cad, fsh-oidn and fsh-farm natively only)
fsh-cli, fsh-py, fsh-wasm  ->  fsh-commands; fsh-cli also fsh-io and fsh-farm (it implements `JobRunner`); fsh-wasm also fsh-ocio and fsh-render-cpu, and on wasm32 fsh-render-gpu (WebGPU)
backend/app/engine.py  ->  fsh_py (Binding) or formshot-engine dispatch --journal (Process, JSON lines)
backend/app/routers/mcp.py  ->  backend/app/mcptools (profiles, curated tools), the engine catalogue, through agent/consent.py and agent/paths.py
backend/app/scripting, backend/app/plugins  ->  the engine through app.engine; plugins reach the channel as child processes (python/formshot/plugin_host.py, client.py)
python/formshot, integrations/blender, plugins  ->  the scripting channel only (standard library; bpy only inside Blender)
backend/app/handoff_watch.py  ->  app.engine (file.reimport), routers/handoff.py
window (frontend/src/engine)  ->  /api/engine/* (incl. mesh/{key}, snapshot), /api/render/*, /api/projects/*
window (frontend/src/engine/gpu)  ->  frontend/src/engine/pkg/fsh_wasm.js when built (optional)
src-tauri  ->  frozen service sidecar  ->  built frontend
catalogue (from fsh-commands)  ->  MCP tools, palette entries engine.[name], agents sync
```

Confirm an edge against the Cargo.toml files before relying on it.

## Laws

These come from the dev-rules operating mode and apply to every sub-skill.

1. SEDO: surgical hand edits only, one region at a time. No scripts, patches, sed, git apply or codemods to change source.
2. Zero DOM flash, flicker or re-render: patch nodes in place (`patchList`, `setText`, `swapMedia`), reserve space for what loads later, theme applied before first paint.
3. Every z-index is a `var(--z-*)` token from `frontend/src/styles/tokens.css`.
4. No icon libraries. Icons are inline currentColor SVG in `frontend/src/shell/icons.ts`. Claude Code uses the robot head (`agent`), Chat the speech bubble (`chat`); the three-star sparkle is never used.
5. No emoji anywhere. No em dash (use a comma, colon, parentheses or the interpunct).
6. Near-zero comments and no commented-out code. Rationale goes to the HASHOUT_LOG of the side (`frontend/`, `backend/`, `native/`, `setup/`, `src-tauri/`).
7. Versions v*.*.* are bumped together at every site: `VERSION`, `frontend/package.json` and lock, `frontend/src/version.ts`, `backend/app/__init__.py`, every `native/crates/*/Cargo.toml` and `native/Cargo.lock`, `src-tauri/Cargo.toml` and `tauri.conf.json`, the README version badge and Live status badge, CHANGELOG.
8. Conventional Commits with the version in the summary, no attribution lines. nodemode-ai's own work is authored as nodemode-ai; a contributor, and any chat or agent working for one, commits under the contributor's own name and GitHub email, and nobody else's commits are re-authored, re-signed, squashed or rebased.
9. Tests only where the owner asked for them (0.15.2): `backend/tests/` and the integration tests of fsh-accel (`tests/bvh.rs`), fsh-farm (`tests/wire.rs`) and fsh-commands (`tests/engine_contract.rs`). Run them when a change touches what they cover and extend them with it; any other test suite still waits for the owner to ask in words. Verification is otherwise by building and running.
10. Planning docs (DEV_PLAN, BUILD_NOTES, TEST_PLAN, REFERENCE_STUDY, root HASHOUT_LOG) live in the planning sidecar zip, not in the tree.
11. Licences: MIT, Apache-2.0, BSD, ISC, zlib only for linked code; no GPL, LGPL or AGPL linked in. Every new dependency gets a row in `NOTICE.md` in the same commit.
12. The Rust registry in fsh-commands is the one source of truth for engine commands. Never hand-write a tool list elsewhere.
13. Services bind 127.0.0.1 only, the one exception being a farm worker given a network address by its `--bind` flag; Vite keeps `server.host` false and the pinned ports 5300 and 5301.
14. No code, name, text, preset or asset from the studied reference renderer; ideas and techniques only.

## Routing table

| If the task is about | Load |
| --- | --- |
| Vectors, matrices, transforms, rays, boxes, colour spaces, ids, units, the sampler | `sub-skills/engine-core/SUB-SKILL.md` |
| Nodes, meshes, materials as data, cameras, environment, commands, undo, merge, groups, selection, the render snapshot | `sub-skills/scene-document/SUB-SKILL.md` |
| The BVH, the CPU path tracer, lights (spread, softness, IES, links), the simple and physical sky, ground, camera rays of every projection, render passes, develop (grade, effects, AgX, ACES, OpenColorIO through fsh-ocio), the denoisers (fsh-denoise, fsh-oidn), determinism | `sub-skills/cpu-tracer/SUB-SKILL.md` |
| Studio presets, pins, dome, backplate and background image as document data, the lighting and studio commands | `sub-skills/scene-document/SUB-SKILL.md`, then `sub-skills/material-library/SUB-SKILL.md` for the built-in presets |
| The render queue, output files and formats (`fsh_io::write`), name templates, the output and denoise service routes | `sub-skills/io-formats/SUB-SKILL.md`, then `sub-skills/engine-service/SUB-SKILL.md` |
| The GPU path tracer: WGSL modules, buffer layouts, traversal (BVH or ray queries), refusals, device choice and the CPU fallback, parity with the CPU, software Vulkan runs | `sub-skills/gpu-tracer/SUB-SKILL.md` |
| BSDF lobes, Fresnel, energy tables, layering; material types, texture slots, graphs and node kinds, the program and its opcodes, procedurals, texture filtering, preview maps | `sub-skills/materials/SUB-SKILL.md` |
| glTF/GLB, OBJ, STL, PLY, 3MF, FBX, import options, units, jobs, reimport, imported textures, PNG, HDR or EXR, the `.fshot` file, the journal and recovery | `sub-skills/io-formats/SUB-SKILL.md` |
| `export.model` (GLB, OBJ, STL, PLY, USD, USDZ), the export scene, fsh-bake, 3DM, IFC and USD import, MaterialX and texture sets, the native option, `export.web`, `export.spin` | `sub-skills/exchange/SUB-SKILL.md`, then `sub-skills/io-formats/SUB-SKILL.md` |
| The window's exchange module (`frontend/src/ui/exchange/`) | `sub-skills/exchange/SUB-SKILL.md`, then `sub-skills/ui-shell/SUB-SKILL.md` |
| STEP and IGES, fsh-cad, the CAD worker and its fetch, retessellation, hand-offs from FormCAD, FormSculpt, FormSurface and FormFabric | `sub-skills/cad-and-handoffs/SUB-SKILL.md` |
| Material presets in `assets/library`, the `library.*` commands, thumbnails, the library panel | `sub-skills/material-library/SUB-SKILL.md` |
| Adding or changing an engine command end to end | `sub-skills/command-registry/SUB-SKILL.md` |
| MCP endpoint, tool profiles and curated tools (`backend/app/mcptools/`), stdio bridge, consent, the headless service and its folders (`backend/app/agent/paths.py`), agent configs, skills, the dock and its tabs | `sub-skills/agent-substrate/SUB-SKILL.md` |
| The scripting channel (`backend/app/scripting/`), the Python client and `./formshot script` (`python/`, `setup/script.py`), plugins (`backend/app/plugins/`, `plugins/`, `python/formshot/plugin_host.py`), the console and Plugins window (`frontend/src/ui/console/`, `frontend/src/ui/plugins/`) | `sub-skills/agent-substrate/SUB-SKILL.md`, then `sub-skills/ui-shell/SUB-SKILL.md` for the window modules |
| Live links: the `link.*` commands (`ext/link.rs`), the Blender add-on (`integrations/blender/`), Keep in sync for hand-offs (`backend/app/handoff_watch.py`) | `sub-skills/agent-substrate/SUB-SKILL.md`, then `sub-skills/cad-and-handoffs/SUB-SKILL.md` and `sub-skills/command-registry/SUB-SKILL.md` |
| The agent guide: `help.guide` and its pages (`ext/guide.rs`, `ext/guide/*.md`), `setup/agents_guide.py`, `formshot-engine guide`, `selftest` and the render setups of `fsh-cli` | `sub-skills/command-registry/SUB-SKILL.md`, then `sub-skills/agent-substrate/SUB-SKILL.md` |
| The render farm: `native/crates/fsh-farm` (token, wire, bundles, worker, dispatcher), the `farm.*` commands (`fsh-commands/src/ext/farm.rs`, `ext/farm/`), `formshot-engine worker` and `farm` (`fsh-cli/src/worker_cli.rs`, `farm_cli.rs`), the Render Farm window (`frontend/src/ui/farm/`), `docs/FARM.md` | `sub-skills/render-farm/SUB-SKILL.md`, then `sub-skills/command-registry/SUB-SKILL.md` for a command and `sub-skills/ui-shell/SUB-SKILL.md` for the window |
| Window shell, registry, menus, palette, shortcuts, Home, workspace, settings, tokens, icons, languages | `sub-skills/ui-shell/SUB-SKILL.md` |
| Node editor (`graph.*`), UV editor (fsh-uv, `uv.*`, `mesh.replace`), label placement, Preferences and `prefs.*`, shortcuts, workspaces, presentation, menu fit | `sub-skills/editors/SUB-SKILL.md`, then `sub-skills/ui-shell/SUB-SKILL.md` |
| The live viewport: shading modes, WebGL2 raster, picking, selection outline, gizmo, navigation presets, framing, the state chip, the device menu, interaction regimes, the WebAssembly engine on WebGPU, its GPU develop, its self-check and fallback | `sub-skills/viewport/SUB-SKILL.md` |
| FastAPI routes, window key, projects library, engine bridge, render routes, sidecar entry | `sub-skills/engine-service/SUB-SKILL.md` |
| Tauri, sidecar start, splash, updater, file association, packaging | `sub-skills/desktop-shell/SUB-SKILL.md` |
| The Android app (`android/`, `backend/formshot_android.py`, `setup/build_android`), language model providers and Chat through them, the shared key store, OpenCode, Ollama and Grok Build in the dock, the own titlebar on Linux and Windows and macOS global menus, FormPortal's apps folder | `sub-skills/android-providers-menus/SUB-SKILL.md`, then `sub-skills/desktop-shell/SUB-SKILL.md` or `sub-skills/ui-shell/SUB-SKILL.md` |
| Proving a change: doctor, engine check, renders, i18n and notices checks, DOM check, version bump | `sub-skills/verification/SUB-SKILL.md` |

A cross-cutting task loads every row it touches. Adding a light type, for example, loads scene-document, then cpu-tracer, then gpu-tracer (the GPU port follows the CPU), then command-registry, then verification.

## Start-of-session reading order

1. This file.
2. Orientation: list `native/crates/`, `frontend/src/`, `backend/app/`, `src-tauri/`, `setup/`.
3. `native/Cargo.toml` for the crate list.
4. The directory of the crate or module you will touch, then the matching sub-skill.
5. The HASHOUT_LOG of that side, to learn past rationale.
6. The planning sidecar (DEV_PLAN, BUILD_NOTES) when it is available to you.

## Verification bar

A change is done only when the matching check in `sub-skills/verification/SUB-SKILL.md` ran and its output was read. Say what ran, not what should work. Anything not yet built stays marked planned.
