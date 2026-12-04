# Shots

A shot is a named view of the product kept in the document: a designer saves "Hero front", "Detail top" and "Lifestyle dark" once, brings any of them back with one step, and renders them by name. This page describes what a shot keeps, its include flags, applying a shot, the Shots page in the window, material variants and model sets, and rendering shots through the Final Render window and the render queue. The code is `native/crates/fsh-scene/src/shots.rs` (with `shots/commands.rs`) and `native/crates/fsh-commands/src/ext/shots.rs`; the rationale is in `native/HASHOUT_LOG.md` under fsh-scene.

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

## The Shots page

The Shots page of the inspector holds three lists that work together: Shots, Material variants and Model sets. It follows the document live: undo, a change made by an agent or by another page shows in the lists at once, and a gesture on the page is one undo step.

**Shots.** Each row shows a grip for dragging, the shot's name, a one-line summary, a mark when the document matches the shot now, and an apply button. Add shot makes a row and opens its name for editing. Click selects (Ctrl or Cmd toggles, Shift selects a range, Escape clears), double-click or Enter applies, F2 renames, Alt with Up or Down moves, Delete removes. The options button of a row offers Rename, Recapture from the current view, Duplicate, Move up, Move down, the seven include flags and Remove. A summary line also says how many nodes the shot names that are gone.

**Material variants.** Each variant set is a block with its name (renamed in place), the number of parts it covers, a capture button and an options menu (rename, capture, move, remove set). Variants are chips with a swatch of their colours; the active one is marked, and a chip is drawn dashed when it was chosen but the parts no longer wear it. Click or Enter chooses a variant, Left and Right move between chips and choose, double-click or F2 renames, drag or Alt with Left or Right reorders, Delete removes. Add set from selection covers the parts and groups selected in the scene. Hovering or focusing a chip shows what choosing it would change (the `variant.diff` answer).

**Model sets.** Each row shows the name, how many nodes the set shows and a mark for the chosen set. Click or Enter chooses it. Add from what is shown makes a set from what is visible now.

**Render.** The Render button says "Render selected shots" when rows are selected and "Render all shots" otherwise, and the sliders button opens the Final Render settings. Both go through the Final Render window, described under Rendering shots below. The command palette has New Shot and Render All Shots.

## Material variants

A product often comes in several looks: the same bottle in Red, Graphite and White, a shoe in three colourways. A **variant set** names the parts that change between looks (for example "Colourway" covering the body and the lid); each **variant** in it ("Red", "Graphite") records the material every covered part wears in that look. Choosing a variant puts those materials on the parts in one step, and Undo puts the previous ones back. One variant per set is active; a document can hold several sets (a colourway and a trim finish, say) that are chosen independently.

Listing a group as a covered part stands for every part inside it at the time a variant is made, so covering the whole product is one step.

The quickest way to make variants is to style the product by hand and capture it: `variant.capture` records what every covered part wears now as a new variant and makes it active. Do this once per look. A variant can also be added directly with one material for every covered part (`"materials": 40`) or a material per part or group (`"materials": {"12": 40, "13": 41}`), and changed, renamed, reordered or removed later. Renaming never changes an id.

Before choosing, `variant.diff` shows which parts would change material. `variant.list` shows every set with its parts, the active variant, whether the parts still wear it (a hand edit after choosing makes it no longer applied), and a swatch colour per variant from the base colour of the material most of its parts wear.

Materials used only by variants stay in the project even though no part wears them at the moment; `variant.list` lists them under `variant_materials`. If a part or a material a variant names is removed later, choosing the variant skips it and changes everything else; the list and the diff show what was skipped and why (missing part, not a part, locked, missing material). Locked parts are skipped too.

## Model sets

A model set is an arrangement of the product: "Closed lid", "Open lid", "With strap". Each lists the nodes it shows. Choosing one shows its nodes and hides the nodes listed only by the other model sets; nodes that belong to no model set (the base of the product, the studio lights) are never touched. A node listed in the chosen set and in another set stays shown.

Adding a model set without listing nodes takes what is visible now: the visible parts and groups directly under each visible top-level group (and visible top-level parts), never lights or cutaways. The usual workflow is to hide and show nodes until the product looks right, add a model set, and repeat for each arrangement.

## Variant choices

