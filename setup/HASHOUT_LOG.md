# setup HASHOUT_LOG

Living log for the launcher, the setup suite and the root configuration, _v0.38.0. Entries are anchored by file and symbol, and removed code is quoted in full.

## Org-navi-map

```text
formshot, formshot.bat          launcher: boot, install, install-desktop, backend, frontend, engine build|check|wasm,
                                render, cli, build, serve, freeze, desktop dev|build, app, mcp, i18n, agents, notices,
                                doctor, clean, help (unknown command exits 2 with usage), cad fetch|status, oidn fetch|status
setup/cad_worker                fetch or show FormCAD's kernel worker: runs backend/app/cad_fetch.py with the venv's Python or any 3.12
setup/oidn                      fetch or show Intel Open Image Denoise: runs backend/app/oidn_fetch.py with the venv's Python or any 3.12
formshot_oc_install, .bat       one-step install, the same as ./formshot install
build_app, build_app.bat        start-to-finish desktop build with build_app.log
setup/lib.sh                    shared helpers: os, python 3.12+, venv, target triple, rust env scrub, pinned toolchain,
                                Cargo.lock lookups, engine path, python module name, FSH_SIDECAR
setup/boot_all, boot_backend, boot_frontend    boot both or one
setup/install_all, install_engine, install_desktop
setup/engine_build, engine_check, engine_cli
setup/engine_wasm               fsh-wasm for wasm32 and wasm-bindgen at the locked version into frontend/src/engine/pkg
setup/build_frontend, serve, freeze_backend, desktop_dev, desktop_build, clean, doctor
setup/mcp_stdio.py              server.serve with server.start_service; not called by the launcher (agents.py reads its presence)
setup/i18n.py                   extract and check the language tables
setup/agents.py                 sync, check, install for the agent kit
setup/agents_python.py          the agents sync part that writes python/formshot/commands.md and reports its drift
setup/script.py                 ./formshot script: runs a Python file, -c code or stdin with python/ on the path; --service
python/formshot/                the Python client (client.py, __init__.py) and its generated commands.md
python/examples/                render_every_camera.py, dress_by_part_name.py, batch_export.py
setup/agents_guide.py           agents sync part: the engine's guide pages into the rendering skill, examples checked against the catalogue
setup/notices.py, notices_crates.py   THIRD-PARTY-NOTICES.txt writer and --check
setup/locked_version.py         a crate's version from native/Cargo.lock
mcp/server.py                   stdio to HTTP bridge to the service's /mcp; starts and stops a headless service; profile header
setup/serve --headless          the service without the window (FORMSHOT_HEADLESS=1, no frontend build, no static files)
VERSION, rust-toolchain.toml, .editorconfig, .gitattributes, .gitignore, .mcp.json, .github/workflows/ci.yml
```

## Contents

