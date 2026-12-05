# Plugins

A FormShot plugin is a folder with a manifest: a pack of material presets, Python code that adds commands, reacts to events and draws panels, or both. The service runs each enabled plugin with code as its own process, so a plugin that fails takes nothing else down. The host is `backend/app/plugins/` (manifest checks, processes, routes, material packs), the author API is `python/formshot/plugin.py`, and `python/formshot/plugin_host.py` is the program that runs one plugin. The Plugins window is `frontend/src/ui/plugins/`; the repository's `plugins/` folder holds the examples and `plugins/template/`. The rationale is in `backend/HASHOUT_LOG.md`.

## Where plugins live

```
<home>/.formshot/
  plugins/<id>/                     one installed plugin per folder, named by its id
    plugin.json                     the manifest
    plugin.py                       its code, when it has any
    materials/<category>/<slug>.json  its presets, when it has any
  plugin-data/<id>/                 the plugin's own data folder; survives reinstalls and removal
  plugin-state.json                 enabled plugins, allowed code, panel values (0600)
```

`<home>` is `FORMSHOT_HOME` when set, else the user's home folder. The `.formshot` folders are made 0700. `FORMSHOT_PLUGIN_EXAMPLES` points the host at another examples folder (for checks), and `FORMSHOT_PLUGIN_PYTHON` names the Python 3 that runs plugins when `python3` on the path is not the one wanted.

## The manifest

`plugin.json` is UTF-8 JSON, at most 256 KB. Unknown keys are refused so a misspelt key is noticed.

| Key | Meaning |
| --- | --- |
| `id` | lower case letters and digits joined by single dashes, at most 48 characters; equal to the folder's name |
| `name` | at most 80 characters, shown in the window |
| `version` | `x.y.z` |
| `api` | `1`, the plugin API this FormShot hosts |
| `description` | one or two sentences (may be empty) |
| `author` | optional |
| `main` | optional, a `.py` file of the plugin |
| `materials` | optional, a folder of the plugin holding presets in the library's format ([`LIBRARY.md`](LIBRARY.md)) |
| `commands` | optional, `[{id, title, menu?, keys?}]`; `menu` is `Plugins` (default), `Render`, `Material` or `Scene`; `keys` like `Mod+Shift+K` |
| `panels` | optional, `[{id, title, fields}]`, each field `{id, kind, label, default?, min?, max?, step?, options?}` |
| `events` | optional, any of `selection`, `saved`, `render_finished`, `imported`, `opened`, `panel_opened` |

A plugin needs `main`, `materials` or both; commands, panels and events need `main`. Ids of commands, panels and fields are lower case letters, digits, dots, dashes or underscores, unique within their list.

Field kinds: `number` (with `min`, `max`, `step`; values are clamped), `text`, `toggle`, `choice` (with `options`, at least one), `colour` (`#rrggbb`), `file`, `folder` (a path as text), `label` (shows its label, holds no value) and `button` (a press, holds no value). A field without `default` starts at `min` or 0, false, the first option, `#ffffff` or an empty text.

**Paths stay inside the folder.** `main` and `materials` are relative paths written with `/`. An absolute path, a drive letter, a backslash, a `..` part, or a path whose real location (links followed) is outside the plugin folder is refused, and the plugin is listed as `refused` with the sentence. The plugin host checks `main` again before it runs anything. A ZIP entry that climbs out of its folder or is a link refuses the whole install.

## Lifecycle

A plugin starts disabled. States: `stopped`, `starting` (the process is up, it has not said `ready`), `running`, `crashed` (the process ended without being asked; the reason holds its exit code), `needs_permission` (the window is asking the person) and `refused` (a manifest problem, the person said no, or outside agents are blocked).

- **Enable.** A materials-only plugin needs no prompt: its presets are copied into the user's library as `user/<plugin id>-<slug>` (the engine's `library.get` checks each one; a refused preset is removed and its reason logged), and the plugin is `running`. A plugin with code asks first: the reply is `needs_permission` with a consent `request` id, the window shows it through the consent routes (`GET /api/agent/consent`, `POST /api/agent/consent/{id}` with `deny` or `once`), and a yes is remembered for that code: the SHA-256 over the plugin's `.py` files and its manifest. Changed code asks again, at the next enable or at the next service start. If outside agents are blocked in the settings, plugins with code are refused, since they use the same scripting channel. A prompt nobody answers within 90 s leaves the plugin stopped.
- **Run.** Each enabled plugin with code is `python3 -I <python>/formshot/plugin_host.py <plugin folder>`, working in its data folder, with `FORMSHOT_PLUGIN_ID`, `FORMSHOT_PLUGIN_DATA`, and, when the scripting channel's discovery file `<home>/.formshot/scripting.json` exists, `FORMSHOT_SCRIPTING_PORT` and `FORMSHOT_SCRIPTING_TOKEN`. It has the powers of a script ([`SCRIPTING.md`](SCRIPTING.md)).
- **Disable.** The process gets end of input, then a terminate after 3 s and a kill after 3 more; the plugin's presets are removed from the library (only files still as the plugin wrote them).
- **Crash and restart.** A crash affects only that process. The service keeps the last 500 log lines of each plugin (its messages, anything it prints, its error output). Restart starts it again without asking while its code is unchanged.
- **Service start and stop.** Enabled plugins whose code is still allowed start with the service; all are stopped when it stops. A plugin also ends on its own when the service's end of its input closes.
- **Install and remove.** A ZIP holds `plugin.json` at its top or in its one top folder (at most 64 MB, 4000 entries, 256 MB unpacked). Installing over an installed plugin replaces it: it keeps running if its code is the same, and stops until enabled again if not. Removing stops it, removes its presets and its folder, and keeps its data folder.

