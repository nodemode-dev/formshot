# Shots and configurator

Keep named views, material variants and product configurations, and render each of them.

- **Shots.** `shot.add {name}` keeps the current camera, image style, environment and ground, render settings, lights, visibility and variant choices; `shot.apply {id}` brings one back in one undo step; `shot.list` lists them with whether the document matches each now. `shot.render {folder, ...}` queues one render per shot (the document itself does not change).
- **Variants.** `variant.add_set {name, parts}` makes a set (such as Colourway) over parts. Dress the parts, then `variant.capture {set, name}` keeps what they wear as a variant; repeat per colourway. `variant.select {set, variant}` switches. Ids are answered (`set1`, `variant1`, ...).
- **Configurator.** `config.add_option {name, choices}` adds something the customer picks; each choice has `actions` (`variant`, `model_set`, `shot`, `show`, `hide`, `material`). `config.add_rule` adds requires or excludes rules. `config.select {option, choice}` picks; `config.list` lists every valid configuration; `config.render_all {folder, ...}` queues one render each (`{config}` in `name`).
- Poll `render.queue_list` for the queued jobs, as in `render-and-output`.

```json
{"name": "shot.add", "args": {"name": "Hero"}}
{"name": "variant.add_set", "args": {"name": "Colourway", "parts": [10]}}
{"name": "library.apply", "args": {"id": "plastic/abs-black-gloss", "nodes": [10]}}
{"name": "variant.capture", "args": {"set": "set1", "name": "Black"}}
{"name": "library.apply", "args": {"id": "plastic/abs-red-gloss", "nodes": [10]}}
{"name": "variant.capture", "args": {"set": "set1", "name": "Red"}}
{"name": "variant.select", "args": {"set": "set1", "variant": "variant1"}}
{"name": "config.add_option", "args": {"name": "Cap colour", "choices": [{"name": "Black", "actions": [{"kind": "variant", "set": "set1", "variant": "variant1"}]}, {"name": "Red", "actions": [{"kind": "variant", "set": "set1", "variant": "variant2"}]}]}}
{"name": "config.list", "args": {}}
{"name": "config.select", "args": {"option": "option1", "choice": "choice2"}}
{"name": "config.render_all", "args": {"folder": "/tmp/formshot-configs", "width": 320, "height": 400, "samples": 16}}
{"name": "shot.render", "args": {"folder": "/tmp/formshot-shots", "width": 320, "height": 400, "samples": 16}}
{"name": "render.queue_list", "args": {}}
```

Check: `config.check` names problems in the rules; `shot.list` `missing` lists nodes a shot names that are gone.
