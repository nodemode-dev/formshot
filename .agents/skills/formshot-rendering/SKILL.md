---
name: formshot-rendering
description: Set up, dress, light and render 3D product scenes in formshot, the 3D product renderer, by asking in plain language through its MCP server. Use whenever the person wants a product shot, a model placed on a studio floor, a material put on a part, a light, sky or camera changed, exposure or tone mapping adjusted, render size or samples set, a step undone, or a picture rendered, and the formshot tools are available or the person mentions formshot. Covers reading the scene, the command names, partial updates, units and checking work. Also use when a formshot tool fails and the next step is unclear. Not for editing formshot's own source code (use formshot-harness for that).
---

# Rendering in formshot

formshot's engine holds one document on this computer: a tree of groups, parts, lights and cutaways over shared meshes and materials, with cameras, an environment, a ground, an image style and render settings. The tools are the engine's commands; the formshot window, when it is open, shows each change. Reading tools work with no window; a changing tool needs the person's yes, given once in the formshot window, and with no window open it is refused unless they allowed agents earlier. Every change is one undoable step.

The tool list comes from the engine's catalogue. `references/tools.md`, when present, is generated from it by `./formshot agents sync`; otherwise call `tools/list` and read each tool's description and input schema. Never guess a tool name: use the names the catalogue gives.

## Conventions

- Lengths are metres, Y is up, angles inside the engine are radians unless a field name says `_deg` or `_mm`.
- Colours are scene-linear ACEScg triples. A display hex colour such as `#d9d9d9` is sRGB; give it only where a field asks for hex.
- Ids are 64-bit document keys. Send them back exactly as the engine gave them (as decimal strings when they came as strings).
- Partial updates: `material.set_params`, `camera.set`, `environment.set`, `ground.set`, `image.set_style`, `render.set_settings`, `scene.set_light` and `document.set_info` take `values`, a partial object merged onto the current block. Give only the fields to change. Changing a tagged choice (`kind`, `mode` or `type`) replaces that sub-object.

## Before anything

1. Read the scene: the summary or listing tool the catalogue offers. Note the node ids, which parts have which material, the active camera and the bounds.
2. If the scene is empty, add something to look at: `scene.add_primitive` (plane, cube, sphere or cylinder) or the import tool the catalogue offers for a model file.
3. Check the ground: by default it is a shadow catcher at height 0, so a model should stand on it.

## Workflow 1: dress a product

1. `material.create` makes a material and returns its key. Its parameters follow one layered surface: `base_color`, `base_metalness`, `specular_roughness`, `specular_ior`, `coat_weight`, `coat_roughness`, `transmission_weight`, `fuzz_weight`, `emission_luminance` and the rest in the tool's schema.
2. `material.set_params` with `{key, values}` changes only the fields given. Typical starts: painted plastic `base_color` your colour, `specular_roughness` 0.3 to 0.5; polished metal `base_metalness` 1, `specular_roughness` 0.05 to 0.2; clear glass `transmission_weight` 1, `specular_roughness` 0, `specular_ior` 1.5; car paint a coloured base with `coat_weight` 1 and `coat_roughness` near 0.
3. `material.assign` with `{ids, material}` puts it on every part under the given nodes.

## Workflow 2: light and frame

1. `environment.set` chooses the sky or a uniform colour, its rotation and brightness, and the background.
2. `scene.add_light` adds an area rectangle, disc, point, spot or sun; `scene.set_light` changes it. Power units are lumen, candela, nit or lux.
3. `camera.set` with `{index, values}` moves the saved camera (`position`, `target`, `up`, `focal_length_mm`, `f_number`, `focus_distance`, `depth_of_field`).
4. `image.set_style` changes exposure (stops) and the tone map; it re-develops the picture and keeps the samples already gathered.

## Workflow 3: render

1. `render.set_settings` sets `width`, `height`, `samples`, `max_bounces`, `seed` and `denoise`.
2. Start the render with the render tools the catalogue offers, read their status until the samples are reached, then fetch the frame.
3. From a shell, `./formshot render model.glb out.png --samples 256` renders a file without the window; add `--device gpu` to use the graphics card.
4. `render.devices` lists `cpu` and each `gpu:<n>` with whether it can render; `render.set_device {id}` chooses (`cpu`, `gpu` or `gpu:<n>`). When the graphics card cannot render the scene or fails, the processor renders instead and `render.status` carries a `note` saying why: report that note to the person rather than retrying.
5. To frame the product, `view.frame` with `{nodes}` (or nothing, for everything) moves the active camera; `view.bounds` gives the scene's size and centre.

## When something fails

- "locked": the node or a group above it is locked; `scene.set_locked` unlocks it.
- An `invalid ...` message names the field and its allowed range; fix that one field.
- "unknown command": the name is not in the catalogue; read `tools/list` again.
- A refusal that asks for the window: the person must open formshot and allow agents there. Say so instead of retrying.
- To take a step back, use the undo tool the catalogue offers; never rebuild the scene by hand.
- After a crash, `file.recover_list` lists the sessions the engine journaled and `file.recover {session}` restores one with its undo history; ask the person before recovering over their open document.
