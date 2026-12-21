# Materials: types, slots, graphs and the material program

This page describes how a FormShot material is stored, how texture slots and node graphs become a small program, and how that program is meant to run in both path tracers. It is the reference for anyone changing a material type, adding a node kind or an opcode, or porting the interpreter. Everything is in scene-linear ACEScg, metres and radians unless a field says otherwise. The code is in `native/crates/fsh-scene` (types, slots, graphs, the compiler, the preview bake) and `native/crates/fsh-materials` (the program, the interpreter, texture pixels, procedurals); the rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under fsh-materials and fsh-scene.

**State in this tree.** Types, slots, graphs, labels, the compiler, the interpreter, the ten procedurals, thin film and dispersion, the texture loader and every command below exist and ran. Both path tracers run material programs at every hit: the CPU through `Program::evaluate` with the engine's loaded textures, the GPU through `program.wgsl` with the same textures packed into its `tables` buffer, agreeing with the CPU within the parity tolerance on software drivers ([`GPU-ENGINE.md`](GPU-ENGINE.md)). The window's own WebGPU engine receives the same textures but has not drawn a picture anywhere yet. `material.preview_maps` bakes with the engine's loaded images too, so the window's Material preview mode shows image slots and labels.

## One surface model, twenty-five types

Every material is the same layered surface model, `SurfaceParams`, whose fields follow OpenPBR Surface: base, specular, transmission, subsurface, coat, fuzz, thin film, emission and geometry. A material type is only a preset of that model: its default parameters, the parameters its page shows (with ranges and units, and whether a texture may drive each), and optionally a preset graph. `fsh_scene::material_types()` lists them; `material.types` returns them to the window and agents.

