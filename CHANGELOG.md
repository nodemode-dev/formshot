# Changelog

Versions follow `v*.*.*` with dots. Dates are US Eastern time; entries before 0.9.0 give the UTC date. Releases are built by FormCompiler; 0.15.1, 0.15.2, 0.16.0 and 0.16.1 are released, and the versions before them exist in the repository only.

## 0.38.0 · 2026-12-31

Rigged characters come in posed, at any moment of their clips.

### New

- A glTF or GLB with a skeleton or face shapes arrives the way the file poses it. Its skeleton and face shapes used to be dropped, so a character could come in out of place or without its expression.
- `file.import` and `import.start` take `clip` and `clip_time`: a glTF or GLB is read at that second of one of its clips, by the clip's name or its number. Reimport reads the same moment. The warnings of an import and of `import.probe` list the clips a file has, and a name it does not have is refused with the same list. The import window has no field for it yet.
- Agents: the guide page on opening a model says how to pose a rigged one.

### Fixed

- `./formshot oidn fetch` and `./formshot cad fetch` run with any Python 3.12. They used to refuse until FormShot's own Python packages were installed, which neither needs.
- Windows: `formshot oidn` is there, and `formshot cad fetch` works once FormShot is installed. It looked for its Python in the wrong folder.

### Checked

- A character of 133 parts with a skeleton, face shapes and twelve clips, as it stands and at 2 seconds of a clip, rendered and looked at; its reimport; a plain GLB as before; both downloads' commands. All on Linux. Not run: macOS, Windows, a graphics card, the browser engine, the installed app. FBX skins and blend shapes are still not read.

## 0.37.0 · 2026-12-29

FormMaterials: 3,000 material presets, each a surface of its own.

### New

- 1,987 new presets, for 3,000 in all, on 25 shelves: star tiles and mosaics, minerals and gems, figured woods and parquet, brick bonds and roofs of the world, dunes, ice and planets, barks, leaves and flowers, fur, feathers and shells, weaves and lace, wallpaper and quilts, cables, rugs and basketry, machined and corroded metal, paint, food, glass, pottery, and stylised worlds.
- Six new shelves: Minerals and gems, Planets and space, Animals and shells, Prints and wallpaper, Basketry and rope, and Glass and ceramics. Every shelf shows how many presets it has.

### Changed

- 256 of the first presets were another one in a different colour. Each has a build of its own now: another bond, weave, profile or finish.
- Agents: `formshot_formmaterials_info` answers the shelves and their numbers, and the presets that have the words you give it.

### Checked

- Every new and changed preset drawn, its edges compared, every slider tried at both ends, and its picture compared with all the others, on Linux with a software Vulkan driver. Not run: macOS, Windows, a graphics card, the installed app. The names of the presets are in English.

## 0.36.0 · 2026-12-29

FormMaterials: 1,013 material presets, and a maker for your own.

### New

- 991 new presets, for 1,013 in all, on 19 shelves: tiles, stone, wood, roofs, brick, plaster, streets, ground, plants, cloth, knitwear, leather, metal, paint, art, plastic, food, sci-fi and the 22 classics. Each has its real size and every map, and repeats without a seam. Find one by shelf or by a few words.
- Make your own. Every preset has sliders for what it is made of (rust, moss, depth of the joints), a swatch for each colour, hue, colour strength, lightness, depth and width, and Shuffle the pattern. Save it under a name, and it is in every Form app on the computer.
- Scene > My Presets... opens yours. Rename, delete or share them: Share saves one file, and Add a file takes one from someone else.

### Changed

- Patina Materials is now FormMaterials, in the menus, the window, the messages and the manual. The program that draws is still Patina by Kim2091 (Apache License 2.0), as the line at the bottom of the window says.
- The four agent tools are `formshot_formmaterials_info`, `formshot_formmaterials_preview`, `formshot_formmaterials_apply` and `formshot_formmaterials_shape`. The first finds presets by words.

### Fixed

- A preset you saved after its last preview now has its picture in the list.
- A Windows build made with `formshot.bat` carries the character packs, which it had left out.

### Checked

- Every preset drawn, its edges compared and every slider tried at both ends, on Linux with a software Vulkan driver. In Chrome: making, saving, finding and using a preset. Not run: macOS, Windows, a graphics card, the installed app. No native speaker has read the new texts in 23 languages; the names of the presets are in English.

## 0.35.0 · 2026-12-28

Patina materials and shapes: brick, boards, cloth, stone, rust and more, at their real size.

### New

- Scene > Patina Materials... Patina, by Kim2091 under the Apache License 2.0, draws seamless materials from short recipes. FormShot downloads it when you press its button, about 170 MB once for every Form app on the computer.
- Put a material on the selected parts or only add it to the project, as one undo step. It is an ordinary material with its pictures in the project, projected at its real size, so parts need no UVs, and the project opens without Patina.
- Change a recipe, check it, draw it and keep it among your own; or start one from a photo or an old texture.
- Scene > Patina Shapes... builds one of four detailed models, new or worn, and stands it on the floor.
- Four tools for agents: `formshot_patina_info`, `formshot_patina_preview`, `formshot_patina_apply` and `formshot_patina_shape`. An agent can write a recipe; only you can download Patina.

### Checked

- The service tests, `formshot-engine selftest`, `./formshot agents check`, `./formshot i18n check` and `npm run build`. In Chrome on Linux with a software Vulkan driver: a material on a selected part, a shape in the scene, undo, a render, and the four tools through MCP. Not run: Patina on macOS (Metal), on Windows and on a graphics card; the installed app; the new texts in 25 language tables have not been read by native speakers.

## 0.34.2 · 2026-12-25

A fix release: unsaved work is kept, and saved projects and final renders match what is on screen.

### New

- FormShot asks about unsaved changes before it closes, quits, updates, or opens another project.

### Fixed

- "Save projects as you work" now saves a project that already has a file.
- A document with unsaved changes that is replaced stays in the crash journal.
- A long command no longer restarts the engine and empties the open project.
- Saving keeps the HDRI of every shot.
- Final renders use IES light profiles.
- Every render of the open project, shots, spin exports and farm jobs included, draws the moment shown on the timeline.
- Movies, frame numbers and movie options in the render queue; each camera gets its own file when all cameras are rendered.
- 16-bit and EXR output, cutouts, motion blur in media, spectral volumes and the depth pass. A still EXR names its colour primaries.
- Re-imported models keep shared meshes, and OBJ names with `#` stay whole.
- On the desktop, Open works on the chosen file.
- Selected text can be copied from the right-click menu again, and menus and popups open in place in a zoomed browser tab.
- Shell tabs in the Linux AppImage use your own libraries; on Windows, programs opened from FormShot stay open after it quits.
- Agent dock 2.4.2, terminals, saved provider keys and Android file handling.

### Checked

- Window type check and build, `./formshot i18n check`, `./formshot agents check`, the engine's clippy and tests, its self-test with a software GPU, and the backend tests against a built engine (306 passed). The desktop shell compiles for Linux, Windows and macOS, and the Android sources type-check. Not run: the installed app on any system, an Android build, a real GPU.

## 0.34.1 · 2026-12-23

A small fix release: a right-click no longer opens the browser's menu.

### Fixed

- Right-clicking the window no longer opens the browser's menu (Back, Refresh, Save as, Print). Text fields and the terminal keep Cut, Copy and Paste, and FormShot's own right-click menus work as before.

### Checked

- `npm run build` and `./formshot i18n check`. The built window in headless Chrome, with a stand-in for the service's answers: Home, Preferences, the workspace, the command palette, the File menu, the agent dock with a terminal and the splash page were right-clicked point by point. Not run: the engine and service tests, `./formshot agents check`, which needs the built engine, and the installed app on Windows, macOS and Linux.

## 0.34.0 · 2026-12-23

The window lines up with the rest of the Form family, Windows starts faster and more surely, and one command runs the MCP server.

### New

- Agents: `formshot run mcp` starts the MCP server from the launcher and from the installed app's service, `formshot-engine-backend run mcp`. The installed one lists its tools with no window open and opens FormShot for the first tool call. `run mcp --check` prints the app, its version and the number of tools, then ends. `mcp` and `--mcp` do the same.
- Preferences: all 26 themes of the Form family, in the same order in every app; FormShot's own are under More looks. New here: Graphite, Dusk, Fjord, Aurora and Cocoa; Ember, Violet Haze, Slate, Mono Ink, Deep Ocean, Rose Noir, Terminal Green and High Contrast are offered again.
- Preferences: Agent Programs has "Show agent dock tour again". The tour now shows once, the first time the agent dock opens, and has a Skip button. It does not come back after a restart or an update.
- Preferences: the window moves by its title and opens again where you left it.
- Home: the side panel can be sized with the keyboard, and a double click on its edge puts the width back.

### Changed

- Every list in the window is FormShot's own, in the colours of the theme, instead of the one the system draws.
- The Preferences button is the family's gear and is the last button of the top bar.
- Windows: the service is installed as a folder of files instead of one file that unpacked itself at every start.

### Fixed

- The theme, the panel sizes and other window choices are kept when FormShot starts on another port.
- Windows: two ways a start could hang are closed. The service no longer asks a part of Windows (WMI) that may never answer, and nothing it loads or starts can wait on the pipe to its window, which stopped FormWav on one PC. Neither was reported for FormShot.
- Keys: opening FormShot or its Preferences no longer opens the system's password store. It is asked only when a key is saved, removed or used.
- Preferences: Escape closes the window after a press on an empty part of it.

## 0.33.0 · 2026-12-22

People in the scene: whole characters with hair, eyes, mouth, poses, motion and real clothes, from form3d 0.17.2, and skin with much less noise.

### New

- Scene menu, Characters...: a window that adds a character and changes the selected one. Bodies: Blender Studio's realistic female (the first choice) and male and stylized female and male, the Momentum Human Rig and MPFB2 with body sliders, and Ellie from Sprite Fright in two hair styles with her own textures and clips. A character has skin, pores and lines, eyes, hair, brows, lashes, a mouth on the slider bodies, full body, hand and (on MHR) face poses by amount and mirrored, and idles that can play along the timeline.
- Clothes are real garments with a mesh and thickness of their own, sewn in FormFabric. After every pose they are moved clear of the body, and the skin they cover is left out while they are worn. Only garments that passed the collision check on a body are offered on it, and two together only when that pair passed.
- The stylized female always wears the plain base layer of form3d-basemeshes 0.1.1, as an opaque part of her own: in the viewport, renders and exports, as a character, as a base mesh, and when her body comes over a live link.
- Base meshes: heads (child heads on their own among them), skull, skeleton, hands, feet, eyes and jaws as models.
- Character packs download only when you ask, are checked by SHA-256 before use, and can be removed. None comes with the app.
- `character.list`, `character.add`, `character.update` and `character.add_model` do the same for agents and scripts.
- MHR's pose correctives are off. Turning them on asks first: they may be covered by third-party patents.
- About shows the credits of the characters, poses and base meshes. The code of conduct has an Acceptable use section.

### Fixed

- Skin keeps most of its coloured speckle out: a random walk draws its flights from one channel and weighs its whole path over all three. Both engines draw the same.
- Hair of more than nine segments a strand gets a box per segment in the curve tree. A head of long hair that did not finish one sample in six minutes now takes 0.8 seconds a sample at 240 by 240.
- Live links: hair sent again with other strand colours or thickness arrives; it was counted as unchanged.
- At 1280 by 800 the Render button is no longer cut off, and editor windows stay inside the app window when it shrinks.

### Changed

- FormShot pins form3d 0.17.2 (`native/form3d.json` is its record). GNM's head is not offered, since FormShot edits no heads.
- A model export writes a playing character as it stands at the playhead.

### Limits

- Tank top and shorts are offered on both realistic bodies and a tank top on both stylized ones. The Momentum Human Rig and MPFB2 have no garment yet.
- The Blender and slider bodies play two idles; other clips are Ellie's own. An export holds one pose, without a skeleton.
- Skin still needs more samples than other materials, or the denoiser (S-formshot-011). The GPU engine's first shader compile on a software driver takes more than 2.5 GB (S-formshot-015); graphics cards were not measured.

## 0.32.0 · 2026-12-21

Window panels for the character commands of 0.28.0 to 0.31.0, toon outlines that stay on their edges, and the round 4 screenshot fixes.

### New

