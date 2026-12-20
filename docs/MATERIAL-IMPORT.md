# Importing materials: MaterialX and PBR texture sets

FormShot reads materials made elsewhere in two forms: MaterialX documents (`.mtlx`) and PBR texture sets, the folders or ZIP archives of maps that texture sites and painting tools hand out. Both become ordinary FormShot materials, with their parameters on the one surface model ([`MATERIALS.md`](MATERIALS.md)) and their images in texture slots, added in one undo step with the images kept inside the project. The readers are in `native/crates/fsh-io/src/mtlx.rs` with `mtlx/` and `native/crates/fsh-io/src/mapset.rs`; the commands in `native/crates/fsh-commands/src/ext/matimport.rs` and `ext/matimport/`. The rationale and what ran are in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under "Material import".

## Commands

| Command | What it does |
| --- | --- |
| `material.probe_import {path}` | Reads without changing the document. For a `.mtlx` file: `{kind: "materialx", version, colorspace, materials, skipped, warnings}`; for a folder, ZIP archive or map file: `{kind: "maps", container, sets, unmatched, materialx, warnings, drafts}`. Each material (and each draft) is `{name, model, type, params, maps, warnings}`: `params` holds the OpenPBR parameters the source set, by name, as FormShot stores them (colours in ACEScg); each map is `{input, file, path, exists, role, colour_space, channel, projection, scale, offset, rotation, invert, range, multiply, strength, flip_y}`, `input` null for an image kept with the material that drives nothing (occlusion). Each set is `{name, key, size_m, size_from, maps: [{role, file, path, directx, decoded}], skipped}` |
| `material.import_mtlx {path, materials?}` | Adds the document's materials (or only those named in `materials`) |
| `material.import_maps {path, name?, projection?}` | Adds one material per set; `projection` is `triplanar` (the default) or `uv`; `name` names the material, or comes before each set's name when there are several |

Both imports answer the change (as every document command does) plus `keys` (the new material keys in order), `materials: [{key, name, model, type, slots, warnings}]`, `warnings` and `textures: {embedded, referenced, missing, skipped, members, bytes}`. The new materials are not put on any part; `material.assign` or the library panel's In project shelf does that. An import is one undo step labelled "Import materials from <file>" or "Import maps from <file>".

Nothing in a bad file stops the rest: a material whose model FormShot does not read is listed in `skipped`, a connection it does not follow falls back to the input's value with a warning naming the node, an image that is missing keeps its path and its slot shows the input's value (the material is listed with a warning, and the image is used as soon as the file is there), an image in a format the engine does not decode (TIFF, TGA, WebP and others) is left out with its slot. Only a path that does not exist, a file that is not MaterialX, a folder without any map, or a document without any material it can read is an error.

## MaterialX

The reader is FormShot's own, on the XML parser fsh-io already uses. It follows `surfacematerial` to its `surfaceshader` node and reads the shader's inputs: values with their colour spaces, and connections. A document with no `surfacematerial` has each top-level shader node read as a material of its own name. `xi:include` documents are read too (up to 8 deep, each once), with image paths starting at the included document's folder; looks and material assignments are not read.

