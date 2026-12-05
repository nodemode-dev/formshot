<p align="center">
  <img src="assets/app-icon/formshot-256.png" width="128" height="128" alt="FormShot icon: a chrome flask and a black square bottle with a chrome cap on a reflecting floor in a dark rounded square">
</p>

<h1 align="center">FormShot</h1>

<p align="center">
  <b>3D product rendering; the product renderer of the Form family.</b><br>
  Open a model, dress its parts in materials, light it and watch a physically based picture converge,<br>
  on your own computer with no account. Agents render over MCP.
</p>

<p align="center">
  <img alt="version 0.14.0" src="https://img.shields.io/badge/version-0.14.0-eef0f4?style=flat-square">
  <img alt="Rust" src="https://img.shields.io/badge/rust-1.99.1-f97316?style=flat-square&logo=rust&logoColor=white">
  <img alt="TypeScript" src="https://img.shields.io/badge/typescript-vite-3178c6?style=flat-square">
  <img alt="macOS, Windows, Linux" src="https://img.shields.io/badge/macOS%20%C2%B7%20Windows%20%C2%B7%20Linux-Tauri%202-2f7bf5?style=flat-square">
  <img alt="License: Apache-2.0" src="https://img.shields.io/badge/license-Apache--2.0-3a3a3a?style=flat-square">
  <img alt="Status: pre-release" src="https://img.shields.io/badge/status-pre--release-d69e2e?style=flat-square">
</p>

<p align="center">
  <a href="#run-it-from-source"><b>Run it from source</b></a>
</p>

<br>

<p align="center">
  Screenshots arrive with the first release.
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#everything-in-the-box">In the box</a> ·
  <a href="#built-for-agents">Agents</a> ·
  <a href="#under-the-hood">Under the hood</a> ·
  <a href="#download">Download</a> ·
  <a href="#run-it-from-source">Run from source</a>
</p>

<br>

<table>
  <tr>
    <td width="25%" valign="top">
      <h3>Our own engine</h3>
      One Rust workspace holds the document, the ray tracing, the materials and the renderer, with no third-party renderer inside.
    </td>
    <td width="25%" valign="top">
      <h3>Physically based</h3>
      A path tracer with one layered surface model, sky and lights, a shadow-catcher floor and a thin lens, working in ACEScg.
    </td>
    <td width="25%" valign="top">
      <h3>Local and private</h3>
      No account and no upload. The service binds to 127.0.0.1 and your projects stay on your machine.
    </td>
    <td width="25%" valign="top">
      <h3>Agent-ready</h3>
      The window, the command line, the MCP server, Python scripts and plugins call the same commands from one registry.
    </td>
  </tr>
</table>

<br>

## Features

FormShot is at 0.14.0 and has not been released. This is what exists in the repository today:

