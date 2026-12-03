# formshot tools

Generated from the engine's command catalogue (formshot 0.8.0) by `./formshot agents sync`; do not edit by hand.

## Contents

- Scene: `scene.add_group`, `scene.add_part`, `scene.add_primitive`, `scene.add_light`, `scene.add_cutaway`, `scene.remove`, `scene.rename`, `scene.set_transform`, `scene.set_visible`, `scene.set_locked`, `scene.set_ray_visibility`, `scene.set_part_colour`, `scene.set_metadata`, `scene.set_pivot`, `scene.set_part_mesh`, `scene.set_light`, `scene.set_cutaway`, `scene.reparent`, `scene.duplicate`, `scene.import`, `scene.summary`, `scene.meshes`, `scene.mesh_data`, `scene.retessellate`
- Mesh: `mesh.add`, `mesh.remove`
- Materials: `material.create`, `material.set_params`, `material.set_type`, `material.set_slot`, `material.clear_slot`, `material.set_graph`, `material.label_add`, `material.label_set`, `material.label_remove`, `material.label_move`, `material.assign`, `material.rename`, `material.remove`, `material.types`, `material.node_kinds`, `material.program`, `material.preview_maps`, `material.get`, `material.labels`
- Texture: `texture.add`, `texture.remove`
- Cameras: `camera.add`, `camera.set`, `camera.set_active`, `camera.remove`, `camera.duplicate`, `camera.rename`, `camera.frame`, `camera.pick_focus`, `camera.get`, `camera.lens_kinds`
- Environment: `environment.set`, `environment.add_pin`, `environment.set_pin`, `environment.remove_pin`, `environment.set_image`, `environment.load_image`
- Ground: `ground.set`
- Lighting: `light.set_ies`, `light.set_links`, `light.ies_info`, `light.load_ies`
- Studio: `studio.apply_preset`, `studio.list`, `studio.apply`, `studio.capture`
- Image: `image.set_style`, `image.set`, `image.display_transforms`, `image.ocio_info`
- Rendering: `render.set_settings`, `render.start`, `render.status`, `render.frame`, `render.stop`, `render.still`, `render.develop`, `render.interaction`, `render.devices`, `render.set_device`, `render.region`, `render.viewport`, `render.passes`, `render.queue_add`, `render.queue_list`, `render.queue_cancel`, `render.queue_remove`, `render.queue_move`, `render.queue_clear`, `render.queue_pause`, `render.output_formats`, `render.output_thumbnail`
- Units: `units.set_display`
- Document: `document.set_info`, `document.new`, `document.open`, `document.import`, `document.save`, `document.close`
- App: `app.version`, `app.catalogue`
- Selection: `selection.set`, `selection.clear`
- History: `history.undo`, `history.redo`, `history.begin_group`, `history.end_group`, `history.abandon_group`, `history.barrier`
- Files: `file.new`, `file.open`, `file.save`, `file.import`, `file.close`, `file.export_image`, `file.export_model`, `file.snapshot`, `file.recover_list`, `file.recover`, `file.reimport`
- Viewing: `view.bounds`, `view.pick`, `view.frame`
- Import: `import.probe`, `import.start`, `import.status`, `import.cancel`
- Cad: `cad.status`, `cad.parts`
- Handoff: `handoff.inspect`, `handoff.open`
- Library: `library.list`, `library.get`, `library.favorite`, `library.recent`, `library.apply`, `library.save`, `library.remove`, `library.thumbnail`, `library.thumbnails`
- Denoise: `denoise.status`, `denoise.oidn_status`, `denoise.oidn_device`, `denoise.oidn_release`
- Nodes: `node.set_visible`, `node.set_locked`, `node.rename`, `node.remove`
- Undo: `undo`
- Redo: `redo`

## scene.add_group

Add an empty group node.

- `id`: integer; range 1 to inf; Id for the new node; allocated when absent
- `index`: integer; range 0 to inf; Position among the siblings; last when absent
- `name`: string; Name
- `parent`: integer; range 1 to inf; Parent node; root level when absent
- `transform`: object; fields rotation, scale, translation

## scene.add_part

Add a part that shows an existing mesh, optionally with a material.

- `id`: integer; range 1 to inf; Id for the new node; allocated when absent
- `index`: integer; range 0 to inf; Position among the siblings; last when absent
- `material`: value; Material key
- `mesh`: integer; required; range 1 to inf; Shared mesh key
- `name`: string; Name
- `parent`: integer; range 1 to inf; Parent node; root level when absent
- `transform`: object; fields rotation, scale, translation

## scene.add_primitive

Add a part with a new primitive mesh (plane, cube, sphere or cylinder).

- `id`: integer; range 1 to inf; Id for the new node; allocated when absent
- `index`: integer; range 0 to inf; Position among the siblings; last when absent
- `material`: value; Material key
- `mesh_key`: integer; range 1 to inf; Key for the new mesh; allocated when absent
- `name`: string; Name
- `parent`: integer; range 1 to inf; Parent node; root level when absent
- `primitive`: value; required; Primitive shape; sizes in metres
- `transform`: object; fields rotation, scale, translation

## scene.add_light

Add a light node (area rectangle, area disc, point, spot or sun).

- `id`: integer; range 1 to inf; Id for the new node; allocated when absent
- `index`: integer; range 0 to inf; Position among the siblings; last when absent
- `light`: object; Light settings; fields camera, colour, diffuse, edge_softness, ies, links, power, shadows, shape, specular, spread, two_sided, unit
- `name`: string; Name
- `parent`: integer; range 1 to inf; Parent node; root level when absent
- `transform`: object; fields rotation, scale, translation

## scene.add_cutaway

Add a cutaway volume (plane, box, sphere or cylinder) that clips parts.

- `cutaway`: object; fields cap, enabled, shape, targets
- `id`: integer; range 1 to inf; Id for the new node; allocated when absent
- `index`: integer; range 0 to inf; Position among the siblings; last when absent
- `name`: string; Name
- `parent`: integer; range 1 to inf; Parent node; root level when absent
- `transform`: object; fields rotation, scale, translation

## scene.remove

Remove nodes with everything under them.

- `ids`: array of integer; required; Nodes to remove with their descendants

## scene.rename

Rename a node.

- `id`: integer; required; range 1 to inf; Node
- `name`: string; required; New name

## scene.set_transform

Set a node's local translation, rotation and scale.

- `id`: integer; required; range 1 to inf; Node
- `transform`: object; required; fields rotation, scale, translation

## scene.set_visible

Show or hide nodes; hidden groups hide their children and hidden lights are off.

- `ids`: array of integer; required; Nodes
- `visible`: boolean; required; Visibility

## scene.set_locked

Lock or unlock nodes; locked nodes and their children refuse edits.

- `ids`: array of integer; required; Nodes
- `locked`: boolean; required; Lock

## scene.set_ray_visibility

Set which ray types (camera, diffuse, glossy, transmission, shadow) see nodes.

