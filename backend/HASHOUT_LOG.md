# backend HASHOUT_LOG

Living log for the service side, _v0.3.0. Read the map and the TOC first; entries are anchored by file and symbol, and removed code is quoted in full.

## Org-navi-map

```text
backend/
  formshot_engine.py          PyInstaller entry: stream guard, --selfcheck, --mcp, log, lock, shell watch, /api/shutdown, uvicorn
  boot_backend, .bat          dev server with reload on 127.0.0.1:8300 from backend/venv
  oc_install, .bat            make backend/venv and install the requirements (setup/lib.sh fsh_python)
  requirements.txt            fastapi 0.143.0, uvicorn 0.54.0, websockets 17.2, ptyprocess 0.7.0 / pywinpty 3.0.5
  requirements_macos.txt      the same without the Windows terminal package
  requirements_desktop.txt    pyinstaller 6.16.0
  app/__init__.py             __version__ = "0.3.0", the single version source
  app/main.py                 the app: middleware, /api/health, /api/agent, /api/live, static frontend fallback
  app/startup.py              engine lock, shell watch, stand-alone refusal
  app/local_guard.py          Host and Origin guard
  app/window_key.py           per-start window key, one claim, tickets, the guard for every non-read
  app/notices.py              GET /api/notices
  app/settings.py             [data]/settings.json, the consent choice `agents`
  app/project_library.py      the Home library on disk: projects, templates, Trash, previews, stored model, project file
  app/projects.py             routes over the library
  app/engine.py               engine bridge: Binding (fsh_py) and Process (formshot-engine dispatch --journal) transports,
                              frame_bytes, mesh_bytes (FSHM v1), snapshot_bytes, journal_dir, apply_preferences
  app/engine_routes.py        /api/engine/* (catalogue, dispatch, status, mesh/{key}, snapshot) and /api/render/*
  app/routers/mcp.py          HTTP MCP endpoint /mcp over the engine catalogue
  app/agent/                  agent bus: config, events, commands, router, terminal, cmd_terminal, claude_code,
                              agent_programs, cmd_agents, cmd_chat, cmd_prefs, external, consent, agent_lookup
```

## Contents

