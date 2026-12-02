---
name: formshot-harness
description: "Guides work on formshot, the Form-family 3D product renderer by nodemode-ai: Rust engine workspace (fsh-*), CPU and GPU (wgpu, WGSL) path tracers, the live viewport (WebGL2 raster modes, the WebAssembly engine on WebGPU), layered materials, the .fshot project file, MCP tools, FastAPI service, Tauri desktop. Use whenever a task touches the document, commands, undo, the render snapshot, the BVH, BSDFs, sampling, tone mapping, glTF or OBJ import, the .fshot format or journal, the command registry or catalogue, the MCP endpoint or consent, the agent dock, the window shell, Home, the workspace, the service, the Tauri sidecar, doctor and notices runs, version bumps (0.x from 0.3.0), or any file under native/, frontend/src, backend/app, src-tauri or setup/. Enforces project laws (SEDO, zero DOM flicker, z-index tokens, no tests). Not for formsculpt or formsurface."
license: Apache-2.0
metadata:
  nodemode.author: nodemode-ai
  nodemode.pack-version: "0.3.0"
---

# Formshot Harness

formshot is the Form family's 3D product renderer by nodemode-ai (Apache-2.0): open a model, drag materials onto parts, light it, watch a physically based picture converge, then render stills, animations and variants. It is modeled on its siblings formsurface (shell and service), formsculpt (launcher, setup and engine bridge) and formvis (the shared dock). Current state: v0.2.0, unreleased. The shell, the document and project file, the CPU path tracer and the command line render exist; everything else is planned with the version the plan gives it, and the sub-skills mark it planned. Since then the GPU path tracer (fsh-render-gpu, held to the CPU picture), device choice with a fallback to the CPU, the live viewport (WebGL2 raster modes, picking, gizmo, interaction regimes, an optional WebAssembly engine on WebGPU with a streamed fallback) and the engine-driven crash journal have landed. GPU work has run only on software drivers (lavapipe, SwiftShader, llvmpipe), and the path tracer in the window has not drawn a frame yet. Read the code before trusting a claim here.

This pack exists so that an agent entering the repo cold edits the right layer, in the right order, under the project laws, and proves the result.

## Layout

```
formshot-harness/
  SKILL.md                      this file, the router
  references/evals.md           three evaluations and the trigger list
  sub-skills/[skill-name]/SUB-SKILL.md
    engine-core  scene-document  cpu-tracer  gpu-tracer  materials  io-formats
    command-registry  agent-substrate  ui-shell  viewport  engine-service
    desktop-shell  verification
```

Sub-skill paths resolve as `sub-skills/[skill-name]/SUB-SKILL.md` from this folder.

## Subsystem map

| Area | Location | Role |
| --- | --- | --- |
| Rust engine | `native/` (one Cargo workspace, edition 2021, all crates 0.3.0) | everything that knows about scenes, rays and pixels |
| fsh-core | `native/crates/fsh-core` | maths, Transform, Ray, Aabb, Rgb in ACEScg, typed ids and document keys, units, the deterministic sampler, warps and MIS heuristics; std only |
| fsh-scene | `native/crates/fsh-scene` | the document, the command enum and its table, undo and redo with merge and groups, change levels, selection, `flatten()` to `RenderSnapshot` |
| fsh-accel | `native/crates/fsh-accel` | two-level binned-SAH BVH, watertight triangle test, `Intersector` |
| fsh-materials | `native/crates/fsh-materials` | the layered surface BSDF (diffuse, GGX, coat, transmission, fuzz) with energy compensation tables |
| fsh-io | `native/crates/fsh-io` | glTF/GLB and OBJ readers to a raw scene, clean-up, PNG and HDR or EXR writers |
| fsh-format | `native/crates/fsh-format` | the `.fshot` stored ZIP, deterministic save, validated load, atomic write, the command journal and recovery |
| fsh-render-cpu | `native/crates/fsh-render-cpu` | the CPU path tracer (the specification engine), progressive passes, develop, the a-trous denoiser |
| fsh-render-gpu | `native/crates/fsh-render-gpu` | the GPU path tracer on wgpu 30: one WGSL megakernel, software BVH and ray-query traversal, refusals, bands, readback; held to fsh-render-cpu's picture (the planned-for-0.3.0 tracer, now built) |
| fsh-commands | `native/crates/fsh-commands` | the one catalogue (88 entries) and `dispatch(session, name, args)` over an engine session; device choice and the GPU fallback ladder, interaction regimes, render jobs and the render region, picking and framing, the crash journal |
| fsh-cli | `native/crates/fsh-cli` | `formshot-engine`: render (`--device`), info, convert, devices, bench, catalogue, dispatch (`--journal`) over stdin JSON lines |
| fsh-py, fsh-wasm | `native/crates/fsh-py`, `fsh-wasm` | PyO3 module `fsh_py` and the wasm-bindgen package (session, service mirror, `create_viewport` on WebGPU), both outside the default members |
| Frontend | `frontend/` (vanilla TypeScript, Vite, port 5300) | `src/shell/` frame, registry, menus, Home, settings, dock adapter; `src/ui/` workspace and viewport; `src/engine/` client, streamed render loop, `raster/` (WebGL2), `gpu/` (WebGPU engine), `pkg/` (built wasm, ignored); `src/dock/` shared dock |
| Backend | `backend/app/` (FastAPI, 127.0.0.1:8300) | window key and local guard, projects library, engine bridge (with the journal folder), render routes, mesh and snapshot byte routes, `/mcp`, consent, the agent bus |
| Sidecar entry | `backend/formshot_engine.py` | PyInstaller entry, frozen as `formshot-engine-backend` |
| Desktop | `src-tauri/` (Tauri 2) | splash, sidecar start, window key, main window, `.fshot` association, updater |
| Dispatcher | `./formshot`, `./build_app` and `setup/` | one script per task |

