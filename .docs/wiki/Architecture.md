# Architecture

- `native/` is one Cargo workspace. `fsh-core` holds maths, colour and the sampler; `fsh-scene` the document and its commands; `fsh-accel` the BVH; `fsh-materials` the surface model; `fsh-io` and `fsh-format` the files; `fsh-render-cpu` the path tracer; `fsh-commands` the command registry and `dispatch`; `fsh-cli` the `formshot-engine` program. `fsh-py` and `fsh-wasm` bind the same registry for Python and the browser.
- Every command is declared once. The window, the command line, the MCP server and the agent skills read the same catalogue.
- `frontend/` is a vanilla TypeScript app on Vite. The engine client never touches the DOM; the shell renders once and patches text and attributes in place. The viewport shows the engine's frames.
- `backend/` is the FastAPI service. It serves the built frontend, the projects library, the engine bridge and `/mcp`.
- `src-tauri/` is the Tauri 2 shell: a splash window, the frozen service started as a sidecar, the main window opened on the service's page, the service stopped on exit.

The full description is `docs/ARCHITECTURE.md` in the repository.
