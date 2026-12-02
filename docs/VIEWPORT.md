# The live viewport

The viewport is the picture in the middle of the workspace. It shows the scene in one of four shading modes, lets you select and move parts, and keeps a path-traced picture refining while you work. This page describes how it is built today and what has and has not run. Rationale lives in [`frontend/HASHOUT_LOG.md`](../frontend/HASHOUT_LOG.md) (the window side) and [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) (the engine side); the GPU engine itself is described in [`GPU-ENGINE.md`](GPU-ENGINE.md).

## Shading modes

| Mode | Drawn by | Source |
| --- | --- | --- |
| Rendered | the path tracer: streamed frames from the engine, or the engine inside the window through WebGPU | the engine's document |
| Material | WebGL2 in the window: an analytic studio light with an environment-lighting approximation, from each part's colour, metalness and roughness | `scene.meshes` and the mesh route |
| Solid | WebGL2: a camera-relative studio matte with a contact shadow on the ground | same |
| Wireframe | WebGL2: triangle edges | same |

`view.mode {mode}` (or `view.mode.render`, `material`, `solid`, `wireframe`) switches. The raster modes read the scene from `scene.meshes`, which lists meshes and placed instances (row-major world matrices, display colours, metalness and roughness, visibility, selection) with a revision, and fetch each mesh once from `GET /api/engine/mesh/{key}` as binary (`FSHM` version 1: a 16-byte header, then float positions, float normals and 32-bit indices, little endian), falling back to `scene.mesh_data` when the route is missing. The second header word holds the version in its low 16 bits and flags in its high 16 bits: bit 16 appends uv set 0 (2 floats per vertex), bit 17 tangents (4 floats per vertex, the last a sign of 1 or -1), in that order, present only when the mesh has them; readers that ignore trailing bytes keep working.

**Material preview.** `scene.meshes` also lists `materials: [{key, revision}]` (the revision moves when the material's JSON or a texture file it names changes) and per instance `tinted` (a part colour replaces the base colour). In Material preview the window asks `material.preview_maps {key, size}` for the materials visible parts wear (size 64, 128 or 256 by viewport quality), and samples the baked base colour, roughness, metalness and tangent-space normal maps by mesh uv0, at `(u, 1 - v)` since the bake's first row is v = 1, with the mesh tangent frame or the screen-derivative frame when the mesh has no tangents. New maps replace the old ones only when all four have arrived. Constant materials and parts without uvs use the flat values. Projected and procedural materials are only as right as a bake on a 1 m square can make them, while image slots and labels show their real images, because the bake samples the engine's loaded textures. Meshes are cached by key and revision. The raster picture is drawn into a 4x multisampled target and redrawn only when something it shows changes: the camera, instances, selection, size, style or guide lines. While a raster mode shows, the path tracer is stopped. Returning to Rendered keeps the raster picture until a fresh path-traced frame arrives (at most 5 s), so an old position never flashes.

## The path tracer in the viewport

Two engines can draw the Rendered mode. Both implement one interface (`frontend/src/engine/viewport-engine.ts`), and the viewport gives each its own canvas.

**Streamed frames** (always available). The engine renders natively, on the processor or a graphics card as Preferences > Rendering or the device menu chooses, and the window polls `/api/render/status` and draws `/api/render/frame` pictures. This is what the window uses today unless a real GPU proves the other engine works.

**The engine in the window** (WebAssembly and WebGPU). `./formshot engine wasm` builds the engine as a WebAssembly package into `frontend/src/engine/pkg` (ignored by git). When the package is present and the browser has `navigator.gpu`, the window runs the same GPU driver as the native engine (`GpuRenderer`, software traversal, every feature variant), resolves and tone-maps the film on the GPU and presents it to a WebGPU canvas. Its document is a mirror of the service's: it loads the exact project bytes from `GET /api/engine/snapshot`, then polls every 600 ms and reloads only when the summary's `content_revision` moves. Camera moves skip the poll and go straight into the local session and one uniform write. Edits still go to the service, and the poll brings them back.

How the window chooses, in order:

1. The choice: `?gpuview=auto|window|streamed` in the address, then the `formshot.viewportEngine` setting, then localStorage `formshot.viewportEngine`; default auto. Streamed stops here.
2. A failure remembered in this tab (sessionStorage) keeps streamed frames, unless the choice is window.
3. `navigator.gpu`, an adapter, the package and its start-up, and the scene's GPU refusals; any "no" keeps streamed frames with the reason.
4. **The guard.** The first kernel compile and the first finished pass must complete within 45 s (`formshot.viewportEngine.guardMs`). Otherwise the window falls back to streamed frames with the sentence "The GPU path tracer did not start within 45 s; the window shows streamed frames", remembers it for the tab and frees the late viewport.
5. At run time, a lost device or a GPU error hands over to streamed frames in place.

The state chip's tooltip always names the reason the window is not drawing itself.

**Textures in the window.** The window's session compiles the same material programs as the engine and needs the pixels of every texture they sample. Images embedded in the project come out of the snapshot it already loads; images outside it come from `GET /api/engine/texture?path=` (window key; it answers only paths the current document's materials sample, 404 for anything else, 413 above 512 MiB, and revalidates with an ETag of size and modification time, so an unchanged file is fetched once). A module worker running the same WebAssembly module decodes them with the engine's decoder (PNG, JPEG, HDR, EXR, mips built there) and hands the decoded images back; the window keeps no texel copy in JavaScript, and images the document stops using are released. Textures load before the viewport takes its first scene and after each document change (outside files are checked every 5 s), and the viewport keeps refining the old picture until they are ready, then restarts once. A texture that cannot be used samples its material's fallback and the device menu says which and why. An environment image embedded in the project is decoded the same way and handed to the window's tracer; an environment still referenced by an outside path shows the studio there. This has run with a stand-in viewport only: no textured picture has been drawn by the WebGPU viewport, for the reason below.

