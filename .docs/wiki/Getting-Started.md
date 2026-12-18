# Getting Started

Requirements: Rust 1.99.1 (pinned in `rust-toolchain.toml`), Node 22.12 or newer, Python 3.12 or newer, and git.

## Install and run from source

macOS and Linux:

```bash
git clone git@github.com:nodemode-dev/formshot.git
cd formshot
./formshot_oc_install     # backend venv, engine toolchain and release build, npm packages (the same as ./formshot install)
./formshot doctor         # toolchain, installs and ports, one line each
./formshot                # service on 8300 and the window at http://localhost:5300
```

Windows (Command Prompt or PowerShell in the repository folder):

```bat
formshot_oc_install.bat
formshot.bat doctor
formshot.bat
```

`formshot.bat` carries the same commands as `./formshot` (install, backend, frontend, build, serve, engine, render, cli, desktop, app, doctor, mcp, script, agents, i18n, notices, clean). On macOS, `setup/install_all` installs from `backend/requirements_macos.txt` instead of `backend/requirements.txt`.

The window opens on http://localhost:5300 and the service on http://127.0.0.1:8300. Both bind to the loopback address only. `./formshot backend` and `./formshot frontend` start one half alone, and `./formshot build` builds the window into `frontend/dist` for `./formshot serve`, which serves it from the service. `FORMSHOT_DATA` moves the data folder and `FORMSHOT_PROJECTS` the projects folder (`~/Documents/FormShot` by default). `./formshot clean` removes build output (`--all` also removes `node_modules` and the backend venv).

Render without the window:

```bash
./formshot render model.glb out.png --samples 256
./formshot render model.glb out.png --device gpu    # on the best graphics card; the processor takes over if it cannot
./formshot cli devices                              # what can render on this computer
```

To let the window run the path tracer itself through WebGPU, build the optional browser engine with `./formshot engine wasm` (it installs the pinned wasm-bindgen the first time). Without it the window shows streamed frames from the engine, which is also what it falls back to. See [Rendering](Rendering) and [Viewport](Viewport).

## The desktop app

For the desktop app from source: `./formshot install-desktop`, then `./formshot desktop dev`, or `./build_app` (`build_app.bat` on Windows) for the installable app, with its log in `build_app.log`. `./formshot desktop build` builds the window, freezes the service (`setup/freeze_backend`, also `./formshot freeze` alone) and runs `tauri build`, leaving the bundles in src-tauri/target/release/bundle. On Linux this needs the WebKitGTK 4.1, AppIndicator and librsvg development packages and patchelf (the `desktop-shell` job in `.github/workflows/ci.yml` lists the exact apt packages).

## Downloading a release

FormShot's desktop builds for macOS (Apple silicon and Intel), Windows x64 and Linux x64 are built by FormCompiler and published as GitHub releases; the README's Download section links them. Released so far: 0.15.1, 0.15.2, 0.16.0 and 0.16.1. An installed FormShot updates itself from the same feed. `main` (0.24.0 now) may be ahead of the latest release; build from source to run it.

## Android

FormShot for Android needs Android 14 or later on an arm64 device. FormCompiler builds the APK as an experimental extra of a release (`release-dist/formshot-<version>-android-arm64.apk`) and attaches it to that release; no release with an APK has been published yet. To build one yourself, see [Android](Android).

## Optional downloads

`./formshot cad fetch` fetches FormCAD's kernel worker for reading STEP and IGES, and `./formshot oidn fetch` fetches Intel Open Image Denoise; `status` instead of `fetch` says what is installed. Neither is needed to run FormShot.
