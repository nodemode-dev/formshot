---
name: formshot-rendering
description: Set up, dress, light and render 3D product scenes in formshot, the 3D product renderer, by asking in plain language through its MCP server. Use whenever the person wants a product shot, a model placed on a studio floor, a material put on a part, a studio preset applied, a light, IES profile, sky or camera changed, exposure, colour grade or display transform (including OpenColorIO) adjusted, render size, samples, passes or denoising set, a step undone, a picture rendered or queued to files, shots, material variants, product configurations, measurements, a turntable, keyed animation or a movie, liquids and wax, spectral rendering, caustics or cutaways, and the formshot tools are available or the person mentions formshot. Covers reading the scene, the command names, partial updates, units and checking work. Also use when a formshot tool fails and the next step is unclear. Not for editing formshot's own source code (use formshot-harness for that).
---

# Rendering in formshot

formshot's engine holds one document on this computer: a tree of groups, parts, lights and cutaways over shared meshes and materials, with cameras, an environment, a ground, an image style and render settings. The tools are the engine's commands; the formshot window, when it is open, shows each change. Reading tools work with no window; a changing tool needs the person's yes, given once in the formshot window, and with no window open it is refused unless they allowed agents earlier. Every change is one undoable step. When the MCP server finds no running formshot it starts one without a window (headless): there no prompt is possible, so the person's setting decides (changes are allowed unless they chose to refuse), and files are read and written only in the projects folder, the temporary folder, the agent output folder (`~/.formshot/agent-output`, where a render or export with no path goes) and any folder the person added. A refusal that names those folders means the path is outside them.

Read the agent guide first, before the first change: call `formshot_guide` (or the engine command `help.guide`, or `formshot-engine guide` in a shell). With no page it lists the pages and with `{page}` it gives one with examples; `references/guide/` holds the same pages. Start with `index` and `rules`.

## Which tools you have

Outside agents get the `standard` MCP profile by default. In it you see the curated `formshot_*` tools (`formshot_scene`, `formshot_library_apply`, `formshot_studio_apply`, `formshot_camera_set`, `formshot_look`, `formshot_render`, `formshot_batch`, `formshot_undo` and the rest) and every read-only catalogue command as a dotted tool (`scene.summary`, `library.list`). Commands that change the scene are not dotted tools there: reach them through the `formshot_*` tool that fits, or through `formshot_run {name, args}`, which runs any catalogue command by name, and `formshot_batch {label, commands}`, which runs several as one undo step. A call to a dotted tool the profile does not list answers "No tool named ... in the standard MCP profile": use `formshot_run`. `formshot_command_help {name}` gives one command's schema; never guess a field. In this skill a command written as `material.assign {ids, material}` is run as `formshot_run {"name": "material.assign", "args": {"ids": [...], "material": 3}}` in the `standard` profile.

Other profiles: `full` (agent tabs in the window, or when the person sets it) lists every command as a dotted tool too, and `restricted` removes `formshot_run`, `formshot_import`, `formshot_save_as`, `formshot_export` and every path you would choose (renders go to the agent output folder). The person sets the default in Preferences > Agents and Scripting; a client can ask for a narrower one with the header `x-formshot-mcp-profile`, never a wider one.

`references/tools.md`, when present, is generated from the catalogue by `./formshot agents sync` and lists every command with its arguments; otherwise call `tools/list` and `formshot_command_help`. Never guess a command name: use the names the catalogue gives.

On Android, FormShot's MCP endpoint is inside the app (`/mcp` on the address its engine provider gives other Form apps signed with the same key); `./formshot mcp` and the stdio bridge are for computers only. Agents in Termux, and FormShot's own Chat through a language model provider, use the same tools. Files there live in FormShot's own storage, and tools that start other programs (CAD reading, Open Image Denoise, movies through ffmpeg, plugins, FormMaterials) say they are not available.

## Conventions

