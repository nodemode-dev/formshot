# Plugins

What a FormShot plugin is, how it reaches the engine, and what to check before suggesting one.

- A plugin is a folder `<home>/.formshot/plugins/<id>/` with a `plugin.json` manifest: `id`, `name`, `version`, `api: 1`, `description`, and optionally `main` (Python code), `materials` (a folder of material presets, no code), `commands` (menu entries), `panels` (fields drawn by the window) and `events` it listens to.
- Every plugin starts disabled. Enabling one with code asks the person in the window; a materials-only plugin needs no question. Never enable a plugin for the person or install one without being asked.
- A plugin with code runs as its own Python process and talks to the service over the scripting channel (`live-links-and-scripting`), so it sends the same catalogue commands as an agent, and the window's console shows them.
- `plugins/template/` in the FormShot folder is the starting point for a new plugin; `docs/PLUGINS.md` has the format, the Python API (`from formshot.plugin import Plugin`) and the life cycle.

```text
{"id": "colour-cycle", "name": "Colour cycle", "version": "1.0.0", "api": 1, "description": "Cycles the selected parts through colour sets", "main": "plugin.py", "commands": [{"id": "next", "title": "Next colour set", "menu": "Material"}], "events": ["selection"]}
```

A plugin works on what the person selected. These are the lines such a plugin sends, run here on the practice bottle with the cap selected:

```json
{"name": "selection.set", "args": {"ids": ["10"]}}
{"name": "scene.summary", "args": {}}
{"name": "library.list", "args": {"query": "red gloss", "limit": 3}}
{"name": "library.apply", "args": {"id": "plastic/abs-red-gloss", "nodes": [10]}}
{"name": "render.queue_add", "args": {"folder": "/tmp/formshot-plugin", "camera": "all", "width": 320, "height": 400, "samples": 16}}
```

The summary's `selection` lists the selected ids. A plugin that renders writes into the folder the person chose, or the agent output folder.
