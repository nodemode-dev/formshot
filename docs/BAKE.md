# Material baking for export

A model writer carries a material as a metallic-roughness surface with maps read through a uv set. FormShot materials can do more than that: node graphs, image labels, projections other than UV (triplanar, box, planar, cylindrical, spherical) and slot settings (channel, range, invert, multiply, strength). When the export builder (`native/crates/fsh-commands/src/exchange/build.rs`) meets such a material it sets the material's `bake` marker with a `BakeReason`, and `exchange::bake::apply` replaces it with pictures before GLB, USDZ or the web configurator write it. The baking itself is the crate `native/crates/fsh-bake`; the rationale is in `native/HASHOUT_LOG.md` under fsh-bake.

## What a baked texel is

A baked texel is the renderer's own shading at the surface point under it. The material is compiled to its program (`fsh_scene::compile_material`, the same program the CPU and GPU tracers run), and every texel the part's triangles touch is shaded at a hit context built the way the CPU tracer's `hit_context` builds one: world corners and the winding normal, the interpolated and transformed shading normal, every uv set, dP/du and dP/dv of uv set 0 (a frame around the normal without uvs), the mesh tangent, object position and normal. The footprint is one texel's width on the surface, so textures are read from the mip level a picture of that density needs. The part tint replaces the base colour afterwards, as in the tracers.

Coverage is conservative: a texel is shaded when a triangle comes within half a texel diagonal of its centre, at the triangle's point closest to the centre (inside, the point under the centre; a texel inside two triangles takes the first). Around every island the covered area then grows by the padding (each new texel the mean of its covered neighbours, ring by ring) and the rest of the picture takes the mean of the covered texels, so filtering and mip levels never read black.

## Pictures

| Picture | Channels | Encoding | Writes |
| --- | --- | --- | --- |
| base | base weight times base colour (linear sRGB), opacity in alpha | sRGB RGB, RGBA when opacity varies | `base_colour`, `base_colour_map`, `alpha` (opaque or blend) |
| orm | R occlusion (always 1), G specular roughness, B metalness | linear RGB | `roughness`, `metallic`, `metallic_roughness_map` |
| emission | emitted luminance over `EMISSIVE_NITS_PER_UNIT`, divided by the strength | sRGB RGB | `emissive`, `emissive_strength` (the peak, at least 1), `emissive_map` |
| coat | R coat weight, G coat roughness | linear RGB | `clearcoat`, `clearcoat_roughness` and both maps (one picture) |
| transmission | transmission weight | linear grey | `transmission`, `transmission_map` |
| normal | tangent-space shading normal, `0.5 + 0.5 n`, OpenGL convention (+Y up) | linear RGB | `normal_map`, `normal_scale` 1 |

All pictures are 8-bit PNGs, `size` texels square (16 to 4096; the export builder passes `bake_size`), with a padding of a 256th of the size and at least 2 texels. A picture whose covered texels are equal at 8 bits becomes constants and no map: a constant colour, a constant roughness and metalness, no emission, no coat, no transmission, and no normal map when the normal is flat. A map multiplies its constant, as in glTF, so a mapped value has the constant 1. Occlusion is not computed, so the occlusion map stays empty. Specular, sheen, thin film, anisotropy, the coat normal and the OpenPBR parameter list keep what the builder wrote; the coat normal map is cleared, since the program has one shading normal. Colours are linear sRGB (converted from ACEScg), emission in nits.

The normal picture is relative to a tangent frame the bake writes beside it: the exported mesh's tangents when it has them, else the document mesh's, else tangents made from the layout's uvs (per-triangle dP/du summed with area weights onto each vertex, made orthogonal to the vertex normal, handedness from dP/dv), written into the mesh so a viewer uses the same frame.

## Layout

A part's own uv set 0 carries the bake when every uv lies in the unit square (1e-4 of slack), triangles with area have area in uv space (at most 1 percent of the surface may not), and triangles do not overlap at the bake size (at most 0.2 percent of the covered texels may be claimed twice, counted at texel centres with a top-left rule so shared edges count once). The maps then read uv set 0 and the mesh stays shared.

Otherwise the bake makes an atlas: triangles are welded by position into an adjacency (so uv seams do not split charts), grown from the first unused triangle into charts of triangles whose normal is within 40 degrees of the seed's, each chart projected flat along the seed's normal, turned to the smallest of 18 bounding boxes (single triangles also try their longest edge), and packed tallest first at one scale for all charts (found by bisection), so texel density follows surface area. Packing places each box at the lowest free spot of a skyline (leftmost on a tie); above 2,048 charts it uses rows (shelves), which cost less. Each chart keeps the padding as a gutter on every side; when the charts do not fit even at the smallest scale the gutter halves until it is 0, and then the mesh is reported as not baked. A chart that claims a texel twice (a fold seen from its axis) is split into single triangles and the atlas is packed again. Triangles without area share one parked texel. Everything is in a fixed order, so the same mesh gives the same atlas.