- Lengths are metres, Y is up, angles inside the engine are radians unless a field name says `_deg` or `_mm`.
- Colours are scene-linear ACEScg triples. A display hex colour such as `#d9d9d9` is sRGB; give it only where a field asks for hex.
- Ids are 64-bit document keys. Send them back exactly as the engine gave them (as decimal strings when they came as strings).
- Partial updates: `material.set_params`, `camera.set`, `environment.set`, `environment.set_pin`, `ground.set`, `image.set_style`, `render.set_settings`, `scene.set_light` and `document.set_info` take `values`, a partial object merged onto the current block; `image.set` takes the style's fields at the top level. Give only the fields to change. Changing a tagged choice (`kind`, `mode` or `type`) replaces that sub-object. Setting a field of the environment, ground, image style, render settings or a camera back to its default works.

## Before anything

1. Read the scene: the summary or listing tool the catalogue offers. Note the node ids, which parts have which material, the active camera and the bounds.
2. If the scene is empty, add something to look at: `scene.add_primitive` (plane, cube, sphere or cylinder) or the import tool the catalogue offers for a model file.
3. Check the ground: by default it is a shadow catcher at height 0, so a model should stand on it.

## Workflow 1: dress a product

1. `material.create` makes a material and returns its key. Its parameters follow one layered surface: `base_color`, `base_metalness`, `specular_roughness`, `specular_ior`, `coat_weight`, `coat_roughness`, `transmission_weight`, `fuzz_weight`, `emission_luminance` and the rest in the tool's schema.
2. `material.set_params` with `{key, values}` changes only the fields given. Typical starts: painted plastic `base_color` your colour, `specular_roughness` 0.3 to 0.5; polished metal `base_metalness` 1, `specular_roughness` 0.05 to 0.2; clear glass `transmission_weight` 1, `specular_roughness` 0, `specular_ior` 1.5; car paint a coloured base with `coat_weight` 1 and `coat_roughness` near 0.
3. `material.assign` with `{ids, material}` puts it on every part under the given nodes.

For a surface with a structure (bricks, boards, cloth, stone, rust, asphalt) that the library does not have, use FormMaterials, which has 1,013 presets: `formshot_formmaterials_info` with topic `recipes` lists the ids by shelf, and with words in `name` (`oak floor`, `rust`) says what the matching ones are; `formshot_formmaterials_preview` shows one, and `formshot_formmaterials_apply` puts it on `nodes` at its real size as one undo step. When a preset is close, read its text (topic `recipe`), change a named value or a colour near its top and preview that as `text`; when none fits, read topic `guide` and write a recipe. A mistake comes back with its line. Give `name` to `formshot_formmaterials_apply` when the person wants to keep a changed one: it goes on their shelf My presets. `formshot_formmaterials_shape` adds one of four detailed models and can take minutes the first time. If the tools say FormMaterials is not on this computer, ask the person to press Download FormMaterials in Scene > FormMaterials: an agent cannot install it.

## Workflow 2: light and frame

