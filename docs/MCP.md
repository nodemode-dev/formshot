# MCP tools

FormShot's service answers the Model Context Protocol at `POST /mcp` on 127.0.0.1 (JSON-RPC over HTTP; `./formshot mcp` bridges stdio to it). An agent reaches the engine's document through tools: curated `formshot_*` tools written for agents, and the engine's own catalogue commands under their dotted names. Which tools an agent sees depends on its profile. The endpoint is `backend/app/routers/mcp.py`; the curated tools and the profiles live in `backend/app/mcptools/` (`curated.py`, `patina.py`, `profiles.py`, `places.py`). The rationale is in `backend/HASHOUT_LOG.md`.

## Profiles

| Profile | Tools |
| --- | --- |
| `full` | every curated tool and every catalogue command (the behaviour before profiles, plus the curated tools) |
| `standard` | every curated tool and every read-only catalogue command |
| `restricted` | `standard` without file paths chosen by the caller: no `formshot_run`, `formshot_import`, `formshot_save_as` or `formshot_export`; `formshot_render` takes no path and writes only into the agent output folder; `formshot_open` opens files only from the projects folder, the agent output folder and the temporary folder; read-only catalogue commands that take a path are left out; a batch refuses commands that write files or name a path anywhere in their arguments |

An agent tab of the window (it carries `x-formshot-tab`) is entitled to `full`, and every other agent to the setting `agents.mcp_profile`, or `standard`. The header `x-formshot-mcp-profile` or the query `?profile=` may narrow that (full, then standard, then restricted) and never widen it: asking for a wider profile gets the one the caller is entitled to. `./formshot mcp` sends the header from `FORMSHOT_MCP_PROFILE`. An unknown name is answered with JSON-RPC error -32602 and HTTP 400, whatever the method. A tool outside the caller's profile is "No tool named ... in the ... MCP profile".

## Curated tools

| Tool | What it does | Engine commands | Hints |
| --- | --- | --- | --- |
| `formshot_guide` | the guide's index, or one page with its examples; says plainly when the engine has no guide | `help.guide` | read-only |
| `formshot_scene` | document, counts, world bounds, nodes, materials with their parts, cameras, environment, ground, image, render size, selection, history | `scene.summary`, `view.bounds` | read-only |
| `formshot_nodes` | nodes filtered by name words and kind | `scene.summary` | read-only |
| `formshot_materials` | materials with the parts wearing each; with `key`, one material in full | `scene.summary`, `material.get` | read-only |
| `formshot_command_help` | one command's description, schema and hints; close names when unknown | the catalogue | read-only |
| `formshot_run` | any catalogue command by name (not in restricted) | the named command | destructive |
| `formshot_batch` | commands in order as one undo step with a label; the first failure undoes what ran and names the index | `history.begin_group`, the commands, `history.end_group` or `history.abandon_group` | destructive |
| `formshot_undo`, `formshot_redo` | one step back or forward | `history.undo`, `history.redo` | not destructive (undo takes it back) |
| `formshot_select` | select nodes | `selection.set` | idempotent |
| `formshot_frame` | frame nodes or everything | `view.frame` | idempotent |
| `formshot_look` | a quick denoised render of the active camera, at most 768 pixels on the long side, answered as an image | `render.still` into a temporary file | read-only |
| `formshot_library_search` | presets by words, category or shelf | `library.list` | read-only |
| `formshot_library_apply` | a preset on parts, optionally tinted (`#rrggbb` or ACEScg) in the same undo step | `library.apply`, `scene.set_part_colour` | idempotent |
| `formshot_studio_list` | studio presets with lights and views | `studio.list` | read-only |
| `formshot_studio_apply` | a preset by id or name (an absolute `.json` path outside restricted) | `studio.apply` | |
| `formshot_camera_set` | choose a saved camera, turn to a named view (front, back, left, right, top, three_quarter, three_quarter_left, low_hero), place it, change the lens, frame; one undo step | `camera.set_active`, `camera.set`, `view.frame`, `camera.get` | |
| `formshot_open` | open a project or a model as a new document; answers the scene | `file.open` | destructive |
| `formshot_import` | add a model to the document (not in restricted) | `file.import` | |
| `formshot_save` | save to the document's own path; a never-saved document goes into the agent output folder | `file.save` | destructive, idempotent |
| `formshot_save_as` | save to a new `.fshot` path (not in restricted) | `file.save` | destructive, idempotent |
| `formshot_render` | queue a final render, wait up to `timeout` seconds (default 180, at most 600), answer the files and a 768 pixel picture; without a path into the agent output folder | `render.queue_add`, `render.queue_list`, `render.output_thumbnail` | destructive |
| `formshot_export` | `kind` model (glb, obj, stl, ply, usda, usdc, usd, usdz) or picture (png, hdr, exr still), without a path into the agent output folder (not in restricted) | `export.model`, `render.still` | destructive |
| `formshot_queue` | the render queue | `render.queue_list` | read-only |
| `formshot_stop` | cancel one job, or every unfinished job and the preview render | `render.queue_cancel`, `render.stop` | destructive, idempotent |
| `formshot_formmaterials_info` | what FormMaterials has (its presets by shelf or by words, guide, nodes, shapes) and whether it is on this computer; see [`FORMMATERIALS.md`](FORMMATERIALS.md) | none: the service answers it | read-only |
| `formshot_formmaterials_preview` | draws a recipe, by id or as text, and answers the picture; a mistake in the text comes back with its line | none | read-only |
| `formshot_formmaterials_apply` | a FormMaterials preset into the document, on `nodes` when given, in one undo step; `name` keeps the recipe among the person's own | `material.import_maps`, `material.assign` | |
| `formshot_formmaterials_shape` | builds one of the four models of FormMaterials and adds it, standing on the floor | `file.import` | |