**Edits from outside the window.** Commands an agent sends through `/api/agent` or MCP are relayed by the service as `scene.changed`, `selection.changed`, `history.changed` or `document.changed` events on `/api/events`, so the window refreshes at once; a command that changes the document but answers `change: none` (an undo of an edit to an unused material, for example) still refreshes the summary.

**What has run.** In headless Chromium with SwiftShader (software WebGPU), the earlier placeholder kernel drew, orbited at half size, picked up a service edit through the poll and handed over to streamed frames when its device was destroyed. The real path-tracing kernel has never finished compiling there: SwiftShader's compiler grows past 4 GB and is killed, so the guard fires and streamed frames draw. No browser with a real graphics card was available, so the path tracer in the window has not drawn a frame anywhere yet.

## Interaction regimes

The engine knows when the camera moves: the window sends `render.interaction {active: true}` before the first `camera.set` of a drag and `{active: false}` at release, and `render.status` reports the regime.

| Regime | What the engine does |
| --- | --- |
| moving | 1 sample per pass at a reduced resolution: the scale that fits the frame budget, never below 480 pixels on the long side, with 20% hysteresis |
| refining | 150 ms after the last move: climbs a ladder of 0.25, 0.5 and full resolution (skipping rungs that are below the moving scale or when a full pass already fits), then accumulates samples |
| settled | the sample target is reached, or adaptive sampling has retired every pixel |

The frame budget comes from Viewport quality: smooth 16 ms, balanced 33 ms, sharp 66 ms (`render.viewport {quality, budget_ms, adaptive}`). Adaptive sampling stops taking samples in clean pixels so noisy ones get them. The window's own WebGPU engine works at half size and 1 sample per pass while moving. The processor cannot finish a 1-sample pass between camera updates (about every 65 ms on two cores), so with the CPU the streamed picture holds still while orbiting and resumes at release.

## Invalidation levels

Every engine command reports the change it actually caused, and the renderers act on that level, never on the command's name.

| Level | Path tracer | Raster modes |
| --- | --- | --- |
| none | nothing restarts (a new sample target is picked up) | redraw only if the listing revision moved |
| display | re-develop only (exposure, tone map): samples kept | no change |
| region | material edits on the CPU engine clear the screen rectangle of the parts that use the material, padded by 6 pixels, and keep every other pixel's samples; the reply carries `region {rect, cleared, total}`. The GPU engine does the same through `update_region`, also when the edit adds a material (`library.apply`, assigning a new material) | the listing revision moves and colours are redrawn |
| full | restart accumulation; uploads are partial (a camera move writes 76 bytes on the GPU, a transform rewrites the top-level tree and instances, a material its records) | refetch only meshes whose revision changed |

