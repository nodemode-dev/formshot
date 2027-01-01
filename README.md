<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/app-icon/formshot-dark-256.png">
    <img src="assets/app-icon/formshot-light-256.png" width="128" height="128" alt="FormShot icon: a chrome flask and a black square bottle with a chrome cap on a reflecting floor, on a dark tile in dark mode and a light tile in light mode">
  </picture>
</p>

<h1 align="center">FormShot</h1>

<p align="center">
  <b>3D product rendering; the product renderer of the Form family.</b><br>
  Open a model, dress its parts in materials, light it and watch a physically based picture converge,<br>
  on your own computer with no account. Agents render over MCP.
</p>

<p align="center">
  <img alt="Status: Live - v0.38.0" src="https://img.shields.io/badge/status-Live%20--%20v0.38.0-2ea043?style=flat-square">
  <img alt="version 0.38.0" src="https://img.shields.io/badge/version-0.38.0-eef0f4?style=flat-square">
  <img alt="Rust" src="https://img.shields.io/badge/rust-1.99.1-f97316?style=flat-square&logo=rust&logoColor=white">
  <img alt="TypeScript" src="https://img.shields.io/badge/typescript-vite-3178c6?style=flat-square">
  <img alt="macOS, Windows, Linux" src="https://img.shields.io/badge/macOS%20%C2%B7%20Windows%20%C2%B7%20Linux-Tauri%202-2f7bf5?style=flat-square">
  <img alt="License: Apache-2.0" src="https://img.shields.io/badge/license-Apache--2.0-3a3a3a?style=flat-square">
  <a href="https://github.com/nodemode-dev/formcompiler/releases"><img alt="Latest release: 0.37.0" src="https://img.shields.io/badge/release-0.37.0-3fb950?style=flat-square"></a>
</p>

<p align="center">
  <a href="#run-it-from-source"><b>Run FormShot from source</b></a> ·
  <a href="#rendered-in-formshot">See what it renders</a>
</p>

<p align="center">
  <img src="docs/images/formshot-hero.webp" alt="FormShot's workspace with the Racing helmet demo settled in the viewport: a white open-face helmet with an orange stripe, aviator goggles strapped round it and a brown leather chin strap, on the dark hero studio, with the material library on the left and the scene tree of the helmet's parts on the right" width="100%">
  <br>
  <sub>The Racing helmet demo opened from Home: the path-traced viewport settled on the On black shot, the material library on the left and the helmet's parts in the scene tree.</sub>
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#rendered-in-formshot">Renders</a> ·
  <a href="#everything-in-the-box">In the box</a> ·
  <a href="#built-for-agents">Agents</a> ·
  <a href="#under-the-hood">Under the hood</a> ·
  <a href="#download">Download</a> ·
  <a href="#run-it-from-source">Run from source</a>
</p>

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

## Features

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/images/formshot-materials.webp" alt="The Headphones demo with the right cup's shell selected and outlined in orange, and the Material page listing the materials the parts wear, with the soft-touch black coating of the selected part highlighted" width="100%">
      <br><sub>The Headphones demo with a cup shell selected and the Material page open.</sub>
      <h3>Measured materials</h3>
      325 library presets made from measured optical data, skin and eyes among them, applied by double-click or drag to a part, its group or every part with the same material, over one layered surface model with texture slots, a node graph, labels, thin film and dispersion.
    </td>
    <td width="50%" valign="top">
      <img src="docs/images/formshot-lighting.webp" alt="The Chess set demo on the dark hero studio with the Lighting page open, listing the key softbox, two rim strips and a top kicker, and the key softbox's size, power, temperature and ray switches" width="100%">
      <br><sub>The Chess set demo under the Dark hero studio, its four lights on the Lighting page.</sub>
      <h3>Studios and lights</h3>
      Seven studio presets fitted to the product's size in one step, rect, disc, sphere, spot and sun lights with spread, softness, IES profiles and linking, skies, a backplate and a shadow-catcher floor.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/images/formshot-shots.webp" alt="The Running shoe demo with the Shots page open: the On white and On black shots, and the Colourway variant set with Midnight, Beach and Street" width="100%">
      <br><sub>The Running shoe demo with its two shots and its Colourway set.</sub>
      <h3>Shots, variants and configurations</h3>
      Shots keep a camera, a look and the chosen variants; variant sets swap the materials of chosen parts; the configurator renders every valid combination. Render them all through the queue, or on a render farm.
    </td>
    <td width="50%" valign="top">
      <img src="docs/images/formshot-home.webp" alt="FormShot's Home with the five demo projects as recent projects and as templates: Headphones, Racing helmet, Chess set, Running shoe and Toy car, each with a rendered preview" width="100%">
      <br><sub>Home, with the five demos as templates and in the recent projects.</sub>
      <h3>Start from a demo</h3>
      Five ready-made projects open from Home as a copy of your own, each with an On black and an On white shot, or drop your own model and FormShot sets it in a studio.
    </td>
  </tr>