Every tool in `tools/list` carries all four MCP hints as true or false: `readOnlyHint`, `destructiveHint`, `idempotentHint` and `openWorldHint` (always false: FormShot reaches nothing outside this computer). A curated tool declares the four in its `@tool(...)` line and the module refuses to load when one is missing. Destructive here means a change the document's undo cannot take back: replacing the open document, writing or overwriting a file on disk, or cancelling render work. A change inside the document is one undo step and is not destructive. A catalogue command takes `readOnlyHint` from the engine's catalogue; when the catalogue gives no other hint, a command that is not read-only is destructive and not idempotent (`profiles.hints`).

Arguments are checked before anything runs: an unknown argument, a missing required one or a wrong type is a tool error naming what the tool takes. Engine failures come back as tool errors (`isError`) with the engine's sentence. Pictures come back as MCP image content (`image/png`, base64) beside a text part, the same facts in `structuredContent`.

The agent output folder is `<home>/.formshot/agent-output` (`<home>` is `FORMSHOT_HOME` if set, else the user's home), made 0700. Files placed there by default take the document's title, with `_2`, `_3` added rather than replacing a file; `formshot_render`'s default name is `{project}_{camera}_{date}_{time}`.

## Consent and traffic

Read-only tools and read-only catalogue commands run without asking. Every other tool goes through the consent rules of `backend/app/agent/consent.py`, once per call: a batch asks once for all its commands, and `formshot_run` and `formshot_batch` ask only when a command they carry changes something. An agent tab's token skips the prompt; `blocked` refuses every tool.

Each `tools/call` publishes `agent.traffic` on the service's event bus: `{"source": "mcp", "client": <x-formshot-agent or "mcp">, "name": <tool>, "ok": bool, "ms": int, "label"?: <batch label>}`. The window's console shows it.

## Example

```json
{"jsonrpc": "2.0", "id": 7, "method": "tools/call", "params": {"name": "formshot_library_apply", "arguments": {"id": "metal/aluminium-anodised-blue", "nodes": ["12"], "colour": "#c0392b"}}}
```
