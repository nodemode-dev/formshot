# formshot tools

Generated from the engine's command catalogue (formshot 0.4.0) by `./formshot agents sync`; do not edit by hand.

## Contents

- Scene: `scene.add_group`, `scene.add_part`, `scene.add_primitive`, `scene.add_light`, `scene.add_cutaway`, `scene.remove`, `scene.rename`, `scene.set_transform`, `scene.set_visible`, `scene.set_locked`, `scene.set_ray_visibility`, `scene.set_part_colour`, `scene.set_metadata`, `scene.set_pivot`, `scene.set_light`, `scene.set_cutaway`, `scene.reparent`, `scene.duplicate`, `scene.import`, `scene.summary`, `scene.meshes`, `scene.mesh_data`
- Mesh: `mesh.add`, `mesh.remove`
- Materials: `material.create`, `material.set_params`, `material.set_type`, `material.assign`, `material.rename`, `material.remove`
- Texture: `texture.add`, `texture.remove`
- Cameras: `camera.add`, `camera.set`, `camera.set_active`, `camera.remove`, `camera.frame`
- Environment: `environment.set`
- Ground: `ground.set`
- Image: `image.set_style`
- Rendering: `render.set_settings`, `render.start`, `render.status`, `render.frame`, `render.stop`, `render.still`, `render.develop`, `render.interaction`, `render.devices`, `render.set_device`, `render.region`, `render.viewport`
- Units: `units.set_display`
- Document: `document.set_info`, `document.new`, `document.open`, `document.import`, `document.save`, `document.close`
- App: `app.version`, `app.catalogue`
- Selection: `selection.set`, `selection.clear`
- History: `history.undo`, `history.redo`, `history.begin_group`, `history.end_group`, `history.abandon_group`, `history.barrier`
- Files: `file.new`, `file.open`, `file.save`, `file.import`, `file.close`, `file.export_image`, `file.export_model`, `file.snapshot`, `file.recover_list`, `file.recover`
- Viewing: `view.bounds`, `view.pick`, `view.frame`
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
- `light`: object; Light settings; fields camera, colour, diffuse, power, shadows, shape, specular, two_sided, unit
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

## scene.set_light

Change a light node's settings; give only the fields to change.

- `id`: integer; required; range 1 to inf; Node
- `values`: object; required; Only the fields to change; fields camera, colour, diffuse, power, shadows, shape, specular, two_sided, unit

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

Create a material.

- `key`: integer; range 1 to inf; Key; allocated when absent
- `material`: object; fields name, params, textures, type_id

## material.set_params

Change a material's surface parameters; give only the fields to change.

- `key`: integer; required; range 1 to inf; Material
- `values`: object; required; Only the parameters to change; fields base_color, base_diffuse_roughness, base_metalness, base_weight, coat_color, coat_darkening, coat_ior, coat_roughness, coat_weight, emission_color, emission_luminance, fuzz_color, fuzz_roughness, fuzz_weight, geometry_opacity, geometry_thin_walled, specular_color, specular_ior, specular_roughness, specular_roughness_anisotropy, specular_weight, subsurface_color, subsurface_radius, subsurface_radius_scale, subsurface_weight, thin_film_ior, thin_film_thickness, thin_film_weight, transmission_color, transmission_depth, transmission_dispersion_abbe_number, transmission_dispersion_scale, transmission_weight

## material.set_type

Change a material's catalogue type id.

- `key`: integer; required; range 1 to inf; Material
- `type_id`: string; required; Catalogue type id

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
- `camera`: object; fields depth_of_field, f_number, focal_length_mm, focus_distance, name, ortho_height, position, projection, sensor_width_mm, target, up
- `index`: integer; range 0 to inf; Position in the list

## camera.set

Change a saved camera; give only the fields to change.

- `index`: integer; required; range 0 to inf; Camera index
- `values`: object; required; Only the fields to change; fields depth_of_field, f_number, focal_length_mm, focus_distance, name, ortho_height, position, projection, sensor_width_mm, target, up

## camera.set_active

Choose the camera that renders.

- `index`: integer; required; range 0 to inf; Camera index

## camera.remove

Remove a saved camera (the last one cannot be removed).

- `index`: integer; required; range 0 to inf; Camera index

## environment.set

Change the environment (sky or HDRI, rotation, brightness, background); give only the fields to change.

- `values`: object; required; Only the fields to change; fields background, background_colour, brightness, rotation, source

## ground.set

Change the ground (shadow catcher, reflection, roughness, height).

- `values`: object; required; Only the fields to change; fields height, reflection, roughness, shadow_catcher

## image.set_style

Change exposure and tone mapping; only re-develops the image.

- `values`: object; required; Only the fields to change; fields exposure, tone_map

## render.set_settings

Change resolution, samples, bounces, seed and denoising.

- `values`: object; required; Only the fields to change; fields denoise, height, max_bounces, samples, seed, width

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

Open a .fshot project, or a model file as a new document.

- `path`: string; required; A .fshot project or a model file

## file.save

Save the document as .fshot to path, or to its own path.

- `path`: string; Target .fshot; the document's own path when absent

## file.import

Import a model (glb, gltf, obj, stl, ply) with clean-up as one undoable step.

- `frame`: boolean; Frame the camera on the result (default: only when the document was empty)
- `name`: string; Name for the imported group (the original file name)
- `options`: object; fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group
- `path`: string; required; Model file: glb, gltf, obj, stl or ply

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

Render the document to a file at full settings and wait for it (png, hdr or exr).

- `denoise`: boolean; Denoise; the document's setting when absent
- `exposure`: number; Exposure in stops
- `format`: string (png | hdr | exr); File format; from the extension when absent
- `height`: integer; range 1 to inf; Height
- `path`: string; required; Target file: .png, .hdr or .exr
- `samples`: integer; range 1 to inf; Samples per pixel
- `seed`: integer; range 0 to inf; Sampler seed
- `threads`: integer; range 0 to inf; Worker threads (0 = all cores)
- `tone_map`: string (neutral | agx | aces | srgb | raw)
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

- `path`: string; required; A .fshot project or a model file

## document.import

Same as file.import ({path, name?, options?} unchanged).

- `frame`: boolean; Frame the camera on the result (default: only when the document was empty)
- `name`: string; Name for the imported group (the original file name)
- `options`: object; fields centre, detect_instances, generate_normals, smoothing_angle_deg, stand_on_floor, unit, up_axis, weld, wrap_in_group
- `path`: string; required; Model file: glb, gltf, obj, stl or ply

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