1. The quickest studio is a preset: `studio.list` lists the built-in and the person's presets with a `path` each; `studio.apply {preset: [path]}` fits it to the product in one undo step (options: `nodes` for the product parts, `centre`, `stand`, `front` +z, -z, +x or -x, `keep_cameras`, `keep_lights`). Applying another preset replaces the previous studio's lights group. `studio.capture {name, path}` saves the current set-up as a preset file.
2. `environment.set` chooses the sky (`{"source": {"kind": "sky", "sky": {"model": "hosek_wilkie", "sun_elevation": 0.5}}}` for the physical sky, which needs an exposure near -8 EV), an HDRI, a uniform colour or the studio sweep, its rotation and brightness, and the background. `environment.add_pin` paints a soft light into the environment (for reflections on glossy products); `environment.load_image {role: backplate|background, path}` adds a picture behind the product that lights nothing. In this build pins, the finite dome and these pictures are stored but not yet rendered; tell the person.
3. `scene.add_light` adds an area rectangle, disc, point, spot or sun; `scene.set_light` changes it. Power units are lumen, candela, nit or lux. For area lights `spread` (degrees, 180 = plain soft box) narrows the beam and `edge_softness` (0 to 1) softens its edges. `light.load_ies {id, path}` gives a point or spot light a measured IES profile; `light.ies_info {path}` reads one first. `light.set_links {ids, list, op, nodes}` makes a light skip parts (`exclude`), light only some (`include`), or not be shadowed by some (`shadow_exclude`).
4. `camera.set` with `{index, values}` moves the saved camera (`position`, `target`, `up`, `focal_length_mm`, `f_number`, `focus_distance`, `depth_of_field`; also `projection` shifted_perspective, fisheye, equirectangular or cylindrical, `shift_x`, `shift_y`, `aperture_shape` bladed with `aperture_blades`). `camera.get` reports the lens and what the picture covers, `camera.lens_kinds` which settings each projection reads, and `camera.pick_focus {x, y}` focuses on the part under a point of the image (fractions of the frame).
5. `image.set` changes exposure (stops), white balance (`temperature`, `tint`), `highlights`, `shadows`, `whites`, `blacks`, `saturation`, `contrast`, `bloom`, `sharpen`, `chromatic_aberration`, `vignette` and the display transform (`tone_map` neutral, agx, aces, srgb, raw); it re-develops the picture and keeps the samples already gathered. For an OpenColorIO configuration, read it with `image.ocio_info {path}`, then set `tone_map` to `{"ocio": {"config": [path], "display": "", "view": "", "looks": []}}` (empty display and view mean the config's defaults); ACES 2.0 views are not supported and show the default look instead.

## Workflow 3: render

1. `render.set_settings` sets `width`, `height`, `samples`, `max_bounces`, `seed` and `denoise`.
2. To check your work, call `formshot_look` (a quick picture of the active camera, at most 768 pixels, returned as an image). For a final picture call `formshot_render`: it queues the render, waits up to its timeout and returns the file's path and a downscaled image; with no path it writes into the agent output folder. Otherwise start the render with the render commands through `formshot_run`, read their status until the samples are reached, then fetch the frame.
3. From a shell, `./formshot render model.glb out.png --samples 256` renders a file without the window; add `--device gpu` to use the graphics card.
4. `render.devices` lists `cpu` and each `gpu:[n]` with whether it can render; `render.set_device {id}` chooses (`cpu`, `gpu` or `gpu:[n]`). When the graphics card cannot render the scene or fails, the processor renders instead and `render.status` carries a `note` saying why: report that note to the person rather than retrying.
5. To frame the product, `view.frame` with `{nodes}` (or nothing, for everything) moves the active camera; `view.bounds` gives the scene's size and centre.

## Workflow 4: final renders, passes and files

1. Passes are document settings: `render.set_settings {values: {passes: ["light", "depth", "crypto_object"], ao_distance: 0.5}}` (pass names or the groups `all`, `light`, `data`, `id`, `cryptomatte`; `render.passes` lists them). The nine light passes add up to the picture.
2. `render.queue_add {folder, format, ...}` queues a final render that writes files (the folder must be an absolute path; it is created). `format` is `exr` (one layered file with every pass), `psd` (layers), `png`, `jpeg` or `tiff` (one file per pass); `name` is a template such as `"{project}_{camera}_{pass}"`; `camera` may be `"all"`. Other options: `width`, `height`, `samples`, `denoise`, `transparent`, `device`, `depth` 8 or 16, `float`, `quality`, `compression`, `precision`, `overwrite`.
3. Poll `render.queue_list` every half second while a job runs; a job's `files` lists what it wrote once `state` is `done`, and `error` says why it failed. `render.queue_cancel`, `render.queue_move`, `render.queue_pause` and `render.queue_clear` manage the queue. Editing the document does not change jobs already queued.
4. From a shell: `./formshot render scene.fshot out.exr --passes all --denoise`.

## Workflow 5: denoising

1. `render.set_settings {values: {denoise: true, denoising: {denoiser: "own" or "oidn", quality_final: "fast", "balanced" or "high", strength: 1}}}` chooses the denoiser for final renders.
2. Open Image Denoise is optional and downloaded once: check with `denoise.oidn_status {probe: true}`. If it is not installed, the person downloads it in the Final Render window or with `./formshot oidn fetch`; never download it yourself. Without it the engine uses its own denoiser and `denoise.status` and `render.status` say why.

## Workflow 6: shots, variants and configurations

1. `shot.add {name}` keeps the current camera, look, environment, render settings, lights, visibility and variant choices; `shot.apply {id}` brings one back in one undo step; `shot.render {folder, ...}` queues one render per shot with `render.queue_add`'s options (`{shot}` in `name` is the shot's name).
2. `variant.add_set` and `variant.capture` keep the materials of chosen parts as named variants, `variant.select` chooses one and `variant.diff` says what it would change; `model_set.add` and `model_set.select` show one set of parts and hide the other sets'.
3. The configurator: `config.add_option` with choices whose actions put materials on parts, show or hide parts, choose a variant or a model set, or apply a shot; `config.add_rule` adds requires or excludes rules; `config.select` chooses and moves other options to the nearest valid configuration; `config.check` names problems; `config.list` lists every valid configuration; `config.render_all {folder, ...}` queues one render each (`{config}` and `{variant}` in `name`).
4. `template.list`, then `template.preview {id}` and `template.apply {id}`, dress imported parts by their material names in one undo step; the import tools take `template` too.
5. `measure.add_distance`, `measure.add_size` and `measure.add_angle` keep measurements pinned to parts, `measure.list` reads them in the display unit and `measure.render` queues a render with them drawn in.

