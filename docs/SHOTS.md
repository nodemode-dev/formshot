# Shots

A shot is a named view of the product kept in the document: a designer saves "Hero front", "Detail top" and "Lifestyle dark" once, brings any of them back with one step, and renders them by name. This page describes what a shot keeps, its include flags, applying a shot, and rendering shots through the render queue. The code is `native/crates/fsh-scene/src/shots.rs` (with `shots/commands.rs`) and `native/crates/fsh-commands/src/ext/shots.rs`; the rationale is in `native/HASHOUT_LOG.md` under fsh-scene.

## What a shot keeps

Adding a shot captures the document as it is at that moment. Everything below is always captured; the include flags only decide what applying the shot restores, so a part turned on later brings back what was there when the shot was taken.

| Part | Include flag | What is kept |
| --- | --- | --- |
| Camera | `camera` | A copy of the active camera: position, target, up, lens (focal length, sensor, projection, shift, fisheye), depth of field, f-number, focus distance and aperture shape. A copy, not an index, so removing or editing a saved camera does not change the shot. |
| Image style | `image` | Exposure, display transform, white balance, tones and every other image style field. |
| Environment and ground | `environment` | The environment (sky, HDRI, studio or uniform, rotation, brightness, background, pins, dome, backplate and background image) and the ground. |
| Render settings | `render` | Size, samples, bounces, seed, passes and denoising. |
| Lights | `lights` | For every light node: on or off, power with its unit, and colour. Shape and placement are not kept. |
| Visibility | `visibility` | Every node's own visibility flag. |
| Variants | `variants` | The chosen material variant of each variant set and the active model set. |

A new shot includes everything unless its `include` argument says otherwise. Ids are short strings unique among the shots (`shot1`, `shot2`, ... when not given, the lowest free number), never changed by renaming and never shared by two shots; names are free text and editable.

Shots are stored in the document's `shots` block, in the order the user keeps them. A document without shots leaves the block out of the file, so projects written before shots existed load unchanged and save byte for byte.

## Commands

Every document command below is undoable, journalled and replayed exactly (add and update capture the state when the command is resolved, so redo puts back the same capture).

| Command | Arguments | What it does |
| --- | --- | --- |
| `shot.add` | `name?`, `id?`, `include?`, `index?` | Captures the current state as a new shot (last in the list unless `index` is given). |
| `shot.update` | `id`, `include?` | Recaptures the shot from the current document, keeping its id and name. |
| `shot.set` | `id`, `name?`, `include?` | Renames a shot or changes its include flags; the captured state is kept. |
| `shot.remove` | `id` | Removes a shot. |
| `shot.move` | `id`, `index` | Moves a shot within the list. |
| `shot.duplicate` | `id`, `new_id?`, `name?` | Copies a shot right after it ("Hero front copy" unless named). |
| `shot.apply` | `id` | Restores the included parts as one undo step. |
| `shot.list` | `id?`, `full?` | Each shot's id, name, include flags, a one-line summary, whether the document matches it now, and the nodes it names that are gone; `id` lists one shot, `full` adds the captured state under `state`. |
| `shot.render` | `ids?` and render.queue_add's arguments | Queues one render per shot. |

`include` is either an object of the flags to change (`{"render": false}` keeps everything else on) or a list of the parts to include (`["camera", "environment"]` turns the rest off). The flag names are `camera`, `image`, `environment`, `render`, `lights`, `visibility` and `variants`.

## Applying a shot

`shot.apply` restores, in one undo step, each part whose flag is on:

- **Camera.** When a saved camera already shows exactly the shot's view, it becomes the active camera. Otherwise the active camera takes the shot's view and lens and keeps its own name. One undo puts the camera back.
- **Image, environment and ground, render settings.** Replaced with the shot's. A backplate or background image whose picture has since been removed from the document is left out.
- **Visibility.** Every node the shot knows gets its visibility back. Nodes added after the shot was taken are left as they are.
- **Lights.** Every light the shot knows gets its on or off, power and colour back.
- **Variants.** The shot's variant choice is applied.

Lights and nodes that no longer exist are skipped, never an error: `shot.list` reports them under `missing`, and the resolved `shot.apply` in the history and journal lists them under `skipped`. Applying a shot the document already matches changes nothing visible.

## Rendering shots

`shot.render` takes every argument `render.queue_add` takes (folder, file name template, format and its options, size, samples, passes, camera, device, frame, label) except `project`, plus `ids`: the shots to render, in that order, or every shot in list order when absent. For each shot it applies the shot to a copy of the document and queues that copy, so the open document is never changed by rendering. The file name template knows the `{shot}` token, filled with the shot's name; the default template for shot renders is `{project}_{shot}_{pass}`. Queued jobs show as "Shot: <name>" unless a label is given, and frame numbers count on from `frame` across the shots.

```json
{"name": "shot.render", "args": {"folder": "/tmp/renders", "samples": 64, "format": "png"}}
```

With shots "Hero front" and "Detail top" in a project named Bottle this writes `Bottle_Hero front_beauty.png` and `Bottle_Detail top_beauty.png`.

## Stored form

The document's scene member holds `"shots": {"list": [...]}`, one object per shot in list order, and leaves `shots` out entirely when the list is empty. Each shot has `id`, `name`, `include` (all seven flags), `camera`, `image_style`, `environment`, `ground` and `render` in the same layout as the document's own blocks, `lights` (node id as a decimal string to `{visible, power, unit, colour}`), `visibility` (node id to a boolean) and `variants` (`{variants: {set id: variant id}, model_set}`, left out when nothing is chosen). Reading a project checks every shot as the document checks its own values and refuses two shots with one id.

```json
{"id": "shot3", "name": "Camera and lights",
 "include": {"camera": true, "environment": false, "image": false, "lights": true, "render": false, "variants": false, "visibility": false},
 "camera": {"name": "Camera", "position": [0.0, 1.6, 0.3], "target": [0.0, 0.2, 0.0], "focal_length_mm": 85.0, "...": "..."},
 "lights": {"13": {"visible": true, "power": 3000.0, "unit": "lumen", "colour": {"mode": "kelvin", "kelvin": 3200.0}}},
 "visibility": {"4": true, "5": true, "7": false, "9": true, "11": true, "13": true},
 "image_style": {"...": "..."}, "environment": {"...": "..."}, "ground": {"...": "..."}, "render": {"...": "..."}}
```

Commands in the history and the crash journal hold their resolved form: `shot.add` and `shot.update` carry the whole captured shot under `shot`, `shot.set` the full name and flags, `shot.duplicate` the new id and name, and `shot.apply` the nodes it skipped under `skipped`.

## See also

Material variants and model sets, and the configurator that combines variants, model sets and shots into options, are described in their own sections as they arrive.