| id | category | key defaults (everything else is the model's default) | graph |
| --- | --- | --- | --- |
| generic | Generic | the plain defaults | no |
| plastic | Plastic | base 0.6 grey, specular_roughness 0.3, specular_ior 1.49 (PMMA) | no |
| plastic_clear | Plastic | transmission 1, base white, specular_roughness 0.02, specular_ior 1.49 | no |
| metal | Metal | base_metalness 1, aluminium colour, specular_roughness 0.2 | no |
| metal_brushed | Metal | metal with specular_roughness 0.3 and anisotropy 0.7 | an optional brushed bump |
| paint | Paint | red base, specular_roughness 0.4, coat 1, coat_roughness 0.03, coat_ior 1.5 | no |
| paint_metallic | Paint | base_metalness 0.6, specular_roughness 0.35, coat 1, coat_roughness 0.02, coat_ior 1.5 | flakes |
| glass | Glass | transmission 1, base white, specular_roughness 0, specular_ior 1.52 (soda-lime) | no |
| glass_thin | Glass | glass, thin walled | no |
| liquid | Liquid | glass with specular_ior 1.333 (water, 20 C, 589 nm) | no |
| gem | Gem | glass with specular_ior 2.417 (diamond), dispersion scale 1, Abbe number 55 | no |
| rubber | Rubber | base 0.04 grey, specular_roughness 0.6, specular_ior 1.52, diffuse roughness 0.5 | no |
| fabric | Fabric | specular_weight 0.25, specular_roughness 0.8, diffuse roughness 1, fuzz 1, fuzz_roughness 0.5 | no |
| ceramic | Ceramic | base 0.8 white, specular_roughness 0.4, coat 1, coat_roughness 0.05, coat_ior 1.5 (glaze) | no |
| diffuse | Generic | specular_weight 0, diffuse roughness 0.5 | no |
| emissive | Emissive | base black, emission_luminance 500 nits, emission white | no |
| wood | Wood | specular_roughness 0.45, diffuse roughness 0.3 | wood rings |
| stone | Stone | specular_roughness 0.5, diffuse roughness 0.5 | marble veins |
| translucent | Generic | warm wax: base and subsurface colour (0.85, 0.80, 0.70), specular_roughness 0.35, specular_ior 1.45, subsurface_weight 1, subsurface_radius 0.005 | no |
| volume | Generic | a box of fog or smoke: base white, specular_roughness 0, specular_ior 1, transmission 1, transmission_depth 1, transmission_scatter 0.5 grey | no |
| skin | Skin | base and subsurface colour (0.56, 0.38, 0.29), subsurface 1, subsurface_radius 0.004 with scale (1, 0.38, 0.2), specular_roughness 0.5, specular_ior 1.4, diffuse roughness 0.3; coat 0.3, coat_roughness 0.25, coat_ior 1.47 as the oily second lobe; fuzz 0.06 with roughness 0.65 for fine hair | no |
| eye_cornea | Eye | glass with specular_ior 1.376, medium_priority 2 | no |
| eye_sclera | Eye | base (0.82, 0.78, 0.74), subsurface 1 in (0.84, 0.76, 0.72) with radius 0.0015 and scale (1, 0.55, 0.4), specular_roughness 0.25, specular_ior 1.37; a wet coat (1, roughness 0.03, ior 1.336) | no |
| eye_iris | Eye | base (0.28, 0.17, 0.09), diffuse roughness 0.5, specular_roughness 0.55, specular_ior 1.4, subsurface 0.2 in (0.40, 0.26, 0.15) with radius 0.0005 | no |
| tear | Eye | glass with specular_ior 1.336 (the tear film is mostly water), medium_priority 1 | no |

**Skin and eyes.** Skin is a subsurface part whose broad specular lobe is the skin itself and whose coat is the thin oily layer over it; its fuzz is the fine hair at grazing angles. Its red light travels furthest, so ears and fingertips glow red when lit from behind; give it a mesh that is closed. An eye is built from geometry: a cornea shell (Cornea, a closed refracting solid) over a recessed iris disc (Iris) set in the eyeball (Sclera), with a thin strip along the lid (Tear film). Refraction through the shell does the rest: the iris is seen through the cornea from every angle and catches the light that the cornea focuses. The cornea's medium priority (2) above the tear film's (1) keeps their boundaries right where they touch. Every value in these types is FormShot's own, tuned on its own scenes.

Colours are given in linear sRGB and converted with `Rgb::from_linear_srgb`. `fsh_scene::METALS` lists ten measured normal-incidence colours (iron, silver, aluminium, gold, copper, chromium, nickel, titanium, cobalt, platinum; Real-Time Rendering 4th ed. table 9.2) with a white edge tint; the library's metal presets carry more exact F0 and F82 tints computed from measured n and k (see [`LIBRARY.md`](LIBRARY.md)).

The preset graphs: wood uses a wood node (250 rings per metre, light (0.48, 0.30, 0.15) and dark (0.20, 0.10, 0.04)) into base_color; stone a marble node (8 veins per metre, base (0.80, 0.79, 0.76), vein (0.22, 0.22, 0.24)); paint_metallic uses flakes (2000 per metre, density 0.5, spread 0.25) whose mask lerps roughness from 0.35 to 0.12 and metalness from 0.5 to 0.9 and mixes two blues into base_color, and whose colour output goes through a normal_map node into normal. Because paint_metallic's base colour comes from its graph, its page's base colour field changes nothing until the mix node is edited. metal_brushed's `optional_graph` (brushed lines at 1000 per metre and 2 cm streaks into a 3e-5 m bump) is offered, not applied to new materials.

`material.create {type, name?}` starts a material from a type's preset; `material.set_type {key, type_id, keep}` changes the type, keeping the values (`keep: true`, the default) or resetting params and graph to the preset (`keep: false`; slots stay).

## Texture slots

A slot makes a texture drive one material input. Slots are allowed on `base_color`, `specular_roughness`, `base_metalness`, `specular_weight`, `coat_weight`, `coat_roughness`, `emission_color`, `geometry_opacity`, `normal`, `bump`, `displacement`, `subsurface_weight`, `subsurface_color`, `subsurface_radius_scale`, `fuzz_weight`, `fuzz_color` and `fuzz_roughness`. `subsurface_radius_scale` takes three numbers and reads its image as data unless the slot names a colour space; a map holds 0 to 1, so a scale above 1 needs `multiply` (the map times the constant scale). A slot holds:

| Field | Meaning (default) |
| --- | --- |
| `texture` | a document texture key |
| `projection` | `uv {set}` (set 0), `box {blend}` (0.5), `planar`, `cylindrical`, `spherical` |
| `transform` | `offset` [u, v], `scale` [u, v] (repeats per uv unit, or per metre for projections), `rotation` (radians), `space` (object, or world for projections) |
| `wrap` | repeat, clamp, mirror (repeat) |
| `filter` | nearest, bilinear, trilinear (trilinear) |
| `colour_space` | srgb, linear, acescg, data; unset means srgb for colour inputs and data for the rest |
| `channel` | rgb, r, g, b, a, luminance (rgb). A number input reads rgb as ACEScg luminance, which equals the value on grey maps; a colour input given one channel splats it |
| `range`, `invert` | number inputs: `t = 1 - t` when inverted, then `value = range[0] + t (range[1] - range[0])` ([0, 1]) |
| `multiply` | multiply by the input's constant, as glTF factors do (false) |
| `strength` | normal: tangent xy scale (1); bump: metres of height per texel value 1 (0.001); displacement: metres per unit (0.01) |
| `flip_y` | normal: the green channel points down (DirectX convention) |
| `fallback` | the texel used when the image is missing; unset means the texel that reproduces the input's constant |

`material.set_slot {key, input, slot, path?}` deep-merges a partial slot (merging while a value is dragged); with `path` it adds the texture reference in the same undo step. `material.clear_slot {key, input}` removes one. `texture.remove` clears slots that name the removed texture.

### Mapping maths

The uv transform is `uv' = R(rotation) (uv * scale) + offset` with `R = [[c, -s], [s, c]]`. Projections use the object-space position (world when `space` is world) in metres:

| Projection | uv |
| --- | --- |
| planar | `(x, y)` |
| cylindrical, about object Y | `(atan2(x, z) / 2pi + 0.5, y)` |
| spherical | `(atan2(x, z) / 2pi + 0.5, acos(clamp(y / abs(p))) / pi)` |
| box | three planes, `(z, y)` for X, `(x, z)` for Y, `(x, y)` for Z, each through the same transform, weighted by `w_i = max(abs(n_i) - blend / 2, 0)^4` normalised (n the object normal) |

Uvs are stored with v pointing up (origin at the image's bottom left, the image's first row at v = 1); every importer follows this. A uv input asking for a set the mesh lacks reads set 0.

## The material graph

A graph is a set of nodes, links between their sockets, and outputs that connect node sockets to material inputs. Graph outputs drive every input except `bump` (a graph bumps through a Bump node into `normal`), and a graph output wins over a slot on the same input, which wins over the constant. Sockets are Float, Colour, Vector or Normal; float and colour convert by splat and ACEScg luminance, vector and colour componentwise, float to vector by splat; a normal goes only into normal or vector inputs. A graph is refused when it names missing nodes, sockets or textures, links one input twice, has a cycle, holds more than 256 nodes, or would need more than 32 registers.

| Kind | Settings | Inputs (default) | Outputs |
| --- | --- | --- | --- |
| constant | value (number or colour) | none | value |
| texture | texture, projection, transform, wrap, filter, colour_space, fallback | vector (from the projection) | colour, alpha |
| mapping | projection, transform | none | vector (u, v, footprint) |
| mix | none | a (0), b (1), factor (0.5) | result |
| math | op: add, subtract, multiply, divide, minimum, maximum, lerp, clamp, power, invert | a, b, c (0) | value |
| colour_ramp | 1 to 16 sorted stops, interpolation linear, constant or smooth | factor (0.5) | colour, alpha |
| normal_map | flip_y | colour (0.5, 0.5, 1), strength (1) | normal |
| bump | none | height (0), strength (0.001 m), normal (the shading normal) | normal |
| noise | seed | vector, scale 5, detail 2, roughness 0.5, distortion 0 | value, colour |
| fbm | seed | vector, scale 5, octaves 6, lacunarity 2, gain 0.5 | value, colour |
| voronoi | seed, metric (euclidean, manhattan, chebyshev), feature (f1, f2, edge) | vector, scale 5, randomness 1 | distance, colour, position |
| checker | none | vector, scale 5, colour1 (0.8), colour2 (0.2) | colour, value |
| gradient | linear, quadratic, radial, spherical | vector | value, colour |
| wave | seed, bands or rings, sine, saw or triangle | vector, scale 5, distortion 0, detail 2, phase 0 | value, colour |
| brushed | seed | vector, scale 200 (lines per metre), length 0.05 m, strength 1 | value |
| flakes | seed | vector, scale 2000 (per metre), density 0.5, spread 0.3 | normal, mask, colour |
| wood | seed | vector, scale 1, rings 20 (per metre), distortion 0.5, colour1, colour2 | colour, value |
| marble | seed | vector, scale 1, veins 4, distortion 1, colour1, colour2 | colour, value |

The window edits a graph in the node editor, described in [`GRAPH-EDITOR.md`](GRAPH-EDITOR.md): adding nodes, wires, node setups, layout and the live preview.

An unlinked `vector` input of a procedural is the object-space position in metres; of a texture node, its projection. `material.node_kinds` returns this table with every socket and setting; `material.set_graph {key, graph, merge?}` replaces a material's graph (or removes it with null) as one undo step; with `merge: true`, consecutive merging calls on one material stay one undo step until `history.barrier` or another command, which is how a value drag in the graph editor stays one step.

The flakes `normal` output is in tangent space (a procedural sees no frame). The compiler therefore encodes any procedural output typed Normal as a normal-map colour (`0.5 n + 0.5`) and passes it through a NormalMap step at strength 1, so linking `normal` straight into the material's normal gives the same result as routing the `colour` output through a normal_map node, as the paint_metallic preset does.

## The program

`compile_material` turns a material into a `Program`: a constant block `base` (the sanitised parameters, emission in scene units: colour times nits times 0.01), a list of instructions over 32 vec4 registers, a constant pool, an output table, the registers used, `needs` bits (uv sets 0 to 3, tangent, textures, procedural, normal, bump) and the snapshot textures it samples. It emits per input (graph over slot over constant), folds pure operations, drops dead code and allocates registers by liveness. A program with no code and no outputs is constant: the renderer uses `base` and never runs the interpreter, and `base` is bit-identical to the inputs untextured materials always had. Float values are splatted across all four components. A material that fails to compile falls back to its constant program. `material.program {key}` shows a material's program with a disassembly.

Evaluation: registers start at zero; each instruction writes `dst`; then each output writes its field (floats take x, colours xyz, the normal xyz normalised with the incoming shading normal when not finite, displacement x); then the inputs are sanitised; a part colour, when set, then replaces `base_color`.

| Op | Name | Meaning (operands are registers unless noted; k is a constant-pool index) |
| --- | --- | --- |
| 0 | Nop | nothing |
| 1 | Const | dst = consts[a..a+4] |
| 2 | Input | shading-point input `flags & 15`: 0 world position (w footprint), 1 object position (w footprint), 2 shading normal, 3 geometric normal, 4 object normal, 5 uv set `a` as (u, v, uv footprint, 0), 6 tangent (xyz, w sign), 7 footprint; evaluated at bump offset `flags >> 4` (0 none, 1 along u, 2 along v) |
| 3 | Swizzle | dst.i = a[(flags >> 2i) & 3] |
| 4 | Combine | dst = (a.x, b.x, c.x, 0) |
| 5 to 11 | Add, Sub, Mul, Div, Min, Max, Pow | componentwise; Div gives 0 where b is 0; Pow is max(a, 0)^b, 0 when not finite |
| 12 | Lerp | a + (b - a) c.x |
| 13 | Clamp | min(max(a, b), c) |
| 14 | Invert | 1 - a |
| 15 | Luminance | splat(dot(a.xyz, ACEScg luminance)) |
| 16 | Ramp | colour ramp at a.x; consts[b] = n, then n stops (position, r, g, b, a); flags 0 linear, 1 constant, 2 smooth |
| 17 | Xform2 | uv transform of a with consts[b..b+6] = (sx, sy, cos, sin, ox, oy); the footprint z is multiplied by max(abs sx, abs sy) |
| 18 | Project | a = position; flags 0 planar, 1 cylindrical, 2 spherical; dst = (u, v, footprint', 0), the footprint grown near the axis or pole |
| 19 | Tex | sample texture b at uv a.xy with footprint a.z; fallback consts[c..c+4]; wrap in flags bits 0 to 1, filter in bits 2 to 3 |
| 20 | TexBox | box projection of texture b at position a with the object normal (world when flags bit 4); fallback consts[c..c+4], then (sx, sy, cos, sin, ox, oy, blend) |
| 21 | NormalMap | world normal from the tangent-space colour a.xyz: n = 2c - 1, xy times b.x, y negated when flags bit 0, in the frame (T, B, N) |
| 22 | Bump | normal a bent by the heights b = (h, h_u, h_v) in metres (Mikkelsen 2010 surface gradient) |
| 23 | Proc | dst = procedural(kind = flags, output = b, args); consts[a] = n, then n argument register numbers |
| 24 | Label | a = object position (w footprint), consts[b..b+12] = origin, right / width, up / height, normal / half depth, c = object normal; d = a.xyz - origin, `u = dot(d, right) + 0.5`, `v = dot(d, up) + 0.5`, `w = dot(d, normal)`, footprint `a.w max(abs(right), abs(up))`; mask 1 when u and v are in 0..1, w in -1..1 and (flags bit 0 clear, or the object normal faces the label's normal), else 0; dst = (u, v, footprint, mask) |

Fields: 0 base_weight, 1 base_color, 2 base_metalness, 3 base_diffuse_roughness, 4 specular_weight, 5 specular_color, 6 specular_roughness, 7 specular_ior, 8 specular_anisotropy, 9 transmission_weight, 10 transmission_color, 11 coat_weight, 12 coat_color, 13 coat_roughness, 14 coat_ior, 15 fuzz_weight, 16 fuzz_color, 17 fuzz_roughness, 18 emission (scene units), 19 opacity, 20 normal, 21 displacement (metres along the normal, stored, not applied per hit), 22 subsurface_weight, 23 subsurface_color, 24 subsurface_radius_scale.

**The tangent frame and bump.** At a hit, N is the shading normal, T the mesh tangent (Gram-Schmidt against N) or dP/du when the mesh has none, and B = sign cross(N, T). Bump evaluates the height three times (at the hit, offset along u and along v) with `eps = clamp(0.5 footprint, 1e-6, 1e-2)` metres, then `dhdu = (h_u - h) / du`, `dhdv = (h_v - h) / dv`, `R1 = cross(dP/dv, N)`, `R2 = cross(N, dP/du)`, `det = dot(dP/du, R1)` and `n' = normalize(abs(det) N - sign(det) (dhdu R1 + dhdv R2))`, falling back to N when not finite. The uv footprint passed to Tex is the world footprint over `sqrt(abs(dP/du x dP/dv))`, times the transform's scale.

### The encoded program

`Program::encode()` gives 32-bit words; `encode_f32()` the same with every integer stored as an exact float, for the GPU's existing `tables` buffer (the GPU engine is at its limit of 8 storage buffers, so programs and texels need no new binding; every integer stays below 2^24):

```
word 0  magic 0x4d50 ("PM")      word 1  version 1
word 2  instruction count I      word 3  constant count K
word 4  output count O           word 5  registers used
word 6  needs bits               word 7  reserved 0
then I instructions x 4 words:  [op | dst << 8 | flags << 16, a, b, c]
then K constants
then O outputs x 1 word:        [field | reg << 8]
```

The constant block is not in the blob: on the GPU it is the existing material record, whose `program` word holds the blob's offset and whose flags bit 0 says a program runs.

## Textures and filtering

The snapshot lists the textures programs sample as `RenderTexture {key, path, colour_space, mipmaps}`, deduplicated by path and colour space (one image used for a colour and for a number appears twice, as srgb and as data). The pixels arrive as a `TextureSet` in the same order (`None` samples the fallback); a `TextureImage` is a colour space and mip levels of `Rgba8` or `RgbaF32` texels, row 0 at v = 1. One definition serves both engines:

- **Mips.** Level n + 1 is `max(1, w/2)` by `max(1, h/2)`, each texel the mean of the 2 by 2 block of level n in linear values (sRGB bytes decoded first, re-encoded with round-to-nearest), indices clamped to the level.
- **Decoding.** `Rgba8` in srgb decodes rgb with the exact 256-entry table `srgb8_table()` and alpha as i / 255; other spaces i / 255.
- **Nearest.** `floor(u w)`, wrapped.
- **Bilinear.** `x = u w - 0.5`, `i0 = floor(x)`, `f = x - i0`, the same for y with `v' = 1 - v`; texels i0 and i0 + 1 wrapped (repeat: euclidean modulo; clamp: to 0..w-1; mirror: period 2w reflected), weights (1 - f, f), decoded values filtered.
- **Trilinear.** `lod = log2(max(footprint_uv w0, footprint_uv h0, 1e-8))` clamped to the levels, a linear blend of the two bilinear lookups.
- **Colour spaces.** After filtering, srgb and linear multiply rgb by the linear-sRGB-to-ACEScg matrix; acescg and data stay as they are.

Details the definition fixes: mips of 8-bit sRGB rgb are `round(srgb_encode(mean of the decoded values) 255)`; other 8-bit channels take the exact integer mean `(a + b + c + d + 2) / 4`; float levels the plain mean; trilinear blends only when the fraction is above 0; a non-finite uv returns the fallback. Float storage is always linear: 16-bit PNGs become floats, decoded through the sRGB curve when the colour space is srgb; HDR and EXR values are stored as read with NaN and infinities set to 0.

**Decoding.** Every image goes through fsh-io's `decode_image`: PNG (8 and 16 bit, every colour type), JPEG (baseline and progressive, through zune-jpeg; greyscale, YCbCr, RGB, CMYK and YCCK; at most 16384 pixels a side; EXIF orientation ignored), Radiance HDR, and OpenEXR (single-part scanline files with NONE, RLE, ZIPS, ZIP, PIZ or PXR24 compression and HALF, FLOAT or UINT channels; tiled, deep, multi-part, B44 and DWA files are refused). The engine, the window's engine and the checks share this one decoder.

**Loading.** The engine (`fsh_commands::textures`) loads each `RenderTexture` once per path, colour space, file length and modification time; `fshot:` members come from the project, other paths from disk (relative to the document's folder). A missing or undecodable image becomes `None` and its slots sample their fallbacks; the reason is in the command reply's warnings and in `render.status.textures {count, loaded, missing, warnings}`, and the render goes on. The set is handed to the renderer when the list, the folder or a file's size or time changed, at the next refresh or `render.start`; that restarts the picture. Imports embed their images in the project (see [`FILE-FORMAT.md`](FILE-FORMAT.md)); the window uploads chosen images through `POST /api/textures`. Whatever names an image by path (`material.set_slot`, `material.label_add`, `material.label_set`, `texture.add`, and `environment.set` for an HDRI) has it embedded in the project as `fshot:textures/<sha256-32>.<ext>` when the command runs, if it is a PNG, JPEG, HDR or EXR of at most 256 MiB; otherwise the path stays as given. Relative paths start at the document's folder.

**Bent normals.** A normal changed by a program (a normal map, a bump, flakes) can be so steep that the mirror direction falls below the geometric surface, which the BSDF rejects; both tracers bend such a normal just enough that the reflection stays 0.01 above the horizon (after Keller et al. 2017). Normals no program changed are left alone.

**Footprints.** Both tracers carry a ray cone (Ray Tracing Gems, chapter 20) from the camera: the footprint at a hit is the cone's width over `max(abs(cos), 0.05)`, and after a bounce the spread grows by 2 for a diffuse lobe, `2 r^2` for a glossy one of roughness r, and nothing for a delta lobe. Light samples on textured emitters use footprint 0.

**The hit context.** Object position and normal through the instance's inverse; uv sets with one entry per vertex, as stored, up to four; dP/du and dP/dv from uv set 0 (an orthonormal frame around the shading normal when the mapping is missing or degenerate); the mesh tangent made orthogonal to the shading normal, its sign flipped on mirrored instances. The GPU builds the same context; its `atan2` and `acos` are polynomials so projections do not depend on the driver.

## Procedural patterns

`fsh_materials::procedural(kind, output, args)` and its WGSL port `procedural.wgsl` compute the ten patterns. `args[0]` is the coordinate (xyz in metres, footprint in w), then the kind's inputs in the table's order (numbers in x, colours in xyz), then a settings vector (seed, mode 1, mode 2, 0). Hashing is integer pcg3d (Jarzynski and Olano, "Hash Functions for GPU Rendering", JCGT 9(3), 2020) on u32 in both languages, so the integer parts agree bit for bit and floats within 1e-4 (measured at most 5.4e-7 on software Vulkan).

| Kind | Formula |
| --- | --- |
| noise 0 | Perlin's improved noise (SIGGRAPH 2002), fractal with detail + 1 octaves, lacunarity 2, gain = roughness; value `0.5 + 0.5 n`; optional distortion of the position by three noise channels |
| fbm 1 | the same fractal sum with octaves 1 to 16, lacunarity and gain (Musgrave's fBm) |
| voronoi 2 | Worley's cellular basis (SIGGRAPH 1996): one feature point per cell jittered by randomness, the 27 cells around the point, euclidean, manhattan or chebyshev distance, F1, F2 or F2 - F1; colour from the F1 cell's hash; position the F1 point |
| checker 3 | parity of `floor(p scale + 1e-4)` per axis |
| gradient 4 | linear `clamp(x)`, quadratic its square, radial `atan2(y, x) / 2pi + 0.5`, spherical `max(1 - abs(p), 0)`, on raw coordinates |
| wave 5 | bands along x or rings in abs(p), plus fractal distortion and phase, through a sine, saw or triangle profile; period 1 / scale metres |
| brushed 6 | two noise layers stretched along object X (streak length) and squeezed across it (lines per metre) |
| flakes 7 | voronoi cells as flakes, on with probability density, tilted uniformly in solid angle within a cone set by spread; outputs a tangent-space normal, a mask and a normal-map colour |
| wood 8 | rings about object Y at the given rings per metre with a noise-distorted radius, ring profile f^3, grain noise stretched along Y |
| marble 9 | Perlin's 1985 turbulence (five octaves) distorting a vein phase along x, vein `(1 - sin(pi f))^4` |

**Anti-aliasing.** Each kind fades detail finer than the pixel footprint to its mean, by `aa(r) = 1 - smoothstep(0.5, 1, r)` with r the footprint over the feature length: noise octaves fade to 0 (value 0.5), checker and wave to 0.5, voronoi distances to their measured means (euclidean F1 0.4801 at randomness 0 and 0.5205 at 1, for example), flakes to density and an unbent normal, wood rings to 1/4, marble veins to 0.1309. Averaged over a plane, the preset colours are the same near and far (wood 0.400 near, 0.399 at 4 m).

## Labels

A label is an image projected onto the part wearing the material, like a printed decal: `material.labels` lists them, in order, in the part's object space.

| Field | Meaning |
| --- | --- |
| `id`, `name` | an id unique in the material (ids are max + 1), a display name |
| `texture`, `colour_space` | the image (a document texture) and its colour space (else the texture's hint, else srgb) |
| `origin`, `normal`, `up` | the label's centre, the direction it faces and its up direction, in metres in object space |
| `size` | width and height in metres |
| `rotation` | radians about the normal, counter-clockwise seen from the front |
| `depth` | how far through the part the projection reaches, in metres |
| `opacity` | 0 to 1 |
| `two_sided` | also print where the surface faces away from the label (a one-sided label prints only on faces turned towards it) |
| `visible` | hidden labels cost nothing |
| `roughness`, `metalness` | optional: what the printed area's roughness and metalness become |

The frame is right = up x normal (so the image reads unmirrored from the front), rotated about the normal. Labels compile after slots and graph, in list order: each visible label with an image is a `Label` op on the object position and object normal, a `Tex` with clamp wrap, trilinear filter and a transparent fallback (a missing image prints nothing), then `a = alpha * mask * opacity`, `base_color = lerp(base_color, label colour, a)` and, when set, `specular_roughness` and `base_metalness` lerped the same way. Later labels print over earlier ones. A material whose labels are all hidden or without images stays a constant program.

Commands (undoable, merged while a value is dragged): `material.label_add {key, label, index?, path?, colour_space?}` (with `path` the texture is added in the same step; answers the new id), `material.label_set {key, id, label, path?}`, `material.label_remove {key, id}`, `material.label_move {key, id, index}`. Partial labels with unknown fields are refused. `texture.remove` leaves a label without its image. In the window the Labels section of the Material page lists them, edits sizes in millimetres and rotation in degrees, and places a label with Place on Surface (click a point on the part); a label is then moved, scaled and turned by dragging its footprint in the viewport, and an image dropped on a part becomes a label, as [`LABELS.md`](LABELS.md) describes.

## Thin film and dispersion

These two OpenPBR features are per material and constant (programs, textures and labels never change them); both tracers apply them identically.

**Thin film** (`thin_film_weight`, `thin_film_thickness` in micrometres 0 to 10, `thin_film_ior`): a film on the base, below the coat, following Belcour and Barla's Airy reflectance (ACM TOG 36(4), 2017) with three interference orders and their spectral sensitivity fits, unpolarised, converted to ACEScg so that a flat reflectance stays grey, clamped to 0..1. Below 0.03 um the film fades out. Over a dielectric base the reflectance is `lerp(F, Airy, weight)` per channel and transmission is 1 - F, so a thin wall with specular_ior 1 and a film is a soap bubble; over a metal F82 blends with the conductor Airy, the metal's n and k approximated from base and specular colour (Gulbrandsen, JCGT 3(4), 2014). The anodised titanium and pearl paint presets of the library use it.

**Dispersion** (`transmission_dispersion_scale`, `transmission_dispersion_abbe_number`): Abbe number V_d = abbe / scale and a Cauchy law through `specular_ior` at the d line. In RGB mode each path picks one hero channel c from sampler dimension 5 at its first dispersive, transmissive, not thin-walled hit, uses that channel's ior (`n_c = n_d + (n_d - 1) k D_c` with D = (-0.0062823046, 0.5049531, 1.9850688) um^-2 for ACEScg R, G, B, whose representative wavelengths are 588.2, 542.2 and 452.6 nm), and weights its first transmission by 3 on that channel and 0 on the others. A program-driven ior is shifted the same way. A prism therefore shows three images, blue far from red and green. In spectral mode (see [`TRANSPORT.md`](TRANSPORT.md)) the hero is the path's first wavelength and the ior is the Cauchy law at that wavelength (`Optics::wavelength_ior`), and the first transmission keeps the hero alone, so a prism disperses into a continuous spectrum. Not done: dispersion on thin walls, in shadows (shadows through glass stay opaque).

## Media: absorption, volumes, nesting and subsurface

Transparent solids can hold a medium. Set a transmission depth above zero and the transmission colour is no longer painted on the surface: light travelling inside the part fades so that, after travelling that depth, white light has become the transmission colour (Beer-Lambert absorption, as OpenPBR defines it). Thick parts look deeper in colour than thin ones, and the edges of a tinted glass block look darker than its face. A depth of zero keeps the old look: the colour tints the surface once.

| Field | Meaning |
| --- | --- |
| `transmission_depth` | metres of travel after which white light has become the transmission colour; 0 tints the surface once |
| `transmission_scatter` | scattering colour in multiples of one over the depth: 1 scatters about once per depth travelled |
| `transmission_scatter_anisotropy` | -1 to 1; negative scatters backward, positive forward |
| `medium_priority` | whole number; 0 keeps a part out of nesting |
| `subsurface_weight`, `subsurface_color`, `subsurface_radius`, `subsurface_radius_scale` | light wandering inside the part; radius in metres, scale per red, green and blue |
| `subsurface_scatter_anisotropy` | as for transmission |

**Cloudy media.** Transmission scatter makes the medium cloudy. With a white transmission colour and a grey scatter the medium scatters without absorbing, like fog or clean smoke; a coloured scatter keeps only that colour. The Volume type is a ready-made box of fog or smoke: index of refraction 1, so its surface bends nothing and lamps light the inside directly.

**Nesting.** Medium priority sorts transparent solids that overlap, such as a drink in a glass, ice in water or a part sealed in resin. Give the container the higher number and model the inner solid so that it overlaps slightly into the container's wall; where solids overlap, the higher priority owns the space and the lower one's surfaces there are ignored. Light then bends at the true boundary with the index of both materials (glass to water, not glass to air). Priority 0 (the default) keeps a part out of this: its surfaces always meet air.

**Subsurface.** Subsurface weight scatters light inside the part: light enters, wanders and leaves somewhere else, which gives wax, skin, marble, milk and soap their soft glow and lets thin parts shine when lit from behind. Subsurface colour is the colour the part takes on; subsurface radius (in metres) times the radius scale (per red, green and blue) is how far light travels between scattering events, so a larger radius looks more translucent and a larger red scale lets red travel furthest, as in skin. Subsurface scatter anisotropy works as for transmission. The Translucent type starts from a warm wax. A weight between 0 and 1 blends the subsurface glow with the plain diffuse base.

**Subsurface maps.** A texture slot or a graph output can drive the subsurface weight, colour and radius scale, so a skin map can say where light sinks in and how far each colour travels. The walk takes the values of the point where light enters and keeps them until it leaves (the radius and the anisotropy stay per material). A weight map works on a material whose constant weight is 0: the part becomes a subsurface part and only the mapped areas glow. Only the CPU engine follows these maps: a scene with such a material renders on the CPU, with the reason shown (refusal code `material_program`). Fuzz maps (weight, colour, roughness) render on both engines.

**Limits.** Lamps light a cloudy medium directly only through surfaces that do not bend light (the Volume type); behind real glass a medium is lit only by light that finds its way in. Shadows that surfaces cast are still solid where a fog box stands. Both engines render media. The GPU engine follows a light path through at most four overlapping media at once; a scene where more than four transparent or subsurface parts with a depth or a priority overlap renders on the CPU engine, and the reason is shown (refusal code `media_depth`, see [`TRANSPORT.md`](TRANSPORT.md)).

## Rounded edges

CAD models have perfectly sharp edges, and in a render they look fake: real parts are machined, moulded or polished with a small radius that catches the light. **Edge radius** (`edge_radius`, metres; 0, the default, is off) makes the path tracer shade edges and corners as if they were rounded by that radius, without changing the model: near an edge the surface normal turns smoothly from one face to the other, so a thin highlight runs along it. The silhouette stays sharp, so keep the radius small (0.5 to 3 mm for products a few centimetres to a few decimetres across).

**Round into other parts** (`edge_other_parts`, off by default) lets the rounding blend with other parts the camera sees within the radius: on, a seam between two touching parts that wear the material disappears where their faces line up; off, each part rounds only its own edges, so a seam stays a fine groove. Rounding is noisier than flat shading near edges and clears up with more samples; it costs about seven extra rays at every hit on such a material. Every type except fabric and emissive shows both settings. Both fields are left out of the file at their defaults.

Both engines render rounded edges with the same picture. The GPU engine hands a scene to the CPU, with a note, only for rounded edges on a part that a capping cutaway cuts, or that rounds into other parts while some part is capped (refusal code `rounded_edges`; see [`TRANSPORT.md`](TRANSPORT.md)).

## Fibres

Velvet, felt, carpet, peach-skin plastics and fur trims get their look from real fibres. Give a material a fibre density (fibres per square centimetre) on the Generic or Fabric page, or with `material.set_params`, and every part wearing it grows fibres when it renders: thin round strands that taper from root to tip, lit with a hair and fibre model that shows the soft sheen at grazing angles.

| Field | Meaning | Default |
| --- | --- | --- |
| `fibre_density` | fibres per square centimetre of the part as placed (0 to 100000); 0 grows nothing | 0 |
| `fibre_length` | metres | 0.004 |
| `fibre_root_width`, `fibre_tip_width` | diameter in metres at root and tip | 0.0001, 0.00004 |
| `fibre_comb` | lean toward the comb direction, 0 along the surface normal, 1 about 80 degrees | 0 |
| `fibre_comb_direction` | world direction `[x, y, z]` | `[0, -1, 0]` (down) |
| `fibre_randomness` | variation of direction and length | 0.15 |
| `fibre_curl` | winds each fibre in a helix | 0 |
| `fibre_clumping` | gathers tips into tufts | 0 |
| `fibre_own_color`, `fibre_color` | use `fibre_color` instead of the base colour | false, 0.8 grey |
| `fibre_roughness`, `fibre_radial_roughness` | soften the highlight along and around the fibre | 0.3, 0.6 |
| `fibre_seed` | growth seed | 0 |

The fibres take the material's base colour where they grow (textures and part colours included) unless the fibre colour is on. The same seed always grows the same fibres; moving a part keeps its fibres, and they follow it. A scene holds at most two million fibre segments; past that every part's fibres are thinned evenly, and each million segments needs about 80 MB of memory. Since 0.29.0 both engines render fibres; the GPU hands a scene to the CPU (refusal code `fibres`) only when fibres meet cutaways or rounded edges, and a very large fibre set can exceed the device's table binding, which also sends the job to the CPU with the reason. A material with density 0 saves exactly as before.

**Authored strands.** Hair groomed in another app arrives as a strand part: a part whose mesh holds strands (points per strand, a radius per point, optionally a colour and a root uv per point) instead of triangles. It comes from an Alembic file's curves, a USD file's BasisCurves, a live link's `curves` or a GoF entry holding either. Each strand is resampled by length to the same number of segments (one fewer than the longest strand's points, at most 64) and rendered with the same curve primitive and hair and fibre model as grown fibres, its radius following the authored radii. The colour is the material's own fibre colour when that is on, else the strand's colour where it has one (interpolated along it), else the material's base colour; the material's fibre roughness and radial roughness apply. Strands count toward the two million segment cap, beyond which every n-th strand is kept. Strand parts render on both engines (since 0.29.0); the window's raster viewport does not draw them yet.

## Character looks from form3d

Three engine commands dress a character from form3d's look crate, `frg-look` (form3d 0.14.0, fetched by `setup/form3d.py` against `native/form3d.json`). Each is one undo step built from ordinary material commands, and baked maps are kept inside the project.

**Skin from pigment.** `material.skin_from_pigment {key, pigment?, albedo?, reference?, skin?, keep_type?, dry_run?}` runs the spectral pigment model on a pigment state: `melanin` (0 to 0.5), `eumelanin` (its share against pheomelanin, 0 to 1), `epidermis_um` (35 to 160), `hemoglobin` (dermal blood volume, 0.001 to 0.1) and `oxygenation` (0 to 1); absent fields take form3d's defaults and values are clamped into range. The material becomes the Skin type (unless `keep_type`) and gets:

| Field | From |
| --- | --- |
| `base_color` | the pigment's colour under equal energy light, or an authored `albedo` (linear sRGB) carried to the pigment by its per-channel gain from `reference` |
| `subsurface_color`, `subsurface_radius`, `subsurface_radius_scale` | the dermis's six-Gaussian diffusion profile turned into a mean free path per channel; the radius is the largest channel in metres, the scale the channels over it |
| `specular_ior`, `specular_roughness` | the broad skin lobe |
| `coat_weight`, `coat_roughness`, `coat_ior` | the narrow oil lobe (T-zone oil adds to it) |
| `fuzz_weight`, `fuzz_color`, `fuzz_roughness` | peach fuzz |

`skin` takes a whole form3d skin look (regional modifiers, specular, subsurface scale and spread) for clients that already hold one; `dry_run` answers the values and changes nothing.

**Eyes.** `material.eye_from_look {eyeball?, cornea?, look?, size?}` takes a form3d eye look (iris palette position, secondary colour and blend, pattern, limbal ring, pupil dilation, cornea size, sclera tint, vascularity and seed). The eyeball material becomes the Sclera type with the sclera's colour and scattering, and its base colour is a baked map (`size` pixels square, 1024 by default) of the sclera with its vessels, the procedural iris and the pupil, on form3d's front-hemisphere projection: texture radius 0.5 is 90 degrees off the eye's axis, so the eyeball's uvs must follow that convention. The cornea material becomes the clear Cornea type with index 1.376. The recessed iris and its refraction come from the geometry, as with the library's eye presets.

**Makeup.** `material.makeup {part, key?, eye_left, eye_right, up?, nose_tip?, mouth?, mouth_corner?, chin?, layers, size?, uv_set?}` bakes makeup over a face part's material. Positions are in the part's mesh coordinates; the eyes fix a face chart, and the other landmarks fit its features when given. Each layer is a kind (foundation, concealer, blush, contour, highlight, bronzer, eyeshadow, eyeliner, brow_tint, lipstick, lip_gloss) with a colour (linear sRGB), an opacity and optionally its blend, roughness and gloss; its mask is the kind's built-in shape on the chart, faded where the surface turns away from the face. Layers composite in order over the material's base colour, roughness and coat into three maps on the uv set (base colour, roughness, coat weight), which replace those slots. A material that scatters under the surface (Skin) shows its subsurface colour rather than its base colour, so the layers are also baked over the subsurface colour into a fourth map; a subsurface map renders on the CPU engine (the GPU refuses it, as for any subsurface map). Shimmer has no input yet and is left out.

## Toon rendering

Two commands on form3d's toon crate, `frg-toon`, give drawn characters (0.30.0).

**A stylised head.** `toon.head {params?, colour?, eyes?, lit?, name?, position?, parent?}` adds a group with two parts: the skin and neck, and the eyeballs in their almond openings. `params` takes form3d's head parameters (height in metres, about 0.23 for an adult, and width, depth, jaw, chin, cheek, forehead, crown, ears, neck, the eyes, nose and mouth, in head heights); absent fields keep its defaults. The skin wears its colour (linear sRGB) with the painted mouth composited into a map on its uvs; the eyes wear form3d's eye texture for `eyes`, an eye look as for `material.eye_from_look`. By default the head is unlit, as drawn characters are: its materials are Emissive at 100 nits (so a colour reads as itself at exposure 0) and the group is seen by the camera and casts shadows but is hidden from bounce light, so it neither lights nor tints the scene. `lit` gives it matte Generic materials that the scene's light shades instead.

**Outlines.** `toon.outlines {ids?, width?, colour?, crease_deg?, silhouettes?, creases?, boundaries?, borders?, clear?}` finds, for each visible triangle part under `ids` (every one when absent), the edges seen from the active camera: silhouettes (where a front face meets a back face), creases sharper than `crease_deg` (50 degrees) and open edges, only on the visible side. They are chained into polylines, lifted toward the camera by one line width so they sit in front of the surface, and kept as a strand part named Outline under each part, `width` metres wide (1.5 mm by default) in the shared material Toon ink (`colour`, near black). Strand parts render on both engines, so outlines render on the CPU and the GPU. Outlines depend on the view: run the command again after moving the camera (it replaces the parts' outlines in one step), or with `clear` to remove them. Outline parts are seen by the camera only.

Not done: banded (cel) shading of lit surfaces, outlines that follow the camera by themselves during animation, and region borders inside one part (one material per part today).

## Transport groups on the Material page

On the Material page the settings of this chapter sit in collapsible groups instead of the flat list: Medium inside (transmission depth, scatter colour and amount, anisotropy, medium priority), Subsurface scattering, Rounded edges and Fibres. A type shows a group only when it offers at least one of its fields. A group opens by itself when the shown material uses it, and the Volume type's Medium group and the Translucent type's Subsurface group start open; a dot marks a group that is in use. Some fields are edited in friendlier units than the document keeps: edge radius in millimetres (0 to 10), fibre length in millimetres (0 to 50), fibre widths in micrometres, fibre density per square centimetre; transmission scatter is edited as a scatter colour and an amount (its largest channel), and the subsurface radius scale as three numbers.

A small CPU badge marks a group header, and the rows that switch a feature on (edge radius, fibre density, medium priority), when the open scene would render on the CPU because the GPU refuses it. Medium priority and fibre seed are whole numbers, so they appear in their groups but not in the All parameters list. The fibre comb direction is edited as three numbers (X, Y, Z).

## Preview maps for the window

`material.preview_maps {key, size}` (16 to 512, default 128) evaluates a material's program over a 1 m square in the object XY plane facing +Z (pixel (x, y) at uv `((x + 0.5) / size, 1 - (y + 0.5) / size)`, footprint 1 / size) and returns four base64 PNGs: base colour (sRGB-encoded from ACEScg), roughness and metalness (linear grey) and the normal (tangent space, `0.5 + 0.5 n`, OpenGL convention), plus flat `values` and a `constant` flag. The window's Material preview mode samples these by mesh uv0 (see [`VIEWPORT.md`](VIEWPORT.md)), so uv-mapped materials agree in placement with the tracers; projected and procedural materials are approximated by the square.

## Commands

| Command | Kind | What it does |
| --- | --- | --- |
| `material.create {key?, material?, type?, name?}` | document, undoable | a new material, from a type's preset when `type` is given |
| `material.set_type {key, type_id, keep = true}` | document | change the type, keeping or resetting the values |
| `material.set_params {key, values}` | document | change parameters (merges while dragging) |
| `material.set_slot {key, input, slot, path?}` | document | add or change a texture slot (merges while dragging without `path`) |
| `material.clear_slot {key, input}` | document | remove a slot |
| `material.set_graph {key, graph, merge?}` | document | replace or remove the graph; refused with the reason when invalid; `merge` folds consecutive calls into one step |
| `material.get {key}` | read-only | the material as stored, its used texture keys, every document texture reference, and a summary of its program |
| `material.types {}` | read-only | the types and the measured metals |
| `material.node_kinds {}` | read-only | the graph node kinds |
| `material.program {key}` | read-only | the compiled program with a disassembly |
| `material.preview_maps {key, size}` | read-only | the baked preview maps |

Labels add `material.label_add`, `material.label_set`, `material.label_remove`, `material.label_move` (document, undoable) and `material.labels {key}` (read-only: each label with its image path and size in pixels). The window's Material page and graph editor read materials through `material.get`.
