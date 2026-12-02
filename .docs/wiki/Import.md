# Import

FormShot reads glTF and GLB, OBJ with MTL, STL, PLY, 3MF and FBX itself, and STEP and IGES through FormCAD's kernel worker (see [CAD and Hand-offs](CAD-and-Hand-offs)). FBX is read by the desktop engine only. The full description is `docs/IMPORT.md` in the repository.

## Bringing a model in

- **File > Import Model** (Mod+I), a drop on the viewport, or a drop on Home (which starts a new project named after the file). In a browser the file and the files beside it (glTF buffers and images, OBJ's MTL and maps) are uploaded to the service; on the desktop FormShot reads the file where it is.
- The import sheet shows what the file holds before anything changes: format, size, triangles, parts and materials, and the unit the file declares or the one FormShot guesses from its size. A guessed unit is marked; check it.
- Options: units (automatic, mm, cm, m, in, ft), up axis (automatic, Y or Z), stand on the floor, centre, frame the camera, merge everything into one group, and the CAD quality for STEP and IGES. The sheet remembers your choices. With several files, Import All applies them to the rest.
- The import runs in the background with its progress in the sheet; Cancel leaves the document exactly as it was. A finished import is one undo step.

## What comes in

- Parts, groups and their names; repeated parts share one mesh, also when they are rotated or mirrored copies.
- Materials with their texture maps as texture slots (base colour, roughness, metalness, normal, emission, opacity, bump and more), including glTF's material extensions and texture transforms. PNG, JPEG, HDR and EXR images are stored inside the project, so it can be moved and still find them; other image formats are skipped with a note.
- Every imported part remembers its file and where it sat in it.

## Reimport

**File > Reimport** reads the files of the selected parts again (all imported parts when nothing is selected). Parts are matched by their place in the file, then by name, then by shape: they keep their position and material, take the new shape, and keep their identity; new parts arrive and parts gone from the file are hidden, not deleted. **File > Recent Imports** lists the last eight. A model uploaded from a browser is kept for 24 hours for this.

## Limits

Material preview shows imported texture maps as their fallback colours; the Rendered mode shows the images. FBX NURBS, skins, blend shapes, cameras and lights are not read. Files given to the desktop app when it starts open in the import sheet; folders given that way do not.