- `ids`: array of integer; required; Nodes
- `rays`: object; required; Ray types that see the nodes; fields camera, diffuse, glossy, shadow, transmission

## scene.set_part_colour

Set or clear the per-part colour that materials may read.

- `colour`: value; Per-part colour, null clears (ACEScg linear [r, g, b])
- `ids`: array of integer; required; Nodes

## scene.set_metadata

Set or delete one metadata field on a node.

- `id`: integer; required; range 1 to inf; Node
- `key`: string; required; Field name
- `value`: value; Value, null deletes

## scene.set_pivot

Set or clear a node's gizmo pivot (local space).

- `id`: integer; required; range 1 to inf; Node
- `pivot`: value; Local pivot, null clears

## scene.set_part_mesh

Make a part show another existing mesh in place, keeping its id, name, material, transform and metadata; its old mesh is removed when nothing else uses it.

- `id`: integer; required; range 1 to inf; Part
- `mesh`: integer; required; range 1 to inf; Existing mesh the part shows from now on (add it first with mesh.add)
- `remove_unused`: boolean; default true; Remove the old mesh when no other part uses it

## scene.set_light

Change a light node's settings; give only the fields to change.

- `id`: integer; required; range 1 to inf; Node
- `values`: object; required; Only the fields to change; fields camera, colour, diffuse, edge_softness, ies, links, power, shadows, shape, specular, spread, two_sided, unit

## scene.set_cutaway

Change a cutaway node's settings; give only the fields to change.

- `id`: integer; required; range 1 to inf; Node
- `values`: object; required; Only the fields to change; fields cap, enabled, shape, targets

## scene.reparent

Move nodes under another parent (or to the root), keeping their world placement by default.

- `ids`: array of integer; required; Nodes to move
- `index`: integer; range 0 to inf; Position among the new siblings
- `keep_world`: boolean; default true; Keep the world placement
- `parent`: value; New parent; null for root level

## scene.duplicate

Copy nodes with their children; copies share meshes and materials.

- `ids`: array of integer; required; Nodes to copy
- `new_ids`: array of integer; Ids for the copies in pre-order; allocated when empty

## scene.import

Add imported meshes, materials, textures and nodes as one step.

- `parent`: value; Where imported roots go
- `payload`: object; required; fields materials, meshes, nodes, textures

## mesh.add

Add a mesh to the shared mesh store.

- `key`: integer; range 1 to inf; Key; allocated when absent
- `mesh`: object; required; fields colours, indices, name, normals, positions, tangents, uvs

## mesh.remove

Remove a mesh no part uses.

- `key`: integer; required; range 1 to inf; Mesh

## material.create

Create a material, from a material type's preset when type is given.

- `key`: integer; range 1 to inf; Key; allocated when absent
- `material`: object; fields graph, labels, name, params, slots, textures, type_id
- `name`: string; Name; the type's name when absent
- `type`: string (generic | plastic | plastic_clear | metal | metal_brushed | paint | paint_metallic | glass | glass_thin | liquid | gem | rubber | fabric | ceramic | diffuse | emissive | wood | stone); Start from this material type's preset (ignores material)

## material.set_params

Change a material's surface parameters; give only the fields to change.

- `key`: integer; required; range 1 to inf; Material
- `values`: object; required; Only the parameters to change; fields base_color, base_diffuse_roughness, base_metalness, base_weight, coat_color, coat_darkening, coat_ior, coat_roughness, coat_weight, emission_color, emission_luminance, fuzz_color, fuzz_roughness, fuzz_weight, geometry_opacity, geometry_thin_walled, specular_color, specular_ior, specular_roughness, specular_roughness_anisotropy, specular_weight, subsurface_color, subsurface_radius, subsurface_radius_scale, subsurface_weight, thin_film_ior, thin_film_thickness, thin_film_weight, transmission_color, transmission_depth, transmission_dispersion_abbe_number, transmission_dispersion_scale, transmission_weight

## material.set_type

Change a material's type; keep false resets parameters and graph to the type's preset.

- `keep`: boolean; default true; Keep parameters and graph; false resets them to the type's preset
- `key`: integer; required; range 1 to inf; Material (alias: material)
- `type_id`: string; required; Material type id (alias: type); see material.types

## material.set_slot

Drive a material input with an image texture (an existing texture or a new path); give only the slot fields to change.

- `colour_space`: string; Colour-space hint for the new texture
- `input`: string (base_color | base_metalness | specular_weight | specular_roughness | coat_weight | coat_roughness | emission_color | geometry_opacity | normal | bump | displacement); required; Input the texture drives
- `key`: integer; required; range 1 to inf; Material (alias: material)
- `path`: string; Image file to add as a new texture in the same step (instead of slot.texture)
- `slot`: object; Only the slot fields to change; a new slot starts from the defaults; fields channel, colour_space, fallback, filter, flip_y, invert, multiply, projection, range, strength, texture, transform, wrap

## material.clear_slot

Remove the texture slot of a material input; the constant applies again.

- `input`: string (base_color | base_metalness | specular_weight | specular_roughness | coat_weight | coat_roughness | emission_color | geometry_opacity | normal | bump | displacement); required; Input
- `key`: integer; required; range 1 to inf; Material (alias: material)

## material.set_graph

Replace a material's node graph, or remove it with null.

- `graph`: value; required; The whole graph; null removes it
- `key`: integer; required; range 1 to inf; Material (alias: material)
- `merge`: boolean; default false; Merge into the previous merging set_graph of this material until history.barrier, so a value drag is one undo step

## material.label_add

Add a label (an image projected onto the parts wearing the material), optionally adding its image file in the same step; answers the new label id.

- `colour_space`: string; Colour-space hint for the new texture
- `index`: integer; range 0 to inf; Position in the list; last when absent
- `key`: integer; required; range 1 to inf; Material (alias: material)
- `label`: object; Label fields over the defaults (0.1 m square facing +Z, 10 mm deep); fields colour_space, depth, id, metalness, name, normal, opacity, origin, rotation, roughness, size, texture, two_sided, up, visible
- `path`: string; Image file to add as the label's texture in the same step

## material.label_set

Change a label; give only the fields to change (path replaces its image with a new texture).

- `colour_space`: string; Colour-space hint for the new texture
- `id`: integer; required; range 1 to inf; Label id
- `key`: integer; required; range 1 to inf; Material (alias: material)
- `label`: object; Only the label fields to change; fields colour_space, depth, id, metalness, name, normal, opacity, origin, rotation, roughness, size, texture, two_sided, up, visible
- `path`: string; Image file to add as the label's new texture in the same step

## material.label_remove

Remove a label from a material.

- `id`: integer; required; range 1 to inf; Label id
- `key`: integer; required; range 1 to inf; Material (alias: material)

## material.label_move

Move a label within its material's list; later labels print over earlier ones.

- `id`: integer; required; range 1 to inf; Label id
- `index`: integer; required; range 0 to inf; New position; later labels print over earlier ones
- `key`: integer; required; range 1 to inf; Material (alias: material)

