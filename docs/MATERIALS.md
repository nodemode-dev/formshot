# Materials: types, slots, graphs and the material program

This page describes how a FormShot material is stored, how texture slots and node graphs become a small program, and how that program is meant to run in both path tracers. It is the reference for anyone changing a material type, adding a node kind or an opcode, or porting the interpreter. Everything is in scene-linear ACEScg, metres and radians unless a field says otherwise. The code is in `native/crates/fsh-scene` (types, slots, graphs, the compiler, the preview bake) and `native/crates/fsh-materials` (the program, the interpreter, texture pixels, procedurals); the rationale is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under fsh-materials and fsh-scene.

**State in this tree.** Types, slots, graphs, the compiler, the interpreter, the ten procedurals (in Rust and in WGSL), the preview bake and every command below exist and ran. Neither path tracer evaluates material programs yet: both still shade every material from its constant parameters, so slots and graphs show in the window's Material preview mode (through baked maps) but not in rendered pictures. The texture loader that hands decoded images to the samplers is not in the tree either, so the preview bake samples every image as its fallback. `procedural.wgsl` exists but the GPU kernel does not include it yet.

## One surface model, eighteen types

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

Colours are given in linear sRGB and converted with `Rgb::from_linear_srgb`. `fsh_scene::METALS` lists ten measured normal-incidence colours (iron, silver, aluminium, gold, copper, chromium, nickel, titanium, cobalt, platinum; Real-Time Rendering 4th ed. table 9.2) with a white edge tint; the library's metal presets carry more exact F0 and F82 tints computed from measured n and k (see [`LIBRARY.md`](LIBRARY.md)).

The preset graphs: wood uses a wood node (250 rings per metre, light (0.48, 0.30, 0.15) and dark (0.20, 0.10, 0.04)) into base_color; stone a marble node (8 veins per metre, base (0.80, 0.79, 0.76), vein (0.22, 0.22, 0.24)); paint_metallic uses flakes (2000 per metre, density 0.5, spread 0.25) whose mask lerps roughness from 0.35 to 0.12 and metalness from 0.5 to 0.9 and mixes two blues into base_color, and whose colour output goes through a normal_map node into normal. Because paint_metallic's base colour comes from its graph, its page's base colour field changes nothing until the mix node is edited. metal_brushed's `optional_graph` (brushed lines at 1000 per metre and 2 cm streaks into a 3e-5 m bump) is offered, not applied to new materials.

`material.create {type, name?}` starts a material from a type's preset; `material.set_type {key, type_id, keep}` changes the type, keeping the values (`keep: true`, the default) or resetting params and graph to the preset (`keep: false`; slots stay).

## Texture slots

A slot makes a texture drive one material input. Slots are allowed on `base_color`, `specular_roughness`, `base_metalness`, `specular_weight`, `coat_weight`, `coat_roughness`, `emission_color`, `geometry_opacity`, `normal`, `bump` and `displacement`. A slot holds:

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

An unlinked `vector` input of a procedural is the object-space position in metres; of a texture node, its projection. `material.node_kinds` returns this table with every socket and setting; `material.set_graph {key, graph}` replaces a material's graph (or removes it with null) as one undo step.

The flakes `normal` output is in tangent space (a procedural sees no frame); route the `colour` output (a normal-map colour) through a normal_map node, as the paint_metallic preset does. Linking `normal` straight into the material's normal gives a wrong normal.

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

Fields: 0 base_weight, 1 base_color, 2 base_metalness, 3 base_diffuse_roughness, 4 specular_weight, 5 specular_color, 6 specular_roughness, 7 specular_ior, 8 specular_anisotropy, 9 transmission_weight, 10 transmission_color, 11 coat_weight, 12 coat_color, 13 coat_roughness, 14 coat_ior, 15 fuzz_weight, 16 fuzz_color, 17 fuzz_roughness, 18 emission (scene units), 19 opacity, 20 normal, 21 displacement (metres along the normal, stored, not applied per hit).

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

Images the engine is to decode: PNG (8 and 16 bit), JPEG, Radiance HDR and OpenEXR. Imports embed such files in the project (see [`FILE-FORMAT.md`](FILE-FORMAT.md)); the window uploads chosen images through `POST /api/textures`.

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
| `material.set_graph {key, graph}` | document | replace or remove the graph; refused with the reason when invalid |
| `material.types {}` | read-only | the types and the measured metals |
| `material.node_kinds {}` | read-only | the graph node kinds |
| `material.program {key}` | read-only | the compiled program with a disassembly |
| `material.preview_maps {key, size}` | read-only | the baked preview maps |

There is no command that returns one material's full JSON yet; the window's Material page and graph editor read it from the project snapshot (`GET /api/engine/snapshot`).