- **The window.** Home with recent projects, four starting templates and a Trash you can restore from; the workspace with the live viewport, a material library panel, an inspector (Scene, Camera, Environment, Image and more) and a status bar; menus, a command palette, Preferences built from one searchable table, a shortcut editor with key maps, workspaces, 29 themes and the interface in English and 23 more languages.
- **The live viewport.** Rendered, Material preview, Solid and Wireframe modes (the last three drawn in the window with WebGL2); click and box selection with a selection outline; a move, rotate and scale gizmo in world or local space with snapping; navigation presets for mouse, trackpad and touch; Frame Selection, Frame All, the six views and composition guides; light and camera outlines. While you move the camera the path tracer drops to fast low-resolution passes and climbs back to full resolution when you stop. A chip says what is drawing, on which device, and why the window is not drawing itself when it is not; the island menu picks the device, the viewport quality and adaptive sampling.
- **The document.** A scene of groups, parts, lights and cutaways over shared meshes and materials, edited only through named commands, each one undoable, with merging for drags and grouping for multi-step edits.
- **The project file.** `.fshot` projects saved as a stored ZIP, written the same way byte for byte each time. The engine keeps a command journal with rotating snapshots while you work, and `file.recover_list` and `file.recover` bring a session back after a crash (from the palette, MCP or the command line; there is no recovery dialog yet).
- **The CPU path tracer.** The reference renderer: a deterministic sampler, a two-level BVH, next-event estimation with multiple importance sampling, environment importance sampling, the layered surface model, a procedural sky and a physical (Hosek-Wilkie) sky with its sun, a studio sweep, a shadow-catcher floor, every lens of the Camera page, the develop step and its own a-trous denoiser.
- **The GPU path tracer.** The same picture as the CPU path tracer, written for Vulkan, Metal, Direct3D 12 and OpenGL, with its own BVH traversal and hardware ray queries where the device offers them. Adaptive sampling and reduced-resolution passes work on both engines. When the graphics card cannot render a scene, or fails while rendering, the processor takes over and a note says why. See [`docs/GPU-ENGINE.md`](docs/GPU-ENGINE.md).
- **The engine in the window.** `./formshot engine wasm` builds the engine as WebAssembly so the window can path-trace through WebGPU itself, with a start-up guard that falls back to streamed frames from the service and a self-check that compares a small view from the graphics card with the processor's and turns WebGPU off on a machine where they disagree. It develops the picture on the graphics card the way the processor does. See [`docs/VIEWPORT.md`](docs/VIEWPORT.md) and the limits below.
- **Import.** Readers for glTF and GLB, OBJ with MTL, STL, PLY, 3MF and FBX (FBX in the desktop engine) with a clean-up pass (weld, normals, tangents, repeated parts also when rotated or mirrored, units with a guess you can check, up axis, standing on the floor). An import sheet shows what a file holds before anything changes, imports run in the background with progress and a Cancel that leaves the document untouched, and each import is one undo step. Texture maps arrive as material texture slots and PNG, JPEG, HDR and EXR images are kept inside the project. File > Reimport reads changed files again and keeps each part's material and identity. Drop files on the viewport or on Home. See [`docs/IMPORT.md`](docs/IMPORT.md).
- **STEP and IGES.** Opened by FormCAD's kernel worker, a separate program FormShot downloads on request and checks file by file (`./formshot cad fetch`, or Preferences > CAD Import). Assemblies, colours and shared parts come in at a quality you choose, the file is kept in the project, and Scene > Re-tessellate CAD Parts rebuilds parts at another quality without losing their materials.
- **Hand-offs from the Form apps.** What FormSculpt and FormFabric send through their GoF folder, FormSurface's painted maps and FormCAD's models are picked up while the window is open and offered for your yes first (decline, open once, always allow that app).
- **Materials.** One layered surface model with 18 types (plastics, metals with ten measured colours, paints, glass, liquids, gems, rubber, fabric, ceramic, emissive, wood, stone and more), texture slots with projections and transforms, and a node graph editor with image, maths, ramp, normal map and bump nodes and ten anti-aliased procedural patterns, image labels projected onto parts and placed with a click, thin-film iridescence (soap bubbles, anodised metals) and dispersion in glass and gems. Both path tracers render all of it, with PNG, JPEG, HDR and EXR textures filtered by the pixel's footprint; an image you choose is stored inside the project, and editing a material refreshes only the parts that wear it on either tracer. The Material page in the inspector edits them. See [`docs/MATERIALS.md`](docs/MATERIALS.md).
- **The material library.** 249 presets in twelve categories made from measured optical data and published tables, each citing its sources; search, favourites, recent and your own saved presets; thumbnails rendered by FormShot's own path tracer; apply by double-click or by dragging onto a part, to a part, its group or every part with the same material, as one undo step. See [`docs/LIBRARY.md`](docs/LIBRARY.md).
- **The node editor.** A window for a material's graph: a node browser whose search reaches the operations inside nodes, wires that dim what cannot connect and offer only the nodes that fit when dropped on empty canvas, nodes inserted onto a wire, six node setups and your own, Tidy, and a live preview of the material on a ball under the studio or the scene's light, rendered on its own worker so the viewport never waits. Every finished gesture is one undo step. See [`docs/GRAPH-EDITOR.md`](docs/GRAPH-EDITOR.md).
- **The UV editor.** Unwrap, relax, pack and arrange a mesh's UV sets with FormShot's own UV engine (`fsh-uv`), see seams, stretch and texel density in millimetres, move, scale and turn charts, mark seams, and export the layout as SVG or PNG. The layout is written back through one undoable command, `mesh.replace`. See [`docs/UV-EDITOR.md`](docs/UV-EDITOR.md).
- **Label placement.** Labels are placed by dragging their footprint over the part in the viewport (slide, scale, rotate, snap), and an image dropped on a part prints there as a label. See [`docs/LABELS.md`](docs/LABELS.md).
- **Preferences, shortcuts and workspaces.** Every preference is one row of one table with a help text, a default and a reset, a search, and an export and import file; the shortcut editor rebinds any command with a prompt on conflicts, ships three key maps and exports yours as a file; five workspaces and your own, Full View, and a draggable order of inspector sections. See [`docs/PREFERENCES.md`](docs/PREFERENCES.md), [`docs/SHORTCUTS.md`](docs/SHORTCUTS.md) and [`docs/WORKSPACES.md`](docs/WORKSPACES.md).
- **Lighting.** Point, sphere, spot, rect, disc and sun lights with spread, edge softness, IES profiles and light and shadow linking; an environment with pins, a finite dome, a backplate and a background image; the procedural and physical skies; seven studio presets of FormShot's own and your saved ones, applied around the product at its size in one undo step. The Lighting and Environment pages edit them. See [`docs/LIGHTING.md`](docs/LIGHTING.md).
- **Cameras.** Saved cameras; perspective, shifted perspective, orthographic, fisheye up to 360 degrees and equirectangular and cylindrical panoramas; depth of field with bladed apertures and an anamorphic squeeze; Pick focus with a click in the viewport. The Camera page edits them.
- **The picture.** The develop step grades (exposure, white balance, highlights, shadows, whites, blacks, contrast, saturation), adds chromatic aberration, vignetting, bloom and sharpening, and shows the result through PBR Neutral, AgX, ACES 1.3, sRGB, raw or an OpenColorIO config's display, view and looks, read by FormShot's own OpenColorIO reader. Changing any of it keeps every sample. The Image page edits it. See [`docs/IMAGE.md`](docs/IMAGE.md).
- **Pictures.** PNG and Radiance HDR read and written, OpenEXR read (scanline, uncompressed or RLE, ZIP, PIZ and PXR24), JPEG read; final pictures written by FormShot's own writers as PNG (8 and 16 bit), JPEG, TIFF (8, 16 and 32-bit float), multi-layer OpenEXR (half or float; ZIP, ZIPS or PIZ) and layered PSD (8 or 16 bit).
- **Render passes and the queue.** 23 passes on both path tracers: nine light passes that add up to the beauty, depth, normal, position, albedo, roughness, uv, object and material ids, alpha, sample count, shadow, ambient occlusion, the catcher's shadow and reflection, and Cryptomatte object and material mattes. The Final Render window puts the output size first, then samples, camera, passes, format, file name template, folder and denoiser; the render queue renders jobs one after another in the background while the viewport keeps working, and writes each through a part file so a cancelled job leaves nothing half-written. See [`docs/OUTPUT.md`](docs/OUTPUT.md).
- **Denoising.** FormShot's own edge-aware denoiser (Fast, Balanced and High, guided by the film's albedo, normal, depth and variance) on the processor and, for the viewport, on the graphics card; Intel Open Image Denoise downloaded on request, checked against its pinned SHA-256 and loaded at run time, with the own denoiser standing in and saying why when it is missing. See [`docs/DENOISE.md`](docs/DENOISE.md).
- **Shots.** Named views kept in the project: each keeps the camera, the image style, the environment and ground, the render settings, the lights, what is shown and the chosen variants, with flags for what applying it restores. Apply one in one undo step, see which no longer match the document, and render all of them through the queue with the shot's name in the file name. The Shots page edits them. See [`docs/SHOTS.md`](docs/SHOTS.md).
- **Material variants and model sets.** Variant sets capture the materials of chosen parts (black, white, walnut), and model sets show one group of parts and hide the others (with stand, without); choosing either is one undo step, and each shot remembers its choices.
- **The configurator.** Options with choices (colour, trim, accessories) whose actions put materials on parts, show or hide parts, choose variants and model sets or apply a shot, with requires and excludes rules between options. It lists every valid configuration, moves other options to the nearest valid one when a choice breaks a rule, checks itself for impossible choices, and renders every configuration from one command, `config.render_all`, with `{config}` and `{variant}` in the file names. See [`docs/CONFIGURATOR.md`](docs/CONFIGURATOR.md).
- **Material templates.** Saved rules that dress imported parts by material name, part name or file path, applied after an import or during it, previewed before they change anything, and captured from a dressed document; two of FormShot's own match engineering material names and colour words. See [`docs/TEMPLATES.md`](docs/TEMPLATES.md).
- **Measurements.** Distances (direct or along an axis), size boxes in world or local axes and angles, pinned to parts so they follow them, listed in the document's display unit, drawn over the viewport with vertex snapping and, when asked, into final renders. See [`docs/MEASURE.md`](docs/MEASURE.md).
- **Animation.** A timeline with keys on part placement, camera position, target, lens and focus, material parameters and light power, colour and temperature, with step, linear, smooth and ease interpolation; turntables, camera orbits and camera paths as rigs; the timeline panel with key lanes, curves, scrubbing and playback in the viewport. See [`docs/ANIMATION.md`](docs/ANIMATION.md).
- **Motion blur.** Parts and the camera move while the shutter is open, set as a fraction of a frame or a shutter angle and centred on, opening at or closing at the frame; both path tracers render it.
- **Light transport.** Liquids, glass and gems absorb light by their depth, parts nest by medium priority (a drink in a glass), volumes scatter (smoke, fog) and subsurface parts glow from within by a random walk (wax, marble, milk); spectral rendering follows wavelengths for dispersion in prisms and gems; photon caustics focus light through glass and off metal onto surfaces; cutaways open parts with caps in the part's material or a flat colour; rounded edges give sharp CAD corners a small radius at render time; fibres grow on velvet, felt, carpet and fur. `transport.features` says which engine renders each: the GPU renders media, spectral, cutaways and rounded edges, and hands caustics and fibres to the CPU with a note. See [`docs/TRANSPORT.md`](docs/TRANSPORT.md) and [`docs/MATERIALS.md`](docs/MATERIALS.md).
- **Frame sequences and movies.** Render Animation renders every frame (or a range and a step) through the render queue as PNG, JPEG, TIFF, OpenEXR or PSD and encodes MP4, WebM, MOV (ProRes) or GIF with ffmpeg, run as a separate program: one the person set, the Form family's shared download (fetched on request and checked against pinned SHA-256 values) or the one on the PATH. Each frame is its own queue job, and the queue shows the sequence as one row. See [`docs/VIDEO.md`](docs/VIDEO.md).
- **Presentation mode.** F5 shows the path-traced picture alone on black, with a slim strip to step through the shots and switch the configurator's options for a client; Esc leaves, and the document is exactly as it was. See [`docs/PRESENTATION.md`](docs/PRESENTATION.md).
- **Model export.** `export.model` writes the document as GLB (with the material extensions, texture transforms, variants, cameras and lights in physical units), OBJ with its MTL, STL, PLY, usda, usdc and USDZ for AR, through one export scene every writer reads. Materials a format cannot carry as maps (graphs, labels, projections, slot settings) are baked into pictures by FormShot's own baker when you ask, and a GLB can carry each material's and light's exact values so FormShot reopens it unchanged (fourteen test scenes came back within 0.002 of the original pictures; the seven of an independent check within 0.000003). Every approximation is a warning in the reply. See [`docs/EXPORT.md`](docs/EXPORT.md) and [`docs/BAKE.md`](docs/BAKE.md).
- **The web configurator.** `export.web` turns the configurator into a static folder a customer opens from disk or any web host: FormShot's own small 3D viewer, a path-traced picture for every valid configuration, or both, with the rules kept. See [`docs/WEB-CONFIGURATOR.md`](docs/WEB-CONFIGURATOR.md).
- **The spin viewer.** `export.spin` renders views around the product through the render queue and writes a folder with a sprite sheet and a page that turns the product as the viewer drags. See [`docs/SPIN-VIEWER.md`](docs/SPIN-VIEWER.md).
- **USD, Rhino 3DM and IFC.** Readers of FormShot's own for USD (usda, usdc and USDZ packages), Rhino 3DM files and IFC building models, through the same clean-up and import sheet as every other model. See [`docs/USD.md`](docs/USD.md), [`docs/USDZ.md`](docs/USDZ.md), [`docs/RHINO.md`](docs/RHINO.md) and [`docs/IFC.md`](docs/IFC.md).
- **Material import.** MaterialX documents and PBR texture sets (folders or ZIP archives of maps) become ordinary materials with their images kept in the project, in one undo step. See [`docs/MATERIAL-IMPORT.md`](docs/MATERIAL-IMPORT.md).
- **The command line.** `./formshot render model.glb out.png --samples 256` renders a picture without the window. `./formshot cli render model.glb out.mp4 --turntable 36` renders a turntable movie, and `--frames A-B` renders part of a project's animation. `./formshot cli` runs the engine's own program, `formshot-engine`, with `render`, `info`, `convert` (with import options), `probe`, `reimport`, `devices`, `bench`, `selftest`, `guide`, `catalogue`, `dispatch`, `version` and `help`. Run so far: the sample scene renders byte-identical on 1 and 2 threads, a GLB and `.fshot` round trip renders the same picture from both files, and `bench` renders it on the processor, software Vulkan and software OpenGL within 0.00001 mean difference of each other.
- **Render setups and the self-test.** `render` takes a studio preset, a shot, a configuration and a saved camera by name (`--studio`, `--shot`, `--config`, `--camera`), every shot or configuration in one run (`--all-shots`, `--all-configs`), a file name template (`--name "{config} - {shot}"`) and `--skip-existing`, so a stopped batch is finished by running it again. `formshot-engine selftest` renders a built-in 256 by 160 scene on every device `devices` lists and prints each device's difference from the CPU picture and its time as a short Markdown report. See [`docs/CLI.md`](docs/CLI.md).
- **The headless service and MCP profiles.** `./formshot serve --headless` runs the service with no window, and `./formshot mcp` starts one when none answers, so an MCP client with no window open can open a model, dress it, light it and render it. With no window to ask, the setting `agents.headless` (allow or refuse) decides, and files are read and written only in the projects folder, `~/.formshot/agent-output`, the temporary folder and the folders in `FORMSHOT_AGENT_PATHS`. Outside agents get one of three tool profiles, `standard` by default (curated `formshot_*` tools plus every read-only command), `full` or `restricted`. See [`docs/HEADLESS.md`](docs/HEADLESS.md) and [`docs/MCP.md`](docs/MCP.md).
- **The agent guide.** The engine carries a guide for agents in twelve short pages with examples that run (`help.guide`, `formshot_guide`, `formshot-engine guide`): the rules first, then opening and framing, dressing parts, studio and lights, camera, rendering, shots, export, scripting and plugins. `./formshot agents sync` copies the pages into the rendering skill and `./formshot agents check` checks that every example names a command and arguments the catalogue allows.
- **The scripting channel and Python.** The service listens on a free port of 127.0.0.1 and writes a discovery file with a token in `~/.formshot/scripting.json`; a program that reads it runs any catalogue command, runs a batch as one undo step and subscribes to document events. `./formshot script my_script.py` runs a Python script with FormShot's standard-library client, which makes every command a method (`fs.material.apply(...)`), and `python/examples/` holds three scripts. See [`docs/SCRIPTING.md`](docs/SCRIPTING.md) and [`docs/PYTHON.md`](docs/PYTHON.md).
- **The console.** View > Console (Ctrl or Cmd+backquote) opens a console over the bottom of the viewport: type `material.apply key=3 part=12` or a raw JSON line, with history and completion, and see the commands scripts, plugins, links and MCP agents send, each source in its own colour. Preferences has a page, Agents and Scripting, for the three agent settings.
- **Plugins.** A plugin is a folder with a manifest that adds a material pack, commands, panels or event handlers. Each plugin with code runs as its own process with the powers of a script, starts disabled and asks for your yes when you enable it. The Plugins window lists, enables, restarts, installs and removes them; five examples and a template are in `plugins/`. See [`docs/PLUGINS.md`](docs/PLUGINS.md).
- **Live links and the Blender add-on.** `link.sync` keeps the objects of another program in a group of FormShot's own, one undo step per change, while FormShot keeps what the person did to materials, names and visibility. FormShot Link, a Blender 4.2 add-on in `integrations/blender/`, sends meshes, placement, a first material and custom properties, syncs after a quarter second of quiet and mirrors Blender's camera. It has been run in headless Blender 4.2 and 4.5 against a stand-in for the channel, not in Blender's window. See [`docs/LIVE-LINK.md`](docs/LIVE-LINK.md) and [`integrations/blender/README.md`](integrations/blender/README.md).
- **Keep in sync for hand-offs.** A switch on a hand-off from FormSculpt, FormSurface (when it sends a mesh) or FormCAD reads its model file again whenever the app saves a new version, keeping part ids and materials, as one undo step, and waits while an import, a render or an open edit would conflict. See [`docs/IMPORT.md`](docs/IMPORT.md).
- **The agent dock.** A shell, Chat and tabs for Claude Code, Codex, Cursor and Antigravity, each connected to FormShot's MCP server.

