# Changelog

Versions follow `v*.*.*` with dots. Dates are UTC. FormShot has not been released; these versions exist in the repository only.

## 0.5.0 · 2026-12-02

Models come in more ways: 3MF, FBX, STEP and IGES, in the background with a sheet that shows what a file holds, and from the other Form apps.

### Added

- 3MF and FBX import (FBX in the desktop engine), alongside glTF, GLB, OBJ, STL and PLY. Polygons are ear-clipped, groups in OBJ files become nodes, STL facet colours become vertex colours, and tangents are made for meshes with texture coordinates.
- Repeated parts are found also when they are rotated or mirrored copies, and share one mesh.
- `file.import` takes `units`, `up_axis`, `stand_on_floor`, `center`, `frame`, `merge` and `cad_quality`; older calls keep working. A guessed unit now comes with a confidence.
- `import.probe` tells what a file holds without changing the document.
- `import.start`, `import.status` and `import.cancel` run an import in the background with its stage and progress; a cancelled import leaves the document exactly as it was, a finished one is one undo step, and a job started before another document was opened reports stale and changes nothing.
- `file.reimport` reads changed files again: parts keep their material, position and identity, new parts arrive and missing ones are hidden.
- Imported parts remember their file and where they sat in it (`source.path`, `source.node`).
- STEP and IGES through FormCAD's kernel worker: assemblies, colours (also STEP face colours and IGES solid colours read from the file) and shared parts at draft, medium, high, ultra or a custom quality. The source file is kept inside the project and the crash journal.
- `./formshot cad fetch` and Preferences > CAD Import download the CAD worker and check every file against a pinned record; `cad.status` says whether it is installed and what it can report.
- `scene.retessellate` rebuilds CAD parts at another quality, and the new `scene.set_part_mesh` swaps a part's mesh, so parts keep their ids, materials and selection. Scene > Retessellate opens a dialog for it.
- Hand-offs from the Form apps: what FormSculpt and FormFabric send through their GoF folder, FormSurface's painted maps and FormCAD's models are picked up while the window is open and offered for the person's answer first (decline, open once, always allow that app). `handoff.inspect` and `handoff.open` serve the window and agents.
- The import sheet (Mod+I, drops on the viewport and on Home): the file's size, counts and unit, the options, progress and Cancel, Import All for several files, File > Reimport and Recent Imports. Browser uploads go to `POST /api/imports` and are removed after a day without changes.
- Files given to the desktop app open: a project opens, models (now also 3MF, FBX, STEP and IGES) go to the import sheet.
- The command line takes import options on `render`, `convert` and `info`, and gains `probe` and `reimport`.
- The import sheet, the hand-off prompts and settings, and the CAD settings and dialog are translated into the 23 interface languages.

### Checked

- 94 files (3MF Consortium samples, Khronos glTF samples, the ufbx test files and our own) imported, and over 40,000 damaged copies gave errors, never a crash.
- Ten models with two option sets each imported, saved, reopened and saved again with identical documents.
- A 1.8 million triangle OBJ was cancelled at 23 % with the document unchanged.
- STEP and IGES ran with the real worker on Linux x86_64: a gearbox at four qualities, retessellation from draft to ultra with every part id kept, re-import of a changed file, cancel and timeout with no worker left running, and recovery after a crash with the source file deleted. The worker itself reports no progress within a file, no per-face colours and no assembly transforms.
- Hand-offs ran with real exports from FormSculpt, FormFabric and FormCAD and with FormSurface folders written by hand, through the engine and the window's prompt in headless Chrome.
- Not run: macOS and Windows, the Tauri desktop build (the open panel, native drops and launch opens ran against a stub only), and a live FormSurface export.

## 0.4.0 · 2026-12-02

The viewport is live: you can see the scene in four modes, pick and move parts in it, and keep a path-traced picture refining while you work.

### Added