## Workflow 7: animation and movies

1. `anim.set {fps, start, end}` sets the timeline; `anim.key {target, time, value}` keys a part's `translation`, `rotation` or `scale`, a camera field, a material parameter or a light field (the schema lists the targets); `anim.status` lists tracks, keys and rigs; `anim.seek {time}` shows the document at a time and `{time: null}` the stored values again.
2. Rigs: `anim.turntable {frames}` turns the product once over the animation; `anim.orbit` and `anim.camera_path` move the camera.
3. Motion blur: `render.set_settings {values: {motion_blur: {enabled: true, shutter: 0.5}}}`. Both the CPU and the GPU render it.
4. `anim.render {folder, video: {format: "mp4"}}` queues one job per frame and then a movie job (mp4, webm, mov or gif); poll `render.queue_list`. `video.ffmpeg` says whether ffmpeg is there. When it is not, the person downloads it in Render Animation; never download it yourself.
5. From a shell: `./formshot cli render model.glb out.mp4 --turntable 36`.

## Workflow 8: light transport

1. Materials: `material.set_params` with `transmission_depth` (metres light travels before it takes the colour) and `medium_priority` (where parts overlap the higher one wins, a drink inside its glass); `subsurface_weight`, `subsurface_color` and `subsurface_radius` for wax, marble or milk; `edge_radius` (metres) rounds sharp edges; `fibre_density`, `fibre_length` and the other `fibre_*` fields grow fibres.
2. `render.set_settings {values: {transport: {spectral: {enabled: true}}}}` renders spectrally (dispersion in prisms and gems); `{transport: {caustics: {mode: "photons"}}}` adds photon caustics, which only the CPU renders.
3. `scene.add_cutaway {cutaway: {shape, cap, targets}}` opens parts; `scene.set_cutaway`, `cutaway.set_enabled` and `cutaway.set_targets` change it.
4. `transport.features` lists each feature with whether the document uses it and whether the GPU renders it; when the GPU refuses, the CPU renders and `render.status` says why.

## Workflow 9: UV layouts and material previews

1. `uv.layout {node, set}` reads one UV set of a part's mesh (or `{mesh}` by key): charts, seams, stretch (1 is none) and overlap. Chart ids from it feed `uv.relax` and `uv.transform`.
2. `uv.unwrap {node, angle, margin, size}` cuts seams, flattens each chart and packs them in one undo step; `uv.relax {iterations}` lowers stretch, `uv.pack` lays the charts out again, `uv.symmetrize {axis, from}` makes both halves share a region of the texture. `uv.add_set`, `uv.copy_set` and `uv.remove_set` manage the sets; `uv.export_layout {path}` writes an SVG or PNG picture.
3. `graph.preview {key, wait_ms}` renders a ball wearing a material for a quick look without touching the live render; `graph.setups` lists saved node setups, `graph.setup_save` and `graph.setup_remove` change them.

## Workflow 10: exchange