- Material page, Character look: a Skin tab (melanin, eumelanin share, epidermis, blood volume, oxygenation, a dry-run swatch and scatter radius, Apply), an Eye tab (cornea material, eye part and its axis, iris colour and brightness, ring blend, pupil, cornea size, vessels, seed, map size, Bake) and a Makeup tab (face part, the face chart's points picked on the face in the viewport, a layer list with kind, colour, opacity and order, map size, Bake). They run `material.skin_from_pigment`, `material.eye_from_look` and `material.makeup`.
- Scene menu: Add Toon Head, Toon... (head colour, height, lighting; outline width, crease angle, ink, silhouettes, creases, open edges, selected parts only, Draw and Clear outlines) and Character Clip... (a clip by path or chosen file, its facts and joint tree, binding by joint name under a group or per joint, start, cycles, in place, clip space).
- Lighting: Add light offers the studio kinds (softbox, key disk, close light, flag) with azimuth, elevation, distance, grid and the light a flag cuts; the light list names studio lights by kind and shows flags with what they cut.
- `material.eye_from_look` takes `eye_part` and `forward` to write the eye projection's uvs on a part, and warns when a part wearing the eyeball has other uvs. `scene.summary` gives nodes their `studio.*` and `toon.*` metadata as `tags`; a gridded softbox and a flag's blocked light are recorded there.

### Fixed

- Toon outlines on a cube follow its edges: a strand that fits the curve layout keeps every authored point (its longest spans are split to make up the count) instead of being resampled by arc length, and outlines are cut into pieces of at most 65 points.
- The eyeball's sclera scattering is on (weight 1, it stayed 0) and the eye map is on its subsurface colour too.
- `anim.sample` without a target says so and lists the target forms.
- Home's demo previews load (they were requested before the signing key arrived and got 403); Preferences' folder rows wait and retry instead of saying the service is not reachable; a seek typed in the console moves the transport bar and playhead.

### Limits

- Skin from a pigment stays noisy: the CPU random walk is noisy on skin values at these samples, and frg-look's subsurface colour for the pigment skin is the dermis part only, far darker than its base colour (filed for form3d). The GPU engine's memory on llvmpipe (S-formshot-015) is not changed. A mapped subsurface colour (makeup, the eye map) renders on the CPU.

### Checked

- See the round 5 hand-back: the CI jobs run locally, and window, viewport and offscreen CPU renders for each issue, looked at.

## 0.31.0 · 2026-12-21

Studio lights for people and products, and characters with motion: form3d's skeletal clips played on parts, and motion streamed over a live link.

### New

- `studio.add_light`: one studio light around the subject as one step, placed by azimuth, elevation and distance, aimed at its centre and sized to it: a softbox (area rectangle, soft edge; `grid` narrows its spread to 50 degrees), a key disk, a small close light, or a flag. A flag is a black card the camera does not see; with `block` it stands between that light and the subject and is written into every other light's shadow exclusions, so it cuts only that light. Uses existing light shapes and links, so both engines render it.
- `anim.set_track`: every key of a target's track in one command, replacing the keys it had. Baked and streamed motion use it instead of one `anim.key` step per key.
- `anim.clip_info` and `anim.apply_clip`: read an F3CLIP skeletal clip (form3d's motion format, from a file or base64) and play it on nodes bound to its joints (by a list, or by node names matching joint names), each node following its joint's motion relative to the clip's first frame, in a space a node gives, from a start time for a number of cycles, with in-place playback as an option. A node under another bound node follows relative to it. The result is ordinary translation and rotation keys, one undo step, and the timeline grows to hold it.
- Link protocol 2 carries motion: `link.sync` takes `time`, which keys every placement the sync sends (a client streams one sync per frame), and `clips` with upserts' `motion {clip, joint, start?, cycles?, in_place?}`, which bind objects to a sent clip as `anim.apply_clip` does, in the link group's space. Every clip and motion field is checked before the document is touched; the reply counts `keyed` and `animated`.
- form3d's `frg-motion` 0.13.0 is linked from the pack, with frg-pose, frg-body, frg-drive, frg-anim and frg-core under it. NOTICE.md carries their rows and the Momentum Human Rig joint limits notice that frg-pose's embedded data needs. No new crates.io dependency.

### Changed

- FormShot pins form3d 0.14.0 (`native/form3d.json` is the 0.14.0 pack's record, byte for byte); frg-look and frg-toon are the same crates as in 0.11.0.

### Limits

- A flag cuts only the lights that exist when it is added; later lights are not linked (`light.set_links` edits the lists). FormShot ships no clips and has no skinning: a character is parts per bone, or groups. An unbound parent of a bound node stays still. Outlines from `toon.outlines` do not follow the motion. The window has no panel for these commands yet.

### Checked

- `cargo clippy` of fsh-scene and fsh-commands (no warnings), `cargo build --release --locked -p fsh-cli`, the fsh-commands integration tests (12 passed), `./formshot agents sync` and `check` (289 commands), `./formshot notices --check` (only the 45 crates known to carry no licence file). Dispatch sessions: studio lights on a ball (a gridded softbox, a key disk, a close light, a flag blocking the softbox with the other two lights excluding it, undo and redo, refusals for `block` on a light and an out-of-range elevation and power), then a CPU render looked at; a Rocketbox walk clip from the form3d-motion pack, kept outside the tree: `anim.clip_info`, bound by names and by a list, two cycles (486 keys, travel carried on), joint rotations read back with `anim.sample` (thigh about 16 degrees, forearm about 36 at 0.6 s), undo and redo, refusals for an unknown joint, bytes that are not a clip and two keys at one time; and over the link three streamed syncs with `time` and one sync binding two objects to the clip, plus a refusal for a clip the sync does not carry. Not run: a render of the moving character, a GPU render of any of this, the window, Windows and macOS.

## 0.30.0 · 2026-12-21

Toon rendering on form3d's toon crate: a stylised head with flat toon colours and ink outlines.

### New

- `toon.head`: a stylised head from form3d's generator as one step, a group with the skin and neck (its colour with the painted mouth baked into a map) and the eyeballs in almond openings (form3d's eye texture). Unlit by default: flat colours that read as themselves, hidden from bounce light so the head neither lights nor tints the scene, while it still casts shadows. `lit` makes it matte instead.
- `toon.outlines`: ink outlines (silhouettes, creases sharper than a set angle, open edges) of any parts as seen from the active camera, kept as strand parts under each part in a shared Toon ink material, so both engines draw them. Running it again replaces the parts' outlines; `clear` removes them.
- form3d's `frg-toon` 0.11.0 is linked from the pack, with its NOTICE row.

### Limits

- Outlines follow the camera only when the command runs again; animation does not refresh them. Lit surfaces get no banded (cel) shading yet. The window has no panel for these commands yet.

### Checked

- `cargo clippy -D warnings` of fsh-commands, `cargo build --release --locked -p fsh-cli`, the fsh-commands integration tests (12 passed), `./formshot agents sync` and `check` (285 commands), and a dispatch session: a toon head with a set eye look, a cube, the camera, outlines twice (461 segments over 3 parts, the second run removing the first's 3 parts), undo and redo, then a CPU render looked at (flat skin, painted mouth, eyes, outlines on the head, neck and cube). The first head call refused the default 1024 by 512 mouth map, which was fixed before this commit. Not run: a GPU render of the toon scene (the GPU engine's kernel with material programs was killed for lack of memory on this shared machine, as was the unchanged shoe demo, so no GPU parity is stated), the window, Windows and macOS.

## 0.29.0 · 2026-12-20

Fibres and authored hair on the GPU engine.

### New

- The GPU engine renders grown fibres (velvet, felt, fur) and strand parts (hair from Alembic, USD, live links and GoF folders): the curve tree the CPU builds is packed into a fibre block of the tables buffer, walked in WGSL beside the triangles, and shaded with a WGSL port of the hair and fibre BSDF, with the material read at each fibre's root and strand colours along each strand. No new storage binding; both traversal paths (software BVH and ray queries) see the fibres.

### Changed

- The GPU refuses fibres (code `fibres`) only together with cutaways or rounded edges, or past the fibre block's index range; a fibre block that does not fit the device's table binding sends the job to the CPU with the reason, as any oversized table does. Strand colours no longer count as varying vertex colours.
- `transport.features` now reports fibres as rendered by the GPU.

### Parity

- On llvmpipe through GL at 320 by 240, mean absolute difference from the CPU picture per channel (red, green, blue): a wide fur and strand scene 0.00088, 0.00071, 0.00061 at 16 samples and 0.00065, 0.00052, 0.00045 at 64; a close-up of 400 dense strands 0.0083, 0.0049, 0.0013 at 16 samples and 0.0048, 0.0028, 0.0008 at 64. The close-up misses the 0.005 rule on red at 16 samples: the GPU intersects segments in f32 where the CPU uses f64, so grazing rays in dense hair pick a neighbouring fibre and the paths decorrelate. The image means agree within 0.0001 and the difference falls with samples, so it is noise rather than bias; the rule itself is unchanged.

### Checked

- `cargo check` and `cargo clippy -D warnings` of fsh-accel and fsh-render-gpu, the fsh-accel BVH tests (4 passed), `cargo build --release --locked -p fsh-cli`, `formshot-engine selftest` (both devices pass) and `bench` (GPU within 0.00001 of the CPU, unchanged), the parity renders above, a spectral render of the strands on both engines (same noise-level difference, equal means), render passes with fibres on the GPU, a spectral fur scene that the GPU hands to the CPU because its tables pass the 128 MiB binding, `transport.features` on the fur and strand project (fibres: the GPU renders, no refusal), and `./formshot agents sync` and `check`. The GPU ran only on a software driver (llvmpipe, GL). Not run: ray queries (no such device here), Vulkan, a hardware GPU, the window's WebGPU engine, Windows and macOS.

## 0.28.0 · 2026-12-20

Characters dressed from form3d's look model: skin from a pigment state, eyes from the eye schema and makeup layers.

### New

- FormShot now builds against form3d 0.11.0: `setup/form3d.py` fetches the pack named by `native/form3d.json`, checks its SHA-256 and unpacks it to `vendor/` (git ignores it; `FORM3D_ARCHIVE` names a local copy). Every engine build script and CI's test job run it first. The engine links the look crate `frg-look` alone.
- `material.skin_from_pigment`: a skin from melanin, its eumelanin share, epidermis thickness, blood volume and oxygenation through form3d's spectral pigment model. The base colour is the pigment's own, or an authored albedo carried to the pigment by its gain; subsurface colour, radius and per-channel scale come from the diffusion profile; the broad skin lobe, the oil coat and fuzz follow. `dry_run` answers the values only.
- `material.eye_from_look`: the eyeball gets a baked map of the sclera with vessels, the procedural iris and the pupil on form3d's front-hemisphere projection, with the sclera's scattering; the cornea becomes the clear shell (index 1.376).
- `material.makeup`: foundation, concealer, blush, contour, highlight, bronzer, eyeshadow, eyeliner, brow tint, lipstick and lip gloss, placed on a face chart fitted from the eyes (and optionally the nose tip, mouth, mouth corner and chin), baked over a face part's base colour, roughness and coat into maps on its uv set; over a skin's subsurface colour too when the material scatters.
- Each of the three is one undo step; maps are kept inside the project.

### Changed

- `THIRD-PARTY-NOTICES.txt` and NOTICE.md carry glam 0.34.3, which frg-look uses; NOTICE.md lists the form3d pack record and frg-look.

### Limits

- A skin with a makeup map on its subsurface colour renders on the CPU engine (the GPU refuses subsurface maps, as before). Shimmer has no input yet. The eye map assumes eyeball uvs on form3d's front-hemisphere projection. The window has no panel for these commands yet; agents, scripts and the command line reach them.

### Checked

- `cargo clippy -D warnings` of fsh-commands, `cargo build --release --locked -p fsh-cli`, the fsh-commands integration tests (12 passed), `./formshot agents sync` and `check` (283 commands), `./formshot notices --check` (no missing notice besides the 45 crates without licence files reported before), and a dispatch session: a pigment skin (dry run and written), makeup with blush, lipstick and eyeshadow over that skin on a 96 by 48 sphere at 512 pixels (256,704 texels covered, 10,167 made up), an eye look on an eyeball and a cornea, undo and redo, then a CPU render that shows the makeup on the skin and the baked iris map looked at. The engine built for these checks also held this branch's uncommitted 0.29.0 GPU fibre code. Not run: the window, the desktop build, a GPU render of these materials, Windows and macOS.

## 0.27.1 · 2026-12-20

Third-party notices for the Alembic reader.

### Changed

- `THIRD-PARTY-NOTICES.txt` is regenerated and now carries memmap2 and ogawa-rs, which 0.27.0 added with their NOTICE.md rows only.
- ogawa-rs 0.4.0 ships no licence file, so its upstream MIT and Apache-2.0 texts are kept in `setup/licence_texts/` and written into the notices file by `./formshot notices`.

### Checked

- `./formshot notices --check` names no missing notice; it still lists the 45 Windows, Apple and webview crates that carry no licence file, as before. No code, lock or behaviour changes besides the version.

## 0.27.0 · 2026-12-20

Authored hair: strand parts from Alembic, USD, live links and GoF folders, rendered on the CPU.

### New

- Strand parts: a part can hold strands (hair, fur) with a radius and an optional colour per point, rendered with the curve primitive and the hair and fibre model that grown fibres use. The material's own fibre colour wins, then the strand colours, then its base colour.
- Alembic import (`.abc`): every Curves object becomes a strand part, with its widths and an `arbGeomParams` colour.
- USD import reads BasisCurves as strand parts (linear, and cubic Bezier, B-spline and Catmull-Rom sampled along their basis).
- Live link protocol 2: an upsert may send `curves` instead of a mesh.
- A GoF entry may be an Alembic or USD file of curves.
- Projects keep strands in mesh layout 1.1; triangle meshes are written exactly as before.

### Limits

- Strands render on the CPU engine; the GPU hands such scenes over with the reason shown (the GPU port is planned). The window's raster viewport does not draw strands yet.
- Alembic placements (Xform) and animation are not read, and cubic Alembic curves are drawn through their control points.

### Checked

- `cargo clippy -D warnings` of the touched crates, the fsh-commands integration tests, `cargo build --release -p fsh-cli`, `./formshot agents sync` and `check`, `npx tsc --noEmit -p frontend`, `./formshot i18n check`, CPU renders of 300 coloured strands sent over a live link and of a USD file with BasisCurves and a mesh, a GoF folder whose entry is that USD file, a strand project saved, reopened and resaved byte for byte (mesh layout 1.1), an older project resaved with only its writer version changed, the GPU handing a strand scene to the CPU with the reason, and `formshot-engine bench` on llvmpipe through GL (GPU within 1.05e-5 of the CPU). The GPU ran only on a software driver. Not run: an Alembic file (none was at hand to read), the window, Windows and macOS.

## 0.26.0 · 2026-12-20

Live link protocol 2 with whole materials, and MaterialX beside a GoF model.

### New

- Live link protocol 2: a material sent with an object may start from a material type or a library preset and carry surface parameters and texture slots, with the images kept inside the project. Protocol 1 clients are read exactly as before.
- The link's material policy: `first` (the default, as before) or `client`, which keeps writing the link's materials on every sync until you change one in FormShot; from then on it is yours. `link.hello`, `link.sync` and `link.status` show it, and a sync counts the materials it updated or left alone.
- A GoF entry may bring its materials as a MaterialX document beside its model (named in the entry, or with the model's name): opening the hand-off gives the parts the sidecar's materials of the same name, subsurface, coat, fuzz and maps included, in the same undo step.

### Checked

- `cargo clippy -D warnings` of fsh-commands and fsh-io, `cargo check` of fsh-scene, the fsh-commands integration tests, `cargo build --release -p fsh-cli`, `./formshot agents sync` and `check`, a protocol 2 session through `formshot-engine dispatch` (a preset with a surface change and two textures, a type, a protocol 1 material, a client update, a resend that changed nothing, an edit in FormShot that the next sync left alone, and three malformed materials refused), and a GoF folder with a GLB and a MaterialX sidecar opened with `handoff.open`. Not run: FormFabric or another sender (they change later), the Blender add-on, the window, Windows and macOS.

## 0.25.0 · 2026-12-20

Skin and eye materials: texture maps for subsurface scattering and fuzz, five new material types and fourteen presets.

### New

- Texture slots and graph outputs for the subsurface weight, colour and radius scale and the fuzz weight, colour and roughness. A subsurface map says where light sinks in and how far each colour travels; light that enters takes the values of the point where it entered. A weight map works on a material whose own weight is 0, so only the mapped areas glow.
- Material types Skin, Cornea, Sclera, Iris and Tear film. Skin is a full subsurface walk with the coat as its thin oily layer and a little fuzz for fine hair; an eye is built from a refracting cornea shell over a recessed iris, in the sclera, with a tear film along the lid.
- The library's Skin and Eye categories: six skin tones and eight eye presets (cornea, tear film, sclera and five iris colours), all values FormShot's own.
- glTF sheen textures and a texture set's sheen map now drive fuzz.

### Changed

- Scenes with a material whose subsurface is driven by a texture or graph render on the CPU engine, and the reason is shown; fuzz maps render on both engines.

### Checked

- `cargo check` of the touched crates, the fsh-commands integration tests (12 passed), `cargo build --release -p fsh-cli`, `npx tsc --noEmit -p frontend`, `./formshot i18n check` (40 lists complete), `./formshot agents sync`, `library.list` reading all 325 presets with no warning, CPU renders of a skin sphere, a thin skin disc lit from behind, a ball with subsurface weight and colour maps and an eye assembly, the self-check `formshot-engine bench` on llvmpipe through GL (GPU within 1.05e-5 of the CPU), and a skin and fuzz-map scene rendered on both engines (mean absolute difference 7.5e-8). The GPU ran only on a software driver. Not run: the desktop build, the window in a browser, Windows and macOS.

## 0.24.0 · 2026-12-15

FormShot for Android, Chat through the language model provider of your choice, OpenCode and Ollama in the agent dock, and FormShot's own titlebar on Linux and Windows.

### New

- FormShot for Android (Android 14 and newer, arm64): the same window, service and Rust engine, running inside the app. The window takes the desktop layout on a wide screen with a mouse, touch-sized controls on tablets and one column on phones, with the full menu row scrolling sideways when narrow. `.fshot` projects and models open from other apps, and exports and pictures are saved to the device. Chat works through a provider; the dock's Termux tab starts Claude Code, Codex, OpenCode and Grok Build when Termux has them, or shows the two setup steps, and an Ollama tab reaches Ollama by its address. The terminal, plugins, reading STEP and IGES, Open Image Denoise and movies through ffmpeg need programs Android does not let an app run, and say so. Other Form apps signed with the same key find FormShot's engine and its MCP endpoint through its engine provider.
- Preferences > Agents > Providers: OpenCode, OpenCode Go, Anthropic, OpenAI, xAI, Google, OpenRouter, Ollama, LM Studio and your own OpenAI-compatible providers, each with its address, model (typed, or picked from the provider's model list) and key. Chat answers with The chosen provider speaks each provider's own format, and for OpenCode picks the endpoint each model is served on.
- OpenCode and Ollama in the agent dock, the Agent menu, More agents, the Install commands and Preferences; OpenCode tabs reach FormShot's tools, Ollama tabs run the model chosen under Providers. `./formshot agents install` registers FormShot with OpenCode too.
- Linux and Windows: FormShot's own titlebar with its icon, the menus, the project's name in the middle, minimise, maximise or restore and close, dragging, double-click to maximise and resizing from every edge. Linux: Preferences > Workspace > Use the desktop's titlebar, from the next start.
- Hand-off settings say which Form apps are installed through FormPortal, wherever its apps folder was moved.

### Changed

- Grok is named Grok Build everywhere.
- macOS keeps its menus in the menu bar at the top of the screen only; the Menus in Window choice is gone.
- The Chat tab's local model setting becomes your own provider, Local model, on first start, with its key moved out of `prefs.json`.

### Fixed

- Keys are no longer kept in plain text: they go to the system's password store, or, where there is none, to an encrypted file only your account can read, with its key kept apart.

### Checked

- `./formshot i18n check` (40 lists, complete in every language), `npm run build`, `cargo check --locked` and `cargo clippy --locked -- -D warnings` for the desktop shell, `cargo check` of the engine module for `aarch64-linux-android`, the service tests (306 passed with the engine built), `./formshot mcp` answering `initialize` and `tools/list` (93 tools), the Android service started on this computer with a random key, and `./gradlew help` for the Android project. Not run here: the APK build (FormCompiler builds it), a device, Termux, the frozen desktop service, Windows and macOS, and a live provider reply.

## 0.23.0 · 2026-12-11

Grok Build gets FormShot from its own settings file, and the language check reads every module's string list.

### New

- `./formshot agents install` registers FormShot with Grok Build too: `[mcp_servers.formshot]` in `~/.grok/config.toml` (`$GROK_HOME/config.toml` when GROK_HOME is set), so Grok started anywhere, not only in this folder or FormShot's dock tab, sees FormShot's tools. Only FormShot's own table is replaced; every other table and line of the file stays as written, the old file is kept as `config.toml.bak`, and a server named formshot that FormShot did not write is left alone. `./formshot agents install grok` does Grok alone.

### Fixed

- `./formshot i18n check` checked every language only against the app's own 49 strings, so a module's table (dock, home, menu, settings and 30 more) could miss keys and still pass. It now checks each of the 35 string lists against its own tables and reports, per list and per language, the missing and extra keys, a missing table, a table for a language the app does not load and any placeholder mismatch; any gap fails. CI runs it.

### Checked

- `./formshot i18n check` on this tree (35 lists, 3186 strings, complete), and on a copy outside the repository with a key removed, a key added, a table deleted, a stray regional key and a misnamed table (each reported, exit 1). `./formshot agents install grok` and `--dry-run` against scratch home folders: a new file, a file with other tables and comments, an older formshot entry with sub-tables, a foreign formshot server, an inline table, a broken file and GROK_HOME. Not run here: a real Grok Build session reading the file, Windows, and `formshot.bat agents install`.

## 0.22.0 · 2026-12-11

The FormAI family release: Grok as the fifth agent, Install buttons, Windows starts that never trip over the command interpreter, the AppImage on Wayland and in the applications menu, interface size, and 26 themes with FORM-DARK.

### New

- Grok (xAI's Grok Build, the `grok` program) is the fifth agent program beside Claude Code, Codex, Cursor and Antigravity: a Grok tab in the agent dock, Agent > Grok, a Grok row and program path in Preferences > AI agents, and its tab connected to FormShot's tools through a `.mcp.json` of its own that is removed when the tab closes.
- Install buttons: a program that is not on this computer gets Install <Program> in the dock's More agents (and Claude Code's note gets one too), which runs the maker's own installer in a dock tab with the command shown at the top, then opens the program when it is found. The palette and the Agent menu have Install Claude Code, Install Codex, Install Cursor, Install Antigravity and Install Grok.
- The shared agent dock is module 2.3.1 and the shared program finder is 1.2.0. When the dock opens with no tab, it opens Claude Code when it is installed.
- Interface size: Preferences > Interface > Interface Size with 75, 90, 100, 110, 125 and 150% and a custom size from 50 to 200%, and View > Zoom In, Zoom Out and Actual Size with Ctrl or Cmd and +, - and 0. The desktop app zooms the window itself before the page paints, so text stays sharp and nothing jumps.
- 26 themes, among them FORM-DARK and the new Paper, Mist, Sage and Blossom light themes; 13 of the 26 are light. New users start on FORM-DARK with FormShot's own accent, `#6687ff`. Existing users keep their saved theme and accent exactly, and can switch at any time; a saved Ember, Violet Haze, Slate, Mono Ink, Deep Ocean, Rose Noir, Terminal Green or High Contrast keeps working although the picker no longer lists it.
- Linux AppImage: FormShot adds itself to the applications menu with its icon the first time it starts, says so once with a Remove button, and Preferences > General has "Add to the applications menu (AppImage)" to turn it off or on at any time. deb and rpm keep their own entry.

### Changed

- AMOLED Black is true black throughout (panels and backgrounds `#000000`, darker fields and borders); text and switch knobs drawn on the accent colour turn black or white by contrast, so they stay readable on any accent.

### Fixed

- Linux AppImage no longer crashes at start on Wayland desktops; it uses the system's Wayland libraries when present; FORMSHOT_BUNDLED_WAYLAND=1 keeps the AppImage's own copies; deb, rpm and Flatpak are not affected.
- Windows: Claude Code, Chat and Codex start when their program is a .cmd or .bat that the command interpreter would have refused: the instructions go in a file, the connection settings in a private file or in words the interpreter passes, spaced paths fall back to short names, and a first prompt with special characters is typed into the tab once it is ready.
- Chat sends your message to Claude Code on standard input, never as a command-line word, so no character in it can be refused or seen in a process list.
- Windows: the Terminal tab starts your shell even when COMSPEC is in quotes or names a file that is gone.
- Windows: installing or uninstalling FormShot ends a running FormShot engine first, so its files can be replaced without a stray error.
- The Codex, Cursor, Antigravity and Grok program paths set in Preferences > AI agents are the programs the dock starts; before, they were saved but not used.

### Known limits

- `./formshot agents install` registers FormShot with Claude Code, Codex, Cursor and Antigravity; Grok picks FormShot up from the `.mcp.json` of this repository's folder and from its dock tab, not yet from a user-level setting.
- In a browser tab (not the desktop app) the interface size uses CSS zoom, which does not scale heights measured against the window, so large sizes can crop the Preferences dialog there.

### Checked

- The service's tests with the engine built (306 passed), the window type check and build, `./formshot agents check` (dock 2.3.1 hashes, manifest, skills and MCP configs), every translation table complete for its namespace, `cargo clippy --locked -- -D warnings` over the desktop shell on Linux, and the window at 75% and 150% in headless Chrome. Not run here: Windows, macOS, a real Wayland desktop, a real AppImage, real installs of the five programs and signed builds.

## 0.21.0 · 2026-12-09

Vertex colours, and spin movies.

### New

- Models whose vertex colours vary across a part (scanned or painted meshes, PLY and STL with facet colours, glTF COLOR_0) render with those colours: the CPU path tracer multiplies each material's base colour by the colour blended across every triangle. One colour per part is still folded into the material, as in 0.16.2, and the mesh then keeps no colours.
- Export Spin Viewer also saves one turn as `spin.mp4` (H.264) and a looping `spin.gif` next to the frames, the sprite sheet and the page, at 12 frames a second by default (36 views turn once in 3 seconds). A Movies section in the window turns each on or off and sets the frame rate; `export.spin` takes `video`, `gif`, `fps` and `gif_width` (1280 by default).

### Known limits

- The GPU engine does not read vertex colours yet: a scene with a part whose colours vary renders on the CPU, and `transport.features` lists `vertex_colours` as refused on the GPU.
- The movies need ffmpeg (the same one movies and `video.encode` use). Without it, or for a transparent spin, the viewer and frames are still written and the status says why the movies are missing. With several rows the movies turn along the starting row only.

### Checked

- A cube with red, green, blue and white corners on every face rendered with the colours blended across each face; the vintage camera with one colour per part imported with its colours folded, no colours left on its meshes and no GPU refusal.
- A 36-view spin wrote `spin.mp4` (H.264 High, yuv420p, 36 frames at 12 frames a second, 3.0 s, the same shape as the reference turntable) and `spin.gif` (36 frames); `gif_width` 320 gave a 320 by 180 GIF; a transparent spin finished with both movies skipped. The window's Movies section, its duration line and its transparent state were tried in headless Chrome.

## 0.20.0 · 2026-12-09

Chat on a local model.

### New

- Preferences > Agents > Chat answers with: Claude Code or a local model. A local model runs on this computer through any OpenAI-compatible server (Ollama by default, LM Studio, llama.cpp), with no account; set its address and model name on the same page. It gets FormShot's 25 curated tools, runs them like Claude does in the Chat tab, and answers in the same Chat pane with the same tool rows and Stop.

### Known limits

- The model must be able to call tools; small models do best with short, concrete requests. Pictures a tool makes are not sent to the model.

### Checked

- Against a stand-in OpenAI-compatible server on loopback: the tools offered, two tool calls run in FormShot (one refused for its arguments and handed back to the model), the answer shown, the usage counted, Stop, and a server that is not running answered with how to start Ollama. The service's tests, the window type check, all 23 settings tables.

## 0.19.0 · 2026-12-09

The material library grows to 311 measured presets.

### New

- 61 presets, all derived from measured data like the first 250 (refractiveindex.info at the same commit, the same CIE conversion), each citing its source:
  - 14 metals and metallic compounds: zirconium, manganese, indium, germanium, silicon and gallium arsenide wafers, titanium carbide, vanadium nitride, graphite, purple gold (AuAl2), platinum aluminide (PtAl2), and gold-silver alloys Au90, Au70 and Au40.
  - 23 new finishes of measured metals: brushed, satin and bead blasted chromium, platinum, palladium, tungsten, titanium nitride, silver, gold, nickel, cobalt, zinc, brass, rhodium, molybdenum, niobium, iridium, rose gold, magnesium, vanadium and zirconium.
  - 9 Schott optical glasses (N-SF6, N-SF5, N-LASF9, N-LAK9, N-SK16, N-BAF10, N-FK51A, N-PK52A, N-K5) and 5 optical crystals (calcium, magnesium, barium and lithium fluoride, zinc sulfide).
  - 5 gem materials (synthetic rutile, calcite, strontium titanate, lithium niobate, colourless spinel), 4 solvents (acetone, methanol, ethylene glycol, toluene) and cellophane film.
- Categories now: Metal 110, Plastic 39, Glass 31, Paint 22, Rubber 9, Fabric 13, Wood 10, Stone 10, Ceramic 10, Liquid 21, Gem 27, Emissive 9.

### Checked

- The conversion reproduces existing presets to the last stored digit before any new one was made; the index generator rebuilds the old index byte for byte. The engine lists 311 presets with no warnings; eight new thumbnails rendered and looked at. Materials whose data failed the library's rules (visible coverage, handbook reflectance, plausible dispersion) were left out and are listed in the engine's HASHOUT log.

## 0.18.0 · 2026-12-09

The HDRI editor.

### New

- Scene > HDRI Editor: exposure, temperature, tint, saturation, contrast, blur and rotation for the environment picture (an HDR or OpenEXR image, the built-in studio or a uniform colour), with a live preview. Save as new HDRI writes a Radiance `.hdr` into the project's `hdri` folder with the environment's brightness and, by choice, its pins baked in, and lights the scene with it; Undo goes back.
- Engine command `environment.edit` for agents and scripts: a preview, a file, or both, and `apply`.

### Known limits

- The sky cannot be edited this way (its sun is a separate light).
- A pin hidden from the camera becomes visible once baked.

### Checked

- The headphones demo on the studio at brightness 0.8, rotated, with a 400-nit pin: baked and applied with no edits, it renders within 0.05 of 255 of the original; the uniform-colour environment renders identically. The window in headless Chrome on the helmet demo: preview, sliders, Save as new HDRI written and applied.
- Engine command tests, the service's tests, the window type check, all 23 tables of the new strings.

## 0.17.0 · 2026-12-09

Light groups: change the lighting of a render after it is done.

### New

- Render > Light Groups: one picture per group of lights, rendered through the queue into the project's `renders/lightgroups`, then mixed with an on switch, an exposure (-4 to +4 stops) and a tint per group, with a live preview and Save picture. Each light is a group of its own unless it is given a group name in the window; the environment and glowing materials are groups of their own. Light adds up, so the mix with every group on matches a normal render. Works on both path tracers.
- Engine commands `lightgroup.list`, `lightgroup.render` and `lightgroup.compose`, for agents and scripts as well; a light's group is its `light.group` metadata.

### Known limits

- Each group is its own render, so light groups take as long as one render per group.
- A shadow-catcher floor keeps the environment's shadows only in the mix.

### Checked

- The toy car demo: its six groups (four lights, the environment, emissive surfaces) sum to a normal render (mean 0.0585 against 0.0584 in the float files; 1.4 of 255 after developing). The window in headless Chrome: groups and lights listed, six jobs queued, the preview, the key light off, the picture saved.
- Engine command tests, the service's tests, the window type check, all 23 tables of the new strings.

## 0.16.2 · 2026-12-09

A fix release for models that came in white and samples that were not all taken.

### Fixed

- Import: models whose parts carry their colour as vertex colours (FormSculpt 1.28.0 exports, for one) rendered all white, because the path tracers read the material's colour and not the vertex colours. When a part's vertices share one colour, the import now folds it into the part's material; parts of one material with different colours each get a numbered copy of it. A part whose vertex colours vary still shows its material's colour.
- Viewport: adaptive sampling was on by default, so most pixels stopped after 16 samples once they looked clean while the HUD reported the sample count set for the document. It is now off by default and every pixel takes the samples that are set; it can still be turned on in Preferences > Viewport or the device menu, and a choice already stored is kept. Final renders were not affected.

### Docs

- The README, docs/FEATURES, CONTRIBUTING, SECURITY, NOTICE, BRANCHING, the wiki's Home, the harness skill and this changelog no longer say FormShot is unreleased: they name the releases so far (0.15.1, 0.15.2, 0.16.0, 0.16.1) and FormCompiler's release page, and the README badge shows the latest release.

### Checked

- The real service and engine with the window in a headless browser: a new project, a 170 MB GLB through Import a model, the import dialog and its progress, Save with Ctrl+S (the title loses its dot, the project is listed with its size), Samples on the Image page reaching the viewport, a demo opened from Home.
- The same camera imported through the service renders black leatherette, chrome and lens glass instead of white.
- The service's tests; the window type check; the engine builds and reports 0.16.2.

## 0.16.1 · 2026-12-08

A fix release: on a Mac, importing a model or starting a project could fail with "Operation not permitted".

### Fixed

- macOS: FormShot keeps projects in Documents/FormShot, and macOS could refuse that folder without asking, so importing a model or starting any project failed with "The project library could not be changed: Operation not permitted" and the Recent projects list said the service was not reachable. FormShot now tells macOS why it needs Documents, Desktop and Downloads, so macOS asks once.
- When a folder is still refused, the message names the folder and says what to do: the setting to turn on in System Settings > Privacy & Security > Files & Folders, or another projects folder.

### New

- Preferences > General > Folders: Use another projects folder. A folder you can write to is checked and kept, and FormShot uses it from its next start; empty goes back to Documents/FormShot.

### Checked

- The service's tests (242 passed); the folder preference refused a relative path, kept a real folder and went back to the default when emptied; a refused write answered with the folder and the macOS setting; every settings table holds all its strings; the window type check; the property list parses; the engine builds and reports 0.16.1.
- Not run: a macOS build and the Documents prompt itself.

## 0.16.0 · 2026-12-08

FormBlocks joins the Form apps that hand work to FormShot, and the library gains a plastic for brick models.

### Added

- Hand-offs from FormBlocks: brick models sent with FormBlocks' Send to FormShot arrive through the GoF folder like FormSculpt's and FormFabric's, named as FormBlocks. Preferences > Hand-offs has a FormBlocks row, so you can always allow it, and FormBlocks' Keep in Sync then updates the open document without asking each time. A GLB written by FormBlocks and opened directly is credited to it, with its title.
- Material library: ABS, moulded brick, in Plastic. A neutral white ABS with the soft gloss of moulded bricks (roughness 0.25, IOR 1.53), between the gloss and satin ABS presets, to recolour per part. The library now holds 250 presets.

### Checked

- The engine crate builds and its tests pass; `./formshot i18n check` reports every table complete; the preset file and the index parse, the index entry's SHA-256 matches the file; `./formshot agents sync` rewrote the references at 0.16.0.
- Not run: a hand-off from a running FormBlocks into a running FormShot window, and the preset's thumbnail render.

## 0.15.2 · 2026-12-06

Agents are told plainly which tools change files or replace the open document, and FormShot now has tests for the parts that keep it safe and working.

### Improved

- Agents: every tool FormShot offers over MCP, the 25 `formshot_*` tools and every engine command, now says whether it only reads, whether it can be repeated safely, and whether its effect is one that undo cannot take back. Directories and agent programs that check these labels no longer find them missing.
- Agents: saving, saving as, rendering to a file, exporting and stopping renders are now marked as changes undo cannot reverse, as are opening, starting and closing a document. Before, they were marked as harmless.
- Agents: the command reference for agents and for Python scripts says which commands write files or replace the document, instead of calling them undoable.
- Security: `SECURITY.md` explains the scripting channel's token: FormShot makes a new one at every start for your own scripts and plugins, and you never set it.

### Under the hood

- Tests for the engine (ray hits against a brute-force check, the render farm's encrypted connection under tampering and replay, undo and redo, saving and reopening projects, damaged project files) and for the service (the MCP tools, consent, the folders agents may use, the loopback guard, the stdio bridge, and the real service with the real engine), run on every push with the engine's self-test.

## 0.15.1 · 2026-12-05

Windows build: the install step no longer stops before the desktop build on Windows.

### Fixed

- `./formshot install` on Windows: the backend's install script looked only for `venv/bin/activate`, which a Windows Python does not make, so FormCompiler's Windows build stopped at "installing backend". It now activates `venv/Scripts/activate` when there is no `venv/bin/activate`, and makes the venv with the Python the setup suite chose. `./formshot backend` takes the same two places.
- The farm's token folder is built without an unused `mut` warning on Windows, where the 0700 mode does not apply.

### Checked

- The native workspace and the desktop shell type-check for `x86_64-pc-windows-msvc` with no warnings; the Linux engine builds and the service imports at 0.15.1.
- Not yet: the Windows desktop build itself, which only FormCompiler's Windows runner can run.

## 0.15.0 · 2026-12-05

Showcase: five demo projects replace Home's templates, the README takes the Form family layout with screenshots and renders of the demos, and the app wears the owner's new icon.

### Added

- Five demo projects in `assets/demos/`: Headphones and a Racing helmet (our own models, Apache-2.0), the chess set "A Beautiful Game" (the MaterialX Project and Ed Mackey, CC BY 4.0), the "Materials Variants Shoe" (Shopify, CC BY 4.0) and the "Toy Car" (Guido Odendahl and Eric Chadwick, CC0), the last three from the Khronos Group's glTF Sample Assets with the chess set's and the shoe's textures reduced to 1024 px. Each keeps an On black and an On white shot over one set of lights; the headphones keep a Finish variant set (Black, Silver) and the shoe a Colourway set (Midnight, Beach, Street). Credits in `assets/demos/README.md` and NOTICE.md.
- The service lists the demos as templates (`demo:<id>`, category Demo, with a credit line), serves their previews at `/api/project-templates/demo/{demo}/thumb`, and creating a project from one copies the demo into the library as a saved project of your own. The desktop bundle carries the demos beside the material library.
- `docs/FEATURES.md`: the full feature list, rendering on a device and the known limits, moved out of the README.

### Changed

- Home's Templates show the five demos with their rendered previews instead of the four built-in templates, which stay behind New project, model imports and `file.new`. Choosing a demo shows its credit and opens the copy.
- The README follows the Form family layout: a hero screenshot, a Features table of four screenshots, a gallery of every demo On black and On white, and credits for the demo models.
- The owner's new icon, a chrome flask and a black square bottle, replaces the aperture in the desktop app's icon set, the window's mark and the README.

### Checked

- tsc and vite build; the backend's demo listing, copying and refusals against a temporary library; Home in headless Chrome with the CPU throttled 4 times and a slow network: the window revealed once, every demo preview in its reserved 16:9 box, layout shift 0. The helmet, headphones, shoe and chess demos opened from Home and settled in the window's viewport, and both shots of all five applied and rendered as intended in the engine; `formshot-engine render --all-shots` rendered a demo's two shots.
- Every new string translated into the 25 languages, with regional words for es-MX and fr-CA.
- Not yet: the desktop app with the bundled demos, Windows and macOS.

## 0.14.0 · 2026-12-05

Render farm: other machines render a project's shots, configurations or frames for this one, over connections that only machines sharing one farm token can open, and every picture equals what this machine would have rendered.

### Added

- The worker (`formshot-engine worker`): renders jobs for dispatchers on other machines, each in its own engine session through the same code as `formshot-engine render`, with slots, cancel, a bundle cache and `--once`. It listens on 127.0.0.1:7740 unless `--bind` names another address: the one listening socket in FormShot that may take a network address, and only by that flag.
- The farm token (`formshot-engine farm token create`, `export`, `import`, `status`): 32 random bytes in `~/.formshot/farm/token` (0600 in a 0700 folder), shared by every machine of one farm. It never crosses the wire and no reply, log or window shows it, only an 8-digit fingerprint to compare machines.
- Farm connections: an X25519 handshake whose keys are derived with HKDF-SHA256 from the exchange and the token and confirmed with HMAC, then ChaCha20-Poly1305 records with counter nonces in each direction. A wrong token, a changed, replayed, reordered or reflected byte, or a cut stream closes the connection.
- Bundles: a project and every file it references from outside (textures and IES files by path, HDRIs, OpenColorIO configs and their LUTs, kept CAD sources) in one deterministic archive named by its SHA-256, sent to each worker once and unpacked into a size-limited cache that refuses paths out of its folder, links and oversized members.
- The dispatcher: shares a batch between workers by their slots, requeues a job whose worker drops (up to 3 tries), retries unreachable workers with backoff, and writes pictures through part files. Engine commands `farm.workers`, `farm.add_worker`, `farm.remove_worker`, `farm.token`, `farm.submit` (every shot, every configuration, a frame range or the current view of the open document), `farm.status` and `farm.cancel`; `formshot-engine farm workers` and `farm submit` on the command line.
- The window: Render > Render Farm (token status, import and export; workers with their state; batches with progress per job, cancel and Open Folder) and "Render on farm" in the Final Render window.

### Changed

- New crate fsh-farm, native only, with chacha20poly1305, x25519-dalek, hkdf, hmac, sha2, getrandom and zeroize (MIT, Apache-2.0 or BSD-3-Clause); THIRD-PARTY-NOTICES.txt regenerated.
- Outside agents may ask `farm.token` for its status only; creating, importing and exporting the token are the person's.
- 280 catalogue entries (113 document, 38 engine, 114 group, 15 aliases); `formshot-engine catalogue` prints 276.

### Checked

- The exit: two workers, each in its own network namespace standing in for a machine, shared batches of every shot, every configuration and a frame range of a project with an outside texture and HDRI; all 20 pictures were byte-identical to local renders of the same jobs. A worker killed mid-job had its job finished by the other worker, byte-identical again.
- The wire against 33 tamper cases; the token in no log, process environment, command line, page or browser storage; a worker without `--bind` unreachable from another namespace; another farm's token refused at the handshake; garbage and half handshakes refused without stopping real dispatchers; hostile bundles refused before anything is written.
- The Render Farm window against the real farm commands in headless Chrome, with the CPU throttled 4 times and a slow network, with no layout shift of its own; every new string translated into the 25 languages.
- Not yet: separate physical machines, a GPU worker, Windows and macOS, the desktop app's file panels for the token file.

## 0.13.0 · 2026-12-05

Agents: FormShot runs without its window for agents and scripts, an MCP client gets curated tools under one of three profiles, Python scripts and plugins drive the engine over a local scripting channel, Blender keeps a live link to a FormShot scene, hand-offs from the Form apps stay in sync, and the window gains a console and a plugins panel. The desktop app and the window wear the new FormShot icon.

### Added

- A headless service (`./formshot serve --headless`, `FORMSHOT_HEADLESS=1`): no window and no frontend files, its own engine document, `headless: true` in the health route. `./formshot mcp` starts one when no service answers and stops it when its input ends. Agents may use files only in the projects folder, `~/.formshot/agent-output`, the temporary folder, the library and the folders listed in `FORMSHOT_AGENT_PATHS`; anything else is refused with a sentence naming the folders. Renders and exports without a target go to the agent output folder. Settings > Agents and Scripting chooses whether a headless service allows or refuses changes.
- MCP profiles (`standard` by default, `full`, `restricted`; Settings or `FORMSHOT_MCP_PROFILE`) and 25 curated `formshot_*` tools written for agents: the guide, the scene, nodes and materials, command help, run and batch (one undo step), undo and redo, select, frame, look (a picture of the view returned to the agent), library search and apply, studio list and apply, camera, open, import, save, save as, render (the picture returned too), export, the render queue and stop.
- The scripting channel: a local NDJSON socket on 127.0.0.1 with a per-start token in `~/.formshot/scripting.json` (0600 in a 0700 folder, removed when the service stops), with hello, catalogue, command, batch (one undo step, all or nothing), guide, events and the live link ops. Every outside call shows in the console's traffic view.
- Python: the `formshot` package in `python/` (standard library only, Python 3.10 or later) with `connect`, attribute access to every command, batches, events and live links; `./formshot script FILE`, `-c` and `-`, `--service` to start a headless service; examples that dress parts by name, render every camera and export models in several formats; a command reference in `python/formshot/commands.md`.
- Plugins: a folder with `plugin.json` (commands, panels, events, material packs) in `~/.formshot/plugins`, run as its own Python process with the powers of a script after the person allows its code (deny or once; changed code asks again), materials-only plugins without code, install from a ZIP or the template, crash isolation and a log per plugin, and five examples (anodised metals, colourways, render cameras, auto materials, mood grades). The window's plugins panel lists, enables, runs and installs them.
- Live links (`link.hello`, `link.sync`, `link.camera`, `link.status`, `link.forget`): an outside application keeps a group of parts in step with its scene, one undo step per sync, with its camera mirrored. The FormShot Link add-on for Blender 4.2 and later (`integrations/blender`) sends meshes, materials, instances and the camera, with Auto Sync.
- Keep in sync for hand-offs: a model handed over by FormSculpt, FormCAD or FormSurface is re-imported when its file changes, switched on in the hand-off browser or when the hand-off is opened.
- The console panel: engine commands typed with completion and history, and the traffic of agents, scripts and plugins.
- `help.guide`: an agent guide of twelve pages with 94 checked examples inside the engine, also as `formshot_guide`.
- The engine's command line renders a project's setups by name (cameras, shots, configurations, studio presets) with file name tokens, and `formshot-engine selftest` checks every device against the CPU.

### Changed

- The app icon, the window's top bar, the splash and Settings > About show the owner's FormShot icon (a lens ring around a six-blade aperture); the bundle icons are made from it.
- An outside MCP client sees the `standard` profile unless the settings say otherwise, where before it saw every catalogue command under its dotted name.
- A consent answer of always to a plugin is kept as once.
- 273 catalogue entries (113 document, 38 engine, 107 group, 15 aliases); `formshot-engine catalogue` prints 269.

### Fixed

- A headless service no longer hands its window key to the first local program that asks for it.
- Headless agents' studio preset ids and library ids are no longer refused as paths, and `formshot_run` and `formshot_batch` get the same default output targets as the dotted tools.
- Turning on a plugin with code asks once, in the Plugins window, instead of also opening the general agent prompt over it.
- `./formshot script` runs with the packages installed for the user's Python and with `PYTHONPATH`.

### Checked

- The exit, twice: an MCP client with no window open started FormShot headless through `./formshot mcp` and, with MCP tools only, opened a model, dressed its parts with library materials, applied a studio and a camera view, rendered a picture to a file and looked at it, under the standard and the restricted profiles; the service stopped when the client's input ended.
- Every listening socket of the service, the scripting channel and the plugin hosts is on 127.0.0.1; the discovery file is 0600 in a 0700 folder and is removed when the service stops; a wrong token is refused; headless path refusals hold for every tool that takes a path, including links and `..`; plugin manifests and ZIPs that climb out of their folder are refused.
- The scripting channel's operations, batches as one undo step, events between clients, the three Python examples, all five example plugins with crash isolation, and the Blender add-on in bpy 4.2 and 4.5 against the real channel, with the received scene rendered upright.
- The console, the Plugins window, the Agents and Scripting page and Keep in sync in headless Chrome with the CPU throttled 4 times and a slow network, with no layout shift of their own; the new icon in the top bar, the splash and About.
- The command line's render setups and the self-test; glb, obj and usdz round trips and a plain render as in 0.12.0. Every new string is translated into the 25 languages.
- Not yet: Windows and macOS, the desktop app, the Form apps themselves writing hand-offs (stand-in writers only), Blender's window, a physical GPU, native review of the new translations.

## 0.12.0 · 2026-12-05

Exchange: the document leaves as GLB, OBJ, STL, PLY, usda, usdc and USDZ through one export scene, with FormShot's own material baker for looks a format cannot carry; the configurator leaves as a static web page and the product as a spin viewer; USD, Rhino 3DM and IFC files open with readers of FormShot's own; MaterialX documents and PBR texture sets become materials; and the window gains Export Scene, the two web exports and Import Material.

### Added

- Model export (`export.model`, `export.formats`): one export scene built from the document (nodes with their metadata and visibility, shared meshes with every uv set, tangents and vertex colours, saved cameras, lights in candela, lux or nits converted as the renderer converts them, material variants) that every writer reads. GLB carries the metallic-roughness core with the material extensions (ior, specular, emissive strength, transmission, volume, dispersion, clearcoat, sheen, iridescence, anisotropy), texture transforms, `KHR_materials_variants`, `KHR_lights_punctual`, `KHR_node_visibility` and cameras, and with `native` each material's and light's FormShot JSON, so FormShot reopens it unchanged, area lights included. OBJ comes with its MTL and pictures, STL and PLY as binary or text; the same document gives the same bytes. Each approximation is a warning in the reply; a failed export leaves no half file.
- USD: a writer and reader of FormShot's own for the usda text form, the usdc crate form (versions 0.4.0 to 0.10.0 read, LZ4 compressed) and USDZ packages, on one neutral stage model. usda and usdc carry each material as a UsdPreviewSurface and an OpenPBR shader; USDZ follows the AR rules (preview surfaces only, shared meshes instanced, the product standing on the ground, no lights), stored and 64-byte aligned. Pixar's library opens what FormShot writes, and published USD layers read and rewrite without value differences.
- Material baking (fsh-bake, a new crate): node graphs, image labels, projections other than UV, bump maps and slot settings a format cannot map are baked into pictures over the parts' own uvs or a packed atlas, with `export.model {bake, bake_size}`; GLB, USDZ and the web configurator use it.
- The web configurator (`export.web`, with status and cancel): a static folder that opens from disk or any host, holding FormShot's own small WebGL viewer of a GLB with one variant per configuration, a path-traced picture of every valid configuration through the render queue, or both, with the configurator's rules kept.
- The spin viewer (`export.spin`, with status and cancel): views around the product from generated cameras rendered through the render queue, a sprite sheet, a manifest and a page that turns the product with the pointer, keys and touch, with inertia; a cancelled export leaves no folder.
- Readers of FormShot's own for Rhino 3DM (archive versions 5 to 8: meshes, the render meshes of polysurfaces and extrusions, block instances, layers as groups, basic and physically based materials) and IFC (IFC2X3, IFC4 and IFC4X3: the spatial structure as groups; extruded, revolved and swept solids, faceted and advanced B-reps and face sets; mapped items as instances; surface styles as materials; element classes, GlobalIds and property sets as part metadata; openings are not cut yet).
- Material import (`material.probe_import`, `material.import_mtlx`, `material.import_maps`): MaterialX documents with open_pbr_surface, standard_surface, UsdPreviewSurface and gltf_pbr surfaces (includes and texture placement followed), and PBR texture sets from folders or ZIP archives, with map roles found from file names and real-world sizes from the set's metadata. Each import is one undo step, and its images are kept in the project.
- The window: File > Export Scene..., Export Web Configurator... and Export Spin Viewer... dialogs with progress and Stop, and Import Material... from the File menu, the Library panel and the Material page's New picker. Drops of MaterialX documents, ZIP archives, folders of maps and images away from the parts open Import Material, and the drop card says what a drop will do. The service gains export folders, downloads and material uploads for the browser window. Every new string is in the 25 languages.
- `file.import` and `import.start` take `native` (default true); false reads a FormShot GLB or USD with its plain materials only.

### Changed

- The glTF reader reads lights, material variants, node visibility and node metadata, and the import, picker, drops, Home and the desktop shell's file opening accept usd, usda, usdc, usdz, 3dm and ifc. `file.export_model` and `formshot-engine convert` to GLB go through the new GLB writer.
- 267 catalogue entries (113 document, 38 engine, 101 group, 15 aliases); `formshot-engine catalogue` prints 263.

### Checked

- The exit, by an independent QA pass: seven documents (four templates, the Khronos BoomBox and DamagedHelmet in a studio, and a document with a label, a node graph, variants, a hidden node and point, spot and sun lights with sizes) exported as GLB with the FormShot JSON and reopened render with a mean difference of 0.0 (DamagedHelmet 0.000003, from its tangents). The first pass found area lights and light sizes lost; the lights' FormShot JSON fixes that. Read as plain glTF the same files land within 0.0065, except a label and a node graph that need `bake`. The Khronos validator reports 0 errors and 0 warnings on every GLB, and every export is byte-for-byte repeatable.
- 63 exports in nine forms read back with equal triangle counts. Pixar's usd-core 26.11 opens every USD file: its validators find nothing in the USDZ files and only the OpenPBR shader id its pip build cannot resolve in usda and usdc.
- USD files from the usd-wg assets, 3DM files from rhino3dm and openNURBS, and IFC models match the bounds of Pixar's library, rhino3dm and ifcopenshell; each import is one undo step. MaterialX examples and ambientCG sets import with the right slots.
- The web configurator and spin viewer pages work from disk and from a server with a clean console and no layout shift under 4x CPU throttling; a cancelled spin leaves no folder. The window's exchange dialogs and drops ran in headless Chrome with no layout shift of their own.
- The templates, the QA document and two Khronos models render byte-identically to 0.11.0 on the CPU, and saved projects match byte for byte. Every new string is translated into the 25 languages.
- Not yet: the desktop app (its save and open panels, Show in Folder and native drops), a physical GPU, Firefox and Safari, files saved by recent Rhino versions beyond the samples, native review of the new translations.

## 0.11.0 · 2026-12-04

Editors: the material graph window gains a node browser, deep search, wire gestures, setups and a live preview; a UV editor with FormShot's own unwrapping, relaxing, symmetry and packing; label placement in the viewport; Preferences run from one table; a Shortcuts window; workspaces; presentation mode; and every popup menu kept under the menu bar.

### Added

- Graph editor: search that reaches operations inside nodes (typing "multiply" offers the Math node already set to multiply), a node browser with categories and setups (built-in ones and your own, kept with Save Selection as Setup), a wire dropped on empty canvas opening an add menu filtered to what can connect, a node dropped onto a link inserted into it, Tidy and automatic layout of graphs nobody arranged, and a live preview rendered by the engine (`graph.preview`, `graph.setups`, `graph.setup_save`, `graph.setup_remove`). Every edit made in the window is one undo step.
- UV editor (View > UV Editor): fsh-uv, a new std-only crate, finds seams and charts, unwraps by least squares conformal maps, relaxes, lays mirrored charts on one another and packs at uniform texel density. The window shows the layout over a checker with millimetre rulers, a stretch heatmap, chart selection with move, rotate and scale, seam editing, UV sets, and SVG or PNG layout pictures. Ten `uv.*` commands and the document command `mesh.replace`; each write is one undo step.
- Label placement in the viewport: the selected label's footprint is drawn on the surface; dragging it slides the label, corner handles scale it (Shift keeps the proportions), a handle rotates it, Ctrl snaps to whole millimetres, the part's centre lines and 15 degree steps, and Escape cancels. An image dropped onto a part becomes a label there.
- Preferences from one table: a help text under every row, search across every page (Mod+F), reset per row and per page, export and import of one JSON file, new Viewport, Navigation and Import pages for preferences that had no row (the viewport engine, the navigation preset, import and CAD defaults), and `settings.list`. The service's bus gains the window-only `prefs.write_file` and `prefs.read_file` for the desktop's file panels.
- Shortcuts window (Edit or Help > Keyboard Shortcuts): commands by group, search by name or by pressing keys, recording with exact chords and a Swap, Replace or Cancel prompt when a chord is taken, reset per command or of all, two alternative key maps, and export and import. Menus, the palette and tooltips show a new key at once, with the Command symbol on macOS.
- Workspaces: a Workspace menu with Default, Dress, Lighting, Shots and Viewport Only, your own workspaces (save, update, rename, delete), inspector sections reordered by dragging their headers, and Space (inspector), M (library) and Tab (full view), which never act while you type.
- Presentation mode (F5): the window's chrome hides, the picture fills the window in rendered mode, and a strip that fades after two seconds steps through the shots, switches configurations, plays the animation and goes full screen (F11). Leaving restores the document, its history, the camera and the selection exactly.

### Changed

- Every menu that opens at a point or as a dropdown (the viewport islands, the device menu, Home's project menu, the lighting, shots, material and timeline popovers, the graph's add menu) stays under the menu bar, is at most three quarters of the window tall, scrolls the rest and shows the more-below hint.
- The Measure tool moves to Shift+M, since M toggles the library. A chord holding the modifier that is not Mod on this platform no longer runs a command or toggles the agent dock.

### Fixed

- The graph editor's top-right resize corner covered its close button; a node added from the browser could land under the output node; a click in the viewport left focus on a toolbar button, so Space and Tab did nothing afterwards.

### Checked

- The exit, by an independent QA pass: 15 different graph gestures in the window, each exactly one undo step, one undo restoring the exact graph, with and without the CPU throttled 4 times.
- UV unwrapping stretch (mean, worst): cube and cylinder 1.00 and 1.00; the Khronos Duck 1.053 and 1.377; Suzanne 1.180 and 3.969, relaxed 1.062 and 1.738. Packing leaves no overlaps and exact 4 px gaps at 1024; Suzanne's symmetry matched 1968 triangles.
- The sample and two templates render byte-identically to 0.10.0 on the CPU; a 0.10.0 project re-saves byte for byte; a killed session with UV edits recovers from its crash journal with the same UV sets and history.
- Layout shift 0 in every editor under 4x CPU throttling; every new string translated into the 25 languages.
- Not yet: the desktop app (its file panels, full screen and menu accelerators), a physical GPU, native review of the new translations.

## 0.10.0 · 2026-12-03

Advanced light transport: nested media, volumes and subsurface scattering, spectral rendering with dispersion, photon caustics, cutaways with caps, rounded edges and fibres on the CPU; media, motion blur, spectral rendering, cutaways and rounded edges on the GPU, held to the CPU's picture; and a pass over the shots and animation work.

### Added

- Media (`fsh_materials` medium, phase and scatter; the translucent and volume material types): absorption by depth in transmissive parts, nesting by medium priority so a liquid sits inside its glass, homogeneous volumes with Henyey-Greenstein scattering and light sampled from inside them, and random-walk subsurface scattering, with coefficients derived from the OpenPBR parameters.
- Spectral rendering (`RenderSettings.transport.spectral`): three hero wavelengths per path, a sigmoid uplift of RGB colours, the CIE 1931 observer and daylight basis (from colour-science, BSD-3-Clause, noticed in NOTICE.md and THIRD-PARTY-NOTICES.txt), continuous dispersion in glass and gems, the physical sky and kelvin lights by their spectra.
- Photon caustics on the CPU (`transport.caustics`): progressive photon passes gathered at diffuse surfaces with a shrinking radius, seen directly, in reflections and through glass, and dispersed into a spectrum in spectral mode.
- Cutaways in renders (`cutaway.set_enabled`, `cutaway.set_targets`): plane, box, sphere and cylinder cuts on chosen parts, with caps in the part's material, a flat colour or none; shadows, reflections and passes follow the cut.
- Rounded edges (`edge_radius`): the shading normal is rounded near edges at render time, on its own part or into touching parts.
- Fibres: velvet, felt, carpet and fur trims grow fibres by density on the parts that wear the material, shaded as fibres.
- The GPU ports: media up to 4 overlapping, motion blur through software traversal, spectral rendering, cutaways up to 32 and rounded edges, each compiled out of the kernel when unused, so other scenes render byte-identically and as fast as before. The GPU refuses with a stable code, and the CPU renders, more than 4 overlapping media (`media_depth`), more cutaways or a colour cap on a thin film (`cutaways`), rounded edges next to caps (`rounded_edges`), caustics (`caustics`) and fibres (`fibres`). `transport.features` lists which engine renders each feature, whether the document uses it and why the GPU would refuse.
- The light transport controls in the window, for spectral rendering, cutaways, rounded edges, media and fibres, translated into every language. The command line's `render` takes `--motion-blur` and `--spectral`.

### Changed

- Shots, configurations and animations render with the Final Render window's own options, and measurements can be drawn into any final render; a sequence toasts once when its last frame ends, and the queue shows the movie's encoder.
- The outline, gizmo and raster view modes follow the timeline's time; navigating a keyed camera shows a note with Key camera here and Back to the keyed view; playback uses a lighter streamed preview (about 0.9 to 2.6 pictures per second on two cores).
- Every surface and render settings field is listed in the command schemas, `anim.status` lists the rigs, `scene.summary` reports motion blur and transport, and the set commands can return a field to its default.

### Fixed

- Spectral mode showed red glass as grey and flat-colour cutaway caps in the part's colour; sun lights on the CPU ignored light links; a kelvin light's temperature was lost in the snapshot; removing nodes or cameras left references behind in shots, configurations, measurements and rigs, and a material that a variant still uses could be deleted.
- The configurator's Show in Shots opened the Shots page without showing the shot; frame sequences ignored `--float`; boolean command line flags needed a value; a reversed frame range gets its own message; the last seventeen window strings were English in Finnish.
- Add a label from an image was always off in the browser, because the window probed the texture upload route with a GET it never answers (since 0.8.0).
- The Final Render window, the command line help and the setting schemas still said the GPU refuses motion blur and spectral rendering.

### Checked

- Each feature renders its reference scene on the CPU. On software Vulkan the GPU matches it: media reference scenes within 0.0048 (under 1e-6 with the shadow catcher off), motion blur and spectral within 0.00001 (dispersive glass 0.0002, the physical sky 0.0019), cutaways and rounded edges within 0.00001 to 0.0001; caustics and fibres are refused loudly and render on the CPU.
- Caustic brightness matches a slow path-traced reference within 0.5 percent, which path tracing alone missed by more than half; with caustics off the CPU output is byte-identical to before.
- Scenes that use none of the new features render byte-identically to 0.9.0 on both tracers, and projects re-save byte for byte.
- An independent QA pass against the 0.8.0 engine: the seven templates and the sample render byte-identically to 0.8.0 on the CPU and on software Vulkan, and 0.8.0 projects re-save byte for byte; a project using every new block re-saves and recovers from its crash journal byte for byte; every new command undoes in one step, and removing a part that shots, variants, the configurator, measurements, tracks, rigs and cutaways name leaves no reference behind. Its GPU figures: liquid 0.0031, smoke 0.0030, wax 0.0006, spectral 0.000001, cutaways 0.00001, rounded edges 0.000001; caustics and fibres refused with their codes.
- Not yet: any physical GPU, Metal or Direct3D 12; the window's WebGPU engine with the new features (its package was not built here); caustics and fibres on the GPU.

## 0.9.0 · 2026-12-03

Shots and animation: named shots, material variants and model sets, a configurator with rules that renders every configuration from one command, material templates for imports, measurements, keyed animation with turntables, orbits and camera paths, motion blur on the CPU, and frame sequences and movies through ffmpeg, each with its page in the window.

### Added

- Shots (`shot.add`, `update`, `set`, `remove`, `move`, `duplicate`, `apply`, `list`, `render`): a shot keeps the camera, the image style, the environment and ground, the render settings, each light's on or off, power and colour, every node's visibility and the variant choices, with include flags for what applying it restores. Applying is one undo step that activates a saved camera already showing the view, skips lights and nodes that are gone and reports them; `shot.render` queues one job per shot on a copy of the document with a `{shot}` file name token. The Shots page lists shots, variant sets and model sets with apply, rename, reorder, duplicate and capture.
- Material variants and model sets (the `variant` and `model_set` groups): a variant set covers parts and captures their materials as named variants with swatches and a diff of what choosing one changes; a model set shows its nodes and hides the other sets'; `variant.apply_choice` applies both in one step, and shots keep the choice.
- The configurator (`config.*`): options with choices whose actions put materials on parts, show or hide nodes, choose a variant or a model set, or apply a shot; requires and excludes rules; selecting a choice moves the other options to the nearest valid configuration in one undo step; `config.check` names impossible and never-chosen choices and missing references; `config.list` lists every valid configuration and `config.render_all` queues one render each on copies of the document, with `{config}` and `{variant}` file name tokens. The Configurator page edits options, choices, actions and rules, counts the configurations and renders them all.
- Material templates (`template.list`, `get`, `save`, `remove`, `capture`, `preview`, `apply`, and `template` on `file.import`, `file.open` and `import.start`): first-match rules on the material name, the part name or a metadata key with case-insensitive globs, applying a library preset or a stored material, inside the import's own undo step when given at import; parts keep their original material name in `source.material`. Two of FormShot's own: CAD and engineering material names, and colour words to plastics. A dialog previews, applies, captures and saves them.
- Measurements (`measure.add_distance`, `add_size`, `add_angle`, `set`, `remove`, `clear`, `list`, `pick`, `render`): distances direct or along an axis, size boxes in world or local axes and angles, with points pinned to parts in their own space; values in the display unit with a label precision; vertex snapping when picking; drawn over the viewport by the measure tool and into final renders by `measure.render`.
- Keyed animation (the `animation` document block and `anim.*`): a timeline with a frame rate and range, tracks keying part placement, camera position, target, orientation, lens, focus and aperture, material parameters and light power, colour, temperature, spread and visibility, with step, linear, smooth (monotone cubic) and ease interpolation and shortest-path rotations; `anim.seek` shows the document at a time without touching the history.
- Rigs: turntables of the product or a node about its bounds centre, camera orbits and camera paths (a centripetal Catmull-Rom curve walked at even speed, with a look-at and roll), with eased timing and a direction, held to the animation's frame rate and range.
- Motion blur (`RenderSettings.motion_blur`): parts and the camera move while the shutter is open, set as a fraction of a frame and centred on, opening at or closing at the frame; the CPU path tracer places moving instances at each ray's shutter time and draws a time per camera path. The GPU refuses moving scenes as `motion_blur` and the CPU renders them.
- Frame sequences and movies (`anim.render`, `video.encode`, `video.ffmpeg`): each frame is a queue job on a copy of the document evaluated at its time, and a movie job encodes MP4, WebM, MOV (ProRes) or GIF with ffmpeg, run as a separate program found through `FORMSHOT_FFMPEG`, the Form family's shared install or the PATH, choosing a hardware H.264 encoder, libx264 or MPEG-4 Part 2 for MP4; written through a part file, so a cancelled or failed encode leaves nothing. The service downloads the family's LGPL ffmpeg build on request and checks every file against pinned SHA-256 values. The command line's `render` takes movie outputs, `--frames`, `--turntable`, `--fps`, `--quality` and `--keep-frames`.
- The timeline panel (key lanes with curves, keying from the selection or the camera, rig rows and editors, scrubbing and playback on the wall clock), Render Animation (frames, size, image sequence, movie with its ffmpeg block and download), sequences as one row in the render queue, and a Motion Blur section in Final Render. Commands that create items answer the new item's string id.
- The shots, configurator, measure, animation and movie pages are translated into every interface language.

### Checked

- Projects written before these blocks existed open and re-save byte for byte, and each new block is left out of the file while empty; crash journal replay rebuilds shots and the configurator exactly.
- `config.render_all` wrote 8 configurations of a two-option product with a rule, each picture matching its name, and the open document did not change; `shot.render` wrote one picture per shot.
- A 36-frame turntable from `formshot-engine render model.glb out.mp4 --turntable 36` is a 36-frame H.264 MP4 through libx264; without libx264 the same render is MPEG-4 Part 2. Turntable frames step 10 degrees within 3.4e-5 degrees, an orbit keeps its distance exactly and a camera path keeps its speed within 0.04 percent.
- Motion blur on a frame of a moving cube differs from the sharp frame only around the cube; the pages were checked under 4x CPU throttling with no layout shift and no rebuilt containers.
- Not yet: motion blur on the GPU; the raster view modes, outline and gizmo do not follow the timeline's time; streamed playback shows about one picture per second; movies have been encoded on Linux only.

## 0.8.0 · 2026-12-03

Output and denoising: 23 render passes on both path tracers, FormShot's own writers for PNG, JPEG, TIFF, multi-layer OpenEXR and layered PSD, the Final Render window and a render queue, FormShot's own denoiser on the processor and the graphics card, and Intel Open Image Denoise on request.

### Added

- Render passes on both tracers (`render.passes`, `RenderSettings.passes` and `ao_distance`): nine light passes (diffuse, specular and transmission, direct and indirect, emission, environment, the catcher's reflection) that add up to the beauty, depth, normal, position, albedo, roughness, uv, object and material ids, alpha, sample count, shadow, ambient occlusion, the catcher's shadow, and Cryptomatte object and material mattes with their manifests. Scenes that ask for no passes render and cost exactly as before; the GPU compiles the pass code out of its kernel when none is asked for.
- `fsh_io::write`: FormShot's own image writers with no image library. PNG 8 and 16 bit, a baseline JPEG encoder, TIFF 8, 16 and 32-bit float with a page per pass, OpenEXR half or float with ZIP, ZIPS or PIZ in one multi-layer file, and PSD 8 or 16 bit with a layer per pass and a composite; display-referred for the integer formats, scene-linear for EXR and float TIFF; every file written through a part file and renamed when complete.
- The render queue (`render.queue_add`, `queue_list`, `queue_cancel`, `queue_remove`, `queue_move`, `queue_pause`, `queue_clear`, `render.output_formats`, `render.output_thumbnail`): jobs for the current document or a saved project render one at a time on their own renderer while the viewport keeps rendering, with a file name template (project, camera, pass, date, time, frame, job, size, samples), one EXR or PSD for every pass or a file per pass, and thumbnails. `GET /api/output/files` lists a folder's outputs, `GET /api/output/thumbnail` serves their thumbnails and `POST /api/output/open` opens the folder in the file browser. The command line's `render` takes `--passes` and `--format`.
- The Final Render window and the queue view: output size first with an aspect lock and presets, samples, camera, passes by group or one by one, format options, the file name template with a preview, the folder, the denoiser, Render Now and Add to Queue; the queue with state, progress, time, cancel, remove, reorder, pause, open folder and thumbnails; the running render in the status bar. The viewport's size chip and the status bar's size open it at the size fields.
- fsh-denoise, FormShot's own denoiser: an edge-aware a-trous filter on albedo-demodulated light, guided by albedo, normal, depth and the film's variance, with Fast, Balanced and High qualities, a firefly clamp, a final pass that restores significant residual detail and a coverage filter for transparent renders. It is deterministic on every platform and replaces the older filter.
- The denoiser on the graphics card: the same filter ported to WGSL as separate compute pipelines that read the film where it lives, used by the GPU viewport; the viewport uses the document's viewport quality and stills its final quality and strength (`render.denoising`).
- Intel Open Image Denoise 2.5.1 on request: `./formshot oidn fetch` or the Final Render window downloads it from formai-binaries (then from Intel's release), checks each archive and each library against pinned SHA-256 values and keeps it in the user cache; the engine loads it at run time (`denoise.status`, `denoise.oidn_status`, `denoise.oidn_device`, `denoise.oidn_release`). When it is missing or fails, the own denoiser runs and the reason is shown.
- `image.ocio_info` and `image.display_transforms` report views an OpenColorIO config's processor refuses (ACES 2.0 views), `render.still` takes an OpenColorIO display transform, `scene.summary` lists every camera lens field, new preview renderers and the window's WebGPU engine get their IES profiles, and display-only edits keep the samples of the window's WebGPU viewport.
- The render window is translated into every interface language.

### Fixed

- Reading passes back no longer copies the whole film, and a queued job frees its renderer before writing: a 1920x1080 job with every pass peaks at 1.3 GB instead of 2.0 GB, and a 3840x2160 job with every pass now finishes in about 5 GB instead of running out of memory.
- Choosing the render device that is already checked in the device menu now hands the viewport over from the window's WebGPU engine; a new project no longer logs a missing-file error; the OpenEXR reader takes alpha from the beauty layer only.
- The window's WebGPU present step steps over the film's pass records.

### Checked

- With no passes, CPU pictures are byte-identical to 0.7.0 and the GPU's sums identical to its base; the nine light passes add up to the beauty within 5e-7; every Cryptomatte id matches MurmurHash3 of its name; CPU against GPU (software Vulkan) within 0.0004 per pass.
- A queued 3840x2160 OpenEXR with every pass (73 channels in 28 layers, no non-finite value) opens in FormVis's own reader, all 23 of its layer groups; 2560x1440 with every pass matches its PNG within 6 of 65535 codes on average; PSD and per-pass PNGs open in psd-tools and Pillow; OpenEXR, libjpeg, OpenCV, tifffile and psd-tools read every writer's output, OpenEXR bit for bit.
- A cancelled job, also with three part files on disk, leaves nothing behind; the viewport went from 0 to 89 samples while jobs ran.
- On a 16-sample frame against a 1,024-sample reference, the own denoiser (Fast 0.00378 mean difference, from 0.01271 raw) and Open Image Denoise (High 0.00389), each from the same guides, give the same result on the processor and on software Vulkan within 1.1e-5; the GPU port matches the CPU filter bit for bit at Fast and within 8.4e-5 at its worst pixel otherwise.
- Every step of the five CI jobs passes on a fresh clone.
- Not yet: the GPU denoiser is not in the window's WebAssembly engine; Open Image Denoise has been fetched and run on Linux x86_64 only, and the formai-binaries release it prefers does not exist yet (the download falls back to Intel's); no physical graphics card.

## 0.7.0 · 2026-12-03

Lighting, cameras and the picture: lights take shape, profiles and links, the environment takes pins, a dome and pictures, a physical sky joins the procedural one, seven studio presets apply in one step, cameras get every common lens, and the develop step grades, adds lens effects and shows the picture through AgX, ACES 1.3 or any OpenColorIO config.

### Added

- Lights gain spread (how widely a rect or disc throws its light), edge softness, IES photometric profiles on point, sphere and spot lights (`light.load_ies`, `light.set_ies`, `light.ies_info`; LM-63 files from 1986 to 2019), and light and shadow linking (`light.set_links`) that decides which parts a light lights and which cast its shadows. Lights without these render exactly as before.
- The environment gains pins (soft or hard-edged patches of light painted into the sky, also painted into its sampling table so they render cleanly), a finite dome with a flat floor, a backplate seen only by the camera and a separate background image (`environment.add_pin`, `set_pin`, `remove_pin`, `environment.set_image`, `environment.load_image`). IES files and pictures are kept inside the project.
- A physical sky: `Sky.model` may be `hosek_wilkie`, evaluated spectrally from the published Hosek-Wilkie model (BSD-3) with a limb-darkened sun, ozone twilight and true units; the procedural sky stays the default.
- Seven built-in studio presets of FormShot's own design in the library's `studios` folder (bright catalogue, dark hero, strip reflections, warm afternoon, flat lay, turntable even, single spot). `studio.list` lists them and your own, `studio.apply` places the lights, environment, floor, camera, view, image style and render settings around the product at its size in one undo step, and `studio.capture` saves the current setup as a preset.
- Both path tracers render all of the above: the processor first, the graphics card matching it through one lighting block in its existing buffers, compiled out of the kernel when a scene does not use it.
- Cameras: shifted perspective that keeps verticals straight, equidistant and equisolid fisheyes up to 360 degrees (circular or full frame), equirectangular and cylindrical panoramas, bladed apertures with 3 to 16 blades and rotation, an anamorphic squeeze, keep focus on camera moves, and `camera.pick_focus`, `camera.duplicate`, `camera.rename`, `camera.get` and `camera.lens_kinds`, on both tracers.
- The develop step: exposure, white balance with a Bradford adaptation, highlights, shadows, whites, blacks, contrast and saturation, then chromatic aberration, vignetting, an energy-keeping bloom and sharpening, then the display transform: PBR Neutral, AgX, ACES 1.3 (from the reference transforms), sRGB, raw, or an OpenColorIO config's display, view and looks (`image.set`, `image.display_transforms`, `image.ocio_info`). Display changes keep every sample.
- fsh-ocio, FormShot's own reader for OpenColorIO 1 and 2 configs: its transforms, LUT files (cube, 3dl, spi1d, spi3d, spimtx, cdl), the ACES 1.x output transforms, looks, viewing rules and context variables, compiled into one processor, in the desktop engine and the window's engine.
- The Lighting page: lights with add, select, shape, power, colour, spread, softness, IES profiles and links picked from the scene. The Environment page: the sky model, pins, the dome, the backplate and background image, and studio presets with apply options and capture.
- The Camera page: the document's cameras with add, duplicate, rename and delete, the lens by projection, depth of field with blades and squeeze, and Pick focus with a click in the viewport.
- The Image page: the grade and effects in sections with resets, the display transform list and OpenColorIO configs chosen from disk, or uploaded as a folder or zip in a browser (`POST /api/ocio`).
- The window's own WebGPU engine develops the picture on the graphics card the way the processor does, OpenColorIO included through a baked table.
- A self-check for the window's WebGPU engine: the first time it starts on a machine it renders a small view with its graphics card and with its processor and compares them, and when they disagree it turns itself off for that machine and the viewport uses the engine's streamed frames, with the reason in the device menu. Choosing a render device in the menu now really moves the viewport to it.
- The lighting, camera and image pages are translated into every interface language, Mexican Spanish and Canadian French included.

### Fixed

- `./build_app` stopped on macOS because the window pinned the 2.12 Tauri npm packages while the desktop shell builds with Tauri 2.13; both npm packages are 2.13.0 now.
- Returning a setting to its default (exposure 0, saturation 1, a reset section) now sticks: settings commands rebuild their block from the defaults instead of merging over the current one.
- A settled streamed viewport shows display changes at once.
- On the graphics card, infinity tests that fast-math compilers may drop now test the bits.
- A studio capture with both a backplate and a background image no longer fails, and IES files upload in a browser.

### Checked

- Every new field is left out of the file at its default: older projects and journals load and resave byte for byte, and seven templates render byte-identically to 0.6.0 on the processor.
- The graphics card agrees with the processor on software Vulkan: lamp extras within 0.0002, pins, dome and pictures within 0.00003, the physical sky within 0.0003, lenses within 0.0002 (the 360-degree equisolid fisheye) and 0.00003 otherwise.
- IES profiles integrate to their rated flux within 0.3 percent; painting pins into the sampling table cut the error of a small bright pin from 0.184 to 0.007 at equal samples; the backplate never changes a pixel that hits a part.
- Each studio preset applied, rendered and undid in one step on two products (28 checks), and every picture was looked at.
- The physical sky matches an independent port of the reference model to about six digits; its illuminance is within or slightly below measured values from 10 to 90 degrees and 4 to 5 times too bright at sunset.
- The develop step's defaults are byte-identical to 0.6.0; display edits kept the job and its samples ten times out of ten; the window's WebGPU develop is within 1 level of the processor's on 99.98 percent or more of the values, OpenColorIO within 2 levels.
- fsh-ocio read the ACES CG and Studio configs (OCIO 2.1 to 2.5) and SPI configs and matched the OpenColorIO library's results on the transforms checked.
- The pages ran in headless Chrome against the engine with no layout shift under 4x CPU throttling at load.
- Not yet: the develop step with every effect on takes about 130 ms at 1080p on two cores (the aim was 100 ms); ACES 2.0 views of OpenColorIO configs fall back to PBR Neutral; the WebGPU self-check has not met a real faulty graphics card, and the Apple GPU fault the owner saw was not reproduced here.

## 0.6.0 · 2026-12-02

Materials get types, texture maps, a node graph and labels, both path tracers render them, and a library of 249 presets made from measured and published data sits in the left panel.

### Added

- Eighteen material types (Generic, Plastic, Clear plastic, Metal, Brushed metal, Paint, Metallic paint, Glass, Thin glass, Liquid, Gem, Rubber, Fabric, Ceramic, Diffuse, Emissive, Wood and Stone), each a preset of the one layered surface model, with ten measured metal colours. `material.create {type}` starts from a type, and `material.set_type` keeps the values or resets them to the new type.
- Texture slots: an image can drive a material's base colour, roughness, metalness, specular weight, coat, coat roughness, emission, opacity, normal, bump or displacement, with a uv set or a box, planar, cylindrical or spherical projection, offset, scale and rotation, repeat, clamp or mirror, filtering, colour space, channel, range, invert and multiply (`material.set_slot`, `material.clear_slot`).
- A material node graph (`material.set_graph`) with image, mapping, mix, maths, colour ramp, normal map and bump nodes and ten procedural patterns: noise, fractal noise, Voronoi, checker, gradient, wave, brushed lines, flakes, wood and marble. Patterns fade detail finer than a pixel to its average. Wood, Stone and Metallic paint start with a graph, and a procedural normal output can be linked straight to a material's normal.
- Slots, graphs and labels compile to a small material program that agents can read with `material.program`; materials without them stay exactly as they were.
- Both path tracers render texture slots, graphs and labels: the processor runs the program at every hit and the graphics card runs the same program in its shader, with the textures packed into its existing buffers (opaque 8-bit images at half the memory). Fine detail is filtered by each pixel's footprint (ray cones), so distant textures and patterns do not shimmer.
- Textures load from PNG (8 and 16 bit), JPEG (baseline and progressive), Radiance HDR and OpenEXR (scanline; uncompressed, RLE, ZIP, PIZ and PXR24). A missing or unreadable image shows its slot's fallback colour and is named in `render.status`; a texture file changed on disk is picked up at the next render.
- Texture maps of imported glTF, OBJ, 3MF and FBX files arrive as material texture slots, with glTF's texture transforms and material extensions; masked glTF alpha cuts sharply at its cutoff. Every reader stores texture coordinates with v pointing up.
- Images found by an import, and images you choose for a slot, a label or the environment, are stored inside the project (named by their SHA-256; projects with the older names still open), so a moved project keeps its textures and its HDRI. Environments can be OpenEXR as well as Radiance HDR.
- Labels: images printed onto parts like stickers (`material.label_add`, `label_set`, `label_remove`, `label_move`, `material.labels`), with size, rotation, depth, opacity, one or two sides and their own roughness and metalness; the Labels section of the Material page lists them and places one with a click on the part.
- Thin-film iridescence (soap bubbles, anodised metals, pearl paints) and dispersion in glass and gems (a prism shows separate colour images, a diamond coloured fire), on both tracers.
- The Material page in the inspector: the material list with swatches, the type's parameters (and all of them on request), texture slots with every setting, the graph's state, labels and Save to library. A drag on a value is one undo step. Images are chosen from disk, through `POST /api/textures` in a browser.
- The graph editor window: add nodes with Tab, connect with drags or L, copy and paste between materials, a colour ramp editor, links that cannot work refused with the reason, and every change undoable; a value drag is one undo step through `material.set_graph {merge: true}`.
- Material preview in the viewport shows texture slots, graphs and labels from maps the engine bakes with the real images (`material.preview_maps`), sampled by the mesh's texture coordinates, with GGX highlights.
- The window's own WebGPU engine receives the document's textures: embedded ones from the project, others through `GET /api/engine/texture`, decoded in a background worker.
- The material library: 249 presets in twelve categories, each citing the measured data, published tables or authored choices behind its numbers (metal colours and edge tints computed from the refractiveindex.info database, CC0). `library.list` searches and ranks; `library.apply` puts a preset on parts, their group or every part with the same material as one undo step, reusing an identical material; favourites, recent presets and your own saved presets (`library.save`, `library.remove`) are kept in your user data folder.
- Library thumbnails rendered by FormShot's own CPU path tracer on its material ball, in the background, cached by preset and served by `GET /api/library/thumbnail/<id>`.
- The Library panel: search, shelves (All, Favorites, Recent, In project, User), category counts, three tile sizes, a virtual grid that scrolls thousands of tiles with twenty nodes, apply by double-click, Enter or by dragging a tile onto a part (Alt for the whole group, Shift for every part with the same material), details with the preset's sources, and Save Selected Material to Library.
- The desktop app carries the library as a bundle resource and tells the service where it is; `FORMSHOT_LIBRARY` points the engine at another one.
- Editing a material, applying a library preset or assigning a new material refreshes only the parts that wear it, on the graphics card as on the processor, and the rest of the picture keeps its samples.
- Steep normal and bump maps no longer leave black rims on polished metal: both tracers keep the reflection just above the surface. When the graphics card fails and the processor takes over, textures come along.
- `material.get` returns one material with its textures and a summary of its program, and `cad.parts` lists the CAD parts; the window uses them instead of reading the whole project.
- Edits that agents make through the service or MCP show in the open window at once, and undo and redo stay current after edits that change nothing on screen.
- `FORMSHOT_CAD_HELLO_TIMEOUT` sets how long a starting CAD worker may take (120 s by default), and a save writes only the CAD sources some part still uses.
- The material, graph, library and labels pages and the viewport's texture notes are translated into the 23 interface languages.

### Checked

- Materials without slots or graphs render byte-identically to the previous engine, every one compiles to a constant program equal to its old inputs, and older projects and crash journals load and resave byte for byte.
- All 18 types create, compile and survive a save and reopen; bump of a sloped height gives the expected normal; slot transforms and projections match values worked out by hand.
- The ten procedural patterns agree between the processor and the graphics card's shader language to within 5.4e-7 over 8192 points each, on software Vulkan only.
- Untextured scenes render byte-identically to before on the processor, and the graphics card stays within 0.00001 of it on software Vulkan and OpenGL. 77 programs evaluated value by value agree within 1.4e-5 apart from bump through cylindrical and spherical projections. Bubbles, anodised metals, a prism and a diamond agree within 0.00007.
- Thirty scenes (Khronos glTF samples, every material type, procedurals, labels, thin film, dispersion, normal maps, blended and masked alpha, a preset per library category; under the sky and under a CC0 HDRI) agree between the processor and software Vulkan within 0.0009, with no NaN pixels; constant scenes take the same time as before on both tracers.
- Applying a preset to one band of a product cleared the same 5,600 of 76,800 pixels on both tracers, all of the changed pixels inside that region.
- Thin film matches an exact spectral calculation to 0.003 on average over glass and stays energy-conserving (white furnace 0.986 to 1.008).
- The JPEG reader agrees with libjpeg within 4 levels and the OpenEXR reader with the OpenEXR library bit for bit; thousands of damaged files gave errors, never a crash.
- glTF, OBJ, 3MF and FBX projects with textures, and a project with images chosen by hand, were moved to a fresh folder, their source images deleted, reopened and rendered with every texture; they also survived a crash and recovery.
- The Material page, the graph editor and the Library panel ran in headless Chrome against the engine, with drags as one undo step and no layout shift. The library lists 249 presets without warnings; a deliberately damaged copy gave 247 presets and seven warnings and no crash. Thumbnails of every category and all graph presets were looked at.
- Not yet: the window's own WebGPU engine has run with textures only against a stand-in viewport; no real graphics card, no desktop bundle; the brushed-metal streak direction is not yet tied to the part.

## 0.5.0 · 2026-12-02

Models come in more ways: 3MF, FBX, STEP and IGES, in the background with a sheet that shows what a file holds, and from the other Form apps.

### Added

- 3MF and FBX import (FBX in the desktop engine), alongside glTF, GLB, OBJ, STL and PLY. Polygons are ear-clipped, groups in OBJ files become nodes, STL facet colours become vertex colours, and tangents are made for meshes with texture coordinates.
- Repeated parts are found also when they are rotated or mirrored copies, and share one mesh.
- `file.import` takes `units`, `up_axis`, `stand_on_floor`, `center`, `frame`, `merge` and `cad_quality`; older calls keep working. A guessed unit now comes with a confidence.
- `import.probe` tells what a file holds without changing the document.
- `import.start`, `import.status` and `import.cancel` run an import in the background with its stage and progress; a cancelled import leaves the document exactly as it was, a finished one is one undo step, and a job started before another document was opened reports stale and changes nothing.
- `file.reimport` reads changed files again: parts keep their material, position and identity, new parts arrive and missing ones are hidden.
- Imported parts remember their file and where they sat in it (`source.path`, `source.node`).
- STEP and IGES through FormCAD's kernel worker: assemblies, colours (also STEP face colours and IGES solid colours read from the file) and shared parts at draft, medium, high, ultra or a custom quality. The source file is kept inside the project and the crash journal.
- `./formshot cad fetch` and Preferences > CAD Import download the CAD worker and check every file against a pinned record; `cad.status` says whether it is installed and what it can report.
- `scene.retessellate` rebuilds CAD parts at another quality, and the new `scene.set_part_mesh` swaps a part's mesh, so parts keep their ids, materials and selection. Scene > Retessellate opens a dialog for it.
- Hand-offs from the Form apps: what FormSculpt and FormFabric send through their GoF folder, FormSurface's painted maps and FormCAD's models are picked up while the window is open and offered for the person's answer first (decline, open once, always allow that app). `handoff.inspect` and `handoff.open` serve the window and agents.
- The import sheet (Mod+I, drops on the viewport and on Home): the file's size, counts and unit, the options, progress and Cancel, Import All for several files, File > Reimport and Recent Imports. Browser uploads go to `POST /api/imports` and are removed after a day without changes.
- Files given to the desktop app open: a project opens, models (now also 3MF, FBX, STEP and IGES) go to the import sheet.
- The command line takes import options on `render`, `convert` and `info`, and gains `probe` and `reimport`.
- The import sheet, the hand-off prompts and settings, and the CAD settings and dialog are translated into the 23 interface languages.

### Checked

- 94 files (3MF Consortium samples, Khronos glTF samples, the ufbx test files and our own) imported, and over 40,000 damaged copies gave errors, never a crash.
- Ten models with two option sets each imported, saved, reopened and saved again with identical documents.
- A 1.8 million triangle OBJ was cancelled at 23 % with the document unchanged.
- STEP and IGES ran with the real worker on Linux x86_64: a gearbox at four qualities, retessellation from draft to ultra with every part id kept, re-import of a changed file, cancel and timeout with no worker left running, and recovery after a crash with the source file deleted. The worker itself reports no progress within a file, no per-face colours and no assembly transforms.
- Hand-offs ran with real exports from FormSculpt, FormFabric and FormCAD and with FormSurface folders written by hand, through the engine and the window's prompt in headless Chrome.
- Not run: macOS and Windows, the Tauri desktop build (the open panel, native drops and launch opens ran against a stub only), and a live FormSurface export.

## 0.4.0 · 2026-12-02

The viewport is live: you can see the scene in four modes, pick and move parts in it, and keep a path-traced picture refining while you work.

### Added

- The viewport has four shading modes: Rendered, Material preview, Solid and Wireframe. The last three are drawn in the window itself, so they answer at once, with a soft contact shadow under the model.
- Click a part in the viewport to select it; Shift adds, Ctrl toggles, Ctrl+Shift removes, and Alt or a double click selects the whole group. Shift or Ctrl with a drag selects every visible part inside a box.
- Selected parts are outlined in every mode, over the path-traced picture too.
- A gizmo moves, rotates and scales the selection (Q, W, E and R), in world or local axes. Hold Ctrl to snap to the grid, to 15 degrees or to steps of 0.1. A drag is one undo step, even with several parts selected.
- Lights and cameras are drawn as outlines in the viewport, from their real shape, size and field of view.
- Navigation presets for mouse, trackpad and touch: orbit, pan, dolly, zoom, focal length on Alt and the wheel, and dolly toward the cursor.
- F frames the selection, Shift+F frames everything, Home resets the camera, Alt+Mod+1 to 6 look from the front, back, left, right, top and bottom, and O shows the rule-of-thirds guide (centre and safe-area guides too).
- While you move the camera the path tracer renders fast, lower-resolution passes, then climbs back to full resolution and keeps refining once you stop.
- The viewport chip says whether the picture is moving, refining or settled, how far it has converged, which device is drawing it, and, when the window is not drawing the path tracer itself, why.
- The viewport's island menu chooses the render device, the viewport quality (smooth, balanced or sharp) and adaptive sampling for the session, with a link to Preferences > Rendering for the saved choice.
- Region render on the graphics card: `render.region` (and Render Region in the viewport's menu, then a dragged rectangle) limits the GPU path tracer's passes and its sample counts to part of the image, while the rest keeps its samples. On the processor the engine answers that regions are not supported on that device yet and renders the whole picture.
- `render.status` and `render.frame` carry a job number that moves whenever the picture restarts from nothing, and `render.frame` gives no picture until the new job has one, so the viewport never shows the previous camera's picture as the new one.
- Every reply of `formshot-engine dispatch` carries the document's revision and content revision (`meta`), and the service forwards them on `/api/engine/dispatch` as the `X-Formshot-Meta` header.
- Switching adaptive sampling on the graphics card no longer recompiles the path-tracing kernel, so the first switch no longer stalls the picture for several seconds.
- The path tracer can run inside the window through WebAssembly and WebGPU, built with `./formshot engine wasm`. If it does not start within 45 seconds, or its graphics device is lost, the window switches to the engine's streamed frames and says why, and remembers the reason for that tab.
- The window's engine loads an exact copy of the open project from the service and follows its changes.
- After a crash, `file.recover_list` lists the sessions the engine kept a journal for, and `file.recover` brings one back with its undo history, from the palette, MCP or the command line.
- Agents and the command line can pick a part under a point (`view.pick`), frame parts (`view.frame`), read the scene's size (`view.bounds`) and list its meshes (`scene.meshes`); the engine catalogue now has 88 commands.

### Checked

- The viewport ran in headless Chrome against the real engine: all four modes, picking, box selection, outlines, gizmo moves, rotations with snapping and undo, light and camera outlines, framing and views, and the chip through moving, refining and settled. Under a fourfold CPU slowdown the layout shift fell to 0.00015, all of it from the top bar's Render button.
- A killed engine was recovered with `file.recover_list` and `file.recover`, with its document and three undo steps, directly and through the service.
- Region render ran through the engine on software Vulkan (lavapipe): the region converged on its own and the whole picture resumed after it was cleared; inside the region the pixels matched a full-image render exactly. On the processor the engine replied that regions are not supported there. The Render Region drag in the window has not been run against an engine that has the command.
- Job numbers ran on the processor and on software Vulkan: after a restart, status and frame reported the new job with no samples and no picture until its first pass. Revisions were read from the engine and through the service.
- The path tracer in the window has not drawn a frame anywhere yet. The software WebGPU available for testing (SwiftShader in headless Chromium) runs out of memory compiling the path-tracing kernel, so the start-up guard fell back to streamed frames, as designed. No browser with a real graphics card was tried, so streamed frames are what runs, unless a real GPU proves otherwise.
- Not run: the Tauri desktop build, Safari and Firefox, and trackpad, touch and Safari gestures, whose code paths were written but not exercised.

## 0.3.0 · 2026-12-02

FormShot can render on the graphics card, and the picture matches the one the processor makes.

### Added

- A path tracer that runs on the graphics card through Vulkan, Metal, Direct3D 12 and OpenGL, tracing rays with FormShot's own BVH traversal.
- On graphics cards that offer hardware ray queries, the GPU path tracer uses them to trace rays.
- The GPU path tracer renders everything the CPU engine renders (lights, sun, sky, studio sweep, environment images, materials, shadow catcher, depth of field and filters) and gives the same picture.
- Preferences > Rendering lists the processor and the graphics cards, and lets you choose which one renders; a device that cannot render shows why.
- `./formshot cli render` takes `--device cpu`, `gpu` or `gpu:<n>` and prints which device drew the picture.
- `./formshot cli devices` lists the render devices, with whether each can render and whether it offers ray queries.
- `./formshot cli bench` measures how many samples per second each device renders.
- When the graphics card cannot render a scene, or fails while rendering, the render moves to the processor and shows a note saying why.
- Adaptive sampling: pixels that are already clean stop taking samples so the noisy ones get them, with a switch in Preferences > Rendering.
- While you move the camera the viewport renders at a reduced resolution and returns to full size when you stop; Viewport quality (smooth, balanced or sharp) in Preferences > Rendering sets how far it goes down.
- Changing a material restarts only the part of the picture around the parts that use it; the rest keeps its samples.
- Surfaces that give off light are sampled as lights, so glowing panels and bulbs light a scene with much less noise.
- A surface that gives off light now casts shadows on the shadow-catcher floor.

### Checked

- GPU rendering was run only on software Vulkan and software OpenGL, with no physical graphics card. On four test scenes it matched the CPU picture within 0.00004 mean absolute difference with FormShot's own traversal, and within 0.00006 with hardware ray queries on software Vulkan.
- Metal and Direct3D 12 were not run, and hardware ray queries have not run on a real graphics card.

## 0.2.0 · 2026-12-02

FormShot can hold a scene, save it as a project and render it on the processor.

### Added

- A scene made of groups, parts, lights and cutaways, where parts can share one mesh and one material.
- Every change to a scene is a named command, and every command can be undone and redone.
- Dragging a value makes one undo step, not one per movement.
- Edits that belong together, such as an import, undo as one step.
- Locked parts and groups refuse changes until you unlock them; you can still rename them.
- Hidden groups hide everything inside them, and hidden lights stop lighting the scene.
- Materials share one layered surface: base colour and metalness, specular roughness and index of refraction, coat, transmission, a soft fuzz layer for cloth and emission.
- Lights: rectangle and disc area lights, point lights, spot lights and a sun, set in lumens, candela, nits or lux, with a colour or a colour temperature.
- Cameras with focal length, f-number and focus distance, and more than one saved camera per scene.
- A procedural sky and sun, a built-in studio sweep or a uniform colour as the environment, with rotation and brightness.
- A ground that catches shadows under the model, with optional reflection.
- Exposure in stops and a choice of tone maps (Neutral, AgX, ACES, sRGB and raw).
- FormShot projects save as `.fshot` files; saving the same scene twice gives the same file.
- A journal of the commands in a session, with rotating snapshots, so work can be recovered after a crash.
- Models are read from glTF and GLB, OBJ with MTL, STL and PLY files, and cleaned up on the way in: welded, given normals, repeated parts found, units and the up axis set, and stood on the floor.
- Pictures are written as PNG (8 or 16 bit), Radiance HDR and OpenEXR, and PNG and HDR pictures can be read.
- A path tracer that runs on the processor and makes the reference picture for every later renderer.
- A denoiser of FormShot's own that cleans the picture without touching the samples behind it.
- The path tracer gives the same picture whatever the number of processor threads: the sample scene rendered byte for byte the same on 1 and 2 threads.
- `./formshot render model.glb out.png --samples 256` renders a picture from the command line, with options for size, samples, threads, seed and denoising.
- `./formshot cli` runs the engine's command line program, `formshot-engine`: `render`, `info`, `convert`, `catalogue`, `dispatch`, `version` and `help`.
- `./formshot cli catalogue` lists all 75 engine commands (39 for the document, 25 for the app, files, history and rendering, and 11 aliases), and `./formshot cli info` describes a model or a project.
- `./formshot cli convert` writes a scene as GLB or as a `.fshot` project; a model taken through GLB and `.fshot` renders the same picture from both files.
- The window shows the engine's picture as it gets cleaner, with a chip that says whether it is still rendering or has settled.
- Orbit, pan and zoom move the camera from the viewport, and Frame All fits the scene.
- The Scene page lists the scene as a tree: select, rename, hide and lock parts from it.
- The Camera, Environment and Image pages change the camera, the environment, exposure, tone map and output size.
- Agents can read and change the scene through FormShot's MCP server, with your yes in the window first.
- The interface is translated into 23 languages.

## 0.1.0 · 2026-12-02

The family shell, with no renderer yet.

### Added

- The `./formshot` launcher for macOS and Linux and `formshot.bat` for Windows: install, boot, doctor, desktop builds and the rest, with `./formshot help` listing them.
- `./formshot doctor` checks the tools, the installs and the ports 5300, 5301 and 8300, one line each.
- `./build_app` builds the installable desktop app from start to finish.
- The FormShot service on 127.0.0.1:8300; it answers only this computer, and a change needs the FormShot window or your yes in it.
- Home: recent projects with previews, four starting templates (Empty studio, Product on white, Dark studio, Turntable), and a Trash you can restore from.
- Projects live in their own folder in `~/Documents/FormShot`.
- Open a project or a model with File > Open, or by dropping it on Home.
- The workspace: a viewport in the middle, a material library on the left (empty until materials arrive), an inspector on the right and a status bar.
- Menus, a command palette (Cmd or Ctrl+K) and keyboard shortcuts you can change.
- Items that are not built yet show in the menus greyed out, with a note saying they arrive in a later version.
- Preferences with General, Interface, Workspace, Keyboard Shortcuts, Rendering, Agent Programs and About pages.
- 29 themes and nine accent colours, applied before the first frame so the window never flashes.
- The interface is in English, with 25 more language tables in place for translation.
- The agent dock (Cmd or Ctrl+J): a shell, Chat, and tabs for Claude Code, Codex, Cursor and Antigravity when they are on your computer.
- Outside agents ask first: in Preferences you choose Ask, Allowed or Blocked.
- On macOS, the menus sit in the system menu bar; Preferences can bring them back into the window.
- The desktop shell with the Form family splash and the `.fshot` file association.
- The FormShot icon.
