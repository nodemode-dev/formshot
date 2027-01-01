# Import, CAD and family hand-offs

This page describes how a model gets into a FormShot document: the formats read, the options, units and axes, background jobs, re-import, textures, STEP and IGES through FormCAD's kernel worker, and what the other Form apps hand over. The code is in `native/crates/fsh-io` (readers, clean-up, `family/`), `native/crates/fsh-cad`, `native/crates/fsh-commands/src/ext/` (`import.rs`, `import/`, `cad.rs`, `handoff.rs`), `backend/app/routers/` (`imports.py`, `cad.py`, `handoff.py`) and `frontend/src/ui/` (`import/`, `cad/`, `handoff/`). The rationale and what ran are in the HASHOUT logs beside that code.

## Formats

| Format | Extensions | Reader | Notes |
| --- | --- | --- | --- |
| glTF, GLB | .gltf, .glb | fsh-io | materials with texture slots, KHR_texture_transform and the material extensions listed below; tangents kept; skins and face shapes, as the file stands or at a moment of one of its clips (see [Rigged models](#rigged-models)) |
| OBJ with MTL | .obj | fsh-io | `o` and `g` groups become nodes, one part per `usemtl`; polygons ear-clipped; MTL maps become slots |
| STL | .stl | fsh-io | binary facet colours (VisCAM/SolidView and Materialise conventions) become vertex colours |
| PLY | .ply | fsh-io | polygons ear-clipped; vertex colours |
| 3MF | .3mf | fsh-io (roxmltree, own ZIP reader) | unit from the file, Z up, build items and components, base materials, colour groups, composites, texture groups, multiproperties (first layer) |
| FBX | .fbx | fsh-io on ufbx, desktop engine only | the file's unit, Y up after conversion, Lambert, Phong and PBR materials, texture slots, embedded images; not in the browser engine |
| USD | .usda, .usdc, .usdz | fsh-io (own text parser, crate reader and package reader) | one layer's prims, transforms, meshes, materials and textures; see [`USD.md`](USD.md) and [`USDZ.md`](USDZ.md) |
| Rhino 3DM | .3dm | fsh-io (own reader) | archive versions 5 to 8: meshes, render meshes of polysurfaces and extrusions, block instances, layers and materials; see [`RHINO.md`](RHINO.md) |
| Alembic | .abc | fsh-io through the ogawa-rs crate (native builds only) | Ogawa files: every Curves object becomes a strand part (points, widths halved to radii or an `arbGeomParams` radius or width, an `arbGeomParams` colour), first sample only; polygon meshes, Xform placements and animation are not read, and cubic curves are drawn through their control points. A GoF entry may be an Alembic or USD file of curves (a groom), which arrives the same way |
| IFC | .ifc | fsh-io (own Part 21 reader) | the building's structure as groups, element geometry, class and style colours, properties as metadata; see [`IFC.md`](IFC.md) |
| STEP | .step, .stp | fsh-cad through FormCAD's kernel worker | assemblies, body colours, face colours read from the file, shared shapes |
| IGES | .iges, .igs | fsh-cad through the worker | solid colours and names read from the file |

Detection looks at content first (3MF a ZIP holding a `.model` part, USD the crate file's signature, a package's first member or the text form's header, 3DM its start section, FBX its binary magic or `FBXHeaderExtension`, IFC and STEP `ISO-10303-21;` with an IFC schema for the first, IGES an `S` in column 73), then the extension. Not read: 3MF slice, beam lattice, volumetric and boolean extensions; FBX NURBS, skins, blend shapes, cameras, lights and animation (reported as warnings); STEP PMI and layers; the USD, 3DM and IFC limits are on their own pages.

## Options

`file.import {path, ...}` (and `import.start`, and `file.open` of a model) takes:

| Option | Values | Default |
| --- | --- | --- |
| `name` | the name of the imported top node | the file's stem |
| `units` | auto, mm, cm, m, in, ft | auto: declared by the file, else guessed |
| `up_axis` | auto, y, z | auto: declared by the format |
| `stand_on_floor` | stand the model on the ground | true |
| `center` | move the footprint's centre to the origin | false |
| `frame` | frame the camera on the result | when the scene had no parts |
| `merge` | put everything under one group | false (several roots get a wrap group) |
| `cad_quality` | draft, medium, high, ultra, or `{chord, angle}` | medium |
| `clip` | glTF and GLB: the name of a clip in the file, in any case, or its number from 0 | none: the model as it stands |
| `clip_time` | seconds into the clip | 0 |
| `native` | read the FormShot materials a GLB from FormShot carries in its extras; false imports the file's plain glTF values instead | true |
| `options` | the older clean-up object (`unit`, `up_axis`, `centre`, `stand_on_floor`, ...) | read first; top-level names win |

`native` matters only for a GLB that FormShot exported with its material JSON (`export.model` with `native`): by default each such material comes back exactly as it was, and with `native` false the import reads the glTF values alone. How the JSON is written and read is in [`EXPORT.md`](EXPORT.md).

Calls written for earlier engines keep working and give the same documents, apart from the new source metadata. The window's import sheet remembers up axis, the switches and the CAD quality in the browser, and defaults units to the probed unit with a warning when it was guessed.

## Rigged models

A glTF or GLB with a skeleton is read posed. Without `clip` its points stand where the file's nodes put its joints, and its face shapes carry the weights the file gives them. With `clip` (and `clip_time`) the joints and weights are those of that clip at that second, read as the file interpolates them: stepped, linear or cubic. A time past the end is the clip's last moment. A name the file does not have is refused with the list of the clips it has; a clip on any other format is refused too. `import.probe` and an import without `clip` list the clips among the warnings.

The result is a still model. FormShot keeps no skeleton, so for another moment import the file again. The clip and the time are kept on the top node with the other options, and `file.reimport` reads the same moment. A skinned part has its place in its points, at the scene's origin, as glTF asks; the joints arrive as empty groups. Normals and tangents turn with the points. The options are on the command and on agents' tools; the import sheet has no field for them yet.

## Units and axes

Every reader's result goes through one clean-up pass: validate, weld, normals (area weighted, 30 degrees), MikkTSpace tangents where a mesh has uvs and normals but no tangents, repeated parts found (also rotated or mirrored copies, matched through the shared triangle list), units, up axis (one linear map, local transforms conjugated), then floor and centre on the root transforms only.

A unit comes from the option, else the file (3MF always declares one; FBX gives its scale; glTF is metres; STEP and IGES read through the worker in millimetres), else a guess from the bounding-box diagonal: under 0.5 the file is taken as metres, under 50 as centimetres, else millimetres. The guess carries a confidence (0.5 at a threshold, rising to 0.95 one decade away) and candidate units that give a 5 mm to 20 m object. A guessed unit is reported (`unit_guessed`), and the sheet says so, because a 1.2 m model is guessed as centimetres.

`import.probe {path}` answers what a file holds without changing the document: format, declared and guessed units, up axis, bounds in file units and in metres at the guessed unit, triangles, meshes, nodes, materials, textures, images in the file, texture slots and warnings. For STEP and IGES it reads the header (schema, writing system, declared unit, entity counts) and, when the worker is installed, opens the file without tessellating (bodies, groups, faces, colours); triangles and meshes are then null.

## Where nodes came from

Every imported node records its origin in its metadata: `source.path` (the absolute file) and `source.node` (its path inside the file, names joined by `/`). The import's top nodes also hold `source.options` (the geometry options with the resolved unit and up axis), so a re-read cannot flip a unit guess. A mesh whose vertices all share one colour has it folded into its part's material (a numbered copy of the material when parts sharing it differ), and the mesh then keeps no colours, nor does a mesh whose colours are all white; a mesh whose colours vary keeps them, the CPU path tracer multiplies the material's base colour by the colour interpolated across each triangle (in linear sRGB, before a configurator tint, which still replaces it), and the GPU engine hands such a scene to the CPU ([`GPU-ENGINE.md`](GPU-ENGINE.md)). Parts whose mesh keeps vertex colours carry `material.vertex_colours = multiply`; masked glTF materials put their cutoff in `material.alpha_cutoff`. [`FILE-FORMAT.md`](FILE-FORMAT.md) lists every key.

## Jobs

`file.import` imports at once. `import.start` runs the read and the clean-up on a worker thread and answers `{job}` at once; the document changes on the first engine call after the worker finishes, as one undo step and one journal command, and never while a history group is open (stage `waiting`). `import.status {job}` answers `{job, state, stage, fraction, path, seconds, result?, error?}` with state running, done, failed, cancelled or stale; without `job` it lists this engine's jobs. `import.cancel {job}` stops it (a CAD job kills the worker) and the document stays exactly as it was. Opening, creating, closing or recovering a document while a job runs cancels it and marks it stale. Jobs belong to their engine session and end with it.

## Re-import

`file.reimport {nodes?}` reads the source files of the given imported nodes again (every imported node when none is given), with the options stored on their top nodes. Parts match by `source.node`, then by a name unique on both sides, then by a shape unique on both sides, so a part renamed in the file keeps its material. Matched parts keep their transform and material (and every slot edit), take the file's name only if the person had not renamed them, and get the new mesh in place (their ids stay); parts new in the file arrive; parts gone from the file are hidden and marked `source.missing`, and come back when they return. CAD files are re-read at the quality their parts carry now. One undo step. A texture whose image changed in the source is not refreshed on matched parts. A missing source file is an error for that file only. A model uploaded from a browser is kept in `<projects>/.imports/<id>/` for this, and the service removes upload folders after 24 hours without changes; re-import of those parts then reports the source as missing.

## Textures

Readers turn each material's maps into texture slots ([`MATERIALS.md`](MATERIALS.md)), with uvs stored v up:

- **glTF.** baseColorTexture to base_color (multiplied by the factor), metallicRoughness to specular_roughness (g) and base_metalness (b), normal (with its scale), emissive (times emissive_strength), alpha in BLEND mode to geometry_opacity (soft coverage), and in MASK mode a hard cutoff: a MASK material with an alpha texture gets a small graph driving geometry_opacity with `clamp((alpha * factor - cutoff + 1e-4) * 1e4, 0, 1)`, so coverage is 0 or 1 at the cutoff in both tracers (an untextured MASK material is simply 0 or 1), texCoord sets, KHR_texture_transform, sampler wrap and filters. Extensions read: clearcoat, transmission, ior, specular, sheen, volume, iridescence, dispersion, anisotropy (strength), emissive_strength. sheenColorTexture drives fuzz_color and sheenRoughnessTexture (alpha) fuzz_roughness, both multiplied by their factors. Occlusion and inputs without a slot (transmission, specular colour, clearcoat normal, thickness, iridescence) are recorded on the material only.
- **MTL.** map_Kd, map_Ks, map_Ns (inverted), map_Pr, map_Pm, bump, norm, map_d, map_Ke and disp, with -o, -s, -clamp, -bm and -imfchan.
- **3MF.** texture2d parts with their tile style and filter, as a base_color slot.
- **FBX.** base colour, roughness or glossiness, metalness, normal, emission, specular, bump, displacement and opacity maps, UV sets by name, the texture transform and embedded content.

The import then reads each image it can find (beside the model or inside it: GLB buffers, data URIs, 3MF parts, FBX content) and embeds PNG, JPEG, Radiance HDR and OpenEXR files in the project as `fshot:textures/<sha256-32>.<ext>`, once per distinct content. Other formats (WebP, KTX2, DDS, GIF, BMP, TIFF) are skipped and their slots dropped; files above 256 MiB stay referenced by path; missing files and files outside the model's folder keep their reference and sample the slot's fallback. The reply's `textures` block lists what was embedded, referenced, missing and skipped. Both path tracers sample these textures; how they are loaded and filtered is in [`MATERIALS.md`](MATERIALS.md).

**Materials made elsewhere.** MaterialX documents (`.mtlx`) and PBR texture sets (folders or ZIP archives of maps) are not models: they become materials through `material.import_mtlx` and `material.import_maps`, with their images kept in the project the same way. [`MATERIAL-IMPORT.md`](MATERIAL-IMPORT.md) has the commands, the MaterialX models read and the naming rules for texture sets. The USD reader fills texture slots from the textures a stage or package names; 3DM and IFC bring colours and values only, with no texture maps.

## CAD: STEP and IGES

STEP and IGES are opened by FormCAD's kernel worker (OpenCascade), a separate program FormShot starts and talks to in JSON lines; the engine never downloads anything.

**Getting the worker.** `./formshot cad fetch` (or Download in Preferences > CAD Import, or the line under the import sheet's CAD row) downloads release `occt-8.0.1` from FormCAD's published binaries, checks a record pinned by SHA-256, the archive against `SHA256SUMS` and every unpacked file against the record, and installs it in `<user cache>/formshot/workers/occt-8.0.1/` (`FORMSHOT_CACHE`, else `~/.cache`, `~/Library/Caches` or `%LOCALAPPDATA%`). `./formshot cad status` and `cad.status` say whether it is there. The engine looks in `FORMSHOT_CAD_WORKER` first, then beside the program, then in the cache. `FORMSHOT_CAD_RELEASE_URL` points the download at a mirror; `FORMSHOT_CAD_TIMEOUT` sets the per-request timeout (600 s by default) and `FORMSHOT_CAD_HELLO_TIMEOUT` how long a starting worker may take to answer (120 s by default).

**Quality.** Chord is the largest distance between a triangle and the surface, as a fraction of the model's bounding-box diagonal; angle is in degrees.

| Preset | Chord | Angle |
| --- | --- | --- |
| draft | 0.002 | 30 |
| medium | 0.0005 | 20 |
| high | 0.00015 | 12 |
| ultra | 0.00005 | 6 |
| custom `{chord, angle}` | above 0, at most 0.1 | 1 to 90 |

**What arrives.** Assembly groups and one part per body, in metres, Z up converted like any other file; one material per colour; bodies that are the same shape share one mesh. The worker reports body colours for STEP; FormShot reads STEP face colours and IGES solid colours and names from the file itself and applies them when they can be matched to the bodies, with a warning otherwise. Parts carry `source.cad`, `cad.mesh`, `cad.quality`, `cad.unit` and `cad.up`. The file is kept in the project under `sources/` (up to 64 MiB) and in the crash journal; a save writes only the sources some part still names. `cad.parts {nodes?}` lists the CAD parts with their source, quality, unit and up axis.

**Tessellating again.** `scene.retessellate {nodes?, quality}` (Scene > Re-tessellate CAD Parts) rebuilds the meshes of CAD parts from the kept source at another quality, as one undo step; each part keeps its id, name, placement, material, visibility and selection, and shared meshes stay shared. Locked parts are skipped. It runs while you wait (no progress, no cancel).

**Limits.** The worker sends no progress inside the open or one body's tessellation, no face colours, no IGES colours and no instance matrices; FormShot works around the colours and derives sharing by matching tessellations. Only tested on Linux x86_64.

## Hand-offs from the other Form apps

| App | What it writes | How FormShot takes it |
| --- | --- | --- |
| FormSculpt | GoF: `<stem>.glb`, `.obj` or `.fbx` in its watched folder with a `gof.json` manifest | the GoF folder is watched; entries for `any` (or a future `formshot` target) are offered |
| FormFabric | GoF entries from `formfabric.gof.send`; glTF, GLB and OBJ exports | as FormSculpt; models through the usual readers |
| FormSurface | `<data>/exports/<stem>/<stem>_<map>.<ext>` map folders, in its own names or one of twelve templates, texture sets and UDIM tiles, and a `# FormSurface` OBJ | its export folder is watched; maps become document textures with roles and colour spaces on the matching materials |
| FormCAD | GLB with its title and design unit, 3MF, STEP | as models (the title and design unit are recorded); STEP through the CAD worker |

The service scans the GoF folder (`FORMSHOT_HANDOFF_GOF`, `FORMSCULPT_GOF` or `~/Formsculpt/GoF`) and FormSurface's exports (found from `FORMSHOT_HANDOFF_SURFACE`, `FORMSURFACE_DATA`, FormSurface's running service, or `~/FormSurface`) every 2 s while the window is open. Nothing that was there before the first scan is offered. Each arrival is held: the window asks Decline, Open once or Always allow <App>, and whether to add it to this document or open it as a new one; per-app choices (ask, always, block) are in Preferences > Hand-offs. File > Open a Hand-off lists everything in both places. `handoff.inspect {path, item?}` says what a file or folder is and holds; `handoff.open {path, item?, as}` brings it in as one undo step, recording `source.app` and the other hand-off keys. Outside agents use the same commands through MCP, under the same consent as every other change.

**MaterialX sidecar.** A GoF entry may carry its materials as a MaterialX document beside its model: the entry's `materialx` field names it (a plain file name ending in `.mtlx`), or else a file with the model's name and `.mtlx` is used when it is there. `handoff.inspect` shows its path under the entry's `materialx`. `handoff.open` reads it as `material.import_mtlx` does (OpenPBR Surface, Standard Surface, glTF PBR and UsdPreviewSurface, with their maps kept in the project) and, in the same undo step, gives every part whose material has the same name as a sidecar material the sidecar's one, then removes the replaced material. Sidecar materials no model material is named after are listed under `materialx.unmatched` and not added; a sidecar that cannot be read leaves the model's materials and says why under `materialx.error`. So one GoF folder carries meshes and full materials (subsurface, coat, fuzz and their maps), which glTF alone cannot.

**Keep in sync.** A hand-off whose model file is a mesh (a GoF entry's file, a FormSurface OBJ, a FormCAD GLB or 3MF opened by path) can be kept in sync: the switch on its row in Open a Hand-off, or the box Keep in sync in the dialog that opens it, makes FormShot read the file again whenever the app saves a new version. The file as it is when the switch goes on is the baseline, so nothing is read until the next save. A change is read when the file has stopped changing for 1.5 s and is whole (a half-written GLB, 3MF or USDZ waits), by `file.reimport` on the nodes that came from that file, so part ids, materials and placement stay and the change is one undo step labelled Re-import. Several saves in a row are one re-import. It pauses while the document has an import job, a render queue job at work or an open history group (a script batch, presentation mode, a drag) and goes on when that ends, and it never reads a file of an app blocked in Preferences > Hand-offs. The row's state says Watching, Change seen, Updating, Updated, Paused, Source removed or an error; a removed file leaves its parts in place. The links are kept in `handoff.json` beside the app choices, and the watcher runs only while the window is open, so a headless service never re-imports. FormSurface folders of maps without a mesh cannot be kept in sync. A re-import uses the import options stored with the nodes, and a hand-off opened with `handoff.open` stores none, so an OBJ whose manifest declares centimetres is read again with the unit guessed; a GLB is metres either way. It has been run against stand-in writers of the three apps, not against FormSculpt, FormCAD or FormSurface themselves.

Files given to FormShot when it starts (by the system or by FormPortal) arrive as `formshot://open-paths`: a `.fshot` opens, models go to the import sheet. Folders given that way are not routed yet.

## In the window

File > Import Model (Mod+I), a drop on the viewport or on Home, or Open a Hand-off. In a browser, files are uploaded to `/api/imports` with their sibling files (glTF buffers and images, OBJ's MTL and maps); on the desktop the real path is used. The sheet shows the probe, the options and the progress of the job; Import All applies the options to the rest of a multi-file drop. File > Reimport reads the selection's sources again; File > Recent Imports reopens one of the last eight.
