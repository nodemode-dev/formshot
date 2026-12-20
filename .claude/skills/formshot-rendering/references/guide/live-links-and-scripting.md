# Live links and scripting

Drive FormShot from a script or keep another program's scene in step with it.

## The scripting channel

A running FormShot service writes `<home>/.formshot/scripting.json` (`port`, `token`, `version`, `headless`). Connect to `127.0.0.1:<port>` and send one JSON object per line; every request carries `id` and `token`, and replies carry the same `id` with `result` or `error {code, message}`. Replies may come out of order. The token is a secret: never print or log it.

```text
{"id": 1, "token": "<token>", "op": "hello", "client": "my-script", "capabilities": []}
{"id": 2, "token": "<token>", "op": "command", "name": "scene.summary", "args": {}}
{"id": 3, "token": "<token>", "op": "batch", "label": "Dress the bottle", "commands": [{"name": "library.apply", "args": {"id": "metal/aluminium-brushed", "nodes": [8, 9]}}]}
{"id": 4, "token": "<token>", "op": "guide", "page": "rules"}
{"id": 5, "token": "<token>", "op": "events", "subscribe": ["selection", "render_finished"]}
```

`batch` runs its commands as one undo step; the first failure undoes the rest and answers its index. `./formshot script file.py` runs a Python script with FormShot's client on its path (`docs/PYTHON.md`). Every command a script sends shows in the window's console.

## Live links

A modelling program links its scene with `link.hello`, then sends `link.sync` with the objects that changed (`key`, `name`, `parent`, a column-major `matrix` in metres with Y up, optional `mesh` as base64 arrays and a `material`, which in protocol 2 may name a `type` or library `preset` and carry `surface` parameters and `textures`), and `link.camera` to mirror its view. Each sync is one undo step under a group of its own; FormShot keeps the materials, labels and visibility a person sets on linked parts, and the link owns geometry and placement. A material is used on first arrival, or kept up to date with `material_policy: "client"` until the person edits it. `link.status` and `link.forget` manage links. The protocol is in `docs/LIVE-LINK.md`.

## Commands scripts use most

The examples below run as they are on the practice bottle: a labelled group of edits, a check of the revision counters, and the version.

```json
{"name": "app.version", "args": {}}
{"name": "history.begin_group", "args": {"label": "Script: dress the bottle"}}
{"name": "library.apply", "args": {"id": "metal/aluminium-brushed", "nodes": [8, 9]}}
{"name": "scene.set_metadata", "args": {"id": 8, "key": "script.dressed", "value": "yes"}}
{"name": "history.end_group", "args": {}}
{"name": "scene.summary", "args": {}}
```

Every dispatch reply carries `meta {revision, content_revision}`: compare them with the last values to notice changes others made, instead of reading the whole summary again.
