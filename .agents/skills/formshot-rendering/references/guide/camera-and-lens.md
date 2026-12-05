# Camera and lens

Place the camera, choose the lens and focus, using the saved cameras of the document.

- `camera.get {index}` reads one camera with every lens field and what follows from them (coverage angles, aperture, focus in force); without `index`, the active camera.
- `camera.set {index, values}` changes only the fields given: `position`, `target`, `up` (metres, Y up), `focal_length_mm`, `sensor_width_mm`, `f_number`, `focus_distance`, `depth_of_field`, `projection` and the projection's own fields (`camera.lens_kinds` lists which projection reads which).
- `view.frame {nodes, fill}` fits the product after a lens change, keeping the direction. Change the lens first, then frame.
- `camera.add {camera, activate}` keeps another view; `camera.set_active {index}` chooses the camera that renders. A camera looking straight down needs an `up` that is not vertical.
- Depth of field: `depth_of_field: true` with an `f_number`; `camera.pick_focus {x, y}` focuses on the part under a point of the picture (fractions, 0 at the top left).
- Product lenses: 50 to 100 mm for a natural look, 100 mm and longer for a flat, catalogue look; wide lenses distort small products.

```json
{"name": "camera.get", "args": {}}
{"name": "camera.set", "args": {"index": 0, "values": {"focal_length_mm": 85}}}
{"name": "view.frame", "args": {"nodes": [7], "fill": 0.75}}
{"name": "camera.add", "args": {"camera": {"name": "Top down", "position": [0, 1.2, 0], "target": [0, 0.12, 0], "up": [0, 0, -1], "focal_length_mm": 70}, "activate": true}}
{"name": "view.frame", "args": {"nodes": [7]}}
{"name": "camera.set_active", "args": {"index": 0}}
{"name": "camera.set", "args": {"index": 0, "values": {"depth_of_field": true, "f_number": 2.8}}}
{"name": "camera.pick_focus", "args": {"x": 0.5, "y": 0.5}}
{"name": "camera.lens_kinds", "args": {}}
```

Check: `camera.get` `coverage_deg` and a settled look; the product is whole in the frame with room around it.
