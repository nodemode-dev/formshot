# FormShot commands from Python

Generated from the engine's command catalogue (FormShot 0.38.0, 293 commands) by `./formshot agents sync`; do not edit by hand.

Every command is a method of the client: `fs = formshot.connect()`, then `fs.group.command(argument=value)`, or `fs.call("group.command", {...})`. Arguments are keywords; an argument named like a Python keyword takes a trailing underscore (`from_=`, `as_=`), and so does a group (`fs.import_.probe()`). A failing command raises `formshot.CommandError` with the engine's `code` and `message`. `help(fs.group.command)` shows the same text as below.

## Contents

- scene: `scene.add_group`, `scene.add_part`, `scene.add_primitive`, `scene.add_light`, `scene.add_cutaway`, `scene.remove`, `scene.rename`, `scene.set_transform`, `scene.set_visible`, `scene.set_locked`, `scene.set_ray_visibility`, `scene.set_part_colour`, `scene.set_metadata`, `scene.set_pivot`, `scene.set_part_mesh`, `scene.set_light`, `scene.set_cutaway`, `scene.reparent`, `scene.duplicate`, `scene.import`, `scene.summary`, `scene.meshes`, `scene.mesh_data`, `scene.retessellate`
- cutaway: `cutaway.set_enabled`, `cutaway.set_targets`
- mesh: `mesh.add`, `mesh.remove`, `mesh.replace`
- material: `material.create`, `material.set_params`, `material.set_type`, `material.set_slot`, `material.clear_slot`, `material.set_graph`, `material.label_add`, `material.label_set`, `material.label_remove`, `material.label_move`, `material.assign`, `material.rename`, `material.remove`, `material.types`, `material.node_kinds`, `material.program`, `material.preview_maps`, `material.get`, `material.labels`, `material.probe_import`, `material.import_mtlx`, `material.import_maps`, `material.skin_from_pigment`, `material.eye_from_look`, `material.makeup`
- texture: `texture.add`, `texture.remove`
- camera: `camera.add`, `camera.set`, `camera.set_active`, `camera.remove`, `camera.duplicate`, `camera.rename`, `camera.frame`, `camera.pick_focus`, `camera.get`, `camera.lens_kinds`
- environment: `environment.set`, `environment.add_pin`, `environment.set_pin`, `environment.remove_pin`, `environment.set_image`, `environment.load_image`, `environment.edit`
- ground: `ground.set`
- light: `light.set_ies`, `light.set_links`, `light.ies_info`, `light.load_ies`
- studio: `studio.apply_preset`, `studio.add_light`, `studio.list`, `studio.apply`, `studio.capture`
- image: `image.set_style`, `image.set`, `image.display_transforms`, `image.ocio_info`
- render: `render.set_settings`, `render.start`, `render.status`, `render.frame`, `render.stop`, `render.still`, `render.develop`, `render.interaction`, `render.devices`, `render.set_device`, `render.region`, `render.viewport`, `render.passes`, `render.queue_add`, `render.queue_list`, `render.queue_cancel`, `render.queue_remove`, `render.queue_move`, `render.queue_clear`, `render.queue_pause`, `render.output_formats`, `render.output_thumbnail`
- units: `units.set_display`
- document: `document.set_info`, `document.new`, `document.open`, `document.import`, `document.save`, `document.close`
- anim: `anim.add_rig`, `anim.set_rig`, `anim.remove_rig`, `anim.turntable`, `anim.orbit`, `anim.camera_path`, `anim.set`, `anim.key`, `anim.set_key`, `anim.remove_key`, `anim.move_key`, `anim.remove_track`, `anim.set_track`, `anim.clear`, `anim.seek`, `anim.status`, `anim.sample`, `anim.render`, `anim.clip_info`, `anim.apply_clip`
- config: `config.add_option`, `config.set_option`, `config.remove_option`, `config.move_option`, `config.add_choice`, `config.set_choice`, `config.remove_choice`, `config.move_choice`, `config.add_rule`, `config.remove_rule`, `config.select`, `config.apply`, `config.get`, `config.check`, `config.list`, `config.render_all`
- shot: `shot.add`, `shot.update`, `shot.set`, `shot.remove`, `shot.move`, `shot.duplicate`, `shot.apply`, `shot.list`, `shot.render`
- variant: `variant.add_set`, `variant.set_set`, `variant.remove_set`, `variant.capture`, `variant.add`, `variant.set`, `variant.remove`, `variant.move`, `variant.select`, `variant.apply_choice`, `variant.list`, `variant.diff`
- model_set: `model_set.add`, `model_set.set`, `model_set.remove`, `model_set.move`, `model_set.select`, `model_set.list`
- measure: `measure.add_distance`, `measure.add_size`, `measure.add_angle`, `measure.set`, `measure.remove`, `measure.clear`, `measure.list`, `measure.pick`, `measure.render`
- app: `app.version`, `app.catalogue`
- selection: `selection.set`, `selection.clear`
- history: `history.undo`, `history.redo`, `history.begin_group`, `history.end_group`, `history.abandon_group`, `history.barrier`
- file: `file.new`, `file.open`, `file.save`, `file.import`, `file.close`, `file.export_image`, `file.export_model`, `file.snapshot`, `file.recover_list`, `file.recover`, `file.reimport`
- view: `view.bounds`, `view.pick`, `view.frame`
- import: `import.probe`, `import.start`, `import.status`, `import.cancel`
- cad: `cad.status`, `cad.parts`
- handoff: `handoff.inspect`, `handoff.open`
- library: `library.list`, `library.get`, `library.favorite`, `library.recent`, `library.apply`, `library.save`, `library.remove`, `library.thumbnail`, `library.thumbnails`
- denoise: `denoise.status`, `denoise.oidn_status`, `denoise.oidn_device`, `denoise.oidn_release`
- lightgroup: `lightgroup.list`, `lightgroup.render`, `lightgroup.compose`
- template: `template.list`, `template.get`, `template.save`, `template.remove`, `template.preview`, `template.apply`, `template.capture`
- video: `video.ffmpeg`, `video.encode`
- transport: `transport.features`
- graph: `graph.preview`, `graph.setups`, `graph.setup_save`, `graph.setup_remove`
- uv: `uv.layout`, `uv.unwrap`, `uv.relax`, `uv.pack`, `uv.symmetrize`, `uv.transform`, `uv.add_set`, `uv.remove_set`, `uv.copy_set`, `uv.export_layout`
- export: `export.formats`, `export.model`, `export.web`, `export.web_status`, `export.web_cancel`, `export.spin`, `export.spin_status`, `export.spin_cancel`
- help: `help.guide`
- link: `link.hello`, `link.sync`, `link.camera`, `link.status`, `link.forget`
- toon: `toon.head`, `toon.outlines`
- character: `character.list`, `character.add`, `character.update`, `character.add_model`
- farm: `farm.workers`, `farm.add_worker`, `farm.remove_worker`, `farm.token`, `farm.submit`, `farm.status`, `farm.cancel`
- node: `node.set_visible`, `node.set_locked`, `node.rename`, `node.remove`
- (top level): `undo`, `redo`

## scene

### scene.add_group

`fs.scene.add_group(...)`

Add an empty group node.

- `id`: integer, from 1 to inf. Id for the new node; allocated when absent
- `index`: integer, from 0 to inf. Position among the siblings; last when absent
- `name`: string. Name
- `parent`: integer, from 1 to inf. Parent node; root level when absent
- `transform`: object (fields rotation, scale, translation)

Note: changes the document (undoable).

### scene.add_part

`fs.scene.add_part(mesh=..., ...)`

Add a part that shows an existing mesh, optionally with a material.

- `id`: integer, from 1 to inf. Id for the new node; allocated when absent
- `index`: integer, from 0 to inf. Position among the siblings; last when absent
- `material`: integer or null. Material key
- `mesh`: integer, required, from 1 to inf. Shared mesh key
- `name`: string. Name
- `parent`: integer, from 1 to inf. Parent node; root level when absent
- `transform`: object (fields rotation, scale, translation)

Note: changes the document (undoable).

### scene.add_primitive

`fs.scene.add_primitive(primitive=..., ...)`

Add a part with a new primitive mesh (plane, cube, sphere or cylinder).

- `id`: integer, from 1 to inf. Id for the new node; allocated when absent
- `index`: integer, from 0 to inf. Position among the siblings; last when absent
- `material`: integer or null. Material key
- `mesh_key`: integer, from 1 to inf. Key for the new mesh; allocated when absent
- `name`: string. Name
- `parent`: integer, from 1 to inf. Parent node; root level when absent
- `primitive`: object, required. Primitive shape; sizes in metres
- `transform`: object (fields rotation, scale, translation)

Note: changes the document (undoable).

### scene.add_light

`fs.scene.add_light(...)`

Add a light node (area rectangle, area disc, point, spot or sun).

- `id`: integer, from 1 to inf. Id for the new node; allocated when absent
- `index`: integer, from 0 to inf. Position among the siblings; last when absent
- `light`: object. Light settings (fields camera, colour, diffuse, edge_softness, ies, links, power, shadows, shape, specular, spread, two_sided, unit)
- `name`: string. Name
- `parent`: integer, from 1 to inf. Parent node; root level when absent
- `transform`: object (fields rotation, scale, translation)

Note: changes the document (undoable).

### scene.add_cutaway

`fs.scene.add_cutaway(...)`

Add a cutaway volume (plane, box, sphere or cylinder) that clips parts.

- `cutaway`: object (fields cap, enabled, invert, shape, targets)
- `id`: integer, from 1 to inf. Id for the new node; allocated when absent
- `index`: integer, from 0 to inf. Position among the siblings; last when absent
- `name`: string. Name
- `parent`: integer, from 1 to inf. Parent node; root level when absent
- `transform`: object (fields rotation, scale, translation)

Note: changes the document (undoable).

### scene.remove

`fs.scene.remove(ids=...)`

Remove nodes with everything under them; cutaways, variants, model sets, shots, rigs, tracks, measurements and configurator actions stop naming them in the same undo step.

- `ids`: array of integer, required. Nodes to remove with their descendants

Note: changes the document (undoable).

### scene.rename

`fs.scene.rename(id=..., name=...)`

Rename a node.

- `id`: integer, required, from 1 to inf. Node
- `name`: string, required. New name

Note: changes the document (undoable).

### scene.set_transform

`fs.scene.set_transform(id=..., transform=...)`

Set a node's local translation, rotation and scale.

- `id`: integer, required, from 1 to inf. Node
- `transform`: object, required (fields rotation, scale, translation)

Note: changes the document (undoable).

### scene.set_visible

`fs.scene.set_visible(ids=..., visible=...)`

Show or hide nodes; hidden groups hide their children and hidden lights are off.

- `ids`: array of integer, required. Nodes
- `visible`: boolean, required. Visibility

Note: changes the document (undoable).

### scene.set_locked

`fs.scene.set_locked(ids=..., locked=...)`

Lock or unlock nodes; locked nodes and their children refuse edits.

- `ids`: array of integer, required. Nodes
- `locked`: boolean, required. Lock

Note: changes the document (undoable).

### scene.set_ray_visibility

`fs.scene.set_ray_visibility(ids=..., rays=...)`

Set which ray types (camera, diffuse, glossy, transmission, shadow) see nodes.

- `ids`: array of integer, required. Nodes
- `rays`: object, required. Ray types that see the nodes (fields camera, diffuse, glossy, shadow, transmission)

Note: changes the document (undoable).

### scene.set_part_colour

`fs.scene.set_part_colour(ids=..., ...)`

Set or clear the per-part colour that materials may read.

- `colour`: array of number or null. Per-part colour, null clears (ACEScg linear [r, g, b])
- `ids`: array of integer, required. Nodes

Note: changes the document (undoable).

### scene.set_metadata

`fs.scene.set_metadata(id=..., key=..., ...)`

Set or delete one metadata field on a node.

- `id`: integer, required, from 1 to inf. Node
- `key`: string, required. Field name
- `value`: string or null. Value, null deletes

Note: changes the document (undoable).

### scene.set_pivot

`fs.scene.set_pivot(id=..., ...)`

Set or clear a node's gizmo pivot (local space).

- `id`: integer, required, from 1 to inf. Node
- `pivot`: array of number or null. Local pivot, null clears

Note: changes the document (undoable).

### scene.set_part_mesh

`fs.scene.set_part_mesh(id=..., mesh=..., ...)`

Make a part show another existing mesh in place, keeping its id, name, material, transform and metadata; its old mesh is removed when nothing else uses it.

- `id`: integer, required, from 1 to inf. Part
- `mesh`: integer, required, from 1 to inf. Existing mesh the part shows from now on (add it first with mesh.add)
- `remove_unused`: boolean, default `true`. Remove the old mesh when no other part uses it

Note: changes the document (undoable).

### scene.set_light

`fs.scene.set_light(id=..., values=...)`

Change a light node's settings; give only the fields to change.

- `id`: integer, required, from 1 to inf. Node
- `values`: object, required. Only the fields to change (fields camera, colour, diffuse, edge_softness, ies, links, power, shadows, shape, specular, spread, two_sided, unit)

Note: changes the document (undoable).

### scene.set_cutaway

`fs.scene.set_cutaway(id=..., values=...)`

Change a cutaway node's settings; give only the fields to change.

- `id`: integer, required, from 1 to inf. Node
- `values`: object, required. Only the fields to change (fields cap, enabled, invert, shape, targets)

Note: changes the document (undoable).

### scene.reparent

`fs.scene.reparent(ids=..., ...)`

Move nodes under another parent (or to the root), keeping their world placement by default.

- `ids`: array of integer, required. Nodes to move
- `index`: integer, from 0 to inf. Position among the new siblings
- `keep_world`: boolean, default `true`. Keep the world placement
- `parent`: integer or null. New parent; null for root level

Note: changes the document (undoable).

### scene.duplicate

`fs.scene.duplicate(ids=..., ...)`

Copy nodes with their children; copies share meshes and materials, and cutaways, variants, model sets, shots and configurator actions treat each copy as its original.

- `ids`: array of integer, required. Nodes to copy
- `new_ids`: array of integer. Ids for the copies in pre-order; allocated when empty

Note: changes the document (undoable).

### scene.import

`fs.scene.import_(payload=..., ...)`

Add imported meshes, materials, textures and nodes as one step.

- `parent`: integer or null. Where imported roots go
- `payload`: object, required (fields materials, meshes, nodes, textures)

Note: changes the document (undoable).

### scene.summary

`fs.scene.summary()`

The document tree with ids as decimal strings, cameras, environment, ground, image style, render settings, selection, history and the dirty flag; content_revision moves on every document change except camera moves.

- no arguments

Note: reads only.

### scene.meshes

`fs.scene.meshes()`

Raster view of the scene: meshes {key, vertices, triangles, revision} and every part as an instance {node, mesh, world (16 numbers, row-major), material, color (display sRGB), metalness, roughness, material_params {base_color, metalness, roughness}, visible, selected}, with a revision that moves only when geometry, transforms, visibility, selection, assignments or part colours change.

- no arguments

Note: reads only.

### scene.mesh_data

`fs.scene.mesh_data(key=...)`

One mesh's geometry as base64 little-endian arrays: positions_b64 and normals_b64 (f32 xyz) and indices_b64 (u32); the service serves the same bytes as GET /api/engine/mesh/{key}.

- `key`: string or integer, required. Mesh key from scene.meshes

Note: reads only.

### scene.retessellate

`fs.scene.retessellate(quality=..., ...)`

Rebuild the meshes of CAD parts from their kept STEP or IGES source at a new quality; each part keeps its id, name, placement, material, visibility and selection (scene.set_part_mesh); one undo step.