</table>

Every feature in more detail, with rendering on a device and the known limits: [`docs/FEATURES.md`](docs/FEATURES.md).

## Rendered in FormShot

<table>
  <tr>
    <td width="50%"><img src="docs/images/renders/headphones-on-black.webp" alt="Over-ear headphones in black soft-touch coating with copper rings, floating over a dark floor" width="100%"></td>
    <td width="50%"><img src="docs/images/renders/headphones-on-white.webp" alt="The same headphones under the same lights on white" width="100%"></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/images/renders/helmet-on-black.webp" alt="A white open-face helmet with an orange stripe, aviator goggles and a leather chin strap, floating on black" width="100%"></td>
    <td width="50%"><img src="docs/images/renders/helmet-on-white.webp" alt="The helmet in the bright catalogue studio on white" width="100%"></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/images/renders/chess-on-black.webp" alt="A carved chess set on its board, the pawns topped with glass, on black" width="100%"></td>
    <td width="50%"><img src="docs/images/renders/chess-on-white.webp" alt="The chess set under the same lights on white" width="100%"></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/images/renders/shoe-on-black.webp" alt="A blue running shoe with a white sole on black" width="100%"></td>
    <td width="50%"><img src="docs/images/renders/shoe-on-white.webp" alt="The running shoe in the bright catalogue studio on white" width="100%"></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/images/renders/toycar-on-black.webp" alt="A green toy car with flames on the bonnet, chrome trim and glass windows, on black" width="100%"></td>
    <td width="50%"><img src="docs/images/renders/toycar-on-white.webp" alt="The toy car under the same lights on white" width="100%"></td>
  </tr>
</table>

<sub>Each demo's two shots, rendered by FormShot's CPU path tracer at 1200 by 750 and 128 samples with its own denoiser. On black is the Dark hero studio with a soft floor reflection. On white keeps the same lights and materials with a white backplate that reflections never see, except for the helmet and the shoe, which use the Bright catalogue studio. All five open from Home.</sub>

## Everything in the box

### Today (0.38.0)

- **Home and projects:** Home and projects, five demo projects as templates, the scene tree, `.fshot` projects, crash recovery commands
- **Rendering:** the CPU path tracer, the GPU path tracer, the live viewport with raster modes, selection and gizmo, region render on the GPU, device choice and bench, the WebGPU self-check
- **Light and camera:** lights with spread, softness, IES and linking; environment pins, dome, backplate and background image; the physical sky; studio presets; studio lights (softbox, key disk, close light and flag) sized to the subject; every common lens, bladed apertures and Pick focus
- **The picture and output:** grade, lens effects and display transforms; OpenColorIO configs; 23 render passes with Cryptomatte; the Final Render window and the render queue; PNG, JPEG, TIFF, OpenEXR and PSD output; our own denoiser on CPU and GPU; Open Image Denoise on request
- **Import and hand-offs:** import with background jobs and reimport; rigged glTF characters posed, at any moment of their clips; STEP and IGES through FormCAD's kernel; USD, Rhino 3DM and IFC readers; MaterialX and texture set import; hand-offs from the Form apps, kept in sync
- **Materials:** material types, texture slots, the node graph and labels, rendered on both tracers; thin film and dispersion; the material library with 325 presets, skin and eyes included; material templates; the node editor with setups and a live preview; the UV editor; label placement in the viewport; character skin from a pigment state, eye materials with a procedural iris and makeup layers, from form3d's look model; toon rendering with a stylised head, flat toon colours and ink outlines
- **FormMaterials:** 3,000 seamless material presets on 25 shelves (stone, wood, tiles, brick, cloth, metal, ground and more) at their real size; change one with sliders, colours, depth and scale, save it as your own preset and share it as a file; or start from a photo. Plus four detailed models. The drawing program is downloaded only on request ([`docs/FORMMATERIALS.md`](docs/FORMMATERIALS.md))
- **Characters:** realistic and stylized bodies, slider bodies and Ellie, with strand hair, brows and lashes, drawn eyes, library poses and playing clips, plus loose base meshes; data packs downloaded only on request
- **Shots, variants and animation:** shots; material variants and model sets; the configurator with rules and render-all; measurements; keyed animation and the timeline; turntables, orbits and camera paths; characters with motion from form3d's skeletal clips, also streamed over a live link; motion blur on both tracers; frame sequences and movies through ffmpeg
- **Light transport:** nested media, volumes and subsurface; spectral rendering; photon caustics; cutaways with caps; rounded edges; fibres and authored hair on both engines
- **The window:** the Preferences table with search and export; the shortcut editor with key maps; workspaces; presentation mode; the console; the agent dock
- **Export:** model export (GLB, OBJ, STL, PLY, USD, USDZ) with material baking; the web configurator; the spin viewer
- **Agents and automation:** the command line render with setups by name and a self-test; MCP with profiles; the headless service; the agent guide; the scripting channel and Python; plugins; live links and the Blender add-on
- **The render farm:** workers on other machines, one shared farm token, bundles of a project and its files, batches of shots, configurations or frames, the Render Farm window, and `formshot-engine worker` and `farm`

