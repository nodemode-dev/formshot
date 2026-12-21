# Lighting

This page describes FormShot's lights, the environment around a scene and studio presets as they are in the repository: the document fields, the formulas both path tracers follow, the commands and the preset file format. The rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under fsh-scene, fsh-io, fsh-render-cpu and fsh-render-gpu; the GPU packing is in [`GPU-ENGINE.md`](GPU-ENGINE.md) under The lighting block; stored forms are in [`FILE-FORMAT.md`](FILE-FORMAT.md). Angles are radians unless a field says degrees, lengths metres, colours scene-linear ACEScg, and `k = SCENE_UNITS_PER_NIT = 0.01`.

## What renders today

| Feature | Document and commands | CPU tracer | GPU tracer |
| --- | --- | --- | --- |
| Spread, edge softness, IES profiles, light and shadow links | yes | yes | yes |
| Physical sky (Hosek-Wilkie) with a limb-darkened sun | yes | yes | yes |
| Studio presets (seven built in, user presets, capture) | yes | the presets use only features rendered everywhere | same |
| Environment pins, finite dome, backplate, background image | yes (stored, journalled, saved) | yes | yes |

**Pins, dome, backplate and background image.** Both tracers evaluate them: the CPU in `env_extras.rs`, `env.rs` and the integrator's camera-ray and miss regions, the GPU in `env_extras.wgsl` over the accessors of lighting.wgsl. `scene.summary`'s environment lists `pins` (with `world_direction`), `dome`, `backplate` and `background_image`, and pins are painted into the environment's sampling table.

- Radiance is always evaluated analytically from `fsh_scene::lighting::eval`; the sampling table only guides, so the result is unbiased. Pins are painted into the table (each texel a pin's outline reaches gets at least a sixteenth of the pin's luminance), which cut the noise of one small bright pin from an RMSE of 0.184 to 0.0070 against a reference. A uniform environment with pins uses the full 1024 by 512 table. The dome does not change the table, so it is unbiased but noisier when its projection centre is far from the product.
- The camera rule uses the camera ray including its passes through cutout (opacity) surfaces, not only vertex 0 as the first wording of the contract said: otherwise a cutout showed the environment and camera-hidden pins through its holes.
- The shadow catcher seen by the camera composites over the backplate and the background image, so shadows land on the plate.
- CPU against GPU on lavapipe: every case within 0.000022 when the branch was written; on the merged tree a scene with spread, edge softness, two IES lamps, light and shadow links, pins, a dome over an HDRI, a backplate and a background image all at once differed by 0.000005 at 16 samples. Scenes without these fields render byte-identically to the previous engine.

The formulas below are the contract, and `fsh_scene::lighting::eval` is their reference code.

## Lights

A light node holds one `Light`. The fields that existed before (shape, power, unit, colour, the camera, diffuse, specular and shadows flags, two-sided) are unchanged; four were added, each left out of the saved JSON at its default.

| Field | Default | Range | Applies to |
| --- | --- | --- | --- |
| `spread` | 180 (degrees, Lambertian) | 0 to 180 | area rectangle and disc |
| `edge_softness` | 0 | 0 to 1 | area rectangle and disc |
| `ies` | none | `{texture, multiplier 0..1e6 (1), rotation (0), intensity "power" or "file"}` | point and spot |
| `links` | empty | `{include, exclude, shadow_include, shadow_exclude}`, lists of node ids | every lamp |

### Spread and edge softness

Spread narrows the beam of an area light. With `h = max(spread, 1) / 2` degrees, the exponent is `n = ln(0.5) / ln(cos h)` (the radiance at angle h from the normal is half the on-axis radiance), and 0 when spread is 180. Edge softness `e` fades the emitting surface toward its edges with a smoothstep weight: on a rectangle `W = smoothstep(0, e, 1 - |s|) * smoothstep(0, e, 1 - |t|)` with `s, t` in -1..1 along its sides, on a disc `W = smoothstep(0, e, 1 - r)` with `r` the normalised radius. The emitted radiance toward an angle theta from the emitting normal is

