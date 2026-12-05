# Export

Save the project, export the model to other programs, and write a web configurator or a spin viewer.

- `file.save {path}` writes the `.fshot` project (everything, textures included); without `path` it saves where the document came from. Saving a model opened from a GLB needs a `path`.
- `export.formats` lists the model formats with what each carries and the options it reads. `export.model {path}` writes glb, obj, stl, ply, usda, usdc or usdz by the extension; `bake: true` turns materials a format cannot carry into pictures, `native: true` (glb) lets FormShot reopen its own materials exactly, `selection_only` exports the selection. Read the reply's `warnings`: they list what the format dropped.
- `export.web {folder, mode}` writes a page that opens from disk: `3d` an interactive viewer with one variant per configuration, `images` one rendered picture per configuration (poll `export.web_status {folder}`), `both`.
- `export.spin {folder, columns, rows}` renders views around the product and writes a page that turns it by dragging; poll `export.spin_status` until `done`.
- `render.queue_add` writes pictures; see `render-and-output`.

```json
{"name": "file.save", "args": {"path": "/tmp/formshot-bottle.fshot"}}
{"name": "export.formats", "args": {}}
{"name": "export.model", "args": {"path": "/tmp/formshot-bottle-out.glb", "native": true}}
{"name": "export.model", "args": {"path": "/tmp/formshot-bottle.usdz"}}
{"name": "export.web", "args": {"folder": "/tmp/formshot-web", "mode": "3d"}}
{"name": "export.spin", "args": {"folder": "/tmp/formshot-spin", "columns": 12, "width": 240, "height": 300, "samples": 8}}
{"name": "export.spin_status", "args": {}}
```

Check: the reply's `path` or `files`, its `warnings`, and for pages, that `index.html` is in the folder.