- The viewport has four shading modes: Rendered, Material preview, Solid and Wireframe. The last three are drawn in the window itself, so they answer at once, with a soft contact shadow under the model.
- Click a part in the viewport to select it; Shift adds, Ctrl toggles, Ctrl+Shift removes, and Alt or a double click selects the whole group. Shift or Ctrl with a drag selects every visible part inside a box.
- Selected parts are outlined in every mode, over the path-traced picture too.
- A gizmo moves, rotates and scales the selection (Q, W, E and R), in world or local axes. Hold Ctrl to snap to the grid, to 15 degrees or to steps of 0.1. A drag is one undo step, even with several parts selected.
- Lights and cameras are drawn as outlines in the viewport, from their real shape, size and field of view.
- Navigation presets for mouse, trackpad and touch: orbit, pan, dolly, zoom, focal length on Alt and the wheel, and dolly toward the cursor.
- F frames the selection, Shift+F frames everything, Home resets the camera, Alt+Mod+1 to 6 look from the front, back, left, right, top and bottom, and O shows the rule-of-thirds guide (centre and safe-area guides too).
- While you move the camera the path tracer renders fast, lower-resolution passes, then climbs back to full resolution and keeps refining once you stop.
- The viewport chip says whether the picture is moving, refining or settled, how far it has converged, which device is drawing it, and, when the window is not drawing the path tracer itself, why.
- The viewport's island menu chooses the render device, the viewport quality (smooth, balanced or sharp) and adaptive sampling for the session, with a link to Preferences > Rendering for the saved choice.
- Region render on the graphics card: `render.region` (and Render Region in the viewport's menu, then a dragged rectangle) limits the GPU path tracer's passes and its sample counts to part of the image, while the rest keeps its samples. On the processor the engine answers that regions are not supported on that device yet and renders the whole picture.
- `render.status` and `render.frame` carry a job number that moves whenever the picture restarts from nothing, and `render.frame` gives no picture until the new job has one, so the viewport never shows the previous camera's picture as the new one.
- Every reply of `formshot-engine dispatch` carries the document's revision and content revision (`meta`), and the service forwards them on `/api/engine/dispatch` as the `X-Formshot-Meta` header.
- Switching adaptive sampling on the graphics card no longer recompiles the path-tracing kernel, so the first switch no longer stalls the picture for several seconds.
- The path tracer can run inside the window through WebAssembly and WebGPU, built with `./formshot engine wasm`. If it does not start within 45 seconds, or its graphics device is lost, the window switches to the engine's streamed frames and says why, and remembers the reason for that tab.
- The window's engine loads an exact copy of the open project from the service and follows its changes.
- After a crash, `file.recover_list` lists the sessions the engine kept a journal for, and `file.recover` brings one back with its undo history, from the palette, MCP or the command line.
- Agents and the command line can pick a part under a point (`view.pick`), frame parts (`view.frame`), read the scene's size (`view.bounds`) and list its meshes (`scene.meshes`); the engine catalogue now has 88 commands.

### Checked

- The viewport ran in headless Chrome against the real engine: all four modes, picking, box selection, outlines, gizmo moves, rotations with snapping and undo, light and camera outlines, framing and views, and the chip through moving, refining and settled. Under a fourfold CPU slowdown the layout shift fell to 0.00015, all of it from the top bar's Render button.
- A killed engine was recovered with `file.recover_list` and `file.recover`, with its document and three undo steps, directly and through the service.
- Region render ran through the engine on software Vulkan (lavapipe): the region converged on its own and the whole picture resumed after it was cleared; inside the region the pixels matched a full-image render exactly. On the processor the engine replied that regions are not supported there. The Render Region drag in the window has not been run against an engine that has the command.
- Job numbers ran on the processor and on software Vulkan: after a restart, status and frame reported the new job with no samples and no picture until its first pass. Revisions were read from the engine and through the service.
- The path tracer in the window has not drawn a frame anywhere yet. The software WebGPU available for testing (SwiftShader in headless Chromium) runs out of memory compiling the path-tracing kernel, so the start-up guard fell back to streamed frames, as designed. No browser with a real graphics card was tried, so streamed frames are what runs, unless a real GPU proves otherwise.
- Not run: the Tauri desktop build, Safari and Firefox, and trackpad, touch and Safari gestures, whose code paths were written but not exercised.

## 0.3.0 · 2026-12-02

FormShot can render on the graphics card, and the picture matches the one the processor makes.

### Added

- A path tracer that runs on the graphics card through Vulkan, Metal, Direct3D 12 and OpenGL, tracing rays with FormShot's own BVH traversal.
- On graphics cards that offer hardware ray queries, the GPU path tracer uses them to trace rays.
- The GPU path tracer renders everything the CPU engine renders (lights, sun, sky, studio sweep, environment images, materials, shadow catcher, depth of field and filters) and gives the same picture.
- Preferences > Rendering lists the processor and the graphics cards, and lets you choose which one renders; a device that cannot render shows why.
- `./formshot cli render` takes `--device cpu`, `gpu` or `gpu:<n>` and prints which device drew the picture.
- `./formshot cli devices` lists the render devices, with whether each can render and whether it offers ray queries.
- `./formshot cli bench` measures how many samples per second each device renders.
- When the graphics card cannot render a scene, or fails while rendering, the render moves to the processor and shows a note saying why.
- Adaptive sampling: pixels that are already clean stop taking samples so the noisy ones get them, with a switch in Preferences > Rendering.
- While you move the camera the viewport renders at a reduced resolution and returns to full size when you stop; Viewport quality (smooth, balanced or sharp) in Preferences > Rendering sets how far it goes down.
- Changing a material restarts only the part of the picture around the parts that use it; the rest keeps its samples.
- Surfaces that give off light are sampled as lights, so glowing panels and bulbs light a scene with much less noise.
- A surface that gives off light now casts shadows on the shadow-catcher floor.

### Checked

- GPU rendering was run only on software Vulkan and software OpenGL, with no physical graphics card. On four test scenes it matched the CPU picture within 0.00004 mean absolute difference with FormShot's own traversal, and within 0.00006 with hardware ray queries on software Vulkan.
- Metal and Direct3D 12 were not run, and hardware ray queries have not run on a real graphics card.

## 0.2.0 · 2026-12-02

FormShot can hold a scene, save it as a project and render it on the processor.

### Added

- A scene made of groups, parts, lights and cutaways, where parts can share one mesh and one material.
- Every change to a scene is a named command, and every command can be undone and redone.
- Dragging a value makes one undo step, not one per movement.
- Edits that belong together, such as an import, undo as one step.
- Locked parts and groups refuse changes until you unlock them; you can still rename them.
- Hidden groups hide everything inside them, and hidden lights stop lighting the scene.
- Materials share one layered surface: base colour and metalness, specular roughness and index of refraction, coat, transmission, a soft fuzz layer for cloth and emission.
- Lights: rectangle and disc area lights, point lights, spot lights and a sun, set in lumens, candela, nits or lux, with a colour or a colour temperature.
- Cameras with focal length, f-number and focus distance, and more than one saved camera per scene.
- A procedural sky and sun, a built-in studio sweep or a uniform colour as the environment, with rotation and brightness.
- A ground that catches shadows under the model, with optional reflection.
- Exposure in stops and a choice of tone maps (Neutral, AgX, ACES, sRGB and raw).
- FormShot projects save as `.fshot` files; saving the same scene twice gives the same file.
- A journal of the commands in a session, with rotating snapshots, so work can be recovered after a crash.
- Models are read from glTF and GLB, OBJ with MTL, STL and PLY files, and cleaned up on the way in: welded, given normals, repeated parts found, units and the up axis set, and stood on the floor.
- Pictures are written as PNG (8 or 16 bit), Radiance HDR and OpenEXR, and PNG and HDR pictures can be read.
- A path tracer that runs on the processor and makes the reference picture for every later renderer.
- A denoiser of FormShot's own that cleans the picture without touching the samples behind it.
- The path tracer gives the same picture whatever the number of processor threads: the sample scene rendered byte for byte the same on 1 and 2 threads.
- `./formshot render model.glb out.png --samples 256` renders a picture from the command line, with options for size, samples, threads, seed and denoising.
- `./formshot cli` runs the engine's command line program, `formshot-engine`: `render`, `info`, `convert`, `catalogue`, `dispatch`, `version` and `help`.
- `./formshot cli catalogue` lists all 75 engine commands (39 for the document, 25 for the app, files, history and rendering, and 11 aliases), and `./formshot cli info` describes a model or a project.
- `./formshot cli convert` writes a scene as GLB or as a `.fshot` project; a model taken through GLB and `.fshot` renders the same picture from both files.
- The window shows the engine's picture as it gets cleaner, with a chip that says whether it is still rendering or has settled.
- Orbit, pan and zoom move the camera from the viewport, and Frame All fits the scene.
- The Scene page lists the scene as a tree: select, rename, hide and lock parts from it.
- The Camera, Environment and Image pages change the camera, the environment, exposure, tone map and output size.
- Agents can read and change the scene through FormShot's MCP server, with your yes in the window first.
- The interface is translated into 23 languages.

## 0.1.0 · 2026-12-02

The family shell, with no renderer yet.

### Added

- The `./formshot` launcher for macOS and Linux and `formshot.bat` for Windows: install, boot, doctor, desktop builds and the rest, with `./formshot help` listing them.
- `./formshot doctor` checks the tools, the installs and the ports 5300, 5301 and 8300, one line each.
- `./build_app` builds the installable desktop app from start to finish.
- The FormShot service on 127.0.0.1:8300; it answers only this computer, and a change needs the FormShot window or your yes in it.
- Home: recent projects with previews, four starting templates (Empty studio, Product on white, Dark studio, Turntable), and a Trash you can restore from.
- Projects live in their own folder in `~/Documents/FormShot`.
- Open a project or a model with File > Open, or by dropping it on Home.
- The workspace: a viewport in the middle, a material library on the left (empty until materials arrive), an inspector on the right and a status bar.
- Menus, a command palette (Cmd or Ctrl+K) and keyboard shortcuts you can change.
- Items that are not built yet show in the menus greyed out, with a note saying they arrive in a later version.
- Preferences with General, Interface, Workspace, Keyboard Shortcuts, Rendering, Agent Programs and About pages.
- 29 themes and nine accent colours, applied before the first frame so the window never flashes.
- The interface is in English, with 25 more language tables in place for translation.
- The agent dock (Cmd or Ctrl+J): a shell, Chat, and tabs for Claude Code, Codex, Cursor and Antigravity when they are on your computer.
- Outside agents ask first: in Preferences you choose Ask, Allowed or Blocked.
- On macOS, the menus sit in the system menu bar; Preferences can bring them back into the window.
- The desktop shell with the Form family splash and the `.fshot` file association.
- The FormShot icon.