Everything else in this README marked planned is on the plan with the version it is due in, and is not built yet.

### Rendering on a device

```sh
./formshot cli devices                                  # the processor and every graphics card, with what each can do
./formshot render model.glb out.png --device gpu        # cpu (default), gpu (the best card) or gpu:<n> from devices
./formshot cli bench                                    # time each device on the sample scene and compare its picture with the CPU's
```

The output names the device that drew the picture, and adds a `note:` line when the graphics card refused or failed and the processor drew instead. In the window the same choice is in Preferences > Rendering and in the viewport's island menu.

**Trying the GPU engine without a graphics card (for developers).** Mesa's software Vulkan driver, lavapipe, runs the GPU engine on the processor and even offers ray queries. Install it (`mesa-vulkan-drivers` on Debian and Ubuntu), then point the Vulkan loader at its ICD file: `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.x86_64.json ./formshot cli devices` (the file name varies by distribution and architecture). Without a Vulkan driver the engine may still find OpenGL through Mesa's llvmpipe. Software rendering is slow and says nothing about speed on real hardware; it is for checking that the GPU picture matches the CPU picture.

### Known limits

- GPU rendering has been verified only on software Vulkan (lavapipe and SwiftShader) and software OpenGL (llvmpipe), not on a physical graphics card.
- Metal and Direct3D 12 have not been run.
- Hardware ray queries have run only on a software implementation (lavapipe), never on ray-tracing hardware.
- The path tracer in the window (WebGPU) drew corrupted 8 by 4 pixel blocks on an Apple Mac in the desktop app, a fault that was not reproduced here (the software WebGPU compiler runs out of memory on the kernel). Its self-check is meant to catch this and hand the viewport to streamed frames; it has not yet met a real faulty graphics card.
- The develop step with every effect on takes about 130 ms per 1080p frame on two cores; ACES 2.0 views of OpenColorIO configs show PBR Neutral, and the engine reports them as refused.
- A queued 3840x2160 render with every pass needs about 5 GB of memory on the processor; Open Image Denoise has been fetched and run on Linux x86_64 only; the window's own WebGPU engine shows the viewport without the graphics-card denoiser.
- Region render works on the GPU engine only: on the processor `render.region` answers that regions are not supported on that device yet and the whole picture renders.
- Edits made with the command line run in their own engine process and do not show in an open window; edits by agents through the service and MCP do.
- Material preview shows texture slots, graphs and labels from small maps baked on a 1 m square, so projected and procedural materials are approximated there; the Rendered mode is exact.
- Textured materials in the window's own WebGPU path tracer have run only against a stand-in viewport; dispersion stays within the three colour channels, and shadows through glass are opaque.
- STEP and IGES through the CAD worker have run on Linux x86_64 only; the worker reports no progress inside one body.
- FBX is read by the desktop engine, not by the engine in the browser.
- The GPU engine hands caustics and fibres to the CPU, and also scenes where more than 4 transparent or subsurface parts overlap, more than 32 cutaways, a flat-colour cap on a part with a thin film, or rounded edges next to a cap; the output says why.
- Playback in the streamed viewport shows two or three pictures per second; the window's own WebGPU engine does not use the lighter playback preview.
- MP4 from the Form family's ffmpeg build is H.264 only through a hardware encoder and otherwise MPEG-4 Part 2; an ffmpeg with libx264 that the person installed gives H.264. Movies have been encoded on Linux only.
- The UV editor unwraps one very large chart slowly (about 40 s for 65000 triangles in a debug build) and packs chart bounding boxes, not their outlines; label footprints are drawn as for a pinhole camera, so on fisheye and panoramic cameras they are approximate.
- **The render farm.** `formshot-engine worker` on other machines renders the jobs of a batch (every shot, every configuration, a frame range or the current view) for the machine you work on: the project and the files it references travel once as one bundle, pictures come back through part files into one folder, and each equals the local render of the same job. One shared farm token guards the connections (sealed with X25519, HKDF and ChaCha20-Poly1305); a worker listens on 127.0.0.1 unless you pass `--bind`. The Render Farm window, the Final Render window's Render on farm section, seven `farm.*` commands and `formshot-engine farm token`, `workers` and `submit` drive it. Run so far on loopback addresses, never on two separate machines. See [`docs/FARM.md`](docs/FARM.md).
- The Tauri desktop build has been built and run only by the owner, on macOS, at 0.6.0.

