# USD text, export and import

This page describes how FormShot writes a document as Pixar USD and reads USD files back: the usda text form, the stage an export builds, the AR conventions USDZ uses, and how a stage becomes a raw scene on import. The code is in `native/crates/fsh-io/src/usd/`: `usda.rs` with `usda_write.rs` and `usda_parse.rs` (the text form), `build.rs` with `build_material.rs` (export scene to stage) and `import.rs` with `import_mesh.rs` and `import_material.rs` (stage to raw scene). The binary crate form and USDZ packages are in `docs/USDZ.md`. All of them share the neutral layer model in `stage.rs` (`Stage`, `Prim`, `Property`, `Value`). The rationale and what ran are in `native/HASHOUT_LOG.md` under fsh-io.

## The text form

`usda::write(&Stage)` writes deterministic text: four-space indents, numbers in their shortest form that reads back to the same bits (`nan`, `inf` and `-inf` as USD spells them), strings with C escapes, assets between `@` (or `@@@` when the path holds an `@`), quaternions real part first as USD writes them (the stage keeps i, j, k, real), matrices as four rows. List metadata (`apiSchemas`, `references`, `inherits`, `specializes`, `payload`, `variantSets`) is written as `prepend`. A stage written, parsed and written again gives the same bytes.

`usda::read(&str)` is a recursive descent parser for the whole text grammar FormShot meets: layer metadata, `def`, `over` and `class` prims with type names, prim metadata with list operations (`prepend`, `append`, `add`; `delete` and `reorder` are dropped), dictionaries with typed entries, attributes with type, `uniform` and `custom`, defaults, `.timeSamples`, `.connect`, relationships, arrays, tuples, comments (`#`, `//`, `/* */`) and every string form. It keeps what FormShot reads and skips the rest with one note each, kept under the layer key `formshot:readNotes` (`usda::READ_NOTES`), which the importer turns into warnings and the writer never writes:

| Skipped | Note |
| --- | --- |
| variant set bodies | the names and the selection are kept as metadata |
| `.spline` values and value types the stage has no variant for (`int2`, `matrix3d`, `opaque`) | values of type ... were skipped |
| `reorder nameChildren`, `reorder properties` | silently |

Value types map onto the stage as in the crate form, so both forms hand the importer the same values: scalars by name, `double3` family scalars to `Double3`, `double3[]` family arrays to `Float3Array`, `quat*` to `Float4` (i, j, k, real), `bool[]` and `int64[]` to `IntArray`. Nesting deeper than 160 levels, an unclosed block or a malformed value is `malformed` with the line number; damaged text never panics.

## Writing a stage

`stage_from_export(&ExportScene, &UsdOptions)` returns the stage and the texture files it names; `write_usd` and `write_usdz` (in `mod.rs`) serialize it.