The atlas is written as a new `ExportMesh` (named after the mesh with " baked"), with one vertex per (chart, vertex): positions, normals, colours, tangents and every other uv set copied, the atlas inserted as uv set 0, or appended after the others when another material worn by the same nodes has maps of its own (so their uv sets do not move). The nodes wearing the baked material move to it; maps of the baked material that were not baked move with the inserted set. When the exported mesh stores v downward against the document's v up (detected from its uv set 0), the atlas is written the same way.

## Groups and copies

The nodes wearing a baked material (as their material or in a variant) are grouped by exported mesh, part tint and, when the program reads world-space values (world position, the geometric normal, tangents, a world-space triplanar map, or the world normal used as data rather than bent by a bump), placement. Each group is baked once; the first keeps the material and later groups get a copy named with a number. All baked groups on one mesh share its atlas. When the exported mesh no longer matches the document's (different indices or vertex count), the bake reads the exported geometry with the node's world matrix and warns that object-space patterns may be placed differently.

## What is reported

`apply` returns sentences for what was not baked: a material not in the document, one that does not compile, one worn by no exported part, a mesh with too many triangles for the size, a picture that could not be encoded, and the exported-geometry fallback. Every material it visits has `bake` cleared, so a writer never bakes twice.

## Verification

Measured on the development machine (two shared cores, the dev profile: workspace crates at opt-level 1, dependencies at 3) with a scratch program outside the repository that builds documents through fsh-scene's commands, bakes them through `fsh_bake::bake_export` and renders the same document with fsh-render-cpu's position, roughness, albedo, normal and object id passes; each tracer pixel is located on its triangle and the baked picture is sampled there.

The tracer rendered 768 by 768 at one sample (so its pixel footprint is close to a 1024 texel's), every third pixel in each direction was compared, and the baked side is the decoded 8-bit PNG sampled bilinearly (or the constant). Base colour is compared with the albedo pass, which equals the base colour for these materials (specular weight 0; a constant grey matched to 0.0000). Absolute differences:

| Case | Layout | Roughness mean, p99, max | Base colour mean, p99, max (linear sRGB, worst channel) | Normal |
| --- | --- | --- | --- | --- |
| (a) graph: noise into a colour ramp into base colour and, through the ramp's alpha, roughness, on a sphere | own uvs | 0.0007, 0.0018, 0.034 | 0.0017, 0.0036, 0.048 | |
| (b) an image label with its own roughness on a grey cube | atlas (cube uvs overlap) | 0.0009, 0.021, 0.16 | 0.0036, 0.042, 0.23 | |
| (c) one triplanar material (colour and green-channel roughness, blend 0.3, 2 repeats per metre) on a cube and a sphere | atlas and own uvs, two groups | 0.014, 0.21, 0.49 (median 0.0012) | 0.021, 0.23, 0.52 (median 0.0022) | |
| (d) a bump slot from a height image on a sphere | own uvs | exact | exact | mean 0.19, p99 0.95, max 15 degrees |

The tails sit on hard edges in the images (the label's border, the test pattern's 3-texel black lines and checker edges): the bake resamples the image once into texels and the comparison resamples the bake again, so a step blurs by up to a texel on each side; the medians are at the 8-bit floor. The bump's largest angles are at the poles, where the sphere's triangles meet in a point and the tangent frame turns quickly.

Every case gave identical images, meshes and materials on two runs, with 2 threads and with 1. Speed for one 1024 by 1024 material (the graph on a 2,208-triangle sphere, 1,010,736 texels covered) with a load average of 4 to 6 on the two cores from other builds: the bake 1.2 to 2.3 s, each PNG 0.3 to 0.7 s, the uv check and tangents 0.04 to 0.07 s, an atlas of the same sphere 0.04 s and of a 65,024-triangle sphere 0.10 s. A whole `bake_export` run (bake, picture checks, PNGs) took 0.7 to 2.8 s for one material and 2.2 to 3.0 s for the triplanar case's two. Two threads gave no gain over one on that loaded machine; the split is by fixed texel ranges, so it does not change the result. Atlases fill about half the square on rounded shapes (540,725 of 1,048,576 texels for the sphere), because charts grown by angle have ragged outlines and are packed by their bounding boxes; the cube's six faces fill two thirds.

Not run: `export.model` end to end (the export builder lands separately), the GPU tracer, a real viewer reading the files.