## Everything in the box

<table>
  <tr>
    <td width="33%" valign="top">
      <h4>Today (0.14.0)</h4>
      Home and projects · Scene tree · CPU path tracer · GPU path tracer · Live viewport with raster modes, selection and gizmo · Region render on the GPU · Device choice and bench · Lights with spread, softness, IES and linking · Environment pins, dome, backplate and background image · Physical sky · Studio presets · Every common lens, bladed apertures and Pick focus · Grade, lens effects and display transforms · OpenColorIO configs · WebGPU self-check · 23 render passes with Cryptomatte · The Final Render window and the render queue · PNG, JPEG, TIFF, OpenEXR and PSD output · Own denoiser on CPU and GPU · Open Image Denoise on request · <code>.fshot</code> projects · Crash recovery commands · Import with background jobs and reimport · STEP and IGES through FormCAD's kernel · Hand-offs from the Form apps · Material types, texture slots, the node graph and labels, rendered on both tracers · Thin film and dispersion · Material library with 249 presets · Shots · Material variants and model sets · The configurator with rules and render-all · Material templates · Measurements · Keyed animation and the timeline · Turntables, orbits and camera paths · Motion blur on both tracers · Frame sequences and movies through ffmpeg · Nested media, volumes and subsurface · Spectral rendering · Photon caustics · Cutaways with caps · Rounded edges · Fibres · Node editor with setups and a live preview · UV editor · Label placement in the viewport · Preferences table with search and export · Shortcut editor with key maps · Workspaces · Presentation mode · Model export (GLB, OBJ, STL, PLY, USD, USDZ) with material baking · The web configurator · The spin viewer · USD, Rhino 3DM and IFC readers · MaterialX and texture set import · Command line render with setups by name and a self-test · MCP with profiles · Headless service · Agent guide · Scripting channel and Python · Console · Plugins · Live links and the Blender add-on · Keep in sync for hand-offs · Agent dock · The render farm: workers on other machines, one shared farm token, bundles of a project and its files, batches of shots, configurations or frames, the Render Farm window and <code>formshot-engine worker</code> and <code>farm</code>
    </td>
    <td width="33%" valign="top">
      <h4>Planned</h4>
      The WebGPU path tracer in the window proven on a real graphics card, and region render on the CPU engine (after 0.4.0) · Caustics and fibres on the GPU (not scheduled yet) · The release pipeline (P20)
    </td>
    <td width="33%" valign="top">
      <h4>Formats</h4>
      Native: <code>.fshot</code> · Models in: glTF/GLB, OBJ, STL, PLY, 3MF, FBX, USD (usda, usdc, usdz), Rhino 3DM, IFC, STEP, IGES · Models out: GLB, OBJ, STL, PLY, usda, usdc, USDZ · Materials in: MaterialX, PBR texture sets · Web out: the configurator and spin viewer folders · Pictures: PNG, HDR and EXR in; PNG, JPEG, TIFF, HDR, multi-layer EXR and layered PSD out; PNG, JPEG, HDR and EXR textures kept in projects · Movies out: MP4, WebM, MOV (ProRes) and GIF through ffmpeg
    </td>
  </tr>
