# backend HASHOUT_LOG

Living log for the service side, _v0.38.0. Read the map and the TOC first; entries are anchored by file and symbol, and removed code is quoted in full.

## Org-navi-map

```text
backend/
  formshot_engine.py          PyInstaller entry: stream guard, --selfcheck, --mcp, log, lock, shell watch, /api/shutdown, uvicorn
  boot_backend, .bat          dev server with reload on 127.0.0.1:8300 from backend/venv
  oc_install, .bat            make backend/venv and install the requirements (setup/lib.sh fsh_python)
  requirements.txt            fastapi 0.143.0, uvicorn 0.54.0, websockets 17.2, ptyprocess 0.7.0 / pywinpty 3.0.5
  requirements_macos.txt      the same without the Windows terminal package
  requirements_desktop.txt    pyinstaller 6.16.0
  app/__init__.py             __version__ = "0.6.0", the single version source
  app/main.py                 the app: middleware, /api/health, /api/agent, /api/live, static frontend fallback
  app/startup.py              engine lock, shell watch, stand-alone refusal
  app/local_guard.py          Host and Origin guard
  app/window_key.py           per-start window key, one claim, tickets, the guard for every non-read
  app/notices.py              GET /api/notices
  app/settings.py             [data]/settings.json, the consent choice `agents`
  app/project_library.py      the Home library on disk: projects, templates, demo projects, Trash, previews, stored model, project file
  app/projects.py             routes over the library
  app/engine.py               engine bridge: Binding (fsh_py) and Process (formshot-engine dispatch --journal) transports,
                              frame_bytes, mesh_bytes (FSHM v1), snapshot_bytes, journal_dir, apply_preferences,
                              change_event, Engine.dispatch_outside (relays outside edits to the window)
  app/engine_routes.py        /api/engine/* (catalogue, dispatch, status, mesh/{key}, snapshot, texture) and /api/render/*
  app/routers/mcp.py          HTTP MCP endpoint /mcp: profiles, the curated tools and the engine catalogue, agent.traffic
  app/mcptools/profiles.py    MCP profiles full, standard, restricted: choice, catalogue filter, restricted refusals
  app/mcptools/curated.py     the formshot_* tools: schemas, argument checks, consent need, handlers over the engine
  app/mcptools/places.py      the agent output folder, the restricted roots, free file names
  app/mcptools/patina.py      the four formshot_formmaterials_* tools
  app/form_patina.py          the family's FormMaterials: pinned download, runner, presets, shapes (same bytes in four apps)
  app/form_presets/           2,978 presets of our own: one .pat and one .webp each, index.json with the shelves and lines (same bytes in four apps)
  app/form_patina_routes.py   the family's /api/patina/* routes; app/routers/patina.py gives them FormShot's guard and events
  app/routers/imports.py      /api/imports (model uploads, scan of dropped folders), the hourly .imports sweep
  app/routers/cad.py          /api/cad/worker and /worker/fetch: the CAD worker's status and its download as a job
  app/cad_fetch.py            the CAD worker's pinned record and checked install, and the helpers the other downloads use; CLI main()
  app/routers/handoff.py      /api/handoff/*: watched family folders, held offers, per-app choices, inspect and open, sync
  app/handoff_watch.py        Keep in sync: watches linked hand-off files and re-imports them with file.reimport
  app/routers/textures.py     /api/textures: texture image uploads for material slots (and .ies light profiles)
  app/routers/library.py      /api/library/*: preset thumbnails from the engine's cache, the index, batch queueing
  app/routers/denoise.py      /api/denoise/oidn and /oidn/fetch: Open Image Denoise's status and its download as a job
  app/oidn_fetch.py           Open Image Denoise's pinned record (2.5.1) and its checked install; CLI main()
  app/routers/output.py       /api/output/files, /thumbnail, /open: finished render outputs, cached thumbnails, open folder
  app/routers/video.py        /api/video/ffmpeg, /ffmpeg/fetch, /movie: the engine's ffmpeg view, the family download on request, movie files; CLI main()
  app/ffmpeg_fetch.py         the pinned family ffmpeg record (release 7.1.5-2, SHA-256 and size per target file) and its checked install
  app/routers/exchange.py     /api/exchange/exports (service export folders, download as file or ZIP, delete), /materials (material uploads)
  app/scripting/              the scripting channel: __init__ (router GET /api/scripting, lifespan, endpoint, listen),
                              channel (socket, ops, batch, traffic), discovery (<home>/.formshot/scripting.json),
                              observe (engine bridge observer, document events, job poller)
  app/plugins/                plugin host (0.13.0): manifest.py (plugin.json checks, paths kept inside), host.py (folders, state,
                              one python3 -I process per plugin, logs, bus events), materials.py (packs as user presets), routes.py
                              (/api/plugins/*, consent for code, ZIP, template and example installs)
  ../python/formshot/         plugin.py (the author API) and plugin_host.py (runs one plugin) belong to the plugin host
  app/agent/                  agent bus: config, events, commands, router, terminal, cmd_terminal, claude_code,
                              agent_programs, cmd_agents, cmd_chat, cmd_prefs (with preferences files), external, consent, agent_lookup
  app/agent/paths.py          headless flag, <home>/.formshot and agent-output, the folders agents may use, default output targets
```

## Contents