| Part | USD |
| --- | --- |
| layer | `defaultPrim` (the root), `upAxis = "Y"`, `metersPerUnit = 1`, `doc` (the document name), `customLayerData` with `generator` and `copyright` |
| root | one `Xform` named after the document, `kind = "component"` |
| group | `Xform`; its local matrix as `matrix4d xformOp:transform` (USD's row-vector layout is the export scene's column-major array read row by row) and `xformOpOrder`; identity matrices are left out |
| part | `Mesh`: `points`, `faceVertexCounts` (all 3), `faceVertexIndices`, `normals` (vertex), `primvars:st`, `st1`, `st2` ... as `texCoord2f[]` (vertex), `primvars:displayColor` and `displayOpacity` from vertex colours, `extent`, `subdivisionScheme = "none"`, `doubleSided` from the material |
| a node with several roles | an `Xform` holding `<name>_geometry`, `<name>_camera`, `<name>_light` and its children |
| hidden node | `visibility = "invisible"` |
| node identity | prim `customData`: `formshotId` (int64) and `attributes` (the node's metadata, such as CAD attributes, as strings) |
| names | display names become identifiers (other characters to `_`, a leading digit gets `_`), made unique among siblings with `_1`, `_2` |

Materials sit in one `Scope "Materials"` under the root and are bound with `rel material:binding` and the `MaterialBindingAPI` schema. Each `Material` connects `outputs:surface` to a `UsdPreviewSurface`, and outside AR also `outputs:mtlx:surface` to an OpenPBR MaterialX shader (`info:id = "ND_open_pbr_surface_surfaceshader"`), and keeps the FormShot JSON (`ExportMaterial.native`) in `customData.formshotMaterial`.

| Export material | UsdPreviewSurface |
| --- | --- |
| base colour, map | `diffuseColor`; a map is a `UsdUVTexture` whose `scale` carries the factor |
| alpha (mask, blend) | `opacity` (the base map's `a` output when mapped), `opacityThreshold` for a mask |
| metallic, roughness, packed map | `metallic`, `roughness`; the map's `b` and `g` outputs, factors in `scale` |
| occlusion map | `occlusion` from `r`, strength as `scale` k and `bias` 1 - k |
| normal map | `normal` from `rgb` with the standard `scale` (2, 2, 2, 1) and `bias` (-1, -1, -1, 0); the normal strength is not carried |
| emissive, strength, map | `emissiveColor` = emissive x strength |
| clearcoat, roughness, maps | `clearcoat`, `clearcoatRoughness` |
| ior | `ior`; `useSpecularWorkflow = 0` |
| transmission (glass) | tinted transparency: `opacity` = 1 - 0.85 x transmission, `diffuseColor` the base colour mixed toward the attenuation colour |

Maps read their UV set through a `UsdPrimvarReader_float2` (`string inputs:varname`, `st` or `stN`) and, when the map has a transform, a `UsdTransform2d` (the glTF-convention offset, scale and rotation converted to USD's upward v, rotation in degrees); `wrapS` and `wrapT` are `repeat`, `clamp` or `mirror`; `sourceColorSpace` is `sRGB` for colour maps and `raw` for data. Texture files are returned as `textures/<name>` (the image name made a safe file name, unique) for the caller to write beside the layer or into the package.

The OpenPBR shader carries `ExportMaterial.openpbr` as typed inputs (numbers as `float`, colours as `color3f`, vectors as `float3`, switches as `bool`); when the scene gives none, the inputs are derived from the metallic-roughness fields. Its base colour map, when untransformed, is an `ND_image_color3` read through `ND_geompropvalue_vector2` and multiplied by the factor (`ND_multiply_color3`); its other maps are left to the preview surface.

Cameras are `Camera` prims in USD's lens convention, tenths of a scene unit: with metres, `focalLength` = mm / 100 and the apertures likewise (vertical aperture = 2 f tan(yfov / 2), horizontal = vertical x aspect); orthographic cameras give `verticalAperture` = 20 x half height. `clippingRange` is the camera's own or 1 mm to 100 km, and `focusDistance` and `fStop` are written when depth of field is on.

Lights are UsdLux prims shining along -Z, and their intensity follows USD's radiance-like convention:

| FormShot light | USD | intensity |
| --- | --- | --- |
| point (candela) | `SphereLight`, `treatAsPoint = true`, `inputs:radius` 0.01 m | cd / (pi r^2), the luminance a 1 cm sphere needs for the same intensity |
| spot (candela, inner and outer cone) | the same plus `ShapingAPI`: `shaping:cone:angle` = outer in degrees, `softness` = (outer - inner) / outer | as the point light |
| directional (lux) | `DistantLight`, `angle` 0.53 degrees, `normalize = true` | lux (normalized, so the illuminance does not depend on the angle) |
| rect (nits) | `RectLight` `width`, `height` | nits |
| disc (nits) | `DiskLight` `radius` | nits |

Light range has no USD counterpart and is dropped.

## AR mode

`UsdOptions { ar: true }` (what USDZ for AR uses) changes the stage:

- the root gets an `xformOp:translate` that stands the visible product on the ground and centres its footprint on the origin (metres, Y up as always);
- a mesh used by more than one part becomes one prototype (`class "Prototypes"` under the root, an `Xform` holding the `Mesh`), and each use an `instanceable` `Xform` with an internal reference to it, bound to its own material;
- only the preview surface is written (no MaterialX shader, no FormShot JSON) and lights are left out (AR prim rules allow no lights);
- glass is the tinted transparency above;
- a dense mesh without UVs (over 40,000 triangles) whose material is a plain colour carries `displayColor`: constant from the material, or its vertex colours times the material colour, in which case it is left unbound so viewers show them.

## Reading a stage

`raw_from_stage(&Stage, name, &Assets, &Watch)` turns one layer into a raw scene; `read_usd` passes the package's files or the layer's folder as `Assets`.

- **Composition.** Each prim is seen with its same-layer `inherits`, `references` (an empty prim path means the default prim) and `specializes`, strongest first, so instanceable prims and their prototypes, internal references and class inheritance are followed. References to other files, payloads, sublayers and variant selections are not followed and give a warning. Classes, `over`-only prims, inactive, invisible, `guide` and `proxy` prims are left out.
- **Transforms.** `xformOpOrder` is read with every op kind (`translate`, `scale`, `rotateX/Y/Z`, the six `rotateXYZ` orders, `orient`, `transform`, suffixed ops such as pivots, `!invert!` and `!resetXformStack!`); an op with only time samples uses its first sample.
- **Meshes.** Polygons are triangulated by the shared ear clipper (concave faces included), `holeIndices` and `leftHanded` orientation honoured. Normals (`primvars:normals` first, then `normals`), every `texCoord2*[]` or `float2[]` primvar, `displayColor` and `displayOpacity` are read with constant, uniform, vertex, varying and faceVarying interpolation, indexed or not; a vertex is split only where a primvar differs per face or corner. An unauthored interpolation is guessed from the value count. UV sets are numbered stage-wide by name in order of first use, so a material's primvar reader and the meshes agree. A constant `displayColor` on a mesh without a material becomes a material of that colour; other display colours become vertex colours. `GeomSubset`s with a material binding split the mesh into one raw mesh per material.
- **Materials.** Bindings come from `material:binding` (then `:full`, `:preview`) on the prim or its nearest ancestor; collection bindings are reported. A `UsdPreviewSurface` gives base colour, opacity and threshold, metallic, roughness, emission, normal map (strength from the texture's scale), occlusion, clearcoat and ior; a texture's `scale` becomes the factor, its channel output the slot channel, `UsdTransform2d` the slot transform, `wrapS` the wrap (`black` reads as clamp) and `sourceColorSpace` the colour space. An `ND_open_pbr_surface` or `ND_standard_surface` shader adds what the preview surface cannot say (specular colour, transmission with its colour and depth, coat index, sheen or fuzz, thin film, anisotropy, dispersion, thin-walled) and, with no preview surface, gives every common input and a base colour image. The FormShot JSON in `customData.formshotMaterial` restores the material's parameters exactly; its maps come from the preview surface.
- **Textures.** In a package, the asset path is looked up among the package's files (case-insensitively as a fallback); beside a layer, through the folder rule every reader shares (nothing outside the model's folder); UDIM paths are reported.
- **Units and axes.** `metersPerUnit` of 0.001, 0.01, 1, 0.0254 or 0.3048 sets the unit; any other value scales the scene to metres. `upAxis` Y or Z is passed on. Without them the unit is guessed and Y is assumed.
- **Basis curves.** A `BasisCurves` prim becomes a strand part (hair): `points`, `curveVertexCounts`, `widths` (per point, per curve or one value, halved to radii) and `primvars:displayColor` (per point or per curve). Linear curves keep their points; cubic Bezier, B-spline and Catmull-Rom curves are sampled four times per span along their basis; periodic curves are read open. Its material binding is kept.
- **Not read.** Cameras, lights, points, NURBS and Hermite curves, point instancers, volumes and implicit shapes (sphere, cube, cylinder, cone, capsule, plane) give one warning each; skinned meshes are read in their rest pose.

A stage that yields no mesh says so in a warning, naming the case where every root prim is an `over` or a `class` (a layer meant to change another one); a file that is none of the three USD forms is refused as not USD rather than parsed as text. Damaged stages never panic: indices out of range drop their faces with a warning, primvars with too few values are ignored, reference loops and nesting past 256 levels stop.

## Verification

Run outside the repository with a scratch program and Pixar's library (usd-core 26.11 for loading and UsdValidation, usd-core 25.8 for the compliance and ARKit rules):

- A hand-made export scene with groups, a shared mesh, two UV sets, vertex colours, a dense grid, textured, glass and emissive materials, a camera and all five lights, written as usda normally and in AR mode: Pixar's library opens both with the values written; compliance and ARKit rules report 0 errors; UsdValidation's only remaining findings are the OpenPBR shader id, which the pip build lacks because it has no MaterialX plugin; parsing the written text gives an equal stage, and writing that again gives identical bytes; Pixar's own rewrite of the file, parsed and written by FormShot, has no differing value in 247 attributes.
- Files written by Pixar's library (every xformOp kind in centimetres with Z up, a preview surface with a transformed texture and a normal map, an indexed faceVarying `st`, a second UV set, a material subset, a concave 10-gon with faceVarying colours, a left-handed quad with uniform normals and a constant colour, instancing, inherits, a variant set and an external reference): each mesh's world bounds equal Pixar's to 0.001, and parsing and rewriting them loses only the variant body.
- 16,000 truncated, bit-flipped, character-replaced or line-shuffled copies: errors, no panic; 20,000 nested prims, 5,000 nested dictionaries and a 300-prim reference loop: an error or an empty scene.
