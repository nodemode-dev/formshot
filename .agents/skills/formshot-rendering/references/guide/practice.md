# Practice bottle

Build the small bottle every example in this guide runs on, and write it to a GLB you can open.

Run these lines in order on a new document. The bottle is 25 cm tall: a body, a shoulder, a cap and a label sleeve under one group. `export.model` writes it, and `file.open` reads it back the way a person's model arrives.

```json
{"name": "file.new", "args": {"title": "Bottle"}}
{"name": "scene.add_group", "args": {"name": "Bottle"}}
{"name": "scene.add_primitive", "args": {"name": "Body", "parent": 1, "primitive": {"kind": "cylinder", "radius": 0.035, "height": 0.18}, "transform": {"translation": [0, 0.09, 0]}}}
{"name": "scene.add_primitive", "args": {"name": "Shoulder", "parent": 1, "primitive": {"kind": "sphere", "radius": 0.035}, "transform": {"translation": [0, 0.18, 0]}}}
{"name": "scene.add_primitive", "args": {"name": "Cap", "parent": 1, "primitive": {"kind": "cylinder", "radius": 0.016, "height": 0.04}, "transform": {"translation": [0, 0.23, 0]}}}
{"name": "scene.add_primitive", "args": {"name": "Label", "parent": 1, "primitive": {"kind": "cylinder", "radius": 0.0355, "height": 0.08, "capped": false}, "transform": {"translation": [0, 0.08, 0]}}}
{"name": "export.model", "args": {"path": "/tmp/formshot-bottle.glb"}}
{"name": "file.open", "args": {"path": "/tmp/formshot-bottle.glb"}}
{"name": "scene.summary", "args": {}}
```

After `file.open` the summary shows group `6` (the file), group `7` (Bottle), parts `8` Body, `9` Shoulder, `10` Cap and `11` Label, all wearing material `5` (Default). Materials made later take keys from `12` on. The other pages start from this state.

Paths: the examples write into `/tmp`. `render.still` and `export.model` need their folder to exist; `render.queue_add` and the exports that take a `folder` create it. Studio preset paths come from `studio.list`; the runs behind these pages had the library at `/tmp/formshot-library`.