```
L(x, theta) = emission * W(x) * cos(theta)^n        (zero behind a one-sided light)
```

`emission` is the peak radiance. Power units keep their meaning: with `A` the area (doubled when two-sided), `M` the mean edge weight (`(1 - e/2)^2` for a rectangle, `1 - e + 0.3 e^2` for a disc) and `F = 2 pi / (n + 2)`:

| Unit | `emission / (colour * k)` |
| --- | --- |
| nit | `power` |
| candela | `power / (A * M)` |
| lumen, lux | `power / (F * A * M)` |

At n = 0 and e = 0 the old arithmetic runs untouched, so documents from before keep their exact emission. Both tracers sample the area uniformly and weigh both sides of multiple importance sampling by `W cos^n`; light selection uses the flux. A very narrow spread (near 1 degree) is noisy because sampling is not proportional to the profile.

### IES profiles

An IES LM-63 photometric file gives a point or spot light a measured distribution. `light.load_ies` checks the file and keeps it in the project as a texture member ending in `.ies`. The reader (`fsh_io::ies`) takes the 1986, 1991, 1995, 2002 and 2019 editions, photometric types A, B and C, every type C symmetry, `TILT=INCLUDE` (read and reported, not applied), commas or semicolons between numbers and Latin-1 text, and refuses files that declare more numbers than they hold, counts outside 1 to 10,000, more than four million values, other photometric types or a profile that emits nothing, each with a sentence. Profiles are resampled onto one grid both tracers read: 361 vertical angles (0 to 180 in half degrees) by 360 horizontal ones (or 1 when the profile is the same in every plane), normalised to a maximum of 1.

Frame: the light emits along its local -Z; the vertical angle 0 is local -Z, the horizontal angle 0 local +X and 90 degrees local +Y; `rotation` turns the profile about the axis. Intensity toward a direction is `emission * D(gamma, C) * scale`, times the spot's cone for spots:

