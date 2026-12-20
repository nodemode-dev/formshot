# The .fshot project file and the crash journal

This page describes FormShot's project file, format 1.0.0, as written and read by the `fsh-format` crate of engine 0.2.0. It is the reference for anyone writing a reader, a converter or a recovery tool. Lengths are in metres, angles in radians and colours in linear ACEScg unless a field says otherwise.

## The container

A `.fshot` file is a ZIP archive with deliberately narrow rules, so that the same document always produces the same bytes and a reader can check everything cheaply.

| Rule | Value |
| --- | --- |
| Compression | none: every member is stored (method 0) |
| Size limits | no ZIP64, at most 65,535 members and 4 GiB in all |
| Member date and time | 1980-01-01 00:00 (DOS date and time) for every member |
| General purpose flag | 0x0800 (names are UTF-8) |
| Version needed to extract | 1.0 |
| Made by | Unix, version 2.0 |
| External attributes | regular file, mode 0644 |
| Data descriptors and comments | none |
| Alignment | member data starts on a 4-byte boundary; when padding is needed the local header carries one extra field with id 0x4653 filled with zero bytes |
| Central directory extra fields | none |

Any tool that writes plain stored ZIP files can produce a file FormShot reads, as long as the members below are present and valid. A deflated member is refused with a message naming the member, rather than read with an extra decompression dependency.

## Member order

Members are always written in this order:

| Order | Member | Contents |
| --- | --- | --- |
| 1 | `manifest.json` | what the file is and what it holds |
| 2 | `scene.json` | the document without meshes and materials |
| 3 | `materials/<key>.json` | one material per member, ascending key |
| 4 | `meshes/<key>.fshmesh` | one binary mesh per member, ascending key |
| 5 | `textures/<sha256-32>.<ext>` (or the older `textures/<fnv64 hex>-<byte length>.<ext>`) | embedded texture files the scene references, ascending name |
| 6 | `sources/<fnv64 hex>.<ext>` | kept STEP and IGES files some node still refers to, ascending name; only when there are any |
| 7 | `preview.png` | optional preview picture |
| 8 | anything else | members from a newer writer, kept unchanged, ascending name |

When a kept member has the same name as one the writer produces, the writer's own member wins.

## JSON members

Every JSON member is canonical: UTF-8, two-space indentation, object keys sorted bytewise, numbers in their shortest round-trip form (fields stored as 32-bit floats print their shortest 32-bit digits), arrays of plain values on one line, and a final newline. Document keys (node ids, mesh, material and texture keys) are decimal strings wherever they appear as map keys or in lists.

### manifest.json

| Field | Value |
| --- | --- |
| `format` | `"formshot.project"` |
| `format_version` | `"1.0.0"` (semantic version) |
| `writer` | `{"app": "FormShot", "version": "<engine version>"}` |
| `scene` | `"scene.json"` |
| `meshes` | mesh keys, ascending, as decimal strings |
| `materials` | material keys, ascending, as decimal strings |
| `textures` | embedded texture member paths, ascending |
| `sources` | kept CAD source member paths, ascending; the field is left out when there are none |
| `preview` | `"preview.png"`, or null when there is none |
| other fields | kept verbatim from a newer writer |

### scene.json

The scene member is the document's stored form without its meshes and materials, which live in their own members. Its fields are `format_version`, `info` (name, author, description, writer), `display_unit`, `next_key` (the key counter, never rewound), `roots`, `nodes` (by id), `textures` (texture references by key), `cameras`, `active_camera`, `environment`, `ground`, `image_style` and `render`. Fields this version does not know are kept and written back by the next save.

Each node carries its name, kind (group, part, light or cutaway), parent, children, local transform, visibility, lock, ray visibility, optional part colour, metadata and optional pivot. Transforms are translation, rotation as a quaternion in x, y, z, w order, and scale, applied as translation times rotation times scale.

