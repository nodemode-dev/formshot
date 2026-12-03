---
name: engine-service
description: "Changes formshot's FastAPI service on 127.0.0.1:8300: the local guard and window key, /api/health, the projects library (/api/projects, templates, Trash), the engine bridge (fsh_py binding or formshot-engine dispatch process), /api/engine/* and /api/render/* routes, settings, notices, the agent bus (/api/commands, /api/events, terminals) and the PyInstaller entry formshot_engine.py. Load for any change under backend/."
---

# Engine Service

## Purpose

Own `backend/`. The service never opens a `.fshot` itself and never fakes an engine reply; it moves bytes, guards the door and relays to the engine. Hands back a route change that keeps the guards.

## Preconditions

State at 0.2.0: the service ran here with its health, window key, projects, terminals, consent and MCP routes, and against a stand-in engine for the bridge. Not run: the `fsh_py` binding transport, Windows, macOS and the frozen build. Since then: `GET /api/engine/mesh/{key}` (FSHM v1 binary) and `GET /api/engine/snapshot` (`.fshot` bytes with `X-Formshot-Content-Revision`) serve the viewport, the engine keeps its crash journal in `<data>/sessions`, and stored Rendering preferences are re-sent at each engine session start; all ran against the release engine. Then came `app/routers/imports.py` (model uploads to `<projects>/.imports/<id>/` with its own streaming multipart parser, folder scan, the 24-hour sweep in the router's lifespan), `cad.py` (the CAD worker's status and its download checked against a record pinned by SHA-256, with a CLI `main()` behind `./formshot cad`), `handoff.py` (the watcher of the GoF and FormSurface folders, held offers, per-app choices in `<data>/handoff.json`), `textures.py` (slot image uploads, reusing the import parser) and `library.py` (thumbnails served from the engine's cache, polling the engine instead of holding its lock), and optional uv0 and tangent sections in the mesh block (flags in the version word's high half).

## Procedure

1. Read `backend/HASHOUT_LOG.md` for the module you touch.
2. Every non-read route needs the window key (`x-formshot-window-key`), except `/api/agent`, `/mcp` and `POST /api/window/key`. A stream or image GET takes a one-time ticket instead.
3. Library paths go through `inside()`: nothing outside the projects folder is moved, written or deleted.
4. Engine errors map as the bridge does: refused 422, crashed 502, not built 503, timeout 504, each with a sentence. Never answer with made-up data.
5. Settings and environment names: `FORMSHOT_<KEY>` first, then `FSH_<KEY>`.
6. Requirements are pinned; a new package gets a row in `NOTICE.md` and is checked by `./formshot notices --check`.
6a. Uploads go through the shared streaming parser in `routers/imports.py` (`receive`, `clean_name`); python-multipart is not a dependency. Anything another program can send (hand-offs) is held for the person's answer in the window, as outside agents are. The engine never touches the network: downloads (the CAD worker, Open Image Denoise in `routers/denoise.py`) happen here against a pinned record, hash-checked file by file, and reach the engine as files in the user cache; `./formshot cad fetch` and `./formshot oidn fetch` run the same code. Output files are listed and thumbnailed by `routers/output.py`, which asks the engine to decode them (the service has no image library).
6b. Never hold the engine lock for a long engine job: queue it and poll, as the thumbnail route does.
6c. A route that dispatches engine commands on behalf of an outside caller (an agent, MCP) uses `Engine.dispatch_outside(name, args, source)`, which publishes the matching change event so the window follows the edit.
7. Byte routes (meshes, snapshots, frames) answer `application/octet-stream` or the image type with `Cache-Control: no-store`, take the window key or a one-use ticket, and check what the engine sent (magic numbers, base64) before answering.

## Gate

Done when the service started with `./formshot backend`, the changed routes were called with and without the key and gave the expected codes, and `python -m compileall backend/app` is clean.

## Hands back

The calls made and their status codes.

## Owned resources

None bundled. Related: `sub-skills/agent-substrate/SUB-SKILL.md`, `sub-skills/desktop-shell/SUB-SKILL.md`.
