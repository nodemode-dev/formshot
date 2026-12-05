# The web configurator

`export.web` turns the open document and its configurator (see [`CONFIGURATOR.md`](CONFIGURATOR.md)) into a static folder that a customer opens in a browser: the product in FormShot's own small 3D viewer, a path-traced picture for every valid configuration, or both. The folder needs no server and fetches nothing: every file is a script or a picture next to `index.html`, so it opens from disk (`file://`) in Chrome, Firefox and Safari without flags, and can be put on any static host as it is. The command is in `native/crates/fsh-commands/src/ext/web.rs`; the page's sources are in `ext/web/` and are embedded in the engine with `include_str!`. Rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under the web configurator.

## The command

```json
{"name": "export.web", "args": {"folder": "/exports/kettle", "mode": "both", "size": 1600, "samples": 256}}
```

| Argument | Default | Meaning |
| --- | --- | --- |
| `folder` | required | absolute folder, created when missing; files of an earlier export are replaced |
| `mode` | `3d` | `3d`: the interactive viewer; `images`: one path-traced picture per configuration; `both`: the viewer with a 3D and Picture switch |
| `size` | 1600 | longest side of the pictures, at the document's aspect |
| `samples` | the document's | samples per pixel of the pictures |
| `format` | `jpeg` (`png` with a transparent background) | picture format |
| `device` | the session's | `cpu`, `gpu` or `gpu:<n>` for the pictures |
| `title` | the document's name | page title and heading |
| `limit` | 32 (at most 256) | most configurations exported, in `config.list` order |

A document without configurator options exports as one configuration named after the document. The answer lists the files with their sizes, the number of configurations exported and the total, the model (how many GLB files, whether it carries variants, its bytes, how many shadow pictures), the queued job ids in the images modes and warnings (configurations left out by the limit, a missing environment picture, the GLB fallback below).

`export.web_status {folder}` answers the picture jobs of the last export into that folder: each configuration's job with its queue state (`queued`, `running`, `writing`, `done`, `failed`, `cancelled`, or `removed` when the job left the queue), its progress, the counts, the mean progress and `finished`. `export.web_cancel {folder}` cancels the jobs that have not finished, as `render.queue_cancel` does, and answers the same. The page and every picture already written stay in the folder; a configuration whose picture was cancelled shows "This picture has not been rendered yet." (the browser logs the missing file), and exporting into the same folder again renders it. Both commands refuse arguments other than `folder`. The jobs are ordinary render queue jobs labelled "<title>: <configuration>", so the queue's own list, pause and cancel work on them too.

## The folder

| File | What it holds |
| --- | --- |
| `index.html` | the page; loads `data.js` and `viewer.js` |
| `viewer.js` | the viewer, about 50 KB of plain ES2020 with no library |
| `viewer.css` | the page's dark interface |
| `data.js` | `window.FORMSHOT_DATA`: title, options with choices and swatches, rules, configurations, camera, product bounds, display, background, ground and lamps |
| `scene.js` | `window.FORMSHOT_SCENE`: the light, the display table and the ground shadows (modes `3d` and `both`) |
| `product.js` | `window.FORMSHOT_MODELS`: the product as GLB, base64 (modes `3d` and `both`) |
| `product.glb` | the same GLB as a file, for download or other viewers |
| `images/config-001.jpg` ... | the pictures, one per configuration in list order (modes `images` and `both`) |

`viewer.js` adds `scene.js` and `product.js` as script elements only in the modes that have them, so the images mode asks for no missing file. Binary data in `scene.js` is zlib-compressed and base64-encoded; the page inflates it with the browser's `DecompressionStream`.

Each configuration in `data.js` has its `name`, its `selection` (choice id per option id, as `config.apply` takes), and for the viewer `model` (which GLB), `variant` (the `KHR_materials_variants` index, or null), `hidden` (GLB node indices to hide with their subtrees) and `shadow` (which ground shadow), and for the pictures `image`.

## The product

The GLB is one export scene of the document (`exchange::build_scene` with variants and hidden nodes kept, written by `fsh_io::export::write_glb_scene`), whose material variants are the valid configurations: for each configuration the command applies it to a copy of the document (as `config.render_all` does), builds that copy's export scene and maps every part, by its source id, to the material it wears there. A material used by any configuration is added to the GLB once; its pictures are shared. So every action a choice can take (a material, a variant, a model set, show and hide, a shot's look) shows in the viewer as the path tracer would show it, and the GLB opens in any viewer that reads `KHR_materials_variants`, with one variant per configuration name. Every node is written visible; what each configuration hides is in `data.js`.

When the export scene or its GLB writer is not available (a build where they answer an error), each distinct configuration is written as a GLB of its own through the basic writer of `file.export_model` (identical files are kept once), and the answer says so in its warnings. The viewer then switches GLB instead of variant.

## The light

The viewer is lit by what the path tracer is lit by:

