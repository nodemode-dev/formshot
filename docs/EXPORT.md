# Model export and GLB

This page describes how a FormShot document leaves as a model file: the export commands, the export scene every model writer reads, how materials, lights, cameras and variants map onto it, the GLB writer, and how a GLB reopens in FormShot with the same look. The code is in `native/crates/fsh-commands/src/exchange/` (`build.rs` and `maps.rs` build the export scene; `bake.rs` bakes), `native/crates/fsh-commands/src/ext/exchange.rs` (the commands), `native/crates/fsh-io/src/export/` (the export scene and the GLB, OBJ, STL and PLY writers), `native/crates/fsh-io/src/usd/` (USD) and, for the way back, `native/crates/fsh-io/src/gltf.rs` and `convert.rs`. OBJ, STL, PLY and USD have their own pages; this one covers the command, the scene mapping and GLB. The rationale and what ran are in `native/HASHOUT_LOG.md` § fsh-commands (exchange).

## Commands

`export.formats` (read only) lists the formats with their extensions, what each carries, the side files written beside it and the options it reads.

`export.model {path, ...}` writes the document:

| Option | Values | Default |
| --- | --- | --- |
| `path` | the target file | required |
| `format` | glb, obj, stl, ply, usda, usdc, usd, usdz | the path's extension |
| `selection_only` | only the selected nodes, their descendants and their ancestors | false |
| `hidden` | keep hidden nodes, marked hidden (GLB: `KHR_node_visibility`) | false: left out |
| `variants` | carry material variants (glb; the USD writer has no variant sets, so usda, usdc and usd write the current materials and say so in a warning) | true |
| `bake` | bake the materials a format cannot carry as mapped into pictures | false |
| `bake_size` | square size of baked pictures, 16 to 8192; the baker writes at most 4096 texels square and warns when asked for more | 1024 |
| `native` | glb: each material's and light's FormShot JSON in its extras | false |
| `ascii` | stl and ply: text instead of binary | false |

The reply gives `path`, `format`, `bytes`, `side_files` (the MTL and pictures of an OBJ, the textures a USD layer names), counts of `nodes`, `meshes`, `materials`, `images`, `cameras`, `lights` and `variants`, and `warnings`: everything left out or approximated, one sentence each. Every file is written through a part file and renamed, so a failed export leaves no half file; a writer that names a side file outside the export's folder is refused. `export.model` changes nothing in the document (no undo step, change level none) but writes files, so it is not marked read only and agents ask before running it.

`file.export_model {path}` keeps its old arguments and runs `export.model` with format glb and the defaults above; `formshot-engine convert <model> <out>.glb` goes the same way.

## The export scene

`fsh_io::export::ExportScene` is the contract between the document and every model writer: writers never read the document. Conventions:

