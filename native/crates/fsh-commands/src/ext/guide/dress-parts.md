# Dress parts with library materials

Find a library preset, apply it to parts, and tint it when the colour is not in the library.

1. Search: `library.list {query}` ranks presets by name, tags, category and type (`limit`, `category`, `shelf` narrow it). Ids look like `metal/aluminium-brushed`; never invent one.
2. Read: `library.get {id}` shows the preset and the material it makes.
3. Apply: `library.apply {id, nodes}` builds the material (or reuses an identical one) and puts it on the parts under `nodes`, one undo step. `scope` widens it: `group` (every part of the parent group) or `same_material` (every part wearing the same material as the given part). The reply's `material` is the new key.
4. Tint: for a colour the library lacks, apply the nearest preset of the right substance and finish, then `material.set_params {key, values: {base_color}}` on the key it answered. Colours are scene-linear ACEScg triples. Leave roughness, metalness and the rest as the preset set them.
5. Share: `material.assign {ids, material}` puts an existing material on more parts.
6. Many parts at once: `template.list`, then `template.preview {id}` and `template.apply {id}` dress parts by their names and imported material names.

```json
{"name": "library.list", "args": {"query": "aluminium", "limit": 5}}
{"name": "library.get", "args": {"id": "metal/aluminium-brushed"}}
{"name": "library.apply", "args": {"id": "metal/aluminium-brushed", "nodes": [8, 9]}}
{"name": "library.list", "args": {"query": "gloss black", "limit": 5}}
{"name": "library.apply", "args": {"id": "plastic/abs-black-gloss", "nodes": [10]}}
{"name": "library.apply", "args": {"id": "paint/matte-white", "nodes": [11]}}
{"name": "material.get", "args": {"key": 14}}
{"name": "material.set_params", "args": {"key": 14, "values": {"base_color": [0.62, 0.05, 0.04]}}}
{"name": "material.assign", "args": {"ids": [10], "material": 12}}
{"name": "template.preview", "args": {"id": "colour-plastics"}}
```

Check: `scene.summary` shows each part with the material you meant, then take a settled look (`render-and-output`).