- `nodes`: array of string or integer. Parts or groups whose CAD parts are rebuilt; every CAD part when absent
- `quality`: "draft" | "medium" | "high" | "ultra" or object, required. Tessellation of STEP and IGES surfaces: a preset, or chord (fraction of the model's diagonal) and angle (degrees)

Note: changes the document (undoable).

## cutaway

### cutaway.set_enabled

`fs.cutaway.set_enabled(enabled=..., ids=...)`

Turn cutaways on or off.

- `enabled`: boolean, required. Whether they cut
- `ids`: array of integer, required. Cutaway nodes

Note: changes the document (undoable).

### cutaway.set_targets

`fs.cutaway.set_targets(ids=..., ...)`

Set, add to, remove from or clear the nodes cutaways cut (an empty list cuts every part); a group stands for its descendants.

- `ids`: array of integer, required. Cutaway nodes
- `nodes`: array of integer. Nodes; a group stands for its descendants
- `op`: "set" | "add" | "remove" | "clear". set replaces the list (default)

Note: changes the document (undoable).

## mesh

### mesh.add

`fs.mesh.add(mesh=..., ...)`

Add a mesh to the shared mesh store.

- `key`: integer, from 1 to inf. Key; allocated when absent
- `mesh`: object, required (fields colours, indices, name, normals, positions, tangents, uvs)

Note: changes the document (undoable).

### mesh.remove

`fs.mesh.remove(key=...)`

Remove a mesh no part uses.

- `key`: integer, required, from 1 to inf. Mesh

Note: changes the document (undoable).

### mesh.replace

`fs.mesh.replace(key=..., mesh=..., ...)`

Replace a mesh's data in place under the same key, so every part showing it changes; merge true lets continuous edits of the same mesh merge into one undo step until the next barrier.

- `key`: integer, required, from 1 to inf. Mesh to replace
- `merge`: boolean. Merge with the previous replace of the same mesh until history.barrier
- `mesh`: object, required (fields colours, indices, name, normals, positions, tangents, uvs)

Note: changes the document (undoable).

## material

### material.create

`fs.material.create(...)`

Create a material, from a material type's preset when type is given.

- `key`: integer, from 1 to inf. Key; allocated when absent
- `material`: object (fields graph, labels, name, params, slots, textures, type_id)
- `name`: string. Name; the type's name when absent
- `type`: "generic" | "plastic" | "plastic_clear" | "metal" | "metal_brushed" | "paint" | "paint_metallic" | "glass" | "glass_thin" | "liquid" | "gem" | "rubber" | "fabric" | "ceramic" | "diffuse" | "emissive" | "wood" | "stone" | "translucent" | "volume" | "skin" | "eye_cornea" | "eye_sclera" | "eye_iris" | "tear". Start from this material type's preset (ignores material)

Note: changes the document (undoable).

### material.set_params

`fs.material.set_params(key=..., values=...)`

Change a material's surface parameters; give only the fields to change.

- `key`: integer, required, from 1 to inf. Material
- `values`: object, required. Only the parameters to change (fields base_color, base_diffuse_roughness, base_metalness, base_weight, coat_color, coat_darkening, coat_ior, coat_roughness, coat_weight, edge_other_parts, edge_radius, emission_color, emission_luminance, fibre_clumping, fibre_color, fibre_comb, fibre_comb_direction, fibre_curl, fibre_density, fibre_length, fibre_own_color, fibre_radial_roughness, fibre_randomness, fibre_root_width, fibre_roughness, fibre_seed, fibre_tip_width, fuzz_color, fuzz_roughness, fuzz_weight, geometry_opacity, geometry_thin_walled, medium_priority, specular_color, specular_ior, specular_roughness, specular_roughness_anisotropy, specular_weight, subsurface_color, subsurface_radius, subsurface_radius_scale, subsurface_scatter_anisotropy, subsurface_weight, thin_film_ior, thin_film_thickness, thin_film_weight, transmission_color, transmission_depth, transmission_dispersion_abbe_number, transmission_dispersion_scale, transmission_scatter, transmission_scatter_anisotropy, transmission_weight)

Note: changes the document (undoable).

### material.set_type

`fs.material.set_type(key=..., type_id=..., ...)`

Change a material's type; keep false resets parameters and graph to the type's preset.

- `keep`: boolean, default `true`. Keep parameters and graph; false resets them to the type's preset
- `key`: integer, required, from 1 to inf. Material (alias: material)
- `type_id`: string, required. Material type id (alias: type); see material.types

Note: changes the document (undoable).

### material.set_slot

`fs.material.set_slot(input=..., key=..., ...)`

Drive a material input with an image texture (an existing texture or a new path); give only the slot fields to change.

- `colour_space`: string. Colour-space hint for the new texture
- `input`: "base_color" | "base_metalness" | "specular_weight" | "specular_roughness" | "coat_weight" | "coat_roughness" | "fuzz_weight" | "fuzz_color" | "fuzz_roughness" | "emission_color" | "geometry_opacity" | "normal" | "bump" | "displacement" | "subsurface_weight" | "subsurface_color" | "subsurface_radius_scale", required. Input the texture drives
- `key`: integer, required, from 1 to inf. Material (alias: material)
- `path`: string. Image file to add as a new texture in the same step (instead of slot.texture)
- `slot`: object. Only the slot fields to change; a new slot starts from the defaults (fields channel, colour_space, fallback, filter, flip_y, invert, multiply, projection, range, strength, texture, transform, wrap)

Note: changes the document (undoable).

### material.clear_slot

`fs.material.clear_slot(input=..., key=...)`

Remove the texture slot of a material input; the constant applies again.

- `input`: "base_color" | "base_metalness" | "specular_weight" | "specular_roughness" | "coat_weight" | "coat_roughness" | "fuzz_weight" | "fuzz_color" | "fuzz_roughness" | "emission_color" | "geometry_opacity" | "normal" | "bump" | "displacement" | "subsurface_weight" | "subsurface_color" | "subsurface_radius_scale", required. Input
- `key`: integer, required, from 1 to inf. Material (alias: material)

Note: changes the document (undoable).

### material.set_graph

`fs.material.set_graph(graph=..., key=..., ...)`

Replace a material's node graph, or remove it with null.

- `graph`: object or null, required. The whole graph; null removes it
- `key`: integer, required, from 1 to inf. Material (alias: material)
- `merge`: boolean, default `false`. Merge into the previous merging set_graph of this material until history.barrier, so a value drag is one undo step

Note: changes the document (undoable).

### material.label_add

`fs.material.label_add(key=..., ...)`

Add a label (an image projected onto the parts wearing the material), optionally adding its image file in the same step; answers the new label id.

- `colour_space`: string. Colour-space hint for the new texture
- `index`: integer, from 0 to inf. Position in the list; last when absent
- `key`: integer, required, from 1 to inf. Material (alias: material)
- `label`: object. Label fields over the defaults (0.1 m square facing +Z, 10 mm deep) (fields colour_space, depth, id, metalness, name, normal, opacity, origin, rotation, roughness, size, texture, two_sided, up, visible)
- `path`: string. Image file to add as the label's texture in the same step

Note: changes the document (undoable).

### material.label_set

`fs.material.label_set(id=..., key=..., ...)`

Change a label; give only the fields to change (path replaces its image with a new texture).

- `colour_space`: string. Colour-space hint for the new texture
- `id`: integer, required, from 1 to inf. Label id
- `key`: integer, required, from 1 to inf. Material (alias: material)
- `label`: object. Only the label fields to change (fields colour_space, depth, id, metalness, name, normal, opacity, origin, rotation, roughness, size, texture, two_sided, up, visible)
- `path`: string. Image file to add as the label's new texture in the same step

Note: changes the document (undoable).

### material.label_remove

`fs.material.label_remove(id=..., key=...)`

Remove a label from a material.

- `id`: integer, required, from 1 to inf. Label id
- `key`: integer, required, from 1 to inf. Material (alias: material)

Note: changes the document (undoable).

### material.label_move

`fs.material.label_move(id=..., index=..., key=...)`

Move a label within its material's list; later labels print over earlier ones.

- `id`: integer, required, from 1 to inf. Label id
- `index`: integer, required, from 0 to inf. New position; later labels print over earlier ones
- `key`: integer, required, from 1 to inf. Material (alias: material)

Note: changes the document (undoable).

### material.assign

`fs.material.assign(ids=..., ...)`

Assign a material to every part in the given nodes' subtrees.

- `ids`: array of integer, required. Nodes; every part beneath is assigned
- `material`: integer or null. Material; null for default

Note: changes the document (undoable).

### material.rename

`fs.material.rename(key=..., name=...)`

Rename a material.

- `key`: integer, required, from 1 to inf. Material
- `name`: string, required. New name

Note: changes the document (undoable).

### material.remove

`fs.material.remove(key=...)`

Remove a material; parts wearing it fall back to the default material. Refused while a variant or a configurator choice puts it on parts.

- `key`: integer, required, from 1 to inf. Material

Note: changes the document (undoable).

### material.types

`fs.material.types()`

The material types (id, name, category, default parameters, the parameters each page shows with ranges and units, preset graph) and the measured metal colours.

- no arguments

Note: reads only.

### material.node_kinds

`fs.material.node_kinds()`

Material graph node kinds with their input and output sockets, defaults and settings, and the material inputs slots and graph outputs may drive.

- no arguments

Note: reads only.

### material.program

`fs.material.program(...)`

A material's compiled program: whether it is constant, the instructions, constants, outputs, textures it samples and its encoded size.

- `key`: integer, from 1 to inf. Material (alias: material)
- `material`: integer, from 1 to inf. Same as key

Note: reads only.

### material.preview_maps

`fs.material.preview_maps(...)`

Small base colour, roughness, metalness and normal maps of a material baked in uv space by the CPU interpreter (base64 PNG), for the window's raster material view.

- `key`: integer, from 1 to inf. Material (alias: material)
- `material`: integer, from 1 to inf. Same as key
- `size`: integer, default `128`, from 16 to 512. Map width and height in pixels

Note: reads only.

### material.get

`fs.material.get(...)`

One material's full JSON (name, type, params, texture keys, slots, graph, labels), the document's texture references by key, and a summary of its compiled program.

- `key`: integer, from 1 to inf. Material (alias: material)
- `material`: integer, from 1 to inf. Same as key

Note: reads only.

### material.labels

`fs.material.labels(...)`

A material's labels in print order, each with its image path and pixel size (null when unknown), for the window's label list.

- `key`: integer, from 1 to inf. Material (alias: material)
- `material`: integer, from 1 to inf. Same as key

Note: reads only.

### material.probe_import

`fs.material.probe_import(path=...)`

Read a MaterialX document or a PBR texture set without changing the document: for .mtlx {kind: materialx, version, colorspace, materials: [{name, model, type, params (OpenPBR names the file sets), maps: [{input, file, path, exists, role, colour_space, channel, projection, scale, offset, rotation, invert, range, multiply, strength, flip_y}], warnings}], skipped, warnings}; for a folder, ZIP or map file {kind: maps, container, sets: [{name, key, size_m, size_from, maps: [{role, file, path, directx, decoded}], skipped}], unmatched, materialx, warnings, drafts (what material.import_maps would add)}.

- `path`: string, required. A .mtlx file, a folder of maps, a ZIP archive of maps, or one map of a set

Note: reads only.

### material.import_mtlx

`fs.material.import_mtlx(path=..., ...)`

Add the materials of a MaterialX document (open_pbr_surface, standard_surface, UsdPreviewSurface and gltf_pbr surfaces) as FormShot materials with their texture slots, images kept in the project, as one undo step. Answers {keys, materials: [{key, name, model, type, slots, warnings}], warnings, textures: {embedded, referenced, missing, skipped}}.

- `materials`: array of string. Names of the materials to add; every material the document holds when absent
- `path`: string, required. The .mtlx file; image paths in it start at its folder

Note: changes the document (undoable).

### material.import_maps

`fs.material.import_maps(path=..., ...)`

Add one material per PBR texture set found in a folder, a ZIP archive or the folder of one map (roles from the last role word of each file name: base colour, roughness or glossiness, metalness, normal OpenGL or DirectX, height, occlusion, opacity, emission, specular, sheen, coat), images kept in the project, as one undo step. Answers {keys, materials: [{key, name, model, type, slots, warnings}], warnings, textures}.

- `name`: string. Material name; with several sets, put before each set's name
- `path`: string, required. A .mtlx file, a folder of maps, a ZIP archive of maps, or one map of a set
- `projection`: "triplanar" | "uv", default `"triplanar"`. triplanar: three axis planes in object space, one repeat per the set's real-world size (1 m unless the set declares one); uv: the part's first uv set, one repeat per uv unit

Note: changes the document (undoable).

### material.skin_from_pigment

`fs.material.skin_from_pigment(...)`

Make a material skin from a pigment state (melanin, eumelanin share, epidermis thickness, blood volume, oxygenation) with form3d's spectral pigment model: base colour (or an authored albedo carried by the pigment's gain), subsurface colour, radius and per-channel scale from the diffusion profile, the broad skin lobe and the oil coat, and fuzz. One undo step; dry_run answers the values only.

