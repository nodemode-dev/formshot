# FormShot

FormShot is the Form family's 3D product renderer. You open a model, dress its parts in measured materials, light it with studio presets and watch a physically based picture converge, on your own computer with no account. One Rust engine in `native/` holds the document, the command catalogue, the CPU path tracer (the reference) and a GPU path tracer on wgpu compute shaders; a FastAPI service in `backend/` bridges that engine to a vanilla TypeScript window in `frontend/`, to the MCP server, to Python scripts and to plugins. The same window runs inside a Tauri 2 desktop shell (`src-tauri/`) and inside an Android app (`android/`). Every action, from the window, the command line, an agent or a script, is one command of the same catalogue.

**Current version:** v0.37.0 · **Stack:** Rust 1.99.1 engine (wgpu, WebAssembly), Python 3.12 FastAPI service, vanilla TypeScript and Vite window, Tauri 2 desktop shell, Kotlin and Chaquopy Android shell · **Platforms:** macOS, Windows, Linux, Android (14 and later, arm64), plus the window in a browser during development

## Status at a glance

| Area | State |
|---|---|
| CPU path tracer, the document and `.fshot` projects | Stable, the reference picture every other path is held to |
| GPU path tracer | Working, **in testing**: run only on software drivers (lavapipe, SwiftShader, llvmpipe), never on a real graphics card here · see [GPU Engine](GPU-Engine) |
| Path tracer in the window through WebGPU | **In testing**: has not drawn a frame on a real device yet; the window shows streamed frames from the engine instead · see [Viewport](Viewport) |
| Import, materials, library, lighting, camera, image, output, denoising | Working, covered by the engine self-test and the service tests |
| Editors (node, UV, labels, Preferences, shortcuts, workspaces, presentation) | Working · see [Editors](Editors) |
| Exchange (model export, web configurator, spin viewer, USD, 3DM, IFC) | Working, **in testing**: the readers are checked on sample files only · see [Exchange](Exchange) |
| MCP, headless service, scripting channel, plugins | Working on Linux; Windows and macOS not run · see [Agents and MCP](Agents-and-MCP) |
| Render farm | Working, **in testing**: run as separate processes on loopback addresses on Linux, never on two machines · see [Render Farm](Render-Farm) |
| Desktop releases | Released through FormCompiler for macOS, Windows and Linux; the newest is 0.37.0 |
| Android app | Since 0.24.0, **in testing**: FormCompiler builds the APK for each release; it has not been run on a device in this repository · see [Android](Android) |
| Tests | Engine tests for the BVH, the farm wire and the command contract, service tests in `backend/tests`, the engine self-test · see [Development Workflow](Development-Workflow) |

## Where to go

- Using FormShot: the [User Manual](User-Manual)
- New machine or new contributor: [Getting Started](Getting-Started)
- How the parts fit together: [Architecture](Architecture)
- Rendering: [Rendering](Rendering) · [GPU Engine](GPU-Engine) · [Viewport](Viewport) · [Denoising](Denoising) · [Rendering and Output](Rendering-and-Output)
- Getting models and materials in: [Import](Import) · [CAD and Hand-offs](CAD-and-Hand-offs) · [Materials](Materials) · [Library](Library)
- Making the picture: [Lighting](Lighting) · [Camera](Camera) · [Image](Image)
- The editing windows: [Editors](Editors)
- Getting a product out: [Exchange](Exchange)
- Agents, MCP and the dock: [Agents and MCP](Agents-and-MCP) · scripts, plugins and live links: [Agents and Scripting](Agents-and-Scripting)
- Rendering on other machines: [Render Farm](Render-Farm)
- The Android app: [Android](Android)
- Conventions and CI: [Development Workflow](Development-Workflow) · releases: [Releasing](Releasing)
- Something broke: [Troubleshooting](Troubleshooting)

The user-facing descriptions of every feature are in `docs/` (start with `docs/FEATURES.md`); these pages explain how the code is built and how to change it safely.

## Editing this wiki

The source of truth is the `.docs/wiki/` folder in this repository. Change pages there on a `docs/*` branch and merge them through a pull request like any other change. The `wiki` workflow (`.github/workflows/wiki.yml`) publishes `.docs/wiki/` to the GitHub wiki on every push to `main` that touches it, and can be run by hand. Direct edits in the GitHub wiki UI are overwritten by the next publish, so keep every change in the repository. The GitHub wiki must have one page created by hand once, in the GitHub UI, before the first publish can clone it.

Changing a subsystem's contract means updating its page in the same pull request.

Formatting rule for every page: no emoji anywhere, no em dash (use an interpunct `·`, a comma, a colon or parentheses), versions written with dots, real paths rather than abstract descriptions.
