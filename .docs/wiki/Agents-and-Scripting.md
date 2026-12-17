# Agents and Scripting

Everything the window does is a command of the engine's catalogue, and agents, scripts, plugins and other programs call the same commands. This page says how each of them gets in. The full descriptions are `docs/HEADLESS.md`, `docs/MCP.md`, `docs/SCRIPTING.md`, `docs/PYTHON.md`, `docs/PLUGINS.md`, `docs/LIVE-LINK.md` and `docs/CLI.md` in the repository, and `integrations/blender/README.md` for the Blender add-on. Rendering from the command line is on [Rendering and Output](Rendering-and-Output).

## An agent over MCP, with no window

`./formshot mcp` is the MCP server on stdio. When no FormShot service answers, it starts one without a window (`./formshot serve --headless`) and stops it when the client goes away; a service that was already running, with its window, is used as it is. An agent can open a model, dress its parts with library materials, apply a studio preset and a camera view, and render a picture to a file and look at it, with MCP tools and nothing else.

With no window there is nobody to ask, so the setting `agents.headless` decides: `allow` (the default) lets outside agents run what their profile offers, and `refuse` lets them read only. In both, an agent reads and writes files only in the projects folder, `~/.formshot/agent-output`, the temporary folder, FormShot's library and the folders named in `FORMSHOT_AGENT_PATHS`; a render or export sent without a path goes into the agent output folder. A FormShot with its window open keeps its old rule: reading needs no yes, the first change asks in the window. Choosing Blocked in Preferences refuses every outside agent, headless or not.

## Profiles and the guide

An agent sees the tools of a profile. `standard`, the default for outside agents, holds the curated `formshot_*` tools (scene, materials, library search and apply, studio and camera, look, render, export, batch and the rest) and every read-only command. Commands that change the scene are reached through those tools or through `formshot_run`, which runs any command by name. `full` adds every command as a tool under its dotted name, and `restricted` takes away the tools that let the caller choose file paths. A person picks the profile for a client with `FORMSHOT_MCP_PROFILE` or for everyone with Preferences > Agents and Scripting.

The first thing an agent should read is the guide: `formshot_guide` (or the command `help.guide`, or `formshot-engine guide` in a shell) lists twelve short pages, starting with the rules, and gives each with examples that are one JSON command line each. `./formshot agents sync` copies the pages into the rendering skill, and `./formshot agents check` checks that every example names a command and arguments the catalogue allows.

## The scripting channel and Python

While the service runs it listens on a free port of 127.0.0.1 and writes `~/.formshot/scripting.json` (readable by you only) with the port and a token. A program that holds the token runs any catalogue command, runs a list of commands as one batch with one undo step (and undoes what ran if one fails), asks for the guide and the catalogue, and subscribes to events: selection, saved, opened, imported, render finished and document changed. Holding the token means it is your own program, so the channel never asks in the window. Preferences > Agents and Scripting or `FORMSHOT_SCRIPTING=0` turns it off.

`./formshot script my_script.py` runs a Python script with FormShot's client, written with the standard library only, on its import path:

```python
import formshot

fs = formshot.connect()
for camera in fs.scene.summary()["cameras"]:
    fs.camera.set_active(index=camera["index"])
    fs.render.still(path=f"/tmp/{camera['name']}.png", width=1280, height=720, samples=64)
```

Every command is a method (`fs.material.apply(...)`), a batch is `with fs.batch("label"):`, and `fs.on("render_finished", callback)` listens. `--service` starts a headless service first when none answers. `python/examples/` holds scripts that render every camera, dress parts by their names and export in several formats at once.

## The console

View > Console (Ctrl or Cmd+backquote) opens a console over the bottom of the viewport. Type a command and its arguments (`material.apply key=3 part=12`, values read as JSON where they parse) or a raw JSON line; Tab completes names, Up recalls earlier lines and `help` lists the commands. It also shows what scripts, plugins, live links and MCP agents do, each source in its own colour.

## Plugins

A plugin is a folder with a plugin.json manifest (read by `backend/app/plugins/manifest.py`), in `~/.formshot/plugins/`. It can be a pack of material presets, or Python code that adds commands to the menus and the palette, draws panels from a list of fields, and reacts to events. The Plugins menu opens the Plugins window, which lists them with their state, enables, disables and restarts them, shows each one's log, installs one from a ZIP, a template or an example, and removes it.

A plugin starts disabled. A pack of materials only is enabled with no question; a plugin with code asks for your yes first, and asks again when its code changes. Each plugin with code runs as its own process with the powers of a script, so a plugin that crashes takes nothing else down. The repository's `plugins/` folder holds five examples (a pack of anodised metals, colourways, render every camera, auto materials and mood grades) and a template to copy.

## Live links and Blender

A live link keeps the objects of another program in a group of FormShot's own. The program sends its meshes, placement and a first material; FormShot applies each sync as one undo step, and from then on the materials, names, labels and visibility of the parts are yours, so nothing you did is lost when the next change arrives. Objects deleted in the other program are hidden, not removed.

FormShot Link, the add-on in `integrations/blender/`, is the first client (Blender 4.2 and later). Install its zip, start FormShot, and in Blender's sidebar (N) open the FormShot tab: Connect, Send All, Send Selected, Auto Sync (changes go out after a quarter second without edits) and Mirror Camera. It has been run in headless Blender 4.2 and 4.5 against a stand-in for the channel; it has not yet been run in Blender's window or against the finished service.

## Keep in sync for hand-offs

A hand-off from FormSculpt, FormSurface (when it sends a mesh) or FormCAD can be switched to Keep in sync in File > Open a Hand-off: whenever the app saves a new version, FormShot reads the file again with the parts keeping their ids and materials, as one undo step. See [Import](Import) and [CAD and Hand-offs](CAD-and-Hand-offs).

## Limits

- The headless service, the channel, plugins and the Blender add-on have run on Linux only; Windows and macOS are not run.
- No plugin sandbox beyond the process: a plugin you enable has the powers of a script.
- The channel has no way to ask a question in the window; it either runs a command or is refused when agents are blocked.
- Keep in sync has run against stand-in writers of the Form apps, not the apps themselves.
