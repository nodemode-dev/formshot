# FormShot agent guide

How to drive FormShot as an agent: read `rules` first, then the page for your task.

FormShot holds one document: a tree of groups and parts over shared meshes and materials, with cameras, an environment, a ground, an image style and render settings. Every change is a command from the engine's catalogue and one undo step. These pages say which commands to use, in what order, and how to check the result.

| Page | Read it to |
| --- | --- |
| `rules` | work safely: the rules every session follows |
| `practice` | build the practice bottle every example runs on |
| `open-and-frame` | open or import a model, read it, frame it |
| `dress-parts` | put library materials on parts and tint them |
| `studio-and-lights` | light the product with a studio preset, the environment, the ground and lights |
| `camera-and-lens` | place the camera, choose a lens, focus |
| `render-and-output` | look at the picture, render stills and queued files |
| `shots-and-configurator` | keep named shots, material variants and configurations, render them all |
| `export` | save the project, export models, a web configurator and a spin viewer |
| `live-links-and-scripting` | drive FormShot from a script or another program |
| `plugins` | what plugins are and what they may send |

## Examples

Each example is one JSON line, `{"name": <command>, "args": {...}}`. The same line works everywhere:

- MCP: call the tool named like the command with `args` as its arguments (in the `standard` profile, `formshot_run` runs any command by name).
- The scripting channel: the `command` op with `name` and `args`.
- A shell: `formshot-engine dispatch` reads one such line per request, with an `"id"` added.

Ids in examples (`7` the bottle group, `8` to `11` its parts, material keys from `12`) are the practice bottle's after `file.open`. Yours come from `scene.summary`: never copy an id from this guide.

```json
{"name": "help.guide", "args": {}}
{"name": "help.guide", "args": {"page": "rules"}}
```
