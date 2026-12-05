# Exchange

Getting a product out of FormShot as a model, a spin viewer or a web page, and getting more kinds of model and material in. The full descriptions are `docs/EXPORT.md`, `docs/BAKE.md`, `docs/USD.md`, `docs/USDZ.md`, `docs/SPIN-VIEWER.md`, `docs/WEB-CONFIGURATOR.md`, `docs/RHINO.md`, `docs/IFC.md` and `docs/MATERIAL-IMPORT.md` in the repository. Pictures and the render queue are on [Rendering and Output](Rendering-and-Output).

## Exporting a model

`export.model {path}` writes the open document as a model file, in the format the file name says (or `format`). Nothing in the document changes and there is no undo step. It runs from the command palette, from the command line and from agents (who ask first, as with any command that writes files); `export.formats` lists the formats with what each carries.

| Format | Carries |
| --- | --- |
| GLB | the hierarchy, shared meshes, materials with their glTF extensions and texture transforms, textures, cameras, lights in physical units, material variants and metadata |
| OBJ | meshes in world space with uvs and normals, a `.mtl` file and the pictures beside it |
| STL | triangles in world space, binary or text |
| PLY | triangles in world space with normals, uvs and colours, binary or text |
| usda, usdc | the hierarchy, meshes, preview surface and OpenPBR materials, cameras and lights, with the textures in a folder beside the file (variants are left out with a warning) |
| USDZ | a package for AR viewers: preview surface materials and their textures inside the file |

- **Options.** Only the selected parts (with their ancestors), keep hidden parts (marked hidden), carry material variants, and bake materials.
- **Baking.** A format that carries a material as plain maps cannot show a node graph, image labels, a box or spherical projection or a slot's channel and range settings. With bake on, FormShot shades such a material with the same program the path tracers run and writes the result as pictures (at the size you choose, 1024 by default), adding a second uv layout when a part's own cannot hold it. Without it the material is written with its constants and the maps that fit, with a warning.
- **Warnings.** The reply lists everything left out or approximated, one sentence each: cutaways, light profiles, subsurface and other values a format has no field for.
- **Reopening.** A GLB written with the FormShot material option carries each material's and light's exact values (area lights included); FormShot restores them on import, and the pictures of seven test scenes came back within 0.002 of the originals. Importing the same file without that option (**native** off) reads its plain glTF values instead.
- **Safe files.** Each file is written to a part file and renamed, so a failed export leaves nothing half-written.

## The spin viewer

`export.spin {folder}` renders the product from cameras placed around it and writes a folder that opens in any browser: drag to turn the product, with a little inertia. By default 36 views, one every 10 degrees; more rows give views from different heights (at most 1296 frames), and the background can be the document's, transparent (PNG) or a colour.

The frames are ordinary jobs in the render queue, one after another, while the viewport keeps working; the folder appears only when it is complete, and cancelling leaves nothing behind. The page shows one sprite sheet, so it needs no server. `export.spin_status` follows it and `export.spin_cancel` stops it.

## The web configurator

`export.web {folder}` turns the document's configurator (its options, choices and rules) into a folder a customer opens from disk or from any static host, with no server and no network:

- **3D.** FormShot's own small viewer, with the product, its light and ground shadows, orbit, pan and zoom by mouse, touch or keys, and a row of choices for every option. A choice that would break a rule takes the configuration that keeps the most other choices, and the page says which options moved.
- **Images.** A path-traced picture for each valid configuration, switched without a blank frame.
- **Both.** The viewer with a 3D and Picture switch.

The first 32 configurations are exported (up to 256 with `limit`), and the reply says what was left out. The viewer draws the common glTF material extensions; what it approximates (transmission without refraction, no dome or backplate) is listed in `docs/WEB-CONFIGURATOR.md`.

## What comes in

FormShot reads these models with readers of its own (see [Import](Import) for options, units and re-import):

- **USD** (`.usda`, `.usdc`, `.usdz`): one layer's hierarchy, transforms, meshes with their uv sets and colours, preview surface and MaterialX-based materials with their textures, instancing and units. References to other files and variant bodies are not followed.
- **Rhino 3DM** (`.3dm`, versions 5 to 8): mesh objects, the render meshes saved with polysurfaces and extrusions, block instances, layers as groups, and materials. Surfaces saved without render meshes and SubD objects are skipped with a warning that says how to save the file; texture maps are not read.
- **IFC** (`.ifc`, IFC2X3 to IFC4X3): the building's structure as groups, extruded, swept, faceted and advanced B-rep geometry, repeated elements as shared meshes, class and style colours, and the element's class, name and properties as metadata.

## Material import

Materials made elsewhere become ordinary FormShot materials, added in one undo step with their images kept inside the project:

- **MaterialX** (`.mtlx`): `open_pbr_surface`, `standard_surface`, `UsdPreviewSurface` and `gltf_pbr` materials, with image inputs as texture slots. Procedural graphs fall back to the input's value, with a warning.
- **Texture sets**: a folder or ZIP archive of maps whose file names say what each is (base colour, roughness, normal, height and so on). Each set becomes one material, placed by a triplanar projection at its real-world size, or by uv set 0.

`material.probe_import {path}` shows what a file or folder holds first. The new materials are not put on any part; assign them from the Material page or the library panel's In project shelf.

## Limits

- Several formats cannot carry everything: glTF has no subsurface or coat tint, STL and PLY carry no materials, and USDZ carries the preview surface only.
- The USD, 3DM and IFC readers have been checked against other programs on sample files, not on every file a real office makes. The pages in the repository list what each does not read.
- The web viewer approximates what a browser cannot do in real time; the pictures mode is exact.
