# Getting Started

Requirements: Rust 1.99.1 (pinned in `rust-toolchain.toml`), Node 22.12 or newer, Python 3.12 or newer.

```bash
./formshot_oc_install
./formshot doctor
./formshot
```

The window opens on http://localhost:5300 and the service on http://127.0.0.1:8300. Both bind to the loopback address only.

Render without the window:

```bash
./formshot render model.glb out.png --samples 256
./formshot render model.glb out.png --device gpu    # on the best graphics card; the processor takes over if it cannot
./formshot cli devices                              # what can render on this computer
```

To let the window run the path tracer itself through WebGPU, build the optional browser engine with `./formshot engine wasm` (it installs the pinned wasm-bindgen the first time). Without it the window shows streamed frames from the engine, which is also what it falls back to. See [Rendering](Rendering) and [Viewport](Viewport).

For the desktop app: `./formshot install-desktop`, then `./formshot desktop dev`, or `./build_app` for the installable app. On Linux this needs the WebKitGTK 4.1, AppIndicator and librsvg development packages and patchelf.