- [Layout and names](#layout-and-names)
- [Engine bridge](#engine-bridge)
- [Projects library](#projects-library)
- [Agents, MCP and consent](#agents-mcp-and-consent)
- [Import, CAD, hand-offs, textures and the library](#import-cad-hand-offs-textures-and-the-library)
- [Denoiser download and render outputs](#denoiser-download-and-render-outputs)
- [ffmpeg and movies](#ffmpeg-and-movies)
- [Verification](#verification)
- [Preferences files](#preferences-files)
- [Exchange routes](#exchange-routes)
- [Headless service](#headless-service)
- [Scripting channel](#scripting-channel)
- [MCP tool profiles](#mcp-tool-profiles)
- [Plugins](#plugins)
- [Hand-off sync](#hand-off-sync)
- [Lead fixes for P18](#lead-fixes-for-p18)
- [The farm token is the person's](#the-farm-token-is-the-persons)
- [Alembic in the projects library (0.27.0)](#alembic-in-the-projects-library-0270)
- [Start and MCP (0.34.0)](#start-and-mcp-0340)
- [Patina (0.35.0)](#patina-0350)
- [FormMaterials (0.36.0)](#formmaterials-0360)
- [3,000 presets (0.37.0)](#3000-presets-0370)
- [Downloads without the service (0.38.0)](#downloads-without-the-service-0380)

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

### oc_install · the venv on Windows
- refers-to: oc_install; boot_backend; ../setup/install_all; ../setup/lib.sh :: fsh_venv
- kind: fix
- logged: v0.15.1 · 2026-12-05
formcompiler's Windows build runs `./formshot install` in Git Bash, which calls this script, and it sourced `venv/bin/activate`; Python on Windows makes `venv/Scripts/activate` instead, so the build stopped at "venv/bin/activate: No such file or directory". It now sources `venv/bin/activate` when it exists and `venv/Scripts/activate` otherwise, the same two places `setup/lib.sh` `fsh_venv` already tries. `boot_backend` (`./formshot backend` in Git Bash) had the same line and takes the same two places. Checked with `bash -n` and both branches by hand on Linux; not run on Windows here.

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

### app/project_library.py, app/projects.py · demo projects as templates
- refers-to: app/project_library.py :: demos_dir, demos, demo_folder, demo_thumb, template, create, counts, clip, DEMOS_ENV, DEMO_ID, DEMO_PREFIX; app/projects.py :: list_templates, demo_thumb
- kind: decision
- logged: v0.15.0 · 2026-12-05
Five ready-made projects ship in `assets/demos/<id>/` (`project.fshot`, `thumb.webp`) with `assets/demos/index.json` giving their order, name, description, tags and credit line. `demos()` lists them as templates with the id `demo:<id>`, category `Demo`, an empty `sample`, `demo`, `credit` and `thumb`; an entry whose id is not `[a-z0-9-]{1,40}` or whose folder has no project file is skipped. The folder is found in this order: `FORMSHOT_DEMOS`, then beside the bundled material library when frozen (`bundled_library().parent / "demos"`, where Tauri puts the `demos` resource), then the repository's `assets/demos`. `create` with a demo template copies its project file and preview into the new folder through `.part` files, so the new project is saved at once and the demo itself is never written; the answer carries `demo`. `GET /api/project-templates` lists the built-in templates and then the demos (`source: "demo"`), and `GET /api/project-templates/demo/{demo}/thumb` serves a demo's preview (404 for an unknown or unsafe id). `counts().templates` counts both. The built-in templates stay for `file.new` and agents; Home shows only the demos.

## Agents, MCP and consent

### app/routers/mcp.py · /mcp over the engine catalogue
- refers-to: app/routers/mcp.py :: tools, call_tool, mcp; ../mcp/server.py
- kind: rationale
- logged: v0.2.0 · 2026-12-02
FormSculpt's JSON-RPC endpoint (initialize, tools/list, tools/call, ping, prompts/list, server/discover): the tools are the engine catalogue under the same dotted names, and calls go through consent. It sits at `app/routers/mcp.py` because `setup/agents.py` looks for that path. `mcp/server.py` forwards stdio to it with `x-formshot-tab` and `x-formshot-agent`.

### app/engine.py, app/main.py, app/routers/mcp.py · outside edits reach the window
- refers-to: app/engine.py :: change_event, Engine.dispatch_outside, Engine.read_only; app/main.py :: /api/agent; app/routers/mcp.py :: call_tool
- kind: decision
- logged: v0.6.0 · 2026-12-02
An edit made by an agent left the window's summary stale until the window's own next dispatch. Commands that arrive from outside the window client (`/api/agent` and MCP's `call_tool`) now go through `Engine.dispatch_outside(name, args, source)`, which dispatches and, for a successful command the catalogue does not mark read-only, publishes on `/api/events` `document.changed` (file.* and document.*), `selection.changed`, `history.changed` or `scene.changed` with `{source: "agent"|"mcp", command, change, revision}`; the workspace already refreshes on those. `formshot cli dispatch` runs its own engine process and so never reaches the window. Run (polish): an `/api/agent` material.create and an MCP rename appeared in the open material list, the events seen on `/api/events`.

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

## Import, CAD, hand-offs, textures and the library

### app/routers/imports.py · model uploads without python-multipart
- refers-to: app/routers/imports.py :: POST /api/imports, DELETE /api/imports/{id}, POST /api/imports/scan, clean_name, receive, FIELD_LIMIT
- kind: decision
- logged: v0.6.0 · 2026-12-02
A browser cannot hand the engine a path, so `POST /api/imports` streams a multipart upload to `<projects>/.imports/<16 hex id>/` and answers `{id, path, folder, name, files, bytes}`; `path` is absolute and is what the engine opens. Part `main` is the model (the first file part when none is named), parts `files` are siblings with relative names kept up to 4 folders so glTF texture URIs resolve. A small streaming parser in the router reads the body, so requirements.txt did not grow (python-multipart is not installed and FastAPI's `UploadFile` would need it). Names: NFC, control characters and `<>:"|?*` become `_`, leading dots and trailing dots or spaces dropped, 120 characters per segment with the extension kept, Windows device names prefixed with `_` (`CON.glb` is stored as `_CON.glb`), `..` refused; main must be in `project_library.MESH_SUFFIXES`, siblings a model, `.bin`, `.mtl` or image. Limits: 1 GiB per file (`MESH_LIMIT`), 2 GiB per upload, 256 files; a failed or disconnected upload removes its folder. `POST /api/imports/scan {paths}` expands desktop folder drops into model files (depth 6, 500 files). The window key is required on all three (the guard plus `window_key.require`).

### app/routers/imports.py · the .imports sweep
- refers-to: app/routers/imports.py :: sweep, sweep_forever, lifespan, KEEP_SECONDS, SWEEP_EVERY
- kind: decision
- logged: v0.6.0 · 2026-12-02
An upload is kept after a successful import because the imported nodes carry `source.path` and `file.reimport` reads it again; removing it at once would break Reimport. A cancelled, failed or aborted upload is deleted at once by the window. Folders under `<projects>/.imports/` whose name is a 16-hex id, that are real directories (not links) and hold nothing modified in the last 24 hours (`KEEP_SECONDS`, the newest modified time of the folder and everything in it) are removed when the service starts and every hour after (`SWEEP_EVERY`) in a worker thread. The router's `lifespan` is merged into the app's by FastAPI's `include_router`, so main.py is untouched. After 24 hours, Reimport of such parts reports a missing source for that file, not a crash; CAD parts still retessellate from their kept source.

### app/routers/cad.py, setup/cad_worker · fetching the CAD worker
- refers-to: app/routers/cad.py :: GET /api/cad/worker, POST /api/cad/worker/fetch, RELEASE, TAG, RECORD_SHA256, BASE, load_record, target_of, host_triple, status, main
- kind: decision
- logged: v0.6.0 · 2026-12-02
The engine never touches the network, so the service downloads FormCAD's kernel worker, following FormCAD's own kernel service: tag `occt-8.0.1` from `github.com/nodemode-dev/formai-binaries` releases; the record `occt-licence.json` pinned by SHA-256 (`RECORD_SHA256` 7881704...b621); its `targets[triple]`; `SHA256SUMS` must list the pinned record hash and the archive hash, and the archive is checked against it; `tarfile` with `filter="data"`; every file is checked against the record (links must match `link`) and nothing outside it is accepted; then the folder is renamed to `<cache>/formshot/workers/occt-8.0.1`. The record is cached in `workers/.records/`, `.fetch-*` scratch folders older than an hour are removed. `FORMSHOT_CAD_RELEASE_URL` points at a mirror with the same files; `FORMSHOT_CAD_RECORD` names a local record, which must still match the pin. To take a new worker release, change `RELEASE` and `RECORD_SHA256`. `GET /api/cad/worker?probe=` answers `worker` (the engine's `cad.status`, with probe passed on), `published` (tag, triple, archive, file count and bytes, or `available: false` with the reason, waiting at most 15 s for an uncached record), `installed`, `cache` and `fetch` (the job). `POST /api/cad/worker/fetch` (window key) answers 409 with a plain reason when the record has no file for this triple, else starts a thread publishing `cad.worker` events (`state`, `stage`: record, download, unpack, verify, done; `fraction`, `message`). There is no cancel route and the events carry no byte counts; the window handles both if they appear. `python -m app.routers.cad fetch|status` is the same code from the command line.

### app/routers/handoff.py · watching the family's folders, held for consent
- refers-to: app/routers/handoff.py :: GET/POST /api/handoff/apps, GET /api/handoff/offers, POST /api/handoff/offers/{id}, GET /api/handoff/available, POST /api/handoff/inspect, POST /api/handoff/open
- kind: decision
- logged: v0.6.0 · 2026-12-02
Anything another program can send is held for the person's consent first, as the dock's outside-agents rule does. Sources: the GoF folder (`FORMSHOT_HANDOFF_GOF`, else `FORMSCULPT_GOF`, else `~/Formsculpt/GoF`) and FormSurface's exports (`FORMSHOT_HANDOFF_SURFACE/exports`, else `FORMSURFACE_DATA/exports`, else the `data` its service reports at `FORMSURFACE_SERVICE` or `127.0.0.1:FORMSURFACE_PORT|8766/api/health` with a 1 s timeout, cached 30 s, no proxy, else `~/FormSurface/exports`). A daemon thread started by the first `GET /offers` scans every 2 s only while the window is live (an SSE subscriber or a `GET /offers` in the last 8 s). An item counts when it is meant for FormShot (GoF target `any` or `formshot`; every FormSurface export folder) and unchanged for 1.5 s; the first scan of a place only records, so nothing old is offered. Per app: `blocked` drops (`handoff.blocked`), `allowed` opens as `add` at once (`handoff.opened` with `auto: true`), `ask` holds an offer (`handoff.offered`); a newer version of an item replaces its waiting offer. `POST /offers/{id} {answer: deny|once|always, as: add|new}`: `always` stores the app as allowed and opens its other waiting offers; a failed open puts the offer back. Choices and marks live in `<data>/handoff.json`, not settings.json, whose `clean()` keeps known keys only. `/inspect` and `/open` are the window's own choice, with no prompt; every open publishes `document.changed` and `handoff.opened`. Outside agents reach the engine's `handoff.*` commands through MCP and its consent.

### app/routers/textures.py · texture uploads
- refers-to: app/routers/textures.py :: POST /api/textures, DELETE /api/textures/{id}
- kind: decision
- logged: v0.6.0 · 2026-12-02
`POST /api/textures` (window key, multipart, one PNG, JPEG, HDR or EXR image under any file part name, `file` or `image`) stores the file at `<projects>/.textures/<16 hex id>/<clean name>` and answers `{id, path, name, bytes}`; `DELETE /api/textures/{id}` removes it. It reuses `clean_name`, `receive` and `FIELD_LIMIT` from imports.py, so no python-multipart. 512 MiB per image (413, also from Content-Length before reading), an empty image 400, one image per upload, failed uploads remove their folder. At first the engine kept that absolute path, so a project depended on the `.textures` folder; since the QA pass the engine embeds the image into the project when the command naming it runs (`embed_command_path`), so the upload folder is only a staging place. Nothing sweeps `.textures` yet.

### app/routers/library.py · thumbnails without holding the engine lock
- refers-to: app/routers/library.py :: GET /api/library/thumbnail/{id}, GET /api/library/index, POST /api/library/thumbnails, bundled_library
- kind: decision
- logged: v0.6.0 · 2026-12-02
`GET /thumbnail/{id}?size=128&h=<sha256>` serves `image/png` straight from the engine's cache when `h` matches a cached file (`Cache-Control: public, max-age=31536000, immutable`), without asking the engine; otherwise it asks `library.thumbnail` (no wait) and polls every 150 ms for up to 60 s, so the service's engine lock is never held for a render, then answers 200, 503 with `Retry-After: 2` while rendering, 500 with the reason on failure, 404 for an unknown id, 422 for a bad size. `ETag: "<sha256>-<size>"` and `If-None-Match` give 304; without `h` it answers `no-cache`. `GET /index` passes `category`, `query` and `shelf` to `library.list`. `POST /thumbnails {ids, size}` queues a batch (window key by the guard). When frozen and `FORMSHOT_LIBRARY` is unset, `bundled_library()` finds the bundled library from `sys.executable` by the same places the engine checks and sets `FORMSHOT_LIBRARY` for the engine it starts, because the engine unpacked by PyInstaller sits in a temporary folder where "beside the program" finds nothing.

### app/engine_routes.py · the document's outside texture files for the window
- refers-to: app/engine_routes.py :: GET /api/engine/texture, TEXTURE_PATH_CHARS, TEXTURE_EMBEDDED
- kind: decision
- logged: v0.6.0 · 2026-12-02
The window's own engine needs the bytes of textures that live outside the project (embedded ones come in the snapshot). `GET /api/engine/texture?path=` requires the window key (no ticket); `fshot:` paths answer 400; it answers only paths in the union of the `material.program {key}` texture lists over the `scene.summary` materials (cached by `content_revision`), so it can never be used to read an arbitrary file, else 404 ("The current document samples no texture at that path"); not a regular file 404 (the reply says plainly that the file is not there, lead commit 3e69008); above 512 MiB 413. It sends `ETag: "size-mtime_ns"`, `X-Formshot-Texture-Size`, `X-Formshot-Texture-Mtime`, `Cache-Control: no-cache`, and 304 on `If-None-Match`. The imports `stat` and `pathlib.Path` sit inside this region. An engine command listing the snapshot's textures would save one `material.program` call per material per content change. Run: an allowed path 200 with its ETag, revalidation 304, `/etc/passwd` 404, `fshot:` 400, a `..` path 404, no window key 403.

### app/engine_routes.py · optional uv0 and tangent sections in the mesh block
- refers-to: app/engine_routes.py :: mesh_block, GET /api/engine/mesh/{key}
- kind: decision
- logged: v0.6.0 · 2026-12-02
`mesh_block(reply)` wraps `app.engine.mesh_bytes` (unchanged) and appends uv set 0 (2 f32 per vertex) and tangents (4 f32 per vertex) when `scene.mesh_data` gives `uv0_b64` and `tangents_b64`, signalled by bits 16 and 17 of header word 1, whose low 16 bits stay the version 1. Readers that read the prefix and ignore trailing bytes (the WebGPU mirror checks `byteLength >= need` only) keep working. The imports `base64`, `binascii` and `struct` sit inside this region (marked `noqa: E402`) so the shared import block was not touched. Checked on synthetic replies: 100 bytes with word 1 = 1; with both sections 172 bytes and word 1 = 0x30001.

### (import, CAD, hand-off, texture and library routes) · verification
- refers-to: app/routers/imports.py, cad.py, handoff.py, textures.py, library.py
- kind: verification
- logged: v0.6.0 · 2026-12-02
Each against a running service from the shared venv on its own loopback port. Imports: 403 without the window key, 200 with it (glTF plus bin byte-identical on disk), 400 for a `.py` main and for `../../x.glb`, `CON.glb` stored as `_CON.glb`, 413 for a 1.1 GB file with its partial folder removed, DELETE 403, 200, 404; scan expanded a folder to three model files. Sweep: after start a 3-day-old id folder was gone, a new one and a non-id folder stayed; at +25 h the new one went too. CAD: the fetch through the service installed occt-8.0.1 (7061 files) into a fresh cache with 34 events, 403 without the key; a patched aarch64 triple got 409; wrong hash, extra file, unrecorded link, unsafe path and a changed record were refused. Hand-offs: real FormSculpt sends and FormSurface exports produced prompts in headless Chrome, Always allow opened three, a blocked app produced none, requests without the key got 403. Textures: 403, 200 with identical bytes, `file` and `image` part names, 400 for `.py`, empty, `../../evil.png`, two files and non-multipart, 413 for 600 MB, DELETE 403, 200, 404. Library: index passthrough, ETag and 304, immutable with `h`, a miss rendered in 10.4 s then 0.005 s, 404, 422, batch 403 then 200. `python -c "import app.main"` passes. Not run: `GET /api/cad/worker?probe=true` through a running service, Windows and macOS, the frozen build.

### app/routers/textures.py · IES light profiles through the texture upload
- refers-to: app/routers/textures.py :: POST /api/textures (accepted suffixes)
- kind: decision
- logged: v0.7.0 · 2026-12-03
The Lighting page loads an IES profile in the browser window through the texture upload, which accepted images only; `.ies` is now accepted beside PNG, JPEG, HDR and EXR (lead, 9251307), and the engine's `light.load_ies` then checks and embeds the file. Run: `py_compile` on the router only.

## Denoiser download and render outputs

### app/routers/denoise.py, setup/oidn · fetching Open Image Denoise
- refers-to: app/routers/denoise.py :: RELEASE, RECORD, install, GET /api/denoise/oidn, POST /api/denoise/oidn/fetch, main; app/routers/cad.py :: FetchError, download, cache_dir, host_triple, sha256_file
- kind: decision
- logged: v0.8.0 · 2026-12-03
The engine never touches the network, so the service (and `./formshot oidn fetch`, which runs this module's `main()`) installs Intel Open Image Denoise 2.5.1 into `<user cache>/formshot/oidn/oidn-2.5.1/`, where fsh-oidn finds it. `RECORD` is a Python literal equal to the generated JSON record (made outside the repository by /home/claude/t4/targets/oidn/gen/gen_record.py from the four upstream archives and the source tarball): per target the archive name, SHA-256 and size, the folder layout, the library, how libraries find each other, the minimum OS, system libraries, and the files to unpack with their hashes (a link's hash is its target's). Targets: x86_64 Linux, arm64 and x86_64 macOS, x64 Windows; aarch64 Linux has no upstream build and is refused plainly ("has no build for this computer ... Nothing was downloaded", 409 on the route). Sources in order: `github.com/nodemode-dev/formai-binaries/releases/download/oidn-2.5.1/` (answers 404 until the owner publishes the tag; a proposed README and record are in /home/claude/t4/parts/oidn.md), then RenderKit's own release; `FORMSHOT_OIDN_RELEASE_URL` replaces both (a `file://` folder works). Only bytes matching the pinned hash and size are accepted; only recorded members are unpacked (the libraries, the CPU device, CUDA and HIP or Metal device modules, oneTBB, and the three licence files), refusing anything that is not a plain file, a link that differs from the record, an unsafe path or a hash mismatch; the finished tree must hold exactly the recorded files before `os.replace` moves it in. The SYCL device (about 33 MB) and programs, headers and CMake files are not unpacked. The cache rules are the CAD worker's (helpers imported from cad.py). `GET /api/denoise/oidn?probe=` answers `{engine: denoise.oidn_status, published, installed, cache, fetch}`; `POST /api/denoise/oidn/fetch` needs the window key, answers `started: false` while a job runs, and installs on a thread publishing `denoise.oidn` events `{state, stage (record, download, unpack, verify, done), fraction, message}` on `/api/events`. To take a new release: run the generator on the new archives, replace `RELEASE` and `RECORD`, and have the owner publish the tag. Run: a fetch into a scratch cache (formai-binaries 404 reported, upstream installed 11 files, 72,254,427 bytes, in 7.7 s); a `file://` mirror; a corrupt archive, an unknown triple, a `../evil` path and a wrong file hash each refused with nothing installed; through a service on 127.0.0.1: 403 without the key, 22 events, the engine finding the library at once and `?probe=true` reporting 2.5.1 on the CPU device. Not run: macOS and Windows (the zip path ran only through the generator).

### app/routers/output.py · finished render outputs
- refers-to: app/routers/output.py :: GET /api/output/files, GET /api/output/thumbnail, POST /api/output/open
- kind: decision
- logged: v0.8.0 · 2026-12-03
`GET /api/output/files?folder=<abs>&limit=` lists finished outputs (png, jpg, jpeg, exr, psd, tif, tiff; `.part` files skipped) newest first with a thumbnail link. `GET /api/output/thumbnail?path=<abs>&size=` answers image/png from the engine's `render.output_thumbnail` (the service has no image library, and fsh-io already decodes these formats), cached in `<user cache>/formshot/output/thumbs/<sha256 of path, size, length, mtime>.png`, newest 4000 kept. `POST /api/output/open {folder}` (window key) opens the folder in the system file browser (`xdg-open`, `open`, `explorer`). Run on 127.0.0.1: a folder listed newest first, a thumbnail 200 then served from the cache, relative folder and `/etc/passwd` 400, open 403 without the key, 200 with it (xdg-open), 404 for a missing folder. Not run: the macOS and Windows branches of open.

## ffmpeg and movies

### app/routers/video.py, app/main.py · the video router
- refers-to: app/routers/video.py :: router, status, engine_status, ffmpeg_status, ffmpeg_fetch_start, _run, _set, movie_file, movie, main; app/main.py :: include_router(video.router)
- kind: decision
- logged: v0.9.0 · 2026-12-03

`app/main.py` imports `video` with the other routers and includes `video.router` (prefix `/api/video`); the lead merged that line. `GET /api/video/ffmpeg` answers `{engine, published, installed, fetch}`: `engine` is the engine's own `video.ffmpeg` reply (where it found ffmpeg, the encoders, the formats), asked through `engine.dispatch` on a worker thread and turned into `{found: false, reason}` when the engine cannot be asked, so the window's block always has something to show; `published` and `installed` come from `ffmpeg_fetch`; `fetch` is the download job. `POST /api/video/ffmpeg/fetch` requires the window key (`window_key.require`), answers 409 with the sentence when this computer has no pinned build, answers `started: false` while a job runs, and otherwise starts one daemon thread `ffmpeg-fetch` that calls `ffmpeg_fetch.install(report)`. The job record (`state` idle, running, done or failed, `stage`, `fraction`, `message`, `release`) lives behind a lock and is published as a `video.ffmpeg` event on every stage change or every 0.25 s, so the window follows by event and polls only as a fallback; every `FetchError` and any other exception becomes a failed job with "Nothing was installed." and never an unhandled error. Nothing downloads on startup, nothing new is bound, and the engine still never touches the network: it finds the installed folder on its next encode, with `FORMSHOT_FFMPEG` first. `GET /api/video/movie?path=` serves a finished movie from an absolute path whose extension is mp4, webm, mov or gif (400 otherwise, 404 when missing) as a `FileResponse` with the right media type. `python -m app.routers.video [status|fetch]` prints the published and installed records or runs the install with a progress line per stage, exit 0, 1 on a failed fetch, 2 on a bad command. The window's ffmpeg block is the client (`src/ui/movie/ffmpeg.ts`). Verified by the video work, not rerun here: the app imported and the fetch route function ran against a fake release folder, a POST without the window key gave 403, the real pins failed on a 42-byte fake with "ffmpeg-x86_64-unknown-linux-gnu is 42 bytes, the record says 383392. Nothing was installed." and left the family folder empty, and `python -m compileall backend/app` passed. Not verified: a real download from GitHub, Windows or macOS data folders. The `/movie` route is not called by the window in this tree (no `/api/video/movie` string in `frontend/src`).

### app/ffmpeg_fetch.py · the family ffmpeg pins and the checked install
- refers-to: app/ffmpeg_fetch.py :: RELEASE, FFMPEG, LICENCE, SOURCE_URL, SOURCE_SHA256, BASES, MIRROR_ENV, DOCUMENTS, FILES, pins, sources, expected, verify, unpack, install, installed, published; app/routers/cad.py :: FetchError, download, host_triple, sha256_file
- kind: decision
- logged: v0.9.0 · 2026-12-03

The Form family's LGPL ffmpeg 7.1.5 (release `7.1.5-2`, licence LGPL-2.1-or-later, source tarball URL and SHA-256 recorded) is pinned in the module the way OIDN is pinned in `denoise.py`: `FILES` holds, for each of four targets (aarch64 and x86_64 macOS, x86_64 Linux, x86_64 Windows), every file of the build with its SHA-256 and size (the ffmpeg and ffprobe programs and the shared libraries under `lib-<triple>/`), and `DOCUMENTS` holds the SHA-256 of the LGPL text and the third-party notices. The values were copied from `formai-binaries`' `ffmpeg-licence.json` by a one-off print and written into the file by hand. `install` works in a hidden `.formshot-fetch-*` folder inside `<data>/formcut-binaries` (stale ones older than an hour are removed), downloads `ffmpeg-lgpl-<release>-<triple>.tar.gz` with `cad.download` from the sources in order (formai-binaries, then formcut-binaries, release tag `ffmpeg-<release>`), unpacks with `tarfile` and `filter="data"`, checks that each recorded file is a plain file (no symlink), has the recorded size and the recorded SHA-256 (`verify`, run on the unpacked tree and again on the staged copy), refuses unsafe paths in the record (`safe_rel`), marks programs executable, and only then renames the staged tree to `<data>/formcut-binaries/ffmpeg-<release>`, moving an older install aside first; any mismatch ends with "Nothing was installed." and the next source is tried, with the reasons joined if all fail. The folder is named exactly as the other Form apps name theirs and `data_dir()` matches each platform's data folder, so a build another Form app downloaded is used and one FormShot downloads is shared, and the engine's lookup (`video/find.rs`) reads the same path. `FORMCUT_FFMPEG_RELEASE` points the sources at a folder or URL for checks and mirrors. `published()` gives the window the release, licence, source, the archive name, sources, file count and total bytes (or `available: false` with the reason for a computer with no build); `installed()` gives the folder, program path, whether it is present and other installed releases. Run by the video work against a fake release: with the pins patched to the fake files but one SHA-256 wrong the install was refused and nothing was installed; with all pins matching the tree was installed and the engine's `video.ffmpeg` found it as `source: family, release 7.1.5-2`. Not run: the real release archive, whose pins are only as good as the copied record.

## Verification

### (service) · run in this workspace
- refers-to: app/main.py :: (app)
- kind: verification
- logged: v0.2.0 · 2026-12-02
Venv at /home/claude/targets/backend/venv; requirements.txt installed cleanly; uvicorn on 127.0.0.1:8300. `GET /api/health` 200 with name formshot, version 0.2.0, contract 2.2.1; `GET /api/engine/catalogue` 503 with the not-built sentence. Window key claimed once, refused a second time (409); a POST without the key 403; a foreign Host or Origin 403. Project create, file save (a non-ZIP refused with 400), list, trash, restore, library counts, settings filter (a bad ui key dropped). Terminal open and socket echo; a wrong key closed with 4403. `agents.status` found Claude Code 2.1.334. Consent: with the window's event stream open, an outside `/api/agent` call raised a request, `once` released it, and the call then got the engine's 503. With a stand-in JSON-lines engine outside the repo: catalogue, dispatch, an error mapped to 422, render start, status and stop, a real PNG frame, read-only agent calls skipping consent, MCP tools/list and tools/call, SIGTERM stopping the service and its child. Not verified: the fsh_py transport, Windows and macOS, the frozen build, a real Claude Code or Chat tab, Codex, Cursor and Antigravity tabs.

## Preferences files

### app/agent/cmd_prefs.py · prefs.write_file and prefs.read_file
- refers-to: app/agent/cmd_prefs.py :: FILE_LIMIT, _file, write_file, read_file
- kind: decision
- logged: v0.11.0 · 2026-12-04

The window's Export Preferences and Import Preferences (`docs/PREFERENCES.md`) pick a path with the desktop app's native save and open panels, but the page cannot write or read a file itself and the Tauri shell has no file-system plugin, so the service does it: `prefs.write_file {path, text}` writes UTF-8 text through a `.part` file and a rename, `prefs.read_file {path}` answers `{path, text}`. Both accept only an absolute path ending in `.json` and at most 1 MB (`FILE_LIMIT`), and turn `OSError` and undecodable bytes into a `CommandError` with the file's name (404 for a read). They are bus commands, so `/api/commands/*` already requires the window key and refuses agent tabs, and like every `prefs.*` command they never reach MCP. The browser path of the same features uses a download and a file input and does not call them. Preferences the service keeps for the window (`settings.json`: autosave, author, the three program paths, the `render` object; `prefs.json`: the Claude Code program, folder and first message, the external editor) all have rows in the window's table; `agents` (the outside agents permission) is left out of it on purpose, and `locale`, `theme`, `units`, `defaultTemplate` and `reduceMotion`, which `settings.clean` accepts, are not read by the window. Run: through `commands.dispatch` in the service's venv, a write then a read of a scratch `.json` file round-tripped; a relative path, a `.txt` path and a 1 MB plus one byte text were refused, and a missing file answered 404. The window's export and import ran against the service on 127.0.0.1:8314 in a browser (download and file input), not on the desktop. Not run: the desktop panels in Tauri, Windows paths.

## Exchange routes

### app/routers/exchange.py · export folders and their downloads for the browser window
- refers-to: app/routers/exchange.py :: root, sweep, folder_for, target, hidden, pack, download_name, create_export, delete_export, download
- kind: decision
- logged: v0.12.0 · 2026-12-04
A browser window cannot name a path on the service's machine, so `POST /api/exchange/exports` (window key) makes `<projects>/.exports/<16 hex>/` and answers its absolute path; the window hands that path (plus a file or folder name) to `export.model`, `export.web` or `export.spin`. `GET /api/exchange/exports/{id}/download?path=&zip=&name=` takes the window key or a one-use ticket (`window_key.held_or_ticket`, as image and stream GETs do, so an anchor can stream a large file to the browser's downloads), resolves `path` inside that export folder (`..` refused, anything resolving outside, a link out included, refused with 400, missing 404), and answers a file as it is or, with `zip` or for a folder, a ZIP written in a thread to a temporary file beside the export folders and deleted once sent (stored for PNG, JPEG, ZIP, USDZ, GLB and WebP, deflated otherwise). A folder's ZIP holds the folder by name; the whole export (empty `path`) holds its contents. Names starting with a dot or ending in `.part` (the spin export's staging folder, part files) are never served or zipped. `DELETE /api/exchange/exports/{id}` (window key) removes a failed or cancelled export. Export folders older than 24 hours are swept whenever a new one is made, with the import router's `newest`; no second timer.

### app/routers/exchange.py · material uploads
- refers-to: app/routers/exchange.py :: MATERIAL_SUFFIXES, MaterialUpload, upload_materials; app/routers/imports.py :: Upload, receive, clean_name (reused, unchanged)
- kind: decision
- logged: v0.12.0 · 2026-12-04
The model upload refuses `.mtlx` and `.zip` as a main file and has no main for a folder of maps, so `POST /api/exchange/materials` (window key) takes any number of parts named `files` with nested names (a dropped folder keeps its layout, at most the import's depth of 4 and 256 files), each a `.mtlx`, `.zip`, `.json` (set sizes) or map image, through the import's own streaming parser and name cleaning (`MaterialUpload` overrides only `begin`). It writes into `<projects>/.imports/<id>/`, so the import's hourly sweep and `DELETE /api/imports/{id}` clean it up, and answers `{id, folder, files, bytes}`; the window probes the main file, the single file or the shared top folder.

### app/routers/exchange.py, app/project_library.py · what ran
- refers-to: app/routers/exchange.py; app/project_library.py :: MESH_SUFFIXES, MESH_WORDS
- kind: verification
- logged: v0.12.0 · 2026-12-04
`MESH_SUFFIXES` and `MESH_WORDS` gained `.3dm` and `.ifc` (the USD suffixes were already there), which the import upload and folder scan read. `python -m py_compile` on both files and `import app.main` clean. Against the service on 127.0.0.1:8331 with curl: create, delete and the material upload answer 403 without the window key; a download without key or ticket 403, with a ticket 200 (the file, `model/obj`), with the key 200; a folder as ZIP held `site/index.html` and `site/images/a.jpg`, the whole export held the file and the folder; `../../x` 400, a link to /etc inside the folder 400, a dot-named staging file 404, an unknown path 404; a material upload of two nested maps 200 with `set/...` names, a `.txt` 400, a name climbing out 400; no temporary ZIP was left after the downloads. The browser window then exported every model format, a web configurator and a spin viewer through these routes and downloaded them (see `frontend/HASHOUT_LOG.md`, Exchange in the window). Not run: Windows paths, a download interrupted halfway.

## Headless service

### app/agent/paths.py, app/main.py · a service without its window
- refers-to: app/agent/paths.py :: headless, home, formshot_dir, output_dir, allowed, library, refusal, prepare, FILE_DEFAULTS, FOLDER_DEFAULTS; app/main.py :: health, frontend_files, agent
- kind: decision
- logged: v0.13.0 · 2026-12-05
`FORMSHOT_HEADLESS=1` (or `FSH_HEADLESS`, through `config.env`) makes the service headless: `/api/health` answers `headless: true` and `frontend_files` answers 404 for every path, so no window can be served from it. `paths.headless()` is the one test, so the scripting channel's discovery file and the MCP endpoint read the same flag. `<home>` is `FORMSHOT_HOME` else the user's home (contract A's rule), and `output_dir()` makes `<home>/.formshot/agent-output` with mode 0700 and resets the mode of both folders on every call, since a folder made earlier by another part may have been made 0755. The allowed folders are the projects folder, the output folder, `tempfile.gettempdir()`, `FORMSHOT_AGENT_PATHS` split on `os.pathsep`, and the library folders: built-in studio presets are applied by file path (`studio.apply {preset: "<library>/studios/x.json"}`, the path `studio.list` gives), so without the library an agent could not apply a studio at all. Those folders come from the engine's own `studio.list` (`library` and the parent of `user_folder`), asked once and kept, because only the engine knows where it found its library (`FORMSHOT_LIBRARY`, beside the program, or above it). Every candidate and every checked path goes through `os.path.realpath`, so a link inside an allowed folder that points out of it is refused. The keys checked were found by walking every catalogue schema at 0.12.0: `path`, `folder`, `out`, `project` and `preset` string values at any depth, `config` under `ocio`, and the config part of `ocio:` tone map strings; nothing else names a file. Relative paths are refused rather than resolved, because the engine resolves some against the document's folder (`light.ies_info`, `studio.capture`), which the service does not know; `fshot:` project members pass. `prepare` fills a missing target of the writing commands into the output folder with a time stamp and a free suffix, using `format` as the extension when it is a plain word; folder renders share the output folder (their names come from the job's template), while frame sequences, web pages and spin viewers get a fresh folder each since they write many files.

### app/agent/consent.py, app/settings.py · consent when no window can ask
- refers-to: app/agent/consent.py :: permit, outside, HEADLESS_REFUSED; app/settings.py :: HEADLESS, MCP_PROFILE, SCRIPTING, read, clean, headless_choice, mcp_profile, scripting_enabled; app/main.py :: agent
- kind: decision
- logged: v0.13.0 · 2026-12-05
The three settings of contract B are flat keys with a dot in `settings.json` (`agents.headless`, `agents.mcp_profile`, `scripting.enabled`), because `agents` is already the consent choice string and cannot hold an object; `read()` fills their defaults (allow, standard, true) and `clean()` refuses other values with 400 so a bad Preferences row cannot store one. `permit` keeps its order: `blocked` refuses, `allowed` passes, and only then does a headless service answer from `agents.headless` (allow passes, refuse gives `HEADLESS_REFUSED`) where a window service would look for a live window; so a window-attached service behaves exactly as before. `outside(agent, name, args, tab)` is the whole gate for engine commands from outside: `blocked` first, then in a headless service `paths.prepare` and `paths.refusal` for every command, read-only ones too (a read can leak a file), then read-only commands and tab tokens pass and the rest go to `permit`. It returns the arguments to dispatch with the refusal, so a filled-in render target reaches the engine. `/api/agent` now calls it for engine targets; the window target keeps its old branch (blocked, then a prompt unless a tab token). `routers/mcp.py` belongs to the MCP tools work; its `call_tool` still calls `permit` directly, which gives the headless consent but not the folder rule until it calls `outside` instead.

### Headless service · what ran
- refers-to: app/agent/paths.py; app/agent/consent.py; app/settings.py; app/main.py
- kind: verification
- logged: v0.13.0 · 2026-12-05
With the base13 release engine, `HOME` and the data folder under the run folder, on 127.0.0.1:8341 (curl to `/api/agent`): headless health answered `headless: true` and `GET /` 404; `file.open` of a GLB in /tmp ran; the same file in a scratch folder, a relative path, `import.probe /etc/passwd` (read-only), a link in /tmp pointing at the scratch folder, `render.still` with an `ocio:/etc/config.ocio` tone map, `image.set` with an `ocio.config` outside and `studio.apply` with a preset outside were each refused with the sentence naming the folders; `studio.apply` of the built-in `dark-hero.json` by path ran; `render.still`, `export.model {format: obj}` and `render.queue_add` without targets wrote `render-<time>.png`, `model-<time>.obj` (with its MTL) and the queue job's picture into `agent-output`, made 0700; `file.save` into the projects folder ran. With `FORMSHOT_AGENT_PATHS` naming the scratch folder, the refused probe ran. Settings: without the window key 403, `agents.headless: maybe` 400, `refuse` then made `camera.frame` refused and `scene.summary` still run, `allow` let `camera.frame` run again. Window mode (no `FORMSHOT_HEADLESS`): health `headless: false`, `GET /` 200, an outside change refused with the no-window sentence, a read-only probe of a file outside every allowed folder still ran, and with the event stream open a change raised a request that `once` released. Through `./formshot mcp` (see the setup log) the MCP path ran headless with consent from `agents.headless`. `python -m compileall backend/app` clean. Not run: Windows and macOS paths, the frozen sidecar, a library outside the repository.

## Scripting channel

### app/scripting/channel.py, app/scripting/discovery.py · the socket and its discovery file
- refers-to: app/scripting/channel.py :: Channel.start, Channel.stop, Channel.accept, Connection.next_line, Connection.read_loop, Connection.pump, Channel.handle, enabled; app/scripting/discovery.py :: home, write, remove_own; app/scripting/__init__.py :: lifespan, endpoint, scripting_status
- kind: decision
- logged: v0.13.0 · 2026-12-05

Contract A of the agents phase (`docs/SCRIPTING.md`). `asyncio.start_server` on 127.0.0.1 port 0 inside the service's own loop, started from the package's lifespan after the agent bus has bound its loop; no thread of its own. The discovery file is written through a `.part` file opened 0600 and `os.replace`, in `<home>/.formshot` made and chmodded 0700, where `<home>` is `FORMSHOT_HOME` or `Path.home()`; `remove_own` deletes it at shutdown only when its pid and token are still this process's (`secrets.compare_digest`), so a second service that started later keeps its file. The token is `secrets.token_hex(32)` per start, compared with `hmac.compare_digest`. `enabled` reads `FORMSHOT_SCRIPTING` (also `FSH_SCRIPTING` through `config.env`) and the setting `scripting.enabled`, accepting both a `scripting` object with `enabled` and a flat `scripting.enabled` key, since the headless builder owns how settings.py stores it. Each connection has one writer task draining an asyncio queue (replies and events never interleave inside a line) and one asyncio task per request, at most 256 in flight, so replies come back in completion order. Lines are split by `next_line` over the connection's own buffer rather than `StreamReader.readline`, whose limit overrun leaves the stream misaligned: a line over 64 MiB is discarded up to its newline (at most 1 GiB skipped, then the connection closes) and answered `too_large` with id null while the connection stays open. A bad or missing token and a non-object line close the connection after one reply (nothing proves the sender); a missing id only answers `bad_request`. `consent.blocked()` is checked per request, so changing the setting takes effect at once. The client name from `hello` decides the traffic source: a name starting `plugin` or the capability `plugin` is `plugin`, else `script`; link ops are always `link`. That convention is ours, not the brief's, and the plugin host and Python client need to follow it. `GET /api/scripting` (window key) answers `describe()` without the token; `endpoint()` hands the plugin host the port and token for a child's environment.

### app/scripting/channel.py · command, batch, guide and link ops
- refers-to: app/scripting/channel.py :: Channel.command, Channel.batch, run_batch, Channel.after_batch, Channel.guide, Channel.link, LINK_COMMANDS, engine_refusal, result_refusal, Channel.traffic
- kind: decision
- logged: v0.13.0 · 2026-12-05

`command` and changing link ops go through `engine.dispatch_outside` with the source, so the window gets its usual change events with `source` script, plugin or link; read-only ones (by the catalogue's `readOnlyHint`, and `link.hello`, `link.status`) go through `engine.dispatch` and publish no traffic. Names the catalogue lacks are refused as `unknown_command` before the engine is asked for `command` and `batch`; `guide` and the link ops are forwarded as they are, so a newer engine answers them without a service change. `run_batch` holds `engine.lock` for the whole batch and calls the transport directly (`engine._connect()`), so no window or agent command lands inside the group; it opens `history.begin_group` with the label, stops at the first engine error or `ok: false` result, then `history.abandon_group` (which reverts and closes, one engine call) or `history.end_group`. Observed events and the window's change events (one per kind) are published after the lock is released, because `engine.read_only` and the catalogue take the same non-reentrant lock. The engine bridge's `EngineError` carries no code (`Process.dispatch` keeps only the message), so `engine_refusal` uses an attribute `code` when one appears, `unknown_command` for the engine's "unknown command" sentence, the HTTP-like status (502, 503, 504) otherwise, else `command_failed`. Asked of the lead: `app/engine.py` `Process.dispatch` could raise `EngineError` with the engine's `error.code` kept as an attribute, which this code then passes on unchanged. Requests that need the engine still wait for each other because `Engine` runs one command at a time; out-of-order answers matter for `hello`, `events` and `catalogue` (served from the observer's cached catalogue) during a long command.

### app/scripting/observe.py · document events from the engine bridge
- refers-to: app/scripting/observe.py :: install, uninstall, _dispatch, _dispatch_meta, _dispatch_outside, SOURCE, classify, _track_queue, _track_imports, _track_preview, pending, poll_once, listen, catalogue
- kind: decision
- logged: v0.13.0 · 2026-12-05

The window's own commands reach the engine through `/api/engine/dispatch` without publishing anything, so bus events alone cannot say "selection changed" or "saved" for every client. With the channel on, `install` replaces the `engine` singleton's `dispatch`, `dispatch_meta` and `dispatch_outside` with instance attributes that call the originals (`dispatch` goes through `dispatch_meta` to get the meta atomically) and then `observe`; `uninstall` deletes the attributes at shutdown, and the class code in `app/engine.py` is untouched. `dispatch_outside` sets the context variable `SOURCE`, which `run_in_threadpool` copies into the worker thread, so events carry `window` unless an outside caller named itself. `classify` turns a command and its result into events: `file.open`, `file.new`, `file.recover` opened; `file.import`, `file.reimport`, a finished `import.start` job imported; `file.save` saved; `render.still`, a queue job reaching done or failed, a preview reaching converged after running render_finished; any changing command with a `selection` list selection; a rising `content_revision` in meta document_changed (or a non-`none` change when the transport carries no meta). Queue jobs, import jobs and preview renders end on their own, so the channel's poller asks `render.queue_list`, `import.status` or `render.status` once a second, only while a connection is subscribed to render_finished or imported (or a second in-process listener exists) and such work is under way. `preparing: true` from `render.start` counts as running, because a large scene answers `render.start` before its first pass. Asked of the lead: a hook in `Engine.dispatch_meta` calling registered observers would let `install` go.

### app/scripting · what ran
- refers-to: app/scripting/*.py
- kind: verification
- logged: v0.13.0 · 2026-12-05

Service from this tree on 127.0.0.1:8342, `FORMSHOT_ENGINE` the base13 release engine (263 commands, no guide or link groups), `HOME` and data under the builder's run folder. The discovery file appeared 0600 in a 0700 folder with protocol 1, the port, a 64-digit token, pid, 0.12.0, headless false; with `FORMSHOT_HEADLESS=1` headless true; with `FORMSHOT_HOME` set it went there; with `FORMSHOT_SCRIPTING=0` or `{"scripting": {"enabled": false}}` in settings.json no file was written and `/api/scripting` gave the reason; after SIGTERM the file was gone, and a file rewritten with another pid was left in place. A scratch client passed 43 of 43 checks: a wrong token and a missing token each got `unauthorized` and EOF; hello; catalogue; subscribe and an unknown event refused; unknown op; a missing id answered with id null on an open connection; opened, document_changed, selection, saved events; an engine error as `command_failed`; a two-rename batch undone by one `history.undo`; a batch failing at entry 1 answered with `index: 1` and its first rename reverted; a batch with an unknown command refused before running; `hello` and `catalogue` answered before a 200 by 120 `render.still` sent earlier on the same connection; render_finished for a still, a queue job (files listed) and a preview (both polled); imported for an `import.start` job (polled); `agent.traffic` on `/api/events` with sources script, plugin (client `plugin:colourways`) and link, the batch's label, none for read-only commands, and `scene.changed` with source script; `/api/scripting` listed the clients without the token; consent `blocked` answered `blocked`, back to `ask` the channel ran without a prompt; a 65 MiB line answered `too_large` with the connection still usable, and a line just under 64 MiB was read. Window-made `file.new`, `selection.set` and `file.save` through `/api/engine/dispatch` reached a subscribed client as opened, document_changed, selection and saved with source window. Forwarding of `guide` and the four link ops was checked in a scratch launcher that pointed them at existing commands (`render.devices`, `render.status`, `render.passes`, `scene.rename`, `selection.set`): arguments given as top-level fields and as `args` reached the engine unchanged (`scene.rename` refused the forwarded `label`), and against the real catalogue all five answer `unknown_command`. Not run: the real `help.guide` and `link.*` commands (not in this engine), the fsh_py transport, Windows and macOS (file modes, `Path.home()`), the Python client and plugins of the other builders.

## MCP tool profiles

### app/mcptools/profiles.py, app/routers/mcp.py · three profiles over one endpoint
- refers-to: app/mcptools/profiles.py :: choose, catalogue_tool, restricted_refusal; app/routers/mcp.py :: tools, mcp
- kind: decision
- logged: v0.13.0 · 2026-12-05
Contract C of P18. `full` keeps the old list (every catalogue command under its dotted name) and adds the curated tools; `standard` is the curated tools plus every read-only catalogue command; `restricted` drops `formshot_run`, `formshot_import`, `formshot_save_as`, `formshot_export`, the `path` of `formshot_render` (from the schema as well, through `Tool.caller_paths`) and every read-only catalogue command whose schema has a path-like key (`PATH_KEYS`). The profile is read per request from `x-formshot-mcp-profile`, then `?profile=`; without either, an agent tab (it carries `x-formshot-tab`) keeps `full` so the dock's agents and the rendering skill's dotted names work as before, and an outside agent gets the flat setting key `agents.mcp_profile` (the headless builder's store) or `standard`. An unknown name answers -32602 with HTTP 400 for every method, before the notification shortcut, so a misconfigured bridge fails at `initialize`. In a restricted batch each command is checked before anything runs: denied prefixes (file, document, export, import, handoff, video, prefs), library, template, graph-setup and studio writes, `render.set_device`, any command whose schema takes a path, and any argument tree carrying a path-like key with a string or an `ocio:` string (the OCIO config is a caller-chosen file read). `studio.apply` with a string preset passes only when the string is a path `studio.list` gives. `formshot_open` stays in restricted, confined to the projects folder, the agent output folder and the temporary folder, because the phase's restricted agent still needs to open what it saved.

### app/mcptools/curated.py · the formshot_* tools
- refers-to: app/mcptools/curated.py :: Tool, check, needs_consent, run, grouped, condensed, look, render, camera_set, studio_apply, library_apply, batch
- kind: decision
- logged: v0.13.0 · 2026-12-05
Each tool is a `Tool` registered by the `tool` decorator with a closed schema, annotations (`readOnlyHint`, `destructiveHint`, `idempotentHint`, `openWorldHint` false) and an async handler over `engine.dispatch` (reads, no change event) or `engine.dispatch_outside(..., "mcp")` (changes, so the window refreshes as before). `check` refuses unknown, missing and wrongly typed arguments before consent is asked. Consent stays in `consent.permit`, once per tool call; read-only tools never ask, and `formshot_run` and `formshot_batch` ask only when a carried command is not read-only by the catalogue. `formshot_look` renders with `render.still` into a temporary folder at most 768 pixels on the long side (default 512 at 8 samples, the document's aspect) rather than the progressive viewport job, so it never disturbs the window's preview; it is marked read-only for that reason although `render.still` is not. `formshot_render` queues through `render.queue_add` and polls `render.queue_list` every 0.5 s with the engine lock free between polls, so a long render never blocks other tools; at the timeout it answers the running jobs instead of an error, and the picture is `render.output_thumbnail` at 768. The engine's `studio.apply` takes a file path, so `formshot_studio_apply` resolves an id or name through `studio.list`. `formshot_camera_set` places a named view at four bounding radii along a fixed direction (front is +Z, the studio presets' front) and lets `view.frame` set the distance; all its steps and a tinted `formshot_library_apply` run inside `history.begin_group`/`end_group`, with `history.abandon_group` on a failure, which is also how a failing `formshot_batch` undoes what ran. The tint converts `#rrggbb` (display sRGB) to linear and then to ACEScg with the Bradford-adapted matrix, into `scene.set_part_colour`. `formshot_guide` checks the catalogue for `help.guide` and, when it is missing, answers a plain sentence pointing at the other reading tools, not an error.

### app/mcptools/places.py · the agent output folder
- refers-to: app/mcptools/places.py :: home, agent_output, roots, free
- kind: decision
- logged: v0.13.0 · 2026-12-05
`<home>/.formshot/agent-output` with `<home>` from `FORMSHOT_HOME` or the user's home, both folders made 0700, as contract B names it. The headless builder's `app/agent/paths.py` defines the same folder for consent; when both land, `places.agent_output` can call it instead. Files written there by default take the document's title through `stem` and never replace a file (`free` adds `_2`, `_3`); a never-saved document saved by `formshot_save` goes there too and the path becomes its own.

### app/routers/mcp.py · agent.traffic
- refers-to: app/routers/mcp.py :: mcp (tools/call branch)
- kind: decision
- logged: v0.13.0 · 2026-12-05
Every `tools/call`, read or change, success or failure (a tool outside the profile included), publishes `agent.traffic {source: "mcp", client, name, ok, ms, label?}` on the bus for the console (contract F); `client` is `x-formshot-agent` or `mcp`, `label` the batch label carried back through `Context.notes`. The older `agent.activity` event for tab calls is unchanged.

### app/mcptools/, app/routers/mcp.py · what ran
- refers-to: app/mcptools/*.py; app/routers/mcp.py; ../docs/MCP.md
- kind: verification
- logged: v0.13.0 · 2026-12-05
`py_compile` clean. The service on 127.0.0.1:8343 with the base13 release engine, no window, `agents: allowed`, `FORMSHOT_LIBRARY` at the tree's library, driven by a scratch JSON-RPC client over HTTP. Phase exit with MCP tools only: `formshot_guide` (plain answer, this engine has no guide), `formshot_open` of a three-part glTF sample (Lantern), `formshot_nodes`, `formshot_look` (384 by 216, 8 samples, a PNG image part, 15 to 23 s on the shared CPU), `formshot_library_search`, `formshot_library_apply` twice (one tinted `#c0392b`), `formshot_studio_list`, `formshot_studio_apply dark-hero`, `formshot_camera_set {view: three_quarter, focal_length_mm: 70}`, `formshot_look` (512 by 341), `formshot_render` 480 by 480 at 16 samples into the agent output folder (33 s, the file and a downscaled image returned), `formshot_queue`, `formshot_scene`. Tool counts: standard 88 (25 curated), full 288, restricted 77 (21 curated); `?profile=` and the header agree; `bogus` and `Wide` answered 400 with -32602; the setting `agents.mcp_profile: restricted` gave 77 without a header. Also ran: command help with close names, materials list and one material, select, frame, a batch as one undo step then undo and redo, a failing batch undone with its index, `formshot_run`, unknown argument, missing and wrongly typed argument errors, save of a never-saved document into the agent output folder then to its own path, save_as (a relative path refused), model export glb and obj, a picture export with its image, import, camera by a wrong name, a camera view, a studio by name and an unknown studio, a render at a 2 s timeout answered as running then cancelled by `formshot_stop`, a dotted tool outside standard refused, the modern protocol listing with `resultType` and cache hints. Restricted: a render path, an open outside the roots, a batch with `render.queue_add`, with an OCIO config, with `file.save` and with an unlisted studio file all refused; a batch with a listed studio file, a render into the agent output folder and an open of a saved project ran. Consent: with `ask` and no window a change was refused with the no-window sentence while reads ran; `blocked` refused a read tool; with the window's event stream open and `once` answered, open and batch ran after `consent.asked`, and `agent.traffic` arrived for open, scene, the batch (with its label) and a refused call (`ok` false). With the guide builder's engine copied to scratch, `formshot_guide` listed 12 pages, gave `rules` with its examples and passed an unknown page's error through. Not run: `./formshot mcp` over stdio (the headless builder's bridge), a headless service with `agents.headless`, a tab token, the GPU, Windows and macOS.

## Plugins

### app/plugins/ · one process per plugin, threads not asyncio
- refers-to: app/plugins/host.py :: Process, Plugin, Registry, registry; app/plugins/__init__.py :: lifespan
- kind: decision
- logged: v0.13.0 · 2026-12-05
Each enabled plugin with code is a `subprocess.Popen` of `python3 -I python/formshot/plugin_host.py <folder>` with three daemon threads (a writer draining an outbox queue, a stdout reader, a stderr reader), because asyncio subprocesses need the proactor loop on Windows and a bus listener (`events.listen`, called on whatever thread publishes) must never block on a full pipe: it only puts on the outbox. The program is `FORMSHOT_PLUGIN_PYTHON`, else `python3` or `python` on the path, else the service's own interpreter when not frozen. The working folder is the plugin's data folder; the environment is the service's plus `FORMSHOT_PLUGIN_ID`, `FORMSHOT_PLUGIN_DATA` and, read fresh at each start from `<home>/.formshot/scripting.json` when it parses, `FORMSHOT_SCRIPTING_PORT` and `FORMSHOT_SCRIPTING_TOKEN` (stale values in the service's own environment are dropped first). The scripting lifespan is entered before this one in `main.py`, so the discovery file is there when plugins boot. Stopping closes the input, waits 3 s, terminates, waits 3 s, kills; the lifespan's exit stops every plugin in a thread. A process that ends without being stopped is `crashed` with its exit code and is not restarted on its own: a plugin that crashes at start would otherwise loop, and the window has Restart. States and log lines (deque of 500 per plugin, each line cut at 4000 characters) are published as `plugin.state` and `plugin.log`.

### app/plugins/manifest.py · strict manifest, paths resolved
- refers-to: app/plugins/manifest.py :: check, inside, _field, initial
- kind: decision
- logged: v0.13.0 · 2026-12-05
Unknown keys anywhere in `plugin.json` are refused (as engine commands refuse unknown arguments), so a misspelt `comands` is an error the author sees in the list instead of a plugin with no commands. `inside` refuses absolute paths, drive letters, backslashes and `..` parts, then resolves the path with links followed and requires it under the resolved plugin folder: a `materials` folder that is a link to `/tmp` is refused the same way as `../outside.py`. A user plugin whose manifest fails is listed with state `refused` and the sentence, under its folder's name. Commands, panels and events without `main` are refused, and a plugin with neither `main` nor `materials` is refused. `plugin_host.py` checks `main` again on its own before running anything, so a manifest changed between the service's check and the start runs nothing.

### app/plugins/routes.py · consent for code through the existing prompt
- refers-to: app/plugins/routes.py :: _ask, _await, _withdraw, enable; app/agent/consent.py :: _waiting, public, answer (read, unchanged)
- kind: decision
- logged: v0.13.0 · 2026-12-05
Contract E says the window answers through the existing consent routes, and `consent.permit` asks only when the outside agents choice is `ask` and refuses with no window, which is the wrong rule for a person enabling a plugin in the window. So the host puts its own request into `consent._waiting` in the same shape (`agent` "Plugin <name>", `offers` deny and once, `always` "none") and publishes `consent.asked`; `POST /api/agent/consent/{id}` answers it unchanged. `answer` still accepts `always` for any request and then sets the agents choice to allowed; the window should offer only what `offers` lists. A yes stores the SHA-256 over the plugin's `.py` files and `plugin.json` as `granted` in `<home>/.formshot/plugin-state.json` (0600): restarts and service starts need no new prompt, changed code (an edit, a reinstall with other code) disables the plugin until it is enabled and allowed again, and the hash is taken again after the answer so code changed during the prompt is not run. `blocked` in the agents choice refuses plugins with code (403 and state `refused`), since they use the scripting channel that the choice also closes. No answer within `consent.ASK_SECONDS` leaves the plugin stopped; disable or remove withdraws an open prompt.

### app/plugins/materials.py · packs become user presets
- refers-to: app/plugins/materials.py :: install, remove, collect; app/plugins/routes.py :: _materials_on, _materials_off
- kind: decision
- logged: v0.13.0 · 2026-12-05
The engine reads built-in presets from one library root and the user's from `<user data>/formshot/library/materials/<category>/`, and knows no third place; this slice changes no Rust. So enabling a pack copies each preset JSON (at most 500, 1 MB each, links skipped) into the user folder as `user/<plugin id>-<slug>` with its `id` rewritten, then asks the engine for `library.get` of each and removes any it refuses, logging the reason. The record (file, id, SHA-256 of what was written) lives in the state file; disable, remove and a reinstall delete only files still equal to what the plugin wrote, and never overwrite a user preset of the same name. The user data folder is found by the engine's rules (`FORMSHOT_USER_DATA`, `%APPDATA%`, `~/Library/Application Support`, `$XDG_DATA_HOME`, `~/.local/share`). A later engine with plugin shelves can replace this without a change to the format.

### app/plugins/routes.py · installs
- refers-to: app/plugins/routes.py :: ZipUpload, _unzip, _install_staged, _place, _install_template, _install_example; app/routers/imports.py :: Upload, receive (reused, unchanged)
- kind: decision
- logged: v0.13.0 · 2026-12-05
A ZIP comes through the import's streaming parser with a subclass that takes one `.zip` part (64 MB) into `<plugins>/.staging-<hex>/` (dot folders are never listed). Unpacking refuses more than 4000 entries or 256 MB, any entry with a backslash, a leading slash, a drive or a `..` part, and any link entry (from the Unix mode in `external_attr`); `__MACOSX` is skipped. The manifest is checked in the staging folder, which is then renamed into place; an installed plugin of the same id is stopped and moved aside first, then kept running if its code hash is still the allowed one. Template installs copy `plugins/template/` and set `id` and a name from it; example installs copy `plugins/<id>/` and mark `origin: example` in the state so the list still says `source: example`. Copies skip links, dot files and `__pycache__`. Remove keeps `<home>/.formshot/plugin-data/<id>/`.

### python/formshot/plugin.py · the author API and a small private client
- refers-to: python/formshot/plugin.py :: Plugin, Message, _Channel, _take_stdio, _Printed; python/formshot/plugin_host.py :: main
- kind: decision
- logged: v0.13.0 · 2026-12-05
`plugin_host.py` adds `python/` and the plugin folder to the path itself (`-I` drops the script folder and `PYTHON*` variables), turns off bytecode files so plugin folders stay as installed (their code hash too), and moves the protocol to private copies of descriptors 0 and 1: descriptor 1 then points at standard error and 0 at the null device, `print` becomes `info` log lines, so a stray print or a C library writing to standard output cannot break the protocol. It reads the start message before running `main`, so `Plugin()` at module level already knows its manifest and data folder; a plugin that never calls `run()` is run after its module returns. Messages are handled one at a time on the main thread in arrival order. `p.client` uses `formshot.client.Client(port=, token=, name="plugin:<id>")` when the pyclient module is there and otherwise `_Channel`, about 50 lines that speak contract A for `hello`, `command`, `batch`, `catalogue` and `guide` only; the lead can delete `_Channel` once `client.py` is merged, nothing else refers to it.

### app/plugins/ · what ran
- refers-to: app/plugins/*.py; python/formshot/plugin.py; python/formshot/plugin_host.py
- kind: verification
- logged: v0.13.0 · 2026-12-05
`python -m compileall backend/app python/formshot` clean. The service from this tree on 127.0.0.1:8346 with `HOME`, `FORMSHOT_USER_DATA` and `FORMSHOT_PLUGIN_EXAMPLES` in a run folder, the base13 release engine, and a stand-in scripting channel in scratch that wrote the discovery file and echoed commands (the real channel was not merged). With curl and urllib: every route 403 without the window key. Listing: a plugin with `main: "../outside.py"`, one with `main: "/etc/passwd"` and one whose `materials` is a link to `/tmp` were all `refused` with their sentence, and `plugin_host.py` run by hand on the first refused to run it (exit 2). A materials-only plugin enabled with no prompt, its preset became `user/mats-only-ano-black` and the engine's `library.get` accepted it; disable removed the file. A code plugin: enable answered `needs_permission` with a request id that `GET /api/agent/consent` listed; `deny` made it `refused`; enabling again and `once` started it (`running` after `ready`); its environment held the channel port and token, and `ctx.client` reached the stand-in (`hello` as `plugin:hello-code`, then `command scene.summary`); the same ran with the pyclient builder's `client.py` copied beside it. Commands: a toast and a log line arrived as bus events, an unknown command 404, a raising handler logged its traceback and the plugin kept running. Panels: initial values from defaults, a number clamped to its max (42 to 10), a bad choice 400, a label 400, a button delivered with no stored value, `set_panel` from the plugin updated the stored values, `panel_opened` reached the plugin, values survived a service restart. A `selection.clear` through `/api/agent` reached the plugin as a `selection` event. Crash: a command calling `os._exit(3)` left the plugin `crashed` with exit code 3, the materials plugin untouched, a command then 409; Restart ran a new process. A service restart started the allowed plugin again with no prompt; after its `plugin.py` changed, the next start left it stopped with the changed-code sentence. Blocked agents: enable 403 and `refused`. An unanswered prompt left the plugin `stopped` after 90 s; disable during a prompt withdrew it. Installs: a ZIP with one top folder installed; a `../../evil.py` entry, a link entry and an absolute `main` were refused and wrote nothing outside; reinstalling a running plugin's same ZIP restarted it; a template install renamed id and name, a second one 409, a bad id 400; enabling an example not yet installed installed it with `source: example`; delete stopped the process, removed folder and presets, kept the data folder. Not run: the real scripting channel and its `agent.traffic`, the window's Plugins UI and prompt, Windows and macOS, the frozen build, the examples of the plugin-examples builder.

## Hand-off sync

### app/handoff_watch.py · Keep in sync for hand-offs
- refers-to: app/handoff_watch.py :: signature, complete, set_link, step, _apply, _busy, _nodes_from, ensure
- kind: decision
- logged: v0.13.0 · 2026-12-05
A link is the model file of a hand-off (a GoF entry's file, a FormSurface export's OBJ, a FormCAD GLB or 3MF opened by path), found with `handoff.inspect {read: false}` and kept under `sync` in `<data>/handoff.json` keyed by that path: `{file, path, item, app, app_name, title, on, applied, updated}`. Turning a link on takes the file as it is now as the baseline, so nothing is re-read until the next save. A daemon thread ticks every second while the window is live (the router's `_window_live`, the same rule as the folder scan, so a headless service never re-imports). Per link: the app blocked in Hand-off Settings gives `blocked`; a missing file `missing` (the parts stay, nothing is hidden); the signature (mtime in ns, size, and for GoF the entry's revision and sent) equal to `applied` gives `watching`; a new signature waits until it has not moved for 1.5 s and the file is 1.5 s old (`waiting`, so quick repeated saves are one re-import), then until the file is whole (`writing`: a GLB's header length equals the file size, a 3MF, USDZ or ZIP has its end of central directory); a signature that failed is not retried until the file changes again. Applying holds `engine.lock` across the busy check, the lookup and the re-import, so no window call slips between them: `history.group_depth > 0` (a script batch, presentation mode, a drag) pauses with `group`, a running `import.status` job with `import`, a running or writing render queue job, or a queued one while the queue is not paused, with `render`; each is retried every tick. The engine has no read of node metadata, so the nodes are found in `file.snapshot`'s `scene.json`: every node whose `source.path` is the file and whose parent's is not, passed as `file.reimport {nodes}` (matching by source.node, name, then shape; part ids, materials and transforms kept; one undo step labelled Re-import). No such node gives `absent`, remembered per document key (content revision, path, title, counts) so the snapshot is not taken again until the document changes. A reply whose file carries an error and changed nothing gives `error`. Success stores `applied` and `updated`, publishes `document.changed` (source handoff) and `handoff.synced {file, app, app_name, title, matched, added, hidden, updated}`; every state change publishes `handoff.sync {link}`. Consent: the switch is the window's own choice (window key), as `/open` is, so the re-import asks nothing; a blocked app is never re-read. Alternative not taken: remembering node ids at open time, which goes wrong when another document reuses the ids.

### app/routers/handoff.py · the sync routes and offers of linked items
- refers-to: app/routers/handoff.py :: model_of, scan, ensure_watcher, get_available, post_open, get_sync, post_sync
- kind: decision
- logged: v0.13.0 · 2026-12-05
`GET /api/handoff/sync` (window key) lists the links; `POST /api/handoff/sync {path, item?, on}` (window key) turns one on or off and answers `{link, links}`; a FormSurface folder of maps without a mesh is refused with 400, a path that is no hand-off with the engine's 422. `POST /open` takes `sync: true` and answers the link (or `{on: false, error}`) under `sync`. `/available` adds `model` (`model_of`) and `sync` to each item and `links` to the reply. `scan()` still records the mark of a changed item whose model is linked but no longer offers it, since the link re-reads it; with the app allowed it would otherwise have been added a second time. `ensure_watcher` starts the sync thread with the scan thread.

### app/handoff_watch.py, app/routers/handoff.py · what ran
- refers-to: app/handoff_watch.py; app/routers/handoff.py
- kind: verification
- logged: v0.13.0 · 2026-12-05
The base13 release engine (`file.reimport` unchanged). Writers outside the repo (`scratch/hwatch/family.py`) wrote a GoF folder the way FormSculpt does (the GLB in place, then `gof.json` with revision and sent moved on), FormCAD GLBs (generator `FormCAD 0.9.0`, title and sourceUnit extras, the `FormCAD Z-up to Y-up` root) and FormCAD 3MFs (Application and Title metadata, millimetres), each version adding or moving parts. Against the service on 127.0.0.1:8350 with an SSE listener and curl-like calls: `/sync` 403 without the key; a GoF change re-imported once in 3.6 s (matched 3, added 1, ids kept, one Re-import step, no offer raised); six writes 0.3 s apart gave one re-import and one undo step; a half GLB and a half 3MF stayed `writing` with the document untouched, then one re-import when whole; a removed GLB gave `missing` with the document untouched, and its return one re-import; an open history group, a running render queue job and a running 200k-triangle OBJ import each paused (`group`, `render`, `import`) and re-imported once released; undo removed the step; a blocked app gave `blocked` and re-imported 2.2 s after unblocking; with the switch off a change raised the usual offer again; a maps-only FormSurface folder was refused with 400. `python -c "import app.main"` clean. Not run: a real FormSculpt, FormCAD or FormSurface writing (stand-in writers only), OBJ from FormSurface with maps, Windows and macOS, the frozen build. Read in the engine code, not run: `file.reimport` re-reads with the stored import options, and `handoff.open` stores none, so an OBJ whose GoF entry declares cm is re-read with the unit guessed (GLB is metres either way).

## Lead fixes for P18

### app/routers/mcp.py, app/agent/consent.py · one consent path for every outside tool
- refers-to: app/routers/mcp.py :: call_tool, call_curated; app/agent/consent.py :: outside, answer
- kind: decision
- logged: v0.13.0 · 2026-12-05
The headless and MCP builders each checked agents in their own way. `call_tool` (dotted catalogue commands) now takes `args, refusal = await consent.outside(agent, name, args, tab)`, which prepares default output targets and applies the headless path refusal before the read-only test and the consent prompt. `call_curated` runs `paths.refusal(spec.name, args)` in the thread pool when the service is headless, before its own consent need. A consent request that carries `"always": "none"` (plugins) turns an answer of `always` into `once`, so a plugin's code is never allowed for every future version from one click; any other request still stores `agents: allowed`.

### app/mcptools/places.py, app/plugins/host.py, app/engine.py · shared pieces instead of copies
- refers-to: app/mcptools/places.py :: agent_output; app/plugins/host.py :: start; app/engine.py :: EngineError, Process.dispatch
- kind: decision
- logged: v0.13.0 · 2026-12-05
`agent_output` returns `paths.output_dir()` (one agent-output folder for MCP, headless defaults and Python). The plugin host listens to the scripting channel's bus through `scripting.listen(self.bus)` instead of a second subscription. `EngineError` carries the engine's error `code`, and `Process.dispatch` passes it on, so the channel and the curated tools can answer `unknown_command` and the like.

### app/agent/paths.py · preset ids are not paths
- refers-to: app/agent/paths.py :: PATH_KEYS, PRESET_PATHS, _preset_path, _found, refusal
- kind: fix
- logged: v0.13.0 · 2026-12-05
`preset` was one of the path keys, so a headless `formshot_studio_apply {preset: "bright-catalogue"}` and every templates command with a library id (`metal/aluminium-brushed`) were refused as "not an absolute path". `preset` now counts as a path only for `studio.apply` (where a string is always a file), and for `formshot_studio_apply` when it is absolute or ends in `.json`. `_found` carries the command name down, and switches to the inner name for `{name, args}` objects, so commands inside `formshot_run` and `formshot_batch` are judged under their own names. Removed: `PATH_KEYS = ("path", "folder", "out", "project", "preset")`.

### app/window_key.py · no window key in a headless service
- refers-to: app/window_key.py :: claim_key
- kind: fix
- logged: v0.13.0 · 2026-12-05
In a headless service nothing claims the window key at start, so the first local program to call `POST /api/window/key` got the window's powers: settings (an agent could turn `agents.headless` from refuse to allow), consent answers and plugin management. `claim_key` now answers 404 when `FORMSHOT_HEADLESS` is `1`, as it does in the packaged app's stdout mode. Found by the P18 test plan writer.

### app/plugins/routes.py, app/agent/consent.py · one prompt for a plugin's code (P18 QA)
- refers-to: app/plugins/routes.py :: _ask; app/agent/consent.py :: public; frontend/src/shell/dock-adapter.ts :: asRequest
- kind: fix
- logged: v0.13.0 · 2026-12-05
Enabling a plugin with code showed two prompts at once: the Plugins window's own card and the general agent prompt ("Allow an agent calling itself Plugin ... to make changes"), whose backdrop blocked the card. Both read the same consent request. The plugin request now carries `kind: "plugin"`, `public` passes `kind` on when a request has one, and the dock's consent reader skips plugin requests, so only the Plugins window asks. Plugin requests come only from the enable route, which needs the window key, so the Plugins window is always the one that started them.

### app/agent/paths.py, app/routers/mcp.py · default targets inside formshot_run and formshot_batch (P18 QA)
- refers-to: app/agent/paths.py :: prepare_curated, _carried; app/routers/mcp.py :: call_curated
- kind: fix
- logged: v0.13.0 · 2026-12-05
In a headless service `render.still` without a path got a file in the agent output folder as a dotted tool, but "render.still needs path" through `formshot_run`, because `call_curated` checked folders without preparing targets. `prepare_curated` applies `prepare` to the command inside `formshot_run` and to each command of `formshot_batch`, before the folder check.

### plugins/render-cameras/plugin.py · the agent output folder made private (P18 QA)
- refers-to: plugins/render-cameras/plugin.py :: target_folder
- kind: fix
- logged: v0.13.0 · 2026-12-05
The example made `~/.formshot/agent-output` with `os.makedirs` (0755 under the usual umask) when the window's service had not made it yet; it now asks `formshot.agent_output(make=True)`, which makes the folders 0700 as the headless service does.

### app/scripting/discovery.py · local time in the discovery file
- refers-to: app/scripting/discovery.py :: record
- kind: fix
- logged: v0.13.0 · 2026-12-05
`started` was `datetime.now(timezone.utc).isoformat(timespec="seconds")`; it is now `datetime.now().astimezone()`, the computer's local time with its offset, which is what a person reading the file expects.

### P18 lead smoke · what ran
- refers-to: mcp/server.py; app/routers/mcp.py; app/scripting/; app/plugins/; integrations/blender/formshot_link
- kind: verification
- logged: v0.13.0 · 2026-12-05
The p18 release engine, services on scratch `FORMSHOT_DATA` and `FORMSHOT_HOME`. The exit: an MCP client on `./formshot mcp` with no service on its port; the bridge started a headless service, and over tools only the client opened textured_plain.glb, applied `metal/stainless-steel-brushed` to the part, applied the `bright-catalogue` studio, turned the camera to `three_quarter`, rendered 480x320 to a file and looked at it (the picture showed the brushed-steel boombox on the catalogue floor); the service was gone when the bridge's input closed. Refused as expected: `/etc/passwd` as a studio preset, `document.save` to a folder outside the allowed ones through `formshot_run`. Listening sockets of the service and the channel were on 127.0.0.1 only; the discovery file was 0600 in a 0700 folder and was removed when the service stopped. The three Python examples against the real channel (dress by name with a rules file, then one undo restored both parts; one picture per camera; glb, obj and usdz export). The mood-grades plugin through the real host: consent answered `always` came back `once`, the warm-studio command set the image's exposure, a killed plugin process showed `crashed` while the service stayed healthy, and restart ran it again. The Blender add-on in bpy 4.5 against the real channel: connect, send all (7 parts), unchanged send, auto sync, a duplicate given its own key, hiding, camera mirroring, unit scale 0.01, disconnect; the received scene rendered upright with its materials. `link.status` still says `connected: true` after the add-on disconnects: it means the source said hello in this engine session, not that its channel is open.

## The farm token is the person's

### app/agent/paths.py, app/agent/consent.py, app/routers/mcp.py · agents may read the token's status only
- refers-to: app/agent/paths.py :: person_only, person_only_curated; app/agent/consent.py :: outside; app/routers/mcp.py :: call_curated
- kind: decision
- logged: v0.14.0 · 2026-12-05
`farm.token` never answers the token, but `export` writes it to a file, and an outside agent could export it into a folder it may read and so learn it; `create` and `import` would replace a farm's token. For outside agents (MCP dotted tools, `formshot_run`, `formshot_batch`, `/api/agent`, the window's agent tab) every `farm.token` action but `status` is refused, before the headless rules and the consent prompt, with a sentence pointing at the Render Farm window and `formshot-engine farm token`. The window's own routes and the scripting channel are the person and are not limited. Found by the P19 docs writer.

## Every tool declares its four hints (0.15.2)

### app/mcptools/curated.py · tool takes the four MCP hints by name, all required
- refers-to: app/mcptools/curated.py :: tool, Tool.open_world, Tool.listing
- kind: fix
- logged: v0.15.2 · 2026-12-06
Hints came from `read_only`, `destructive` and `idempotent` flags that defaulted to false, and `openWorldHint` was a constant in `listing`, so a tool that left a flag out said false without anyone choosing it, and a directory scanner reading the decorators found no hints at all (M8ven listed all 25 tools as missing the four). `tool` now takes `readOnlyHint`, `destructiveHint`, `idempotentHint` and `openWorldHint` as required keyword arguments, raises `TypeError` at import when one is missing, not a bool, or read-only and destructive together, and stores them on the same `Tool` fields as before (`open_world` is new), so `needs_consent` and the profiles read what they read before. The rule for destructive here: a change the document's undo cannot take back (replacing the open document, writing or overwriting a file, cancelling render work). By that rule `formshot_save`, `formshot_save_as`, `formshot_render` (it queues with `overwrite`), `formshot_export` and `formshot_stop` became destructive; `formshot_library_apply` became idempotent. docs/MCP.md states the rule. The removed defaults were:

```python
def tool(name: str, title: str, description: str, props: dict | None = None, required: tuple = (), **flags):
    def wrap(fn):
        TOOLS[name] = Tool(name, title, description, props or {}, required, fn, **flags)
        return fn
    return wrap
```

### app/mcptools/profiles.py, app/routers/mcp.py · catalogue commands listed with four hints
- refers-to: app/mcptools/profiles.py :: hints; app/routers/mcp.py :: tools
- kind: fix
- logged: v0.15.2 · 2026-12-06
`tools` passed the engine's `annotations` through, which had `readOnlyHint` and a constant false `destructiveHint`. `profiles.hints` builds all four: `readOnlyHint` from `read_only`, a boolean the engine gives kept, otherwise destructive and not idempotent unless read-only, `openWorldHint` false. The engine now gives all four itself (native log, 0.15.2), so the defaults are the fallback for an older engine. The removed line: `hints = c.get("annotations") if isinstance(c.get("annotations"), dict) else {}`, passed as `"annotations": hints`.

### tests/ · the service's test suites
- refers-to: backend/tests/conftest.py :: scratch, engine_program; tests/test_mcp_contract.py; tests/test_local_guard.py; tests/test_headless_paths.py; tests/test_stdio_bridge.py; tests/test_live_service.py :: Service
- kind: decision
- logged: v0.15.2 · 2026-12-06
The owner asked for tests that matter for FormShot running properly. `scratch` gives a test its own `FORMSHOT_HOME`, `FORMSHOT_DATA`, `FORMSHOT_PROJECTS` and `tempfile.tempdir`, because the allowed folders include the temporary folder and pytest's own temporary paths would otherwise count as inside it. `test_live_service.Service` starts the real app with uvicorn on a free loopback port, headless, with `FORMSHOT_ENGINE`, `FORMSHOT_SCRIPTING=0` and `TMPDIR` pointed at its own folders, and talks to `/mcp` over urllib with proxies off, the way an agent does; it changes consent by writing `settings.json` in its data folder, which `settings.read` reads on every call (a headless service has no window key to change it otherwise). The module skips with a reason when no engine is built. The bridge tests run `mcp/server.py` against a stdlib HTTP stub with `FORMSHOT_SERVICE` set, which also turns autostart off. pytest is the only test dependency (`requirements_test.txt`). What ran: 242 passed on Python 3.13 against a release engine of this branch (33 of them live).

### app/routers/handoff.py · formblocks in APPS and in the GoF source
- refers-to: app/routers/handoff.py :: APPS, sources
- kind: decision
- logged: v0.16.0 · 2026-12-08
FormBlocks writes into the same GoF folder as FormSculpt and FormFabric, so `formblocks` is one more key of `APPS` (which is what `_app_id`, the per-app choices in `handoff.json` and `set_choice` check against) and one more app of the `gof` source. A FormBlocks entry then gets its app and name, can be always allowed, and Keep in sync on the FormBlocks side reaches the document without a prompt each time.

### app/projects.py, app/agent/config.py, app/agent/cmd_prefs.py · a projects folder of the person's own, and a refusal that says what to do
- refers-to: app/projects.py :: guarded, blocked_hint; app/agent/config.py :: projects_dir; app/agent/cmd_prefs.py :: KEYS, _projects_folder, set_
- kind: fix
- logged: v0.16.1 · 2026-12-08
`projects_dir` now reads `FORMSHOT_PROJECTS`, then the `projectsFolder` preference, then `~/Documents/FormShot`. `project_library` takes the folder once at import, so a changed preference is used from the service's next start, and the row in Preferences says so; making the library follow a change while it runs would touch every use of `PROJECTS` for little gain. `prefs.set` refuses a relative path and makes and writes a probe file in the chosen folder before keeping it, so a folder FormShot cannot use is refused at once rather than at the next import; an empty value goes back to the default. `guarded` names the folder in its answer, and for `EPERM` or `EACCES` adds what to do: on macOS the Files & Folders setting, elsewhere write access, and in both the Preferences row.

## Chat on a local model (0.20.0)

### app/agent/local_model.py, cmd_chat.py · chat.send on a local model
- refers-to: backend/app/agent/local_model.py :: settings, chosen, tools, history, run; backend/app/agent/cmd_chat.py :: send, _run_local, cancel; backend/app/agent/cmd_prefs.py :: KEYS, ENGINES, set_
- kind: decision
- logged: v0.20.0 · 2026-12-09
A local model answers Chat through any OpenAI-compatible `/chat/completions` (Ollama, LM Studio, llama.cpp), so FormShot needs no new dependency and no account. The shared `agent_lookup` is untouched: it is the same file in every Form engine and held to its hash, and a local model is not a program the dock starts. `chat.send` checks the `chatEngine` preference: on `local` it skips Claude Code and starts `_run_local`, which fills the same reply parts and publishes the same `chat.*` events (delta, tool, toolDone, usage, done), so the Chat pane shows it unchanged. The tools offered are the curated `formshot_*` tools of the full profile (25), as functions with their own JSON schemas; a call runs through `routers.mcp.call_tool` with `tab=True`, the trust of the Chat tab's own agent, because the person typed the request in the window. Results go back as text, cut at 6000 characters; a picture is noted, not sent, since most local servers take no images in tool results. At most 12 rounds of tools per message; Stop sets `cancelled`, checked between rounds. Preferences `localModelUrl` (http or https only), `localModel` (default `qwen2.5:7b-instruct`, a model that calls tools) and an optional `localModelKey` for servers that want a bearer token. Checked against a stand-in server on loopback: 25 tools offered, two calls run (one refused for its arguments and handed back to the model), the words shown, the usage counted, and a refused connection answered with how to start Ollama.

## The profile only narrows, and the window key needs the address it was printed in (after 0.21.0)

`profiles.choose` used to return any valid profile a request named, so a request asking for `full` beat a stored `standard` or `restricted`. It now starts from the profile the caller is entitled to (`full` for an agent tab, else the stored setting, default `standard`) and takes the header or query only when it is the same or narrower (full, then standard, then restricted). An unknown name is still JSON-RPC -32602. `FORMSHOT_MCP_PROFILE` on the bridge keeps working for narrowing.

`POST /api/window/key` used to give the key to the first caller in browser mode, so a local process that asked before the window could answer consent questions and change agent settings. It now needs a claim code. The service prints `formshot window: open <url>/#claim=<code>` on stderr only when a person reads it there (stderr is a terminal, or `FORMSHOT_WINDOW_CLAIM_CODE` or `FORMSHOT_WINDOW_CLAIM_PRINT=1` is set); otherwise the route answers 404 and nobody can claim. `setup/boot_all` makes one code per session only when its output is a terminal, exports it with `FORMSHOT_WINDOW_URL` (the Vite address) and prints the window address carrying it. The service takes the code out of its environment at import, so plugins and tools it starts do not inherit it. A claim is recorded in `window-session.json` in the data folder (0600, digests of the code and the key only), so after a `--reload` the window's key keeps working and the claim stays closed instead of reopening to the first caller. The window reads `#claim=`, drops it from the address bar, keeps it in sessionStorage and claims with it. The desktop shell's `FORMSHOT_WINDOW_KEY_STDOUT` path and headless mode (404) are unchanged. Codes and keys are compared through SHA-256 digests; the service keeps only the key's digest for checking.

formshot_undo and formshot_redo are no longer destructive: the document's undo takes them back, which is what the hint table says destructive excludes.

Ran: `backend/tests` with the new `test_window_key_claim.py`, the narrowing cases in `test_headless_paths.py` and the undo case in `test_mcp_contract.py`: 227 passed, 33 skipped (the live tests skip without a built engine). On main the same new tests fail 17 (profile widening, first-come key, the claim surviving a reload, a launcher code printing without a terminal, and the undo hint). The engine self-test and the Rust suites were not run here (no Rust build).

## Outside agents need the agent key, and reads need the window (after 0.21.0)

`/mcp` and `/api/agent` were open to any local program, and every GET skipped the window key, so any process could read settings, the library, consent requests and hand-off offers. Now the service writes a fresh agent key at each start to `mcp-agent.key` in the data folder (0600, written whole and renamed into place), keeps only its SHA-256, and removes the file at shutdown if it is still its own (`app/agent_key.py`). `WindowKeyGuard` lets `/mcp` and `/api/agent` through for the window key, a valid agent tab token or the agent key as a bearer token, and refuses the rest with 403 (not 401, so MCP clients do not start an OAuth flow). Every other `/api` route needs the window for every method: the key header, a live stream ticket (the route still redeems it), or for GET and HEAD the HttpOnly SameSite=Strict cookie that `POST /api/window/cookie` sets (a fresh value each time, refused when the browser marks the request same-site or cross-site). The agent key opens nothing else: no settings, consent answers, tickets or cookie. `/api/window/ticket` now needs the window key itself. Open: `/api/health`, `/api/window/key` and the window's own files. `mcp/server.py` reads the key from the data folder (`FORMSHOT_DATA`, else `~/FormShot` when frozen, else `workspace/`) on every request; every MCP config already runs that bridge, so no key is written into a config file. The window sets its cookie once it has the key, before its first request goes out.

`setup/agents.py check` now runs in CI's tests job after the engine build, because it needs `cargo run -p fsh-cli -- catalogue`.

Ran: `backend/tests` with the new `test_agent_access.py`: 250 passed, 33 skipped (the live tests skip without a built engine; they were updated to send the agent key, to store the full profile so narrowing leaves their calls as they were, and gained a 403 case without the key; they run in CI). On main `test_agent_access.py` fails 19 and errors 3.

## The consent question names outside agents plainly, and hard links are refused (after 0.21.0)

The agent name in a consent question was the client's own `clientInfo.name` cut at 80 characters, so a client could call itself "FormShot window" or carry direction marks and line separators. `consent.permit` now shows `Outside agent: <name>`: NFKC-normalised, every control, format, line or paragraph separator, private-use or unassigned character written as `\u{...}`, and at most 60 characters. Agent tabs never reach `permit`. The `what` text gets the same escaping instead of being cut at 300 characters. In a headless service, `paths.refusal` now refuses a regular file with more than one name (a hard link made inside an allowed folder to a file outside it passes a realpath check). The engine still opens the path itself after the check, so a swap between the check and the engine's open is not closed here; that needs the engine to open with O_NOFOLLOW and compare identities.

Ran: `backend/tests`: 254 passed, 35 skipped. The new cases (hard link; three hostile names) fail on the previous commit.

## The window cookie opens only pictures and downloads (after 0.21.0)

The window cookie opened every `/api` GET, settings included, for any page that the browser did not mark same-site or cross-site, and its name was shared by every port on this computer. The window's own `fetch` calls already carry the key header (`shell/window-key.ts` wraps `fetch`), so the cookie is needed only where a page element loads a URL itself: library thumbnails, project and demo thumbnails, and exchange downloads (`COOKIE_READS` in `window_key.py`). It is now named `formshot-window-<port>`, set with `Path=/api/`, and accepted only on those routes, only with `Sec-Fetch-Site: same-origin` or `none` (a missing header is a refusal), and only with a loopback Host and Origin. Streams and chat images keep their one-time tickets. A new element-loaded route needs a row in `COOKIE_READS`.

Ran: `backend/tests`: 267 passed, 35 skipped. The new cookie cases in `test_agent_access.py` fail on the previous commit (21 failed).

## Signed URLs replace the window cookie (after 0.21.0)

A review found that browsers send a localhost cookie to every port whatever its name, and any local process that read it could replay it with forged headers. The cookie and `POST /api/window/cookie` are gone. The window signs the URLs page elements load (`shell/signed-url.ts`): `fsx` is an expiry on 15 minute steps and `fss` the base64url HMAC-SHA-256 of `expiry\npath`, keyed by the SHA-256 of the window key, which the service already keeps across a reload. `window_key._signed_read` accepts only the `SIGNED_READS` routes (library, project and demo thumbnails, exchange downloads), only before the expiry and at most `SIGNED_MAX` (31 minutes) ahead. Every other read still needs the header; streams and chat images keep their one-time tickets.

Ran: `backend/tests` 261 passed, 35 skipped. The signed URL cases in `test_agent_access.py` fail on the previous commit.

## A per-boot signing key and a signed query (after 0.21.0)

A review found three gaps in the signed URLs. The signing key was the SHA-256 of the window key, which `window-session.json` holds for restore, so reading that file was enough to sign; it is now a random 32-byte `SIGNING_KEY` made at each start, never written, and given to the window by `POST /api/window/signing-key` (key header required). The query was not signed, so a signed exchange download could pick another `path` or ask for the whole export; signatures now cover the sorted query pairs (minus `fsx` and `fss`) as compact JSON. A non-ASCII signature raised inside `hmac.compare_digest`; it is refused. `HideSignatures` keeps `fss` values out of the uvicorn access log.

Ran: `backend/tests` 266 passed, 35 skipped. The new cases in `test_agent_access.py` fail on the previous commit.

## The window session record is sealed with the claim code (after 0.21.0)

A family-wide review found that `restore` trusted `window-session.json` on its own: it held a plain SHA-256 of the claim code beside the key digest, so anything able to write the data folder could copy the code digest, put its own key digest beside it and become the window after the next reload. The record now holds only the key digest and `mac`, an HMAC-SHA-256 keyed by the claim code (kept by the launcher in the environment across `--reload`, never written) over a fixed tag and the key digest. `restore` opens the file with O_NOFOLLOW, reads it only as a regular file owned by this user with no group or other permission bits, checks the HMAC, and otherwise deletes it and restores nothing. With no claim code nothing is saved or restored.

Ran: `backend/tests` 271 passed, 35 skipped. The planted record, the code digest, the mode and the link cases fail on the previous commit.

## The shared finder is 1.2.0 (0.22.0)

`app/agent/agent_lookup.py` is the family's finder 1.2.0 byte for byte (SHA-256 `83cce4f6826747d70ade7f0340e69602187ca27b8e386e0f913ac06b5bfd911b`), replacing 1.1.0 (`313fcd40...`). FormShot keeps no hash record for the finder (only the dock has one, in `setup/agents.py`), so nothing else records it. Against 1.1.0 it adds a `grok` entry (Grok Build's `grok`, looked for in `~/.grok/bin`, `%USERPROFILE%\.grok\bin` and `%LOCALAPPDATA%\Programs\grok`, installed with its maker's lines), Cursor's own Windows install line, `install_argv` (PowerShell on Windows, the login shell elsewhere, so cmd.exe never reads an install line) and `short_name`: when a .cmd or .bat path and another word both hold a space, `start_argv` gives the spaced words by their 8.3 short names before it refuses. Every caller here (`find`, `check`, `install`, `sentence`, `start_argv`, `child_env`) keeps its 1.1.0 signature.

## Grok is the fifth agent program (0.22.0)

`agent_programs.PROGRAMS` gains `grok` (Grok Build's `grok`, override `FORMSHOT_GROK_BIN`), so `agents.status` reports it and `agents.open {"kind": "grok"}` starts it like Codex, Cursor and Antigravity, with the tab token in `FORMSHOT_TAB_TOKEN`. Grok reads project `.mcp.json` files in Claude Code's format, so each Grok tab gets its own folder, `<data>/agent-tabs/grok/<12 hex>`, as each Antigravity tab does, and `formshot_tab` (`type` stdio, the launcher, `mcp_env()` and the token) is written into that folder's `.mcp.json` at mode 0600 with any other entry kept. `TAB_FILES` holds the file per kind (`.agents/mcp_config.json` for Antigravity); `tab_file`, `write_tab_entry`, `remove_tab_entry` and `remove_tab_folder` take the kind, and closing the tab takes the entry out and removes the folder. `CONTRACT` is 2.3.1, the dock module this service serves; the window offers Grok only from a service at 2.3.0 or later. `settings.TEXT` accepts `grokBin` beside the other program paths.

## Claude Code, Chat and Codex start on Windows without refused words (0.22.0)

What was wrong: on Windows a `claude` or `codex` that is a .cmd or .bat the finder cannot follow to its script runs through cmd.exe, and `start_argv` refuses any word holding `& | < > ^ ( ) ! % "`. Chat passed its MCP settings as inline JSON (`--mcp-config {"mcpServers": ...}`, full of double quotes), so Chat never started there; a Claude Code tab's first prompt with such a character was refused; Codex got its tab entry as `-c key="value"` JSON words; and a program path with a space beside any other spaced word (the note) was refused too.

What it does now, the formpdf way (`claude_code.launch`, `windows_words`, `beside`, `type_when_ready`, `forget`; `cmd_chat._launch`; `agent_programs.start_words`, `codex_args(literal)`): the words are tried as before, and only when the starter refuses them on Windows does a second route run. The note goes into a private file (`<data>/agent-tabs/claude/note-*.txt`, 0600) passed with `--append-system-prompt-file`; the program, MCP file and note are given by their 8.3 short names (`agent_lookup.short_name`); when the MCP file or note still has a space they are copied into `.formshot-tab/` in the agent folder (the tab's and Chat's working folder) and passed by relative path. If the tab's first prompt is still refused, the tab starts without it and the prompt is typed as a bracketed paste once the screen has been still for 1.5 s (at most 45 s). Chat's MCP settings are now always a private file (`chat-*.json`) made for the run and removed when it ends; the tab's files are removed when the tab closes. Codex retries with TOML literal strings (`'...'`, `['...']`, short names for the launcher), which hold no double quote. Cursor, Antigravity and Grok pass their path alone (their settings are files), so the finder's own short-name retry is all they need.

Checked: `backend/tests` 306 passed with the engine built. A throwaway run with `windows()` forced on and a spaced `claude.cmd` gave `cmd.exe /c ... --append-system-prompt-file <note>` with the prompt `make it red & shiny (50%)` held back for typing, and Codex's literal words passed `cmd_safe`. Not run on Windows.

## The Terminal tab on Windows starts the person's shell when COMSPEC is quoted or gone (0.22.0)

Read through for this release (`terminal.login_shell`, `open_session`, `_spawn`, `cmd_terminal.open_`): the shell tab's command is the shell alone, with no word FormShot makes, and its folder (the home folder, or the `cwd` given, which may hold a space, `&` or brackets) goes to the pseudo terminal as its working folder (`PtyProcess.spawn(cwd=...)`), never through cmd.exe or a `cd` line. What changed: `COMSPEC` was used as it was, so a `COMSPEC` in quotes or naming a file that is gone left the tab dead at once. It is now used when it names a file (quotes stripped), and otherwise `cmd.exe` from PATH, then PowerShell (`pwsh.exe`, `powershell.exe`). Not run on Windows.

## Chat sends the message on standard input (0.22.0)

`cmd_chat._argv` no longer carries the person's message: `claude -p` gets no prompt word and reads it from standard input, which `_run` opens as a pipe, writes the message (with the window's context) to and closes. The message is never a command-line word on any system, so no character in it can be refused by cmd.exe or seen in a process list, and its length is not bound by the command line. A pipe that breaks because the program ended at once is an `OSError`, reported as "Claude Code could not run". Checked with a stand-in `claude` script outside the repository: the message `make it red & shiny (50%)` arrived on standard input, no argument held it, and the run's MCP file was removed afterwards.

## Install buttons: agents.install (0.22.0)

`agents.install {kind, cols, rows}` (window only, like every `agents.*` command) opens a shell-kind terminal tab titled "Install <Program>" in the home folder running `agent_lookup.install_argv(kind)`: PowerShell with the maker's line on Windows, the login shell elsewhere, so cmd.exe never reads it. Kinds are `claude` plus `PROGRAMS`; another name is a 400, a program with no line for this system a 404. The tab's scrollback starts with `$ <line>` (`open_session(banner=...)`), so the command shows in the tab, and the reply carries `install` too. A second request while the same install runs returns that tab. `Session.on_exit` (new, called in `_pump` the moment the program ends, before the exit reaches the window) runs `_installed`, which forgets the finder's records and both status caches, so the dock's next `agents.status` after the tab ends finds the new program and opens it. Checked with `install_argv` replaced by `echo`: the banner and the output were in the scrollback, the cache was cleared at exit, and `vim` was refused.

## The program paths in Preferences are used (0.22.0)

What was wrong: Preferences > AI agents > Other Programs saves `codexBin`, `cursorBin` and `antigravityBin` (and now `grokBin`) in `settings.json`, and says "The program the dock starts for this agent", but `agent_programs._located` called the finder with `setting=None`, so the paths were kept and never read; a program installed outside every known folder could not be started from the dock however it was set. `_setting(kind)` now reads the finder's setting name for the kind (`agent_lookup.PROGRAMS[kind]["setting"]`) from `settings.stored()` and passes it, so a runnable path wins first and a path that cannot run is named in the not-found sentence ("your setting (...)"). Checked with a stand-in `grok` given as `grokBin` in a scratch data folder: `agents.status` reported it installed with its version, where it was not found before.

## The suite sprint (0.24.0)

### app/formportal_paths.py · FormPortal's apps folder (C1)
- refers-to: app/formportal_paths.py :: portal_root, apps_folder, install_path, is_portal_install, installed; app/routers/handoff.py :: portal_installs
- kind: change
- logged: v0.24.0 · 2026-12-15
FormShot starts no other Form app and reads no FormPortal record for itself; the one place it names other apps is the hand-off settings. `GET /api/handoff/offers` now carries `portal` ({app: bool}), true when FormPortal's `installed.json` records an install of that app under the folder `preferences.json` gives it (`app_folders[P]`, else `apps_folder`, else `<root>/apps`), as `portal.rs` resolves it.

### app/keys.py, app/form_secrets.py · the shared key store (C5)
- refers-to: app/form_secrets.py (the family's file, unchanged); app/keys.py :: start, ensure, migrate, get, put, delete, where; app/main.py :: lifespan
- kind: change
- logged: v0.24.0 · 2026-12-15
FormShot had one stored key: the Chat tab's local model key, `localModelKey`, in plain text in `prefs.json` (nothing in the window wrote it, but `prefs.set` accepted it). `keys.start` configures the store with the app id `formshot` and the data folder, then seals that value under `provider:local` and removes it from `prefs.json` only after `migrate_plain` returned; if sealing fails the plain value stays and reading the key reports why. `prefs.*` no longer accepts `localModelKey`. The lifespan calls `keys.ensure` (a no-op on Android, where `formshot_android.start` configured the store with the Keystore key first). `keyring` and `cryptography` are required in both desktop requirement files and frozen (`--collect-submodules keyring.backends`, both in the selfcheck); the farm token in `~/.formshot/farm/token` is a shared secret the person carries between machines and is left as it was.

### app/agent/providers.py, cmd_providers.py, local_model.py · providers (C2)
- refers-to: app/agent/providers.py :: PRESETS, normalised, load, save, set_assistant, models, wire, Conversation; app/agent/cmd_providers.py :: providers.get, providers.save, providers.key, providers.models, providers.assistant; app/agent/local_model.py :: run, chosen, active; app/agent/cmd_prefs.py :: get, set_; app/agent/config.py :: save_tree, drop_prefs
- kind: change
- logged: v0.24.0 · 2026-12-15
FormShot already had a provider path (Chat on a local model, 0.20.0), so C2 extends it. `prefs.json` holds `providers` and `assistant` as trees (`config.save_tree`; `save_prefs` still keeps only scalars). On the first `providers.load` with no `providers` key, `chatEngine`, `localModelUrl` and `localModel` become your own provider `local` ("Local model", active when anything was set) and `assistant.enabled` (true when `chatEngine` was `local`); those three keys are then dropped. `prefs.get` still answers `chatEngine` (from `assistant.enabled`) and `prefs.set` maps it back, so the window's select is unchanged. The Chat loop now speaks the provider's own format through `Conversation`: chat completions, OpenCode's `/responses` for `gpt-` models, and Anthropic messages (Anthropic, and OpenCode models its list marks so), with the history as plain turns. Keys are sent only to their provider's address, only over https unless the address is this computer, and a key in an error reply is masked.

### app/agent/agent_extra.py, agent_programs.py · OpenCode, Ollama, Grok Build (C3)
- refers-to: app/agent/agent_extra.py :: register; app/agent/agent_programs.py :: PROGRAMS, ollama_entry, ollama_words, write_tab_entry, open_terminal; app/settings.py :: TEXT
- kind: change
- logged: v0.24.0 · 2026-12-15
The finder stays the family's 1.2.0 file: `agent_extra.register` adds `opencode` and `ollama` with `agent_lookup.register` at import and titles `grok` Grok Build. An OpenCode tab gets its own folder with an `opencode.json` (0600) holding `formshot_tab` as a local MCP server with the tab token in its environment; the folder goes when the tab closes. An Ollama tab runs `ollama run` with the model chosen for Ollama under Providers, else the first `ollama list` row, else `ollama list`. `agents.status` reports, for Ollama, whether a server answers at the Ollama provider's address (2 s), with a note when it does and the program is missing. `opencodeBin` and `ollamaBin` are path settings like the others.

### app/android.py, formshot_android.py · the service on Android (C5)
- refers-to: app/android.py :: TERMINAL, CHAT, PLUGINS, DOWNLOADS, FOLDERS, refuse_http, refuse_command; formshot_android.py :: start, alive, stop; requirements_android.txt
- kind: change
- logged: v0.24.0 · 2026-12-15
`formshot_android.start(home, key)` sets the data folder (`<files>/FormShot`), projects under it, a free loopback port, `FORMSHOT_PLATFORM=android`, the staged window and library, configures the key store with the Keystore key, and runs the same app under uvicorn (h11, wsproto) in a thread; it answers the address and `window_key.KEY`. With the platform set, `terminal.open`, `claudecode.open`, `agents.open` and `agents.install`, `chat.send` to Claude Code, plugin starts, `/api/output/open`, external editors and the CAD worker, Open Image Denoise and ffmpeg downloads answer 501 with a sentence in FormShot's words; `agents.status` lists no desktop programs. Run here with a random 32-byte key: the service served, those refusals came back, a provider key was sealed in `secrets.sealed` and no key file was written.

### Verification
`pytest` in `backend`: 271 passed, 35 skipped (the live tests need a built engine), before and after each change.

## Alembic in the projects library (0.27.0)

### app/project_library.py · MESH_SUFFIXES
- refers-to: app/project_library.py :: MESH_SUFFIXES
- kind: decision
- logged: v0.27.0 · 2026-12-20
The engine reads Alembic curves (strand parts) from 0.27.0, so `.abc` joins the model suffixes the projects library keeps beside a project, like every other format the importer reads.

## Character packs and the correctives setting (0.33.0)

### app/routers/packs.py, app/characterpacks/ · data packs on request
- refers-to: app/routers/packs.py :: install, unpack, remove_pack; app/characterpacks/ (records); setup/freeze_backend
- kind: decision
- logged: v0.33.0 · 2026-12-22
Bodies, Ellie, hair, looks and poses are 382 MB together, so none ships: the service carries each pack's published record byte for byte and downloads a pack only on the window's POST with its key. The archive must have the record's SHA-256 and hold exactly the files the record lists before the folder is swapped in; a stamp (`.pack.json`) written last is what the engine takes for installed. Packs live in the cache folder beside the CAD worker and are removed from the same window. `FORM3D_<NAME>_ARCHIVE` names a local archive, held to the same hash. The frozen service bundles the records.

### app/engine.py, app/settings.py · who may turn on MHR's pose correctives
- refers-to: app/engine.py :: with_choice; app/settings.py :: CORRECTIVES, mhr_correctives
- kind: decision
- logged: v0.33.0 · 2026-12-22
The owner's rule is that only a person's setting, after form3d's warning, turns them on. The setting is in `settings.json`, which only the window can write, and is left out of the preferences table so an imported preferences file cannot carry it. The bridge drops `mhr_correctives` from every `character.*` call, whoever sent it, and adds it itself when the setting is on; the engine's schema does not name the argument. A saved recipe never holds it either, so opening a project turns nothing on.

### app/engine.py, app/window_key.py · time for characters, pictures of base meshes
- refers-to: app/engine.py :: SLOW_FACTOR, dispatch; app/window_key.py :: SIGNED_READS
- kind: fix
- logged: v0.33.0 · 2026-12-22
Adding a character takes about ten seconds of processor time (hair, scalp, the skin's texture). On a computer sixteen jobs deep it passed the 120 s limit, and passing it restarts the engine and loses the scene, so `character.*` gets five times the limit. The base mesh pictures are loaded by `<img>` with a signed address, which the guard accepted only for the paths it lists; theirs is now one of them.

## Start and MCP (0.34.0)

### formshot_engine.py, engine_mcp.py · run mcp answers with no window open
- refers-to: formshot_engine.py :: mcp_bridge, run_mcp, main; engine_mcp.py :: serve; ../mcp/server.py :: caller_headers
- kind: change
- logged: v0.34.0 · 2026-12-21
`run mcp`, `mcp` and `--mcp` are one thing. A running FormShot answers every line, as before. With none running, the packaged service answers `initialize` and `tools/list` itself through its own `/mcp` route, and the first tool call opens the app; from source the bridge starts its headless service, as before. The engine a list needs keeps its journal in a temporary folder, so it never meets the journal of an open window. `engine_mcp.py` is the family's file and is not edited here. `caller_headers` was split out of `post` in `mcp/server.py` so both paths send the tab, agent and profile headers. From source the old entry looked for `backend/mcp/server.py`, which does not exist. Removed from `formshot_engine.py`:
```python
def run_mcp() -> int:
    folder = os.path.join(resource_dir(), "mcp")
    sys.path.insert(0, folder)
    sys.argv = [os.path.join(folder, "server.py")]
    runpy.run_path(sys.argv[0], run_name="__main__")
    return 0
```

### formshot_engine.py, engine_start.py · a start that says when it is stuck
- refers-to: engine_start.py :: prepare, watch_start; formshot_engine.py :: main
- kind: change
- logged: v0.34.0 · 2026-12-21
**The pipe from the window (2026-12-21).** `own_stdin()`, called by `prepare()`, moves stdin to a private descriptor and gives 0 the null device before anything loads. On Windows the C runtime locks descriptor 0 while a read waits; NumPy's OpenBLAS (its Fortran runtime looks at stdin as it loads), or a program that inherits the pipe, then waits for ever. This, not WMI, is what stopped FormWav 2.48.5: no report has shown the WMI hang described below, so that part is a precaution. GFORTRAN_STDIN_UNIT=-1 is set with `os.putenv`, so programs given a copy of `os.environ` do not get it. Checked on Linux with a shim that adds Windows' lock; not run on Windows.

`prepare` runs first: on Windows `platform` no longer asks WMI, whose service can hold a first query for minutes, and `--check` prints the name, version and tool count and ends. `watch_start` writes every thread's stack to the error output and the log when the service is not listening after 30 seconds, and `starting.set()` ends the watch just before uvicorn runs. The file is the family's.

### app/key_index.py, app/keys.py · a status check never opens the keychain
- refers-to: app/key_index.py :: summary, adopt, store; app/keys.py :: summary, where, migrate; app/agent/providers.py :: key_views
- kind: change
- logged: v0.34.0 · 2026-12-21
`key_index.py` is the family's file over `form_secrets.py`, which is unchanged. `keys.json` in the data folder (0600) holds the names of the saved keys and their last four characters, never a key. `key_views` asks `keys.summary`, so opening the app or Preferences no longer reads the keychain, which on a Mac could raise a password prompt. The first status question after the update lists the names saved before. A key read is held in memory for the session. A refusal is now said when the key is used or saved, not in the list, and `where` no longer reports `backend`, which nothing read. Removed from `key_views`: `key, error = _key(p["id"]), None`, which read every provider's key at each look.

### app/engine.py, mcptools/curated.py, shared files · fixes of 0.34.2
- refers-to: app/engine.py :: Process.dispatch; mcptools/curated.py :: render; agent/terminal.py, providers.py, agent_lookup.py, form_secrets.py, external.py
- kind: change
- logged: v0.34.2 · 2026-12-25
A command over its time limit now answers 504 and keeps the engine; only one silent for an hour is restarted. This replaces the earlier statement in this log that a timeout restarts the child. With camera `all` and a path, each camera gets its own file. On Windows a default app is opened through `explorer` (needs a try on Windows).

### app/agent/agent_lookup.py, app/startup.py, routers/output.py · what leaves the bundle and the job
- refers-to: agent/agent_lookup.py :: shell_env, shell_path; agent/terminal.py; startup.py :: open_app; routers/output.py :: reveal
- kind: change
- logged: v0.34.2 · 2026-12-25
The PATH probe and the plain and install shell tabs drop the AppImage's variables and libraries (finder 1.2.2). On Windows the app window opened for an agent asks to leave the engine's job, and Show folder is handed to `explorer`; neither was run on Windows.

## Patina (0.35.0)

### app/form_patina.py · a separate program, downloaded and checked
- refers-to: app/form_patina.py :: install, status, make, preview, build_shape, told, OWNER, cancel; app/form_patina_routes.py :: make_router
- kind: decision
- logged: v0.35.0 · 2026-12-28
Both files are the family's, the same bytes in four apps. Patina needs its own Python 3.13 with numpy, scipy and wgpu, about 330 MB, so it is fetched when the person asks and never bundled. Only pinned files are taken: uv by SHA-256, Patina's source at commit 57d4a62 by a digest over the files kept, the packages by the hashes in Patina's `uv.lock`. The install ends by drawing a 64 pixel probe, so one that cannot draw says so then. One copy for the family lives in the cache folder; the person's recipes are apart from it, so Remove Patina never deletes them. Apps of different ages share the copy, so each writes a runner of its own beside it, named by a digest of the text.
Patina says it does not support macOS, because it asks wgpu for Vulkan only; the runner asks for Metal there. That has not been run on a Mac. Left out of the copy: the Blender worker (GPL-3.0-or-later) and the game-engine `.asset` files. `scan(...)` in a recipe is refused, since it reads scanned surfaces from any folder, and only the four shapes that come with Patina can be built, since a shape file is a Python program.

### app/form_patina.py, app/form_patina_routes.py · a drawing ends when nobody waits for it
- refers-to: app/form_patina.py :: RUNNER follow, _spawn; app/form_patina_routes.py :: _long, _gone
- kind: decision
- logged: v0.35.0 · 2026-12-28
The child holds the reading end of a pipe and ends when the app is gone; `_spawn` looks once a second whether the interpreter is closing; the route stops the child when the window that asked goes away. `request.is_disconnected()` never says yes behind an `@app.middleware("http")`, so `_gone` waits on `receive()`.

### app/mcptools/patina.py, app/routers/patina.py · four curated tools
- refers-to: app/mcptools/patina.py :: info, preview, apply, shape; app/mcptools/__init__.py
- kind: change
- logged: v0.35.0 · 2026-12-28
The tools register themselves in `curated.TOOLS` when the package loads, so `curated.py` did not change. A material goes in through `material.import_maps` with the folder Patina wrote, whose size file gives the real size, and `material.assign`, in one history group. All four are in the restricted profile too: they take no path. The two readers run without asking; the document's changes ask like any other. Installing is not offered to agents.

### (checks)
- refers-to: app/form_patina.py; app/mcptools/patina.py; tests/test_mcp_contract.py
- kind: verification
- logged: v0.35.0 · 2026-12-28
Run on Linux with a software Vulkan driver: the install from nothing, apply on a part, a render, one undo, a shape, a client that leaves, the app killed. `test_mcp_contract.py` counts 29 tools, was 25; `test_live_service.py` counts 29, 29 and 25 by profile, was 25, 25 and 21. Not run: Windows, macOS, a graphics card, the frozen service.

## FormMaterials (0.36.0)

### app/form_patina.py, app/form_patina_routes.py · one name for people, one for the program
- refers-to: app/form_patina.py :: recipes, told, INFO_TEXT, PREVIEW_TEXT; app/mcptools/patina.py; app/routers/patina.py
- kind: decision
- logged: v0.36.0 · 2026-12-29
The owner's name for it is FormMaterials, so every text, message, menu and tool name says that. The program that draws is still Patina by Kim2091 under Apache-2.0, and its licence asks that the credit stays: one line at the bottom of the window, the download page, `NOTICE.md` and the first lines of a preset made from one of its own (`_credited`). File names, routes, recipe ids (`patina/...`) and the two `FORM_PATINA_*` variables keep the old word, because libraries and projects already hold the ids and nobody reads the rest. The agent tools changed name before any release carried them.

### app/form_presets · 991 presets of our own
- refers-to: app/form_presets/index.json; app/form_patina.py :: _ours, _recipe_path, picture, told
- kind: decision
- logged: v0.36.0 · 2026-12-29
Recipes written for the Form apps, none a copy of Patina's 22; with those the window lists 1,013. Each names what it is and how wide in its first line and opens with values that become sliders. A 448 px picture of each comes along (11.7 MB in all), because drawing a thousand on the person's computer would take most of an hour. They are listed only once the program is installed, since nothing can draw them before. `told("recipes")` answers ids by shelf above 60 and the full lines only for words given in `name`: a thousand lines would fill an agent's context.

### app/form_patina.py · a person's own presets
- refers-to: app/form_patina.py :: save_recipe, rename_recipe, share_recipe, take_recipe, preview; app/form_patina_routes.py :: rename, share, take
- kind: change
- logged: v0.36.0 · 2026-12-29
A shared preset is one JSON file (`.formpreset`: format, version, name, recipe, and what was measured from a photo); `take_recipe` also reads the plain text of a recipe, checks both like any text and gives a taken name a number. `preview` now writes the picture of a saved preset when the drawing was in the cache too: a preset saved after its last preview had none.

### formshot.bat, setup/freeze_backend · data the frozen service needs
- refers-to: ../formshot.bat; ../setup/freeze_backend
- kind: change
- logged: v0.36.0 · 2026-12-29
Both add `form_presets`. The batch file had also left out `characterpacks`, which the shell script had; it adds it now. Neither has been run on Windows here.

### (checks)
- refers-to: app/form_presets; app/form_patina.py
- kind: verification
- logged: v0.36.0 · 2026-12-29
Every preset drawn at 512 px, exported and its join compared with the inside of the tile, and every slider drawn at both ends, on a software Vulkan driver: no failures, no seams. Not run: Windows, macOS, a graphics card, the frozen service.

## 3,000 presets (0.37.0)

### app/form_presets · 2,978 presets of our own, no two the same drawing
- refers-to: app/form_presets/index.json; app/form_patina.py :: _ours
- kind: decision
- logged: v0.37.0 · 2026-12-29
1,987 more presets, so the window lists 3,000 with Patina's 22. A colour is one slider away, so a recolour does not count as a preset: each was compared with all the others by the shape in its picture, at any shift, and by its look, colour and brightness. 256 of the first 991 were another one in a different colour or nearly so; each has a build of its own and keeps its id. What the comparison still names are 16 pairs of different things with the same simple ground, such as bamboo poles and striped cotton. Six new shelves, and some of the first presets moved to them. No brand, artwork, character or sacred sign is among them.

### app/form_patina.py · one file for the whole list
- refers-to: app/form_patina.py :: _ours, told, INFO_TEXT; app/form_presets/index.json
- kind: change
- logged: v0.37.0 · 2026-12-29
`index.json` holds shelf, id and line of every preset; `_ours` read 3,000 recipe files each time the window opened to get the same lines. `told("recipes")` answers full lines up to 60 found, ids up to 400, and the shelves with their numbers above that. Every picture is 400 px wide at quality 32, which looked the same as 50 side by side; presets and pictures are 28.4 MB in all.

### (checks)
- refers-to: app/form_presets
- kind: verification
- logged: v0.37.0 · 2026-12-29
Every new and rebuilt preset drawn at 512 px, exported and its join compared with the inside of the tile, and every slider drawn at both ends, on a software Vulkan driver. The join test names 25 where a joint of the pattern lies on the tile's edge; those were looked at and have no seam. The slider ends were drawn without error but mostly not looked at. Not run: Windows, macOS, a graphics card, the frozen service.

## Downloads without the service (0.38.0)

### app/cad_fetch.py, app/oidn_fetch.py, app/routers/cad.py, app/routers/denoise.py · the installers leave the routers
- refers-to: app/cad_fetch.py :: FetchError, cache_dir, download, host_triple, install, main; app/oidn_fetch.py :: RECORD, install, main; app/ffmpeg_fetch.py; app/routers/video.py, output.py, library.py, packs.py
- kind: change
- logged: v0.38.0 · 2026-12-31
`./formshot oidn fetch` and `cad fetch` are for people without the window, and both refused without FastAPI because the code sat in the routers. The pinned records, the checks, `install`, `installed`, `published` and `main` moved unchanged to `cad_fetch.py` and `oidn_fetch.py`, beside `ffmpeg_fetch.py`, and use the standard library only; the job, the events, the engine's view and the routes stay in the routers. The entries above that name `app/routers/cad.py` and `app/routers/denoise.py` for these names mean the new files. The commands are now `python -m app.cad_fetch` and `python -m app.oidn_fetch`. Keep FastAPI, `app.engine` and anything that imports them out of both.
Ran on Linux with a Python that has no FastAPI: `oidn status`, `oidn fetch` into an empty cache (every file matched), a wrong word (exit 2), `cad status`; with FastAPI the app starts with the same four routes and both answer their status.