- [Layout and names](#layout-and-names)
- [Engine bridge](#engine-bridge)
- [Projects library](#projects-library)
- [Agents, MCP and consent](#agents-mcp-and-consent)
- [Verification](#verification)

## Layout and names

### app/agent/ · ported from FormSurface
- refers-to: app/agent/*.py :: (package); app/agent/agent_lookup.py
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The service is laid out like FormSurface's `backend/` (app/main.py, app/agent/*, startup, local guard, window key, project library, notices), with FormSculpt's engine bridge and HTTP `/mcp` added. The agent package is FormSurface's, ported by hand with only names changed (`FORMSURFACE_*` to `FORMSHOT_*`, header `x-formshot-tab`, tab entry `formshot_tab`, MCP server name `formshot`). The exceptions are the consent module, the `/api/agent` target switch and `mcp_env()`. `agent_lookup.py` is FormSurface's file copied byte for byte (VERSION 1.1.0); its docstring makes it a shared family file. Contract version 2.2.1 is reported in `agents.status` and `/api/health`.

### app/agent/config.py · env names and folders
- refers-to: app/agent/config.py :: env, mcp_env, data folder, projects folder
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The launcher's scripts use `FSH_*` (`FSH_PORT`, `FSH_DIST`, `FSH_CLAUDE_BIN`). `config.env(key)` reads `FORMSHOT_<key>` first, then `FSH_<key>`, for PORT, DATA, PROJECTS, STATIC/DIST, NOTICES, ENGINE, ENGINE_TIMEOUT, AGENT_DIR and the `*_BIN` overrides. Process-level names (`FORMSHOT_SHELL_PID`, `FORMSHOT_NO_SHELL`, `FORMSHOT_WINDOW_KEY_STDOUT`, `FORMSHOT_TAB_TOKEN`) are `FORMSHOT_` only, as in the family. Data (prefs, settings, Chat images, agent folder, tab files, logs, engine.lock): `FORMSHOT_DATA`, else `~/FormShot` when frozen, else `<repo>/workspace`. Projects: `FORMSHOT_PROJECTS`, else `~/Documents/FormShot`.

### requirements.txt · trimmed from FormSurface's
- refers-to: requirements.txt; requirements_macos.txt; requirements_desktop.txt
- kind: decision
- logged: v0.2.0 · 2026-12-02
No opencolorio (no OCIO yet), no `mcp` or `httpx` (the MCP proxy uses only the standard library), no python-multipart (no form uploads).

### formshot_engine.py · frozen names
- refers-to: formshot_engine.py :: run_mcp, selfcheck; ../setup/freeze_backend
- kind: decision
- logged: v0.2.0 · 2026-12-02
The PyInstaller entry is FormSurface's. The frozen sidecar is named `formshot-engine-backend` (setup/freeze_backend and src-tauri), so it never clashes with the Rust CLI `formshot-engine`. `--selfcheck` from source prints `missing: []` and exits 1 because nothing is bundled, which is expected.

## Engine bridge

### app/engine.py · Binding and Process transports
- refers-to: app/engine.py :: Engine, Binding, Process, frame_bytes; app/engine_routes.py
- kind: rationale
- logged: v0.2.0 · 2026-12-02
`fsh_py` is tried first: `catalogue() -> str` and `Session().dispatch(name, args_json) -> str`, parsed and passed through unchanged. Without it, the bridge runs a `formshot-engine` found at `FORMSHOT_ENGINE`/`FSH_ENGINE`, then the frozen bundle, then `native/target/{release,debug}`, then `$CARGO_TARGET_DIR/{release,debug}`, never the running executable itself. The catalogue comes from `formshot-engine catalogue` (cached). Dispatch keeps one long-lived `formshot-engine dispatch` child; each request is `{"id","name","args"}`; a `result` is returned as is and an `error.message` becomes 422. A timeout (`FORMSHOT_ENGINE_TIMEOUT`, default 120 s) restarts the child and answers 504; a child that died answers 502 with its last stderr line; with no engine the engine, render and MCP tool routes answer 503 with a sentence. Nothing is faked. Calls are serialised with one lock.

### app/engine_routes.py · render routes
- refers-to: app/engine_routes.py :: /api/render/start, /api/render/status, /api/render/frame, /api/render/stop
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The routes pass straight through to `render.start` (POST body), `render.status` (query parameters as string args), `render.frame` and `render.stop`. `GET /api/render/frame` looks in the reply, and in a nested `result` or `frame`, for a base64 PNG under `png_base64`, `png` or `image` (a data URL is accepted) and answers `image/png`, or 204 when there is no frame yet.

### app/engine_routes.py, app/engine.py · binary mesh route
- refers-to: app/engine_routes.py :: GET /api/engine/mesh/{key}; app/engine.py :: mesh_bytes
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The window's raster modes need every mesh, and base64 inside JSON costs a third more bytes and a decode, so `GET /api/engine/mesh/{key}` answers `application/octet-stream` (`Cache-Control: no-store`): a 16-byte header (magic `FSHM`, u32 version 1, u32 vertex count, u32 index count), then positions (3 f32 each), normals (3 f32 each) and u32 indices, little endian. `mesh_bytes` packs it from the engine's `scene.mesh_data` reply. Like other GET routes that return bytes, it needs the window key or a one-use ticket (`window_key.held_or_ticket`); a key that is not a decimal number answers 400, an unknown mesh the engine's 422. Verified with the release engine on a private port: 403 without the key, 200 with it, 222,376 bytes for mesh 8 of the sample (FSHM v1, 4,753 vertices, 27,072 indices), and a ticket worked once.

### app/engine_routes.py, app/engine.py · project snapshot route
- refers-to: app/engine_routes.py :: GET /api/engine/snapshot; app/engine.py :: snapshot_bytes
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`GET /api/engine/snapshot` answers the engine's `file.snapshot` as the `.fshot` bytes themselves (`application/octet-stream`, `Cache-Control: no-store`, header `X-Formshot-Content-Revision`), so the window's WebAssembly engine can copy the service's document exactly instead of rebuilding it from listings. `snapshot_bytes` decodes the base64 and checks the ZIP magic before answering; the service still never opens the ZIP. Window key or ticket as above. Verified: 200 with 549,663 bytes and content revision 2 for the sample, 403 without the key.

### app/engine_routes.py, app/engine.py · reply meta on the dispatch route
- refers-to: app/engine_routes.py :: POST /api/engine/dispatch; app/engine.py :: Process.meta, Engine.dispatch_meta
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`formshot-engine dispatch` now puts `meta: {revision, content_revision}` on every reply. `Process` keeps the meta of the reply it last matched, `Engine.dispatch_meta` returns the result with that meta under the engine lock, and `POST /api/engine/dispatch` forwards it unchanged as the compact JSON header `X-Formshot-Meta`; the body is still the bare result, so existing clients are unaffected. The `fsh_py` binding has no meta, so no header is sent on that transport, and failed calls answer as before without it. Verified on 127.0.0.1:8395 with the release engine: `scene.summary` 1/1, `file.new` 2/2, `environment.set` 3/3, `camera.set` revision 4 and content 3, `render.status` 4/3, `render.region` answered with the header; a call without the window key 403.

### app/engine.py · journal folder and render preferences
- refers-to: app/engine.py :: journal_dir, JOURNAL_FOLDER, Binding, Process, apply_preferences, render_preferences
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The engine now keeps a crash journal: the binding opens `fsh_py.Session(<data>/sessions)` and the dispatch child starts as `formshot-engine dispatch --journal <data>/sessions`, so a crashed or killed engine can be recovered with `file.recover_list` and `file.recover` (verified by killing the child mid-session through the service). Each time an engine session starts (binding connect, each fresh dispatch process), `apply_preferences` re-sends the stored Rendering preferences from settings.json's `render` block: `device` as `render.set_device` (when not cpu), `viewportQuality` and `adaptiveSampling` as `render.viewport`. Verified by loading a settings file and seeing gpu, sharp and no adaptive applied. Not added: a `scene.changed` event after dispatch, so edits made outside the window client reach the window only at its next own dispatch or through the WebGPU engine's poll.

## Projects library

### app/project_library.py · folders, inside(), templates
- refers-to: app/project_library.py :: inside, create, trash, restore, templates; app/projects.py
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Each project is a folder `<name>/` with `project.fshot`, `info.json`, `thumb.webp` and an optional `mesh.<ext>`. Trash is `.trash/<name>-<unix>`; pins and hidden recents are in `.home.json`. Every move, write and delete goes through `inside()`, which refuses any path whose resolved location leaves the projects folder. A folder holding only `info.json` and older than a day is swept on create, as in FormSurface. `PUT /api/projects/{name}/file` streams to `project.fshot.part`, checks the ZIP local-header magic `PK\x03\x04`, then replaces the file; up to 4 GB. The engine owns the format; the service never opens the ZIP. Four built-in templates, the same ids and names as Home's: `empty-studio` "Empty studio" (default), `product-white` "Product on white", `dark-studio` "Dark studio" (category Studio) and `turntable` "Turntable" (Animation), each with a `sample` id equal to its id that the window or engine turns into a scene; the service builds no scenes. The first list (studio-light, studio-dark, spheres, turntable, daylight) was replaced by the seams pass so Home's lookup finds every id on the service without its fallback names.

## Agents, MCP and consent

### app/routers/mcp.py · /mcp over the engine catalogue
- refers-to: app/routers/mcp.py :: tools, call_tool, mcp; ../mcp/server.py
- kind: rationale
- logged: v0.2.0 · 2026-12-02
FormSculpt's JSON-RPC endpoint (initialize, tools/list, tools/call, ping, prompts/list, server/discover): the tools are the engine catalogue under the same dotted names, and calls go through consent. It sits at `app/routers/mcp.py` because `setup/agents.py` looks for that path. `mcp/server.py` forwards stdio to it with `x-formshot-tab` and `x-formshot-agent`.

### app/agent/consent.py · who may change the scene
- refers-to: app/agent/consent.py :: permit, requests; app/main.py :: /api/agent; app/settings.py :: agents
- kind: rationale
- logged: v0.2.0 · 2026-12-02
`/api/agent` takes `{command, args, timeout, target}`; `target: "window"` relays to the linked window over `/api/live` (FormSurface's relay) and anything else dispatches to the engine. A valid tab token skips the prompt and a closed tab's token gets 403. Commands the catalogue marks `annotations.readOnlyHint` skip the prompt. `blocked` refuses everyone, the app's own tabs included (dock clause 15). Requests have the shape `{id, agent, what, offers: [deny, once, always], always: "all", expires, escape: "deny"}` and appear in `GET /api/agent/consent` and as `consent.asked`, `consent.answered`, `consent.withdrawn` events. The window counts as live when it polled in the last 4 s or has an `/api/events` stream open; with no live window a request is refused at once; unanswered requests time out after 90 s; `always` stores `agents: "allowed"`. The stored choice is not sealed (FormDeck seals it with keyring), so `changedOutside` is always false: a deliberate omission to keep dependencies short.

### app/window_key.py · the window key
- refers-to: app/window_key.py :: claim, ticket, guard
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Every route other than GET, HEAD and OPTIONS needs `x-formshot-window-key`, except `/api/agent`, `/mcp` and `POST /api/window/key`. Streams and images take a `?ticket=` from `POST /api/window/ticket` (one use, 30 s). The key is claimed once per start (409 after; 404 when the shell prints it). Tab tokens are kept off the window routes.

## Verification

### (service) · run in this workspace
- refers-to: app/main.py :: (app)
- kind: verification
- logged: v0.2.0 · 2026-12-02
Venv at /home/claude/targets/backend/venv; requirements.txt installed cleanly; uvicorn on 127.0.0.1:8300. `GET /api/health` 200 with name formshot, version 0.2.0, contract 2.2.1; `GET /api/engine/catalogue` 503 with the not-built sentence. Window key claimed once, refused a second time (409); a POST without the key 403; a foreign Host or Origin 403. Project create, file save (a non-ZIP refused with 400), list, trash, restore, library counts, settings filter (a bad ui key dropped). Terminal open and socket echo; a wrong key closed with 4403. `agents.status` found Claude Code 2.1.334. Consent: with the window's event stream open, an outside `/api/agent` call raised a request, `once` released it, and the call then got the engine's 503. With a stand-in JSON-lines engine outside the repo: catalogue, dispatch, an error mapped to 422, render start, status and stop, a real PNG frame, read-only agent calls skipping consent, MCP tools/list and tools/call, SIGTERM stopping the service and its child. Not verified: the fsh_py transport, Windows and macOS, the frozen build, a real Claude Code or Chat tab, Codex, Cursor and Antigravity tabs.