1. `export.formats` lists what `export.model` writes (glb, obj, stl, ply, usda, usdc, usdz) with what each carries, its side files and its options. `export.model {path, format, selection_only, hidden}` writes the document as a model file; the format follows the path's extension, a file is written whole or not at all, and the reply's warnings list every approximation.
2. For GLB add `native: true` to keep each material's and light's FormShot JSON so FormShot reopens the file unchanged, and `bake: true` (with `bake_size`) so graphs, labels, projections and slot settings a format cannot map are baked into pictures. OBJ, usda, usdc and USDZ read `bake` too; `ascii` makes STL and PLY text.
3. `export.web {folder, mode: "3d" | "images" | "both"}` writes the web configurator, a static folder that opens from disk; while its pictures render, `export.web_status {folder}` shows each job and `export.web_cancel {folder}` stops the unfinished ones. `export.spin {folder, columns, rows}` renders views around the product through the render queue into a spin viewer; follow it with `export.spin_status {id}` and stop it with `export.spin_cancel {id}`, which leaves no folder.
4. `material.probe_import {path}` reads a MaterialX document, a folder or ZIP of PBR maps without changing the document. Then `material.import_mtlx {path, materials}` adds the materials of a `.mtlx`, or `material.import_maps {path, name, projection}` adds one material per texture set, each in one undo step; neither assigns the new materials, so `material.assign` does.
5. `file.import {path, native: false}` reads a FormShot GLB or USD with its plain materials only; USD, USDZ, 3DM and IFC files open like any other model.

## Workflow 11: the render farm

When the person has set up workers (other machines running `formshot-engine worker` that share one farm token), a batch can be rendered on them instead of on this computer.

1. `farm.workers` (read only) lists the workers with their state (`ready`, `busy`, `connecting`, `unreachable`, `refused`), cores and devices; `farm.token {action: "status"}` says whether this machine has a token and its fingerprint. You never see the token: no reply carries it. Creating, importing, exporting or replacing it and adding or removing workers are the person's to do, in the Render Farm window or the command line; FormShot refuses `farm.token` with `create`, `import` or `export` from an agent, so do not try; do not run `farm.add_worker` or `farm.remove_worker` unless they ask.
2. `farm.submit {jobs, folder, ...}` saves a copy of the open document, packs it and queues one picture per shot (`jobs: "shots"`), per valid configuration (`"configs"`), per frame of the animation (`"frames"`, with `frames: "1-48"` and `step`) or the current view (`"current"`); the document and its saved state do not change. `folder` is an absolute folder you are allowed to write; `width`, `height`, `samples`, `format` (`png`, `jpeg` or `exr`), `seed`, `name` (a file name template with `{name}`, `{shot}`, `{config}` and `{frame}`) and `skip_existing` are optional. It answers a batch id; with no workers it refuses and says so.
3. `farm.status {batch}` (read only) answers the batch's state (`running`, `done`, `failed`, `cancelled`), the counts and each job's state, worker, progress, tries and file; poll it about once a second. A job whose worker drops is queued again up to 3 tries. `farm.cancel {batch}` stops it and leaves finished pictures in the folder.
4. A worker shown `refused` holds another token or speaks another protocol, and `unreachable` is retried on its own: report either to the person rather than working around it. The farm writes PNG, JPEG and OpenEXR stills only; for passes, TIFF, PSD or a movie use the render queue.

## When something fails

- "locked": the node or a group above it is locked; `scene.set_locked` unlocks it.
- An `invalid ...` message names the field and its allowed range; fix that one field.
- "unknown command": the name is not in the catalogue; read `tools/list` again or ask `formshot_command_help` for close names.
- "No tool named ... in the standard MCP profile": the command is not a dotted tool there; call it through `formshot_run`. If `formshot_run` itself is missing, the profile is `restricted`: say so rather than looking for another way to write a file.
- A refusal that asks for the window: the person must open formshot and allow agents there. Say so instead of retrying.
- A refusal that says to ask the person (headless, changes refused) or that names the folders agents may use: the person's setting or the folder list is the cause. Use a folder it names, or tell the person to add one to `FORMSHOT_AGENT_PATHS`; do not retry with another route to the same path.
- To take a step back, use the undo tool the catalogue offers; never rebuild the scene by hand.
- After a crash, `file.recover_list` lists the sessions the engine journaled and `file.recover {session}` restores one with its undo history; ask the person before recovering over their open document.
