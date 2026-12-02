# Architecture

- `native/` is one Cargo workspace. `fsh-core` holds maths, colour and the sampler; `fsh-scene` the document and its commands; `fsh-accel` the BVH; `fsh-materials` the surface model; `fsh-io` and `fsh-format` the files; `fsh-render-cpu` the CPU path tracer, which is the specification; `fsh-render-gpu` the GPU path tracer on wgpu compute shaders, held to the CPU's picture; `fsh-commands` the command registry, `dispatch`, device choice and the crash journal; `fsh-cli` the `formshot-engine` program. `fsh-py` and `fsh-wasm` bind the same registry for Python and the browser, and `fsh-wasm` also runs the GPU tracer in the window on WebGPU.
- Every command is declared once (88 catalogue entries). The window, the command line, the MCP server and the agent skills read the same catalogue.
- `frontend/` is a vanilla TypeScript app on Vite. The engine client builds no UI; the shell renders once and patches text and attributes in place. The viewport draws Solid, Wireframe and Material preview itself with WebGL2 and shows the path tracer as streamed frames from the engine, or through WebGPU in the window when that works.
- `backend/` is the FastAPI service. It serves the built frontend, the projects library, the engine bridge (with the engine's crash journal in the data folder), the binary mesh and project snapshot routes for the viewport, and `/mcp`.
- `src-tauri/` is the Tauri 2 shell: a splash window, the frozen service started as a sidecar, the main window opened on the service's page, the service stopped on exit.

The full description is `docs/ARCHITECTURE.md` in the repository, with `docs/GPU-ENGINE.md` and `docs/VIEWPORT.md` beside it.