</table>

## Built for agents

The engine's 280 commands (113 document commands, 38 engine commands, 114 import, CAD, hand-off, material, library, lighting, camera, image, output, denoise, shot, variant, configurator, template, measurement, animation, video, transport, graph, UV, export, material import, guide, live link and render farm commands, and 15 aliases) are listed in one catalogue built by `native/crates/fsh-commands`; the window, the command line and the MCP server all call them.

```sh
./formshot mcp                       # MCP server on stdio for Claude Code, Codex, Cursor and Antigravity; starts a headless service when none answers
./formshot serve --headless          # the service alone, with no window, for agents and scripts
./formshot script my_script.py       # run a Python script against the scripting channel (--service starts a headless service)
./formshot agents install --dry-run  # say what registering the MCP server would change, and change nothing
./formshot agents install            # register FormShot with Claude Code, Codex, Cursor and Antigravity
./formshot agents sync               # write the rendering skill's tool reference and guide pages, python/formshot/commands.md, the skill mirror and agents/manifest.json
./formshot agents check              # check the same files for drift, plus the skills, the MCP configs and the dock module
./formshot cli catalogue             # print the engine's command catalogue as JSON
```

`.mcp.json`, `.codex/config.toml` and `.cursor/mcp.json` are already wired in this repo, and the skills live in `.claude/skills` and `.agents/skills`. Reading tools run without asking; the first change from an outside agent needs the person's yes in the FormShot window, and with no window open it is refused. A headless service has no window to ask, so it follows the setting `agents.headless` instead (allow by default, or refuse), and keeps agents to the allowed folders; the `blocked` choice still refuses everyone. Outside agents get the `standard` MCP profile unless they ask for another with `FORMSHOT_MCP_PROFILE` or the setting `agents.mcp_profile`: the curated `formshot_*` tools and every read-only command, with other commands reached through `formshot_run`. An agent should read `formshot_guide` first. See [`AGENTS.md`](AGENTS.md), [`docs/HEADLESS.md`](docs/HEADLESS.md) and [`docs/MCP.md`](docs/MCP.md).