## material.assign

Assign a material to every part in the given nodes' subtrees.

- `ids`: array of integer; required; Nodes; every part beneath is assigned
- `material`: value; Material; null for default

## material.rename

Rename a material.

- `key`: integer; required; range 1 to inf; Material
- `name`: string; required; New name

## material.remove

Remove a material; parts wearing it fall back to the default material.

- `key`: integer; required; range 1 to inf; Material

## texture.add

Add a texture reference, optionally attaching it to a material.

- `key`: integer; range 1 to inf; Key; allocated when absent
- `material`: value; Material that should use it
- `texture`: object; required; fields colour_space, path, role, uv_set

## texture.remove

Remove a texture reference and detach it from materials.

- `key`: integer; required; range 1 to inf; Texture

## camera.add

Add a saved camera, optionally making it active.

- `activate`: boolean; Make it the active camera
- `camera`: object; fields anamorphic_squeeze, aperture_blades, aperture_rotation_deg, aperture_shape, depth_of_field, f_number, fisheye_crop, fisheye_fov_deg, fisheye_mapping, focal_length_mm, focus_distance, keep_focus, name, ortho_height, position, projection, sensor_width_mm, shift_x, shift_y, target, up
- `index`: integer; range 0 to inf; Position in the list

## camera.set

Change a saved camera; give only the fields to change.

- `index`: integer; required; range 0 to inf; Camera index
- `values`: object; required; Only the fields to change; fields anamorphic_squeeze, aperture_blades, aperture_rotation_deg, aperture_shape, depth_of_field, f_number, fisheye_crop, fisheye_fov_deg, fisheye_mapping, focal_length_mm, focus_distance, keep_focus, name, ortho_height, position, projection, sensor_width_mm, shift_x, shift_y, target, up

## camera.set_active

Choose the camera that renders.

- `index`: integer; required; range 0 to inf; Camera index

## camera.remove

Remove a saved camera (the last one cannot be removed).

- `index`: integer; required; range 0 to inf; Camera index

## camera.duplicate

Copy a saved camera with all its lens settings; the copy goes right after it, optionally made active.

- `activate`: boolean; Make the copy the active camera
- `index`: integer; required; range 0 to inf; Camera to copy
- `name`: string; Name of the copy; the original's name with " copy" when absent

## camera.rename

Rename a saved camera.

- `index`: integer; required; range 0 to inf; Camera index
- `name`: string; required; New name

## environment.set

Change the environment (sky or HDRI, rotation, brightness, background); give only the fields to change.

- `values`: object; required; Only the fields to change; fields background, background_colour, background_image, backplate, brightness, dome, pins, rotation, source

## ground.set

Change the ground (shadow catcher, reflection, roughness, height).

- `values`: object; required; Only the fields to change; fields height, reflection, roughness, shadow_catcher

## light.set_ies

Give a point or spot light an IES profile (an existing texture or a new file path), change its multiplier, rotation or intensity source, or clear it.

- `clear`: boolean; default false; Remove the profile
- `id`: ['integer', 'string']; required; Light node
- `intensity`: string (power | file); Strength from the light's power or from the file
- `multiplier`: number; range 0.0 to 1000000.0; Intensity multiplier
- `path`: string; A file to add as a texture in the same step (light.load_ies also embeds it)
- `rotation`: number; Turn about the light's axis, radians
- `texture`: ['integer', 'string']; Existing document texture holding the .ies file

## light.set_links

Set, add to, remove from or clear one link list (include, exclude, shadow_include, shadow_exclude) of lights; a group stands for its descendants.

- `ids`: array of ['integer', 'string']; required; Light nodes
- `list`: string (include | exclude | shadow_include | shadow_exclude); required; The list to change
- `nodes`: array of ['integer', 'string']; Nodes; a group stands for its descendants
- `op`: string (set | add | remove | clear); set replaces the list (default)

## environment.add_pin

Paint a studio light (a pin) into the environment; give only the fields that differ from the defaults; answers the new pin id.

- `index`: integer; range 0 to inf; Position in the list
- `pin`: object; A studio light painted into the environment; fields camera, colour, direction, enabled, id, intensity, name, roll, shape, softness

## environment.set_pin

Change an environment pin; give only the fields to change.

- `id`: integer; required; range 1 to inf; Pin id
- `values`: object; required; A studio light painted into the environment; fields camera, colour, direction, enabled, id, intensity, name, roll, shape, softness

## environment.remove_pin

Remove an environment pin.

- `id`: integer; required; range 1 to inf; Pin id

## environment.set_image

Set the backplate or the background image (an existing texture or a new file path) and its placement, or clear it; neither lights the scene.

- `clear`: boolean; default false; Remove the picture
- `colour_space`: string (srgb | linear | acescg | data); Colour space of a new texture; by default linear for .hdr and .exr, else sRGB
- `path`: string; A picture file to add as a texture in the same step (environment.load_image also embeds it)
- `role`: string (backplate | background); required; The backplate or the background image
- `texture`: ['integer', 'string']; Existing document texture
- `values`: object; Only the fields to change; fields enabled, fit, intensity, reflections, rotation

## studio.apply_preset

Apply a studio preset object as one step: fit it to the product's size, optionally centre and stand the product, replace the previous studio's lights group, set environment, ground, cameras, image style and render settings, and apply its first view.

- `centre`: boolean; default false; Override the preset: centre the product
- `front`: string (+z | -z | +x | -x); Override the preset's front axis
- `keep_cameras`: boolean; default false; Add the preset's cameras after the document's
- `keep_lights`: boolean; default false; Keep earlier studios' light groups
- `nodes`: array of ['integer', 'string']; The product: these nodes' parts (default every visible part)
- `preset`: object; required; A studio preset (format formshot.studio, version 1); fields cameras, description, environment, format, framing, ground, id, image_style, lights, name, product, render, version, views
- `stand`: boolean; default false; Override the preset: stand the product on the ground

## image.set_style

Change exposure and tone mapping; only re-develops the image.

- `values`: object; required; Only the fields to change; fields blacks, bloom, bloom_knee, bloom_size, bloom_threshold, chromatic_aberration, contrast, exposure, highlights, saturation, shadows, sharpen, sharpen_radius, temperature, tint, tone_map, vignette, vignette_roundness, whites

## image.set

Change the image style (exposure, white balance, tones, saturation, contrast, bloom, sharpening, chromatic aberration, vignette, display transform); give only the fields to change at the top level; keeps every sample.

