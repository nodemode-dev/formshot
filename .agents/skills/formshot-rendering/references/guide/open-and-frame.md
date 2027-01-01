# Open and frame a model

Open or import a model, read what arrived, and frame the camera on it.

- `file.open {path}` replaces the document with the file: a `.fshot` project, or a model (glb, gltf, obj, stl, ply, 3mf, fbx, usd, usdz, 3dm, ifc, step, iges) brought in as a new document. Ask before replacing a document with unsaved changes (`scene.summary` `dirty`).
- `file.import {path}` adds a model to the open document as one undo step. Options: `units`, `up_axis`, `stand_on_floor` (default true), `center`, `merge`, `template` (a material template applied on arrival).
- A rigged glTF or GLB arrives posed as the file stands. `clip` (a clip's name or number) and `clip_time` (seconds) of `file.import` take a moment of one of its clips instead; the warnings of `import.probe` list them.
- For a large model or a CAD file, `import.probe {path}` first says what it holds, and `import.start {path}` imports it in the background: poll `import.status {job}` until `state` is `done`; the document changes on the first command after that.
- Read the result with `scene.summary`: `nodes` (id, kind, name, parent, material), `materials`, `cameras`, `bounds` (metres, Y up). Imported nodes carry `source.path` and `source.node` metadata.
- `view.frame {nodes, fill}` moves the active camera, keeping its direction, so the nodes fill that share of the frame (0.8 by default); `view.bounds {nodes}` gives their centre and radius. `selection.set {ids}` selects parts for the window and for plugins.

```json
{"name": "import.probe", "args": {"path": "/tmp/formshot-bottle.glb"}}
{"name": "file.open", "args": {"path": "/tmp/formshot-bottle.glb"}}
{"name": "scene.summary", "args": {}}
{"name": "view.bounds", "args": {"nodes": ["7"]}}
{"name": "view.frame", "args": {"nodes": ["7"], "fill": 0.7}}
{"name": "selection.set", "args": {"ids": ["10"]}}
{"name": "import.start", "args": {"path": "/tmp/formshot-bottle.glb", "name": "Second bottle", "center": true}}
{"name": "import.status", "args": {"job": 1}}
```

Check: the summary's `counts` match what you expected (parts, triangles), `report.warnings` of the import are read, and the model stands on the ground (`bounds.min[1]` near 0) unless the person wanted otherwise.
