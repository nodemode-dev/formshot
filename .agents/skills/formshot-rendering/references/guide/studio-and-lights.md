# Studio and lights

Light the product: a studio preset first, then the environment, the ground and single lights.

1. `studio.list` lists the presets with `id`, `name`, `description` and `path`. `studio.apply {preset: <path>}` fits the preset's lights, environment, ground, cameras and look to the product in one undo step. Options: `nodes` (the product; every visible part by default), `front` (`+z`, `-z`, `+x`, `-x`), `centre`, `keep_cameras`, `keep_lights`. Applying another preset replaces the previous studio's light group.
2. `environment.set {values}` changes the sky, HDRI, rotation, `brightness` and `background` (`environment`, `colour` or `transparent`). Read the summary's `environment` block first.
3. `ground.set {values}` changes the floor: `shadow_catcher`, `reflection`, `roughness`, `height`.
4. `scene.add_light {name, light, transform}` adds one light. Shapes: `area_rect` (width, height), `area_disc`, `point`, `spot`, `sun`, sizes in metres. A light shines along its local -Z, so with no rotation a light in front of the product (+Z) faces it. Power is in `unit` lumen, candela, nit or lux.
5. `scene.set_light {id, values}` changes a light; `light.set_links {ids, list, nodes}` makes it skip parts (`exclude`) or light only some (`include`).

```json
{"name": "studio.list", "args": {}}
{"name": "studio.apply", "args": {"preset": "/tmp/formshot-library/studios/bright-catalogue.json", "nodes": [7]}}
{"name": "environment.set", "args": {"values": {"brightness": 0.8}}}
{"name": "ground.set", "args": {"values": {"reflection": 0.15, "roughness": 0.2}}}
{"name": "scene.add_light", "args": {"name": "Front fill", "light": {"shape": {"kind": "area_rect", "width": 0.3, "height": 0.3}, "power": 400, "unit": "lumen"}, "transform": {"translation": [0, 0.15, 0.6]}}}
{"name": "scene.set_light", "args": {"id": 16, "values": {"power": 250, "edge_softness": 0.5}}}
{"name": "light.set_links", "args": {"ids": [16], "list": "exclude", "nodes": [11]}}
```

The ids `16` above are the light `scene.add_light` answered in `created`. Check with a settled look: no blown highlights on the product, a visible contact shadow, and reflections that show its shape.