### Planned

- Region render on the CPU engine (after 0.4.0)
- Caustics on the GPU (not scheduled yet)

### Formats

- **Native:** `.fshot`
- **Models in:** glTF/GLB, OBJ, STL, PLY, 3MF, FBX, USD (usda, usdc, usdz), Rhino 3DM, IFC, STEP, IGES
- **Models out:** GLB, OBJ, STL, PLY, usda, usdc, USDZ
- **Materials in:** MaterialX, PBR texture sets
- **Web out:** the configurator and spin viewer folders
- **Pictures:** PNG, HDR and EXR in; PNG, JPEG, TIFF, HDR, multi-layer EXR and layered PSD out; PNG, JPEG, HDR and EXR textures kept in projects
- **Movies out:** MP4, WebM, MOV (ProRes) and GIF through ffmpeg

FormShot opens on **Home**: your recent projects with previews, the five demo projects as templates (Headphones, Racing helmet, Chess set, Running shoe and Toy car, each opened as a copy of your own), and a Trash you can restore from, over a project library on your own disk. New project starts an empty studio, and a model dropped anywhere in the window starts a project around it. The demos and their credits are listed in [`assets/demos/README.md`](assets/demos/README.md).

## Built for agents

The engine's 293 commands (115 document commands, 38 engine commands, 125 import, CAD, hand-off, material, character look, toon, character motion, character, library, lighting, camera, image, output, denoise, shot, variant, configurator, template, measurement, animation, video, transport, graph, UV, export, material import, guide, live link and render farm commands, and 15 aliases) are listed in one catalogue built by `native/crates/fsh-commands`; the window, the command line and the MCP server all call them.

```sh
./formshot run mcp                   # MCP server on stdio for Claude Code, Codex, OpenCode, Grok Build, Cursor and Antigravity; starts a headless service when none answers
./formshot run mcp --check           # print the server's name, version and number of tools, then end
./formshot serve --headless          # the service alone, with no window, for agents and scripts
./formshot script my_script.py       # run a Python script against the scripting channel (--service starts a headless service)
./formshot agents install --dry-run  # say what registering the MCP server would change, and change nothing
./formshot agents install            # register FormShot with Claude Code, Codex, OpenCode, Cursor, Antigravity and Grok Build
./formshot agents sync               # write the rendering skill's tool reference and guide pages, python/formshot/commands.md, the skill mirror and agents/manifest.json
./formshot agents check              # check the same files for drift, plus the skills, the MCP configs and the dock module
./formshot cli catalogue             # print the engine's command catalogue as JSON
```

`.mcp.json` (read by Claude Code and Grok), `.codex/config.toml` and `.cursor/mcp.json` are already wired in this repo, and the skills live in `.claude/skills` and `.agents/skills`. Reading tools run without asking; the first change from an outside agent needs the person's yes in the FormShot window, and with no window open it is refused. A headless service has no window to ask, so it follows the setting `agents.headless` instead (allow by default, or refuse), and keeps agents to the allowed folders; the `blocked` choice still refuses everyone. Outside agents get the `standard` MCP profile unless they ask for another with `FORMSHOT_MCP_PROFILE` or the setting `agents.mcp_profile`: the curated `formshot_*` tools and every read-only command, with other commands reached through `formshot_run`. An agent should read `formshot_guide` first. See [`AGENTS.md`](AGENTS.md), [`docs/HEADLESS.md`](docs/HEADLESS.md) and [`docs/MCP.md`](docs/MCP.md).