The agent dock (Cmd or Ctrl+J) holds a shell, Chat and tabs that run the real Claude Code, Codex, Cursor and Antigravity programs installed on your computer, each with a token of its own that ends when its tab closes. A program that is not installed shows its install line.

## Under the hood

- **Engine:** Rust crates for maths and sampling, the document and its commands, ray tracing, materials, file formats, the project file, the CPU renderer and the GPU renderer on wgpu compute shaders (`native/`); the same engine builds as WebAssembly for the window.
- **Window:** vanilla TypeScript and Vite (`frontend/`), no UI framework, icons drawn inline; the raster modes are plain WebGL2.
- **Service:** FastAPI on 127.0.0.1:8300 (`backend/`): projects, the engine bridge, MCP, the scripting channel, plugins, hand-off watching, terminals and the agent programs.
- **Desktop:** a Tauri 2 shell (`src-tauri/`) with the Form family splash and the `.fshot` file association.
- **Checks:** no test suites yet; changes are checked by building and running (`./formshot doctor`, `./formshot engine check`, `./formshot i18n check`, `./formshot notices --check`).

| Port | What listens there |
|---|---|
| 7740 | a render farm worker (`formshot-engine worker`): 127.0.0.1 unless `--bind` names another address, the one socket that may |
| 5300 | the window in development (`./formshot frontend`, Vite, loopback only) |
| 5301 | the window's production preview (`npm run preview`, loopback only) |
| 8300 | the FormShot service on 127.0.0.1 (`./formshot backend`) |