- `blacks`: number; default 0.0; range -1.0 to 1.0; Blacks, up to 1.25 stops on tones under 4 stops below mid grey
- `bloom`: number; default 0.0; range 0.0 to 1.0; Bloom: share of the light above the threshold spread by the glow (0 is off)
- `bloom_knee`: number; default 0.5; range 0.0 to 1.0; Bloom soft knee as a fraction of the threshold
- `bloom_size`: number; default 0.029999999329447746; range 0.0010000000474974513 to 0.25; Bloom size: Gaussian standard deviation as a fraction of the short side
- `bloom_threshold`: number; default 3.0; range -4.0 to 16.0; Bloom threshold in stops above mid grey
- `chromatic_aberration`: number; default 0.0; range -0.05000000074505806 to 0.05000000074505806; Lateral chromatic aberration: red scales out and blue in by this fraction
- `contrast`: number; default 1.0; range 0.25 to 4.0; Contrast: power about mid grey 0.18
- `exposure`: number; default 0.0; range -20.0 to 20.0; Exposure in stops
- `highlights`: number; default 0.0; range -1.0 to 1.0; Highlights, up to 1.25 stops on tones 2.5 to 3 stops over mid grey
- `saturation`: number; default 1.0; range 0.0 to 4.0; Saturation about ACEScg luminance
- `shadows`: number; default 0.0; range -1.0 to 1.0; Shadows, up to 1.25 stops on tones 2.5 to 4 stops under mid grey
- `sharpen`: number; default 0.0; range 0.0 to 4.0; Sharpening amount (0 is off)
- `sharpen_radius`: number; default 1.0; range 0.30000001192092896 to 10.0; Sharpening radius in pixels
- `temperature`: number; default 6000.0; range 1667.0 to 25000.0; White balance: kelvin of the white that becomes neutral (6000 is the ACES white)
- `tint`: number; default 0.0; range -100.0 to 100.0; White balance tint; positive turns the picture magenta
- `tone_map`: value; default "neutral"; Display transform: Khronos PBR Neutral, AgX, ACES 1.3 sRGB, clipped sRGB, raw, or an OpenColorIO display and view
- `vignette`: number; default 0.0; range 0.0 to 0.949999988079071; Vignette: light lost in the corners (0 is off)
- `vignette_roundness`: number; default 1.0; range 0.0 to 1.0; Vignette roundness: 0 follows the frame, 1 is circular
- `whites`: number; default 0.0; range -1.0 to 1.0; Whites, up to 1.25 stops on tones from 3 stops over mid grey

## render.set_settings

Change resolution, samples, bounces, seed and denoising.

- `values`: object; required; Only the fields to change; fields ao_distance, denoise, denoising, height, max_bounces, passes, samples, seed, width

## units.set_display

Change the unit lengths are shown in; nothing moves.

- `unit`: string (unspecified | mm | cm | m | in | ft); required; Display unit

## document.set_info

Change document metadata (name, author, description).

- `values`: object; required; Only the fields to change; fields author, description, name, writer

## app.version

Engine, format and catalogue versions.

- no parameters

Note: read-only.

## app.catalogue

This catalogue, as JSON.

- no parameters

Note: read-only.

## scene.summary

The document tree with ids as decimal strings, cameras, environment, ground, image style, render settings, selection, history and the dirty flag; content_revision moves on every document change except camera moves.

- no parameters

Note: read-only.

## selection.set

Select nodes (replace, add, toggle or remove); ids as numbers or decimal strings.

- `ids`: array of ['string', 'integer']; required; Node ids (decimal strings or numbers)
- `level`: string (part | group | material); Selection level
- `mode`: string (replace | add | toggle | remove); default "replace"

## selection.clear

Clear the selection.

- no parameters

## history.undo

Undo the last step.

- no parameters

## history.redo

Redo the next step.

- no parameters

## history.begin_group

Start a group: everything until history.end_group undoes as one step.

- `label`: string; Label shown in the history

## history.end_group

Close the innermost group.

- no parameters

## history.abandon_group

Revert everything since the innermost group began and close it.

- no parameters

## history.barrier

End merging of continuous edits (call when a drag ends).

- no parameters

## camera.frame

Move the active camera so every visible part fits the view, keeping its direction.

- `margin`: number; default 1.1; Extra room around the parts

## file.new

Start a new document, empty or from a template (empty-studio, product-white, studio-light, studio-dark, spheres, turntable, daylight, sample).

- `path`: string; Where the project will be saved (not written now)
- `template`: string; empty-studio, product-white, studio-light, studio-dark, dark-studio, spheres, turntable, daylight or sample
- `title`: string; Document name

## file.open

Open a .fshot project, or a model file as a new document with the file.import options (camera framed).

- `cad_quality`: value; Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean; default false; Move the model's footprint centre to the origin
- `merge`: boolean; default false; Put everything the file holds under one group
- `name`: string; Name for the imported group (the original file name)
- `options`: object; Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here); fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group
- `path`: string; required; A .fshot project, or a model file (glb, gltf, obj, stl, ply, 3mf, fbx, step, stp, iges, igs) opened as a new document; the other options apply to a model only
- `stand_on_floor`: boolean; default true; Lift the model so its lowest point rests at height 0
- `units`: string (auto | mm | cm | m | in | ft); Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: string (auto | y | z); Axis that points up in the file; auto takes what the file declares, else y

## file.save

Save the document as .fshot to path, or to its own path.

- `path`: string; Target .fshot; the document's own path when absent

## file.import

Import a model (glb, gltf, obj, stl, ply, 3mf, fbx, step, iges) with clean-up as one undoable step; units, up_axis, stand_on_floor, center, merge and cad_quality are optional, and every node made carries source.path and source.node metadata.

- `cad_quality`: value; Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean; default false; Move the model's footprint centre to the origin
- `frame`: boolean; Frame the camera on the result (default: only when the document had no parts)
- `merge`: boolean; default false; Put everything the file holds under one group
- `name`: string; Name for the imported group (the original file name)
- `options`: object; Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here); fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group
- `path`: string; required; Model file: glb, gltf, obj, stl, ply, 3mf, fbx, or step, stp, iges, igs through the CAD worker
- `stand_on_floor`: boolean; default true; Lift the model so its lowest point rests at height 0
- `units`: string (auto | mm | cm | m | in | ft); Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: string (auto | y | z); Axis that points up in the file; auto takes what the file declares, else y

## file.close

Close the document, leaving an empty one, and stop rendering.

- no parameters

## file.export_image

Write the latest progressive frame to png, hdr or exr.

- `denoise`: boolean; Denoise first
- `format`: string (png | hdr | exr); File format; from the extension when absent
- `path`: string; required; Target file

## file.export_model

Write the visible document as a binary glTF (.glb).

- `path`: string; required; Target .glb

## file.snapshot

The whole current document as .fshot bytes in fshot_b64 (embedded textures included, no preview picture); the path, history and dirty flag are untouched. The window's engine loads it to mirror the service exactly.

- no parameters

Note: read-only.

## render.start

Start progressive rendering in the background (preview size and sample target optional).

- `height`: integer; range 1 to inf; Preview height in pixels
- `preview`: boolean; Preview render (size from the window)
- `samples`: integer; range 1 to inf; Sample target; the document's when absent
- `width`: integer; range 1 to inf; Preview width in pixels; the document width when absent