**Models.** Four surface models are read; others (disney_principled, simple_hair, anything defined by a document's own nodedef) are skipped with a warning.

| Model | How it becomes a FormShot material |
| --- | --- |
| `open_pbr_surface` | Parameter for parameter, the names being the same. `geometry_normal` becomes the normal slot. Inputs FormShot has no field for (`coat_roughness_anisotropy`, `geometry_coat_normal`, tangents) are left out with a warning when they are set. `subsurface_radius` is read in metres; an unset one keeps FormShot's 1 cm rather than OpenPBR's 1 unit |
| `standard_surface` | By the published Standard Surface to OpenPBR correspondence (the translation graph that ships with MaterialX 1.39): base weight and colour, the base colour multiplied by `mix(1, coat_color, coat)`; specular weight 1 for any metalness above 0, else `specular`; a black specular colour becomes white; `subsurface_scale` to `subsurface_radius` and `subsurface_radius` to `subsurface_radius_scale`; `sheen` to fuzz with `fuzz_roughness = sheen_roughness^0.4`; coat weight 0 when coat and metalness are both above 0 (the coat colour then lives in the base colour), `coat_affect_roughness` to `coat_darkening`; thin film thickness from nanometres to micrometres with weight 1 when it is above 0; `opacity`'s red channel to `geometry_opacity`. `emission` is a weight in Standard Surface, so it becomes 100 nits per unit, the luminance FormShot's model importers give an emissive colour of 1 |
| `UsdPreviewSurface` | Like the glTF importer: through the same `surface_params` (diffuseColor, metallic, roughness, opacity, ior, emissiveColor at 100 nits per unit, clearcoat with a coat index of 1.5, clearcoatRoughness). The specular workflow sets metalness 0 and `specular_color = specularColor / F0(ior)`, clamped to 1. `opacityThreshold` is not applied (coverage stays soft) |
| `gltf_pbr` | Like the glTF importer: base colour, metallic, roughness, alpha (only when `alpha_mode` is not opaque; a mask's cutoff is not applied), emissive times `emissive_strength` at 100 nits per unit, transmission (thin walled without `thickness`), ior, specular and specular colour, clearcoat, sheen as fuzz, attenuation as transmission colour and depth, iridescence as thin film, dispersion as an Abbe number of 20 / dispersion, anisotropy strength |

Defaults are the model's own (Standard Surface's base weight 0.8 and specular roughness 0.2, gltf_pbr's metallic and roughness of 1, UsdPreviewSurface's diffuse colour 0.18); parameters none of the models set keep FormShot's defaults. Values outside FormShot's ranges are clamped. The material type is glass for transmission above 0.5, metal for metalness above 0.5, and generic otherwise, the rule the model importers use.

**Colours.** Colour values are converted from their colour space, the nearest `colorspace` attribute on the input or its elements, `lin_rec709` when none says: `lin_rec709` and `srgb_texture` (decoded) as linear sRGB primaries, `acescg` and `lin_ap1` as ACEScg, `g22_rec709` and `g18_rec709` by their gamma. Any other is read as linear Rec.709 with a warning.

**Images.** An input may be connected, directly or through a `nodegraph` output, to an `image`, `tiledimage`, `gltf_image`, `gltf_colorimage` or `gltf_normalmap` node, passing at most through one of each of these: a `normalmap` node (its `scale` is the slot's strength; other spaces than tangent are read as tangent with a warning), a `multiply` by a constant (the constant becomes the input's value and the slot multiplies by it), a channel extract (`extract`, `separate2`, `separate3`, `separate4`, and `gltf_colorimage`'s `outa`), and `dot`, `convert` or `constant` nodes, which pass their input on. Anything else (a `mix`, `clamp`, `hextiledimage`, a procedural) falls back to the input's value with a warning naming the node.

| Image setting | Slot |
| --- | --- |
| `file` | the image, after the nearest `fileprefix`, relative to the document's folder. `<UDIM>` and `<UVTILE>` take tile 1001 with a warning. Images outside the document's folder are read (the document names them) and counted in one warning |
| `colorspace` (colour images) | `srgb_texture` srgb, `lin_rec709` linear, `acescg` and `lin_ap1` acescg, `raw` data; float and vector images are data |
| `texcoord` | a `texcoord` node's `index` is the uv set (0 to 3); a `place2d` node is the transform |
| `uvtiling`, `uvoffset`, `realworldimagesize`, `realworldtilesize` (`tiledimage`) | `scale = uvtiling * tile / image`, `offset = -uvoffset * tile / image` |
| `place2d` `pivot`, `scale`, `rotate`, `offset` | `scale' = 1 / scale`, `rotation = -rotate` in radians (MaterialX turns clockwise, FormShot counter-clockwise), `offset' = pivot - offset - R(pivot / scale)`; the second operation order is exact without rotation or with even scale |
| `pivot`, `scale`, `rotate`, `offset` (glTF image nodes) | the glTF texture transform as MaterialX's own graph for these nodes writes it: a `place2d` with `1 / scale`, `-rotate`, `-offset` around pivot (0, 1) |
| `uaddressmode` | periodic repeat, clamp and constant clamp, mirror mirror; a different v mode is reported |
| `filtertype` | closest nearest, else trilinear |

A number input reads an image's red channel unless a channel was extracted (as MaterialX reads a float image of an RGB file). The inputs a slot can drive are base colour, roughness, metalness, specular weight, coat weight and roughness, emission colour, opacity, normal, bump and displacement; an image on any other input keeps the input's value with a warning, unless the lobe it belongs to is off (a subsurface colour when subsurface weight is 0, for example). A Standard Surface coat colour image with coat 1 drives the base colour, as the correspondence puts it there; with coat below 1 it is applied in full with a warning. An emission image whose material emits nothing gets 100 nits for UsdPreviewSurface and gltf_pbr (times `emissive_strength`); an OpenPBR emission colour image with `emission_luminance` 0 stays dark, as the file says. A `displacement` shader's image becomes the displacement slot with the shader's `scale` as metres per unit (stored, not yet applied when rendering).

## PBR texture sets

`material.import_maps` takes a folder, a ZIP archive, or one map (then its folder is read and only that map's set is used). Folders are read one level deep; in archives every folder counts, each its own place, and `__MACOSX` and hidden entries are ignored. PNG, JPEG, EXR, HDR, TIFF, TGA, BMP, WebP and PSD files are considered; the engine decodes the first four.

**Roles.** A file name is split into words at `_`, `-`, `.`, spaces and lower-to-upper case changes (`NormalGL` is `normal gl`, `AmbientOcclusion` is `ambient occlusion`). Resolution, format and variant words at the end are skipped (`1k`, `2K`, `4096px`, `jpg`, `png`, `16bit`, `lq`, `hq`, `var2`, plain numbers), then the last one to three words, joined, must be a role word:

| Role | Words | Slot |
| --- | --- | --- |
| base colour | basecolor, basecolour, base_color, albedo, diffuse, diff, col, color, colour | base_color, srgb (linear for EXR and HDR) |
| roughness | roughness, rough | specular_roughness, red channel |
| glossiness | gloss, glossiness, smoothness | specular_roughness inverted, used only without a roughness map |
| metalness | metallic, metalness, metal | base_metalness, red channel |
| normal | normal, nrm, nor, norm, followed by gl, opengl, dx or directx or not | normal; DirectX maps (dx, directx) flip green; OpenGL is preferred when a set has both |
| height | height, disp, displacement, bump | displacement, and bump when the set has no normal map |
| occlusion | ao, ambientocclusion, ambient occlusion, occlusion | kept with the material, drives nothing (as glTF occlusion) |
| opacity | opacity, alpha, mask | geometry_opacity, red channel |
| emission | emissive, emission | emission_color at 100 nits |
| specular | specular, spec | specular_weight with range 0 to 2 (0.5, the usual 4 percent, gives weight 1) |
| sheen | sheen | fuzz_color with fuzz_weight 1, srgb (linear for EXR and HDR) |
| coat | coat, clearcoat | coat_weight, red channel |
| packed | arm, orm | occlusion, roughness and metalness in red, green and blue: roughness from green and metalness from blue when the set has no separate map |

The words before the role word are the set's prefix; maps with the same prefix in the same place are one set and one material, named by the prefix without resolution and format words (`Bricks076C_1K-JPG_Color.jpg` is set `Bricks076C`). When a set has two maps for one role, a decodable format wins, then OpenGL over DirectX, then the first name; the others are listed in `skipped`. Images without a role word (previews, swatches) are listed in `unmatched`, and MaterialX documents beside the maps in `materialx` (import those with `material.import_mtlx`).

**Real-world size.** A set's repeat is 1 m square unless it declares a size: a JSON file in its place with `dimensions` in millimetres (as Poly Haven's asset information gives it, `[500, 500]` for 0.5 m) or `real_world_size`, `realWorldSize`, `physical_size`, `physicalSize` or `size_m` in metres (a number, `[w, h]` or a text such as `"2 m"` or `"50cm"`), the JSON whose name starts like the set's prefix or the only JSON there; else a word of the prefix, the folder or the archive name such as `2x2m`, `200cm` or `500mm`. Sizes from 1 mm to 1 km are accepted.

**Projection.** Triplanar (the default) is the box projection in the part's object space with blend 0.5 and scale `1 / size` per metre, so one repeat covers the set's real-world size whatever the part's uvs. `uv` uses uv set 0, one repeat per uv unit. Height maps become displacement (and bump without a normal map) at 1 cm per unit of map value per metre of repeat. A normal map under the triplanar projection is read in the part's tangent frame (its uvs, or a frame around the normal without them), which is right for planar faces mapped along their uvs and approximate elsewhere.

## Images in the project

Images go through the import's embedding: every image the engine decodes (PNG, JPEG, Radiance HDR, OpenEXR) of at most 256 MiB is kept in the project as `fshot:textures/<sha256-32>.<ext>`, once per content, including maps read from inside a ZIP archive, so a saved project carries them and opens anywhere. Larger files are referenced by path, missing files keep their path. One image used as colour and as data (the same file on base colour and on a number input) becomes two document textures with their colour spaces, as the model importers do.

## Not done

Procedural MaterialX graphs (noise, mix, ramps) are not translated into FormShot graphs; coat normals, tangents and per-pixel images on inputs no slot drives (subsurface, transmission and specular colour, IOR, fuzz) keep their values; the hard cutoff of masked opacity; UDIM sets beyond tile 1001; MaterialX documents inside ZIP archives; sbsar, AxF and other material formats. The window's dialogs for these commands come with the exchange window.