## The protocol

JSON lines on the plugin's standard input and output, one object per line.

| Direction | Message |
| --- | --- |
| service to plugin | `{"type": "start", "plugin": manifest, "data": "<data folder>"}`, first, once |
| | `{"type": "command", "id"}` |
| | `{"type": "event", "name", "data"}` for the events the manifest lists |
| | `{"type": "panel", "panel", "field", "value", "values"}` when the person changes a field (`values` holds every field after the change) |
| plugin to service | `{"type": "ready"}` |
| | `{"type": "log", "level": "debug" or "info" or "warning" or "error", "text"}` |
| | `{"type": "toast", "text"}` |
| | `{"type": "panel_values", "panel", "values"}` to set fields (unknown fields are dropped) |

`panel_opened` is sent when the window reads a panel's values (its data is `{panel}`). The other events come from the service's event bus: `selection.changed` becomes `selection`, `document.saved` `saved`, `document.opened` and `handoff.opened` `opened`, `document.imported` `imported`, `render.finished` `render_finished`, and a bus event `script.event` with `{name, data}` is passed on under its name.

## Writing a plugin

```python
from formshot.plugin import Plugin

p = Plugin()
chosen = {"part": 1}

@p.command("anodise")
def anodise(ctx):
    ctx.client.call("library.apply", {"id": "metal/aluminium-anodised-black", "nodes": [int(chosen["part"])]})
    p.toast("Anodised")

@p.on("render_finished")
def done(event):
    p.log(f"render finished: {event.data}")

@p.panel("options")
def changed(change):
    chosen.update(change.values)
    if change.field == "part":
        p.set_panel("options", {"note": f"part {change.value} is next"})

p.run()
```

`Plugin()` reads the start message: `p.id`, `p.manifest` and `p.data` (a `Path` to the data folder). `@p.command(id)` handlers get a context with `command` and `client`; `@p.on(name)` handlers an event with `name` and `data`; `@p.panel(id)` handlers a change with `panel`, `field`, `value` and `values`. `p.client` is a scripting client connected on first use (`python/formshot/client.py`, see [`PYTHON.md`](PYTHON.md)), named `plugin:<id>` on the channel. `p.toast(text)`, `p.log(text, level="info")` and `p.set_panel(panel, values)` talk to the window. `p.run()` answers messages one at a time until the service closes the input; a plugin that never calls it is run after its module ends. A handler that raises is logged with its traceback (a failing command also shows a toast) and the plugin keeps running. `print` goes to the log; standard input is not the plugin's to read. Use only the standard library; the plugin's own folder is on the import path.

## Service routes

All need the window key. Bus events: `plugin.state {id, state, reason}`, `plugin.log {id, level, text}`, `plugin.toast {id, text}`, `plugin.panel {id, panel, values}`.

| Route | Answer |
| --- | --- |
| `GET /api/plugins` | `{folder, plugins: [{id, name, version, description, author?, enabled, state, reason?, commands, panels, events, has_code, installed, source, materials?}]}`; `source` is `example` for an example (installed or not), `user` otherwise |
| `POST /api/plugins/{id}/enable` | the plugin, with `request` when the state is `needs_permission`; an example not yet installed is installed first; 403 when outside agents are blocked |
| `POST /api/plugins/{id}/disable` | the plugin; an open prompt is withdrawn |
| `POST /api/plugins/{id}/restart` | the plugin; 409 when it is not enabled or its code changed |
| `GET /api/plugins/{id}/log` | `{id, lines: [{t, level, text}]}` |
| `POST /api/plugins/{id}/command` `{command}` | `{ok}`; 404 for a command it does not declare, 409 when it is not running |
| `POST /api/plugins/{id}/panel` `{panel, field, value}` | `{ok, values, delivered}`; the value is checked against the field's kind; kept even when the plugin is not running |
| `GET /api/plugins/{id}/panel/{panel}` | `{id, panel, values}` |
| `POST /api/plugins/install` | multipart with one `.zip` part, or `{"template": "<new id>"}`, or `{"example": "<id>"}`; answers the plugin |
| `DELETE /api/plugins/{id}` | `{ok, id, data}` (the kept data folder) |
