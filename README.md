<p align="center">
  <img src="assets/app-icon/formshot-256.png" width="128" height="128" alt="FormShot icon: a light lens ring with a six-blade aperture on a dark rounded square">
</p>

<h1 align="center">FormShot</h1>

<p align="center">
  <b>3D product rendering; the product renderer of the Form family.</b><br>
  Open a model, dress its parts in materials, light it and watch a physically based picture converge,<br>
  on your own computer with no account. Agents render over MCP.
</p>

<p align="center">
  <img alt="version 0.3.0" src="https://img.shields.io/badge/version-0.3.0-eef0f4?style=flat-square">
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
      The window, the command line and the MCP server call the same commands from one registry.
    </td>
  </tr>
</table>

<br>

## Features

FormShot is at 0.3.0 and has not been released. This is what exists in the repository today:

- **The window.** Home with recent projects, four starting templates and a Trash you can restore from; the workspace with a viewport that shows the engine's frames, a material library panel, an inspector (Scene, Camera, Environment, Image and more) and a status bar; menus, a command palette, Preferences with a shortcut editor, 29 themes and the interface in English and 23 more languages.
- **The document.** A scene of groups, parts, lights and cutaways over shared meshes and materials, edited only through named commands, each one undoable, with merging for drags and grouping for multi-step edits.
- **The project file.** `.fshot` projects saved as a stored ZIP, written the same way byte for byte each time, with a command journal and rotating snapshots for recovery after a crash.
- **The CPU path tracer.** The reference renderer: a deterministic sampler, a two-level BVH, next-event estimation with multiple importance sampling, environment importance sampling, the layered surface model, a procedural sky, a studio sweep, a shadow-catcher floor, a thin lens, the develop step (exposure and the Neutral, AgX, ACES, sRGB and raw transforms) and its own a-trous denoiser.
- **The GPU path tracer.** The same picture as the CPU path tracer on Vulkan, Metal, Direct3D 12 and OpenGL, with its own BVH traversal and hardware ray queries where the device offers them, falling back to the CPU with a note when it cannot render a scene. Run so far only on software Vulkan and software OpenGL, with no physical graphics card; Metal and Direct3D 12 have not been run.
- **Files in and out.** Readers for glTF and GLB, OBJ with MTL, STL and PLY models with a clean-up pass (weld, normals, repeated parts, units, up axis, standing on the floor); PNG and Radiance HDR pictures read and written, OpenEXR (uncompressed float) written.
- **The command line.** `./formshot render model.glb out.png --samples 256` renders a picture without the window. `./formshot cli` runs the engine's own program, `formshot-engine`, with `render`, `info`, `convert`, `catalogue`, `dispatch`, `version` and `help`. Run so far: the sample scene renders byte-identical on 1 and 2 threads, and a GLB and `.fshot` round trip renders the same picture from both files.
- **The agent dock.** A shell, Chat and tabs for Claude Code, Codex, Cursor and Antigravity, each connected to FormShot's MCP server.

Everything else in this README marked planned is on the plan with the version it is due in, and is not built yet.

## Everything in the box

<table>
  <tr>
    <td width="33%" valign="top">
      <h4>Today (0.3.0)</h4>
      Home and projects · Scene tree · Camera, environment and image settings · CPU path tracer · GPU path tracer · Develop and tone maps · <code>.fshot</code> projects · Command line render · MCP · Agent dock
    </td>
    <td width="33%" valign="top">
      <h4>Planned</h4>
      Live WebGPU viewport (0.4.0) · Import, CAD through FormCAD's kernel, materials and the library (0.5.0 to 0.6.0) · Lighting, cameras, output and denoising (0.7.0 to 0.8.0) · Shots, animation and advanced light transport (0.9.0 to 0.10.0) · Editors and exchange (0.11.0 to 0.12.0) · Agents, render farm and release (0.13.0 to 0.14.0)
    </td>
    <td width="33%" valign="top">
      <h4>Formats</h4>
      Native: <code>.fshot</code> · Models in: glTF/GLB, OBJ, STL, PLY · Pictures: PNG and HDR in and out, EXR out · Planned: 3MF, FBX, STEP and IGES in; TIFF, JPEG, PSD, video, GLB, USD out
    </td>
  </tr>
</table>

## Built for agents

The engine's 75 commands (39 document commands, 25 engine commands and 11 aliases) are listed in one catalogue built by `native/crates/fsh-commands`; the window, the command line and the MCP server all call them.