## render.status

State, samples done, target and size of the background render; job moves whenever the film restarts from nothing, and the counters always belong to that job.

- no parameters

Note: read-only.

## render.frame

The latest developed frame of the current job as png_base64, optionally denoised; png_base64 is null until the job has a frame (job says which job).

- `denoise`: boolean; Denoise the frame (does not touch accumulation)

Note: read-only.

## render.stop

Stop the background render, keeping its samples.

- no parameters

## render.still

Render the document to a file at full settings and wait for it (png, hdr or exr, the beauty only). For passes, psd, tiff or jpeg, or to keep working while it renders, use render.queue_add.

- `denoise`: boolean; Denoise; the document's setting when absent
- `exposure`: number; Exposure in stops
- `format`: string (png | hdr | exr); File format; from the extension when absent
- `height`: integer; range 1 to inf; Height
- `path`: string; required; Target file: .png, .hdr or .exr
- `samples`: integer; range 1 to inf; Samples per pixel
- `seed`: integer; range 0 to inf; Sampler seed
- `threads`: integer; range 0 to inf; Worker threads (0 = all cores)
- `tone_map`: value; Display transform for this render only; the document's when absent
- `transparent`: boolean; Transparent background
- `width`: integer; range 1 to inf; Width; the document's when absent

## render.develop

Re-develop the current frame (after an image style change); keeps samples.

- no parameters

## file.recover_list

Sessions that ended without closing (a crash) and can be recovered from their journal: {sessions: [{session, project, app_version, started_ms, modified_ms, commands}], journal}.

- no parameters

Note: read-only.

## file.recover

Rebuild a crashed session's document and undo history from its journal (or its newest snapshot), make it the current document, and delete the crashed session's folder.

- `session`: string; required; Session id from file.recover_list

## render.interaction

Tell the engine whether the camera is moving: while active the preview adds 1-sample passes at reduced resolution (regime moving), then refines and settles at full resolution. Returns render.status.

- `active`: boolean; required; True while the camera is being moved, false when it stops

## render.devices

Render engines this machine offers: {devices: [{id, name, kind, backend, ray_query, available, reason?}], current, active}. current is the selected device, active the one drawing now.

- no parameters

Note: read-only.

## render.set_device

Choose the engine for preview and final renders by id (cpu, gpu for the best adapter, gpu:<n>) for this session only, never saved in the project. A GPU that is unavailable, refuses the scene or fails falls back to the CPU with a note (also in render.status and render.still); a failed device is not retried this session.

- `id`: string; required; Device id from render.devices: cpu, gpu (the best adapter) or gpu:<n>

## render.region

Limit progressive passes and convergence statistics (samples, min and max samples, converged fraction) to a rectangle given as fractions of the image, or clear it with clear: true; samples are kept and the whole picture is still developed. The region stays for the session and follows device changes. GPU devices apply it; the CPU path tracer answers with region_note (not supported on this device yet) and keeps rendering the whole image. Returns render.status with applied.

- `clear`: boolean; Remove the region: passes cover the whole image again
- `height`: number; range 0 to 1; Height as a fraction of the image height
- `width`: number; range 0 to 1; Width as a fraction of the image width
- `x`: number; range 0 to 1; Left edge as a fraction of the image width
- `y`: number; range 0 to 1; Top edge as a fraction of the image height

## render.viewport

Viewport preferences for this session: quality (smooth, balanced, sharp) or budget_ms sets the time an interaction pass aims at (16, 33, 66 ms); adaptive turns adaptive sampling on or off while refining. Returns render.status.

- `adaptive`: boolean; Adaptive sampling while refining at full resolution
- `budget_ms`: number; range 5 to 1000; Interaction time budget in milliseconds (overrides quality)
- `quality`: string (smooth | balanced | sharp); Interaction time budget: smooth 16 ms, balanced 33 ms, sharp 66 ms

## view.bounds

World-space bounds {min, max, center, radius} of the visible parts under the given nodes, or of every visible part.

- `nodes`: array of ['string', 'integer']; Node ids (decimal strings or numbers)

Note: read-only.

## view.pick

The visible part under a viewport pixel through the active camera: {node, distance, point, normal, locked}; node is null on a miss. Locked parts are picked and report locked true.

- `height`: number; required; range 1 to inf; Viewport height in pixels
- `width`: number; required; range 1 to inf; Viewport width in pixels
- `x`: number; required; Viewport x in pixels from the left edge
- `y`: number; required; Viewport y in pixels from the top edge

Note: read-only.

## scene.meshes

Raster view of the scene: meshes {key, vertices, triangles, revision} and every part as an instance {node, mesh, world (16 numbers, row-major), material, color (display sRGB), metalness, roughness, material_params {base_color, metalness, roughness}, visible, selected}, with a revision that moves only when geometry, transforms, visibility, selection, assignments or part colours change.

- no parameters

Note: read-only.

## scene.mesh_data

One mesh's geometry as base64 little-endian arrays: positions_b64 and normals_b64 (f32 xyz) and indices_b64 (u32); the service serves the same bytes as GET /api/engine/mesh/{key}.

- `key`: ['string', 'integer']; required; Mesh key from scene.meshes

Note: read-only.

## view.frame

Move the active camera, keeping its view direction, so the given nodes (or every visible part) fill the given fraction of the view; one undo step that never merges with camera drags. Returns the camera.

- `fill`: number; default 0.8; range 0.05 to 1; Fraction of the shorter side of the view the framed parts take
- `height`: number; range 1 to inf; Viewport height in pixels (aspect only)
- `nodes`: array of ['string', 'integer']; Node ids (decimal strings or numbers)
- `width`: number; range 1 to inf; Viewport width in pixels (aspect only); the document's when absent

## import.probe

Read a model file without changing the document: {format, units_declared, units_guess, unit_guessed, up_axis, bounds: {min, max, size} in file units and size_m (the size in metres at units_guess), triangles, meshes, nodes, materials, textures, images_in_file (images stored inside the model), texture_slots, warnings}.

- `path`: string; required; Model file to read
- `worker`: boolean; default true; STEP and IGES: also open the file with the CAD worker (bodies, groups, colours, size; a few seconds); false answers from the file's header alone

Note: read-only.

## import.start

Start importing a model in the background with the file.import options and return {job}; the read and clean-up run on a worker, and the document changes (one undo step) on the first engine call after the worker finishes. Follow it with import.status.

- `cad_quality`: value; Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean; default false; Move the model's footprint centre to the origin
- `frame`: boolean; Frame the camera on the result (default: only when the document had no parts)
- `merge`: boolean; default false; Put everything the file holds under one group
- `name`: string; Name for the imported group (the original file name)
- `options`: object; Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here); fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group
- `path`: string; required; Model file: glb, gltf, obj, stl, ply, 3mf, fbx, or step, stp, iges, igs through the CAD worker
- `stand_on_floor`: boolean; default true; Lift the model so its lowest point rests at height 0
- `units`: string (auto | mm | cm | m | in | ft); Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: string (auto | y | z); Axis that points up in the file; auto takes what the file declares, else y