- **Environment.** The renderer's own environment table (`Renderer::environment_table`: the studio, sky, uniform colour or HDRI, with rotation, brightness and painted pins), converted from ACEScg to linear sRGB and drawn into a 512 by 256 equirectangular map in world orientation.
- **Lamps.** Every lamp that lights surfaces (`Renderer::light_table`) is used twice. For reflections it is drawn into the same map as seen from the centre of the product: rectangles and discs as grids of points, each carrying its radiance times the solid angle it covers; spheres, points and spots (with the cone) as their irradiance; the sun and directional lights in their direction, so a softbox shows its shape in a glossy surface (without parallax). For diffuse light the viewer evaluates the lamps at every pixel from up to 48 points written into `data.js` (`lamps`): an area lamp as a grid of up to 3 by 3 patches with its facing, points and spheres with the inverse square law and the spot cone, distant lights by direction, so the falloff and direction across the product follow the lamp's real position. Lamps cast no shadows on the product in the viewer.
- **Specular.** Seven GGX levels at roughness 0, 1/6, ..., 1 (256 by 128, the rough levels computed at lower resolution and enlarged), each texel the GGX-weighted mean of 96 importance samples read from a mip pyramid at the sample's footprint, as in the split-sum method; the viewer interpolates between levels and multiplies by a BRDF table it computes at start.
- **Diffuse.** Nine spherical harmonics coefficients of the environment map without the lamps, with the cosine lobe applied, plus the lamps above.
- **Background.** With the environment background, a 1024 by 512 map of the environment alone (lamps are not drawn, as camera rays do not see them unless they are set to); a colour background is that colour; a transparent background leaves the page behind.

All maps are RGBE (shared exponent) bytes; the page decodes them into half-float textures.

## Display

The document's grade (white balance, tones, saturation, contrast) and display transform (PBR Neutral, AgX, ACES, sRGB, raw or an OpenColorIO view) are baked into a 48 by 48 by 48 table of 8-bit display codes by running `fsh_render_cpu::develop` itself on a lattice of colours, so the table matches the engine's pictures by construction. The viewer multiplies its linear sRGB result by `2^exposure`, places each channel on the table's log2 axis (from 12 stops under to 10 stops over mid grey) and reads the table in 3D. Spatial effects (bloom, sharpening, vignette, chromatic aberration) are not applied.

## The ground shadow

When the document has a shadow catcher, the command makes a 128 by 128 picture of the ground around the product (half again its height beyond its footprint): for each texel, the share of the light that still reaches the ground with the product in place, as the shadow catcher computes it. The environment brings 128 directions chosen in proportion to the irradiance they give the ground; each lamp brings its points; each is traced against the product's triangles with `fsh-accel`. The picture is softened by one texel and fades out at its border. One picture is made per distinct set of visible parts, so a configuration that hides a part gets its own shadow. The viewer multiplies the background by it where the view ray meets the ground plane (on a transparent background, the shadow is drawn as black with its strength as alpha), before the display transform, as the renderer does.

## The viewer

A WebGL 2 renderer of glTF metallic-roughness materials with the extensions that change the look: `KHR_materials_ior`, `_specular`, `_emissive_strength`, `_clearcoat`, `_sheen` (approximated), `_transmission` with `_volume` (approximated: the surface multiplies what is behind it by its transmittance, tinted by the base colour and the volume's absorption, and adds its reflection; both are worked out against the environment straight behind, so the result is exact where the background shows through), `KHR_texture_transform` and `KHR_materials_variants`; vertex colours, both texture coordinate sets, normal maps with or without tangents, alpha mask and blend, double-sided materials. Not drawn: animation, skins, morph targets, lamps as shadow casters on the product itself, ground reflections and the camera's depth of field.

- **Camera.** The document's active camera: position, direction and the horizontal field of view (or the orthographic height). The document's frame always fits in the view; a wider window shows more at the sides. It orbits about the point of the view axis nearest the product's centre.
- **Mouse.** Drag turns, right drag, middle drag or Shift drag moves, the wheel zooms.
- **Touch.** One finger turns, two fingers pinch to zoom and move.
- **Keyboard** (with the 3D view focused). Arrow keys turn, Shift with arrow keys moves, plus and minus zoom, R or Home resets the view. The Reset view button does the same.
- **Choices.** Each option is a row of chips (a swatch for a material choice). Clicking a chip, or moving with the arrow keys within a row, chooses it: the page takes the exported configuration with that choice that keeps the most other choices, as `config.select` does, and says which options moved. A choice no exported configuration uses is disabled; a choice that would move other options is dashed and its tooltip gives the rules.
- **Pictures.** All pictures are preloaded. A choice decodes the new picture into the hidden one of two stacked images and only then shows it, so the old picture stays until the new one is ready and no blank frame appears. A picture that has not been rendered yet leaves a note.

`window.formshotViewer` offers `choose(option, choice)`, `show(index)`, `configurations()`, `current()`, `setView('3d' | 'picture')` and `ready()` for scripts and tests of the page.

## Limits

- Lamp reflections are seen from the product's centre, so a lamp close to a large product reflects as if far away; lamp shadows on the product itself, light bounced between parts and reflections of one part in another are not drawn (shadows are on the ground).
- A transmissive surface blends over what is behind it without refraction, and a ground with reflection shows no reflection.
- Dome, backplate and background image are not drawn; the background is the environment, the colour or transparent.
- The GLB with one variant per configuration needs the export scene and its GLB writer; with the basic fallback each configuration is a separate GLB in `product.js`.
- The limit keeps the folder small: each configuration adds a variant mapping (or a GLB in the fallback), a shadow when its visible parts differ, and a picture.