```sh
./formshot mcp                       # MCP server on stdio for Claude Code, Codex, Cursor and Antigravity
./formshot agents install --dry-run  # say what registering the MCP server would change, and change nothing
./formshot agents install            # register FormShot with Claude Code, Codex, Cursor and Antigravity
./formshot agents sync               # write the rendering skill's tool reference, its mirror and agents/manifest.json
./formshot agents check              # check the mirror, the skills, the MCP configs, the manifest and the dock module
./formshot cli catalogue             # print the engine's command catalogue as JSON
```

`.mcp.json`, `.codex/config.toml` and `.cursor/mcp.json` are already wired in this repo, and the skills live in `.claude/skills` and `.agents/skills`. Reading tools run without asking; the first change from an outside agent needs the person's yes in the FormShot window, and with no window open it is refused. See [`AGENTS.md`](AGENTS.md).

The agent dock (Cmd or Ctrl+J) holds a shell, Chat and tabs that run the real Claude Code, Codex, Cursor and Antigravity programs installed on your computer, each with a token of its own that ends when its tab closes. A program that is not installed shows its install line.

## Under the hood

- **Engine:** Rust crates for maths and sampling, the document and its commands, ray tracing, materials, file formats, the project file and the CPU renderer (`native/`).
- **Window:** vanilla TypeScript and Vite (`frontend/`), no UI framework, icons drawn inline.
- **Service:** FastAPI on 127.0.0.1:8300 (`backend/`): projects, the engine bridge, MCP, terminals and the agent programs.
- **Desktop:** a Tauri 2 shell (`src-tauri/`) with the Form family splash and the `.fshot` file association.
- **Checks:** no test suites yet; changes are checked by building and running (`./formshot doctor`, `./formshot engine check`, `./formshot i18n check`, `./formshot notices --check`).

| Port | What listens there |
|---|---|
| 5300 | the window in development (`./formshot frontend`, Vite, loopback only) |
| 5301 | the window's production preview (`npm run preview`, loopback only) |
| 8300 | the FormShot service on 127.0.0.1 (`./formshot backend`) |

## Download

There is no download yet. FormShot is unreleased; its builds will be compiled and released from [FormCompiler](https://github.com/nodemode-dev/formcompiler) when the first release is made (planned for 0.13.0 to 0.14.0). Until then, run it from source.

## Run it from source

**Requires:** Rust 1.99.1 (pinned in `rust-toolchain.toml`), Node 22.12+, Python 3.12+.

```sh
git clone git@github.com:nodemode-dev/formshot.git
cd formshot
./formshot_oc_install     # backend venv, engine toolchain and build, npm packages
./formshot doctor         # toolchain, installs and ports, one line each
./formshot                # service on 8300, window at http://localhost:5300
```

Render from the command line with `./formshot render model.glb out.png --samples 256` (also `--width`, `--height`, `--threads`, `--seed` and `--denoise`). `./formshot desktop dev` opens the desktop window instead, after `./formshot install-desktop`. On Windows use `formshot_oc_install.bat` and `formshot.bat`. `FORMSHOT_DATA` moves the data folder and `FORMSHOT_PROJECTS` the projects folder (`~/Documents/FormShot` by default).

> [!IMPORTANT]
> **Status:** pre-release. FormShot 0.3.0 has the shell, the document and project file, the CPU and GPU path tracers and the command line render. It has not been built or tested as a desktop app on any platform yet. See [`CHANGELOG.md`](CHANGELOG.md).

**Contributing:** branch from `main`, keep changes to source here, and leave packaging and releases to FormCompiler. See [`CONTRIBUTING.md`](CONTRIBUTING.md), [`.docs/BRANCHING.md`](.docs/BRANCHING.md) and [`AGENTS.md`](AGENTS.md).

## Repository

| Path | What it is |
|---|---|
| `native/` | Rust engine workspace and the command registry |
| `frontend/` | Vite app: shell, Home, workspace, engine client, agent dock |
| `backend/` · `src-tauri/` | FastAPI service · Tauri 2 desktop shell |
| `setup/` · `mcp/` | the scripts behind `./formshot` · the MCP stdio bridge |

Docs: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`.docs/wiki`](.docs/wiki), [`CHANGELOG.md`](CHANGELOG.md) · Agents: [`CLAUDE.md`](CLAUDE.md), [`AGENTS.md`](AGENTS.md)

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