## import.status

An import job's progress: {job, state (running, done, failed, cancelled, or stale when the document was replaced while it ran and nothing was applied), stage (reading, validating, welding, normals, instancing, placing, converting, then waiting while a history group is open, done), fraction (0 to 1 over the whole import), path, seconds, result (the file.import reply) when done, error {message, code} when failed}; without job, {jobs: [...]} for every job of this session.

- `job`: ['integer', 'string']; Job id from import.start

Note: read-only.

## import.cancel

Cancel a running import job; the document stays exactly as it was. Answers the job's status with cancelled true when it was still running.

- `job`: ['integer', 'string']; required; Job id from import.start

## file.reimport

Read the source files of the given imported nodes again (every imported node when none): parts match by source.node, then by unique name, then by identical shape; matched parts keep their materials and transforms and take the new shape, new parts are added, parts gone from the file are hidden (marked source.missing), all as one undo step. Answers {matched, added, hidden, updated, files: [{path, matched, added, hidden, updated, warnings, report (the clean-up report of the re-read), error?}]}.

- `nodes`: array of ['string', 'integer']; Imported nodes (or groups holding them) whose files to read again; every imported node when absent

## cad.status

Whether the CAD worker that opens STEP and IGES files is installed, where, and which release; probe starts it once to check.

- `probe`: boolean; Start the worker and ask its version (takes a few seconds)

Note: read-only.

## scene.retessellate

Rebuild the meshes of CAD parts from their kept STEP or IGES source at a new quality; each part keeps its id, name, placement, material, visibility and selection (scene.set_part_mesh); one undo step.