| `intensity` | Unit | Meaning of `power` | Scale |
| --- | --- | --- | --- |
| power | candela | the peak intensity | 1 |
| power | nit | luminance of the sphere's area (`power * pi r^2`), or the peak when the radius is 0 | 1 |
| power | lumen, lux | total flux (the spot's cone is not counted) | 1 / the table's flux per unit peak |
| file | any | ignored; the file's own candela times `multiplier` | the file's peak candela |

A profile that cannot be loaded stands as a uniform table, which reproduces the plain lamp exactly; `light.ies_info` and `render.status` report why. On four published luminaire files the reader's integrated lumens were 321.2, 1224.6 and 9600.1 against the stated 321, 1221 and 9600. Tilt multipliers are not applied.

### Light and shadow linking

Each list names nodes; a group stands for all its descendants as the document is when rendered (parts added later under a linked group are linked). For an instance of part `p`:

```
lit(p)   = (include is empty or p is in include) and p is not in exclude
casts(p) = (shadow_include is empty or p is in shadow_include) and p is not in shadow_exclude
```

Light from the lamp reaches a point on an instance only when that instance is lit, on both sides of multiple importance sampling. A shadow ray toward the lamp is blocked by an instance only when that instance casts (and, as before, the instance's shadow ray flag and the lamp's shadows flag are set). The shadow catcher ground is lit by every lamp. Emissive geometry, the environment, the sky's sun and pins are not linked. A list naming only removed nodes stays non-empty and matches nothing; `scene.remove` does not clean link lists and `scene.duplicate` does not remap them to the copies.

## The environment

`Environment` keeps its source (`sky`, `hdri`, `uniform` or `studio`), rotation, brightness, background mode and background colour, and gains four optional blocks.

### The sky

`Sky.model` is `simple` (the default and the procedural sky of earlier versions) or `hosek_wilkie`, the Hosek-Wilkie clear sky with its solar radiance function, evaluated spectrally in eleven bands and integrated to ACEScg. Its other fields are shared: sun elevation and azimuth, turbidity, ground albedo, sun intensity (a multiplier of the sun alone) and sun size (the disc's angle; the irradiance is kept when the disc grows).

The physical sky is in absolute units: a clear noon gives about 100,000 lux, 1,000 scene units of irradiance, so a mid grey needs an exposure near -9.5 EV (about -8 at a 60 degree sun) to read 0.18. That is why it is not the default. The sun is the scene's sky-sun lamp, limb-darkened (redder and darker toward its edge) without changing how it is sampled. Below the horizon the dome uses the model at elevation 0, ozone absorption turns the zenith blue, and the light fades to measured twilight values (2.75 lux at -6 degrees, 0.008 lux at -12); below -18 degrees the sky is black. Not modelled: refraction near the horizon, hiding the part of the sun's disc below the horizon from camera rays, a coloured ground.

### Pins

A pin is a light painted into the environment: up to 32 per environment, each `{id, name, enabled, direction, shape, roll, softness (0.2), intensity (nits, 1000), colour (6500 K), camera (true)}`. The direction is `{"mode": "lat_long", "latitude", "longitude"}` in environment space (turned by the environment's rotation) or `{"mode": "world", "vector"}`; the shape is `{"kind": "disc", "diameter"}` or `{"kind": "rect", "width", "height"}` (angles). Radiance toward a world direction is the pin's colour (normalised to luminance 1) times its intensity times `k` times a smoothstep edge weight of width `softness` inside the outline. Pins add to the environment after `brightness` (they are not scaled by it) and are not remapped by the dome. The camera's own view of the sky leaves out pins whose `camera` is false.

### The finite dome

`dome {radius (20), height (1.7, 0 to radius), ground (true)}` turns the environment into a sphere of that radius centred on the ground, seen from a point `height` above the ground: a ray leaving the scene from inside looks up the environment through its hit on the sphere (or on the flat ground disc when `ground` is on), so a photographed environment sits at a distance instead of at infinity.

### Backplate and background image

Neither lights the scene. The `backplate {texture, fit "fill" (default), "fit" or "stretch", intensity (1), enabled}` is a picture behind the product for camera rays only, placed on the film. The `background_image {texture, rotation, intensity (1), reflections (false), enabled}` is an equirectangular picture shown instead of the environment where camera rays leave the scene; with `reflections` it also shows in mirror-like reflections seen from the camera. A camera ray that leaves the scene shows, in this order: transparent (with a transparent background mode), the backplate where it covers the film, the background colour (colour mode), the background image, then the environment with camera-visible pins.

## Studio presets

A studio preset is a whole lighting set-up for a product: lights, environment, ground, cameras, views, image style and render settings, sized for a reference product and fitted to the real one when applied.

### The file

JSON, `serde` defaults on every block, unknown fields ignored:

```json
{
  "format": "formshot.studio", "version": 1,
  "id": "soft-catalogue", "name": "Soft catalogue", "description": "",
  "framing": {"reference_radius": 0.5, "scale_mode": "everything", "fill": 0.8},
  "product": {"centre": false, "stand": false, "front": "+z"},
  "lights": [{"name": "Key", "transform": {"translation": [1, 1, 1.2], "rotation": [0, 0, 0, 1], "scale": [1, 1, 1]},
              "light": {"...": "a Light, without ies and links"}}],
  "environment": {"...": "an Environment, without backplate and background_image"},
  "ground": {"...": "a Ground"},
  "cameras": ["...Cameras in studio space..."],
  "views": [{"name": "Hero", "camera": 0, "width": 3000, "height": 2250}],
  "image_style": {"...": "an ImageStyle"},
  "render": {"...": "a partial RenderSettings"}
}
```

Studio space puts the product's bounding-box centre at the origin, Y up and the front toward +Z (where the main camera stands), with lengths for a product of `reference_radius` (half the bounding-box diagonal). `scale_mode` is `fixed` (nothing scales), `cameras` (camera positions, focus distances and orthographic heights) or `everything` (the default: cameras, light positions and sizes, lumen and candela powers by the square of the scale, the dome). `fill` (0.001 to 1, optional) is the share of the frame's shorter side the product's bounding sphere fills. `front` is `+z`, `-z`, `+x` or `-x`. `id` is empty or lower-case letters, digits and `-`, at most 64 characters. A preset is refused for another format tag or version, a bad id, a reference radius outside 1e-4 to 1e6, more than 64 lights, cameras or views, a light with an IES profile or links, an environment with a backplate or background image, a view naming no camera or a size outside 1 to 16,384, or render settings that do not validate.

### Applying

`studio.apply` (engine) reads a file or takes an object, keeps the preset environment's HDRI in the project, and runs `studio.apply_preset`, one command, one undo step, one journal line:

1. The product is the visible parts in the given nodes (every visible part when none), not under an earlier studio group; its bounds give the centre `c` and the radius. With `centre` the product's roots move so `c` is over the origin; with `stand` they move so it stands on the ground. The scale is the radius over `reference_radius` (1 for `fixed`).
2. Unless `keep_lights`, the previous studio group is removed. A root group `Studio: <name>` (metadata `studio.group`) is placed at the product, turned by `front`, holding one light node per preset light with positions and sizes multiplied by the scale and lumen and candela powers by its square (the sun's lux are not), so the light nodes keep physical, editable values.
3. Environment (turned with the front; the document's backplate and background image kept), ground (at the product's floor), image style and render settings (the first view's size) follow when the preset has them.
4. Cameras map from studio space to the product, then with `fill` move along their view line until the bounding sphere fills that share of the frame (orthographic cameras change their height). They replace the document's cameras unless `keep_cameras`, which appends them; the first view's camera becomes active.

Undo restores everything touched. `studio.capture {name?, nodes?, path?}` does the inverse: a preset with `reference_radius` 1 and `everything`, every visible light, the environment, ground, cameras, the active camera's view, the image style and the full render settings relative to the product's bounds (IES profiles, links and both pictures are left out with notes); with `path` it also writes the file.

### Built-in and user presets

Seven built-in presets ship in the app's library resources, `assets/library/studios/<id>.json` in the repository ([`assets/library/README.md`](../assets/library/README.md) lists them): Bright catalogue, Dark hero, Flat lay, Single spot, Strip reflections, Turntable even and Warm afternoon. They are our own work, tuned by rendering them on two sample products, and use only area, disc, spot and sun lights, uniform and studio environments and the shadow catcher, so they render the same on every engine. A user's own presets live in `<user data>/formshot/library/studios/*.json` (`FORMSHOT_USER_DATA` replaces the platform folder); `studio.list` lists the built-ins by name, then the user's, each with its path, a summary, and `valid: false` with the error for a file that does not validate. Listing never creates the folder; `studio.capture {path}` can write into it.

### Studio lights

`studio.add_light` (0.31.0) adds one studio light around a subject, for portraits and characters as well as products, as one undo step. The subject is the visible parts in `nodes` (every visible part when empty, leaving out earlier flags); its bounds give the centre and the radius `r` (half the diagonal, at least 0.05 m; an empty scene uses a 0.5 m subject half a metre above the ground). The light sits at `azimuth` degrees about +Y from the subject's front (+Z, positive toward +X), `elevation` degrees up (-89 to 89) and `distance` metres from the centre, faces the centre, and is a root node with metadata `studio.light` naming its kind. Absent values come from the kind, sized to the subject:

| Kind | Shape | Azimuth, elevation | Distance | Size | Lumens | Spread, edge softness |
| --- | --- | --- | --- | --- | --- | --- |
| `softbox` | area rectangle | 35, 25 | 2.4 r | 0.8 r by 1.1 r | 12000 r^2 | 120, 0.25; with `grid` 50 |
| `key_disk` | area disc | 0, 30 | 2.0 r | 0.3 r across | 10000 r^2 | 90, 0.1 |
| `close_light` | area disc | -20, 5 | 0.7 r | 0.1 r across | 600 r^2 | 180, 0.3 |
| `flag` | a plane part | 90, 0 | 1.2 r | 0.9 r by 1.3 r | none | |

Lights are 5600 K unless `colour` says otherwise and are hidden from the camera like the presets' lights; `width`, `height` and `power` replace the sized values (a disc's `width` is its diameter), so the node keeps physical, editable numbers. A flag is a black card (a Generic material with base colour 0.02 and rough specular): the camera does not see it, but it casts shadows and soaks up bounce light, so it cuts light and adds negative fill on the side it stands. With `block` (a light's id) it stands between that light and the subject, `at` of the way from the light (0.05 to 0.95, 0.5), facing the light, and every other light in the document at that moment gets the flag in its `shadow_exclude`, so it cuts only the light it blocks; lights added later are not touched, and `light.set_links` edits the lists. Undo removes the light, the flag's mesh and material and the link entries together. The command uses only area lights, light links and ordinary parts, so both tracers render it.

## Commands

Document commands (undoable, journalled):

| Command | Arguments | Notes |
| --- | --- | --- |
| `scene.set_light` | `{id, values}` | values may hold `spread`, `edge_softness`, `ies`, `links` |
| `light.set_ies` | `{id, texture?, path?, multiplier?, rotation?, intensity?, clear?}` | point and spot only; merges while dragging |
| `light.set_links` | `{ids, list, op: set, add, remove or clear, nodes?}` | `list` is include, exclude, shadow_include or shadow_exclude |
| `environment.set` | `{values}` | values may hold `pins`, `dome`, `backplate`, `background_image` |
| `environment.add_pin` | `{pin?, index?}` | answers the new id in `created` |
| `environment.set_pin` | `{id, values}` | merges while dragging |
| `environment.remove_pin` | `{id}` | |
| `environment.set_image` | `{role: backplate or background, texture?, path?, colour_space?, values?, clear?}` | |
| `studio.apply_preset` | `{preset, nodes?, centre?, stand?, front?, keep_cameras?, keep_lights?}` | one step |
| `studio.add_light` | `{kind, nodes?, azimuth?, elevation?, distance?, width?, height?, power?, colour?, grid?, name?, block?, at?}` | one step; see Studio lights |

Engine commands:

| Command | What |
| --- | --- |
| `light.ies_info {path? or texture?, table?}` | read-only: a file's edition, keywords, tilt, type, ranges, symmetry, factor, peak, rated and integrated lumens and warnings; with neither argument the document's profiles and whether each loads |
| `light.load_ies {id, path, multiplier?, rotation?, intensity?}` | checks and keeps the file, then `light.set_ies`, one step |
| `environment.load_image {role, path, colour_space?, values?}` | keeps a PNG, JPEG, HDR or EXR, then `environment.set_image`, one step |
| `studio.list` | read-only: built-in and user presets |
| `studio.apply {preset: object or path, ...}` | reads the file, keeps its HDRI, runs `studio.apply_preset` |
| `studio.capture {name?, nodes?, path?}` | answers `{preset, notes}`; writes the file with `path` |

`texture.remove` also clears IES profiles and pictures that name the removed texture, and `scene.import` remaps IES textures and link ids.

## In the window

The Lighting page lists lights, edits the selected one (spread and edge softness for area lights), loads IES profiles and edits the four link lists. The Environment page holds the background rows, the sky (with the model choice and an exposure hint for the physical sky), studio presets (apply with options, apply a file, save as a preset), pins (with Aim: click a point of the product and the pin moves to the direction whose reflection the camera sees there), the finite dome, the backplate and the background image. See the Lighting page of the wiki for a walk-through.

## What has run

CPU against GPU on lavapipe at 320 by 240 and 16 samples: spread 0 within 0.00021, every other spread, softness, IES and link case within 0.000011; physical skies at turbidity 2 to 9 and elevations from -30 to 60 degrees within 0.00026. Scenes without the new fields render byte-identically to the previous engine on the CPU (seven templates, two formats). IES lamps integrate to the flux asked (800 lm asked gave 800.02 lm). Every built-in preset was applied to two sample products, rendered and undone back to the same document. Not run: any of it on a hardware GPU; pins, dome and pictures in either tracer (see the top of this page).
