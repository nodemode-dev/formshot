---
name: viewport
description: "Changes formshot's live viewport: the WebGL2 raster renderer (Solid, Wireframe, Material preview, id pass, outline), picking and box selection, the gizmo, navigation presets and framing, the state chip and device menu, the viewport engine seam, the streamed engine, the WebAssembly engine on WebGPU (probe, guard, mirror, fallback), fsh-wasm, and the engine services it reads (scene.meshes, the mesh and snapshot routes, render.interaction, render.viewport). Load for any change to what the viewport draws or how it responds."
---

# Viewport

## Purpose

Own `frontend/src/ui/viewport.ts` and its helpers, `frontend/src/engine/raster/`, `frontend/src/engine/gpu/`, `frontend/src/engine/viewport-engine.ts` and `native/crates/fsh-wasm`. The viewport must respond at once, never flash, and always say plainly which engine draws and why. Hands back a change seen working in a browser.

## Preconditions

State now: raster modes, picking, outline, gizmo, presets, framing, guides, chip and device menu ran in headless Chrome against the real engine. Streamed frames are the working path for Rendered. The WebAssembly engine on WebGPU is built by `./formshot engine wasm` and chosen automatically, but its kernel has never finished compiling in software WebGPU, so the 45 s guard falls back; it has not drawn a frame on a real GPU. The engine has `render.region`, so the Render Region row is enabled; the region renders on the GPU engine only (the CPU replies `applied: false` with a `region_note`), and the drag in the window has not been run against such an engine. `render.status` and `render.frame` carry the render `job`, and `render.frame` gives no picture until the current job has one: keep the last picture. Read `docs/VIEWPORT.md` and `frontend/HASHOUT_LOG.md` § The live viewport first.

## Procedure

1. Raster data comes from `scene.meshes` and `GET /api/engine/mesh/{key}` (FSHM v1), cached by key and revision; never re-fetch a mesh whose revision did not move. Redraw only on invalidation.
2. A new viewport engine implements `ViewportEngine` and registers through a provider; it gets its own canvas and must expose `label` and `fallbackReason` so the chip can explain itself. The streamed engine must keep working when every other engine is absent.
3. The wasm package is optional at build and run time: load it only through `import.meta.glob`, so `vite build` passes without `frontend/src/engine/pkg`.
4. Camera and gizmo drags: send at most one command per animation frame, call `render.interaction` (through `setInteraction`) at start and end, and `history.barrier` at release.
5. Changing text (chip, status, labels) uses stacked labels or reserved widths; check layout shift with a throttled CPU.
6. Engine-side changes (new view commands, summary fields) go through `sub-skills/command-registry/SUB-SKILL.md`; new strings go into the `workspace` or `gpuview` namespace and every table.
7. Rationale and what ran go to `frontend/HASHOUT_LOG.md` (window) and `native/HASHOUT_LOG.md` § fsh-wasm (engine).
8. The window's develop (fsh-wasm `present.rs`, `develop.wgsl`, `effects.wgsl`, `look.rs`) must follow `fsh_render_cpu::develop` step for step: change the CPU develop first, then the WGSL, and compare codes on the same film (worst one level). It takes `Band` and `AccumPixel` from fsh-render-gpu's bindings.wgsl, so a film layout change reaches it automatically. OpenColorIO configs reach the session as text (`ocio_config`, `ocio_file`); the window does not hand them over yet.
9. The WebGPU self-check (`check.rs`, `engine/gpu/selfcheck.ts`) runs after the first pass and on unchecked scene kinds and stores its verdict per app version and adapter; a kernel change that alters pictures must still pass it on lavapipe, and `?gpuview-check=mismatch|always|reset` exercises it. Choosing a device hands the viewport to streamed frames (`ui.dispatched` from the client).

## Gate

Done when `npx tsc --noEmit` and `vite build` pass with and without the wasm package, `./formshot i18n check` is clean, and the page ran in headless Chrome against the service with the release engine: the changed interaction was exercised, screenshots looked at, no console errors, and layout shift measured under a CPU throttle. WebGPU changes also report what SwiftShader did (and that a WebGPU canvas is not composited headless, so pictures are read back).

## Hands back

The screenshots looked at, the layout-shift numbers, which engine drew, and what was not run (real GPU, Safari, Firefox, Tauri, touch).

## Owned resources

None bundled. Related: `sub-skills/ui-shell/SUB-SKILL.md`, `sub-skills/gpu-tracer/SUB-SKILL.md`, `sub-skills/engine-service/SUB-SKILL.md`, `sub-skills/verification/SUB-SKILL.md`.