- `albedo`: array of number. An authored base colour (linear sRGB) carried to the pigment by its gain instead of the pigment's own colour
- `dry_run`: boolean, default `false`. Answer the parameters without changing the material
- `keep_type`: boolean, default `false`. Keep the material's type instead of making it Skin
- `key`: integer, from 1 to inf. Material to write (alias: material)
- `material`: integer, from 1 to inf. Same as key
- `pigment`: object. melanin 0..0.5, eumelanin share 0..1, epidermis_um 35..160, hemoglobin (blood volume) 0.001..0.1, oxygenation 0..1; absent fields take form3d's defaults (fields epidermis_um, eumelanin, hemoglobin, melanin, oxygenation)
- `reference`: object. The pigment the authored albedo was made at (form3d's defaults when absent)
- `skin`: object. A whole form3d skin look (pigment, reference, albedo, compression, modifiers, specular, subsurface, detail); pigment, albedo and reference above override its fields

Note: changes the document (undoable).

### material.eye_from_look

`fs.material.eye_from_look(...)`

Dress an eye from a form3d eye look: the eyeball material gets a baked map of the sclera with its vessels, the procedural iris and the pupil, with the sclera's scattering; the cornea material becomes the clear shell (index 1.376). One undo step; the map is kept in the project.

- `cornea`: integer, from 1 to inf. Material of the clear cornea shell
- `eye_part`: integer, from 1 to inf. An eyeball part whose mesh gets uv set 0 on the front-hemisphere projection about its bounds' centre, so the map lands on a sphere made in FormShot (every part showing that mesh changes)
- `eyeball`: integer, from 1 to inf. Material of the eyeball under the cornea: gets the sclera, its vessels, the iris and the pupil as a base colour map on the front-hemisphere projection (texture radius 0.5 is 90 degrees off axis)
- `forward`: array of number, default `[0, 0, 1]`. The eye's line of sight in the eye part's mesh coordinates
- `look`: object. A form3d eye look (iris, pupil, cornea, sclera, seed); absent fields take its defaults
- `size`: integer, default `1024`, from 64 to 4096. Eye map side in pixels

Note: changes the document (undoable).

### material.makeup

`fs.material.makeup(eye_left=..., eye_right=..., layers=..., part=..., ...)`

Bake makeup layers (foundation, concealer, blush, contour, highlight, bronzer, eyeshadow, eyeliner, brow tint, lipstick, lip gloss) over a face part's material into base colour, roughness and coat (gloss) maps on its uv set. Masks sit on a face chart fitted from the eye centres and optional nose tip, mouth, mouth corner and chin given in the part's mesh coordinates. One undo step; the maps are kept in the project.

- `chin`: array of number
- `eye_left`: array of number, required. Centre of the subject's left eye, in the part's mesh coordinates
- `eye_right`: array of number, required. Centre of the subject's right eye, in the part's mesh coordinates
- `key`: integer, from 1 to inf. Material that receives the maps; the part's own material when absent
- `layers`: array of object, required. In order, bottom first: {kind (foundation, concealer, blush, contour, highlight, bronzer, eyeshadow, eyeliner, brow_tint, lipstick, lip_gloss), color (linear sRGB), opacity 0..1, optional blend (normal or multiply), roughness, gloss}
- `mouth`: array of number. Mouth centre
- `mouth_corner`: array of number
- `nose_tip`: array of number
- `part`: integer, required, from 1 to inf. The face part: a triangle mesh with a uv set
- `size`: integer, default `1024`, from 64 to 4096. Map side in pixels
- `up`: array of number. The face's up direction (0, 1, 0)
- `uv_set`: integer, default `0`, from 0 to inf

Note: changes the document (undoable).

## texture

### texture.add

`fs.texture.add(texture=..., ...)`

Add a texture reference, optionally attaching it to a material.

- `key`: integer, from 1 to inf. Key; allocated when absent
- `material`: integer or null. Material that should use it
- `texture`: object, required (fields colour_space, path, role, uv_set)

Note: changes the document (undoable).

### texture.remove

`fs.texture.remove(key=...)`

Remove a texture reference and detach it from materials.

- `key`: integer, required, from 1 to inf. Texture

Note: changes the document (undoable).

## camera

### camera.add

`fs.camera.add(...)`

Add a saved camera, optionally making it active.

- `activate`: boolean. Make it the active camera
- `camera`: object (fields anamorphic_squeeze, aperture_blades, aperture_rotation_deg, aperture_shape, depth_of_field, f_number, fisheye_crop, fisheye_fov_deg, fisheye_mapping, focal_length_mm, focus_distance, keep_focus, name, ortho_height, position, projection, sensor_width_mm, shift_x, shift_y, target, up)
- `index`: integer, from 0 to inf. Position in the list

Note: changes the document (undoable).

### camera.set

`fs.camera.set(index=..., values=...)`

Change a saved camera; give only the fields to change.

- `index`: integer, required, from 0 to inf. Camera index
- `values`: object, required. Only the fields to change (fields anamorphic_squeeze, aperture_blades, aperture_rotation_deg, aperture_shape, depth_of_field, f_number, fisheye_crop, fisheye_fov_deg, fisheye_mapping, focal_length_mm, focus_distance, keep_focus, name, ortho_height, position, projection, sensor_width_mm, shift_x, shift_y, target, up)

Note: changes the document (undoable).

### camera.set_active

`fs.camera.set_active(index=...)`

Choose the camera that renders.

- `index`: integer, required, from 0 to inf. Camera index

Note: changes the document (undoable).

### camera.remove

`fs.camera.remove(index=...)`

Remove a saved camera (the last one cannot be removed).

- `index`: integer, required, from 0 to inf. Camera index

Note: changes the document (undoable).

### camera.duplicate

`fs.camera.duplicate(index=..., ...)`

Copy a saved camera with all its lens settings; the copy goes right after it, optionally made active.

- `activate`: boolean. Make the copy the active camera
- `index`: integer, required, from 0 to inf. Camera to copy
- `name`: string. Name of the copy; the original's name with " copy" when absent

Note: changes the document (undoable).

### camera.rename

`fs.camera.rename(index=..., name=...)`

Rename a saved camera.

- `index`: integer, required, from 0 to inf. Camera index
- `name`: string, required. New name

Note: changes the document (undoable).

### camera.frame

`fs.camera.frame(...)`

Move the active camera so every visible part fits the view, keeping its direction.

- `margin`: number, default `1.1`. Extra room around the parts

Note: changes the document (undoable).

### camera.pick_focus

`fs.camera.pick_focus(x=..., y=...)`

Focus the active camera on the part under an image point (fractions 0..1 of the rendered image): traces the pinhole ray the viewport picks with and sets focus_distance to the hit's depth along the view axis, as one undo step. Answers the distance and the part, or ok false with a reason when nothing is there.

- `x`: number, required, from 0 to 1. Image point across, 0 at the left edge, 1 at the right
- `y`: number, required, from 0 to 1. Image point down, 0 at the top edge, 1 at the bottom

Note: changes the document (undoable).

### camera.get

`fs.camera.get(...)`

One saved camera with every lens field (defaults included) and what follows from them at the document's aspect: whether the projection has a lens, whether depth of field is active, the aperture radius, the focus distance in force and the angles the picture covers.

- `index`: integer, from 0 to inf. Camera index; the active camera when absent

Note: reads only.

### camera.lens_kinds

`fs.camera.lens_kinds()`

The projections a camera can use with the settings each one reads and whether depth of field applies, the fisheye mappings and crops, the aperture shapes and the ranges of every lens field.

- no arguments

Note: reads only.

## environment

### environment.set

`fs.environment.set(values=...)`

Change the environment (sky or HDRI, rotation, brightness, background); give only the fields to change.

- `values`: object, required. Only the fields to change (fields background, background_colour, background_image, backplate, brightness, dome, pins, rotation, source)

Note: changes the document (undoable).

### environment.add_pin

`fs.environment.add_pin(...)`

Paint a studio light (a pin) into the environment; give only the fields that differ from the defaults; answers the new pin id.

- `index`: integer, from 0 to inf. Position in the list
- `pin`: object. A studio light painted into the environment (fields camera, colour, direction, enabled, id, intensity, name, roll, shape, softness)

Note: changes the document (undoable).

### environment.set_pin

`fs.environment.set_pin(id=..., values=...)`

Change an environment pin; give only the fields to change.

- `id`: integer, required, from 1 to inf. Pin id
- `values`: object, required. A studio light painted into the environment (fields camera, colour, direction, enabled, id, intensity, name, roll, shape, softness)

Note: changes the document (undoable).

### environment.remove_pin

`fs.environment.remove_pin(id=...)`

Remove an environment pin.

- `id`: integer, required, from 1 to inf. Pin id

Note: changes the document (undoable).

### environment.set_image

`fs.environment.set_image(role=..., ...)`

Set the backplate or the background image (an existing texture or a new file path) and its placement, or clear it; neither lights the scene.

- `clear`: boolean, default `false`. Remove the picture
- `colour_space`: "srgb" | "linear" | "acescg" | "data". Colour space of a new texture; by default linear for .hdr and .exr, else sRGB
- `path`: string. A picture file to add as a texture in the same step (environment.load_image also embeds it)
- `role`: "backplate" | "background", required. The backplate or the background image
- `texture`: integer or string. Existing document texture
- `values`: object. Only the fields to change (fields enabled, fit, intensity, reflections, rotation)

Note: changes the document (undoable).

### environment.load_image

`fs.environment.load_image(path=..., role=..., ...)`

Keep a picture inside the project and make it the backplate or the background image, as one undo step.

- `colour_space`: "srgb" | "linear" | "acescg" | "data". Colour space; by default linear for .hdr and .exr, else sRGB
- `path`: string, required. A PNG, JPEG, Radiance HDR or OpenEXR file; it is kept inside the project
- `role`: "backplate" | "background", required. The backplate (placed in the frame) or the background image (equirectangular)
- `values`: object. Fields of the picture to set as well (fit, intensity, enabled, rotation, reflections)

Note: changes the document (undoable).

### environment.edit

`fs.environment.edit(...)`

Edit the environment's picture (an HDR or EXR image, the built-in studio or a uniform colour): exposure, temperature, tint, saturation, contrast, blur and rotation, with its brightness and, unless bake_pins is false, its pins baked in. Answers an equirectangular preview as png_base64; writes a Radiance .hdr to path when given; apply makes it the environment with brightness 1 (and no pins when baked), undoable.

- `apply`: boolean, default `false`. Use the written picture as the environment (brightness 1; no pins when they were baked); needs path
- `bake_pins`: boolean, default `true`. Paint the environment's pins into the picture
- `blur`: number, default `0.0`, from 0.0 to 45.0. Blur radius in degrees
- `contrast`: number, default `1.0`, from 0.25 to 3.0. Around mid grey; 1 unchanged
- `exposure`: number, default `0.0`, from -10.0 to 10.0. Brightness change in stops
- `path`: string. Absolute .hdr path to write
- `preview`: integer, default `512`, from 64 to 2048. Width of the preview answered as png_base64
- `rotate`: number, default `0.0`, from -180.0 to 180.0. Turn the picture about the vertical axis, in degrees
- `saturation`: number, default `1.0`, from 0.0 to 3.0. 0 grey, 1 unchanged
- `temperature`: number, default `0.0`, from -1.0 to 1.0. Cooler (-1) to warmer (+1)
- `tint`: number, default `0.0`, from -1.0 to 1.0. Green (-1) to magenta (+1)
- `width`: integer, from 64 to 8192. Width of the written picture; the source's (2048 for the studio or a colour) when absent

Note: changes the document (undoable).

## ground

### ground.set

`fs.ground.set(values=...)`

Change the ground (shadow catcher, reflection, roughness, height).

- `values`: object, required. Only the fields to change (fields height, reflection, roughness, shadow_catcher)

Note: changes the document (undoable).

## light

### light.set_ies

`fs.light.set_ies(id=..., ...)`

Give a point or spot light an IES profile (an existing texture or a new file path), change its multiplier, rotation or intensity source, or clear it.

- `clear`: boolean, default `false`. Remove the profile
- `id`: integer or string, required. Light node
- `intensity`: "power" | "file". Strength from the light's power or from the file
- `multiplier`: number, from 0.0 to 1000000.0. Intensity multiplier
- `path`: string. A file to add as a texture in the same step (light.load_ies also embeds it)
- `rotation`: number. Turn about the light's axis, radians
- `texture`: integer or string. Existing document texture holding the .ies file

Note: changes the document (undoable).

### light.set_links

`fs.light.set_links(ids=..., list=..., ...)`

Set, add to, remove from or clear one link list (include, exclude, shadow_include, shadow_exclude) of lights; a group stands for its descendants.

- `ids`: array of integer or string, required. Light nodes
- `list`: "include" | "exclude" | "shadow_include" | "shadow_exclude", required. The list to change
- `nodes`: array of integer or string. Nodes; a group stands for its descendants
- `op`: "set" | "add" | "remove" | "clear". set replaces the list (default)

Note: changes the document (undoable).

### light.ies_info

`fs.light.ies_info(...)`

Read an IES (LM-63) file and report its edition, keywords, tilt, photometric type, angle ranges, symmetry, peak candela and lumens (optionally the resampled table); without a file, list the document's profiles and whether each loads.

- `path`: string. An .ies file (relative paths start at the document's folder); fshot: members are read from the project. Without path and texture, the document's profiles are listed with their load status
- `table`: boolean, default `false`. Include the resampled table's values (361 per row)
- `texture`: integer or string. A document texture holding an .ies file, instead of path

Note: reads only.

### light.load_ies

`fs.light.load_ies(id=..., path=..., ...)`

Check an IES file, keep it inside the project and give a point or spot light that profile, as one undo step.

- `id`: integer or string, required. Point or spot light node
- `intensity`: "power" | "file". Strength from the light's power or from the file's candela
- `multiplier`: number, from 0 to inf. Intensity multiplier (default 1, or the light's current one)
- `path`: string, required. The .ies file; it is checked, then kept inside the project
- `rotation`: number. Turn about the light's axis in radians

Note: changes the document (undoable).

## studio

### studio.apply_preset

`fs.studio.apply_preset(preset=..., ...)`

Apply a studio preset object as one step: fit it to the product's size, optionally centre and stand the product, replace the previous studio's lights group, set environment, ground, cameras, image style and render settings, and apply its first view.

- `centre`: boolean, default `false`. Override the preset: centre the product
- `front`: "+z" | "-z" | "+x" | "-x". Override the preset's front axis
- `keep_cameras`: boolean, default `false`. Add the preset's cameras after the document's
- `keep_lights`: boolean, default `false`. Keep earlier studios' light groups
- `nodes`: array of integer or string. The product: these nodes' parts (default every visible part)
- `preset`: object, required. A studio preset (format formshot.studio, version 1) (fields cameras, description, environment, format, framing, ground, id, image_style, lights, name, product, render, version, views)
- `stand`: boolean, default `false`. Override the preset: stand the product on the ground

Note: changes the document (undoable).

### studio.add_light

`fs.studio.add_light(kind=..., ...)`

Add a studio light around the subject as one step, sized to it and aimed at its centre: a softbox (optionally with a grid), a key disk, a close light, or a flag (a black card hidden from the camera; with block it stands between that light and the subject and cuts only that light).

- `at`: number, from 0.05 to 0.95. Flag with block: share of the way from the light to the subject (0.5)
- `azimuth`: number. Degrees about +Y from the subject's front (+Z), positive toward +X; by kind when absent
- `block`: integer or string. Flag: the light it cuts; it stands between that light and the subject
- `colour`: object. Colour as ACEScg rgb or a black-body temperature
- `distance`: number, from 0 to inf. Metres from the subject's centre; sized to the subject when absent
- `elevation`: number, from -89 to 89. Degrees above the subject's centre; by kind when absent
- `grid`: boolean, default `false`. Softbox: a grid narrows the beam
- `height`: number, from 0 to inf. Metres; sized to the subject when absent
- `kind`: "softbox" | "key_disk" | "close_light" | "flag", required. What to add
- `name`: string. Node name; the kind's name when empty
- `nodes`: array of integer or string. The subject: these nodes' parts (default every visible part)
- `power`: number, from 0 to inf. Lumens; sized to the subject when absent
- `width`: number, from 0 to inf. Metres (a disc's diameter); sized to the subject when absent

Note: changes the document (undoable).

### studio.list

`fs.studio.list()`

The studio presets: the built-in ones from the app's library, then the user's own from the user library's studios folder, each with its id, name, description, lights, environment, views, image style, the file path studio.apply takes, and valid plus error (a preset that does not validate is listed with its error).

- no arguments

Note: reads only.

### studio.apply

`fs.studio.apply(preset=..., ...)`

Apply a studio preset (an object or a preset file) to the document as one undo step; see studio.apply_preset for the options.

- `centre`: boolean, default `false`. Override the preset: centre the product
- `front`: "+z" | "-z" | "+x" | "-x". Override the preset's front axis
- `keep_cameras`: boolean, default `false`. Add the preset's cameras after the document's
- `keep_lights`: boolean, default `false`. Keep earlier studios' light groups
- `nodes`: array of integer or string. The product: these nodes' parts (default every visible part)
- `preset`: object or string, required. A preset object, or the path of a preset file
- `stand`: boolean, default `false`. Override the preset: stand the product on the ground

Note: changes the document (undoable).

### studio.capture

`fs.studio.capture(...)`

The current lights, environment, ground, cameras, image style and render settings as a studio preset normalised to the product's radius, with notes on what was left out; with path, also written as a preset file. The document is not changed.

- `name`: string. Name of the captured preset
- `nodes`: array of integer or string. The product: these nodes' parts (default every visible part)
- `path`: string. Also write the preset as a JSON file here (relative paths start at the document's folder)

## image

### image.set_style

`fs.image.set_style(values=...)`

Change exposure and tone mapping; only re-develops the image.

- `values`: object, required. Only the fields to change (fields blacks, bloom, bloom_knee, bloom_size, bloom_threshold, chromatic_aberration, contrast, exposure, highlights, saturation, shadows, sharpen, sharpen_radius, temperature, tint, tone_map, vignette, vignette_roundness, whites)

Note: changes the document (undoable).

### image.set

`fs.image.set(...)`

Change the image style (exposure, white balance, tones, saturation, contrast, bloom, sharpening, chromatic aberration, vignette, display transform); give only the fields to change at the top level; keeps every sample.

- `blacks`: number, default `0.0`, from -1.0 to 1.0. Blacks, up to 1.25 stops on tones under 4 stops below mid grey
- `bloom`: number, default `0.0`, from 0.0 to 1.0. Bloom: share of the light above the threshold spread by the glow (0 is off)
- `bloom_knee`: number, default `0.5`, from 0.0 to 1.0. Bloom soft knee as a fraction of the threshold
- `bloom_size`: number, default `0.029999999329447746`, from 0.0010000000474974513 to 0.25. Bloom size: Gaussian standard deviation as a fraction of the short side
- `bloom_threshold`: number, default `3.0`, from -4.0 to 16.0. Bloom threshold in stops above mid grey
- `chromatic_aberration`: number, default `0.0`, from -0.05000000074505806 to 0.05000000074505806. Lateral chromatic aberration: red scales out and blue in by this fraction
- `contrast`: number, default `1.0`, from 0.25 to 4.0. Contrast: power about mid grey 0.18
- `exposure`: number, default `0.0`, from -20.0 to 20.0. Exposure in stops
- `highlights`: number, default `0.0`, from -1.0 to 1.0. Highlights, up to 1.25 stops on tones 2.5 to 3 stops over mid grey
- `saturation`: number, default `1.0`, from 0.0 to 4.0. Saturation about ACEScg luminance
- `shadows`: number, default `0.0`, from -1.0 to 1.0. Shadows, up to 1.25 stops on tones 2.5 to 4 stops under mid grey
- `sharpen`: number, default `0.0`, from 0.0 to 4.0. Sharpening amount (0 is off)
- `sharpen_radius`: number, default `1.0`, from 0.30000001192092896 to 10.0. Sharpening radius in pixels
- `temperature`: number, default `6000.0`, from 1667.0 to 25000.0. White balance: kelvin of the white that becomes neutral (6000 is the ACES white)
- `tint`: number, default `0.0`, from -100.0 to 100.0. White balance tint; positive turns the picture magenta
- `tone_map`: "neutral" | "agx" | "aces" | "srgb" | "raw" or object, default `"neutral"`. Display transform: Khronos PBR Neutral, AgX, ACES 1.3 sRGB, clipped sRGB, raw, or an OpenColorIO display and view
- `vignette`: number, default `0.0`, from 0.0 to 0.949999988079071. Vignette: light lost in the corners (0 is off)
- `vignette_roundness`: number, default `1.0`, from 0.0 to 1.0. Vignette roundness: 0 follows the frame, 1 is circular
- `whites`: number, default `0.0`, from -1.0 to 1.0. Whites, up to 1.25 stops on tones from 3 stops over mid grey

Note: changes the document (undoable).

### image.display_transforms

`fs.image.display_transforms()`

The built-in display transforms (name, label, description, source), whether OpenColorIO configs can be read, and the current image style with its display transform; current_error says why an OpenColorIO choice cannot be built (the picture then shows PBR Neutral, named in shown).

- no arguments

Note: reads only.

### image.ocio_info

`fs.image.ocio_info(...)`

An OpenColorIO config's displays with their views and defaults, looks, colour spaces and its ACEScg space, for choosing an ocio display transform; each display lists the views this engine can show (shown_views) and why the others are refused (refused_views, view to reason).

- `path`: string. Path of a config.ocio file; the current style's config when absent

Note: reads only.

## render

### render.set_settings

`fs.render.set_settings(values=...)`

Change resolution, samples, bounces, seed and denoising.

- `values`: object, required. Only the fields to change (fields ao_distance, denoise, denoising, height, max_bounces, motion_blur, passes, samples, seed, transport, width)

Note: changes the document (undoable).

### render.start

`fs.render.start(...)`

Start progressive rendering in the background (preview size and sample target optional).

- `height`: integer, from 1 to inf. Preview height in pixels
- `preview`: boolean. Preview render (size from the window)
- `samples`: integer, from 1 to inf. Sample target; the document's when absent
- `width`: integer, from 1 to inf. Preview width in pixels; the document width when absent

### render.status

`fs.render.status()`

State, samples done, target and size of the background render; job moves whenever the film restarts from nothing, and the counters always belong to that job.

- no arguments

Note: reads only.

### render.frame

`fs.render.frame(...)`

The latest developed frame of the current job as png_base64, optionally denoised; png_base64 is null until the job has a frame (job says which job).

- `denoise`: boolean. Denoise the frame (does not touch accumulation)

Note: reads only.

### render.stop

`fs.render.stop()`

Stop the background render, keeping its samples.

- no arguments

### render.still

`fs.render.still(path=..., ...)`

Render the document to a file at full settings and wait for it (png, hdr or exr, the beauty only). For passes, psd, tiff or jpeg, or to keep working while it renders, use render.queue_add.

- `denoise`: boolean. Denoise; the document's setting when absent
- `exposure`: number. Exposure in stops
- `format`: "png" | "hdr" | "exr". File format; from the extension when absent
- `height`: integer, from 1 to inf. Height
- `path`: string, required. Target file: .png, .hdr or .exr
- `samples`: integer, from 1 to inf. Samples per pixel
- `seed`: integer, from 0 to inf. Sampler seed
- `threads`: integer, from 0 to inf. Worker threads (0 = all cores)
- `tone_map`: "neutral" | "agx" | "aces" | "srgb" | "raw" or string or object. Display transform for this render only; the document's when absent
- `transparent`: boolean. Transparent background
- `width`: integer, from 1 to inf. Width; the document's when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### render.develop

`fs.render.develop()`

Re-develop the current frame (after an image style change); keeps samples.

- no arguments

### render.interaction

`fs.render.interaction(active=...)`

Tell the engine whether the camera is moving: while active the preview adds 1-sample passes at reduced resolution (regime moving), then refines and settles at full resolution. Returns render.status.

- `active`: boolean, required. True while the camera is being moved, false when it stops

### render.devices

`fs.render.devices()`

Render engines this machine offers: {devices: [{id, name, kind, backend, ray_query, available, reason?}], current, active}. current is the selected device, active the one drawing now.

- no arguments

Note: reads only.

### render.set_device

`fs.render.set_device(id=...)`

Choose the engine for preview and final renders by id (cpu, gpu for the best adapter, gpu:<n>) for this session only, never saved in the project. A GPU that is unavailable, refuses the scene or fails falls back to the CPU with a note (also in render.status and render.still); a failed device is not retried this session.

- `id`: string, required. Device id from render.devices: cpu, gpu (the best adapter) or gpu:<n>

### render.region

`fs.render.region(...)`

Limit progressive passes and convergence statistics (samples, min and max samples, converged fraction) to a rectangle given as fractions of the image, or clear it with clear: true; samples are kept and the whole picture is still developed. The region stays for the session and follows device changes. GPU devices apply it; the CPU path tracer answers with region_note (not supported on this device yet) and keeps rendering the whole image. Returns render.status with applied.

- `clear`: boolean. Remove the region: passes cover the whole image again
- `height`: number, from 0 to 1. Height as a fraction of the image height
- `width`: number, from 0 to 1. Width as a fraction of the image width
- `x`: number, from 0 to 1. Left edge as a fraction of the image width
- `y`: number, from 0 to 1. Top edge as a fraction of the image height

### render.viewport

`fs.render.viewport(...)`

Viewport preferences for this session: quality (smooth, balanced, sharp) or budget_ms sets the time an interaction pass aims at (16, 33, 66 ms); adaptive turns adaptive sampling on or off while refining. Returns render.status.

- `adaptive`: boolean. Adaptive sampling while refining at full resolution
- `budget_ms`: number, from 5 to 1000. Interaction time budget in milliseconds (overrides quality)
- `quality`: "smooth" | "balanced" | "sharp". Interaction time budget: smooth 16 ms, balanced 33 ms, sharp 66 ms

### render.passes

`fs.render.passes()`

The render passes the engine can write beside the beauty (name, class, channels, whether it is scene-linear, how it is sampled, description), which of them the document asks for, and the occlusion distance. Ask for passes with render.set_settings values.passes (a list of pass names or the group names all, light, data, id and cryptomatte).

- no arguments

Note: reads only.

### render.queue_add

`fs.render.queue_add(folder=..., ...)`

Queue a final render of the current document (as it is now) or of a saved project: camera (index, name, active or all), size, samples, passes, denoise, device, output folder, file name template and format (one multi-layer exr, one layered psd, or one png, jpeg or tiff per pass); measurements true draws the visible measurements into the beauty. Jobs render one at a time in the background while the viewport keeps working; files appear only when complete. Answers the new jobs and the queue.

- `alpha`: boolean. Write an alpha channel with the beauty; on for a transparent background when absent (never in jpeg)
- `ao_distance`: number, from 0 to 1000. Reach of the ambient_occlusion pass in metres
- `camera`: integer or string. Camera index, camera name, active (the default: the document's camera as it is now) or all (one job per camera)
- `compression`: string. exr: none, zips, zip (default), piz; tiff: none, deflate (default); psd: raw, rle, zip (default)
- `denoise`: boolean. Denoise the beauty with the document's render.denoising (denoiser, quality_final, strength); the document's render.denoise when absent
- `depth`: 8 | 16, default `8`. Bits per channel of png, psd and integer tiff
- `device`: string. cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent. A GPU that cannot render the scene falls back to the CPU with a note.
- `float`: boolean. tiff only: 32-bit float scene-linear instead of display-referred integers
- `folder`: string, required. Absolute output folder; created when missing. The engine writes nowhere else.
- `format`: "exr" | "psd" | "png" | "jpeg" | "tiff", default `"png"`. exr: one multi-layer OpenEXR (scene-linear ACEScg); psd: one layered Photoshop file; png, jpeg, tiff: one file per pass
- `frame`: integer, default `1`, from 0 to inf. Value of the {frame} token (4 digits)
- `height`: integer, from 1 to 16384. Output height; the document's when absent
- `label`: string. Free text shown in the list
- `measurements`: boolean, default `false`. Draw the document's visible measurements into the beauty (lines, end ticks and labels, as measure.render does; pinhole and orthographic cameras)
- `name`: string. File name template without extension; tokens {project} {camera} {pass} {date} {time} {frame} {job} {width} {height} {samples}; default {project}_{camera}_{pass}
- `overwrite`: boolean. Replace existing files; otherwise _2, _3, ... is added
- `passes`: array of "diffuse_direct" | "diffuse_indirect" | "specular_direct" | "specular_indirect" | "transmission" | "emission" | "environment" | "catcher_shadow" | "catcher_reflection" | "depth" | "normal" | "position" | "albedo" | "roughness" | "uv" | "object_id" | "material_id" | "alpha" | "sample_count" | "shadow" | "ambient_occlusion" | "crypto_object" | "crypto_material" | "all" | "light" | "data" | "id" | "cryptomatte". Passes written beside the beauty (names or groups); the document's render.passes when absent
- `precision`: "half" | "float", default `"half"`. exr colour precision (depth, position, ids and Cryptomatte are always float)
- `project`: string. Path of a saved .fshot project to render instead of the current document (read when the job starts)
- `quality`: integer, from 1 to 100. jpeg quality (default 90)
- `samples`: integer, from 1 to 1048576. Samples per pixel; the document's when absent
- `seed`: integer, from 0 to inf. Sampler seed; the document's when absent
- `transparent`: boolean. Transparent background; the document's background when absent
- `width`: integer, from 1 to 16384. Output width; the document's when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### render.queue_list

`fs.render.queue_list()`

The render queue in run order: each job's state (queued, running, writing, done, failed, cancelled), progress, samples, device, files written and error, whether the queue is paused, and a revision that moves on every change (poll this for progress).

- no arguments

Note: reads only.

### render.queue_cancel

`fs.render.queue_cancel(id=...)`

Cancel a queued job, or stop a running one between tiles; nothing is left under a final file name. Answers the job.

- `id`: integer, required, from 1 to inf. Job id from render.queue_list

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### render.queue_remove

`fs.render.queue_remove(id=...)`

Remove a job from the queue (a running job is cancelled first). A finished job whose frame a movie or spin export still being made needs is kept, and the call is refused. Answers the queue.

- `id`: integer, required, from 1 to inf. Job id from render.queue_list

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### render.queue_move

`fs.render.queue_move(id=..., index=...)`

Move a queued job to another position in the run order. Answers the queue.

- `id`: integer, required, from 1 to inf. Job id from render.queue_list
- `index`: integer, required, from 0 to inf. New position in the list (clamped)

### render.queue_clear

`fs.render.queue_clear()`

Remove every done, failed and cancelled job from the queue, keeping the finished frames that a movie or spin export still being made needs. Answers the queue.

- no arguments

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### render.queue_pause

`fs.render.queue_pause(paused=...)`

Hold new jobs back (paused true; the running job finishes) or let the queue run again. Answers the queue.

- `paused`: boolean, required. True holds new jobs back; the running job finishes

### render.output_formats

`fs.render.output_formats()`

The output formats of render.queue_add with their options and defaults, the file name tokens, the default name template and the pass names.

- no arguments

Note: reads only.

### render.output_thumbnail

`fs.render.output_thumbnail(path=..., ...)`

A small PNG (png_base64) of a finished output file (png, jpeg, single-part exr, psd composite, tiff first page), scene-linear files shown with the sRGB curve.

- `path`: string, required. Absolute path of a finished output file (png, jpeg, exr, psd, tiff)
- `size`: integer, default `256`, from 16 to 1024. Longest side of the thumbnail

Note: reads only.

## units

### units.set_display

`fs.units.set_display(unit=...)`

Change the unit lengths are shown in; nothing moves.

- `unit`: "unspecified" | "mm" | "cm" | "m" | "in" | "ft", required. Display unit

Note: changes the document (undoable).

## document

### document.set_info

`fs.document.set_info(values=...)`

Change document metadata (name, author, description).

- `values`: object, required. Only the fields to change (fields author, description, name, writer)

Note: changes the document (undoable).

### document.new

`fs.document.new(...)`

Same as file.new ({path?, title?, template?} unchanged). Another name for `file.new`.

- `path`: string. Where the project will be saved (not written now)
- `template`: string. empty-studio, product-white, studio-light, studio-dark, dark-studio, spheres, turntable, daylight or sample
- `title`: string. Document name

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### document.open

`fs.document.open(path=..., ...)`

Same as file.open ({path} unchanged). Another name for `file.open`.

- `cad_quality`: "draft" | "medium" | "high" | "ultra" or object. Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean, default `false`. Move the model's footprint centre to the origin
- `clip`: string. glTF and GLB: pose the model as one of its clips has it, by the clip's name or its number from 0; left out, the model stands as the file has it, with its skeleton and face shapes
- `clip_time`: number, default `0`, from 0 to inf. Seconds into the clip
- `merge`: boolean, default `false`. Put everything the file holds under one group
- `name`: string. Name for the imported group (the original file name)
- `native`: boolean, default `true`. Restore the FormShot materials a FormShot export wrote into the file (GLB extras, USD custom data); false reads the file's own materials only
- `options`: object. Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here) (fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group)
- `path`: string, required. A .fshot project, or a model file (glb, gltf, obj, stl, ply, 3mf, fbx, usd, usda, usdc, usdz, 3dm, ifc, step, stp, iges, igs) opened as a new document; the other options apply to a model only
- `stand_on_floor`: boolean, default `true`. Lift the model so its lowest point rests at height 0
- `template`: string. Material template id (template.list) applied to the imported parts when the import finishes, in the same undo step
- `units`: "auto" | "mm" | "cm" | "m" | "in" | "ft". Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: "auto" | "y" | "z". Axis that points up in the file; auto takes what the file declares, else y

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### document.import

`fs.document.import_(path=..., ...)`

Same as file.import ({path, name?, options?} unchanged). Another name for `file.import`.

- `cad_quality`: "draft" | "medium" | "high" | "ultra" or object. Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean, default `false`. Move the model's footprint centre to the origin
- `clip`: string. glTF and GLB: pose the model as one of its clips has it, by the clip's name or its number from 0; left out, the model stands as the file has it, with its skeleton and face shapes
- `clip_time`: number, default `0`, from 0 to inf. Seconds into the clip
- `frame`: boolean. Frame the camera on the result (default: only when the document had no parts)
- `merge`: boolean, default `false`. Put everything the file holds under one group
- `name`: string. Name for the imported group (the original file name)
- `native`: boolean, default `true`. Restore the FormShot materials a FormShot export wrote into the file (GLB extras, USD custom data); false reads the file's own materials only
- `options`: object. Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here) (fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group)
- `path`: string, required. Model file: glb, gltf, obj, stl, ply, 3mf, fbx, usd, usda, usdc, usdz, 3dm, ifc, or step, stp, iges, igs through the CAD worker
- `stand_on_floor`: boolean, default `true`. Lift the model so its lowest point rests at height 0
- `template`: string. Material template id (template.list) applied to the imported parts when the import finishes, in the same undo step
- `units`: "auto" | "mm" | "cm" | "m" | "in" | "ft". Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: "auto" | "y" | "z". Axis that points up in the file; auto takes what the file declares, else y

Note: changes the document (undoable).

### document.save

`fs.document.save(...)`

Same as file.save ({path?} unchanged). Another name for `file.save`.

- `path`: string. Target .fshot; the document's own path when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### document.close

`fs.document.close()`

Same as file.close ({} unchanged). Another name for `file.close`.

- no arguments

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## anim

### anim.add_rig

`fs.anim.add_rig(rig=..., ...)`

Add a rig (turntable, orbit or camera_path): motion made from a few settings; fields left out take their defaults and the animation's range.

- `index`: integer, from 0 to inf. Position in the rig list; last when absent
- `rig`: object, required. A rig with its kind: turntable, orbit or camera_path; fields left out take their defaults

Note: changes the document (undoable).

### anim.set_rig

`fs.anim.set_rig(id=..., values=...)`

Change a rig; give only the fields to change (null clears an optional one); its id and kind stay.

- `id`: string, required. Rig id
- `values`: object, required. Fields to change; null clears an optional one (fields camera, closed, direction, ease_in, ease_out, end, look_at, name, node, points, roll, start, start_angle, turns)

Note: changes the document (undoable).

### anim.remove_rig

`fs.anim.remove_rig(id=...)`

Remove a rig.

- `id`: string, required. Rig id

Note: changes the document (undoable).

### anim.turntable

`fs.anim.turntable(...)`

Turn the product (or one node) about its centre as a seamless loop over the animation's range; frames or seconds set the range to exactly that many frames, the turn spanning one frame more so no frame repeats.

- `direction`: "ccw" | "cw". Direction seen from above: ccw (counterclockwise, default) or cw
- `fps`: number, from 1 to 1000. Frames per second; the animation's when absent
- `frames`: integer, from 2 to inf. Frames in the loop: the range becomes exactly this many frames and the turn spans one more, so the loop is seamless
- `id`: string. Id of the new rig; turntable<n> when absent
- `node`: integer, from 1 to inf. Node to turn; the whole product when absent
- `seconds`: number, from 0 to inf. Loop length in seconds when frames is absent (rounded to whole frames)
- `turns`: number. Full turns over the loop (default 1)

Note: changes the document (undoable).

### anim.orbit

`fs.anim.orbit(...)`

Circle a camera (the active one by default) around the product at its current distance and height, looking at the product's centre, as a loop over the animation's range.

- `camera`: integer, from 0 to inf. Camera index; the active camera when absent
- `direction`: "ccw" | "cw". Direction seen from above: ccw (counterclockwise, default) or cw
- `ease_in`: number, from 0.0 to 1.0. Share of the run spent speeding up from rest (0, the default, starts at full speed)
- `ease_out`: number, from 0.0 to 1.0. Share of the run spent slowing down to rest; ease_in + ease_out at most 1
- `end`: number. End time in seconds; when absent the animation's end, one frame past it for motion that loops
- `id`: string. Id of the new rig; orbit<n> when absent
- `start`: number. Start time in seconds; the animation's start when absent
- `turns`: number. Full turns from start to end (default 1)

Note: changes the document (undoable).

### anim.camera_path

`fs.anim.camera_path(points=..., ...)`

Move a camera (the active one by default) along a smooth curve through points at constant speed over the animation's range, looking at a point, a node or the product's centre.

- `camera`: integer, from 0 to inf. Camera index; the active camera when absent
- `closed`: boolean. The curve returns smoothly to its first point
- `ease_in`: number, from 0.0 to 1.0. Share of the run spent speeding up from rest (0, the default, starts at full speed)
- `ease_out`: number, from 0.0 to 1.0. Share of the run spent slowing down to rest; ease_in + ease_out at most 1
- `end`: number. End time in seconds; when absent the animation's end, one frame past it for motion that loops
- `id`: string. Id of the new rig; path<n> when absent
- `look_at`: object or null. What the camera looks at: {"point": [x, y, z]} or {"node": id} (its centre, following it); the product's centre when absent
- `points`: array of array of number, required. Control points [x, y, z] in metres; the curve passes through each (2 or more, 3 or more when closed)
- `roll`: number. Roll in degrees about the viewing direction; positive banks to the right
- `start`: number. Start time in seconds; the animation's start when absent

Note: changes the document (undoable).

### anim.set

`fs.anim.set(...)`

Change the animation timeline: frames per second, start and end in seconds; give only the fields to change.

- `end`: number. End of the timeline (its last frame), seconds
- `fps`: number, from 0 to 240.0. Frames per second (default 30)
- `start`: number. Start of the timeline, seconds

Note: changes the document (undoable).

### anim.key

`fs.anim.key(target=..., time=..., ...)`

Key a target (a node's translation, rotation or scale, a camera field, a material parameter, a light field or a node's visibility) at a time; without a value it keys the value the target has at that time. Replaces a key already at that time.

- `id`: string. Key id; the key at that time, or a new id, when absent
- `interpolation`: "step" | "linear" | "smooth" | "ease". To the next key: step holds, linear goes straight, smooth is a monotone cubic through the keys (no overshoot), ease stops at both keys
- `target`: object, required. What the key drives
- `time`: number, required. Seconds
- `track`: string. Track id for a new track; chosen when absent
- `value`: number or boolean or string or array of number. A number; true or false for switches; [x, y, z] for vectors; [r, g, b] (ACEScg) or an sRGB hex string for colours; [x, y, z, w] or Euler degrees [x, y, z] for rotations

Note: changes the document (undoable).

### anim.set_key

`fs.anim.set_key(...)`

Change one key's time, value or interpolation (step, linear, smooth, ease); name the track or its target, and the key or its time.

- `at`: number. Time of the key, within half a frame (instead of key)
- `interpolation`: "step" | "linear" | "smooth" | "ease". To the next key: step holds, linear goes straight, smooth is a monotone cubic through the keys (no overshoot), ease stops at both keys
- `key`: string. Key id (or give at)
- `target`: object. What the key drives
- `time`: number. New time, seconds
- `track`: string. Track id (or give target)
- `value`: number or boolean or string or array of number. A number; true or false for switches; [x, y, z] for vectors; [r, g, b] (ACEScg) or an sRGB hex string for colours; [x, y, z, w] or Euler degrees [x, y, z] for rotations

Note: changes the document (undoable).

### anim.remove_key

`fs.anim.remove_key(...)`

Remove one key; a track left without keys is removed.

- `at`: number. Time of the key, within half a frame (instead of key)
- `key`: string. Key id (or give at)
- `target`: object. What the key drives
- `track`: string. Track id (or give target)

Note: changes the document (undoable).

### anim.move_key

`fs.anim.move_key(time=..., ...)`

Move one key to another time; drags of the same key merge into one undo step.

- `at`: number. Time of the key, within half a frame (instead of key)
- `key`: string. Key id (or give at)
- `target`: object. What the key drives
- `time`: number, required. New time, seconds
- `track`: string. Track id (or give target)

Note: changes the document (undoable).

### anim.remove_track

`fs.anim.remove_track(...)`

Remove a track with all its keys; the target keeps its stored value.

- `target`: object. What the key drives
- `track`: string. Track id (or give target)

Note: changes the document (undoable).

### anim.set_track

`fs.anim.set_track(keys=..., target=..., ...)`

Set every key of a target's track at once (creating the track), replacing the keys it had: for baked or streamed motion, one command instead of a key at a time.

- `keys`: array of object, required. Every key of the track, replacing the keys it had
- `target`: object, required. What the key drives
- `track`: string. Track id for a new track; the target's track, or a new id, when absent

Note: changes the document (undoable).

### anim.clear

`fs.anim.clear(...)`

Remove every keyed track; with all true also remove the rigs and reset the timeline, leaving no animation.

- `all`: boolean. Also remove the rigs and reset the timeline

Note: changes the document (undoable).

### anim.seek

`fs.anim.seek(...)`

Show the animation at a time (seconds) or a frame number: the viewport restarts at that time and renders use it; time null shows the document's stored values again. The document does not change.

- `frame`: integer, from 0 to inf. Frame number counted from the timeline's start (instead of time)
- `time`: number or null. Seconds; null shows the stored values again

### anim.status

`fs.anim.status()`

The animation's timeline and the time shown: time and frame, start, end, fps, frame count, each track with its target, key times, values and interpolations and the key sitting at the time shown (key_at_time), and the rigs (each with id, kind, name, start, end, node or camera and its other fields; rig_count counts them).

- no arguments

Note: reads only.

### anim.sample

`fs.anim.sample(target=..., ...)`

Values of one target over a list of times (every frame when times is absent), as the renderer would see them, with the times of its keys; rotations also as Euler degrees. For drawing curves in a timeline.

- `target`: object, required. What the key drives
- `times`: array of number. Seconds; every frame of the timeline when absent

Note: reads only.

### anim.render

`fs.anim.render(folder=..., ...)`

Render frames of the animation through the render queue, one job per frame (each with its own progress and cancel), named {project}_{camera}_{frame} by default with 4-digit frame numbers; with video, a movie job after the frames encodes them with ffmpeg into mp4, webm, mov or gif and reports the encoder, the movie's path and any ffmpeg error. Takes every render.queue_add argument but frame and project.

- `alpha`: boolean. Write an alpha channel with the beauty; on for a transparent background when absent (never in jpeg)
- `ao_distance`: number, from 0 to 1000. Reach of the ambient_occlusion pass in metres
- `camera`: integer or string. Camera index, camera name, active (the default: the document's camera as it is now) or all (one job per camera)
- `compression`: string. exr: none, zips, zip (default), piz; tiff: none, deflate (default); psd: raw, rle, zip (default)
- `denoise`: boolean. Denoise the beauty with the document's render.denoising (denoiser, quality_final, strength); the document's render.denoise when absent
- `depth`: 8 | 16, default `8`. Bits per channel of png, psd and integer tiff
- `device`: string. cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent. A GPU that cannot render the scene falls back to the CPU with a note.
- `float`: boolean. tiff only: 32-bit float scene-linear instead of display-referred integers
- `folder`: string, required. Absolute output folder; created when missing. The engine writes nowhere else.
- `format`: "exr" | "psd" | "png" | "jpeg" | "tiff", default `"png"`. exr: one multi-layer OpenEXR (scene-linear ACEScg); psd: one layered Photoshop file; png, jpeg, tiff: one file per pass
- `frames`: array of integer. [first, last] frame numbers to render, 1 being the animation's start; the whole range when absent
- `height`: integer, from 1 to 16384. Output height; the document's when absent
- `label`: string. Free text shown in the list
- `measurements`: boolean, default `false`. Draw the document's visible measurements into the beauty (lines, end ticks and labels, as measure.render does; pinhole and orthographic cameras)
- `name`: string. File name template of each frame (tokens as render.queue_add; {frame} is the frame number, 4 digits); default {project}_{camera}_{frame}
- `overwrite`: boolean. Replace existing files; otherwise _2, _3, ... is added
- `passes`: array of "diffuse_direct" | "diffuse_indirect" | "specular_direct" | "specular_indirect" | "transmission" | "emission" | "environment" | "catcher_shadow" | "catcher_reflection" | "depth" | "normal" | "position" | "albedo" | "roughness" | "uv" | "object_id" | "material_id" | "alpha" | "sample_count" | "shadow" | "ambient_occlusion" | "crypto_object" | "crypto_material" | "all" | "light" | "data" | "id" | "cryptomatte". Passes written beside the beauty (names or groups); the document's render.passes when absent
- `precision`: "half" | "float", default `"half"`. exr colour precision (depth, position, ids and Cryptomatte are always float)
- `quality`: integer, from 1 to 100. jpeg quality (default 90)
- `samples`: integer, from 1 to 1048576. Samples per pixel; the document's when absent
- `seed`: integer, from 0 to inf. Sampler seed; the document's when absent
- `step`: integer, default `1`, from 1 to inf. Render every step-th frame of the range
- `transparent`: boolean. Transparent background; the document's background when absent
- `video`: object. Encode a movie with ffmpeg after the last frame is written (a movie job queued after the frame jobs) (fields folder, format, fps, keep_frames, name, quality)
- `width`: integer, from 1 to 16384. Output width; the document's when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### anim.clip_info

`fs.anim.clip_info(...)`

Read an F3CLIP skeletal clip (form3d's motion format) without changing anything: its name, frame rate, frames, duration, whether it loops, its root motion and travel, and its joints with their parents.

- `clip`: string. An F3CLIP clip (form3d's skeletal clip format) as standard base64; or give path
- `path`: string. An .f3clip file (relative paths start at the document's folder); or give clip

Note: reads only.

### anim.apply_clip

`fs.anim.apply_clip(...)`

Play an F3CLIP skeletal clip on nodes as one step: each bound node (a part per bone, or a group) follows its joint's motion relative to the clip's first frame, keyed as translation and rotation tracks from start, cycles times; a node under another bound node follows its joint relative to that node. The timeline grows to hold the clip. Replaces earlier translation and rotation keys of those nodes.

- `bindings`: array of object. Which node follows which joint; when absent, every node under root whose name is a joint's name (ignoring case)
- `clip`: string. An F3CLIP clip (form3d's skeletal clip format) as standard base64; or give path
- `cycles`: integer, default `1`, from 1 to 1000. Times the clip plays in a row (a looping clip carries its travel on)
- `in_place`: boolean, default `false`. Remove the root's horizontal travel
- `path`: string. An .f3clip file (relative paths start at the document's folder); or give clip
- `root`: integer or string. Without bindings, match joint names only under this node (the whole scene when absent)
- `space`: integer or string. The node whose frame is the clip's space (Y up, Z forward, metres); the world when absent
- `start`: number, default `0`. Seconds on the timeline where the clip's first frame lands

Note: changes the document (undoable).

## config

### config.add_option

`fs.config.add_option(...)`

Add a configurator option (something the customer chooses, such as colour or trim), optionally with its first choices and a default; the id is option<n> when not given.

- `choices`: array of object. Choices to start with
- `default`: string. Choice in force while nothing is selected; the first choice when absent (letters, digits, _, - and .)
- `id`: string. Option id; option<n> with the lowest free number when absent (letters, digits, _, - and .)
- `index`: integer, from 0 to inf. Position in the list; last when absent
- `name`: string. Name shown to the customer; Option <n> when empty

Note: changes the document (undoable).

### config.set_option

`fs.config.set_option(option=..., ...)`

Rename a configurator option or change its default choice (null clears it).

- `default`: string or null. New default choice id; null clears it
- `name`: string. New name
- `option`: string, required. Option id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.remove_option

`fs.config.remove_option(option=...)`

Remove a configurator option with its choices and every rule that names it; the scene is not changed.

- `option`: string, required. Option id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.move_option

`fs.config.move_option(index=..., option=...)`

Move a configurator option to another position in the list.

- `index`: integer, required, from 0 to inf. New position (clamped)
- `option`: string, required. Option id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.add_choice

`fs.config.add_choice(option=..., ...)`

Add a choice to a configurator option with the actions choosing it runs (variant, model_set, shot, show, hide, material); the id is choice<n> when not given.

- `actions`: array of object. What choosing it does, in order
- `id`: string. Choice id; choice<n> with the lowest free number in the option when absent (letters, digits, _, - and .)
- `index`: integer, from 0 to inf. Position in the option; last when absent
- `name`: string. Name shown to the customer; Choice <n> when empty
- `option`: string, required. Option id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.set_choice

`fs.config.set_choice(choice=..., option=..., ...)`

Rename a configurator choice or replace its actions; give only what changes.

- `actions`: array of object. New action list; replaces the old one
- `choice`: string, required. Choice id (letters, digits, _, - and .)
- `name`: string. New name
- `option`: string, required. Option id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.remove_choice

`fs.config.remove_choice(choice=..., option=...)`

Remove a choice from a configurator option; rules it triggers go, and it leaves the choice lists of rules on its option (a rule left with none goes).

- `choice`: string, required. Choice id (letters, digits, _, - and .)
- `option`: string, required. Option id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.move_choice

`fs.config.move_choice(choice=..., index=..., option=...)`

Move a choice to another position in its configurator option.

- `choice`: string, required. Choice id (letters, digits, _, - and .)
- `index`: integer, required, from 0 to inf. New position in the option (clamped)
- `option`: string, required. Option id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.add_rule

`fs.config.add_rule(choice=..., choices=..., option=..., target=..., ...)`

Add a configurator rule: while option is on choice, target requires one of choices (kind requires) or none of them (kind excludes); the id is rule<n> when not given.

- `choice`: string, required. The triggering choice (letters, digits, _, - and .)
- `choices`: array of string, required. Choices of the target option
- `id`: string. Rule id; rule<n> with the lowest free number when absent (letters, digits, _, - and .)
- `kind`: "requires" | "excludes", default `"requires"`. requires: target must be on one of choices; excludes: on none of them
- `option`: string, required. Option whose choice triggers the rule (letters, digits, _, - and .)
- `target`: string, required. Option the rule restricts (another option) (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.remove_rule

`fs.config.remove_rule(rule=...)`

Remove a configurator rule.

- `rule`: string, required. Rule id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.select

`fs.config.select(choice=..., option=...)`

Choose one choice of a configurator option and run its actions; options a rule now forbids move to their first allowed choice and run theirs, all as one undo step.

- `choice`: string, required. Choice id (letters, digits, _, - and .)
- `option`: string, required. Option id (letters, digits, _, - and .)

Note: changes the document (undoable).

### config.apply

`fs.config.apply(selection=...)`

Set a whole configuration at once (choice per option; options left out keep their choice where the rules allow) and run every option's actions in option order, as one undo step.

- `selection`: object, required. Choice id per option id

Note: changes the document (undoable).

### config.get

`fs.config.get()`

The configurator: options with their choices and actions, the choice in force for each, whether each choice keeps every rule with the other options as they are (allowed; config.select on a choice that is not moves other options), the rules, and the current configuration's name and whether it keeps every rule.

- no arguments

Note: reads only.

### config.check

`fs.config.check()`

Problems with the configurator: rules naming missing options or choices, options with no valid choice, choices that no valid configuration can use, a current configuration that breaks a rule, and actions naming missing nodes, materials, variants, model sets or shots. ok is true when there are none.

- no arguments

Note: reads only.

### config.list

`fs.config.list(...)`

Every valid configuration (one choice per option that keeps every rule), in option and choice order, up to limit, with the total count. Each has a name made from option and choice names and its selection for config.apply.

- `limit`: integer, default `100`, from 1 to 10000. Most configurations listed; the count covers them all

Note: reads only.

### config.render_all

`fs.config.render_all(folder=..., ...)`

Queue one final render per valid configuration (up to limit): each renders a copy of the document with that configuration applied, at the time shown (anim.seek), so the open document never changes. Takes render.queue_add's arguments; file names may use {config} and {variant}, and default to {project}_{config}_{pass}. Answers the new jobs.

- `alpha`: boolean. Write an alpha channel with the beauty; on for a transparent background when absent (never in jpeg)
- `ao_distance`: number, from 0 to 1000. Reach of the ambient_occlusion pass in metres
- `camera`: integer or string. Camera index, camera name, active (the default: the document's camera as it is now) or all (one job per camera)
- `compression`: string. exr: none, zips, zip (default), piz; tiff: none, deflate (default); psd: raw, rle, zip (default)
- `denoise`: boolean. Denoise the beauty with the document's render.denoising (denoiser, quality_final, strength); the document's render.denoise when absent
- `depth`: 8 | 16, default `8`. Bits per channel of png, psd and integer tiff
- `device`: string. cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent. A GPU that cannot render the scene falls back to the CPU with a note.
- `float`: boolean. tiff only: 32-bit float scene-linear instead of display-referred integers
- `folder`: string, required. Absolute output folder; created when missing. The engine writes nowhere else.
- `format`: "exr" | "psd" | "png" | "jpeg" | "tiff", default `"png"`. exr: one multi-layer OpenEXR (scene-linear ACEScg); psd: one layered Photoshop file; png, jpeg, tiff: one file per pass
- `frame`: integer, default `1`, from 0 to inf. Value of the {frame} token (4 digits)
- `height`: integer, from 1 to 16384. Output height; the document's when absent
- `label`: string. Free text shown in the list
- `limit`: integer, default `100`, from 1 to 10000. Most configurations queued, in list order
- `measurements`: boolean, default `false`. Draw the document's visible measurements into the beauty (lines, end ticks and labels, as measure.render does; pinhole and orthographic cameras)
- `name`: string, default `"{project}_{config}_{pass}"`. File name template without extension; render.queue_add's tokens plus {config} (the configuration's name) and {variant} (the active variants)
- `overwrite`: boolean. Replace existing files; otherwise _2, _3, ... is added
- `passes`: array of "diffuse_direct" | "diffuse_indirect" | "specular_direct" | "specular_indirect" | "transmission" | "emission" | "environment" | "catcher_shadow" | "catcher_reflection" | "depth" | "normal" | "position" | "albedo" | "roughness" | "uv" | "object_id" | "material_id" | "alpha" | "sample_count" | "shadow" | "ambient_occlusion" | "crypto_object" | "crypto_material" | "all" | "light" | "data" | "id" | "cryptomatte". Passes written beside the beauty (names or groups); the document's render.passes when absent
- `precision`: "half" | "float", default `"half"`. exr colour precision (depth, position, ids and Cryptomatte are always float)
- `quality`: integer, from 1 to 100. jpeg quality (default 90)
- `samples`: integer, from 1 to 1048576. Samples per pixel; the document's when absent
- `seed`: integer, from 0 to inf. Sampler seed; the document's when absent
- `transparent`: boolean. Transparent background; the document's background when absent
- `width`: integer, from 1 to 16384. Output width; the document's when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## shot

### shot.add

`fs.shot.add(...)`

Save the current view as a named shot: the active camera with its lens, image style, environment and ground, render settings, each light's on, power and colour, every node's visibility and the chosen variants; include picks what applying it restores.

- `id`: string. Id for the new shot; the lowest free shot<n> when absent
- `include`: object or array of "camera" | "image" | "environment" | "render" | "lights" | "visibility" | "variants". What applying the shot restores: an object of the flags to change (camera, image, environment with the ground, render, lights, visibility, variants; all on for a new shot), or a list of the parts to include
- `index`: integer, from 0 to inf. Position in the list; last when absent
- `name`: string. Name; Shot <n> when absent

Note: changes the document (undoable).

### shot.update

`fs.shot.update(id=..., ...)`

Recapture a shot from the current document, keeping its id and name; include changes its flags at the same time.

- `id`: string, required. Shot id (shot.list lists them)
- `include`: object or array of "camera" | "image" | "environment" | "render" | "lights" | "visibility" | "variants". What applying the shot restores: an object of the flags to change (camera, image, environment with the ground, render, lights, visibility, variants; all on for a new shot), or a list of the parts to include

Note: changes the document (undoable).

### shot.set

`fs.shot.set(id=..., ...)`

Rename a shot or change its include flags; the captured state is kept.

- `id`: string, required. Shot id (shot.list lists them)
- `include`: object or array of "camera" | "image" | "environment" | "render" | "lights" | "visibility" | "variants". What applying the shot restores: an object of the flags to change (camera, image, environment with the ground, render, lights, visibility, variants; all on for a new shot), or a list of the parts to include
- `name`: string. New name

Note: changes the document (undoable).

### shot.remove

`fs.shot.remove(id=...)`

Remove a shot.

- `id`: string, required. Shot id (shot.list lists them)

Note: changes the document (undoable).

### shot.move

`fs.shot.move(id=..., index=...)`

Move a shot to another position in the list.

- `id`: string, required. Shot id (shot.list lists them)
- `index`: integer, required, from 0 to inf. New position in the list (clamped)

Note: changes the document (undoable).

### shot.duplicate

`fs.shot.duplicate(id=..., ...)`

Copy a shot; the copy goes right after it with a new id.

- `id`: string, required. Shot id (shot.list lists them)
- `name`: string. Name of the copy; the original's name with " copy" when absent
- `new_id`: string. Id of the copy; the lowest free shot<n> when absent

Note: changes the document (undoable).

### shot.apply

`fs.shot.apply(id=...)`

Restore the parts of a shot its include flags name, as one undo step; lights and nodes that no longer exist are skipped and listed.

- `id`: string, required. Shot id (shot.list lists them)

Note: changes the document (undoable).

### shot.list

`fs.shot.list(...)`

The document's shots in order: each one's id, name, include flags, a short summary of what it restores, whether the document matches it now, and the nodes it names that are gone (skipped when applied). id lists one shot; full adds the captured state.

- `full`: boolean, default `false`. Add each shot's captured state (camera, image style, environment, ground, render settings, lights, visibility, variants) under state
- `id`: string. Only this shot

Note: reads only.

### shot.render

`fs.shot.render(folder=..., ...)`

Queue one final render per shot (the given ids, or every shot), each of a copy of the document with that shot applied, at the time shown (anim.seek); the document itself is not changed. Takes render.queue_add's output, size, samples, passes, camera and device arguments; the file name's {shot} token is the shot's name (default name {project}_{shot}_{pass}). Answers the new jobs and the queue.

- `alpha`: boolean. Write an alpha channel with the beauty; on for a transparent background when absent (never in jpeg)
- `ao_distance`: number, from 0 to 1000. Reach of the ambient_occlusion pass in metres
- `camera`: integer or string. Camera index, camera name, active (the default: the document's camera as it is now) or all (one job per camera)
- `compression`: string. exr: none, zips, zip (default), piz; tiff: none, deflate (default); psd: raw, rle, zip (default)
- `denoise`: boolean. Denoise the beauty with the document's render.denoising (denoiser, quality_final, strength); the document's render.denoise when absent
- `depth`: 8 | 16, default `8`. Bits per channel of png, psd and integer tiff
- `device`: string. cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent. A GPU that cannot render the scene falls back to the CPU with a note.
- `float`: boolean. tiff only: 32-bit float scene-linear instead of display-referred integers
- `folder`: string, required. Absolute output folder; created when missing. The engine writes nowhere else.
- `format`: "exr" | "psd" | "png" | "jpeg" | "tiff", default `"png"`. exr: one multi-layer OpenEXR (scene-linear ACEScg); psd: one layered Photoshop file; png, jpeg, tiff: one file per pass
- `frame`: integer, default `1`, from 0 to inf. Value of the {frame} token (4 digits)
- `height`: integer, from 1 to 16384. Output height; the document's when absent
- `ids`: array of string. Shots to render, in this order; every shot in list order when absent
- `label`: string. Free text shown in the list; "Shot: <name>" when absent
- `measurements`: boolean, default `false`. Draw the document's visible measurements into the beauty (lines, end ticks and labels, as measure.render does; pinhole and orthographic cameras)
- `name`: string. File name template without extension; tokens {project} {shot} {camera} {pass} {date} {time} {frame} {job} {width} {height} {samples} {config} {variant}; default {project}_{shot}_{pass}
- `overwrite`: boolean. Replace existing files; otherwise _2, _3, ... is added
- `passes`: array of "diffuse_direct" | "diffuse_indirect" | "specular_direct" | "specular_indirect" | "transmission" | "emission" | "environment" | "catcher_shadow" | "catcher_reflection" | "depth" | "normal" | "position" | "albedo" | "roughness" | "uv" | "object_id" | "material_id" | "alpha" | "sample_count" | "shadow" | "ambient_occlusion" | "crypto_object" | "crypto_material" | "all" | "light" | "data" | "id" | "cryptomatte". Passes written beside the beauty (names or groups); the document's render.passes when absent
- `precision`: "half" | "float", default `"half"`. exr colour precision (depth, position, ids and Cryptomatte are always float)
- `quality`: integer, from 1 to 100. jpeg quality (default 90)
- `samples`: integer, from 1 to 1048576. Samples per pixel; the document's when absent
- `seed`: integer, from 0 to inf. Sampler seed; the document's when absent
- `transparent`: boolean. Transparent background; the document's background when absent
- `width`: integer, from 1 to 16384. Output width; the document's when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## variant

### variant.add_set

`fs.variant.add_set(name=..., ...)`

Add a material variant set (such as Colourway) covering parts; a group stands for its descendant parts.

- `id`: string or integer. Id of the new set; set1, set2, ... when absent
- `index`: integer, from 0 to inf. Position among the sets; last when absent
- `name`: string, required. Name, such as Colourway
- `parts`: array of integer or string. Covered nodes (ids as numbers or decimal strings); a group stands for its descendant parts

Note: changes the document (undoable).

### variant.set_set

`fs.variant.set_set(set=..., ...)`

Rename a variant set or change the parts it covers; give only the fields to change.

- `name`: string. New name
- `parts`: array of integer or string. New covered nodes; variant entries for parts no longer covered are dropped
- `set`: string or integer, required. Variant set id

Note: changes the document (undoable).

### variant.remove_set

`fs.variant.remove_set(set=...)`

Remove a variant set with its variants; the parts keep the materials they wear.

- `set`: string or integer, required. Variant set id

Note: changes the document (undoable).

### variant.capture

`fs.variant.capture(set=..., ...)`

Add a variant to a set from the materials its covered parts wear now, and make it the active one.

- `id`: string or integer. Id of the new variant; variant1, variant2, ... within the set when absent
- `index`: integer, from 0 to inf. Position in the set; last when absent
- `name`: string. Name; Variant <n> when absent
- `set`: string or integer, required. Variant set id

Note: changes the document (undoable).

### variant.add

`fs.variant.add(name=..., set=..., ...)`

Add a variant to a set: one material for every covered part, or a material per part or group.

- `id`: string or integer. Id of the new variant; variant1, variant2, ... within the set when absent
- `index`: integer, from 0 to inf. Position in the set; last when absent
- `materials`: integer or string or object or array of object. The variant's materials; absent for an empty variant: one material key every covered part wears, an object from part or group id to material key (a group stands for its descendant parts), or a list of {part, material}
- `name`: string, required. Name, such as Graphite
- `set`: string or integer, required. Variant set id

Note: changes the document (undoable).

### variant.set

`fs.variant.set(id=..., set=..., ...)`

Rename a variant or replace its materials; give only the fields to change.

- `id`: string or integer, required. Variant id
- `materials`: integer or string or object or array of object. New materials, replacing the old ones: one material key every covered part wears, an object from part or group id to material key (a group stands for its descendant parts), or a list of {part, material}
- `name`: string. New name
- `set`: string or integer, required. Variant set id

Note: changes the document (undoable).

### variant.remove

`fs.variant.remove(id=..., set=...)`

Remove a variant from its set; the parts keep the materials they wear.

- `id`: string or integer, required. Variant id
- `set`: string or integer, required. Variant set id

Note: changes the document (undoable).

### variant.move

`fs.variant.move(index=..., set=..., ...)`

Move a variant within its set, or the set among the sets when no variant id is given.

- `id`: string or integer. Variant to move within the set; without it the set moves among the sets
- `index`: integer, required, from 0 to inf. New position
- `set`: string or integer, required. Variant set id

Note: changes the document (undoable).

### variant.select

`fs.variant.select(set=..., variant=...)`

Choose a set's variant: its parts put on the variant's materials as one step; missing parts and materials are skipped (variant.diff lists them).

- `set`: string or integer, required. Variant set id
- `variant`: string or integer, required. Variant id

Note: changes the document (undoable).

### variant.apply_choice

`fs.variant.apply_choice(...)`

Apply a stored choice as one step: a variant per set (in the document's set order), then a model set; sets, variants and model sets that no longer exist are skipped.

- `model_set`: string or null. Model set id
- `variants`: object. Variant id by variant set id

Note: changes the document (undoable).

### variant.list

`fs.variant.list()`

Material variant sets: each set's covered parts with names, its variants (id, name, active, whether the parts wear it now, a swatch colour from the material most of its parts wear, and every part and material with any that would be skipped) and the active variant; the active model set; materials only variants use are listed in variant_materials.

- no arguments

Note: reads only.

### variant.diff

`fs.variant.diff(set=..., variant=...)`

What choosing a variant would change, without changing anything: the parts whose material would change (from and to), the parts already wearing theirs, and the entries variant.select would skip with the reason (missing_part, not_a_part, locked, missing_material).

- `set`: string or integer, required. Variant set id
- `variant`: string or integer, required. Variant id

Note: reads only.

## model_set

### model_set.add

`fs.model_set.add(name=..., ...)`

Add a model set (such as Open lid) listing the nodes it shows; without nodes, the product nodes visible now under the roots.

- `id`: string or integer. Id of the new model set; model1, model2, ... when absent
- `index`: integer, from 0 to inf. Position among the model sets; last when absent
- `name`: string, required. Name, such as Open lid
- `nodes`: array of integer or string. Nodes it shows; when absent, the visible part and group children of each visible root (a part root itself), leaving lights and cutaways out

Note: changes the document (undoable).

### model_set.set

`fs.model_set.set(id=..., ...)`

Rename a model set or replace the nodes it shows; give only the fields to change.

- `id`: string or integer, required. Model set id
- `name`: string. New name
- `nodes`: array of integer or string. New list of nodes it shows

Note: changes the document (undoable).

### model_set.remove

`fs.model_set.remove(id=...)`

Remove a model set; every node keeps its visibility.

- `id`: string or integer, required. Model set id

Note: changes the document (undoable).

### model_set.move

`fs.model_set.move(id=..., index=...)`

Move a model set among the model sets.

- `id`: string or integer, required. Model set id
- `index`: integer, required, from 0 to inf. New position

Note: changes the document (undoable).

### model_set.select

`fs.model_set.select(id=...)`

Choose a model set as one step: show its nodes and hide the nodes of the other model sets; nodes in no model set are left alone.

- `id`: string or integer, required. Model set id

Note: changes the document (undoable).

### model_set.list

`fs.model_set.list()`

Model sets in order: id, name, active, whether the scene shows exactly its nodes now, and its nodes with name, kind, visibility and any that no longer exist.

- no arguments

Note: reads only.

## measure

### measure.add_distance

`fs.measure.add_distance(a=..., b=..., ...)`

Add a distance between two points, each pinned to a part in the part's own space (it follows the part) or free in the world; points are given in world space as picked; the id is distance<n> when not given.

- `a`: object, required. First point: a point pinned to a node (it follows the node when it moves) or free in the world when node is absent (fields node, point, space)
- `axis`: "direct" | "x" | "y" | "z", default `"direct"`. direct (the straight line) or only the part along the world x, y (up) or z axis
- `b`: object, required. Second point: a point pinned to a node (it follows the node when it moves) or free in the world when node is absent (fields node, point, space)
- `id`: string. Id; the lowest free distance<n> when absent
- `index`: integer, from 0 to inf. Position in the list; last when absent
- `label`: object. Label options; give only the ones to change (fields hidden, precision, show_name)
- `name`: string. Name; Distance <n> when absent
- `visible`: boolean, default `true`. Shown in the viewport and in renders that draw measurements

Note: changes the document (undoable).

### measure.add_size

`fs.measure.add_size(nodes=..., ...)`

Add a size box: the width (x), height (y) and depth (z) of the bounds of nodes together, in world axes or the first node's own axes; the id is size<n> when not given.

- `frame`: "world" | "local", default `"world"`. world axes (width x, height y, depth z) or the first node's own axes
- `id`: string. Id; the lowest free size<n> when absent
- `index`: integer, from 0 to inf. Position in the list; last when absent
- `label`: object. Label options; give only the ones to change (fields hidden, precision, show_name)
- `name`: string. Name; Size <n> when absent
- `nodes`: array of integer or string, required. Nodes measured together; a group stands for its parts
- `visible`: boolean, default `true`. Shown in the viewport and in renders that draw measurements

Note: changes the document (undoable).

### measure.add_angle

`fs.measure.add_angle(a=..., b=..., vertex=..., ...)`

Add an angle at a vertex between the lines to two points, each pinned to a part or free; the id is angle<n> when not given.

- `a`: object, required. End of the first arm: a point pinned to a node (it follows the node when it moves) or free in the world when node is absent (fields node, point, space)
- `b`: object, required. End of the second arm: a point pinned to a node (it follows the node when it moves) or free in the world when node is absent (fields node, point, space)
- `id`: string. Id; the lowest free angle<n> when absent
- `index`: integer, from 0 to inf. Position in the list; last when absent
- `label`: object. Label options; give only the ones to change (fields hidden, precision, show_name)
- `name`: string. Name; Angle <n> when absent
- `vertex`: object, required. Corner of the angle: a point pinned to a node (it follows the node when it moves) or free in the world when node is absent (fields node, point, space)
- `visible`: boolean, default `true`. Shown in the viewport and in renders that draw measurements

Note: changes the document (undoable).

### measure.set

`fs.measure.set(...)`

Change a measurement (name, visibility, label options, points, axis, nodes or frame; give only what changes), or without id the document's label precision.

- `a`: object. New first point (distance, angle): a point pinned to a node (it follows the node when it moves) or free in the world when node is absent (fields node, point, space)
- `axis`: "direct" | "x" | "y" | "z", default `"direct"`. direct (the straight line) or only the part along the world x, y (up) or z axis
- `b`: object. New second point (distance, angle): a point pinned to a node (it follows the node when it moves) or free in the world when node is absent (fields node, point, space)
- `frame`: "world" | "local", default `"world"`. world axes (width x, height y, depth z) or the first node's own axes
- `id`: string. Measurement to change; absent to change the document's precision
- `label`: object. Label options; give only the ones to change (fields hidden, precision, show_name)
- `name`: string. New name
- `nodes`: array of integer or string. Nodes measured together; a group stands for its parts
- `precision`: integer, from 0 to 6. Without id: digits after the decimal point of every label that does not set its own (default 1)
- `vertex`: object. New corner (angle): a point pinned to a node (it follows the node when it moves) or free in the world when node is absent (fields node, point, space)
- `visible`: boolean. Show or hide

Note: changes the document (undoable).

### measure.remove

`fs.measure.remove(id=...)`

Remove a measurement.

- `id`: string, required. Measurement id (measure.list lists them)

Note: changes the document (undoable).

### measure.clear

`fs.measure.clear(...)`

Remove every measurement as one undo step.

- `keep_precision`: boolean, default `true`. Keep the document's precision; false resets it to 1

Note: changes the document (undoable).

### measure.list

`fs.measure.list(...)`

Every measurement in order with its current world points (a distance's two ends; an angle's vertex and arm ends; a size box's eight corners), its value in metres or degrees and as text in the document's display unit, its definition, and the nodes it names that are gone (missing; the value is null then). id lists one.

- `id`: string. Only this measurement
- `visible_only`: boolean, default `false`. Leave out hidden measurements

Note: reads only.

### measure.pick

`fs.measure.pick(height=..., width=..., x=..., y=..., ...)`

The surface point, normal and part under a viewport pixel through the active camera (as view.pick), with the point in the part's own space; snap vertex moves it to the part's nearest vertex within radius pixels. Pass the point and node to measure.add_distance or measure.add_angle.

- `height`: number, required, from 1 to inf. Viewport height in pixels
- `radius`: number, default `12.0`, from 1 to 200. Snap radius in viewport pixels
- `snap`: "none" | "vertex", default `"none"`. vertex moves the point to the picked part's nearest vertex within radius pixels
- `width`: number, required, from 1 to inf. Viewport width in pixels
- `x`: number, required. Viewport x in pixels from the left edge
- `y`: number, required. Viewport y in pixels from the top edge

Note: reads only.

### measure.render

`fs.measure.render(folder=..., ...)`

Queue final renders of the document with its visible measurements drawn into the beauty (lines, end ticks and labels in a plain built-in style); render.queue_add (and shot, configurator and frame renders) draw them with measurements true. Takes render.queue_add's output, size, samples, passes, camera and device arguments.

- `alpha`: boolean. Write an alpha channel with the beauty; on for a transparent background when absent (never in jpeg)
- `ao_distance`: number, from 0 to 1000. Reach of the ambient_occlusion pass in metres
- `camera`: integer or string. Camera index, camera name, active (the default: the document's camera as it is now) or all (one job per camera)
- `compression`: string. exr: none, zips, zip (default), piz; tiff: none, deflate (default); psd: raw, rle, zip (default)
- `denoise`: boolean. Denoise the beauty with the document's render.denoising (denoiser, quality_final, strength); the document's render.denoise when absent
- `depth`: 8 | 16, default `8`. Bits per channel of png, psd and integer tiff
- `device`: string. cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent. A GPU that cannot render the scene falls back to the CPU with a note.
- `float`: boolean. tiff only: 32-bit float scene-linear instead of display-referred integers
- `folder`: string, required. Absolute output folder; created when missing. The engine writes nowhere else.
- `format`: "exr" | "psd" | "png" | "jpeg" | "tiff", default `"png"`. exr: one multi-layer OpenEXR (scene-linear ACEScg); psd: one layered Photoshop file; png, jpeg, tiff: one file per pass
- `frame`: integer, default `1`, from 0 to inf. Value of the {frame} token (4 digits)
- `height`: integer, from 1 to 16384. Output height; the document's when absent
- `label`: string. Free text shown in the list; "Measured" when absent
- `measurements`: boolean, default `false`. Draw the document's visible measurements into the beauty (lines, end ticks and labels, as measure.render does; pinhole and orthographic cameras)
- `name`: string. File name template without extension; tokens {project} {camera} {pass} {date} {time} {frame} {job} {width} {height} {samples}; default {project}_{camera}_{pass}
- `overwrite`: boolean. Replace existing files; otherwise _2, _3, ... is added
- `passes`: array of "diffuse_direct" | "diffuse_indirect" | "specular_direct" | "specular_indirect" | "transmission" | "emission" | "environment" | "catcher_shadow" | "catcher_reflection" | "depth" | "normal" | "position" | "albedo" | "roughness" | "uv" | "object_id" | "material_id" | "alpha" | "sample_count" | "shadow" | "ambient_occlusion" | "crypto_object" | "crypto_material" | "all" | "light" | "data" | "id" | "cryptomatte". Passes written beside the beauty (names or groups); the document's render.passes when absent
- `precision`: "half" | "float", default `"half"`. exr colour precision (depth, position, ids and Cryptomatte are always float)
- `quality`: integer, from 1 to 100. jpeg quality (default 90)
- `samples`: integer, from 1 to 1048576. Samples per pixel; the document's when absent
- `seed`: integer, from 0 to inf. Sampler seed; the document's when absent
- `transparent`: boolean. Transparent background; the document's background when absent
- `width`: integer, from 1 to 16384. Output width; the document's when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## app

### app.version

`fs.app.version()`

Engine, format and catalogue versions.

- no arguments

Note: reads only.

### app.catalogue

`fs.app.catalogue()`

This catalogue, as JSON.

- no arguments

Note: reads only.

## selection

### selection.set

`fs.selection.set(ids=..., ...)`

Select nodes (replace, add, toggle or remove); ids as numbers or decimal strings.

- `ids`: array of string or integer, required. Node ids (decimal strings or numbers)
- `level`: "part" | "group" | "material". Selection level
- `mode`: "replace" | "add" | "toggle" | "remove", default `"replace"`

### selection.clear

`fs.selection.clear()`

Clear the selection.

- no arguments

## history

### history.undo

`fs.history.undo()`

Undo the last step.

- no arguments

Note: changes the document (undoable).

### history.redo

`fs.history.redo()`

Redo the next step.

- no arguments

Note: changes the document (undoable).

### history.begin_group

`fs.history.begin_group(...)`

Start a group: everything until history.end_group undoes as one step.

- `label`: string. Label shown in the history

### history.end_group

`fs.history.end_group()`

Close the innermost group.

- no arguments

### history.abandon_group

`fs.history.abandon_group()`

Revert everything since the innermost group began and close it.

- no arguments

Note: changes the document (undoable).

### history.barrier

`fs.history.barrier()`

End merging of continuous edits (call when a drag ends).

- no arguments

## file

### file.new

`fs.file.new(...)`

Start a new document, empty or from a template (empty-studio, product-white, studio-light, studio-dark, spheres, turntable, daylight, sample).

- `path`: string. Where the project will be saved (not written now)
- `template`: string. empty-studio, product-white, studio-light, studio-dark, dark-studio, spheres, turntable, daylight or sample
- `title`: string. Document name

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### file.open

`fs.file.open(path=..., ...)`

Open a .fshot project, or a model file as a new document with the file.import options (camera framed).

- `cad_quality`: "draft" | "medium" | "high" | "ultra" or object. Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean, default `false`. Move the model's footprint centre to the origin
- `clip`: string. glTF and GLB: pose the model as one of its clips has it, by the clip's name or its number from 0; left out, the model stands as the file has it, with its skeleton and face shapes
- `clip_time`: number, default `0`, from 0 to inf. Seconds into the clip
- `merge`: boolean, default `false`. Put everything the file holds under one group
- `name`: string. Name for the imported group (the original file name)
- `native`: boolean, default `true`. Restore the FormShot materials a FormShot export wrote into the file (GLB extras, USD custom data); false reads the file's own materials only
- `options`: object. Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here) (fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group)
- `path`: string, required. A .fshot project, or a model file (glb, gltf, obj, stl, ply, 3mf, fbx, usd, usda, usdc, usdz, 3dm, ifc, step, stp, iges, igs) opened as a new document; the other options apply to a model only
- `stand_on_floor`: boolean, default `true`. Lift the model so its lowest point rests at height 0
- `template`: string. Material template id (template.list) applied to the imported parts when the import finishes, in the same undo step
- `units`: "auto" | "mm" | "cm" | "m" | "in" | "ft". Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: "auto" | "y" | "z". Axis that points up in the file; auto takes what the file declares, else y

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### file.save

`fs.file.save(...)`

Save the document as .fshot to path, or to its own path.

- `path`: string. Target .fshot; the document's own path when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### file.import

`fs.file.import_(path=..., ...)`

Import a model (glb, gltf, obj, stl, ply, 3mf, fbx, step, iges) with clean-up as one undoable step; units, up_axis, stand_on_floor, center, merge and cad_quality are optional, and every node made carries source.path and source.node metadata.

- `cad_quality`: "draft" | "medium" | "high" | "ultra" or object. Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean, default `false`. Move the model's footprint centre to the origin
- `clip`: string. glTF and GLB: pose the model as one of its clips has it, by the clip's name or its number from 0; left out, the model stands as the file has it, with its skeleton and face shapes
- `clip_time`: number, default `0`, from 0 to inf. Seconds into the clip
- `frame`: boolean. Frame the camera on the result (default: only when the document had no parts)
- `merge`: boolean, default `false`. Put everything the file holds under one group
- `name`: string. Name for the imported group (the original file name)
- `native`: boolean, default `true`. Restore the FormShot materials a FormShot export wrote into the file (GLB extras, USD custom data); false reads the file's own materials only
- `options`: object. Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here) (fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group)
- `path`: string, required. Model file: glb, gltf, obj, stl, ply, 3mf, fbx, usd, usda, usdc, usdz, 3dm, ifc, or step, stp, iges, igs through the CAD worker
- `stand_on_floor`: boolean, default `true`. Lift the model so its lowest point rests at height 0
- `template`: string. Material template id (template.list) applied to the imported parts when the import finishes, in the same undo step
- `units`: "auto" | "mm" | "cm" | "m" | "in" | "ft". Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: "auto" | "y" | "z". Axis that points up in the file; auto takes what the file declares, else y

Note: changes the document (undoable).

### file.close

`fs.file.close()`

Close the document, leaving an empty one, and stop rendering.

- no arguments

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### file.export_image

`fs.file.export_image(path=..., ...)`

Write the latest progressive frame to png, hdr or exr.

- `denoise`: boolean. Denoise first
- `format`: "png" | "hdr" | "exr". File format; from the extension when absent
- `path`: string, required. Target file

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### file.export_model

`fs.file.export_model(path=...)`

Write the visible document as a binary glTF (.glb).

- `path`: string, required. Target .glb

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### file.snapshot

`fs.file.snapshot()`

The whole current document as .fshot bytes in fshot_b64 (embedded textures included, no preview picture); the path, history and dirty flag are untouched. The window's engine loads it to mirror the service exactly.

- no arguments

Note: reads only.

### file.recover_list

`fs.file.recover_list()`

Sessions that ended without closing (a crash) and can be recovered from their journal: {sessions: [{session, project, app_version, started_ms, modified_ms, commands}], journal}.

- no arguments

Note: reads only.

### file.recover

`fs.file.recover(session=...)`

Rebuild a crashed session's document and undo history from its journal (or its newest snapshot), make it the current document, and delete the crashed session's folder.

- `session`: string, required. Session id from file.recover_list

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### file.reimport

`fs.file.reimport(...)`

Read the source files of the given imported nodes again (every imported node when none): parts match by source.node, then by unique name, then by identical shape; matched parts keep their materials and transforms and take the new shape, new parts are added, parts gone from the file are hidden (marked source.missing), all as one undo step. Answers {matched, added, hidden, updated, files: [{path, matched, added, hidden, updated, warnings, report (the clean-up report of the re-read), error?}]}.

- `nodes`: array of string or integer. Imported nodes (or groups holding them) whose files to read again; every imported node when absent

Note: changes the document (undoable).

## view

### view.bounds

`fs.view.bounds(...)`

World-space bounds {min, max, center, radius} of the visible parts under the given nodes, or of every visible part.

- `nodes`: array of string or integer. Node ids (decimal strings or numbers)

Note: reads only.

### view.pick

`fs.view.pick(height=..., width=..., x=..., y=...)`

The visible part under a viewport pixel through the active camera: {node, distance, point, normal, locked}; node is null on a miss. Locked parts are picked and report locked true.

- `height`: number, required, from 1 to inf. Viewport height in pixels
- `width`: number, required, from 1 to inf. Viewport width in pixels
- `x`: number, required. Viewport x in pixels from the left edge
- `y`: number, required. Viewport y in pixels from the top edge

Note: reads only.

### view.frame

`fs.view.frame(...)`

Move the active camera, keeping its view direction, so the given nodes (or every visible part) fill the given fraction of the view; one undo step that never merges with camera drags. Returns the camera.

- `fill`: number, default `0.8`, from 0.05 to 1. Fraction of the shorter side of the view the framed parts take
- `height`: number, from 1 to inf. Viewport height in pixels (aspect only)
- `nodes`: array of string or integer. Node ids (decimal strings or numbers)
- `width`: number, from 1 to inf. Viewport width in pixels (aspect only); the document's when absent

Note: changes the document (undoable).

## import

### import.probe

`fs.import_.probe(path=..., ...)`

Read a model file without changing the document: {format, units_declared, units_guess, unit_guessed, up_axis, bounds: {min, max, size} in file units and size_m (the size in metres at units_guess), triangles, meshes, nodes, materials, textures, images_in_file (images stored inside the model), texture_slots, warnings}.

- `path`: string, required. Model file to read
- `worker`: boolean, default `true`. STEP and IGES: also open the file with the CAD worker (bodies, groups, colours, size; a few seconds); false answers from the file's header alone

Note: reads only.

### import.start

`fs.import_.start(path=..., ...)`

Start importing a model in the background with the file.import options and return {job}; the read and clean-up run on a worker, and the document changes (one undo step) on the first engine call after the worker finishes. Follow it with import.status.

- `cad_quality`: "draft" | "medium" | "high" | "ultra" or object. Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean, default `false`. Move the model's footprint centre to the origin
- `clip`: string. glTF and GLB: pose the model as one of its clips has it, by the clip's name or its number from 0; left out, the model stands as the file has it, with its skeleton and face shapes
- `clip_time`: number, default `0`, from 0 to inf. Seconds into the clip
- `frame`: boolean. Frame the camera on the result (default: only when the document had no parts)
- `merge`: boolean, default `false`. Put everything the file holds under one group
- `name`: string. Name for the imported group (the original file name)
- `native`: boolean, default `true`. Restore the FormShot materials a FormShot export wrote into the file (GLB extras, USD custom data); false reads the file's own materials only
- `options`: object. Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here) (fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group)
- `path`: string, required. Model file: glb, gltf, obj, stl, ply, 3mf, fbx, usd, usda, usdc, usdz, 3dm, ifc, or step, stp, iges, igs through the CAD worker
- `stand_on_floor`: boolean, default `true`. Lift the model so its lowest point rests at height 0
- `template`: string. Material template id (template.list) applied to the imported parts when the import finishes, in the same undo step
- `units`: "auto" | "mm" | "cm" | "m" | "in" | "ft". Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: "auto" | "y" | "z". Axis that points up in the file; auto takes what the file declares, else y

Note: changes the document (undoable).

### import.status

`fs.import_.status(...)`

An import job's progress: {job, state (running, done, failed, cancelled, or stale when the document was replaced while it ran and nothing was applied), stage (reading, validating, welding, normals, instancing, placing, converting, then waiting while a history group is open, done), fraction (0 to 1 over the whole import), path, seconds, result (the file.import reply) when done, error {message, code} when failed}; without job, {jobs: [...]} for every job of this session.

- `job`: integer or string. Job id from import.start

Note: reads only.

### import.cancel

`fs.import_.cancel(job=...)`

Cancel a running import job; the document stays exactly as it was. Answers the job's status with cancelled true when it was still running.

- `job`: integer or string, required. Job id from import.start

## cad

### cad.status

`fs.cad.status(...)`

Whether the CAD worker that opens STEP and IGES files is installed, where, and which release; probe starts it once to check.

- `probe`: boolean. Start the worker and ask its version (takes a few seconds)

Note: reads only.

### cad.parts

`fs.cad.parts(...)`

Parts imported from STEP or IGES files, with their kept source, original path, quality, unit and up axis; nodes limits the answer to the parts under those nodes.

- `nodes`: array of string or integer. Parts or groups to look under; every part when absent

Note: reads only.

## handoff

### handoff.inspect

`fs.handoff.inspect(path=..., ...)`

Tell what a file or folder another Form app wrote is (a GoF folder from FormSculpt or FormFabric, a FormSurface export folder of maps, a FormCAD, FormSculpt or FormFabric model) and what it holds, without changing the document.

- `item`: string or integer. For a GoF folder: the entry's file name, id or name; the newest entry meant for FormShot (target any or formshot) when omitted.
- `path`: string, required. Absolute path of the file or folder: a GoF folder (holding gof.json), a FormSurface export folder or one of its files, or a model file.
- `read`: boolean, default `true`. Read the model too, to count meshes, triangles, materials and textures.

Note: reads only.

### handoff.open

`fs.handoff.open(path=..., ...)`

Open what another Form app handed over, as a new document or added to the current one as one undo step; every node that arrives records source.app, source.path and source.node in its metadata, and FormSurface's maps arrive as texture references by role and colour space. A GoF entry's MaterialX sidecar (named by the entry's materialx field, or the model file's name with .mtlx) replaces the model's materials of the same name with its OpenPBR or Standard Surface materials and maps, in the same undo step.

- `as_`: "new" | "add", default `"add"`. new replaces the document with a new one holding the hand-off; add puts it into the current document as one undo step.
- `frame`: boolean. Frame the camera on the scene afterwards; by default when the document had no parts before, or for a new document.
- `item`: string or integer. For a GoF folder: the entry's file name, id or name; the newest entry meant for FormShot (target any or formshot) when omitted.
- `path`: string, required. Absolute path of the file or folder: a GoF folder (holding gof.json), a FormSurface export folder or one of its files, or a model file.

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## library

### library.list

`fs.library.list(...)`

List material library presets by shelf (all, favorites, recent, user), category and search words, ranked when searching, with category counts and library warnings.

- `category`: string. Category name (Metal) or folder (metal), any case
- `limit`: integer, from 1 to inf. At most this many presets
- `offset`: integer, default `0`, from 0 to inf. Skip this many presets first
- `query`: string. Words matched against name, tags, category and type, case- and accent-insensitive; results ranked
- `shelf`: "all" | "favorites" | "recent" | "user", default `"all"`. all, favorites, recent (most recent first) or user (the user's own presets)

Note: reads only.

### library.get

`fs.library.get(id=...)`

One library preset: its file, its source and the material applying it would make.

- `id`: string, required. Preset id (metal/gold-polished, user/my-red)

Note: reads only.

### library.favorite

`fs.library.favorite(id=..., ...)`

Mark or unmark a library preset as a favourite (kept in the user's library state).

- `id`: string, required. Preset id
- `on`: boolean, default `true`. true marks it a favourite, false unmarks it

### library.recent

`fs.library.recent()`

The library presets applied most recently, newest first.

- no arguments

Note: reads only.

### library.apply

`fs.library.apply(id=..., nodes=..., ...)`

Apply a library preset to parts as one undo step: builds its material (or reuses an identical one) and assigns it to the parts the scope reaches (part, group or same_material).

- `id`: string, required. Preset id
- `nodes`: array of integer or string, required. Node ids the preset is dropped on (parts or groups)
- `scope`: "part" | "group" | "same_material", default `"part"`. part: the parts in the given nodes; group: every part of their parent group; same_material: every part wearing the same material as a given part

Note: changes the document (undoable).

### library.save

`fs.library.save(category=..., material=..., ...)`

Save a document material as one of the user's own library presets (user/<slug>).

- `category`: "Metal" | "Plastic" | "Glass" | "Paint" | "Rubber" | "Fabric" | "Wood" | "Stone" | "Ceramic" | "Liquid" | "Gem" | "Emissive" | "Skin" | "Eye", required. Library category
- `material`: integer, required, from 1 to inf. Material key of the document material to save
- `name`: string. Preset name (the material's name when absent)

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### library.remove

`fs.library.remove(id=...)`

Delete one of the user's own library presets; built-in presets cannot be removed.

- `id`: string, required. Id of one of the user's own presets (user/...)

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### library.thumbnail

`fs.library.thumbnail(id=..., ...)`

A preset's thumbnail (the material ball under the studio, CPU path traced, cached as PNG by preset hash and size); a missing one is queued on a background worker.

- `id`: string, required. Preset id
- `inline`: boolean, default `false`. Add the PNG as base64 when it is ready
- `retry`: boolean, default `false`. Queue again a thumbnail whose render failed
- `size`: integer, default `128`, from 64 to 512. Width and height in pixels
- `timeout`: integer, default `120`, from 1 to 600. Seconds to wait at most
- `wait`: boolean, default `false`. Wait for a missing thumbnail to be rendered (otherwise it is queued and the reply says queued)

Note: reads only.

### library.thumbnails

`fs.library.thumbnails(ids=..., ...)`

Queue the thumbnails of several presets on the background worker, in the order given, and report each one's state.

- `ids`: array of string, required. Preset ids, most wanted first
- `size`: integer, default `128`, from 64 to 512. Width and height in pixels

Note: reads only.

## denoise

### denoise.status

`fs.denoise.status()`

Which denoiser denoised developments use (own or Open Image Denoise) at which quality and strength, and what the last denoise did: the denoiser asked for, the one that ran, its time, and why the own denoiser ran when Open Image Denoise was asked for.

- no arguments

Note: reads only.

### denoise.oidn_status

`fs.denoise.oidn_status(...)`

Whether Intel Open Image Denoise is installed, where and which release; probe loads it once and reports its version and devices. The library is fetched by the service or ./formshot oidn, never by the engine.

- `probe`: boolean. Load the library and make its device to report the version and devices

Note: reads only.

### denoise.oidn_device

`fs.denoise.oidn_device(device=...)`

Choose the device Open Image Denoise runs on for this engine session: cpu (the default) or gpu, which is used only when the library reports a GPU and it passes a small test, else the CPU with a note. Answers denoise.oidn_status.

- `device`: "cpu" | "gpu", required. cpu or gpu

### denoise.oidn_release

`fs.denoise.oidn_release()`

Free Open Image Denoise's device and the filters it keeps per picture size (their memory stays held for the session otherwise); the next denoise makes them again. Answers denoise.oidn_status.

- no arguments

## lightgroup

### lightgroup.list

`fs.lightgroup.list()`

The document's light groups: each visible light belongs to the group its light.group metadata names (set it with scene.set_metadata), or to a group of its own by its name; the environment and emissive surfaces are groups of their own when they give light.

- no arguments

Note: reads only.

### lightgroup.render

`fs.lightgroup.render(folder=..., ...)`

Queue one final render per light group into folder, each of a copy of the document with every other group off and a neutral image style, at the time shown (anim.seek), as float OpenEXR files lightgroup_<group>.exr, and write lightgroups.json there. Takes render.queue_add's size, samples, seed, denoise, transparent, camera and device arguments. The document itself is not changed; lightgroup.compose then mixes the pictures without rendering.

- `ao_distance`: number, from 0 to 1000. Reach of the ambient_occlusion pass in metres
- `camera`: integer or string. Camera index or name; the active camera when absent (all is refused: one picture per group)
- `denoise`: boolean. Denoise the beauty with the document's render.denoising (denoiser, quality_final, strength); the document's render.denoise when absent
- `device`: string. cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent. A GPU that cannot render the scene falls back to the CPU with a note.
- `folder`: string, required. Absolute output folder; created when missing. The engine writes nowhere else.
- `groups`: array of string. Only these groups; every group when absent
- `height`: integer, from 1 to 16384. Output height; the document's when absent
- `label`: string. Free text shown in the list
- `samples`: integer, from 1 to 1048576. Samples per pixel; the document's when absent
- `seed`: integer, from 0 to inf. Sampler seed; the document's when absent
- `transparent`: boolean. Transparent background; the document's background when absent
- `width`: integer, from 1 to 16384. Output width; the document's when absent

### lightgroup.compose

`fs.lightgroup.compose(folder=..., ...)`

Add the pictures lightgroup.render left in folder, each group with its own on switch, exposure in stops and tint, and develop the sum with the document's image style (exposure, grade, effects, display transform). Answers a preview as png_base64 and writes the full picture to path when given. Nothing is rendered.

- `folder`: string, required. Folder lightgroup.render wrote (holds lightgroups.json)
- `mix`: object. Per group name; a group left out is on, unchanged
- `path`: string. Absolute .png path to write the full-size picture to
- `preview`: integer, default `960`, from 64 to 4096. Longest side of the preview answered as png_base64
- `transparent`: boolean, default `false`. Keep the pictures' alpha

## template

### template.list

`fs.template.list()`

The material templates: FormShot's own from the library's templates folder, then the user's own (user/...), each with its name, description, rule count, file, valid plus error, and the library presets it names that are missing.

- no arguments

Note: reads only.

### template.get

`fs.template.get(id=...)`

One material template with its rules in order (field, key, pattern, and the preset or stored material each applies, with the preset's name).

- `id`: string, required. Template id (cad-materials, user/my-rules)

Note: reads only.

### template.save

`fs.template.save(name=..., rules=..., ...)`

Save a material template as one of the user's own (user/<slug>), or replace one given id; every pattern is checked and every preset id must be in the library.

- `description`: string. What the template is for
- `id`: string. Replace this user template (user/...) instead of saving a new one
- `name`: string, required. Template name
- `rules`: array of object, required. Rules in order; the first rule matching a part decides its material

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### template.remove

`fs.template.remove(id=...)`

Delete one of the user's own material templates; FormShot's own cannot be removed.

- `id`: string, required. Id of one of the user's own templates (user/...)

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### template.preview

`fs.template.preview(id=..., ...)`

Which material a template would put on each part without changing anything: per part its source material name, current material, the first rule matching it and the target, with counts of matched, unmatched and changing parts and the parts per rule.

- `id`: string, required. Template id
- `parts`: array of integer or string. Parts or groups whose parts to look at (every part when absent)

Note: reads only.

### template.apply

`fs.template.apply(id=..., ...)`

Apply a material template as one undo step: each part takes the material of the first rule matching it (a library preset built as library.apply builds it, or the template's stored material; an identical document material is reused), parts no rule matches keep theirs, and each changed part keeps its original material name in source.material.

- `id`: string, required. Template id
- `parts`: array of integer or string. Parts or groups whose parts the template dresses (every part when absent)

Note: changes the document (undoable).

### template.capture

`fs.template.capture(name=..., ...)`

A material template from the current document: one rule per distinct source material name on parts, applying the material those parts wear now, stored in the template (textures left out); answered with notes, and saved as a user template when save is true.

- `description`: string. What the template is for
- `name`: string, required. Name of the captured template
- `save`: boolean, default `false`. Also save it as one of the user's templates (otherwise only answered, ready for template.save)

## video

### video.ffmpeg

`fs.video.ffmpeg()`

The ffmpeg program movies are encoded with: whether one is found and where (FORMSHOT_FFMPEG, the Form family's shared install folder, or the PATH), its version, which of FormShot's encoders it lists, the encoder each movie format would use, and the licence of the build. The engine never downloads ffmpeg; the service fetches the family's LGPL build on request.

- no arguments

Note: reads only.

### video.encode

`fs.video.encode(frames=..., out=..., ...)`

Queue a movie (mp4, webm, mov or gif) encoded by ffmpeg from frames already on disk (a folder and a file name pattern). The job runs in the render queue: render.queue_list shows its progress, the encoder used, the movie's path and any ffmpeg error; a cancelled job leaves no movie.

- `alpha`: boolean. Keep the frames' alpha (mov writes ProRes 4444; other formats have none)
- `format`: "mp4" | "webm" | "mov" | "gif". mp4: H.264 (a hardware encoder, else libx264 when this ffmpeg has it, else MPEG-4 Part 2); webm: VP9; mov: ProRes 422 (4444 with alpha); gif: palette GIF
- `fps`: number, default `24`, from 0 to 240. Frames per second
- `frames`: object, required (fields folder, pattern)
- `label`: string. Free text shown in the queue list
- `out`: string, required. Absolute path of the movie; its extension picks the format when format is absent
- `overwrite`: boolean. Replace an existing movie; otherwise _2, _3, ... is added
- `quality`: integer, default `80`, from 1 to 100. 1 (smallest file) to 100 (best picture); maps to each encoder's own scale

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## transport

### transport.features

`fs.transport.features()`

Per light transport feature (spectral, nested_media, volume, subsurface, caustics, cutaways, rounded_edges, fibres, motion_blur): whether the CPU engine renders it, whether the GPU path renders or refuses it (with the refusal code), and whether the open document uses it. A refused scene renders on the CPU. Turn spectral rendering on with render.set_settings values {transport: {spectral: {enabled: true}}}.

- no arguments

Note: reads only.

## graph

### graph.preview

`fs.graph.preview(key=..., ...)`

A material's live preview for the node editor: a ball wearing the material under the studio or the document's environment, CPU path traced and denoised on a background worker (never the live render). Answers the state, and the PNG as base64 when ready; the newest request replaces a queued one.

- `environment`: "studio" | "document", default `"studio"`. Light the ball with the neutral built-in studio or with the document's environment
- `key`: integer, required, from 1 to inf. Material
- `samples`: integer, default `32`, from 1 to 256. Samples per pixel (then the denoiser)
- `size`: integer, default `256`, from 64 to 512. Width and height in pixels
- `wait_ms`: integer, default `0`, from 0 to 30000. Wait this long for the picture before answering (0 answers at once with the state)

Note: reads only.

### graph.setups

`fs.graph.setups()`

Node setups for the graph editor's browser: FormShot's built-in multi-node setups and the user's saved ones, each a graph fragment (nodes, links, optional outputs).

- no arguments

Note: reads only.

### graph.setup_save

`fs.graph.setup_save(graph=..., name=...)`

Save a graph fragment (for example the editor's selection) as one of the user's node setups; answers its id.

- `graph`: object, required. The setup as a material graph fragment: nodes by id (kind, settings, inputs, position), links between them, and optionally outputs to material inputs
- `name`: string, required. Name shown in the browser

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### graph.setup_remove

`fs.graph.setup_remove(id=...)`

Delete one of the user's node setups.

- `id`: string, required. A user setup id (user/<n>); built-in setups cannot be removed

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## uv

### uv.layout

`fs.uv.layout(...)`

One UV set of a mesh (by mesh key or part node) as the UV editor draws it: uvs, indices, the chart of every triangle (charts are islands joined where UVs agree; uv.transform and uv.relax take these ids), the kind of every triangle corner's edge (0 inside a chart, 1 seam, 2 open border), each vertex's welded vertex (geo; seam pairs use these), the seams as vertex pairs, per-triangle stretch (1 is none), stats (area-weighted mean and worst stretch, flipped and degenerate triangles, overlap and outside fractions, UV units per metre and millimetres per UV unit), the set count and the parts that share the mesh.

- `binary`: boolean, default `false`. Give the arrays as base64 little-endian bytes (uvs_b64 f32, indices_b64 and charts_b64 and geo_b64 u32, edges_b64 u8, stretch_b64 f32)
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `overlap`: boolean, default `true`. Estimate how much charts overlap (a 256 pixel coverage test)
- `picture`: boolean, default `false`. With node, add the part material's base colour image as picture {mime, data_b64, set, flip_y} (PNG or JPEG files up to 24 MB; null otherwise)
- `set`: integer, default `0`, from 0 to 3. UV set index

Note: reads only.

### uv.unwrap

`fs.uv.unwrap(...)`

Unwrap one UV set: cut at the given seams, where faces meet at more than angle degrees and (existing) where the layout is cut now, never at joins; cut closed or holed charts until each is a disc; flatten each chart by least squares conformal maps; pack them into the unit square. Vertices split where a seam needs it; tangents follow set 0. One undo step for every part showing the mesh.

- `angle`: number, default `66.0`, from 0 to 180. Cut where faces meet at more than this many degrees; 0 for no angle cuts
- `existing`: boolean, default `true`. Keep the cuts the set's current layout has
- `fit`: boolean, default `true`. Turn each chart to its smallest bounding rectangle first
- `joins`: array of array of integer. Edges never to cut (wins over angle and existing, not over seams)
- `margin`: number, default `4.0`, from 0 to 256. Gap between charts and to the border, in pixels of a size texture
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `relax`: integer, default `0`, from 0 to 100. Relax rounds after the conformal map
- `rotate`: boolean, default `true`. Allow quarter turns
- `seams`: array of array of integer. Edges to cut, as vertex index pairs (any copy of a vertex names the same edge)
- `set`: integer, default `0`, from 0 to 3. UV set index
- `size`: integer, default `1024`, from 16 to 16384. Texture size the margin is measured in
- `uniform`: boolean, default `true`. Scale charts by their 3D area so texel density is even

Note: changes the document (undoable).

### uv.relax

`fs.uv.relax(...)`

Relax charts of one UV set towards the least stretch (as-rigid-as-possible rounds), keeping each chart's UV area and centre; every chart or the given chart ids. One undo step.

- `charts`: array of integer. Chart ids from uv.layout; every chart when absent
- `iterations`: integer, default `10`, from 1 to 200. Relax rounds
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `set`: integer, default `0`, from 0 to 3. UV set index

Note: changes the document (undoable).

### uv.pack

`fs.uv.pack(...)`

Pack the charts of one UV set into the unit square deterministically: scaled by 3D area for even texel density, turned to their smallest rectangle and by quarter turns, with a margin in pixels of a size texture; charts lying exactly on each other (symmetry copies) stay stacked. One undo step.

- `fit`: boolean, default `true`. Turn each chart to its smallest bounding rectangle first
- `margin`: number, default `4.0`, from 0 to 256. Gap between charts and to the border, in pixels of a size texture
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `rotate`: boolean, default `true`. Allow quarter turns
- `set`: integer, default `0`, from 0 to 3. UV set index
- `size`: integer, default `1024`, from 16 to 16384. Texture size the margin is measured in
- `uniform`: boolean, default `true`. Scale charts by their 3D area so texel density is even

Note: changes the document (undoable).

### uv.symmetrize

`fs.uv.symmetrize(...)`

Mirror one side's layout onto the other across the plane axis = offset (mesh space): every triangle on the receiving side whose mirror image exists takes that image's UVs, so both halves share one region of the texture. One undo step; answers matched and unmatched triangle counts.

- `axis`: "x" | "y" | "z", default `"x"`. Normal of the mirror plane, in the mesh's own axes
- `from_`: "positive" | "negative", default `"positive"`. The side whose layout both sides share
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `offset`: number, default `0`. Plane position along the axis in metres of the mesh
- `set`: integer, default `0`, from 0 to 3. UV set index
- `tolerance`: number, from 0 to inf. Largest distance between a vertex and its mirror image in metres; a millionth of the mesh's size when absent

Note: changes the document (undoable).

### uv.transform

`fs.uv.transform(charts=..., ...)`

Move, turn and scale chosen charts (ids from uv.layout) of one UV set about a pivot (their bounds' centre by default). With merge true, edits of the same mesh merge into one undo step until history.barrier, as a drag does.

- `charts`: array of integer, required. Chart ids from uv.layout
- `merge`: boolean, default `false`. Merge with the previous merging UV edit of this mesh into one undo step until history.barrier (drags)
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `pivot`: array of number. Pivot in UV units; the centre of the charts' bounds when absent
- `rotate`: number, default `0`. Counter-clockwise turn in degrees about the pivot
- `scale`: number or array of number. Scale about the pivot, one number or [u, v]; negative mirrors
- `set`: integer, default `0`, from 0 to 3. UV set index
- `translate`: array of number. Offset in UV units

Note: changes the document (undoable).

### uv.add_set

`fs.uv.add_set(...)`

Add a UV set to a mesh (at most 4): an automatic unwrap with angle cuts, or zeros with empty true. Answers the new set index. One undo step.

- `angle`: number, default `66.0`, from 0 to 180. Angle cuts of the automatic unwrap
- `empty`: boolean, default `false`. Fill the new set with zeros instead of unwrapping it
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale

Note: changes the document (undoable).

### uv.remove_set

`fs.uv.remove_set(set=..., ...)`

Remove a UV set from a mesh; later sets move down one index (texture slots that name a set by index then read the next one). One undo step.

- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `set`: integer, required, default `0`, from 0 to 3. UV set index

Note: changes the document (undoable).

### uv.copy_set

`fs.uv.copy_set(from_=..., ...)`

Copy one UV set of a mesh over another (to) or into a new set. One undo step.

- `from_`: integer, required, from 0 to inf. Set to copy
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `to`: integer, from 0 to inf. Set to overwrite; a new set is added when absent

Note: changes the document (undoable).

### uv.export_layout

`fs.uv.export_layout(...)`

Write a picture of one UV set's layout to path as SVG or PNG (size pixels square, v up), or answer it as data_b64 when no path is given: charts filled (or coloured by stretch), inner edges thin, seams and open borders strong. The document is not changed.

- `background`: string or null. Background colour as #rrggbb; transparent when absent
- `fill`: boolean, default `true`. Fill the charts
- `format`: "svg" | "png". Picture format; from the path's extension when absent (png otherwise)
- `grid`: boolean, default `false`. Draw a grid of eighths
- `mesh`: string or integer. Mesh key (scene.meshes lists them); give this or node
- `node`: string or integer. A part showing the mesh; texel density then follows the part's scale
- `path`: string. File to write (.svg or .png); without it the picture comes back as data_b64 with its mime type
- `set`: integer, default `0`, from 0 to 3. UV set index
- `size`: integer, default `2048`, from 16 to 8192. Side in pixels
- `stretch`: boolean, default `false`. Colour the fill by stretch (blue none, yellow 1.5, red 2 and more)

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## export

### export.formats

`fs.export.formats()`

Model formats export.model writes: for each its extensions, what it carries (hierarchy, materials, textures, cameras, lights, variants), the side files written beside it and the options it reads.

- no arguments

Note: reads only.

### export.model

`fs.export.model(path=..., ...)`

Write the document as a model file: glb (binary glTF 2.0 with the material extensions, texture transforms, variants, cameras and lights), obj (with its MTL and pictures beside it), stl, ply, usda, usdc, usd or usdz. The format follows the path's extension unless format is given. Files are written whole or not at all. Cutaways are left out; the reply lists everything else left out or approximated in warnings.

- `ascii`: boolean. stl and ply: write text instead of binary (default false)
- `bake`: boolean. Bake materials a format cannot carry as mapped (graphs, labels, projections, map settings) into pictures (default false)
- `bake_size`: integer, from 16 to 8192. Square size of baked pictures in pixels (default 1024)
- `format`: "glb" | "obj" | "stl" | "ply" | "usda" | "usdc" | "usd" | "usdz". Model format; by default the path's extension
- `hidden`: boolean. Keep hidden nodes, marked hidden (default false: they are left out)
- `native`: boolean. glb: write each material's and light's FormShot JSON into its extras so FormShot reopens them exactly (default false)
- `path`: string, required. Target file; side files (MTL, pictures, USD textures) are written beside it
- `selection_only`: boolean. Only the selected nodes, their descendants and their ancestors (default false)
- `variants`: boolean. Carry material variants (glb: KHR_materials_variants; default true)

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### export.web

`fs.export.web(folder=..., ...)`

Write the web configurator: a static folder (index.html, viewer.js, viewer.css, data.js and the embedded product, light and pictures) that opens from disk in a browser. Mode 3d shows the product as GLB with one material variant per valid configuration in FormShot's own WebGL2 viewer, lit by the document's environment and lamps, with its display transform and a soft ground shadow; mode images queues one path-traced picture per valid configuration (follow them with export.web_status); both does the two. The configurator's options are chips and rules disable invalid choices.

- `device`: string. Render device of the pictures: cpu, gpu or gpu:<n>; the session's when absent
- `folder`: string, required. Absolute folder the page is written into; created when missing. index.html opens from disk without a server.
- `format`: "jpeg" | "png". Picture format; jpeg unless the background is transparent
- `limit`: integer, default `32`, from 1 to 256. Most configurations exported, in list order
- `mode`: "3d" | "images" | "both", default `"3d"`. 3d: the product as GLB in an interactive viewer; images: one path-traced picture per valid configuration, queued in the render queue; both: the viewer with a switch to the pictures
- `samples`: integer, from 1 to 1048576. Samples per pixel of the pictures; the document's when absent
- `size`: integer, default `1600`, from 64 to 8192. Longest side of the pictures in pixels, at the document's aspect
- `title`: string. Page title; the document's name when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### export.web_status

`fs.export.web_status(folder=...)`

Progress of the pictures a web configurator export queued into a folder: each configuration's render job with its state (queued, running, writing, done, failed, cancelled) and progress, the counts, and whether all have finished.

- `folder`: string, required. The folder given to export.web

Note: reads only.

### export.web_cancel

`fs.export.web_cancel(folder=...)`

Cancel the pictures a web configurator export queued into a folder that have not finished; finished pictures stay. Answers like export.web_status.

- `folder`: string, required. The folder given to export.web

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### export.spin

`fs.export.spin(folder=..., ...)`

Export a spin viewer: one final render per view of cameras generated around the active camera's target (at its distance, turning about world up; columns views per row, default 36, and rows at elevations over a range), each queued as a normal render job with its own camera, so the document never changes and no undo step is added. With a time shown (anim.seek) the turn starts from the pose shown. When every frame is written the engine makes the folder: frames/<row>_<column>.jpg (or png), a sprite sheet of every frame (scaled so no side passes sprite_max, its scale in the manifest), manifest.json and manifest.js, and index.html with spin.js and spin.css, a page that turns the product by dragging, touch or arrow keys and opens from the file system without a server, plus spin.mp4 and spin.gif, one turn of the camera's own row encoded by ffmpeg (12 frames a second by default). The folder appears only when complete. Poll export.spin_status for progress; export.spin_cancel stops it.

- `background`: string. document (the default: as the document renders it), transparent (png only) or a colour #rrggbb the product is rendered over; the page uses the colour too
- `columns`: integer, from 1 to 360. Views around the product per row (default 36: one every 10 degrees)
- `denoise`: boolean. Denoise each frame with the document's denoiser settings; the document's render.denoise when absent
- `device`: string. cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent
- `elevation`: array of number. [lowest, highest] camera elevation in degrees above the target, for rows above 1; the camera's own elevation plus and minus 20 when absent
- `folder`: string, required. Absolute folder the viewer is written to (index.html, spin.js, spin.css, manifest.json, manifest.js, the sprite sheet, frames/, and spin.mp4 and spin.gif unless turned off). It appears only when everything is written; an existing folder that is not empty is refused unless overwrite is true.
- `format`: "jpg" | "jpeg" | "png", default `"jpg"`. Frame and sprite sheet format
- `fps`: number, from 0 to 60. Frames per second of spin.mp4 and spin.gif (default 12: 36 views turn once in 3 seconds)
- `gif`: boolean. Also write spin.gif: the same turn as a looping GIF (default true; needs ffmpeg)
- `gif_width`: integer, from 64 to 16384. Widest spin.gif is (default 1280); frames are scaled down to it, never up
- `height`: integer, from 1 to 16384. Frame height; the document's when absent
- `inertia`: boolean. The page keeps turning briefly after a drag is let go (default true)
- `label`: string. Label of the frame jobs in the render queue (Spin when absent)
- `overwrite`: boolean. Replace an existing folder
- `quality`: integer, from 1 to 100. jpg quality (default 85)
- `rows`: integer, from 1 to 36. Rows of views at different heights (default 1: the camera's own height)
- `samples`: integer, from 1 to 1048576. Samples per pixel of each frame; the document's when absent
- `seed`: integer, from 0 to inf. Sampler seed; the document's when absent
- `sprite_max`: integer, from 256 to 16384. Longest side of the sprite sheet (default 16384); frames are scaled down evenly to fit, and the scale is written to the manifest
- `start`: number, default `0`, from -360 to 360. Degrees added to the camera's direction for the first column
- `title`: string. Page title; the project's title when absent
- `video`: boolean. Also write spin.mp4: one turn of the camera's own row as a movie, every view once in order (default true; needs ffmpeg, and without it the spin still finishes and movies says why)
- `width`: integer, from 1 to 16384. Frame width; the document's when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### export.spin_status

`fs.export.spin_status(...)`

Spin viewer exports of this session (or one by id): state (rendering, assembling, done, failed, stopping, cancelled), progress 0 to 1, frames rendered and assembled, the frame job ids in the render queue, the folder and, when done, the files written and the sprite sheet's size and scale.

- `id`: integer, from 1 to inf. Spin export id from export.spin; every export of this session when absent

Note: reads only.

### export.spin_cancel

`fs.export.spin_cancel(id=...)`

Cancel a spin viewer export: its queued frames are cancelled, a running frame stops between passes, and no folder is left behind (neither the folder asked for nor the hidden staging folder). Answers the export's status.

- `id`: integer, required, from 1 to inf. Spin export id from export.spin

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## help

### help.guide

`fs.help.guide(...)`

The agent guide: how to drive FormShot well, in short pages with runnable examples. Without page, lists the pages (id, title, summary, example count) and the page to start with; with page, answers that page's markdown and its examples as {name, args} commands. Read index and rules before the first change.

- `page`: "index" | "rules" | "practice" | "open-and-frame" | "dress-parts" | "studio-and-lights" | "camera-and-lens" | "render-and-output" | "shots-and-configurator" | "export" | "live-links-and-scripting" | "plugins". Page id; the list of pages when absent

Note: reads only.

## link

### link.hello

`fs.link.hello(source=..., ...)`

Start a live link session from a modelling tool: names the client and the protocol and forgets the last transaction number of the source, so a restarted client may count from 0 again, and sets the link's material policy (first or client). Answers {protocol: the lower of the client's and 2, material_policy, group: the link's group node or null before the first sync}. Changes nothing in the document.

- `client`: string. The client's name and version, shown in FormShot and used to name the link's group
- `material_policy`: "first" | "client", default `"first"`. first: a material is used when its part first arrives and FormShot owns it afterwards; client: the link keeps writing a material it made until the person edits it in FormShot
- `protocol`: integer, default `1`, from 1 to inf. The link protocol the client speaks; FormShot answers the lower of it and its own (2)
- `source`: string, required. The link's stable name, chosen by the client (for example the add-on name and the scene file); one group of parts per source

### link.sync

`fs.link.sync(source=..., txn=..., ...)`

Bring one link's parts in step with the client's scene as one undo step under one group node (made on the first sync, found again by its metadata link.source). Each upsert adds an object or moves it (matrix), replaces its shape (mesh, base64 buffers) and sets its metadata; a material (protocol 2: a type or library preset, surface parameters and textures) is used on first arrival only, unless material_policy is client, which keeps writing the link's materials until the person edits one in FormShot; name, labels and visibility stay FormShot's afterwards. Deleted keys are hidden, not removed; complete hides every key not sent; a txn older than the last applied one is refused. Motion: with time every placement sent is also keyed at that time (streamed motion), and an upsert's motion makes the object follow a joint of a clip sent in clips. Malformed buffers or fields refuse the whole sync with nothing changed. Answers the counts, the node id of every sent key and warnings.

- `clips`: object. 0.31.0: F3CLIP skeletal clips by name, for the upserts' motion
- `complete`: boolean, default `false`. The upserts are the whole scene: every key of the link not sent is hidden
- `deletes`: array of string. Keys whose parts are hidden (never removed)
- `label`: string. Undo label of this sync
- `material_policy`: "first" | "client", default `"first"`. first: a material is used when its part first arrives and FormShot owns it afterwards; client: the link keeps writing a material it made until the person edits it in FormShot
- `source`: string, required. The link's stable name, chosen by the client (for example the add-on name and the scene file); one group of parts per source
- `time`: number. 0.31.0: seconds; every placement sent (matrix) is also keyed at this time (translation, rotation and scale, linear), so a client streams motion one sync per frame. The timeline grows to hold it
- `txn`: integer, required, from 0 to inf. Increasing transaction number; a sync older than the last applied one is refused
- `upserts`: array of object

Note: changes the document (undoable).

### link.camera

`fs.link.camera(focal_length_mm=..., position=..., source=..., target=..., ...)`

Set the active camera from a client's view (position, target, focal length and sensor width, Y up metres); calls that follow each other within half a second merge into one undo step, as a drag does.

- `focal_length_mm`: number, required, from 1 to 5000
- `position`: array of number, required. Eye position, metres, Y up, in the client's world
- `sensor_width_mm`: number, default `36`, from 1 to 200
- `source`: string, required. The link's stable name, chosen by the client (for example the add-on name and the scene file); one group of parts per source
- `target`: array of number, required. Point looked at

Note: changes the document (undoable).

### link.status

`fs.link.status(...)`

The live links of this document and session: {links: [{source, group, client, protocol, connected, parts, hidden, last_txn, syncs, seconds_since_sync, seconds_since_camera}]}, or only the given source.

- `source`: string. The link's stable name, chosen by the client (for example the add-on name and the scene file); one group of parts per source

Note: reads only.

### link.forget

`fs.link.forget(source=...)`

Drop a link's bookkeeping and keep its parts as ordinary parts (one undo step): the group and parts lose their link metadata, so the next sync from that source starts a new group.

- `source`: string, required. The link's stable name, chosen by the client (for example the add-on name and the scene file); one group of parts per source

Note: changes the document (undoable).

## toon

### toon.head

`fs.toon.head(...)`

Add a stylised (toon) head from form3d's generator as one step: a group with the skin and neck part, wearing a flat toon colour with the painted mouth, and the two eyeballs, wearing form3d's eye texture, set in almond openings. Unlit by default (it ignores the scene's light, as drawn characters do); lit makes it matte. Answers the group and part ids.

- `colour`: array of number. Skin colour, linear sRGB
- `eyes`: object. A form3d eye look for both eyes
- `lit`: boolean, default `false`. Shade the head with the scene's light (matte) instead of flat, unlit toon colours
- `name`: string
- `params`: object. form3d stylised head parameters (height_m, width, depth, jaw, chin_forward, cheek, forehead, crown, ears, neck_length, neck_radius, eyes, nose, mouth, rings, segments, paint_size); absent fields take its defaults. Lengths are in head heights except height_m
- `parent`: integer, from 1 to inf
- `position`: array of number. Where the head's origin (the chin's height, centred) goes, metres

Note: changes the document (undoable).

### toon.outlines

`fs.toon.outlines(...)`

Draw ink outlines on parts as seen from the active camera with form3d's outline extraction (silhouettes, creases, open edges), as strand parts under each part that both engines render. One step; running it again replaces the parts' outlines, so run it after moving the camera. clear only removes them.

- `borders`: boolean, default `true`. Where two materials of one part meet (not used yet: one material per part)
- `boundaries`: boolean, default `true`. Open edges of the mesh
- `clear`: boolean, default `false`. Only remove the outlines of these parts
- `colour`: array of number. Ink colour, linear sRGB (near black by default)
- `crease_deg`: number, default `50`, from 0 to 180. Draw edges whose faces meet at more than this angle
- `creases`: boolean, default `true`
- `ids`: array of integer. Outline the visible triangle parts under these nodes (every visible part when absent)
- `silhouettes`: boolean, default `true`
- `width`: number, default `0.0015`, from 0 to 1. Line width in metres

Note: changes the document (undoable).

## character

### character.list

`fs.character.list(...)`

The characters FormShot offers, the default first, with the data packs each needs and whether they are installed; the skin, hair and eye looks and their sliders; the hair, brow and lash styles; the body sliders; the base mesh library (heads with their shapes, skull, skeleton, hands, feet, eyes, jaws); and, for base, its poses by category and its clips. Packs are downloaded only when the person asks for them in the Characters window.

- `base`: "blender-female" | "blender-male" | "stylized-female" | "stylized-male" | "mhr" | "mpfb2" | "ellie" | "ellie-short-hair". Also list this character's poses and clips

Note: reads only.

### character.add

`fs.character.add(...)`

Add a character as one group: skin with its pigment and scattering, drawn eyes, teeth where the base has them, brows, lashes and hair as strands, posed from the pose library. Ellie arrives with her own textures, clothes and clips. Everything is one undo step, and the group keeps its recipe, so character.update can change it later.

- `amount`: number, default `1`, from 0 to 1. How far the poses are applied
- `base`: "blender-female" | "blender-male" | "stylized-female" | "stylized-male" | "mhr" | "mpfb2" | "ellie" | "ellie-short-hair", default `"blender-female"`
- `brows`: string. Brow style; empty for none
- `clip`: string. A clip instead of a pose: idle:relaxed or idle:lively, or for Ellie one of her own clips
- `detail`: string. Pores and fine lines from the looks pack: face-fine, face-coarse, nose-oily, body, aged or dry; empty for none
- `eyes`: string. Eye colour
- `face`: string. A face, eye or mouth pose; only for a base with expressions (mhr)
- `hair`: string. Hairstyle; empty for none
- `hair_colour`: string. Hair colour preset
- `hair_density`: number, default `0.35`, from 0.01 to 1. Share of the full strand count; fewer strands are drawn wider, so the hair covers the same
- `hair_values`: object. Hair colour sliders over the preset (depth, red, grey), 0 to 100
- `hand`: string. A hand pose over it
- `hands`: "both" | "left" | "right", default `"both"`
- `lashes`: string. Lash style; empty for none
- `level`: integer, default `1`, from 0 to 3. Subdivision of a base mesh body; 2 for close-ups of the skin
- `mirrored`: boolean, default `false`
- `name`: string
- `parent`: integer, from 1 to inf
- `play`: boolean, default `false`. Play the clip along the timeline, in the viewport, frames and movies
- `pose`: string. A full pose of the pose library (character.list with base names them); empty stands at rest
- `position`: array of number. Where the feet (or the model's origin) go, metres
- `skin`: string. Skin preset
- `skin_values`: object. Skin sliders over the preset, 0 to 100
- `sliders`: object. Body sliders in their shown units (mhr and mpfb2 only; character.list describes them)
- `time`: number, default `0`. Seconds into the clip shown when it does not play
- `wear`: array of string. Garments worn (character.list with base names those that fit, the garment_pairs that go together and the outfit put on when this is absent); [] for none. Only garments that keep clear of the body in every pose are offered; they are moved out of the skin after each pose

Note: changes the document (undoable).

### character.update

`fs.character.update(id=..., ...)`

Change a character made with character.add: another pose, look, hairstyle or slider value. Fields left out stay as they are, null puts one back to its default. Parts keep their materials unless what changed is their look. One undo step.

- `amount`: number or null
- `base`: "blender-female" | "blender-male" | "stylized-female" | "stylized-male" | "mhr" | "mpfb2" | "ellie" | "ellie-short-hair" or null
- `brows`: string or null
- `clip`: string or null
- `detail`: string or null
- `eyes`: string or null
- `face`: string or null
- `hair`: string or null
- `hair_colour`: string or null
- `hair_density`: number or null
- `hair_values`: object or null
- `hand`: string or null
- `hands`: "both" | "left" | "right" or null
- `id`: integer, required, from 1 to inf. The character's group
- `lashes`: string or null
- `level`: integer or null
- `mirrored`: boolean or null
- `play`: boolean or null
- `pose`: string or null
- `skin`: string or null
- `skin_values`: object or null
- `sliders`: object or null
- `time`: number or null
- `wear`: array of string or null

Note: changes the document (undoable).

### character.add_model

`fs.character.add_model(model=..., ...)`

Add one entry of the base mesh library (character.list names them) as a group: a head with its shape keys, a skull, the skeleton, a hand, foot, eye or jaw, or a body as authored, at a level of detail. Shapes marked child are heads on their own.

- `level`: integer, default `1`, from 0 to 5
- `model`: string, required. Entry id of the base mesh library
- `name`: string
- `parent`: integer, from 1 to inf
- `position`: array of number. Where the feet (or the model's origin) go, metres
- `shapes`: object. Shape keys by name, 0 to 1

Note: changes the document (undoable).

## farm

### farm.workers

`fs.farm.workers()`

The render farm's workers kept on this machine: {workers: [{address, name, version, state (connecting, ready, busy, unreachable, refused), cores, slots, devices, jobs (ids rendering now), error}]}. An unreachable worker is tried again after 1, 2, 4 and up to 30 seconds; refused most often means another farm token.

- no arguments

Note: reads only.

### farm.add_worker

`fs.farm.add_worker(address=...)`

Add a worker by host or host:port (port 7740 when absent) to the farm settings of this machine and start connecting to it with the farm token. Answers the worker and the list.

- `address`: string, required. host or host:port of a machine running formshot-engine worker (port 7740 when absent); an IPv6 address in brackets, as [::1]:7740

### farm.remove_worker

`fs.farm.remove_worker(address=...)`

Remove a worker from the farm settings of this machine; its running jobs go back to the queue. Answers whether it was there and the list.

- `address`: string, required. host or host:port of a machine running formshot-engine worker (port 7740 when absent); an IPv6 address in brackets, as [::1]:7740

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### farm.token

`fs.farm.token(action=..., ...)`

The farm token every machine of one farm shares: status, create (refused when one exists unless replace), import from a file another machine exported, or export to a new file (0600) for another machine. Answers {exists, path, fingerprint (8 hex digits to compare machines), problem}; the token itself is never answered.

- `action`: "status" | "create" | "import" | "export", required. status says whether there is a token; create makes one; import reads a file another machine exported; export writes this machine's token to a new file
- `path`: string. Absolute path of the token file to import from or export to (export refuses an existing file)
- `replace`: boolean, default `false`. create only: replace the token there is (every machine of the farm then needs the new one)

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### farm.submit

`fs.farm.submit(folder=..., jobs=..., ...)`

Render the open document on the farm's workers: saves it to a temporary project, packs it with the files it references, and queues one job per shot, per valid configuration, per frame of a range, or the current view (all but a range at the time shown), named from the name template with the command line's tokens {name} {shot} {config} {frame}. Pictures arrive in folder through part files. Answers the batch id and its status (poll farm.status).

- `device`: "cpu" | "gpu" | "auto". Device on the workers; each worker's own setting when absent
- `folder`: string, required. Absolute output folder; created when missing. Each picture is written as a part file and renamed when whole.
- `format`: "png" | "jpeg" | "exr", default `"png"`. Picture format of every job
- `frames`: string. jobs frames only: A-B or A, frame numbers from 1; every frame of the animation when absent
- `height`: integer, from 1 to 16384. Picture height; the document's when absent
- `jobs`: "shots" | "configs" | "frames" | "current", required. shots: one picture per shot; configs: one per valid configuration of the configurator; frames: one per frame of the animation (frames and step); current: the current view
- `label`: string. Text shown for the batch; the document's title and what it renders when absent
- `name`: string. File name template without extension; tokens {name} (the shot or configuration, else the document's title), {shot}, {config}, {frame} (4 digits). Default <title>_{name} for shots and configurations, <title>_{frame} for frames, <title> for the current view; equal names get _2, _3
- `samples`: integer, from 1 to 1048576. Samples per pixel; the document's when absent
- `seed`: integer, from 0 to inf. Sampler seed; the document's when absent
- `skip_existing`: boolean, default `false`. Leave out jobs whose picture is already in the folder
- `step`: integer, from 1 to 100000. jobs frames only: render every step-th frame of the range (default 1)
- `transparent`: boolean. Transparent background; the document's when absent
- `width`: integer, from 1 to 16384. Picture width; the document's when absent

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

### farm.status

`fs.farm.status(...)`

A batch's status, or every batch of this session: {id, label, state (running, done, failed, cancelled), folder, total, done, failed, cancelled, jobs: [{id, name, state (queued, sending, rendering, done, failed, cancelled), worker, progress, attempts, file, error, seconds}]}. A job whose worker drops is queued again, up to 3 tries.

- `batch`: integer, from 1 to inf. Batch id from farm.submit; every batch of this session when absent

Note: reads only.

### farm.cancel

`fs.farm.cancel(batch=...)`

Cancel a batch: queued jobs are dropped and running ones stopped on their workers; pictures already written stay, and no part file is left under a picture's name. Answers whether it was running and its status.

- `batch`: integer, required, from 1 to inf. Batch id from farm.submit

Note: destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back.

## node

### node.set_visible

`fs.node.set_visible(id=..., visible=...)`

Same as scene.set_visible ({id, visible} -> {ids: [id], visible}). Another name for `scene.set_visible`.

- `id`: string or integer, required. Node id
- `visible`: boolean, required. Visibility

Note: changes the document (undoable).

### node.set_locked

`fs.node.set_locked(id=..., locked=...)`

Same as scene.set_locked ({id, locked} -> {ids: [id], locked}). Another name for `scene.set_locked`.

- `id`: string or integer, required. Node id
- `locked`: boolean, required. Lock

Note: changes the document (undoable).

### node.rename

`fs.node.rename(id=..., name=...)`

Same as scene.rename ({id, name} unchanged). Another name for `scene.rename`.

- `id`: string or integer, required. Node id
- `name`: string, required. New name

Note: changes the document (undoable).

### node.remove

`fs.node.remove(...)`

Same as scene.remove ({id} or {ids} -> {ids}). Another name for `scene.remove`.

- `id`: string or integer. Node id
- `ids`: array of string or integer. Node ids (decimal strings or numbers)

Note: changes the document (undoable).

## (top level)

### undo

`fs.undo()`

Same as history.undo ({}). Another name for `history.undo`.

- no arguments

Note: changes the document (undoable).

### redo

`fs.redo()`

Same as history.redo ({}). Another name for `history.redo`.

- no arguments

Note: changes the document (undoable).
