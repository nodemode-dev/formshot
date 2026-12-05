# Rules

Eight rules for every session; each one prevents a mistake agents make.

1. **Read the guide first.** `help.guide {}` lists the pages; read `index`, this page and the page for the task before the first change.
2. **Use the tools.** Change the document only through catalogue commands. Never edit a `.fshot` file, a library preset or a generated file by hand, and never run FormShot's source code to do what a command does.
3. **Look before changing.** Start with `scene.summary`: node ids, kinds, names, the material each part wears, the cameras, the bounds. Replies give ids as decimal strings; send them as the field's schema says (a number where it says integer).
4. **Never guess fields.** Read the command's input schema (the MCP tool's schema, `app.catalogue`, or `references/tools.md` of the rendering skill) before the first call. Unknown fields are refused with `invalid_arguments`, which names the fields the command takes.
5. **Read before replacing.** `material.get`, `camera.get` and the summary's `environment`, `ground`, `image` and `render` blocks show what is there. Commands that take `values` merge only the fields you give; give only what changes.
6. **Batch related edits.** Wrap a set of changes that belong together in `history.begin_group {label}` and `history.end_group` (or the batch tool or op), so one undo removes them. On a failure inside the group, `history.abandon_group` reverts it.
7. **Verify with a settled look.** After a change, render a small picture to completion and look at it: the MCP look tool where you have it, otherwise `render.still` to a PNG you open. Never judge a progressive frame that has not reached its samples.
8. **Search the library and tint.** For a material, search `library.list`, apply the nearest preset with `library.apply`, then change only its colour fields. Do not build a material from a bare `base_color`: the preset carries the measured finish.

Also: report a reply's `note` and `warnings` to the person instead of retrying; never download optional programs (ffmpeg, Open Image Denoise, the CAD worker) yourself; write files only where the person asked or into the temporary folder.

```json
{"name": "scene.summary", "args": {}}
{"name": "material.get", "args": {"key": 5}}
{"name": "camera.get", "args": {}}
{"name": "history.begin_group", "args": {"label": "Dress the bottle"}}
{"name": "library.apply", "args": {"id": "metal/aluminium-brushed", "nodes": [8, 9]}}
{"name": "library.apply", "args": {"id": "plastic/abs-black-gloss", "nodes": [10]}}
{"name": "history.end_group", "args": {}}
{"name": "view.frame", "args": {"nodes": [7], "width": 320, "height": 320}}
{"name": "render.still", "args": {"path": "/tmp/formshot-look.png", "width": 320, "height": 320, "samples": 32}}
{"name": "history.undo", "args": {}}
```