What is chosen (the active variant of each set and the active model set) is a variant choice. A shot stores one when its `variants` flag is on, a configurator choice can select variants and model sets, and `variant.apply_choice` applies a stored choice directly. All of them change the scene as one undo step together with whatever else they do. A choice that names a set, variant or model set removed since is applied as far as it can be.

| Command | Arguments | What it does |
| --- | --- | --- |
| `variant.add_set` | `name`, `parts?`, `id?`, `index?` | New variant set covering parts (groups stand for their parts). |
| `variant.set_set` | `set`, `name?`, `parts?` | Renames a set or changes what it covers; entries for parts no longer covered are dropped. |
| `variant.remove_set` | `set` | Removes a set; parts keep what they wear. |
| `variant.capture` | `set`, `name?`, `id?` | New variant from what the covered parts wear now; it becomes active. |
| `variant.add` | `set`, `name`, `materials?`, `id?` | New variant from one material, or a material per part or group. |
| `variant.set` | `set`, `id`, `name?`, `materials?` | Renames a variant or replaces its materials. |
| `variant.remove` | `set`, `id` | Removes a variant. |
| `variant.move` | `set`, `id?`, `index` | Reorders a variant; without `id` it moves the set. |
| `variant.select` | `set`, `variant` | Chooses a variant (one undo step). |
| `variant.apply_choice` | `variants`, `model_set?` | Applies a stored choice (one undo step). |
| `model_set.add` | `name`, `nodes?`, `id?` | New model set; without nodes, the product nodes visible now. |
| `model_set.set` | `id`, `name?`, `nodes?` | Renames a model set or changes its nodes. |
| `model_set.remove`, `model_set.move` | `id` (and `index` for move) | Removes or reorders a model set. |
| `model_set.select` | `id` | Chooses a model set (one undo step). |
| `variant.list`, `model_set.list`, `variant.diff` | `variant.diff` takes `set`, `variant` | Read-only listings and the preview of a choice. |

New ids are `set1`, `variant1`, `model1` and so on (the lowest free number); pass `id` to choose your own.

In the file the document's `variants` block holds the sets (`id`, `name`, `parts`, the `variants` with one `{part, material}` entry per part where null means the default material, and `active`), the `model_sets` (`id`, `name`, `nodes`) and `active_model_set`. Every field is left out when empty, so a document without variants saves exactly as before.

## Rendering shots

`shot.render` takes every argument `render.queue_add` takes (folder, file name template, format and its options, size, samples, passes, camera, device, frame, label) except `project`, plus `ids`: the shots to render, in that order, or every shot in list order when absent. For each shot it applies the shot to a copy of the document and queues that copy, so the open document is never changed by rendering. The file name template knows the `{shot}` token, filled with the shot's name; the default template for shot renders is `{project}_{shot}_{pass}`. Queued jobs show as "Shot: <name>" unless a label is given, and frame numbers count on from `frame` across the shots.

```json
{"name": "shot.render", "args": {"folder": "/tmp/renders", "samples": 64, "format": "png"}}
```

With shots "Hero front" and "Detail top" in a project named Bottle this writes `Bottle_Hero front_beauty.png` and `Bottle_Detail top_beauty.png`.

**Through the Final Render window.** In the window, the Render button of the Shots page and the Render All Shots palette command open Final Render on Output Settings with the shots as the source, and its footer names the source and the file name template. Add to Queue and Render Now send `shot.render` with the window's own options: format and its options, transparent background, replace files, camera, file name template, folder, and the document's width, height, samples, passes and denoising passed explicitly. The window adds `{shot}` to its template for shots (before `{pass}`, or in place of `{camera}`). Because the window's options are sent, a shot that captured its own render settings is rendered at the window's size, samples and passes; the captured settings still come back when the shot is applied. The window also offers Draw measurements, described in `MEASURE.md`. The source is dropped once queued or when the window closes. A client that wants to queue at once with the window's options and no window can run `render.source` with `{"source": {...}, "open": false}`; the answer is the engine's reply.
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

The configurator, which combines variants, model sets and shots into options, is in [`CONFIGURATOR.md`](CONFIGURATOR.md). Drawing measurements on a render is in [`MEASURE.md`](MEASURE.md), and the render queue in [`OUTPUT.md`](OUTPUT.md).
