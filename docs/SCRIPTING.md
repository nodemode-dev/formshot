# Scripting channel

FormShot's service opens a local scripting channel: a socket on 127.0.0.1 that speaks newline-delimited JSON. Python scripts (`./formshot script`), plugins, the Blender add-on and any other program on this computer drive the open document through it with the same commands the window, the command line and MCP use (the engine catalogue). The code is `backend/app/scripting/` (`channel.py` the socket and its operations, `discovery.py` the discovery file, `observe.py` the document events); the rationale is in `backend/HASHOUT_LOG.md`.

## Discovery

At startup the service listens on a free port and writes `<home>/.formshot/scripting.json`, where `<home>` is `FORMSHOT_HOME` when set and the user's home folder otherwise. The folder is made 0700 and the file 0600, because the token in it is the key to the channel.

```json
{"protocol": 1, "port": 40317, "token": "<64 hex digits>", "pid": 9100, "version": "0.19.0", "headless": false, "started": "2026-12-05T19:04:50+00:00"}
```

| Field | Meaning |
| --- | --- |
| `protocol` | the wire protocol, 1 |
| `port` | the channel's port on 127.0.0.1 |
| `token` | 32 random bytes as hex, new at every start; every request carries it |
| `pid` | the service's process id |
| `version` | the service's version |
| `headless` | true when the service runs without a window (`./formshot serve --headless`, `docs/HEADLESS.md`) |
| `started` | when the service started, ISO 8601 in UTC |

The service removes the file when it stops, but only while the file still names its own pid and token; when two services run, the one that started last owns the file. A client that finds no file, or whose connection is refused, has no service to talk to.

The channel is off when `FORMSHOT_SCRIPTING=0` is set or the preference `scripting.enabled` is false (Preferences, Agents and scripting); then no socket is opened and no file is written. `GET /api/scripting` (window key) tells the window whether the channel is on, why not, its port and the connected clients; it never shows the token.

## Wire

- One JSON object per line in UTF-8, both ways, each line at most 64 MiB. A longer request line is skipped and answered `{"id": null, "error": {"code": "too_large"}}`; the connection stays open.
- Every request carries `id` (any JSON scalar, echoed in the reply), `token` and `op`. A missing or wrong token, or a line that is not a JSON object, gets one error reply and the connection closes.
- A reply is `{"id", "result"}` or `{"id", "error": {"code", "message"}}`.
- Requests on one connection are answered as they finish, not in the order they came: `hello`, `events` and `catalogue` answer at once even while a render runs. Requests that need the engine wait for it, since the engine runs one command at a time; for long work use the jobs that return at once (`render.queue_add`, `render.start`, `import.start`) and wait for their events.
- Events arrive unasked as `{"event": name, "data": {...}}` lines between replies, once subscribed.

```text
> {"id": 1, "token": "...", "op": "hello", "client": "my-script", "capabilities": []}
< {"id": 1, "result": {"protocol": 1, "version": "0.19.0", "headless": false, "capabilities": ["command", "batch", "catalogue", "guide", "events", "link"]}}
> {"id": 2, "token": "...", "op": "command", "name": "file.new", "args": {"template": "spheres"}}
< {"id": 2, "result": {"change": "full", "ok": true, "revision": 2, "template": "spheres", "title": "Untitled"}}
```

## Operations