A camera move restarts the picture through the camera path, not a full rebuild. Content changes move `content_revision` in `scene.summary`; camera changes do not, which lets the window's engine ignore them in its poll. Every reply of `formshot-engine dispatch` also carries `meta: {revision, content_revision}`.

Each full restart (a new renderer, a full-film reset from an edit or a camera move, a new preview size) starts a new render job. `render.status` and `render.frame` carry its number as `job`, and `render.frame` answers no picture until the current job has one, so the window keeps its last picture rather than showing the previous camera's film; while orbiting on the CPU this is the usual case.

**Render region.** `render.region {x, y, width, height}` (fractions of the image) or `{clear: true}` limits passes to a rectangle on the GPU engine; the pixels outside keep their samples, the whole picture is still developed, and `render.status` reports `region` and counts samples and convergence inside it. The region stays across device and preview-size changes. The CPU engine answers `applied: false` with a `region_note` and renders the whole image.

## Selection, the gizmo and navigation

- **Picking.** A click runs `view.pick` (the active camera's ray through the engine's BVH; hidden parts are not hit, locked parts are reported as locked) and falls back to the raster id buffer. Shift adds, Ctrl toggles, Ctrl+Shift removes, Alt or a double click selects the whole group. Box selection reads the id buffer and selects visible parts only.
- **Selection outline.** Drawn from the id buffer in every mode, over the path-traced picture too.
- **Gizmo.** Universal (Q), move (W), rotate (E) and scale (R), in world or local space. A drag previews locally and sends `scene.set_transform` at most once per frame; several nodes move as one undo step; Ctrl snaps to a decade grid, 15 degrees and 0.1 scale. A press that does not move sends nothing.
- **Outlines.** Lights are drawn from their engine shape and size (spot cone and blend ring, disc, point, sun, rectangle) and cameras from their field of view and aspect.
- **Navigation presets.** The FormShot preset orbits with the left button, pans with the middle or right, dollies with Alt and a right or middle drag, zooms with the wheel, changes focal length with Alt and the wheel, and dollies toward the cursor with Ctrl and the wheel or a pinch; trackpad scroll orbits and Shift+scroll pans; touch orbits with one finger and pans and pinches with two. In this preset box selection is Shift or Ctrl with a left drag; other presets leave a plain left drag for box selection.
- **Framing.** F frames the selection (or everything), Shift+F everything, Home resets the camera, Alt+Mod+1 to 6 look from the front, back, left, right, top and bottom. `view.frame` keeps the view direction and fills 80% of the frame; it never merges into a camera drag's undo step. Guides: rule of thirds (O), centre and safe areas.

## The chip, the device menu and the status bar

The state chip names the regime (Moving at a percentage of the resolution, Refining with samples and the converged share, Settled), the device, the backend and the engine drawing ("Streamed frames" or "WebGPU in the window"); it reads the active engine at every paint, so after a fallback it names the streamed engine. The island's device menu lists `render.devices` (unavailable devices disabled with their reason), Viewport quality, Adaptive sampling, a Render Region row (enabled when the engine lists `render.region`: choose it, then drag a rectangle in the viewport; choose it again to render the whole frame) and a link to Preferences > Rendering. Its choices apply to the session; the saved choice lives on the Preferences page and is re-applied by the service whenever an engine session starts. Text that changes is laid out with all its possible labels stacked in one cell, so the chip and the status bar never change width.

## Known limits

- The path tracer in the window has not drawn a frame: software WebGPU runs out of memory compiling the kernel, and no real GPU browser has been tried. Streamed frames are the working path.
- Region render works on the GPU engine only. On the processor `render.region` replies `applied: false` with the `region_note` "render regions are not supported on this device yet (cpu)" and the whole image renders; the window does not show that note yet. The region drag in the window has not been run against an engine that has the command.
- Edits made by `formshot cli dispatch` run in a separate engine process and never reach the window; edits through the service's agent route and MCP are relayed as events.
- An HDRI environment referenced by an outside path cannot reach the window's engine; one set with `environment.set` is embedded in the project and does.
- Not run: Tauri, Safari and Firefox WebGPU, trackpad, touch and Safari gestures (code paths only), WebGL context loss.