The agent dock (Cmd or Ctrl+J) holds a shell, Chat and tabs that run the real Claude Code, Codex, OpenCode, Grok Build, Cursor and Antigravity programs installed on your computer, each with a token of its own that ends when its tab closes, and Ollama running the model you chose. A program that is not installed shows its install line and an Install button, which runs its maker's installer in a dock tab with the command shown, then opens the program.

### Providers and Chat

Chat answers with Claude Code, or with a language model provider of your choice (Preferences > Agents > Providers): OpenCode, OpenCode Go, Anthropic, OpenAI, xAI, Google, OpenRouter, Ollama, LM Studio, or your own OpenAI-compatible address, each with its model and key. FormShot picks the endpoint OpenCode serves each model on. Keys are kept in the system's password store, or, where there is none, in an encrypted file only your account can read, with its key kept apart; they are sent only to their own provider's address. A local model set up before 0.24.0 becomes your own provider on first start.

### Menus and the titlebar

On Linux and Windows FormShot draws its own titlebar: its icon, the menu bar, the project's name in the middle, and minimise, maximise and close at the right; drag it to move the window, double-click it to maximise, and resize from any edge. On Linux, Preferences > Workspace > Use the desktop's titlebar hands the titlebar back to the desktop from the next start, with the menus in their own row under it. On macOS the menus are only in the menu bar at the top of the screen.

### Android