- lengths in metres, Y up, colours linear sRGB (Rec.709 primaries), matrices column major;
- nodes in parent-before-child order with both the local and the world matrix;
- one `ExportMesh` per document mesh, shared by every part that shows it; uvs as FormShot stores them (v grows upwards, the image's first row at v = 1); a writer for a v-down format flips them;
- an `ExportMap`'s `offset`, `scale` and `rotation` are `KHR_texture_transform` values, read on v-down uvs as glTF reads them;
- `warnings` lists what the builder could not carry; writers add their own format's losses in the command.

`build_scene` fills it:

| Document | Export scene |
| --- | --- |
| groups, parts, lights | nodes in document order, with name, id (`source_id`), metadata and visibility (a hidden ancestor hides its subtree) |
| cutaways | left out, with a warning |
| hidden nodes | left out with a warning, or kept and marked hidden with `hidden` |
| meshes | positions, normals, every uv set, tangents, vertex colours, triangle indices |
| a character playing a clip | its meshes as they stand at the playhead, clothes already moved clear of the body and the skin under them left out; one pose, no skeleton and no clip |
| a part's material | the material's index; parts without one get a "Default" material holding FormShot's default surface |
| saved cameras | one root camera node each at the camera's look-at transform; `active_camera` is the document's active camera |
| variant sets | one flat list of variants (named "set: variant" when there is more than one set); each part lists its material per variant |
| document name, author | scene name and `copyright`; `generator` is "FormShot <version>" |
| textures | pictures (`images`): PNG and JPEG as they are, HDR and EXR as 16-bit PNG |

### Lights

Lights keep their physical strength in the unit each kind is measured in, converted exactly as the renderer's snapshot converts them:

| FormShot light | Export kind | Intensity |
| --- | --- | --- |
| point | point | candela (lumen / 4 pi; nits times the sphere's disc area) |
| spot | spot, inner and outer half angles (outer = half the cone, inner = outer times (1 - blend)) | candela (lumen / the cone's solid angle) |
| sun | directional | lux (nits times the sun's solid angle) |
| area rectangle, area disc | rect or disc in the node's XY plane | nits over the world emitting area (both faces for two-sided lights) |

The colour is the light's colour normalised to luminance 1 (temperatures become their black-body colour). IES profiles, light links, spread and edge softness are left out with a warning; point and spot radii and the sun's angular size are not part of the export scene.

### Materials

Each material keeps every OpenPBR parameter in `openpbr` (for writers that carry a full OpenPBR shader) and is mapped onto metallic-roughness fields and the glTF extension fields:

| OpenPBR | Export material (glTF) |
| --- | --- |
| `base_color` times `base_weight` | `base_colour` RGB (`baseColorFactor`) |
| `geometry_opacity` | `base_colour` alpha; below 1, or with an opacity map, the alpha mode is blend |
| `base_metalness` | `metallic` |
| `specular_roughness` | `roughness` |
| `specular_ior` | `ior` (`KHR_materials_ior`) |
| `specular_weight`, `specular_color` | `specular`, `specular_colour` (`KHR_materials_specular`) |
| `emission_color`, `emission_luminance` | `emissive` (peak channel 1) and `emissive_strength` = luminance / 100 nits times the peak (`KHR_materials_emissive_strength`; the glTF reader gives an emissive colour of 1 at strength 1 100 nits) |
| `transmission_weight` | `transmission` (`KHR_materials_transmission`) |
| `transmission_color`, `transmission_depth` | `attenuation_colour`, `attenuation_distance` (`KHR_materials_volume`) when the depth is above 0; with depth 0 and full transmission the tint becomes the base colour, as glTF tints transmission by it |
| `geometry_thin_walled` false with transmission | `thickness` = the thinnest world extent of the parts wearing it (`thicknessFactor`); thin walled gives 0 |
| `transmission_dispersion_scale`, `transmission_dispersion_abbe_number` | `dispersion` = 20 times the scale / the Abbe number (`KHR_materials_dispersion`) |
| `coat_weight`, `coat_roughness` | `clearcoat`, `clearcoat_roughness` (`KHR_materials_clearcoat`) |
| `fuzz_color` times `fuzz_weight`, `fuzz_roughness` | `sheen_colour`, `sheen_roughness` (`KHR_materials_sheen`) |
| `thin_film_weight`, `thin_film_ior`, `thin_film_thickness` (micrometres) | `iridescence`, `iridescence_ior`, `iridescence_thickness` (nanometres) (`KHR_materials_iridescence`) |
| `specular_roughness_anisotropy` | `anisotropy` (`KHR_materials_anisotropy`), rotation 0 |
| `geometry_thin_walled` or no transmission | `double_sided` |

Not held by glTF and reported per material by the GLB export: subsurface, coat tint and coat index of refraction (glTF's coat is 1.5), diffuse roughness, volume scattering; the FormShot JSON (`native`) keeps them. Fibres, rounded edges and nesting priority are not material looks a model format carries.

### Maps

A texture slot becomes an `ExportMap` with its uv set, wrap, nearest filtering and its transform (the inverse of `fsh_io::gltf_texture_transform`). A slot whose `multiply` is off replaces the constant in FormShot, so its factor is written as 1; with `multiply` on the factor is the constant, as glTF multiplies.

| Input | Map | Channel | Encoding |
| --- | --- | --- | --- |
| base colour (with opacity in alpha) | `base_colour_map` | RGB (A) | sRGB |
| specular roughness, metalness | `metallic_roughness_map` | G, B | linear |
| normal | `normal_map` (strength in `normal_scale`) | RGB, +Y up | linear |
| emission colour | `emissive_map` | RGB | sRGB |
| specular weight | `specular_map` | A | linear |
| coat weight, coat roughness | `clearcoat_map`, `clearcoat_roughness_map` | R, G | linear |

A picture is passed through untouched when it is PNG or JPEG and the slot reads it exactly as glTF does (a colour slot in sRGB reading RGB, a number slot reading the channel glTF reads with no range or invert, a normal map in data space without the green flip, and every channel the map holds either filled or multiplied by 0). Otherwise the slot is evaluated the way the material program reads it (colour space, channel, invert, range, green flip) and packed into a new 8-bit PNG named after the material and the map; pictures of different sizes are resampled to the largest. Slots that cannot share one picture (different uv sets, transforms or wrapping on roughness and metalness, or on base colour and opacity) mark the material for baking.

Anything a writer cannot carry as a map sets `bake` with its `BakeReason`: `Graph` (a node graph drives inputs), `Labels` (projected images), `Projection` (a slot projected by box, planar, cylindrical or spherical mapping), `MapSettings` (a bump map, or slots that cannot share a picture). Without `bake` the material is written with its constants and the maps that could be carried, with a warning; with `bake` the bake step replaces its maps with baked pictures. Displacement maps are left out with a warning.

## GLB

`fsh_io::export::write_glb_scene` writes glTF 2.0 binary: a JSON chunk and one binary chunk, each padded to four bytes (spaces and zeros), one buffer view per accessor or picture, each starting on a four-byte boundary.

- Meshes: one glTF mesh per (mesh, material, variant mapping), so parts that share geometry share its accessors; POSITION with `min` and `max`, unit NORMAL, TANGENT (unit xyz, w of plus or minus 1) when the mesh has normals, every TEXCOORD_n (v flipped), COLOR_0 as float RGBA, indices as unsigned short when every index is below 65535 and unsigned int otherwise.
- Materials: the metallic-roughness core and the extensions above, each written only when it changes something; maps through deduplicated samplers and textures, with `texCoord` and `KHR_texture_transform` when needed.
- `KHR_materials_variants`: the variant names at the root and per primitive mappings grouped by material.
- `KHR_lights_punctual`: point, spot and directional lights with colour (peak channel 1, the luminance scale kept in the intensity) and intensity in candela or lux; area lights become spots with a cone just under 90 degrees and the on-axis candela of the area (nits times world area), with a warning.
- Cameras: perspective (`yfov`, `aspectRatio`, `znear`) or orthographic (`xmag`, `ymag`, `znear`, `zfar`), with the focal length, sensor height, focus distance and f-number in `extras.formshot`.
- Nodes: name, `matrix` (left out when it is the identity), children, mesh, camera, light; hidden nodes carry `KHR_node_visibility` `{visible: false}`; `extras.formshot` holds the node's id and metadata.
- `extras.formshot` of a material, with `native`: `{"format": "formshot.material", "version": 1, "material": <the material's FormShot JSON>, "textures": {"<texture key>": {"image": <image index>, "ref": <texture reference>}}}`; every picture of the scene is then written in the export scene's order, so the image index names the glTF image.
- `extras.formshot` of a light, with `native`: `{"format": "formshot.light", "version": 1, "light": <the light's FormShot JSON>}`, holding its shape and size (an area light's width and height, a point or spot light's radius, the sun's angular diameter), unit, power, colour, visibility flags, spread and edge softness. Its IES profile and links are left out, as they are of the glTF light.
- `asset.generator` "FormShot <version>", `asset.copyright` from the document's author when set; `extensionsUsed` lists only the extensions written; no extension is required.

Numbers are written in their shortest decimal form for `f32`, maps and objects in a fixed order, so the same document gives the same bytes.

## Reopening in FormShot

The glTF reader reads every extension the writer writes: the material extensions and texture transforms, `KHR_lights_punctual` (lights become point and spot lights in candela and suns in lux on their nodes), `KHR_node_visibility`, node metadata from `extras.formshot`, `KHR_materials_variants` (the materials every variant names are imported, and each part records its material per variant as JSON under the metadata key `material.variants`), and full transmission without a volume tinted by the base colour.

When a material carries `extras.formshot` with format `formshot.material`, the import restores that material exactly: the JSON is read as a FormShot material, its texture keys are remapped to the textures imported from the named pictures, and the texture references (role, uv set, colour space) come back as written. A JSON that does not read or validate falls back to the glTF values. A light that carries `extras.formshot` with format `formshot.light` is restored the same way, so area lights come back as area lights and every light keeps its size (`RawLight::native`). To import a GLB from FormShot with its glTF values instead, the import drops the JSON first (`RawScene::drop_native`, materials and lights alike); the `file.import` option that asks for it is `native: false` (default true).

Cameras in the file are not applied to the document's saved cameras, and variants come back as materials and part metadata rather than a variant set.

## Round trip

The exit check of 0.12.0: seven documents were exported as GLB with and without the FormShot JSON, each file was checked with the Khronos glTF validator (npm `gltf-validator` 2.0.0-dev.3.10), reopened by opening the original document, removing its nodes and importing the GLB (`stand_on_floor` and `center` off, `frame` off, so camera, environment and render settings stay the original's), and original and reopened were rendered on the CPU at 256 x 256 with 32 samples. The number is the mean absolute difference of the 8-bit pictures on a 0 to 1 scale.

| Scene | Validator (both files) | With FormShot JSON | Without | Why the plain file differs |
| --- | --- | --- | --- | --- |
| plastic: red plastic ball on a floor | 0 errors, 0 warnings | 0.0 | 0.002476 | the red is authored in ACEScg outside the sRGB gamut glTF colours live in; it comes back clipped to the nearest sRGB colour |
| metal: copper ball and block | 0 errors, 0 warnings | 0.0 | 0.004032 | the copper base and edge tint are outside the sRGB gamut on the red channel |
| glass: tinted glass with volume and dispersion | 0 errors, 0 warnings | 0.0 | 0.0 | every value has an exact glTF form (transmission, volume, ior, dispersion) |
| paint: coated pearl paint with thin film, velvet with sheen | 0 errors, 0 warnings | 0.0 | 0.002676 | the paint's blue and the sheen colour are outside the sRGB gamut |
| textured: Khronos BoomBox (CC0) imported into FormShot | 0 errors, 0 warnings | 0.0 | 0.0 | base colour, packed roughness and metalness, normal and emission maps pass through untouched |
| variants and lights: two parts, three materials, two variants, a point and a spot light | 0 errors, 0 warnings | 0.0 | 0.002920 | the saturated red and blue are outside the sRGB gamut; lights, variants and steel come back exactly |
| maps: linear base colour map, remapped roughness, DirectX normal map, a UV transform, and a box-projected cube | 0 errors, 0 warnings | 0.000091 | 0.040744 | the box projection needs baking (the cube comes back with its constant colour: 0.0761 on that half of the picture); the sphere's repacked maps differ by 0.0025 (8-bit repacking) |

With the FormShot JSON every scene stays within 0.002; the only nonzero case (0.000091, all of it on the normal-mapped sphere) comes from tangents: the reopened mesh carries MikkTSpace tangents from the file while the original was shaded with the tangents the renderer derives for a mesh that has none. Exporting the same document twice gave the same bytes.

An independent check on seven other documents (the spheres, product-white, turntable and sample templates, the BoomBox and DamagedHelmet imported into product-white, and a document with a label, a node graph, variants, a hidden node and point, spot and sun lights with sizes) first found that the FormShot JSON covered materials only: every template's area light came back as the wide spot light glTF holds (0.0030 to 0.0062 mean difference, hard shadows), and light sizes came back 0. With the lights' FormShot JSON (above) all seven reopen at 0.0 mean difference, apart from DamagedHelmet at 0.000003 (its tangents), rendered at 320 x 180 with 32 samples, seed 7; the plain glTF reading lands at 0.0033 to 0.0065 on them, and at 0.054 on the label and graph document without `bake` (0.0069 with it). The validator reported 0 errors and 0 warnings on all fifteen files.