- [The launcher](#the-launcher)
- [Engine scripts](#engine-scripts)
- [Agents, notices and languages](#agents-notices-and-languages)
- [Configuration and CI](#configuration-and-ci)
- [Verification](#verification)
- [Headless service and the bridge](#headless-service-and-the-bridge)
- [Python scripting](#python-scripting)
- [The agent guide sync](#the-agent-guide-sync)
- [Grok Build and the module string lists (0.23.0)](#grok-build-and-the-module-string-lists-0230)
- [The Windows service as a folder, run mcp and the CI mirrors (0.34.0)](#the-windows-service-as-a-folder-run-mcp-and-the-ci-mirrors-0340)

## The launcher

### formshot, formshot.bat, setup/lib.sh · names and the family pattern
- refers-to: formshot :: usage, case; formshot.bat; setup/lib.sh :: fsh_python, FSH_ROOT, FSH_SIDECAR
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Modelled on formsculpt (command surface, the setup/ split, the doctor format, build_app), with formfabric's i18n check semantics and formsurface's mcp/ folder and wasm-bindgen output. Message prefix `[formshot]`, shell helpers `fsh_*`, root variable `FSH_ROOT`, overrides `FSH_*` (the service's `config.env` accepts both `FORMSHOT_*` and `FSH_*`). `formshot.bat` is the inline Windows twin of every command, like formsculpt.bat, with no setup/*.bat. The .bat files are written with LF and `.gitattributes` makes them CRLF on checkout.

### setup/lib.sh, setup/freeze_backend · the sidecar name
- refers-to: setup/lib.sh :: FSH_SIDECAR; setup/freeze_backend
- kind: decision
- logged: v0.2.0 · 2026-12-02
The sidecar is `formshot-engine-backend` because src-tauri (`tauri.conf.json` externalBin, `engine_start.rs` SIDECAR) uses it, and it does not clash with the fsh-cli binary `formshot-engine`. The freeze is a PyInstaller onefile of `backend/formshot_engine.py` as `formshot-engine-backend-<triple>` with frontend_dist, mcp/ and THIRD-PARTY-NOTICES.txt, then `--selfcheck`. It refuses early without THIRD-PARTY-NOTICES.txt or mcp/server.py, because the service's selfcheck fails without them. `mcp/server.py` is started with `runpy` by `--mcp`, so PyInstaller never analyses its imports; `--hidden-import urllib.request` (added by the seams pass, in `freeze_backend` and `formshot.bat`) keeps the bridge's only non-trivial standard-library import in the bundle, since nothing in `backend/app` imports it.

### setup/boot_all, install_all · inline fallbacks
- refers-to: setup/boot_all; setup/boot_backend; setup/boot_frontend; setup/install_all
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Boot scripts use `backend/boot_backend` and `frontend/boot_frontend` when present, otherwise the family's inline equivalent (uvicorn on 127.0.0.1:8300, `npm run dev`); boot_all tries the browser engine first, non-fatally. install_all: backend (backend/oc_install or inline venv and requirements), engine toolchain, engine build, frontend (frontend/oc_install or npm install), then the browser engine non-fatally.

### (launcher) · not added
- refers-to: formshot :: case
- kind: decision
- logged: v0.2.0 · 2026-12-02
No `test`, `bench` or `script` command (no tests by rule; no bench binary; Python scripting is planned for 0.13.0 to 0.14.0). No formfabric `version.py`, no `setup/licence_texts` yet (family data; populate when the Tauri crates need vendored texts), and no worker-fetch command (no family launcher has one; the app fetches workers).

### formshot, formshot.bat, setup/cad_worker · the cad command
- refers-to: formshot :: cad; formshot.bat :: :cad; setup/cad_worker; backend/app/routers/cad.py :: main
- kind: decision
- logged: v0.6.0 · 2026-12-02
This supersedes the "no worker-fetch command" line above for one worker: STEP and IGES need FormCAD's kernel worker, the engine never downloads, and a developer without the window needs a way to fetch it. `./formshot cad fetch|status` runs `setup/cad_worker`, which runs `python -m app.routers.cad` from `backend/` with the backend venv, or with a system Python 3.12+ that has FastAPI (else it says to run `./formshot install`). It is the same code as the service's fetch route, prints progress, and exits 1 with the reason on refusal (no worker published for this triple, a hash that does not match the pinned record). `formshot.bat` gained the `cad` dispatch, a `:cad` label running the same module with the venv Python (CRLF kept), and its usage line; `formshot help` prints the cad line. Run: `./formshot cad fetch` installed occt-8.0.1 for x86_64 Linux (7061 files, 1002 MB unpacked) into a scratch cache; riscv64 exited 1; `./formshot help` showed the line. Not run: formshot.bat, macOS and Windows; there is no `setup/cad_worker.bat` (the .bat launcher calls the module directly).

### formshot, setup/oidn · the oidn command
- refers-to: formshot :: oidn, usage; setup/oidn; backend/app/routers/denoise.py :: main
- kind: decision
- logged: v0.8.0 · 2026-12-03
Open Image Denoise is optional and never shipped; the engine only loads it from a folder. `./formshot oidn [fetch|status]` runs `setup/oidn`, the twin of `setup/cad_worker`: `python -m app.routers.denoise` from `backend/` with the backend venv, or with a system Python 3.12+ that has FastAPI, else it says to run `./formshot install`. Same code as the service's fetch route: exit 1 with the reason on refusal (no build for this triple, a hash that does not match the pinned record), 2 on a wrong argument. The launcher gained one case line and one usage line. Run: `./formshot oidn`, `./formshot oidn status`, a wrong argument (exit 2) and `./formshot help`, with the shared venv's Python on PATH. Not done: `formshot.bat` has no `oidn` entry yet, so Windows developers use `python -m app.routers.denoise fetch` from `backend/`.

## Engine scripts

### setup/install_engine, engine_build, engine_check, engine_wasm, engine_cli
- refers-to: setup/install_engine; setup/engine_build; setup/engine_check; setup/engine_wasm; setup/engine_cli
- kind: rationale
- logged: v0.2.0 · 2026-12-02
install_engine: `rustup toolchain install` from rust-toolchain.toml, the wasm32 target, and wasm-bindgen-cli at exactly the version native/Cargo.lock pins (none pinned yet, and it says so). engine_build: `cargo build --workspace --release --exclude fsh-py --exclude fsh-wasm`, then `maturin develop` of fsh-py into the venv when fsh-py has a pyproject.toml; the Python module name `fsh_py` (what backend/app/engine.py imports) is read from that pyproject when it exists. engine_check: `cargo check --workspace --all-targets` plus clippy with `-D warnings`. engine_wasm: fsh-wasm for wasm32 (build-std fallback), then `wasm-bindgen --target web` into `frontend/src/engine/pkg` (fsh_wasm.js, fsh_wasm_bg.wasm), refusing plainly when Cargo.lock has no wasm-bindgen or the CLI version differs. engine_cli runs `native/target/release/formshot-engine` from the caller's directory (`FSH_CWD`), building fsh-cli first if missing; it backs `./formshot render` (the 0.2.0 exit command) and `./formshot cli`.

### setup/engine_wasm · the browser engine build
- refers-to: setup/engine_wasm; setup/lib.sh :: fsh_locked_version, fsh_rust_env
- kind: rationale
- logged: v0.3.0 · 2026-12-02
native/Cargo.lock now pins wasm-bindgen (0.2.130), so `./formshot engine wasm` builds the window's engine instead of refusing. It looks for a wasm-bindgen CLI at exactly the pinned version, first in `<target>/tools/bin`, then on PATH; when none matches it installs one with `cargo install wasm-bindgen-cli --version <pinned> --locked --root <target>/tools` (about 6 minutes on 2 cores, once). Then `cargo build -p fsh-wasm --lib --release --target wasm32-unknown-unknown` (with a `-Zbuild-std` fallback when the toolchain has no prebuilt wasm32 standard library) and `wasm-bindgen --target web` into `frontend/src/engine/pkg`, which git ignores and the window loads only when present. `FSH_WASM_TARGET_DIR` moves the target folder (default `native/target`). Ran: `RUSTUP_TOOLCHAIN=1.99.1 FSH_WASM_TARGET_DIR=<scratch> ./formshot engine wasm`, giving `fsh_wasm_bg.wasm` of 3.66 MB (1.02 MB gzip -9) and `fsh_wasm.js` of 93 KB; the first wasm build took 3 min 48 s. No wasm-opt step.

### setup/doctor · one line per check
- refers-to: setup/doctor
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Checks node, npm, python, cargo, the pinned toolchain and the wasm32 target, wasm-bindgen, the venv, node_modules, formshot-engine, the browser engine, webkit2gtk on Linux, the translations, and ports 5300, 5301 and 8300. Exit 1 only on FAIL lines (node, npm, python, cargo), warn otherwise, as the family. Sets `RUSTUP_AUTO_INSTALL=0` so it never downloads a toolchain. `setup/clean` removes build output and sidecars (`--all` also venv and node_modules) with plain for-loops, no brace expansion.

## Agents, notices and languages

### setup/mcp_stdio.py, mcp/server.py · the MCP bridge
- refers-to: setup/mcp_stdio.py; mcp/server.py :: env, SERVICE, URL, NOT_YET, NOT_RUNNING
- kind: rationale
- logged: v0.2.0 · 2026-12-02
`mcp/server.py` bridges stdio to `{FORMSHOT_SERVICE}/mcp` with `x-formshot-tab` and `x-formshot-agent`, local hosts only, no proxy; it is bundled into the sidecar and run by `formshot-engine-backend --mcp`. A 404 or 405 from the service answers JSON-RPC -32601 "no MCP endpoint yet". `./formshot mcp` (and `formshot.bat mcp`) runs `python3 -I mcp/server.py` itself, the same bridge the frozen `--mcp` mode runs, so the tab token travels the same way in both; it does not start the service. `setup/mcp_stdio.py` (server.py plus autostart of `./formshot serve` or `backend`, `FSH_MCP_AUTOSTART=0` off) is no longer called by the launcher; it stays because `setup/agents.py` still reads its presence to list the `stdio` transport.

### setup/agents.py · sync, check, install
- refers-to: setup/agents.py :: catalogue, sync, check, install, SKILL_NAME, DOCK_VERSION
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The catalogue comes from `formshot-engine catalogue` (or `cargo run -p fsh-cli`). Sync writes `agents/manifest.json`, and writes and mirrors the tool reference only when `.claude/skills/formshot-rendering` exists. Check reports absent pieces as "not there yet" and fails only on mismatches (mirror bytes, skill names, project MCP configs, manifest, dock hashes and `DOCK_VERSION`, 2.3.1 since 0.22.0, with `grok` in the recorded tab list).

### setup/notices.py, notices_crates.py · the notices file
- refers-to: setup/notices.py :: generate, check, CRATE_WORKSPACES; setup/notices_crates.py :: locked_crates
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Family logic. Crate roots are fsh-cli, fsh-py and fsh-wasm (native) and formshot (src-tauri). It tolerates absent lock files and says what is not there yet. `--check` compares the listed sections with the Python closure of the pinned requirements, the npm production packages of the lock and the crates reached from the roots.

### setup/i18n.py · extract and check
- refers-to: setup/i18n.py :: extract, check
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Extract writes `frontend/src/i18n/strings.json`; check reads `locales/<code>.json` merged with `modules/*/<code>.json` and fails on incomplete non-regional tables or a placeholder mismatch (formfabric semantics).

## Configuration and CI

### root configuration
- refers-to: VERSION; rust-toolchain.toml; .editorconfig; .gitattributes; .gitignore; .mcp.json
- kind: rationale
- logged: v0.2.0 · 2026-12-02
`VERSION` 0.6.0. rust-toolchain.toml pins 1.99.1 with clippy, rustfmt, wasm32-unknown-unknown, profile minimal. The family's .editorconfig (plus 4-space .rs), .gitattributes and .gitignore (plus frontend/src/engine/pkg/). `.mcp.json` names the project server `formshot` as `${CLAUDE_PROJECT_DIR:-.}/formshot mcp`.

### .github/workflows/ci.yml · checks without tests
- refers-to: .github/workflows/ci.yml :: frontend, engine, backend, desktop-shell, scripts
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Jobs: frontend (npm ci, audit, `npm run typecheck`, build), engine (`./formshot engine check`), backend (venv, compileall, `import app.main`), desktop-shell (cargo check and clippy of src-tauri with a sidecar placeholder), scripts (`bash -n`, `py_compile`, no em dash or emoji in any tracked text). No test jobs.

## Verification

### (setup) · run and not run
- refers-to: formshot :: (launcher)
- kind: verification
- logged: v0.2.0 · 2026-12-02
Run: `bash -n` on every shell script, `py_compile`, `./formshot help`, `./formshot doctor`, `./formshot i18n check`, `./formshot mcp` against a live and a dead port, `./formshot notices --check`. Not run: install, engine build, check and wasm, render, freeze, desktop, build_app, any .bat (no Windows here), agents sync (it would build fsh-cli), CI. Later, with the hand-written THIRD-PARTY-NOTICES.txt of 0.2.0 (docs part), `notices --check` passed the Python, npm and runtime sections and reported the 17 native crates as "no longer ships", because fsh-cli did not yet depend on the other crates at that moment.

### .github/workflows/ci.yml · a run by hand, and why main was red
- refers-to: .github/workflows/ci.yml :: on
- kind: decision
- logged: v0.4.0 · 2026-12-02
The triggers stay the family's (pushes to main and compile_v*, every pull request), plus `workflow_dispatch` as FormSurface has it, so a run can be started by hand on any branch when GitHub shows a pull request with no checks: `gh workflow run ci.yml -R nodemode-dev/formshot --ref <branch>`. That happened once, to pull request #2, and it was a GitHub fault, not the workflow. Separately, main had been red (3 of 5) since the 0.2.0 merge for two real reasons, fixed in the same change: the engine job's clippy (`-D warnings`) and the desktop-shell job's `cargo check --locked` with no Cargo.lock committed (native and src-tauri logs).

### .github/workflows/ci.yml · the five jobs, run by hand
- refers-to: .github/workflows/ci.yml :: frontend, engine, backend, desktop-shell, scripts
- kind: verification
- logged: v0.4.0 · 2026-12-02
Each job's steps were run on Ubuntu 24.04 from a clean checkout, as the workflow writes them: frontend (npm ci, `npm audit --audit-level=low` with 0 vulnerabilities, typecheck, build), engine (`./formshot engine check`), backend (Python 3.12 venv, compileall, `import app.main`), desktop-shell (its apt packages, frontend build, sidecar placeholder, `cargo check --locked`, clippy `-D warnings`), scripts (`bash -n`, `py_compile`, the em dash and emoji scan over every tracked file): all pass. Not run: the workflow on GitHub itself.

## Headless service and the bridge

### setup/serve · --headless
- refers-to: setup/serve
- kind: decision
- logged: v0.13.0 · 2026-12-05
`./formshot serve --headless` exports `FORMSHOT_HEADLESS=1`, unsets every static folder variable and skips the frontend build, so a computer without node can still run a service for agents; any other option now stops with a sentence instead of being ignored. The port is `FORMSHOT_PORT`, else `FSH_PORT`, else 8300, the same order as the service's `config.port()`, so the bridge can start a service on the port it will call. Without the flag `FORMSHOT_HEADLESS` and `FSH_HEADLESS` are unset, so an inherited variable cannot turn the window's service headless. The launcher's usage line for `serve` and `formshot.bat` are not part of this change.

### mcp/server.py, setup/mcp_stdio.py · the bridge starts a headless service
- refers-to: mcp/server.py :: start_service, stop_service, healthy, serve, PROFILE, PROFILE_HEADER, LAUNCHER, NOT_RUNNING; setup/mcp_stdio.py
- kind: decision
- logged: v0.13.0 · 2026-12-05
`./formshot mcp` runs `mcp/server.py` itself, so the autostart moved into it: when the first request finds nothing at the bridge's address, `start_service` runs `<root>/formshot serve --headless` (`formshot.bat` on Windows) with `FORMSHOT_PORT`, `FSH_PORT` and `FORMSHOT_HEADLESS=1` in its environment, in a session of its own, logging to `formshot-headless-<port>.log` in the temporary folder, and waits up to 90 s for `/api/health` (giving up at once if the process ends). It tries once per bridge, never when `FORMSHOT_SERVICE` is given (an address chosen on purpose, as the agent tabs get), never with `FORMSHOT_MCP_AUTOSTART=0`, and never without the launcher beside `mcp/` (the frozen `--mcp` mode, whose bundle has none). The service it started is its own engine document, so `serve` stops it when stdin ends, on SIGTERM (turned into `SystemExit` so the `finally` runs) or on Ctrl-C: SIGTERM to its process group, SIGKILL after 10 s; uvicorn's shutdown runs the lifespans, so the scripting channel can remove its discovery file. A service that was already answering is never stopped. Leaving it running would hold port 8300 against the window's own service the next time the person starts FormShot. `FORMSHOT_MCP_PROFILE` (or `FSH_MCP_PROFILE`) travels as `x-formshot-mcp-profile` on every request. `setup/mcp_stdio.py` now only calls `server.serve(server.start_service)`, so both entries share one autostart that starts the headless service. Removed from it, quoted in full:

```python
import subprocess
import tempfile
import time
import urllib.error
import urllib.request

_started = False


def start_service() -> bool:
    global _started
    if _started or server.env("MCP_AUTOSTART", "1") == "0" or server.env("SERVICE"):
        return False
    _started = True
    command = "serve" if os.path.isfile(os.path.join(ROOT, "frontend", "dist", "index.html")) else "backend"
    path = os.path.join(tempfile.gettempdir(), "formshot-service.log")
    with open(path, "ab") as out:
        server.log(f"starting the service (./formshot {command}); its log: {path}")
        launcher = os.path.join(ROOT, "formshot.bat" if os.name == "nt" else "formshot")
        subprocess.Popen([launcher, command], cwd=ROOT, stdin=subprocess.DEVNULL, stdout=out, stderr=out,
                         start_new_session=(os.name != "nt"), creationflags=(0x208 if os.name == "nt" else 0))
    probe = server.SERVICE + "/api/health"
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    for _ in range(120):
        time.sleep(0.5)
        try:
            with opener.open(probe, timeout=2) as r:
                if r.status == 200:
                    return True
        except (urllib.error.URLError, OSError):
            continue
    return False
```

### Headless service and the bridge · what ran
- refers-to: setup/serve; mcp/server.py; setup/mcp_stdio.py
- kind: verification
- logged: v0.13.0 · 2026-12-05
On Linux with the base13 release engine, `HOME` and data under the run folder, port 8341. `./formshot serve --headless` served `/api/health` with `headless: true` and 404 at `/`; `./formshot serve --bogus` exited 1 with the sentence. `./formshot mcp` with no service running logged the start, answered `initialize` in 0.6 to 1.1 s and `tools/list` with 263 tools, then `file.open` of a GLB in /tmp, `library.apply` of `metal/aluminium-anodised-gold` on the duck's part, `studio.apply` of the built-in dark-hero preset by path, `camera.frame`, `camera.set` and `render.still` (320 by 200, 16 samples, 6.8 s) into the agent output folder all succeeded through MCP alone; after stdin closed the bridge stopped the service and the port was free. `python3 setup/mcp_stdio.py` autostarted the same way, and SIGTERM to the bridge stopped the service it started (exit 0, port free). Against a stand-in HTTP server that echoed headers, `FORMSHOT_MCP_PROFILE=restricted` arrived as `x-formshot-mcp-profile: restricted` beside `x-formshot-agent`. `bash -n setup/serve` and `compileall` clean. Not run: `formshot.bat`, macOS, the frozen sidecar's `--mcp`, a real MCP client program (the client was a scratch script speaking JSON-RPC over the bridge's stdio).

## Python scripting

### python/formshot/client.py · the client of the scripting channel
- refers-to: python/formshot/client.py :: Client, connect, discover, Command, Namespace, Batch, Link, upsert, CommandError; python/formshot/__init__.py
- kind: rationale
- logged: v0.13.0 · 2026-12-05
Standard library only, Python 3.10 syntax (checked with `ast.parse(feature_version=(3, 10))`, run on 3.11 and 3.13). It speaks contract A of the P18 brief: one socket, newline-delimited JSON, a reader thread routing replies by id to waiting callers, so several threads share one client and answers may come out of order; unsolicited `{"event"}` lines go to a queue served by a second thread, so a callback may itself call commands. The endpoint comes from explicit arguments, then `FORMSHOT_SCRIPTING_PORT` and `FORMSHOT_SCRIPTING_TOKEN` (what the plugin host gives its processes), then `<home>/.formshot/scripting.json` with `FORMSHOT_HOME` honoured, a protocol check and a dead-pid check. Commands are attributes built at run time from the catalogue (`fs.material.assign(...)`), with keyword names taking a trailing underscore (`fs.import_`, `from_=`) and docstrings from the schema. The client does not check arguments itself: the engine's own refusal (`invalid_arguments`, naming the expected fields) is better, and a local schema check refused the alias short forms the engine accepts (`camera.set` with `position` and `target`). `call`, `request` and `Batch.add` take their own parameters positional-only because `name`, `id`, `label`, `op` and `timeout` are real command arguments. Errors keep the engine's `code`; a batch failure carries `index` and the command's name. `fs.link` is both a callable (`fs.link("source")` gives the link helpers over the `link.*` ops) and the `link.*` command group. Requests over 64 MiB are refused before sending.

### setup/script.py, setup/agents_python.py · the script command and the command reference
- refers-to: setup/script.py :: main, answers, start_service; setup/agents_python.py :: sync, render; python/formshot/commands.md
- kind: rationale
- logged: v0.13.0 · 2026-12-05
`./formshot script FILE|-c CODE|- [args]` runs in `FSH_CWD` with the script's folder and `python/` on the path, after a hello on the channel; with nothing answering it says why and exits 1, and `--service` starts `./formshot serve --headless` (the headless builder's flag) detached, logging to `formshot-service.log` in the temporary folder, and waits up to 90 s for the channel to answer. A `FormShotError` escaping the script prints one line and exits 1. `agents_python.sync` writes `python/formshot/commands.md` (every command with its Python call, its arguments with types, ranges and defaults, and whether it reads only) and in check mode prints the drift and returns True. The committed commands.md was generated from the base13 engine (263 commands, no `help.guide` or `link.*` yet), so it drifts once the guide and link groups land: run `./formshot agents sync` after the merge. Paths in examples are made absolute because the service, not the script, resolves them.

### python/formshot, setup/script.py, python/examples · run and not run
- refers-to: python/formshot/client.py; setup/script.py; setup/agents_python.py; python/examples/render_every_camera.py, dress_by_part_name.py, batch_export.py
- kind: verification
- logged: v0.13.0 · 2026-12-05
The real scripting channel was being built in parallel, so every run went against a stand-in server kept in the builder's scratch folder: contract A over a loopback socket, the discovery file (folder 0700, file 0600) in a scratch HOME, commands forwarded to `formshot-engine dispatch` of the base13 engine with `FORMSHOT_LIBRARY` set, batches inside `history.begin_group`/`end_group` with `abandon_group` on failure, and events sent after the matching commands. Ran: hello and capabilities; catalogue (263 commands) and attribute calls; a quick `app.version` answered after 0.1 s while a 1 s request on another thread was still pending; a batch of two renames undone by one `undo`; a failing batch reporting index 1 and leaving the document unchanged; a 0.3 s timeout; a wrong token (`bad_token`); calls after `close` (`ConnectionLost`); a 30 MiB request line accepted and a 65 MiB one refused locally; `render_finished` from a second client caught by `wait_for`; the three examples through `setup/script.py` (two cameras rendered at 320 by 180, three presets applied as one undo step and reverted by one undo, two models exported to glb, usdz, obj and stl with previews in 8.7 s, an unknown format refused); no service (exit 1 with the reason), a stale discovery file, and `--service` with a stand-in launcher; `agents_python` sync, check and `agents.sync(True)` exit 0 with the base13 engine. Not run: the real channel of `backend/app/scripting/`, `./formshot serve --headless`, the `link.*` and `help.guide` commands (absent from base13, so the link helpers were only seen reaching the server and getting `unknown_command`), `formshot.bat script`, Windows and macOS.

### setup/script, formshot.bat, setup/script.py · scripts run with their own Python's packages (lead fix)
- refers-to: setup/script; formshot.bat :: script; setup/script.py :: main
- kind: fix
- logged: v0.13.0 · 2026-12-05
The launchers ran `python3 -I setup/script.py` (and `python -I setup\script.py` on Windows). `-I` hides the user's site packages and `PYTHONPATH`, so a script importing a package installed with `pip install --user` failed. They now run plain `python3` (`python`), and `main` drops the launcher's own `setup/` folder from `sys.path` before it puts `python/` first, so the launcher's modules cannot shadow a script's. The other launcher commands (`mcp`, `i18n`, `agents`) keep `-I`: they run only the repo's own code. The real channel run (the three examples against a headless service, with the dress-by-name example fixed to read `scene.summary`'s flat node list) is logged under "Lead fixes for P18" in `backend/HASHOUT_LOG.md`.

## The agent guide sync

### setup/agents_guide.py · pages copied, examples checked
- refers-to: setup/agents_guide.py :: sync, validate, errors, examples, PAGES, TARGET
- kind: decision
- logged: v0.13.0 · 2026-12-05
`sync` copies `native/crates/fsh-commands/src/ext/guide/*.md` byte for byte to `.claude/skills/formshot-rendering/references/guide/` and removes pages there that the engine no longer has; agents.py then mirrors the skill to `.agents/skills`. In check mode it returns True when a page differs or any example is wrong, and prints each problem with its page and line. An example is a line in a fenced block whose info string is exactly `json`, the same rule the engine's `help.guide` uses. Each must be `{"name", "args"}`, name a command of the catalogue it is given (aliases that are not catalogue entries are refused), and have arguments the command's input schema allows; the validator is a small standard-library subset of JSON Schema covering what the catalogue uses (type with lists, const, enum, minimum, maximum, exclusiveMinimum, min and max length, pattern, items, prefixItems, min and max items, uniqueItems, properties, required, additionalProperties, propertyNames, anyOf, oneOf). It also checks that every page file is in `help.guide`'s page enum and the reverse, and says so when the catalogue has no `help.guide` (an engine older than the pages). It is a sync and check tool, not a test: it reads the catalogue agents.py already built. Ran from a scratch driver with the catalogue of the engine built from this tree (agents.py itself builds a release engine, which this slice does not): check before sync named the 12 pages as drift, sync wrote them (94 examples, 0 problems), check after was clean; with the 0.12.0 catalogue it named the missing `help.guide`; broken examples were each named (an unknown command, a missing required field, an index below its minimum, a string for a number, no matching oneOf form, a line that is not JSON, an unknown field where additionalProperties is false, a page outside the enum). `py_compile` clean. Not run: `./formshot agents sync` and `check` end to end (they build the release engine and regenerate `references/tools.md` and `agents/manifest.json`, which the lead does after the merge).

## Notices without an em dash

### setup/notices.py · the notices file passes the CI text scan
- refers-to: setup/notices.py :: render
- kind: fix
- logged: v0.14.0 · 2026-12-05
The regenerated THIRD-PARTY-NOTICES.txt carried one U+2014: a line holding only that character, the separator ICU4X's licence file puts between the Unicode-3.0 text and its note on ICU4C and ICU4J, so CI's "No em dash in tracked text" step would have failed. `render` writes every U+2014 as a hyphen; nothing else in the file changed (the separator line only). `--check` still lists the 45 Windows and webview crates that carry no licence file, as before 0.14.0.

## Destructive in the generated references (0.15.2)

### setup/agents.py, setup/agents_python.py · the destructive note says undo cannot take it back
- refers-to: setup/agents.py :: tool_reference notes; setup/agents_python.py :: notes
- kind: fix
- logged: v0.15.2 · 2026-12-06
The tool reference wrote "removes or replaces (undoable)" and commands.md "removes or replaces" for `destructiveHint`, which the engine had set on nothing. Now that the catalogue marks the commands undo cannot reverse (native log, 0.15.2), both write "destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back", and commands.md no longer adds "changes the document (undoable)" to a destructive command. Removed: `notes.append("removes or replaces (undoable)")` in agents.py, `notes.append("removes or replaces")` and the condition `elif c.get("mutates") is not False:` in agents_python.py.

### .github/workflows/ci.yml · the tests job
- refers-to: .github/workflows/ci.yml :: jobs.tests; backend/requirements_test.txt
- kind: decision
- logged: v0.15.2 · 2026-12-06
One job builds `formshot-engine` in release, runs the three crates' tests with `--tests` (the `tests/` suites, not doc comments as doctests), runs `formshot-engine selftest` with Mesa's software Vulkan and GL installed, then runs `pytest` over `backend/tests` with `FORMSHOT_ENGINE` set so the live service tests run instead of skipping. It has its own rust-cache key so it does not evict the check job's debug cache. Ran locally with the same commands; the job has not run on GitHub yet.

## Grok Build and the module string lists (0.23.0)

### setup/agents.py · install registers formshot with Grok Build
- refers-to: setup/agents.py :: grok_spans, install_grok, install (targets), main (usage)
- kind: rationale
- logged: v0.23.0 · 2026-12-11
Grok Build reads user MCP servers from `~/.grok/config.toml` (`$GROK_HOME/config.toml` when GROK_HOME is set), one `[mcp_servers.<name>]` table each (xai-org/grok-build docs, `07-mcp-servers.md`). `grok` is now a default install target and can be named alone. The file is read with `tomllib`; a file that does not parse, or whose `mcp_servers` is not a table, is left alone. The entry is `command` (the launcher's absolute path), `args = ["mcp"]`, `enabled = true`. Same entry: nothing written. A `formshot` server whose command is not the launcher with `mcp` (the `ours` test the JSON targets use): left alone. Otherwise only the lines of `[mcp_servers.formshot]` and its sub-tables (`grok_spans`, every header whose first two dotted parts are `mcp_servers` and `formshot`) are replaced by the new table at the place of the first one, or the table is appended; every other line stays byte for byte. The result is parsed again and must equal the old data with only formshot's entry changed, so an inline or dotted-key form, or a header the line scan would misread, is reported and left alone instead of half replaced. The old file is copied to `config.toml.bak` (as `write_json` does for Cursor and Antigravity) and the new one written to a `.part-<pid>` file and moved over it. formshot has no agents uninstall or status, so Grok gets install only, like the others. Comparable to formlit 0.59.0's `install_grok`.

### setup/i18n.py · check reads every module's string list
- refers-to: setup/i18n.py :: read_json, lists, check_list, check; .github/workflows/ci.yml :: scripts
- kind: fix
- logged: v0.23.0 · 2026-12-11
`check` measured every language only against `frontend/src/i18n/strings.json` (49 strings) and merged the module tables into that table, so a module table missing keys passed. `lists` now finds the lists the way the window loads tables (`import.meta.glob` of `./modules/*/*.json`): the app list (`strings.json` against `locales/<code>.json`) plus every folder under `modules/` that holds a JSON file, with its own `strings.json` against the tables beside it. `check_list` reports, per list and per language, the missing keys (none required of `es-MX` and `fr-CA`, whose tables are optional and hold only their differences) and the extra keys (keys not in the list, regional tables included), a missing non-regional table, a table file named for a language the app does not load, a list folder without `strings.json`, a file that is not JSON of the right shape, and placeholder mismatches. Any gap exits 1. On 0.23.0 it reads 35 lists, 3186 strings, all complete. CI's scripts job now runs `python3 -I setup/i18n.py check`, which it did not before. Removed, the old body of `check`:

```python
    source = OUT / "strings.json"
    if not source.is_file():
        say("frontend/src/i18n/strings.json is not there yet; run ./formshot i18n extract")
        return 1
    strings = json.loads(source.read_text(encoding="utf-8"))
    bad = 0
    for code in LANGS:
        table: dict[str, str] = {}
        for path in [OUT / "locales" / f"{code}.json", *sorted((OUT / "modules").glob(f"*/{code}.json"))]:
            if path.is_file():
                table.update(json.loads(path.read_text(encoding="utf-8")))
        have = sum(1 for s in strings if s in table)
        for en, tr in table.items():
            if sorted(re.findall(r"\{\w+\}", en)) != sorted(re.findall(r"\{\w+\}", tr)):
                print(f"  {code}: placeholders differ in {en!r}")
                bad += 1
        if code in REGIONAL:
            print(f"  {code:6} regional overrides ({len(table)})")
            continue
        print(f"  {code:6} {have}/{len(strings)} ({100 * have // max(1, len(strings))}%)")
        for s in [s for s in strings if s not in table][:5]:
            print(f"         missing {s!r}")
        if have < len(strings):
            bad += 1
    return 1 if bad else 0
```

## Android, OpenCode and the notices (0.24.0)

### setup/build_android, android_wheels.py, notices_android.py · the APK
- refers-to: setup/build_android; setup/android_wheels.py :: BUILT, LOCAL, build; setup/notices_android.py
- kind: change
- logged: v0.24.0 · 2026-12-15
FormRig's scripts with FormShot's names: the window is built, pydantic-core and `fsh-py` (from `native/crates/fsh-py`, abi3) are built for `aarch64-linux-android` with maturin against Chaquopy's libpython, `backend/app` and `formshot_android.py`, the window (`formshot_dist`) and the material library (`formshot_library`: materials, studios, templates) are staged for Chaquopy, the notices are written from what pip installs for Android plus the desktop file, and Gradle builds `release-dist/formshot-<version>-android-arm64.apk`. The script stops when `backend/requirements_android.txt` does not pin `fsh-py` to the crate's version. No program is fetched for Android: FormShot's desktop downloads (CAD worker, Open Image Denoise, ffmpeg) are reported as not available there. Not built here: `cd android && ./gradlew --no-daemon -q help` configured the project (Gradle 8.14.3, AGP 8.13.2, Kotlin 2.2.21, Chaquopy 17.2.0); formcompiler builds the APK.

### setup/agents.py · OpenCode in agents install, the dock tabs
- refers-to: setup/agents.py :: install_opencode, install (targets), DOCK; agents/manifest.json (dock.tabs)
- kind: change
- logged: v0.24.0 · 2026-12-15
`install_opencode` writes `formshot` into the `mcp` table of `$XDG_CONFIG_HOME/opencode/opencode.json` (else `~/.config/opencode/opencode.json`) as `{"type": "local", "command": [launcher, "mcp"], "enabled": true}`, keeps every other entry and a `.bak`, and leaves a `formshot` entry it did not write alone. `DOCK` and the manifest's `dock.tabs` list `opencode` and `ollama` and keep the C3 order; the manifest was edited by hand in step with `DOCK`, as `agents sync` needs a built engine.

### THIRD-PARTY-NOTICES.txt · keyring and cryptography
- refers-to: THIRD-PARTY-NOTICES.txt; NOTICE.md
- kind: change
- logged: v0.24.0 · 2026-12-15
Regenerated with `./formshot notices` from a Python 3.13 venv with `backend/requirements.txt` installed and `npm ci` run, so the runtime line and every npm licence text stayed as they were: the new sections are keyring, cryptography, cffi, pycparser, jaraco.classes, jaraco.context, jaraco.functools, more-itertools, jeepney and SecretStorage, and one crate whose source is now in the registry gained its licence text. pywin32-ctypes (keyring's Windows dependency) is not installed on Linux, so the generator cannot list it; NOTICE.md names it. `notices --check` reports only the crates without a licence file that it reported before.

## Notices for the Alembic crates (0.27.1)

### THIRD-PARTY-NOTICES.txt, setup/licence_texts · ogawa-rs and memmap2
- refers-to: THIRD-PARTY-NOTICES.txt; NOTICE.md; setup/licence_texts/INDEX.json; setup/notices_crates.py :: vendored_texts
- kind: change
- logged: v0.27.1 · 2026-12-20
0.27.0 added ogawa-rs 0.4.0 and its crates (memmap2, half, anyhow, thiserror 1 and thiserror-impl 1, byteorder) with NOTICE.md rows but did not regenerate the file; `notices --check` named memmap2 and ogawa-rs as having no notice. Regenerated with `setup/notices.py` run by a throwaway Python 3.13 venv outside the tree (`pip install -r backend/requirements.txt`, then idna 3.21, starlette 1.10.0 and opentelemetry-api 1.46.1 to match the transitive versions the file already listed), so the diff is only additions: memmap2 with its Apache and MIT texts, and ogawa-rs. half, anyhow, thiserror, thiserror-impl and byteorder were already listed in the file at the locked versions. The published ogawa-rs 0.4.0 carries no licence file because upstream added LICENSE-MIT (Copyright 2023 Traverse Research BV) and LICENSE-APACHE only after that release, so a generated entry would have named no text although both licences require it to travel with the software. `setup/licence_texts/` (the generator's own place for this, empty until now) holds the two upstream files unchanged from upstream commit 4c6b7f09, with `INDEX.json` and a `SOURCE.txt` giving the hashes; the generator reads them with no code change. `notices --check` now reports 45 crates, all of them Windows, Apple and webview crates reported before this change; ogawa-rs is no longer among them. Not done: those 45 still carry only a note.

## The form3d pack (0.28.0)

### setup/form3d.py, setup/lib.sh, native/form3d.json · fetching and checking form3d
- refers-to: setup/form3d.py :: main, unpack, installed; setup/lib.sh :: fsh_form3d; setup/engine_build, engine_check, engine_cli, engine_wasm, build_android; .github/workflows/ci.yml (tests job); .gitignore :: vendor/
- kind: decision
- logged: v0.28.0 · 2026-12-20
FormSculpt's pattern, unchanged but for the name: the record names the archive and its SHA-256, the script downloads it (or takes `FORM3D_ARCHIVE`), refuses any other hash, refuses members outside the top folder or that are not files or folders, unpacks through a staging folder and stamps the hash, so a second run does nothing. Every script that runs cargo on the engine calls it first, and CI's tests job runs it before its cargo build (the engine job already goes through `engine check`). `vendor/` is ignored. Until the release is published the URL does not resolve, so local builds set `FORM3D_ARCHIVE`. THIRD-PARTY-NOTICES.txt was regenerated for glam from a throwaway Python 3.13 venv with idna 3.21, starlette 1.10.0 and opentelemetry-api 1.46.1, as in 0.27.1, so the diff only adds glam.

### native/form3d.json, fsh-commands path dependencies · form3d 0.14.0
- refers-to: native/form3d.json; native/crates/fsh-commands/Cargo.toml; NOTICE.md (Built from the form3d pack)
- kind: change
- logged: v0.31.0 · 2026-12-21
The record is now the 0.14.0 pack's JSON, copied byte for byte (`cmp` against the pack's record found no difference), and the two path dependencies point at `vendor/form3d-0.14.0/`. frg-look and frg-toon are the same 0.11.0 crates in both packs, so Cargo.lock does not move; 0.14.0 adds frg-motion (0.13.0), which 0.31.0's motion work links next, and form3d-export, form3d-view, frg-dna, frg-photofit and frg-tissue, which FormShot does not link. `setup/form3d.py` with `FORM3D_ARCHIVE` set unpacked it; the old `vendor/form3d-0.11.0/` was deleted by hand, since the script never removes another version's folder.

### native/form3d.json, fsh-character and fsh-commands path dependencies · form3d 0.17.2
- refers-to: native/form3d.json; native/crates/{fsh-character,fsh-commands}/Cargo.toml; NOTICE.md (Built from the form3d pack)
- kind: change
- logged: v0.33.0 · 2026-12-22
The record is the 0.17.2 pack's JSON as it came. Against 0.17.1 only frg-core and frg-motion (now 0.17.2) differ in code: the head thrown back when a clip is retargeted to the Blender bodies, and the metallic and roughness factors of imported materials. FormShot had no workaround for either.

## The Windows service as a folder, run mcp and the CI mirrors (0.34.0)

### setup/freeze_backend, formshot.bat, setup/lib.sh · one folder on Windows
- refers-to: setup/freeze_backend; formshot.bat :: :freeze; setup/lib.sh :: FSH_ENGINE_FILES; ../src-tauri/tauri.windows.conf.json
- kind: change
- logged: v0.34.0 · 2026-12-21
On Windows the freeze is `--onedir --contents-directory formshot-engine-files`: the one-file service unpacked itself into %TEMP% at every start, and security software can hold it there past the window's limit. The program and its folder land beside each other in `src-tauri/binaries`, and the selfcheck runs on the folder build before anything is copied. FormCompiler builds FormShot on Windows with bash, so `setup/freeze_backend` is the one releases use; `formshot.bat` does the same. macOS and Linux keep the one file. Removed from `formshot.bat`: `--onefile` in the pyinstaller line, and
```bat
copy /y backend\dist-engine\formshot-engine-backend.exe "src-tauri\binaries\formshot-engine-backend-%TRIPLE%.exe" >nul || exit /b 1
"src-tauri\binaries\formshot-engine-backend-%TRIPLE%.exe" --selfcheck || exit /b 1
echo [formshot] sidecar ready: src-tauri\binaries\formshot-engine-backend-%TRIPLE%.exe
```

### formshot, formshot.bat, setup/agents.py · run mcp
- refers-to: formshot :: mcp, usage; formshot.bat :: :mcp, :mcpengine; setup/agents.py :: launch, manifest_text
- kind: change
- logged: v0.34.0 · 2026-12-21
`run mcp` is the family's command; `mcp` and `--mcp` stay. With the venv in place the launcher runs `backend/formshot_engine.py run mcp`; without it, the bridge alone as before, which needs only Python. `--check` needs the venv and says so. `agents/manifest.json` gains `mcp.launch`, the packaged program and its arguments. Removed: `mcp) exec python3 -I mcp/server.py "$@" ;;` in `formshot` and `python -I mcp\server.py %2 %3 %4 %5 %6 %7 %8 %9` in `formshot.bat`.

### .github/workflows/ci.yml · Linux packages
- refers-to: .github/workflows/ci.yml
- kind: change
- logged: v0.34.0 · 2026-12-21
Both apt steps use FormCompiler's `actions/linux-packages`, which measures the mirrors, takes the fastest, and keeps the packages between runs. Removed: the "Apt mirror fallback" step, which rewrote `/etc/apt/apt-mirrors.txt` to `mirrors.edge.kernel.org` and `archive.ubuntu.com` and set `Acquire::Retries "3"`, and the two `sudo apt-get update` and `sudo apt-get install -y` pairs.

### setup/oidn, setup/cad_worker, formshot.bat · no venv needed, and oidn on Windows
- refers-to: setup/oidn; setup/cad_worker; formshot.bat :: :cad, :oidn, :fetch
- kind: change
- logged: v0.38.0 · 2026-12-31
Both scripts run `app.oidn_fetch` and `app.cad_fetch` with the venv's Python when there is one and any Python 3.12 otherwise. Removed from both: `"$py" -c 'import fastapi, starlette' 2>/dev/null || fsh_die "backend venv missing, run ./formshot install"`. `formshot.bat` has the `oidn` entry it lacked, in one block with `cad`. That block found the venv with a path relative to the repository and then ran it from `backend\`, where it does not exist, so `formshot cad fetch` failed on Windows as soon as there was a venv; the path is whole now (`%~dp0`). Not run: Windows.
