# Rhino 3DM import

FormShot reads Rhino `.3dm` files of archive versions 5 to 8 with its own reader in `native/crates/fsh-io/src/rhino/`, written from the openNURBS sources and documentation (no openNURBS code is used or linked). A 3DM file goes through the same path as every other model: detection by its start section, `fsh_io::read_model_bytes`, the shared clean-up and `file.import`. The rationale and what ran are in `native/HASHOUT_LOG.md` (section "fsh-io · Rhino 3DM").

## What is read

| Part of the file | What FormShot makes of it |
| --- | --- |
| Start section | the archive version (5, 50, 60, 70, 80); versions 1 to 4 are refused with a sentence asking to save the file in a newer Rhino; a version above 8 is read with a warning |
| Properties table | the openNURBS version of the writer, which selects the layout of materials, attributes and block definitions |
| Settings table | the model unit, which becomes the import's declared unit, and the tolerances (read, kept for a later tessellator) |
| Layer table | names, parents, colours, visibility and render materials; every layer that holds a visible object becomes a group, nested under its parent layers |
| Material table | Rhino's basic material (diffuse colour, transparency and refraction index, shine, specular and emission colours, reflectivity) or, where the material carries them, the physically based values |
| Block definition table | the definition's name and the ids of the objects it holds |
| Object table | mesh objects; the render meshes saved with polysurfaces (Breps) and extrusions; block instances; object attributes |

Mesh objects keep their vertices, triangles and quads (each quad split along its first diagonal), vertex normals, texture coordinates and vertex colours (8 bit sRGB, the fourth byte read as transparency). A polysurface becomes one part made from the render meshes of its faces; an extrusion uses the render mesh in its mesh cache (V6 and later) or the display mesh kept with it in V5 files.

## Layers, blocks and attributes

- The node tree is the layer tree: one group per layer, with the objects of the layer under it. Objects with a name keep it; others are called `Mesh 3`, `Polysurface 2` and so on.
- A block instance becomes a group with the instance's transform; the objects of its definition are placed under it, and nested instances nest the same way (up to 32 levels; a definition that contains itself is cut). Each definition object becomes one mesh shared by every instance; an instance that gives it a different material gets one copy per material.
- Material source: by layer (the layer's render material), by object, or by parent (the material of the block instance that places the object).
- An object without a render material gets a material made from its display colour (by layer, by object, by material or by parent), named `Colour #RRGGBB`, one per colour. Black, Rhino's default layer colour, leaves the part on FormShot's default material.
- Hidden objects and objects on hidden layers (or under a hidden parent layer) are left out, each with a counted warning.

## Materials

| Rhino value | FormShot value |
| --- | --- |
| diffuse colour | base colour (sRGB decoded) |
| transparency, refraction index | transmission and IOR (glass) |
| shine (0 to 255) | roughness, through the same Phong mapping the OBJ reader uses (shine times 128/255 as the exponent) |
| specular colour | specular weight (its mean) |
| emission colour | emissive colour |
| reflectivity | caps the roughness (a mirror-like material stays glossy) |
| physically based: base colour, metallic, roughness, specular, clear coat and its roughness, opacity and opacity IOR, alpha, emission, sheen and its tint, anisotropy | base colour (taken as linear), metallic, roughness, specular weight (Rhino's 0.5 is FormShot's 1), clear coat, transmission (1 minus opacity) with the IOR, coverage (alpha), emissive, sheen colour, anisotropy |

Texture maps of Rhino materials are not read yet.

## Units and axes

Rhino files are Z up; the scene declares Z up and the clean-up turns it to Y up. Millimetres, centimetres, metres, inches and feet map straight to FormShot's units. Other Rhino units are scaled into the nearest one at read time with a warning (microns, nanometres and angstroms to millimetres; decimetres to centimetres; kilometres, hecto- and dekametres, nautical miles and larger to metres; mils, microinches, printer points and picas to inches; yards and miles to feet; custom units to metres by their metres-per-unit). A file with no unit leaves the unit to the import's guess.

## What is skipped

Every skipped kind is counted in one warning: curves, points, point clouds, annotations, hatches, text dots, lights, detail views, clipping planes and other non-mesh objects, objects inside block definitions included (each is counted once, however many instances use it). The lights of the file's light table are not read yet and are counted in a warning of their own. Polysurfaces and extrusions saved without a render mesh are skipped with the advice to save the file in Rhino with render meshes or to export a mesh format (OBJ, glTF). SubD objects are skipped too: Rhino keeps only their control cage in the file, and FormShot does not subdivide it yet. Untrimmed NURBS surfaces saved on their own are not tessellated yet. Linked block definitions (whose objects live in another file) leave their instances empty with a warning.

## Damaged files

Every read is bounds checked. The reader checks the CRC-32 of each table record (over the bytes the record holds outside its nested chunks), of class ids and of the units chunk, and the CRC-32 of every compressed buffer after inflating it (zlib, through fsh-io's own inflater, which also checks the Adler-32). A record that fails a check or cannot be read is skipped and counted in one warning per table. A file cut short keeps the records before the cut, with a warning; a file whose objects all fail is refused as `malformed`. Limits: a compressed buffer may not claim more than 1032 times its compressed size, block nesting stops at 32 levels and block expansion at 1,000,000 nodes, layer nesting at 128 levels.

## Limits

- Texture maps, decals and Rhino's render content (RDK) materials beyond the physically based values are not read.
- SubD objects and untrimmed surfaces are not meshed by FormShot yet.
- A polysurface face whose render mesh is missing is left out of the part (counted in a warning).
- Per-face material channels of polysurfaces are not read; the whole polysurface uses the object's material.
- Version 1 to 4 archives are refused.
