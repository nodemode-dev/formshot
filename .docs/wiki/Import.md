# Import

FormShot reads glTF and GLB, OBJ with MTL, STL, PLY, 3MF, FBX, USD (usda, usdc and usdz), Rhino 3DM and IFC itself, and STEP and IGES through FormCAD's kernel worker (see [CAD and Hand-offs](CAD-and-Hand-offs)). FBX is read by the desktop engine only. The full description is `docs/IMPORT.md` in the repository.

## Bringing a model in

- **File > Import Model** (Mod+I), a drop on the viewport, or a drop on Home (which starts a new project named after the file). In a browser the file and the files beside it (glTF buffers and images, OBJ's MTL and maps) are uploaded to the service; on the desktop FormShot reads the file where it is.
- The import sheet shows what the file holds before anything changes: format, size, triangles, parts and materials, and the unit the file declares or the one FormShot guesses from its size. A guessed unit is marked; check it.
- Options: units (automatic, mm, cm, m, in, ft), up axis (automatic, Y or Z), stand on the floor, centre, frame the camera, merge everything into one group, the CAD quality for STEP and IGES, and, through the `native` option of `file.import`, whether a GLB that FormShot exported keeps the exact materials it carries (the default) or reads as a plain glTF. The sheet remembers your choices. With several files, Import All applies them to the rest.
- The import runs in the background with its progress in the sheet; Cancel leaves the document exactly as it was. A finished import is one undo step.

## What comes in

- Parts, groups and their names; repeated parts share one mesh, also when they are rotated or mirrored copies.
- Materials with their texture maps as texture slots (base colour, roughness, metalness, normal, emission, opacity, bump and more), including glTF's material extensions and texture transforms. PNG, JPEG, HDR and EXR images are stored inside the project, so it can be moved and still find them; other image formats are skipped with a note.
- A glTF or GLB with a skeleton or face shapes arrives posed, as the file stands. `file.import` takes `clip` (a clip's name or number) and `clip_time` (seconds) for a moment of one of its clips. It is a still model: import again for another moment.
- Every imported part remembers its file and where it sat in it.
- From USD files, the hierarchy, transforms, meshes with their uv sets, preview surface and MaterialX materials with their textures (also from inside a USDZ package) and instanced parts. From Rhino 3DM files, meshes, the render meshes of polysurfaces and extrusions, block instances, layers as groups and materials. From IFC files, the building's structure as groups, the elements' geometry, class and style colours and their properties as metadata. [Exchange](Exchange) says what each reader leaves out.

## Materials from MaterialX and texture sets

A `.mtlx` document, a folder or ZIP archive of PBR maps, or one map file is not a model: `material.probe_import {path}` shows what it holds, and `material.import_mtlx` or `material.import_maps` adds the materials as one undo step, with their images stored in the project. The new materials are not put on any part. See [Exchange](Exchange) for what is read, and `docs/MATERIAL-IMPORT.md` in the repository for the rules.

## Reimport

**File > Reimport** reads the files of the selected parts again (all imported parts when nothing is selected). Parts are matched by their place in the file, then by name, then by shape: they keep their position and material, take the new shape, and keep their identity; new parts arrive and parts gone from the file are hidden, not deleted. **File > Recent Imports** lists the last eight. A model uploaded from a browser is kept for 24 hours for this.

**Keep in sync.** A hand-off from FormSculpt, FormSurface (when it sends a mesh) or FormCAD can be switched to Keep in sync in File > Open a Hand-off: whenever the app saves a new version, FormShot reads the file again as one undo step, with the parts keeping their ids and materials, and waits while an import, a render or an open edit would conflict. See [Agents and Scripting](Agents-and-Scripting) and `docs/IMPORT.md`.

## Limits

glTF materials with masked alpha cut sharply at their cutoff; blended ones fade. The import sheet has no field for a glTF clip yet; the command and agents do. FBX NURBS, skins, blend shapes, cameras and lights are not read. USD references to other files are not followed, and cameras and lights in USD are left out with a warning. Rhino curves, points and SubD objects are skipped, and its texture maps are not read; IFC texture maps are not read either. Files given to the desktop app when it starts open in the import sheet; folders given that way do not.
