# Changelog

Versions follow `v*.*.*` with dots. Dates are UTC. FormShot has not been released; these versions exist in the repository only.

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