FormShot for Android (Android 14 and newer, arm64) is the same window and engine: the service and the Rust engine run inside the app, and the window adapts to the device, the desktop layout on a wide screen with a mouse (DeX, Chromebook-class devices), touch-sized on tablets, one column on phones, with the full menu row scrolling sideways when narrow. `.fshot` projects and models open from other apps, and exports and pictures are saved to the device. Chat works through a provider; Claude Code, Codex, OpenCode and Grok Build run in Termux (the dock's Termux tab starts the ones it finds, or shows the two setup steps), and Ollama is reached by its address. What needs another program is not there on Android and says so: the terminal, plugins, reading STEP and IGES, Open Image Denoise and movies through ffmpeg. Build it with `setup/build_android` (see [`android/README.md`](android/README.md)); release APKs come from FormCompiler.

## Under the hood

- **Engine:** Rust crates for maths and sampling, the document and its commands, ray tracing, materials, file formats, the project file, the CPU renderer and the GPU renderer on wgpu compute shaders (`native/`); the same engine builds as WebAssembly for the window.
- **Window:** vanilla TypeScript and Vite (`frontend/`), no UI framework, icons drawn inline; the raster modes are plain WebGL2.
- **Service:** FastAPI on 127.0.0.1:8300 (`backend/`): projects, the engine bridge, MCP, the scripting channel, plugins, hand-off watching, terminals and the agent programs.
- **Desktop:** a Tauri 2 shell (`src-tauri/`) with the Form family splash and the `.fshot` file association.
- **Android:** a Kotlin shell (`android/`) where Chaquopy runs the service and the engine as the `fsh_py` module, shown in a WebView.
- **Checks:** engine tests (`cargo test --release --tests` for the BVH, the farm wire and the command contract) and service tests (`pytest` in `backend/tests`, the live ones against the built engine), run in CI with the engine self-test; and building and running (`./formshot doctor`, `./formshot engine check`, `./formshot i18n check`, `./formshot notices --check`).

| Port | What listens there |
|---|---|
| 7740 | a render farm worker (`formshot-engine worker`): 127.0.0.1 unless `--bind` names another address, the one socket that may |
| 5300 | the window in development (`./formshot frontend`, Vite, loopback only) |
| 5301 | the window's production preview (`npm run preview`, loopback only) |
| 8300 | the FormShot service on 127.0.0.1 (`./formshot backend`) |

<!-- formbench:start -->
## FormBench

<p>
  <a href="https://formai.tools/benchmarks/formshot/">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://formai.tools/benchmarks/formshot/score-dark.svg">
      <img src="https://formai.tools/benchmarks/formshot/score.svg" alt="FormShot's current FormBench scores: Parity and Beyond" width="720">
    </picture>
  </a>
</p>

How FormShot compares with what it replaces and with its open rivals, check by check: [formai.tools/benchmarks/formshot](https://formai.tools/benchmarks/formshot/). The picture always shows the newest scores.
<!-- formbench:end -->

## Download

FormShot is built and released for macOS, Windows and Linux. The builds are compiled and released from [FormCompiler](https://github.com/nodemode-dev/formcompiler/releases) as `formshot-vX.Y.Z`; the newest is 0.37.0, and an installed FormShot updates itself from the same feed. `main` may be ahead of the latest release; to run it, build from source.

## Run it from source

**Requires:** Rust 1.99.1 (pinned in `rust-toolchain.toml`), Node 22.12+, Python 3.12+.

```sh
git clone git@github.com:nodemode-dev/formshot.git
cd formshot
./formshot_oc_install     # backend venv, engine toolchain and build, npm packages
./formshot doctor         # toolchain, installs and ports, one line each
./formshot                # service on 8300, window at http://localhost:5300
```

Render from the command line with `./formshot render model.glb out.png --samples 256` (also `--width`, `--height`, `--threads`, `--seed`, `--denoise` and `--device`), or a demo's shots with `./formshot cli render assets/demos/helmet/project.fshot out.png --all-shots`. `./formshot engine wasm` builds the optional in-window engine; the window works without it. `./formshot desktop dev` opens the desktop window instead, after `./formshot install-desktop`. On Windows use `formshot_oc_install.bat` and `formshot.bat`. `FORMSHOT_DATA` moves the data folder and `FORMSHOT_PROJECTS` the projects folder (`~/Documents/FormShot` by default, or the folder set in Preferences > General > Folders).

**Contributing:** branch from `main`, keep changes to source here, and leave packaging and releases to FormCompiler. See [`CONTRIBUTING.md`](CONTRIBUTING.md), [`.docs/BRANCHING.md`](.docs/BRANCHING.md) and [`AGENTS.md`](AGENTS.md).

## Repository

| Path | What it is |
|---|---|
| `native/` | Rust engine workspace and the command registry |
| `frontend/` | Vite app: shell, Home, workspace, engine client, agent dock |
| `backend/` · `src-tauri/` | FastAPI service · Tauri 2 desktop shell |
| `android/` | the Android app: FormPDF's shell around the same service and engine |
| `assets/` | the app icon, the material library and studios, the five demo projects |
| `setup/` · `mcp/` | the scripts behind `./formshot` · the MCP stdio bridge |
| `python/` · `plugins/` · `integrations/` | the Python client and its examples · plugin examples and the template · the Blender add-on |

Docs: [`CHANGELOG.md`](CHANGELOG.md), [`docs/FEATURES.md`](docs/FEATURES.md), [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`docs/GPU-ENGINE.md`](docs/GPU-ENGINE.md), [`docs/VIEWPORT.md`](docs/VIEWPORT.md), [`docs/IMPORT.md`](docs/IMPORT.md), [`docs/MATERIALS.md`](docs/MATERIALS.md), [`docs/LIBRARY.md`](docs/LIBRARY.md), [`docs/LIGHTING.md`](docs/LIGHTING.md), [`docs/IMAGE.md`](docs/IMAGE.md), [`docs/OUTPUT.md`](docs/OUTPUT.md), [`docs/DENOISE.md`](docs/DENOISE.md), [`docs/SHOTS.md`](docs/SHOTS.md), [`docs/FARM.md`](docs/FARM.md) · Agents: [`CLAUDE.md`](CLAUDE.md), [`AGENTS.md`](AGENTS.md)

## Maintainers

| Maintainer | Role |
|---|---|
| [@nodemode-ai](https://github.com/nodemode-ai) | Owner |
| [@gbarnai](https://github.com/gbarnai) | Co-owner |

## License

FormShot is licensed under the Apache License 2.0 ([`LICENSE`](LICENSE), SPDX `Apache-2.0`). Copyright 2026 NodeAgentc, Inc. Third-party notices: [`NOTICE.md`](NOTICE.md) (what each component is and why) and [`THIRD-PARTY-NOTICES.txt`](THIRD-PARTY-NOTICES.txt) (the licence of each package).

<sub>Screenshot and render content: the Headphones and Racing helmet are FormShot's own models; the chess set is "A Beautiful Game" by the MaterialX Project (ASWF), converted to glTF by Ed Mackey, CC BY 4.0; the running shoe is the "Materials Variants Shoe" by Shopify, CC BY 4.0; the toy car is the "Toy Car" by Guido Odendahl and Eric Chadwick, CC0 1.0; the last three come from the Khronos Group's glTF Sample Assets. FormShot is an independent project. Other products are named only for compatibility and file formats; FormShot is not affiliated with or endorsed by their owners.</sub>

## External Scoring 

[![M8ven Score](https://m8ven.ai/badge/mcp/nodemode-dev-formshot-2qyxuq?v=1ae987d7a99dcdc5b7b4ebf672b24c7b)](https://m8ven.ai/mcp/nodemode-dev-formshot-2qyxuq?s=readme)