## Dependency graph

```
fsh-core  <-  fsh-scene, fsh-accel, fsh-materials
fsh-io, fsh-format  ->  fsh-core, fsh-scene
fsh-render-cpu  ->  fsh-core, fsh-scene, fsh-accel, fsh-materials (rayon)
fsh-render-gpu  ->  fsh-core, fsh-scene, fsh-accel, fsh-materials, fsh-render-cpu (wgpu, bytemuck; pollster natively)
fsh-commands  ->  every crate above (fsh-render-gpu natively only)
fsh-cli, fsh-py, fsh-wasm  ->  fsh-commands; fsh-cli also fsh-io; fsh-wasm on wasm32 also fsh-render-gpu (WebGPU)
backend/app/engine.py  ->  fsh_py (Binding) or formshot-engine dispatch --journal (Process, JSON lines)
backend/app/routers/mcp.py  ->  the engine catalogue, through consent
window (frontend/src/engine)  ->  /api/engine/* (incl. mesh/{key}, snapshot), /api/render/*, /api/projects/*
window (frontend/src/engine/gpu)  ->  frontend/src/engine/pkg/fsh_wasm.js when built (optional)
src-tauri  ->  frozen service sidecar  ->  built frontend
catalogue (from fsh-commands)  ->  MCP tools, palette entries engine.<name>, agents sync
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
7. Versions v*.*.* are bumped together at every site: `VERSION`, `frontend/package.json` and lock, `frontend/src/version.ts`, `backend/app/__init__.py`, every `native/crates/*/Cargo.toml` and `native/Cargo.lock`, `src-tauri/Cargo.toml` and `tauri.conf.json`, the README badge, CHANGELOG.
8. Conventional Commits with the version in the summary, authored as nodemode-ai, no attribution lines.
9. No tests of any kind until the owner asks in words. Verification is by building and running.
10. Planning docs (DEV_PLAN, BUILD_NOTES, TEST_PLAN, REFERENCE_STUDY, root HASHOUT_LOG) live in the planning sidecar zip, not in the tree.
11. Licences: MIT, Apache-2.0, BSD, ISC, zlib only for linked code; no GPL, LGPL or AGPL linked in. Every new dependency gets a row in `NOTICE.md` in the same commit.
12. The Rust registry in fsh-commands is the one source of truth for engine commands. Never hand-write a tool list elsewhere.
13. Services bind 127.0.0.1 only; Vite keeps `server.host` false and the pinned ports 5300 and 5301.
14. No code, name, text, preset or asset from the studied reference renderer; ideas and techniques only.

## Routing table

| If the task is about | Load |
| --- | --- |
| Vectors, matrices, transforms, rays, boxes, colour spaces, ids, units, the sampler | `sub-skills/engine-core/SUB-SKILL.md` |
| Nodes, meshes, materials as data, cameras, environment, commands, undo, merge, groups, selection, the render snapshot | `sub-skills/scene-document/SUB-SKILL.md` |
| The BVH, the CPU path tracer, lights, sky, ground, camera rays, develop, tone maps, denoise, determinism | `sub-skills/cpu-tracer/SUB-SKILL.md` |
| The GPU path tracer: WGSL modules, buffer layouts, traversal (BVH or ray queries), refusals, device choice and the CPU fallback, parity with the CPU, software Vulkan runs | `sub-skills/gpu-tracer/SUB-SKILL.md` |
| BSDF lobes, Fresnel, energy tables, layering | `sub-skills/materials/SUB-SKILL.md` |
| glTF/GLB, OBJ, PNG, HDR or EXR, the `.fshot` file, the journal and recovery | `sub-skills/io-formats/SUB-SKILL.md` |
| Adding or changing an engine command end to end | `sub-skills/command-registry/SUB-SKILL.md` |
| MCP endpoint, stdio bridge, consent, agent configs, skills, the dock and its tabs | `sub-skills/agent-substrate/SUB-SKILL.md` |
| Window shell, registry, menus, palette, shortcuts, Home, workspace, settings, tokens, icons, languages | `sub-skills/ui-shell/SUB-SKILL.md` |
| The live viewport: shading modes, WebGL2 raster, picking, selection outline, gizmo, navigation presets, framing, the state chip, the device menu, interaction regimes, the WebAssembly engine on WebGPU and its fallback | `sub-skills/viewport/SUB-SKILL.md` |
| FastAPI routes, window key, projects library, engine bridge, render routes, sidecar entry | `sub-skills/engine-service/SUB-SKILL.md` |
| Tauri, sidecar start, splash, updater, file association, packaging | `sub-skills/desktop-shell/SUB-SKILL.md` |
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
