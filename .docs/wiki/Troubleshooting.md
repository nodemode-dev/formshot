# Troubleshooting

Real failure modes, taken from `CHANGELOG.md` and the HASHOUT logs, with their fixes. Start with `./formshot doctor` (`formshot.bat doctor` on Windows): it checks the toolchain, the installs and the ports, one line each.

## Building and starting

| Symptom | Cause and fix |
|---|---|
| "The FormShot engine is not built: neither the fsh_py module nor the formshot-engine program was found" | The service found no engine. Run `./formshot engine build` (or `cargo build --release -p fsh-cli` in `native/`), or set `FORMSHOT_ENGINE` to the program's path. `./formshot_oc_install` builds it when Rust is installed. |
| `doctor` says port 8300, 5300 or 5301 is already in use | Another FormShot or another program holds it. Stop that copy. `FSH_PORT` moves the service's port for `./formshot backend`; the window's ports are fixed in `frontend/vite.config.ts`. |
| `./formshot install` on Windows stopped at "installing backend" (before 0.15.1) | The install script looked only for venv/bin/activate, which a Windows Python does not make. It now also activates venv/Scripts/activate; update the checkout. |
| `./build_app` stopped on macOS with mismatched Tauri versions | The window pinned the Tauri 2.12 npm packages while the shell built with Tauri 2.13. Both are 2.13.0 now; run `npm ci` in `frontend/` again. |
| The window shows streamed frames instead of rendering in the browser | Expected without the optional WebAssembly engine. Build it with `./formshot engine wasm`; the window falls back to streamed frames whenever WebGPU does not work. |
| `npm audit` fails in the `frontend` CI job | A Vite advisory. Take the patched Vite version in `frontend/package.json` and `frontend/package-lock.json` in a `fix(deps)` change. |

## Desktop

| Symptom | Cause and fix |
|---|---|
| The Linux AppImage crashed at start on Wayland | Fixed in 0.22.0: it uses the system's Wayland libraries when present (`src-tauri/src/system_wayland.rs`). `FORMSHOT_BUNDLED_WAYLAND=1` keeps the AppImage's own copies. |
| macOS: "The project library could not be changed: Operation not permitted" | macOS refused the Documents folder. Since 0.16.1 FormShot asks once; if it is still refused, turn FormShot on in System Settings > Privacy & Security > Files & Folders, or choose another projects folder in Preferences > General > Folders. |
| Windows: installing or uninstalling left a file in use | Fixed in 0.22.0: the installer ends a running FormShot engine first. With an older installer, quit FormShot before installing. |
| Windows: Claude Code, Chat, Codex or the Terminal did not start | Fixed in 0.22.0 for .cmd and .bat programs, quoted `COMSPEC` and spaced paths. Check the program paths in Preferences > AI agents. |

## Rendering and import

| Symptom | Cause and fix |
|---|---|
| A model with vertex colours renders all white | Fixed in 0.21.0: import folds one shared vertex colour into the part's material, and gives parts with different colours a numbered copy. Reimport the model. |
| The viewport looks clean but the HUD sample count seems wrong | Adaptive sampling stopped pixels early. It is off by default since 0.16.2; turn it on or off in Preferences > Viewport or the device menu. |
| A 3840 by 2160 render with every pass ran out of memory | Fixed in 0.8.0: a queued job frees its renderer before writing, and a 4K job with every pass finishes in about 5 GB. |
| The GPU picture differs from the CPU picture | The CPU tracer is the reference. Run `formshot-engine selftest` (built into native/target/release); GPU work has run only on software drivers, so report the device. See [GPU Engine](GPU-Engine). |
| STEP or IGES does not open | FormCAD's kernel worker is a separate download: `./formshot cad fetch`, then `./formshot cad status`. Not available on Android. |

## Agents

| Symptom | Cause and fix |
|---|---|
| "The FormShot service is not running" from an MCP client | Open FormShot, or run `./formshot serve --headless` in the repository folder, then retry. `./formshot mcp` normally starts one itself. |
| Every change from an agent is refused | No window is open and `agents.headless` is `refuse`, or Preferences has agents Blocked. See [Agents and MCP](Agents-and-MCP). |
| `./formshot agents check` fails in CI | A command, the guide or a skill changed without the generated files. Run `./formshot agents sync` and commit what it writes. |
| `./formshot i18n check` fails | A string was added to a list without every language table. Add it to every table under `frontend/src/i18n/` (`extract`, then `check`). |

## Related

[Getting Started](Getting-Started) · [Development Workflow](Development-Workflow)
