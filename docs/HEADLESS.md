# Headless service

FormShot's service can run without its window, so that an agent or a script drives the engine with nobody at the screen. A headless service holds its own engine document, serves no window files, and decides what outside agents may do from the person's settings instead of a prompt. The code is `setup/serve` (the `--headless` flag), `mcp/server.py` and `setup/mcp_stdio.py` (the stdio bridge that starts one), `backend/app/agent/consent.py` (who may change the scene) and `backend/app/agent/paths.py` (the folders agents may use). The rationale is in the backend and setup HASHOUT logs.

## Starting one

| Way | What happens |
| --- | --- |
| `./formshot serve --headless` | the service on `127.0.0.1:${FORMSHOT_PORT:-${FSH_PORT:-8300}}` with `FORMSHOT_HEADLESS=1`; no frontend build, no static files |
| `./formshot run mcp` (and `setup/mcp_stdio.py`) | the MCP stdio server; when no service answers at the bridge's address, it lists its tools itself and, for the first tool call, starts `./formshot serve --headless` on that port, waits up to 90 s for `/api/health`, and stops that service again when its input ends or it is asked to stop |
| `./formshot serve`, `./formshot backend`, the desktop app | the service with the window, unchanged |

A headless service started by the bridge writes its output to `formshot-headless-<port>.log` in the system temporary folder. The bridge never starts one when `FORMSHOT_SERVICE` names an address of its own or `FORMSHOT_MCP_AUTOSTART=0` is set, and a bridge that finds a service already answering (the window's, or a headless one started by hand) uses it as it is and leaves it running. The installed app's service (`formshot-engine-backend run mcp`) has no launcher beside it: it lists its tools itself and opens FormShot for the first tool call.

`GET /api/health` answers `"headless": true` in a headless service and `false` otherwise; `GET /` and every other window file answer 404 there. The scripting channel's discovery file carries the same field.

The rules on this page are for outside agents (MCP and `/api/agent`). The scripting channel is not an outside agent: whoever holds its token from `~/.formshot/scripting.json` (0600) is the person or a script and plugin they run, so `agents.headless` and the allowed folders do not apply to it ([`SCRIPTING.md`](SCRIPTING.md)).

## The MCP profile

The bridge passes `FORMSHOT_MCP_PROFILE` (or `FSH_MCP_PROFILE`), when set, as the header `x-formshot-mcp-profile` on every request; the service then lists and runs the tools of that profile (`standard`, `full` or `restricted`, see `docs/MCP.md`). Without it the service uses the setting `agents.mcp_profile`.

## Consent without a window

The consent choice `agents` (`ask`, `allowed`, `blocked`) still comes first: `blocked` refuses every outside agent, read-only commands included, and `allowed` lets them in. With `ask`, a window would prompt; a headless service has no window, so it follows `agents.headless` instead:

| `agents.headless` | Outside agents |
| --- | --- |
| `allow` (default) | run every command their MCP profile offers, subject to the folder rule below |
| `refuse` | run read-only commands only; a change is refused with a sentence telling the agent to ask the person |

A window-attached service keeps its rules exactly: read-only commands and tab tokens need no prompt, anything else asks in the window, and nobody is asked when the window is closed.

## Folders agents may use

In a headless service every file an outside command would read or write must lie inside one of these folders, after symbolic links are resolved:

- the projects folder (`FORMSHOT_PROJECTS`, else the `projectsFolder` preference, else `~/Documents/FormShot`);
- `<home>/.formshot/agent-output`, made with mode 0700 (`<home>` is `FORMSHOT_HOME` when set, else the user's home);
- the system temporary folder;
- FormShot's material library and the user's library folder, as `studio.list` reports them, so built-in studio presets apply by path;
- each folder in `FORMSHOT_AGENT_PATHS`, separated by the system's path separator (`:` or `;`).

The rule reads every `path`, `folder`, `out` and `project` argument, a `preset` given as a file path, the `config` of an `ocio` object, and the config part of an `ocio:` tone map, at any depth of the arguments. A relative path is refused (the engine would resolve it against the document's folder), and `fshot:` members of the open project are always allowed. A refusal names the folders and tells the agent to ask the person to add one to `FORMSHOT_AGENT_PATHS`.

When an outside command that writes a file is sent without its target, a headless service fills one in inside the agent output folder:

| Command | Filled in |
| --- | --- |
| `render.still`, `file.export_image` | `path`: `render-<time>.png` or `image-<time>.png` (the `format` as the extension when given) |
| `file.export_model`, `export.model` | `path`: `model-<time>.glb` (or the `format`) |
| `video.encode` | `out`: `movie-<time>.mp4` (or the `format`) |
| `render.queue_add`, `shot.render`, `config.render_all`, `measure.render` | `folder`: the agent output folder |
| `anim.render`, `export.web`, `export.spin` | `folder`: a new `frames-<time>`, `web-<time>` or `spin-<time>` folder in it |

`<time>` is the local time as `YYYYMMDD-HHMMSS`, with `-2`, `-3` and so on added when a name is taken. The reply carries the path the engine wrote.

## For service code

Routes that run engine commands for outside callers call `consent.outside(agent, name, args, tab)`, which returns the arguments to dispatch (with any filled-in target) and a refusal sentence or `None`. It applies `blocked`, then, headless only, the defaults and the folder rule, then lets read-only commands and tab tokens through and asks `consent.permit` for the rest. `/api/agent` uses it; `paths.output_dir()` gives the agent output folder, `paths.headless()` tells whether this service is headless, and `paths.allowed()` lists the folders.

## Settings

| Key in `settings.json` | Values | Default | Read by |
| --- | --- | --- | --- |
| `agents.headless` | `allow`, `refuse` | `allow` | consent in a headless service |
| `agents.mcp_profile` | `standard`, `full`, `restricted` | `standard` | the MCP endpoint, for callers that name no profile |
| `scripting.enabled` | `true`, `false` | `true` | the scripting channel at startup |

They are written through `POST /api/settings` (window key required) and validated there; Preferences shows them on the page Agents and scripting.

A headless service gives no window key: `POST /api/window/key` answers 404, so no local program can claim the window's powers (settings, consent answers, plugin management) while no window is there to hold them. Set these keys in the window before starting a headless service, or edit `settings.json` in the data folder while no service runs.

## What has run

On Linux with the release engine: `./formshot mcp` with no service running started a headless one, an MCP client opened a GLB from the temporary folder, applied a library preset and a studio preset by path, set the camera and rendered a picture into the agent output folder, and the service stopped when the bridge's input ended or it got SIGTERM. Through `/api/agent`, files outside the folders, relative paths, symbolic links that leave them and OpenColorIO configs elsewhere were refused; renders, exports and queue jobs without a target landed in the agent output folder. Not run: Windows and macOS, and the frozen desktop sidecar.

Outside agents reach a headless service only through `/mcp` (or `/api/agent`) with the agent key: the service writes a fresh one at each start to `mcp-agent.key` in its data folder, readable only by the person's account, and `./formshot mcp` reads it and sends it as `Authorization: Bearer`. Without it `/mcp` answers 403. Reads under `/api` need the window as well, so a headless service answers them 403 except `/api/health`.