- `nodes`: array of ['string', 'integer']; Parts or groups whose CAD parts are rebuilt; every CAD part when absent
- `quality`: value; required; Tessellation of STEP and IGES surfaces: a preset, or chord (fraction of the model's diagonal) and angle (degrees)

## cad.parts

Parts imported from STEP or IGES files, with their kept source, original path, quality, unit and up axis; nodes limits the answer to the parts under those nodes.

- `nodes`: array of ['string', 'integer']; Parts or groups to look under; every part when absent

Note: read-only.

## handoff.inspect

Tell what a file or folder another Form app wrote is (a GoF folder from FormSculpt or FormFabric, a FormSurface export folder of maps, a FormCAD, FormSculpt or FormFabric model) and what it holds, without changing the document.

- `item`: ['string', 'integer']; For a GoF folder: the entry's file name, id or name; the newest entry meant for FormShot (target any or formshot) when omitted.
- `path`: string; required; Absolute path of the file or folder: a GoF folder (holding gof.json), a FormSurface export folder or one of its files, or a model file.
- `read`: boolean; default true; Read the model too, to count meshes, triangles, materials and textures.

Note: read-only.

## handoff.open

Open what another Form app handed over, as a new document or added to the current one as one undo step; every node that arrives records source.app, source.path and source.node in its metadata, and FormSurface's maps arrive as texture references by role and colour space.

- `as`: string (new | add); default "add"; new replaces the document with a new one holding the hand-off; add puts it into the current document as one undo step.
- `frame`: boolean; Frame the camera on the scene afterwards; by default when the document had no parts before, or for a new document.
- `item`: ['string', 'integer']; For a GoF folder: the entry's file name, id or name; the newest entry meant for FormShot (target any or formshot) when omitted.
- `path`: string; required; Absolute path of the file or folder: a GoF folder (holding gof.json), a FormSurface export folder or one of its files, or a model file.

## material.types

The material types (id, name, category, default parameters, the parameters each page shows with ranges and units, preset graph) and the measured metal colours.

- no parameters

Note: read-only.

## material.node_kinds

Material graph node kinds with their input and output sockets, defaults and settings, and the material inputs slots and graph outputs may drive.

- no parameters

Note: read-only.

## material.program

A material's compiled program: whether it is constant, the instructions, constants, outputs, textures it samples and its encoded size.

- `key`: integer; range 1 to inf; Material (alias: material)
- `material`: integer; range 1 to inf; Same as key

Note: read-only.

## material.preview_maps

Small base colour, roughness, metalness and normal maps of a material baked in uv space by the CPU interpreter (base64 PNG), for the window's raster material view.

- `key`: integer; range 1 to inf; Material (alias: material)
- `material`: integer; range 1 to inf; Same as key
- `size`: integer; default 128; range 16 to 512; Map width and height in pixels

Note: read-only.

## material.get

One material's full JSON (name, type, params, texture keys, slots, graph, labels), the document's texture references by key, and a summary of its compiled program.

- `key`: integer; range 1 to inf; Material (alias: material)
- `material`: integer; range 1 to inf; Same as key

Note: read-only.

## material.labels

A material's labels in print order, each with its image path and pixel size (null when unknown), for the window's label list.

- `key`: integer; range 1 to inf; Material (alias: material)
- `material`: integer; range 1 to inf; Same as key

Note: read-only.

## library.list

List material library presets by shelf (all, favorites, recent, user), category and search words, ranked when searching, with category counts and library warnings.

- `category`: string; Category name (Metal) or folder (metal), any case
- `limit`: integer; range 1 to inf; At most this many presets
- `offset`: integer; default 0; range 0 to inf; Skip this many presets first
- `query`: string; Words matched against name, tags, category and type, case- and accent-insensitive; results ranked
- `shelf`: string (all | favorites | recent | user); default "all"; all, favorites, recent (most recent first) or user (the user's own presets)

Note: read-only.

## library.get

One library preset: its file, its source and the material applying it would make.

- `id`: string; required; Preset id (metal/gold-polished, user/my-red)

Note: read-only.

## library.favorite

Mark or unmark a library preset as a favourite (kept in the user's library state).

- `id`: string; required; Preset id
- `on`: boolean; default true; true marks it a favourite, false unmarks it

## library.recent

The library presets applied most recently, newest first.

- no parameters

Note: read-only.

## library.apply

Apply a library preset to parts as one undo step: builds its material (or reuses an identical one) and assigns it to the parts the scope reaches (part, group or same_material).

- `id`: string; required; Preset id
- `nodes`: array of ['integer', 'string']; required; Node ids the preset is dropped on (parts or groups)
- `scope`: string (part | group | same_material); default "part"; part: the parts in the given nodes; group: every part of their parent group; same_material: every part wearing the same material as a given part

## library.save

Save a document material as one of the user's own library presets (user/<slug>).

- `category`: string (Metal | Plastic | Glass | Paint | Rubber | Fabric | Wood | Stone | Ceramic | Liquid | Gem | Emissive); required; Library category
- `material`: integer; required; range 1 to inf; Material key of the document material to save
- `name`: string; Preset name (the material's name when absent)

## library.remove

Delete one of the user's own library presets; built-in presets cannot be removed.

- `id`: string; required; Id of one of the user's own presets (user/...)

## library.thumbnail

A preset's thumbnail (the material ball under the studio, CPU path traced, cached as PNG by preset hash and size); a missing one is queued on a background worker.

- `id`: string; required; Preset id
- `inline`: boolean; default false; Add the PNG as base64 when it is ready
- `retry`: boolean; default false; Queue again a thumbnail whose render failed
- `size`: integer; default 128; range 64 to 512; Width and height in pixels
- `timeout`: integer; default 120; range 1 to 600; Seconds to wait at most
- `wait`: boolean; default false; Wait for a missing thumbnail to be rendered (otherwise it is queued and the reply says queued)

Note: read-only.

## library.thumbnails

Queue the thumbnails of several presets on the background worker, in the order given, and report each one's state.

- `ids`: array of string; required; Preset ids, most wanted first
- `size`: integer; default 128; range 64 to 512; Width and height in pixels

Note: read-only.

## light.ies_info

Read an IES (LM-63) file and report its edition, keywords, tilt, photometric type, angle ranges, symmetry, peak candela and lumens (optionally the resampled table); without a file, list the document's profiles and whether each loads.

- `path`: string; An .ies file (relative paths start at the document's folder); fshot: members are read from the project. Without path and texture, the document's profiles are listed with their load status
- `table`: boolean; default false; Include the resampled table's values (361 per row)
- `texture`: ['integer', 'string']; A document texture holding an .ies file, instead of path

Note: read-only.

## light.load_ies

Check an IES file, keep it inside the project and give a point or spot light that profile, as one undo step.

- `id`: ['integer', 'string']; required; Point or spot light node
- `intensity`: string (power | file); Strength from the light's power or from the file's candela
- `multiplier`: number; range 0 to inf; Intensity multiplier (default 1, or the light's current one)
- `path`: string; required; The .ies file; it is checked, then kept inside the project
- `rotation`: number; Turn about the light's axis in radians

## environment.load_image

Keep a picture inside the project and make it the backplate or the background image, as one undo step.

- `colour_space`: string (srgb | linear | acescg | data); Colour space; by default linear for .hdr and .exr, else sRGB
- `path`: string; required; A PNG, JPEG, Radiance HDR or OpenEXR file; it is kept inside the project
- `role`: string (backplate | background); required; The backplate (placed in the frame) or the background image (equirectangular)
- `values`: object; Fields of the picture to set as well (fit, intensity, enabled, rotation, reflections)

## studio.list

The studio presets: the built-in ones from the app's library, then the user's own from the user library's studios folder, each with its id, name, description, lights, environment, views, image style, the file path studio.apply takes, and valid plus error (a preset that does not validate is listed with its error).

- no parameters

Note: read-only.

## studio.apply

Apply a studio preset (an object or a preset file) to the document as one undo step; see studio.apply_preset for the options.

- `centre`: boolean; default false; Override the preset: centre the product
- `front`: string (+z | -z | +x | -x); Override the preset's front axis
- `keep_cameras`: boolean; default false; Add the preset's cameras after the document's
- `keep_lights`: boolean; default false; Keep earlier studios' light groups
- `nodes`: array of ['integer', 'string']; The product: these nodes' parts (default every visible part)
- `preset`: value; required; A preset object, or the path of a preset file
- `stand`: boolean; default false; Override the preset: stand the product on the ground

## studio.capture

The current lights, environment, ground, cameras, image style and render settings as a studio preset normalised to the product's radius, with notes on what was left out; with path, also written as a preset file. The document is not changed.

- `name`: string; Name of the captured preset
- `nodes`: array of ['integer', 'string']; The product: these nodes' parts (default every visible part)
- `path`: string; Also write the preset as a JSON file here (relative paths start at the document's folder)

## camera.pick_focus

Focus the active camera on the part under an image point (fractions 0..1 of the rendered image): traces the pinhole ray the viewport picks with and sets focus_distance to the hit's depth along the view axis, as one undo step. Answers the distance and the part, or ok false with a reason when nothing is there.

- `x`: number; required; range 0 to 1; Image point across, 0 at the left edge, 1 at the right
- `y`: number; required; range 0 to 1; Image point down, 0 at the top edge, 1 at the bottom

## camera.get

One saved camera with every lens field (defaults included) and what follows from them at the document's aspect: whether the projection has a lens, whether depth of field is active, the aperture radius, the focus distance in force and the angles the picture covers.

- `index`: integer; range 0 to inf; Camera index; the active camera when absent

Note: read-only.

## camera.lens_kinds

The projections a camera can use with the settings each one reads and whether depth of field applies, the fisheye mappings and crops, the aperture shapes and the ranges of every lens field.

- no parameters

Note: read-only.

## image.display_transforms

The built-in display transforms (name, label, description, source), whether OpenColorIO configs can be read, and the current image style with its display transform; current_error says why an OpenColorIO choice cannot be built (the picture then shows PBR Neutral, named in shown).

- no parameters

Note: read-only.

## image.ocio_info

An OpenColorIO config's displays with their views and defaults, looks, colour spaces and its ACEScg space, for choosing an ocio display transform; each display lists the views this engine can show (shown_views) and why the others are refused (refused_views, view to reason).

- `path`: string; Path of a config.ocio file; the current style's config when absent

Note: read-only.

## render.passes

The render passes the engine can write beside the beauty (name, class, channels, whether it is scene-linear, how it is sampled, description), which of them the document asks for, and the occlusion distance. Ask for passes with render.set_settings values.passes (a list of pass names or the group names all, light, data, id and cryptomatte).

- no parameters

Note: read-only.

## render.queue_add

Queue a final render of the current document (as it is now) or of a saved project: camera (index, name, active or all), size, samples, passes, denoise, device, output folder, file name template and format (one multi-layer exr, one layered psd, or one png, jpeg or tiff per pass). Jobs render one at a time in the background while the viewport keeps working; files appear only when complete. Answers the new jobs and the queue.

- `alpha`: boolean; Write an alpha channel with the beauty; on for a transparent background when absent (never in jpeg)
- `ao_distance`: number; range -inf to 1000; Reach of the ambient_occlusion pass in metres
- `camera`: value; Camera index, camera name, active (the default: the document's camera as it is now) or all (one job per camera)
- `compression`: string; exr: none, zips, zip (default), piz; tiff: none, deflate (default); psd: raw, rle, zip (default)
- `denoise`: boolean; Denoise the beauty with the document's render.denoising (denoiser, quality_final, strength); the document's render.denoise when absent
- `depth`: integer (8 | 16); default 8; Bits per channel of png, psd and integer tiff
- `device`: string; cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent. A GPU that cannot render the scene falls back to the CPU with a note.
- `float`: boolean; tiff only: 32-bit float scene-linear instead of display-referred integers
- `folder`: string; required; Absolute output folder; created when missing. The engine writes nowhere else.
- `format`: string (exr | psd | png | jpeg | tiff); default "png"; exr: one multi-layer OpenEXR (scene-linear ACEScg); psd: one layered Photoshop file; png, jpeg, tiff: one file per pass
- `frame`: integer; default 1; range 0 to inf; Value of the {frame} token (4 digits)
- `height`: integer; range 1 to 16384; Output height; the document's when absent
- `label`: string; Free text shown in the list
- `name`: string; File name template without extension; tokens {project} {camera} {pass} {date} {time} {frame} {job} {width} {height} {samples}; default {project}_{camera}_{pass}
- `overwrite`: boolean; Replace existing files; otherwise _2, _3, ... is added
- `passes`: array of string; Passes written beside the beauty (names or groups); the document's render.passes when absent
- `precision`: string (half | float); default "half"; exr colour precision (depth, position, ids and Cryptomatte are always float)
- `project`: string; Path of a saved .fshot project to render instead of the current document (read when the job starts)
- `quality`: integer; range 1 to 100; jpeg quality (default 90)
- `samples`: integer; range 1 to 1048576; Samples per pixel; the document's when absent
- `seed`: integer; range 0 to inf; Sampler seed; the document's when absent
- `transparent`: boolean; Transparent background; the document's background when absent
- `width`: integer; range 1 to 16384; Output width; the document's when absent

## render.queue_list

The render queue in run order: each job's state (queued, running, writing, done, failed, cancelled), progress, samples, device, files written and error, whether the queue is paused, and a revision that moves on every change (poll this for progress).

- no parameters

Note: read-only.

## render.queue_cancel

Cancel a queued job, or stop a running one between tiles; nothing is left under a final file name. Answers the job.

- `id`: integer; required; range 1 to inf; Job id from render.queue_list

## render.queue_remove

Remove a job from the queue (a running job is cancelled first). Answers the queue.

- `id`: integer; required; range 1 to inf; Job id from render.queue_list

## render.queue_move

Move a queued job to another position in the run order. Answers the queue.

- `id`: integer; required; range 1 to inf; Job id from render.queue_list
- `index`: integer; required; range 0 to inf; New position in the list (clamped)

## render.queue_clear

Remove every done, failed and cancelled job from the queue. Answers the queue.

- no parameters

## render.queue_pause

Hold new jobs back (paused true; the running job finishes) or let the queue run again. Answers the queue.

- `paused`: boolean; required; True holds new jobs back; the running job finishes

## render.output_formats

The output formats of render.queue_add with their options and defaults, the file name tokens, the default name template and the pass names.

- no parameters

Note: read-only.

## render.output_thumbnail

A small PNG (png_base64) of a finished output file (png, jpeg, single-part exr, psd composite, tiff first page), scene-linear files shown with the sRGB curve.

- `path`: string; required; Absolute path of a finished output file (png, jpeg, exr, psd, tiff)
- `size`: integer; default 256; range 16 to 1024; Longest side of the thumbnail

Note: read-only.

## denoise.status

Which denoiser denoised developments use (own or Open Image Denoise) at which quality and strength, and what the last denoise did: the denoiser asked for, the one that ran, its time, and why the own denoiser ran when Open Image Denoise was asked for.

- no parameters

Note: read-only.

## denoise.oidn_status

Whether Intel Open Image Denoise is installed, where and which release; probe loads it once and reports its version and devices. The library is fetched by the service or ./formshot oidn, never by the engine.

- `probe`: boolean; Load the library and make its device to report the version and devices

Note: read-only.

## denoise.oidn_device

Choose the device Open Image Denoise runs on for this engine session: cpu (the default) or gpu, which is used only when the library reports a GPU and it passes a small test, else the CPU with a note. Answers denoise.oidn_status.

- `device`: string (cpu | gpu); required; cpu or gpu

## denoise.oidn_release

Free Open Image Denoise's device and the filters it keeps per picture size (their memory stays held for the session otherwise); the next denoise makes them again. Answers denoise.oidn_status.

- no parameters

## node.set_visible

Same as scene.set_visible ({id, visible} -> {ids: [id], visible}).

- `id`: ['string', 'integer']; required; Node id
- `visible`: boolean; required; Visibility

## node.set_locked

Same as scene.set_locked ({id, locked} -> {ids: [id], locked}).

- `id`: ['string', 'integer']; required; Node id
- `locked`: boolean; required; Lock

## node.rename

Same as scene.rename ({id, name} unchanged).

- `id`: ['string', 'integer']; required; Node id
- `name`: string; required; New name

## node.remove

Same as scene.remove ({id} or {ids} -> {ids}).

- `id`: ['string', 'integer']; Node id
- `ids`: array of ['string', 'integer']; Node ids (decimal strings or numbers)

## document.new

Same as file.new ({path?, title?, template?} unchanged).

- `path`: string; Where the project will be saved (not written now)
- `template`: string; empty-studio, product-white, studio-light, studio-dark, dark-studio, spheres, turntable, daylight or sample
- `title`: string; Document name

## document.open

Same as file.open ({path} unchanged).

- `cad_quality`: value; Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean; default false; Move the model's footprint centre to the origin
- `merge`: boolean; default false; Put everything the file holds under one group
- `name`: string; Name for the imported group (the original file name)
- `options`: object; Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here); fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group
- `path`: string; required; A .fshot project, or a model file (glb, gltf, obj, stl, ply, 3mf, fbx, step, stp, iges, igs) opened as a new document; the other options apply to a model only
- `stand_on_floor`: boolean; default true; Lift the model so its lowest point rests at height 0
- `units`: string (auto | mm | cm | m | in | ft); Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: string (auto | y | z); Axis that points up in the file; auto takes what the file declares, else y

## document.import

Same as file.import ({path, name?, options?} unchanged).

- `cad_quality`: value; Tessellation quality for CAD files (STEP, IGES): a preset or {chord, angle}
- `center`: boolean; default false; Move the model's footprint centre to the origin
- `frame`: boolean; Frame the camera on the result (default: only when the document had no parts)
- `merge`: boolean; default false; Put everything the file holds under one group
- `name`: string; Name for the imported group (the original file name)
- `options`: object; Clean-up details (the top-level units, up_axis, stand_on_floor and center win over unit, up_axis, stand_on_floor and centre here); fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group
- `path`: string; required; Model file: glb, gltf, obj, stl, ply, 3mf, fbx, or step, stp, iges, igs through the CAD worker
- `stand_on_floor`: boolean; default true; Lift the model so its lowest point rests at height 0
- `units`: string (auto | mm | cm | m | in | ft); Unit the file is in; auto takes what the file declares, else a guess from its size
- `up_axis`: string (auto | y | z); Axis that points up in the file; auto takes what the file declares, else y

## document.save

Same as file.save ({path?} unchanged).

- `path`: string; Target .fshot; the document's own path when absent

## document.close

Same as file.close ({} unchanged).

- no parameters

## undo

Same as history.undo ({}).

- no parameters

## redo

Same as history.redo ({}).

- no parameters
