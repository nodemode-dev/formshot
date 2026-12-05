# IFC building models

This page describes how FormShot reads IFC files: what the reader understands, how the building's structure, geometry, colours, properties and units arrive, its limits and what was run to check it. The code is in `native/crates/fsh-io/src/ifc/`; the rationale and the verification runs are in `native/HASHOUT_LOG.md` under fsh-io. Import options, jobs, re-import and the clean-up pass are the same as for every other model and are described in [`IMPORT.md`](IMPORT.md).

## What is read

| Part of the file | How FormShot reads it |
| --- | --- |
| File form | ISO 10303-21 text (`.ifc`); the header's `FILE_SCHEMA` names an IFC schema. IFC2X3, IFC4 and IFC4X1 to IFC4X3 are read; any other schema is read as IFC4 with a warning. `.ifcXML` and `.ifcZIP` are not read |
| Spatial structure | IfcProject, IfcSite, IfcBuilding, IfcBuildingStorey, IfcSpace and the IFC4X3 facilities (bridge, road, railway, marine) become groups, through IfcRelAggregates, IfcRelNests and IfcRelContainedInSpatialStructure |
| Elements | every object with a body shape becomes a part (or a group of parts when it has several materials or placements), named by its Name, else by its class and GlobalId. Elements made of elements (stairs, curtain walls, assemblies) keep their parts as children. Elements outside the spatial tree are put under the project |
| Placements | IfcLocalPlacement chains, IfcAxis2Placement3D and 2D, composed in double precision; a model more than 1 km from its origin is moved near the origin (a warning gives the distance) |
| Geometry | the `Body` representation (else the first one that is not an axis, footprint, box or annotation); see the next table |
| Instances | IfcMappedItem becomes one shared mesh per representation map and colour, placed by its IfcCartesianTransformationOperator3D (also non-uniform) and its mapping origin; a shearing operator is baked into the element's own mesh |
| Colours | IfcStyledItem with IfcSurfaceStyle (rendering or shading colour, transparency, specular exponent or roughness, metal and mirror reflectance) on the item, else the style of the element's material (or its type's) through IfcRelAssociatesMaterial and IfcMaterialDefinitionRepresentation, else FormShot's own colour for the element's class. Materials are deduplicated by name and values |
| Metadata | each node carries `ifc.class`, `ifc.global_id`, `ifc.name`, `ifc.description`, `ifc.object_type`, `ifc.tag` or `ifc.long_name`, `ifc.elevation` (storeys), `ifc.type` and `ifc.type_class`, and its property sets and quantities as `pset.<set>.<property>` (the type's sets after the element's own) |
| Units | IfcUnitAssignment: the SI length unit with its prefix, or a conversion-based unit (foot, inch and the like); the plane angle unit (radian or degree) for arcs and revolutions. Millimetres, centimetres, metres, inches and feet are declared as such; any other length unit is scaled to metres with a warning. Z is up |

| Geometry | Notes |
| --- | --- |
| IfcExtrudedAreaSolid (and tapered, read as straight) | caps cut with holes, sides with hard edges |
| IfcRevolvedAreaSolid | partial revolutions get caps |
| Profiles | rectangle (rounded read as square), hollow rectangle, circle, hollow circle, ellipse, I (and asymmetric I, as symmetric), L, T, U, C, Z without fillets, arbitrary closed, arbitrary with voids, derived (2D operator) and composite |
| Curves | IfcPolyline, IfcIndexedPolyCurve with line and arc segments, IfcCompositeCurve, IfcTrimmedCurve on circles, ellipses, lines and polylines (by parameter or by point), whole circles and ellipses, B-spline curves |
| IfcFacetedBrep, IfcFacetedBrepWithVoids, IfcAdvancedBrep | faces with outer and inner bounds as holes, IfcPolyLoop and IfcEdgeLoop bounds; planar faces are cut in their plane, cylindrical faces in the unrolled cylinder; B-spline faces are sampled over the whole surface without their trims (warning) |
| IfcShellBasedSurfaceModel, IfcFaceBasedSurfaceModel | open and closed shells |
| IfcTriangulatedFaceSet, IfcTriangulatedIrregularNetwork | with normals (per point, or by normal index in early IFC4 files) and PnIndex |
| IfcPolygonalFaceSet | faces with voids, PnIndex |
| IfcBooleanResult, IfcBooleanClippingResult | union draws both operands; difference and intersection draw the first operand only (warning with the count) |
| IfcCsgSolid, IfcBlock, IfcRightCircularCylinder | |
| IfcSweptDiskSolid | a tube along the directrix, without its inner radius |

Arcs are cut into 12 to 72 segments per full turn depending on the radius in metres.

## Class colours

Elements without a style take FormShot's own look for their class: walls light grey, slabs and pavements mid grey, roofs a muted red, windows tinted and transparent, plates and curtain walls a lighter glass, doors wood-toned, columns, beams and foundations concrete grey, members, railings and reinforcement metal, stairs and ramps grey, coverings off-white, furniture wood, pipes, ducts and other services blue-grey metal, sanitary and light fixtures white, terrain green, anything else neutral grey. Such a material is named after the element's IFC material when it has one, else `IFC <kind>`.

## Limits

- Openings (IfcRelVoidsElement) are not cut this release: walls and slabs keep their full shape and one warning gives the count. Opening elements themselves are never drawn.
- Spaces stay as groups (with their metadata) without their volumes, so interiors stay visible; a warning gives the count.
- Half-space clipping is not applied (see booleans above).
- Not read: IfcSectionedSolid, IfcSurfaceCurveSweptAreaSolid, IfcFixedReferenceSweptAreaSolid, IfcDirectrixCurveSweptAreaSolid, spheres and cones, alignment-based placements (IfcLinearPlacement, read as the origin), grid placements (read as the grid's origin), texture maps (IfcIndexedTriangleTextureMap and image textures), and per-face colours of face sets (IfcIndexedColourMap). Each unread kind is named once in the warnings with its count.
- Bounds: at most 30 million triangles (instances counted per use), two million objects and 16 MB of metadata (later objects keep class, GlobalId and name only); each property value is cut at 256 characters and each node keeps at most 160 entries.
- Damaged instances are skipped and counted; a file cut short is read up to the cut with a warning. Errors never panic.
- Node metadata is returned by `fsh_io::ifc::read_ifc_full` beside the scene; carrying it onto the document's nodes needs a metadata side table on the raw scene, which the import does not have yet.

## Verification

The reader was checked against ifcopenshell 0.8 (outside the repository, with opening subtraction turned off) on 53 models: the 35 buildingSMART Sample-Test-Files scenes (IFC2X3, IFC4 and IFC4X3, written by SketchUp's IFC exporter), and 18 public sample models exported from Revit 2011 to 2021, Constructivity and other tools (a few kB to 14 MB). Every element ifcopenshell draws is drawn, and every element's bounding box agrees within 1 mm, except two walls ifcopenshell clips with half spaces (57 mm) and two curved members whose arcs are cut differently (4 mm). Triangle counts agree exactly for planar elements and differ for curved ones by the segment count.

A 100.5 MB file (1.57 million instances) reads in 1.1 to 2.7 s (the shared two-core machine's load varied) with a peak of 211 MB including the file's bytes; the whole `file.import` (read, clean-up and the import command) took 4.6 s and 220 MB. 2,000 truncated, bit-flipped and token-scrambled copies of five sample files gave errors or partial scenes, never a panic.