| `op` | Request fields | Result |
| --- | --- | --- |
| `hello` | `client` (a name shown in the window's console), `capabilities` (list) | `{protocol, version, headless, capabilities}` |
| `catalogue` | | the engine catalogue, as `/api/engine/catalogue` gives it |
| `command` | `name` (a catalogue command), `args` (object) | the command's result |
| `batch` | `label`, `commands` (list of `{name, args}`, at most 10000) | `{results: [...]}` |
| `guide` | `page` (optional) | the engine's `help.guide` result: the pages, or one page |
| `events` | `subscribe` (list of event names) | `{ok: true}` |
| `link.hello`, `link.sync`, `link.camera`, `link.status` | the command's arguments as fields of the request, or in `args` | the live link command's result (`docs/LIVE-LINK.md`) |

`hello` is optional; it names the client. A client whose name starts with `plugin` (a plugin names itself `plugin:<id>`), or that lists the capability `plugin`, is shown as a plugin; every other client is a script.

`batch` runs its commands inside one history group labelled `label` (`Script` when absent), so one undo removes them all. The first command that fails (an engine error, or a result with `ok: false`) ends the batch: everything it did is undone (`history.abandon_group`) and the reply is that command's error with `index` (its position in `commands`) added. A batch naming a command the catalogue does not have is refused before anything runs. While a batch runs, no other command reaches the engine, from the window or anyone else.

A `command` result with `ok: false` (a soft refusal such as `camera.pick_focus` finding no surface) is a result, not an error.

## Events

`events` replaces the connection's subscription with the names it lists (an empty list stops them). Every event carries the command that caused it and its `source` where one applies: `window`, `script`, `plugin`, `link`, `agent` or `mcp`.

| Event | When | `data` |
| --- | --- | --- |
| `selection` | a command changed the selection | `selection` (ids), `command`, `source` |
| `saved` | `file.save` wrote the project | `path`, `source` |
| `opened` | `file.open`, `file.new` or `file.recover` replaced the document | `command`, `path`, `title`, `source` |
| `imported` | `file.import`, `file.reimport`, or an `import.start` job finished | `command`, `path`, `created` (node ids), `job` for a background import |
| `render_finished` | `render.still` wrote its file, a render queue job ended, or a preview render reached its sample target | `kind` (`still`, `queue` or `preview`); `path` for a still; `job`, `state` (`done` or `failed`), `files`, `error`, `label` for a queue job; `job`, `samples`, `width`, `height` for a preview |
| `document_changed` | the document's content changed (camera moves aside) | `command`, `change`, `content_revision`, `source` |

Events cover every client's commands, the window's included. Queue jobs, background imports and preview renders finish on their own, so while a connection is subscribed to `render_finished` or `imported` and such work is under way the service asks the engine about it once a second.

## Errors

| `code` | Meaning |
| --- | --- |
| `unauthorized` | the token is missing or wrong; the connection closes |
| `bad_json` | the line is not a JSON object; the connection closes |
| `bad_request` | a field is missing or of the wrong kind |
| `too_large` | a line, or a reply, over 64 MiB |
| `unknown_op` | `op` is none of the operations |
| `unknown_command` | the engine has no such command |
| `command_failed` | the engine refused the command; `message` says why |
| `refused` | a batch command answered `ok: false` |
| `blocked` | outside agents are blocked in FormShot's settings, which closes the channel to every request |
| `engine_unavailable`, `engine_stopped`, `timeout` | the engine is not built, stopped, or did not answer in time |
| `busy` | the channel already holds 64 connections |
| `internal` | the service failed on the request |

## Consent and traffic

Holding the token means the request comes from the person's own program, as a tab token does for an agent tab: the channel never asks in the window, and the allowed-folder rules for outside agents (`docs/HEADLESS.md`) do not apply. The one exception is the consent setting `blocked`, which refuses the channel too.

Every request that can change the document (a `command` or `link` op the catalogue does not mark read-only, and every `batch`) publishes `agent.traffic` on the service's event stream: `{source: "script" | "plugin" | "link", client, name, ok, ms, label?}` (`name` is `batch` for a batch, with its label). The window's console shows it. The changes also publish the window's usual `document.changed`, `selection.changed`, `history.changed` or `scene.changed` with the same source, so the window refreshes.

## Inside the service

The plugin host and other service modules use `app.scripting`: `endpoint()` gives `{port, token}` of the running channel (or None), for a child process's environment (`FORMSHOT_SCRIPTING_PORT`, `FORMSHOT_SCRIPTING_TOKEN`); `listen(fn)` and `unlisten(fn)` register `fn(name, data)` for the events above, called on the thread that ran the command, so it must return quickly.

## [Python client](PYTHON.md)

The standard-library Python client, `./formshot script` and the generated command reference are described in [`PYTHON.md`](PYTHON.md).