The environment source is one of `sky` (procedural sky parameters), `hdri` (an equirectangular Radiance HDR or OpenEXR image: a `fshot:textures/...` member when the engine embedded it, else a path), `uniform` (one colour) or `studio` (the renderer's built-in studio sweep). Files from before the studio source existed simply never contain it.

### Fields added for lighting, cameras, the image and output

**The rule.** Every field below is optional and left out of the JSON while it holds its default, so a document that does not use a feature writes exactly the bytes it wrote before the feature existed, and older files load unchanged and re-save byte for byte. A reader takes a missing field as its default. Commands follow the same rule: a value set back to its default disappears from the file again. [`LIGHTING.md`](LIGHTING.md), [`IMAGE.md`](IMAGE.md), [`OUTPUT.md`](OUTPUT.md) and [`DENOISE.md`](DENOISE.md) describe what the fields mean.

Light nodes (`light` in a node of kind light):

| Field | Default (left out when) | Stored form |
| --- | --- | --- |
| `spread` | 180 | degrees, 0 to 180 |
| `edge_softness` | 0 | 0 to 1 |
| `ies` | absent | `{texture, multiplier, rotation, intensity}`: a texture key naming an `.ies` file, multiplier 0 to 1e6, rotation in radians, intensity `"power"` or `"file"` |
| `links` | every list empty | `{include, exclude, shadow_include, shadow_exclude}`, each a list of node ids (numbers or decimal strings) and itself left out when empty |

`environment`:

| Field | Default (left out when) | Stored form |
| --- | --- | --- |
| `pins` | empty | a list of at most 32 `{id, name, enabled, direction, shape, roll, softness, intensity, colour, camera}`; `direction` is `{"mode": "lat_long", "latitude", "longitude"}` or `{"mode": "world", "vector"}`, `shape` is `{"kind": "disc", "diameter"}` or `{"kind": "rect", "width", "height"}` (radians), intensity in nits, colour as a light colour (kelvin or RGB) |
| `dome` | absent | `{radius, height, ground}` (metres; height 0 to radius) |
| `backplate` | absent | `{texture, fit ("fill", "fit" or "stretch"), intensity (0 to 100), enabled}` |
| `background_image` | absent | `{texture, rotation, intensity (0 to 100), reflections, enabled}` |
| `source.sky.model` | `"simple"` | `"simple"` or `"hosek_wilkie"` |

Each camera in `cameras`:

| Field | Default (left out when) | Stored form |
| --- | --- | --- |
| `projection` | (always written) | `"perspective"`, `"orthographic"`, and now `"shifted_perspective"`, `"fisheye"`, `"equirectangular"`, `"cylindrical"` |
| `shift_x`, `shift_y` | 0 | fractions of the sensor's width and height, -2 to 2 |
| `fisheye_mapping` | `"equidistant"` | or `"equisolid"` |
| `fisheye_fov_deg` | 180 | 1 to 360 |
| `fisheye_crop` | `"circular"` | or `"full_frame"` |
| `aperture_shape` | `"round"` | or `"bladed"` |
| `aperture_blades` | 6 | 3 to 16 |
| `aperture_rotation_deg` | 0 | -360 to 360 |
| `anamorphic_squeeze` | 1 | 0.25 to 4 |
| `keep_focus` | false | |

`image_style` (the existing `exposure` and `tone_map` are always written):

| Field | Default (left out when) | Range |
| --- | --- | --- |
| `temperature` | 6000 | 1667 to 25000 |
| `tint` | 0 | -100 to 100 |
| `highlights`, `shadows`, `whites`, `blacks` | 0 | -1 to 1 |
| `saturation` | 1 | 0 to 4 |
| `contrast` | 1 | 0.25 to 4 |
| `bloom` | 0 | 0 to 1 |
| `bloom_threshold` | 3 | -4 to 16 |
| `bloom_knee` | 0.5 | 0 to 1 |
| `bloom_size` | 0.03 | 0.001 to 0.25 |
| `sharpen` | 0 | 0 to 4 |
| `sharpen_radius` | 1 | 0.3 to 10 |
| `chromatic_aberration` | 0 | -0.05 to 0.05 |
| `vignette` | 0 | 0 to 0.95 |
| `vignette_roundness` | 1 | 0 to 1 |

`tone_map` keeps its names (`neutral`, `agx`, `aces`, `srgb`, `raw`) and gains an object form for OpenColorIO: `{"ocio": {"config": "<path of config.ocio>", "display": "", "view": "", "looks": []}}` (empty display or view mean the config's defaults; the config is a path on disk, not a member of the project).

`render`:

| Field | Default (left out when) | Stored form |
| --- | --- | --- |
| `passes` | empty | a list of pass names in the engine's order, for example `["diffuse_direct", "depth"]` (the groups `all`, `light`, `data`, `id` and `cryptomatte` are accepted on input) |
| `ao_distance` | 1 | metres, above 0, at most 1000 |
| `denoising` | the whole block at its defaults | `{denoiser ("own" or "oidn"), quality_viewport, quality_final ("fast", "balanced" or "high"), strength (0 to 1)}`; defaults own, fast, high, 1. When any field differs, all four are written |

### Blocks added for shots, animation and light transport

The same rule holds for five document blocks of `scene.json`, each left out while it is empty: `shots` (named views, see `SHOTS.md`), `variants` (material variant sets and model sets), `configurator` (options, choices, actions and rules, see `CONFIGURATOR.md`), `measurements` (the list and the label precision, see `MEASURE.md`) and `animation` (frame rate, range, tracks with their keys, and rigs, see `ANIMATION.md`). `render` gains `motion_blur` (`enabled`, `shutter`, `position`) and `transport` (`spectral`, `caustics`), and materials gain the medium, subsurface, rounded edge and fibre fields of `MATERIALS.md`, all left out at their defaults. Cutaway nodes carry their shape, cap, targets and invert flag. A project that uses none of these writes the bytes it wrote at 0.8.0.

IES profiles, backplates and background images are document textures like material images: entries of `textures`, embedded as `textures/<sha256-32>.<ext>` members (IES files with the extension `ies`) and written by a save when something names them. `texture.remove` clears the profiles and pictures that name a removed texture.

### Studio preset files

A studio preset is not part of a project; it is a separate JSON file (`format: "formshot.studio"`, `version: 1`), described in [`LIGHTING.md`](LIGHTING.md). Built-in presets ship in the app's library resources (`assets/library/studios/<id>.json`), and the user's own live in `<user data>/formshot/library/studios/`. Applying a preset changes the document through one command; nothing records which preset was applied apart from the studio group's `studio.group` metadata.

### materials/&lt;key&gt;.json

One material: `name`, `type_id` (one of the 18 material types: generic, plastic, plastic_clear, metal, metal_brushed, paint, paint_metallic, glass, glass_thin, liquid, gem, rubber, fabric, ceramic, diffuse, emissive, wood, stone), `params` with every surface parameter written out explicitly, `textures` (texture keys), and three optional fields, `slots`, `graph` and `labels`. The surface parameters follow the layered model of OpenPBR Surface: base, specular, transmission, subsurface, coat, fuzz, thin film, emission and geometry groups. Unknown fields are kept per material. The fields a reader treats as known are listed in fsh-scene's `MATERIAL_FIELDS`.

`slots` and `graph` are left out entirely when empty, so a material without them encodes to the same bytes as before they existed. [`MATERIALS.md`](MATERIALS.md) describes what they mean; their stored form:

| Field | Form |
| --- | --- |
| `slots` | an object keyed by material input name (`base_color`, `specular_roughness`, `base_metalness`, `specular_weight`, `coat_weight`, `coat_roughness`, `emission_color`, `geometry_opacity`, `normal`, `bump`, `displacement`), each value a texture slot: `texture` (a texture key), `projection` (`{"kind": "uv", "set": 0}`, `{"kind": "box", "blend": 0.5}`, `{"kind": "planar"}`, `{"kind": "cylindrical"}` or `{"kind": "spherical"}`), `transform` (`offset` [u, v], `scale` [u, v], `rotation` in radians, `space` object or world), `wrap` (repeat, clamp, mirror), `filter` (nearest, bilinear, trilinear), `colour_space` (srgb, linear, acescg, data, or null for the input's default), `channel` (rgb, r, g, b, a, luminance), `range` [low, high], `invert`, `multiply`, `strength`, `flip_y` and `fallback` (an RGBA texel or null) |
| `graph` | `nodes`, an object keyed by node id as a decimal string, each node holding `kind`, its settings, `inputs` (unlinked values: a number or [r, g, b]), `position` [x, y] and `label`; `links`, a list of `{"from": [node, "socket"], "to": [node, "socket"]}` sorted by target then source; `outputs`, an object keyed by material input name whose values are `[node, "socket"]` |

Both are written in a stable order (sorted keys, sorted links), so a graph saves to the same bytes every time.

`labels`, also left out when empty, is a list in print order (later labels print over earlier ones). Each label: `id` (unique non-zero within the material), `name`, `texture` (a texture key or null), `colour_space` (or null), `origin`, `normal` and `up` ([x, y, z] in the object space of the part wearing the material, metres), `size` ([width, height], metres), `rotation` (radians about the normal), `depth` (metres), `opacity` (0 to 1), `two_sided`, `visible`, `roughness` and `metalness` (0 to 1, or null to leave the surface's). A load refuses zero or negative sizes and depth, a normal parallel to up, values out of range and duplicate ids; unknown label fields in a file do not make the load fail (commands, by contrast, refuse them). A label's image is listed in the material's `textures` like a slot's.

## Mesh members (mesh layout 1.0)

A mesh member is little endian: a 64-byte header, the mesh name, then the arrays. Every array starts on a 4-byte boundary.

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 8 | magic `FSHMESH` followed by a zero byte |
| 8 | 2 | layout major version (1) |
| 10 | 2 | layout minor version (0) |
| 12 | 4 | header size in bytes (64) |
| 16 | 4 | vertex count V |
| 20 | 4 | index count I (a multiple of 3) |
| 24 | 4 | flags: 1 normals, 2 tangents, 4 colours |
| 28 | 4 | UV set count U (at most 16) |
| 32 | 4 | name length N in bytes (at most 65,536) |
| 36 | 12 | bounds minimum, three 32-bit floats (zero for an empty mesh) |
| 48 | 12 | bounds maximum, three 32-bit floats |
| 60 | 4 | reserved, zero |
| 64 | N, padded to 4 | name, UTF-8 |

After the name come, in this order:

| Array | Present when | Values |
| --- | --- | --- |
| positions | always | 3V floats |
| normals | flag 1 | 3V floats |
| tangents | flag 2 | 4V floats (x, y, z and the handedness sign) |
| UV sets | U greater than 0 | U arrays of 2V floats each |
| colours | flag 4 | 4V floats, linear RGBA |
| indices | always | I unsigned 32-bit integers, a triangle list |

For layout 1.0 the member length must be exactly 64 + N rounded up to 4 + 4 bytes per float + 4I. A later minor version may append sections and flags; a 1.0 reader then requires only the prefix it knows. A different major version is refused.

**Layout 1.1: strands.** A strand mesh (hair, fur; see `docs/MATERIALS.md`, Fibres) is written as layout 1.1 with flag 8 and no indices: the positions are the strands' points, colours (flag 4) and the first UV set are per point, and after the indices come a strand count C (unsigned 32-bit), C point counts (unsigned 32-bit, each 2 to 4096, summing to V) and V radii (32-bit floats, in the mesh's units). Triangle meshes are still written as layout 1.0, byte for byte as before. An engine older than 0.27.0 reads a 1.1 member's 1.0 prefix: the points arrive as a mesh with no triangles, so the strands are not drawn, and its next save writes the member back as 1.0 without them.

## Embedded textures

A texture file can travel inside the project. It is stored as `textures/<first 32 lowercase hexadecimal digits of its SHA-256>.<ext>`, where the extension is one to eight lowercase letters or digits, and the texture reference's path becomes `fshot:textures/...`. Members written by earlier engines are named `textures/<16 lowercase hexadecimal digits of the FNV-1a 64 hash>-<byte length>.<ext>`; a load accepts both and checks each against its name (SHA-256 for the new form, hash and length for the old). An embedded texture may hold at most 256 MiB. A save writes only the textures the scene references and fails if a referenced texture has no bytes. A load refuses an `fshot:` reference whose member is missing. Any other path is an external reference and is left untouched.

Model imports embed the textures they find: PNG, JPEG, Radiance HDR and OpenEXR files beside the model or inside it (GLB buffers, data URIs, 3MF package parts, FBX embedded content), deduplicated by content. Other image formats are skipped; files above the cap stay referenced by their absolute path; missing files keep their reference, made absolute inside the model's folder, and their slots sample the fallback. Images named by path in a command are embedded when the command runs, not at save time: `material.set_slot {path}`, `material.label_add` and `material.label_set {path}`, `texture.add {texture: {path}}`, and `environment.set` with an HDRI source rewrite the path to `fshot:textures/<sha256-32>.<ext>` and keep the bytes, so the resolved command in the journal and the saved file both name the member. The same rules apply: PNG, JPEG, Radiance HDR or OpenEXR content of at most 256 MiB; a missing file, another format or a larger file keeps its path as given (relative paths start at the document's folder). A save writes every member a texture reference names, plus the member an embedded environment names, which is not a material texture.

## Kept CAD sources

A STEP or IGES file imported through the CAD worker is kept inside the project, so its parts can be tessellated again at another quality after the original file is moved or deleted. It is stored as `sources/<16 lowercase hexadecimal digits of its FNV-1a 64 hash>.<ext>` and listed in the manifest's `sources` field; the part nodes name it in their metadata as `source.cad: "fshot:sources/..."`. A load checks the name, that the member holds at most 64 MiB, and that its hash matches the name. A source above 64 MiB is not kept; its parts name the absolute path instead. A save writes only the sources that some node's metadata names; the running session keeps every source it has seen, so undoing the removal of a CAD part and saving again writes its source back.

## Metadata written by imports

Imports, re-imports and hand-offs record where nodes came from in each node's `metadata` map (string keys and string values), which older readers keep like any other metadata:

| Key | On | Meaning |
| --- | --- | --- |
| `source.path` | every imported node | absolute path of the model file (or of the folder for maps only) |
| `source.node` | every imported node | the node's path inside the file, names joined by `/`; empty for a group holding the whole file |
| `source.options` | the import's top nodes | the geometry options with the resolved units and up axis, as JSON |
| `source.missing` | parts a re-import hid | `"true"` until the part returns |
| `source.cad`, `cad.mesh`, `cad.quality`, `cad.unit`, `cad.up` | CAD parts | the kept source (or path), the body and slot, the tessellation quality (a preset name or `chord,angle`), unit and up axis |
| `source.app`, `source.handoff`, `source.title`, `source.writer`, `source.folder`, `source.design_unit`, `source.gof.*`, `source.template`, `source.maps` | hand-offs | which Form app wrote it, how it arrived, and every FormSurface map with its role |
| `material.vertex_colours` | parts | `multiply`: the mesh's vertex colours multiply the base colour |
| `material.alpha_cutoff` | parts | the glTF mask cutoff, kept for a later hard cutoff |
| `studio.group` | the root group a studio preset made | the preset's id or name; the next apply replaces groups carrying it |

## Newer files in older engines

The format version stays 1.0.0: every addition is optional and older files load unchanged and resave to the same bytes. What an engine from before each addition does with a file that uses it:

| Addition | Older engine |
| --- | --- |
| `slots`, `graph` and `labels` on a material | keeps them as unknown material fields and writes them back unchanged; renders the material from its constant parameters |
| `sources/` members and the manifest's `sources` | keeps them as unknown members and fields and writes them back; cannot tessellate again |
| texture members named by SHA-256 | refuses the file: its loader reports that the member "is not named <hash>-<length>". Files without embedded textures are not affected |
| import metadata keys | keeps them; they are plain node metadata |
| an environment naming a `fshot:textures/...` member | refuses the file for the SHA-256 member name above; an engine that accepts the name but predates embedded environments treats the member name as a path on disk and cannot load the image |
| new light fields (`spread`, `edge_softness`, `ies`, `links`) | drops them on load (unknown fields inside a node are not kept), so the lights render and re-save as plain lights |
| new fields in the environment, a camera, the image style or the render settings (pins, dome, pictures, the sky model, lens fields, grade and effects, passes, `ao_distance`, `denoising`) | the 0.6.0 blocks ignore unknown fields, so it loads the document without them and loses them on the next save; `.ies` and picture members stay as textures |
| a new variant of an existing field (a camera `projection` other than perspective or orthographic, a `tone_map` written as `{"ocio": ...}`) | expected to refuse the file, since 0.6.0 parses these fields into closed enumerations (by serde's rules; not run against a 0.6.0 engine) |


## What a load checks

A project loads completely or not at all. Everything below is checked before the document is built, and each refusal is a readable message naming the member, field or line.

| Area | Checks |
| --- | --- |
| Container | ZIP signature and end record present; not multi-volume, not ZIP64, not encrypted; stored members only; packed size equal to size |
| Layout | central directory and every local header inside the bytes present; local headers agree with the central records; member data inside the archive; no two members overlap; CRC-32 of every member |
| Names | UTF-8 and relative; no `..`, `.` or empty parts; no leading slash, backslash, colon or control characters; no duplicates, compared case-insensitively for ASCII; directory entries ignored |
| Manifest | present; `format` matches; `format_version` parses. A different major version is refused naming both versions. Same major: migrations for the file's minor run (none exist for 1.0). A newer minor loads with a warning |
| Members | every listed material, mesh, texture and preview present; JSON members within their size limits (manifest 16 MiB, scene 512 MiB, material 4 MiB, preview 32 MiB) and valid; the scene must not hold meshes or materials |
| Tree | every parent exists and lists the child; every child names its parent; nodes without a parent are roots and roots have none; no parent cycles; every transform finite with non-zero scale and quaternion; then reachability, duplicates, references and every block's value ranges |
| References | parts name meshes and materials the file holds; embedded texture references resolve |
| Meshes | header size; declared counts checked against the bytes present (in 64-bit arithmetic) before anything is allocated; UTF-8 name; finite values; indices in range; stored bounds equal recomputed bounds |

Unknown members, unknown manifest fields, unknown scene fields and unknown material fields are kept and written back unchanged by the next save, so a project opened in an older FormShot does not lose what a newer one wrote. Unknown fields inside individual nodes are not kept.

## Saving

Saving is deterministic: the same document gives the same bytes, and saving a loaded file again reproduces it. The file is encoded in memory, written to a temporary file beside the target (`.<name>.tmp-<pid>-<n>`, created new), flushed and synced, then renamed over the target, after which the folder is synced where the system allows it. If anything fails the temporary file is removed and the old project is untouched. Because the result is a plain ZIP, the service's check for the ZIP local-header signature accepts it.

## The crash journal

While a document is open, a session can keep enough on disk to rebuild it after a crash. Each session has its own folder under a root the application chooses, named `<milliseconds>-<process id>-<n>`.

| File | Role |
| --- | --- |
| `session.lock` | created with the session and held with an exclusive operating-system file lock for its whole life |
| `session.json` | session id, app version, project path (or null), start time in milliseconds, process id |
| `origin-<g>.fshot` | the document the journal continues from (generation g) |
| `journal.jsonl` | append-only, one compact canonical JSON object per line |
| `snapshot-<0..3>.fshot` | four rotating background snapshots |
| `sources/<hash>.<ext>` | kept CAD sources, each written once, named and checked as project members; recovery puts them back into the document's project |

### Journal lines

Every line has a `t` field naming its type. Each line is written and flushed (not synced) as it happens.

| `t` | Meaning and fields |
| --- | --- |
| `origin` | always first: `format` is `"formshot.journal"`, `version` is 1, `origin` names the origin file, `fingerprint` is 16 hexadecimal digits |
| `cmd` | one command: `name` (its catalogue name), `args` (the resolved arguments, so replay creates the same ids), `merged` |
| `undo`, `redo` | one undo or redo |
| `begin` | a history group opens, with its `label` |
| `end`, `abandon` | the innermost group closes, or is reverted |
| `barrier` | continuous edits stop merging |
| `cut` | a snapshot was taken: `slot`, `at` (how many entries it includes) and its `fingerprint` |

Origins and snapshots are written leniently: embedded texture references without bytes are allowed in them, and the session is handed the project's texture bytes so later origins and snapshots carry them. A fingerprint is the FNV-1a 64 hash of the document's deterministic encoding without texture bytes.

### Keeping replay exact

The session mirrors the depth of the replayed history. It writes a fresh origin from the current document, replaces the journal with a new header (plus `begin` lines for groups still open) and deletes the old origin whenever:

| Trigger |
| --- |
| a line would exceed the large-line limit (8 MiB by default; a very large import is therefore recorded as a snapshot, not a line) |
| an undo or redo would reach an entry older than the origin |
| a merge would continue an entry older than the origin |
| an `end` or `abandon` would close a group that began before the origin |

The consequence is that after a crash, undo steps older than the last such rebase are gone, while the visible state is exact.

### Recovery

At start-up, a session folder whose lock can be taken belongs to a crashed process; one whose lock is held belongs to a live one and is skipped. Crashed sessions with no commands, no cuts and origin generation 0 are deleted without asking. For the others, recovery tries in order:

| Attempt | Requires | Gives |
| --- | --- | --- |
| 1 | the origin's fingerprint matches the journal header | the origin plus every entry: exact state and undo stack |
| 2 | the newest snapshot whose fingerprint matches its `cut` line | that snapshot plus the entries after it |
| 3 | any readable snapshot | the newest one |

Groups left open by the crash are closed so the undo stack is usable. A final line without a newline (a torn write) is dropped; any other bad line is refused with an error naming the line. Discarding a recovery deletes the folder, and a clean exit does the same.