## Download

There is no download yet. FormShot is unreleased; its builds will be compiled and released from [FormCompiler](https://github.com/nodemode-dev/formcompiler) when the first release is made. The render farm landed in 0.14.0, and the release pipeline (P20) comes next. Until then, run it from source.

## Run it from source

**Requires:** Rust 1.99.1 (pinned in `rust-toolchain.toml`), Node 22.12+, Python 3.12+.

```sh
git clone git@github.com:nodemode-dev/formshot.git
cd formshot
./formshot_oc_install     # backend venv, engine toolchain and build, npm packages
./formshot doctor         # toolchain, installs and ports, one line each
./formshot                # service on 8300, window at http://localhost:5300
```

Render from the command line with `./formshot render model.glb out.png --samples 256` (also `--width`, `--height`, `--threads`, `--seed`, `--denoise` and `--device`). `./formshot engine wasm` builds the optional in-window engine; the window works without it. `./formshot desktop dev` opens the desktop window instead, after `./formshot install-desktop`. On Windows use `formshot_oc_install.bat` and `formshot.bat`. `FORMSHOT_DATA` moves the data folder and `FORMSHOT_PROJECTS` the projects folder (`~/Documents/FormShot` by default).

> [!IMPORTANT]
> **Status:** pre-release. FormShot 0.14.0 has the shell, the document and project file, the CPU and GPU path tracers, the live viewport, import, materials and the library, lighting, cameras and the picture, render passes and the queue, denoising, shots, variants and the configurator, measurements, animation and movies, advanced light transport, the graph and UV editors, label placement, preferences, shortcuts, workspaces and presentation mode, model export, the web configurator and spin viewer, USD, 3DM and IFC import, material import, the headless service, MCP profiles, the agent guide, the scripting channel with its Python client, plugins, live links with the Blender add-on, and the command line render. It has not been built or tested as a desktop app on any platform yet, and GPU rendering has run only on software drivers (see [Known limits](#known-limits)). See [`CHANGELOG.md`](CHANGELOG.md).

**Contributing:** branch from `main`, keep changes to source here, and leave packaging and releases to FormCompiler. See [`CONTRIBUTING.md`](CONTRIBUTING.md), [`.docs/BRANCHING.md`](.docs/BRANCHING.md) and [`AGENTS.md`](AGENTS.md).

## Repository

| Path | What it is |
|---|---|
| `native/` | Rust engine workspace and the command registry |
| `frontend/` | Vite app: shell, Home, workspace, engine client, agent dock |
| `backend/` · `src-tauri/` | FastAPI service · Tauri 2 desktop shell |
| `setup/` · `mcp/` | the scripts behind `./formshot` · the MCP stdio bridge |
| `python/` · `plugins/` · `integrations/` | the Python client and its examples · plugin examples and the template · the Blender add-on |

Docs: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`docs/GPU-ENGINE.md`](docs/GPU-ENGINE.md), [`docs/VIEWPORT.md`](docs/VIEWPORT.md), [`docs/IMPORT.md`](docs/IMPORT.md), [`docs/MATERIALS.md`](docs/MATERIALS.md), [`docs/LIBRARY.md`](docs/LIBRARY.md), [`docs/LIGHTING.md`](docs/LIGHTING.md), [`docs/IMAGE.md`](docs/IMAGE.md), [`docs/OUTPUT.md`](docs/OUTPUT.md), [`docs/DENOISE.md`](docs/DENOISE.md), [`docs/SHOTS.md`](docs/SHOTS.md), [`docs/CONFIGURATOR.md`](docs/CONFIGURATOR.md), [`docs/TEMPLATES.md`](docs/TEMPLATES.md), [`docs/MEASURE.md`](docs/MEASURE.md), [`docs/ANIMATION.md`](docs/ANIMATION.md), [`docs/VIDEO.md`](docs/VIDEO.md), [`docs/TRANSPORT.md`](docs/TRANSPORT.md), [`docs/GRAPH-EDITOR.md`](docs/GRAPH-EDITOR.md), [`docs/UV-EDITOR.md`](docs/UV-EDITOR.md), [`docs/LABELS.md`](docs/LABELS.md), [`docs/PREFERENCES.md`](docs/PREFERENCES.md), [`docs/SHORTCUTS.md`](docs/SHORTCUTS.md), [`docs/WORKSPACES.md`](docs/WORKSPACES.md), [`docs/PRESENTATION.md`](docs/PRESENTATION.md), [`docs/EXPORT.md`](docs/EXPORT.md), [`docs/BAKE.md`](docs/BAKE.md), [`docs/USD.md`](docs/USD.md), [`docs/USDZ.md`](docs/USDZ.md), [`docs/WEB-CONFIGURATOR.md`](docs/WEB-CONFIGURATOR.md), [`docs/SPIN-VIEWER.md`](docs/SPIN-VIEWER.md), [`docs/RHINO.md`](docs/RHINO.md), [`docs/IFC.md`](docs/IFC.md), [`docs/MATERIAL-IMPORT.md`](docs/MATERIAL-IMPORT.md), [`docs/FILE-FORMAT.md`](docs/FILE-FORMAT.md), [`docs/CLI.md`](docs/CLI.md), [`docs/HEADLESS.md`](docs/HEADLESS.md), [`docs/MCP.md`](docs/MCP.md), [`docs/SCRIPTING.md`](docs/SCRIPTING.md), [`docs/PYTHON.md`](docs/PYTHON.md), [`docs/PLUGINS.md`](docs/PLUGINS.md), [`docs/LIVE-LINK.md`](docs/LIVE-LINK.md), [`docs/FARM.md`](docs/FARM.md), [`integrations/blender/README.md`](integrations/blender/README.md), [`plugins/README.md`](plugins/README.md), [`.docs/wiki`](.docs/wiki), [`CHANGELOG.md`](CHANGELOG.md) · Agents: [`CLAUDE.md`](CLAUDE.md), [`AGENTS.md`](AGENTS.md)

<br>

---

## Maintainers

| Maintainer | Role |
|---|---|
| [@nodemode-ai](https://github.com/nodemode-ai) | Owner |
| [@gbarnai](https://github.com/gbarnai) | Co-owner |

## License

FormShot is licensed under the Apache License 2.0 ([`LICENSE`](LICENSE), SPDX `Apache-2.0`). Copyright 2026 NodeAgentc, Inc. Third-party notices: [`NOTICE.md`](NOTICE.md) (what each component is and why) and [`THIRD-PARTY-NOTICES.txt`](THIRD-PARTY-NOTICES.txt) (the licence of each package).

<sub>FormShot is an independent project. Other products are named only for compatibility and file formats; FormShot is not affiliated with or endorsed by their owners.</sub>
