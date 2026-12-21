# The GPU engine

`native/crates/fsh-render-gpu` renders the same picture as the CPU path tracer (`fsh-render-cpu`) on a graphics card, through wgpu 30 compute shaders written in WGSL. This page describes the engine as it is in the repository: its shape, the rule that ties it to the CPU, the buffers it uploads, its shader modules, how it chooses a traversal, when it refuses, and what has and has not run. The rationale behind each part is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under fsh-render-gpu; [`ARCHITECTURE.md`](ARCHITECTURE.md) places the engine in the whole app.

## What has run

The engine has run only on software implementations: Vulkan on lavapipe (Mesa's CPU Vulkan, which also offers ray queries), Vulkan on SwiftShader, OpenGL on llvmpipe, and WebGPU in headless Chromium on SwiftShader. Metal and Direct3D 12 have not been run, and hardware ray queries have not run on ray-tracing hardware. In the browser the full path-tracing kernel has never finished compiling: SwiftShader's shader compiler runs out of memory on it (above 4 GB). Every number on this page comes from those software runs.

## Shape

- **One megakernel.** One invocation is one pixel taking its samples in order (`@workgroup_size(8, 8)`). The host dispatches once per band of rows. Materials are data, parameter records in a buffer, and texture slots, graphs and labels are a material program the kernel interprets from the `tables` buffer, so changing a material never compiles a shader (a scene that starts using programs compiles the interpreter variant once).
- **Two traversal paths behind one interface.** Every module calls `trace_closest(ray, mask) -> TraceHit` and `trace_occluded(ray, mask) -> bool`. The software path walks FormShot's own two-level BVH, flattened from `fsh-accel` into storage buffers; it runs wherever compute runs (Vulkan, Metal, Direct3D 12, OpenGL with compute, WebGPU). The hardware path uses ray queries over acceleration structures built by the driver, where the adapter offers them.
- **Bands.** The film is split into row bands that each fit one storage binding (2048 by 1536 needs two at 128 MiB). Natively a pass is split further into dispatches of about 0.1 s over interleaved rows, checking the cancel flag between them, so no dispatch runs long enough to trip an operating system's GPU watchdog.
- **Readback.** The film holds the same running sums as the CPU's `PixelSums`, followed per pixel by the render pass records when passes are asked for. Develop (exposure, grade, effects, display transform, denoise) runs through `fsh-render-cpu`'s own develop step after a readback; in the window the WebAssembly build runs a WGSL port of that develop on the GPU instead (see [The window's develop](#the-windows-develop)).

## The parity rule

The CPU engine is the specification. The GPU engine uses the same sampler (bit-identical Owen-scrambled Sobol and PCG), the same draw dimensions in the same order (`fsh_render_cpu::spec::DRAW_ORDER`), the same shading model (a port of `fsh-materials` in the same order of operations, with the same energy tables uploaded from `fsh_materials::energy_tables()`), and the same light, environment and emissive selection tables (checked against the CPU's exported tables with 0 mismatches). So the two engines trace the same paths sample for sample, and their pictures agree within tolerance: mean absolute difference of mean scene-linear radiance under 0.005 per channel at equal samples.

Measured at 320 by 240, 16 samples per pixel, against the CPU on 2 threads:

| Scene | Software traversal, lavapipe | Software traversal, llvmpipe GL | Ray queries, lavapipe |
| --- | --- | --- | --- |
| sample (studio, area light, shadow catcher, plastic, gold, glass, coat) | 0.00001 | 0.00001 | 0.000010 |
| emissive (two emissive materials, dim environment) | 0.00003 | 0.00003 | 0.000051 |
| glass (rough, tinted and thin-walled spheres) | 0.00001 | 0.00001 | 0.000011 |
| sky and sun with a thin lens | 0.00000 | 0.00000 | 0.000001 |

Material programs, textures and optics, against the CPU on lavapipe at 320 by 240 and 16 samples: a scene with a uv checker, a normal map with roughness from alpha, box-projected colour and bump and a spherical checker (128 px textures with mips) 0.000083, the same with ray queries and with software traversal; soap bubbles 0.00001; anodised titanium and pearl paints 0.00001; a flint prism and a diamond 0.00000; a rough prism 0.00007. On llvmpipe GL: bubbles 0.00001, the prism 0.00000. Program evaluation alone, compared value by value with the CPU interpreter over 77 programs, agrees within 1.4e-5 except bump through cylindrical and spherical projections, where finite-difference heights make the CPU itself move by more for a one-ulp change of the hit.

Lighting, cameras and passes, against the CPU on lavapipe with software traversal at 320 by 240 and 16 samples (more for depth of field): light spread at 0 degrees 0.000208, every other spread, edge softness, IES and link case 0.000011 or less; the physical sky at turbidity 2 to 9 and sun elevations from -30 to 60 degrees at most 0.00026 (the -30 degree sky byte-identical); every camera projection, aperture shape and anamorphic squeeze under 0.00004 except a 360 degree equisolid fisheye at 0.00021 (the rim of its circle, where asin near 1 magnifies the driver's last bit); every render pass between 0 and 0.000233 (the catcher's shadow at the horizon), Cryptomatte ids and coverage bit-identical. Scenes that use none of these render byte-identically to the previous kernel.

Transport features, against the CPU on lavapipe at equal samples (mean absolute difference of scene-linear float pictures). Media, 160 by 120 at 32 samples with the shadow catcher off: smoke, wax and marble under 0.000001, a glass ball with two nested liquids 0.000008, a white furnace ball 0.000002. With the catcher on, the media reference scenes show 0.0008 to 0.0048 (liquid 0.004787); the residual comes from the empty studio's catcher lying in the plane of the scenes' floor, which makes the CPU and the GPU differ also without any medium (the same scene with depth 0 differs by 0.002790 with the catcher and exactly 0 without). Cutaways 0.000010 (an open box seen through a plane cut with no cap 0.000094), rounded edges 0.000001, both with ray queries and with software traversal. Motion blur: a moving and turning part, a panning camera and both at 0.00001 at 16 samples. Spectral mode: furnace, coloured balls, Kelvin and textured lights and a dispersive lens ball under 0.00001, dispersive glass 0.00022, the physical sky 0.0019 on radiance near 66. Scenes without these features render byte for byte as the previous kernel.

Fibres (0.29.0), llvmpipe through GL at 320 by 240 against the CPU on 2 threads, mean absolute difference per channel (red, green, blue): a fur ball (grown fibres) beside 400 coloured strands, framed wide, 0.00088, 0.00071, 0.00061 at 16 samples and 0.00065, 0.00052, 0.00045 at 64; a close-up of the same 400 strands at 3 mm, 0.0083, 0.0049, 0.0013 at 16 samples (over the 0.005 rule on red) and 0.0048, 0.0028, 0.0008 at 64. Selftest and bench of the sample scene, which has no fibres, are unchanged (0.00001). Unlike the scenes above, fibre paths do not stay identical sample for sample: the GPU intersects segments in f32 where the CPU uses f64, so a ray that grazes one fibre in dense hair can hit its neighbour on the other engine and the paths go apart from there. The difference is noise, not bias (the image means agree to within 0.0001 and the difference falls as samples rise), but a dense hair close-up misses the 0.005 rule at 16 samples on its red channel; the rule is not changed for it.

The residual sits on the horizon rows: last-bit rounding of near-horizontal camera rays, and with ray queries the shadow catcher's grazing occlusion probes. A change to sampling, lights or materials lands on the CPU first and is then ported.

## Bind groups

Twelve bindings in at most three groups. The scene and film groups use exactly 8 storage buffers per stage, the WebGPU default limit; a new kind of data is packed into `tables` or a uniform, never into a new storage binding.

| Group | Binding | WGSL | Element | Holds |
| --- | --- | --- | --- | --- |
| 0 | 0 | `var<uniform> frame: Frame` | 352 B | camera, film, settings, counts, offsets, the render region, the texture directory, the lighting, transport and geometry block offsets and the subsurface walk cap |
| 0 | 1 | `var<uniform> sobol: Sobol` | 8192 B | Sobol direction numbers, 64 dimensions by 32 bits |
| 0 | 2 | `var<storage, read> nodes: array<BvhNode>` | 32 B | top level, then every mesh's nodes |
| 0 | 3 | `var<storage, read> tris: array<Triangle>` | 48 B | object-space corners in leaf order |
| 0 | 4 | `var<storage, read> verts: array<Vertex>` | 16 B | per-vertex attribute slots: authored normals, and uv sets and tangents of meshes that run a material program |
| 0 | 5 | `var<storage, read> instances: array<Instance>` | 128 B | placed instances |
| 0 | 6 | `var<storage, read> materials: array<Material>` | 240 B | surface parameter records with program offsets, thin film, dispersion and the medium block |
| 0 | 7 | `var<storage, read> lights: array<Light>` | 96 B | lamps, sun and the emissive group |
| 0 | 8 | `var<storage, read> tables: array<f32>` | 4 B | environment, BSDF energy, textures, material programs, emissive and lighting tables |
| 1 | 0 | `var<uniform> band: Band` | 64 B in a 256 B slot | the band, the adaptive settings and the pass settings |
| 1 | 1 | `var<storage, read_write> accum: array<AccumPixel>` | 64 B | the band's running sums, `pass_stride` records per pixel |
| 2 | 0 | `var tlas: acceleration_structure` | | ray-query variant only |

Every buffer holds at least one zeroed element. Counts come from the Frame, never from `arrayLength()`, because a buffer can be larger than its contents after a scene shrinks. The host structs in `src/layout.rs` and the WGSL structs in `src/shaders/bindings.wgsl` are compared member by member (name, order, offset, size) by the `validate` feature; change both or neither.

## Struct layouts

Offsets are in bytes; `vec3` fields take 12 bytes and share their 16-byte row with the scalar after them.

**Frame (352).**

| Offset | Fields |
| --- | --- |
| 0 | cam_position, cam_projection (0 perspective, 1 orthographic, 2 shifted perspective, 3 fisheye equidistant, 4 fisheye equisolid, 5 equirectangular, 6 cylindrical) |
| 16 | cam_right, cam_tan_x |
| 32 | cam_up, cam_tan_y |
| 48 | cam_forward, cam_aperture (lens radius, 0 for a pinhole) |
| 64 | cam_focus, cam_half_w, cam_half_h, cam_shift_x |
| 80 | cam_shift_y, cam_aspect, cam_fish_fov (radians), cam_fish_edge (1 for a circular fisheye, else the full-frame edge) |
| 96 | cam_blades (0 for a round aperture), cam_blade_rot (radians), cam_squeeze, emissive (float offset of the emissive block) |
| 112 | width, height, film_w, film_h |
| 128 | seed, max_bounces, max_transmission, roulette_start |
| 144 | indirect_clamp, roughness_floor, filter_kind (0 box, 1 tent, 2 Gaussian), filter_param |
| 160 | background (0 environment, 1 colour, 2 transparent), ground_on, ground_height, ground_reflection |
| 176 | background_colour, ground_material |
| 192 | env_w, env_h, env_total, env_scale |
| 208 | env_cos_r, env_sin_r, env_black, env_pixels |
| 224 | env_func, env_cond, env_marg, light_count |
| 240 | env_prob, lamp_total, instance_count, material_count |
| 256 | top_count, node_count, triangle_count, stack_bound |
| 272 | bsdf_cond, bsdf_cond_avg, bsdf_diel, bsdf_sheen (float offsets into `tables`) |
| 288 | flags (bit 0 BSDF tables present, bit 1 acceleration structure bound, bit 2 adaptive sampling on, bit 3 render region on), revision, samples (`FRAME_SAMPLES_OFFSET` 296), pass_index |
| 304 | region_x0, region_y0, region_x1, region_y1 (film pixels; with flag bit 3, pixels outside return at once) |
| 320 | textures (float offset of the texture directory in `tables`, NONE when the scene samples no texture), lighting (float offset of the lighting block, NONE when the scene's lighting is neutral), walk_steps (the most scattering events of one subsurface walk, from the integrator settings' `max_subsurface_steps`), transport (float offset of the transport block, NONE when nothing moves and spectral mode is off) |
| 336 | geometry (float offset of the geometry block, NONE when the scene has no usable cutaway and no part wearing a rounded material), pad3, pad4, pad5 |

The first 108 bytes (`FRAME_CAMERA_BYTES`, position through cam_squeeze) are the camera block: a camera move writes only those. Camera values are derived exactly as the CPU's `CameraModel` derives them, for every projection; the fisheye mapping travels in the projection code and the crop in cam_fish_edge. A camera ray with tmax -1 marks a pixel outside a circular fisheye, and `path_sample` returns the empty sample before tracing, as the CPU does.

**BvhNode (32).** min (vec3), data, max (vec3), info. `info & 0xff` is the leaf count, 0 for an interior node. Interior: the left child is the next node, the right child is `data`. Mesh leaf: `data` is the first triangle slot (1 to 4 triangles). Top leaf: `data` is the instance index (1 instance). Top-level nodes carry the compressed ray mask in `info >> 8`; a mesh's root node carries the mesh's first triangle slot there. The array holds the top level first (root at 0), then each unique mesh's nodes in first-use order; every index is absolute.

**Triangle (48).** c0, i0, c1, i1, c2, i2: object-space corners with each corner's vertex index within its mesh (for normals, `verts[instance.vertex_base + i]`). With a 16-byte stride, `tris` doubles as the vertex buffer of the ray-query structures.

**Vertex (16).** One attribute slot, `v: vec4`. A mesh owns `stride * vertex_count` slots from its instance's `vertex_base`, vertex i at `vertex_base + i * stride`, and the instance flags say which slots exist, in this order:

| Slot | Present when | Holds |
| --- | --- | --- |
| normal | flag bit 3 (`INST_NORMALS`) | authored normal xyz, 0 |
| uv sets 0 and 1 | uv set count (flags bits 4 to 6) at least 1 | (u0, v0, u1, v1) |
| uv sets 2 and 3 | uv set count at least 3 | (u2, v2, u3, v3) |
| tangent | flag bit 7 (`INST_TANGENTS`) | tangent xyz, handedness sign |

Uvs are packed as the mesh stores them (v up). Uv sets and tangents are packed only for meshes worn by an instance whose material program is not constant, so a scene without programs keeps one slot per vertex with authored normals and none without; a mesh with normals, one uv set and tangents takes three. Meshes with no slots have `vertex_base` NONE and use the geometric normal, as on the CPU.

**Instance (128).**

| Offset | Fields |
| --- | --- |
| 0 | world: three vec4 rows of local to world (w is the translation) |
| 48 | inv: three vec4 rows of world to local |
| 96 | tint (vec3, valid with flag bit 2), material |
| 112 | root (absolute mesh root node, NONE for an empty mesh), vertex_base, mask (camera 1, shadow 2, diffuse 4, glossy 8, transmission 16), flags (bit 0 flips handedness, bit 1 in the top tree, bit 2 has tint, bit 3 authored normals, bits 4 to 6 uv set count 0 to 4, bit 7 tangents) |

**Material (240).** The constant block of the material's compiled program (`program.base`, which for a material without slots, graph or labels equals the sanitized parameters), as the sanitized surface inputs of `fsh-materials`: base colour and weight, specular colour, metalness, transmission colour, diffuse roughness, coat colour, specular weight, fuzz colour, specular roughness, emission (already in scene units), specular ior, anisotropy, transmission weight, coat weight and roughness, coat ior, fuzz weight and roughness, opacity, then thin_walled, eta, program (the float offset in `tables` of the material's encoded program, NONE for a constant or refused program) and flags (bit 0 `MAT_PROGRAM`: run the program), then at 144 to 160 film_weight, film_thickness (micrometres), film_ior and dispersion (the Cauchy slope; 0 for none), written from the material's parameters, never by a program. At 160 to 240 sits the medium block, written from the same parameters as the CPU's `Medium::of` reads them: interior absorption (vec3) and anisotropy, interior scattering (vec3) and the medium's index of refraction, subsurface absorption (vec3) and anisotropy, subsurface scattering (vec3) and mix weight, `medium_flags` (bit 0 closed solid, 1 nests by priority, 2 has an interior medium, 3 the interior scatters, 4 index-matched boundary that shadow rays from inside a medium pass, 5 subsurface walk), `medium_priority` and two pad words. Materials that share one program share one blob. The records are the snapshot's materials, then the default material, then the ground.

**Light (96).** kind (0 rectangle, 1 disc, 2 point, 3 sphere, 4 spot, 5 directional, 6 sun, 7 the emissive group), flags (camera, specular, lights surfaces, shadows, two-sided), prob and cdf (the CPU's selection table), then emission and area, position and radius, u and cos_inner, v and cos_outer, normal and importance. For the sky's sun (kind 6 from the sky environment), `cos_inner` holds the limb-darkening term, the squared sine of the disc's half angle: `lamp_sample` and `lamp_intersect` multiply the sun's radiance by `sun_limb(wi, centre, sin2_half)` (env.wgsl, constants `SUN_LIMB_R/G/B` equal to the CPU's `SUN_LIMB`) when it is above 0. Suns were not using `cos_inner` before, and scene sun lights keep it 0, so their records are unchanged.

**Band (64).** y0, rows, width, first_pixel, row_step, row_phase, then the adaptive settings (warm-up, on, threshold, revive, floor), then `pass_mask` (the `PASS_GROUP_*` bits of the CPU's `PassLayout`, 0 for the beauty alone), `pass_stride` (accumulation records per pixel, 1 for the beauty alone), `ao_distance` (the ambient occlusion ray length, 0 when that pass is not asked) and two pad words.

**AccumPixel (64).** radiance and alpha, albedo and the sum of squared luminance, normal and depth, hit count and sample count: the CPU's `PixelSums`. Two spare words hold the first-hit instance (for picking and region resets) and the retired flag (bit 31) with the traced-ray count. With render passes on, a pixel's record is followed by `pass_stride - 1` more 64-byte records holding the pass floats in the CPU's `PassLayout` (see [Render passes](#render-passes)); every kernel indexes a pixel's beauty at `pixel * max(pass_stride, 1)`.

## The tables buffer

One `array<f32>` holds nine blocks in this order, each found through Frame or material offsets. The media records are not a block of their own: they are the last 80 bytes of each material record. All integers stored in it are exact floats below 2^24.

| Block | Contents |
| --- | --- |
| Environment | pixels (width by height by 3, row 0 at the zenith, before the scale), the luminance function, the row CDFs (width + 1 per row) and the marginal (height + 1) |
| BSDF energy | a 16-word header (magic "FSBT", version 1, dimensions, offsets), then conductor `[32 roughness][32 mu]`, its average `[32]`, dielectric `[2 sides][16 eta][32 roughness][32 mu][reflect, transmit]` and sheen `[16 roughness][32 mu]`: 67,120 floats |
| Textures | at `Frame.textures` = D, offsets inside relative to D: `[N, lut, 0, 0]`; N records `[levels, colour space (0 srgb, 1 linear, 2 acescg, 3 data), storage (0 rgba8, 1 rgbaf32, 2 opaque rgb8), first level record]`; level records `[width, height, texel offset >> 16, texel offset & 0xffff]`; the 256 floats of the sRGB decode table; texels, rgba8 as two floats `r + 256 g` and `b + 256 a`, rgbaf32 as four, and storage 2 (an 8-bit image whose alpha is 255 in every level) as one float `r + 256 g + 65536 b`, which halves the memory of opaque images (three Khronos samples that the 128 MiB binding of lavapipe refused now fit). A missing image, or one whose first level is malformed, has 0 levels and samples the fallback; levels after a malformed one are left out, as on the CPU. The block is the engine's `TextureSet`, in the snapshot's texture order, packed by `texpack.rs` |
| Programs | each non-constant material's `Program::encode_f32()` blob (see [`MATERIALS.md`](MATERIALS.md)), pointed at by its record's `program` |
| Emissive | a header (count and offsets), the triangle CDF, 20-float records (three corners, normal, area, emission, probability, instance, slot, two-sided) and per-instance slot maps |
| Lighting | at `Frame.lighting`, only when the scene's lighting is not neutral; see [The lighting block](#the-lighting-block) |
| Transport | at `Frame.transport`, only when a part or the camera moves within the shutter or spectral mode is on; see [The transport block](#the-transport-block) |
| Geometry | at `Frame.geometry`, only when the scene has a usable cutaway or a part wearing a rounded-edge material; see [The geometry block](#the-geometry-block) |
| Fibres | at `Frame.fibres`, only when the snapshot grows fibres or holds strand parts; see [The fibre block](#the-fibre-block) |

`GpuRenderer::set_textures(Option<TextureSet>)` repacks the texture block and resets the film; a material edit rewrites the program blobs; an environment change moves every later offset and so rewrites the material records; a change in which meshes need uv sets rebuilds geometry. The lighting block is rebuilt on every relight (lights, instances, materials, the snapshot's lighting, `set_ies`, textures).

## The lighting block

`src/lighting.rs` packs the lamp extras (spread, edge softness, IES profiles, light and shadow links) and the environment's pins, finite dome, backplate and background image of [`LIGHTING.md`](LIGHTING.md) after the emissive block. `Frame.lighting` is NONE when `is_neutral`: no lamp has spread, softness, an IES profile or links, and the environment has no pin, dome, backplate or background image. Offsets inside the block are relative to its start L and stored as exact floats.

```
L + 0   header, 8 floats: [version 1, lamp_count, lamp_offset, pin_count, pin_offset, dome_offset, back_offset, mask_words]
lamp records, 16 floats, one per GPU light record (records not from a snapshot light, the sky sun and the emissive group, are zero):
        [flags (1 ies, 2 lit mask, 4 cast mask), spread_exponent, edge_softness, ies_offset,
         ies_rotation, ies_scale, lit_offset, cast_offset, x.x, x.y, x.z, 0, y.x, y.y, y.z, 0]
        ies_scale: 1 (peak), 1 / flux_per_peak (flux) or peak_candela (file), computed on the host
pin records, 20 floats: [direction(3), tangent(3), bitangent(3), disc (0|1), half_w, half_h, softness,
        radiance(3), camera (0|1), 0, 0, 0]
dome, 8 floats (dome_offset 0 = none): [centre(3), radius, projection(3), ground (0|1)]
back, 8 floats (back_offset 0 = none): [backplate texture or -1, fit (0 fill, 1 fit, 2 stretch), backplate intensity,
        background texture or -1, cos(rotation), sin(rotation), background intensity, reflections (0|1)]
IES table at ies_offset: [horizontal (1 or 360), then 361 * horizontal values]
instance masks at lit_offset and cast_offset: mask_words floats, float k holding instances 16k..16k+15 as an integer
        0..65535 (bit j = instance 16k + j), indexed by GPU instance; mask_words = ceil(instance_count / 16)
```

`shaders/lighting.wgsl` holds the accessors (`lt_present`, `lt_lamp`, `lt_lights`, `lt_casts`, `lt_mask_contains`, `lt_ies_rows`, `lt_ies_value`, `lt_pin`, `lt_dome`, `lt_back`; the cast mask field is named `shadow` because `cast` is a WGSL keyword). `lt_present()` is `USE_LIGHTING && frame.lighting != NONE`. lights.wgsl shapes rect and disc lamps (`lt_rect_profile`, `lt_disc_profile`) and evaluates IES profiles with the polynomial `acos_p` and `atan2_p`; integrator.wgsl tests the lit mask on lamp hits and light picks and walks shadow rays of lamps with a cast mask through closest hits in `trace_occluded_linked` (64 layers at most). A block that does not fit the largest storage binding joins the `texture_memory` refusal. Pins, the dome and the pictures are evaluated by `env_extras.wgsl` (`pin_weight`, `pins_radiance`, `dome_lookup`, `env_extras_on`, `env_through_dome`, `env_radiance`, `env_sample_from`, `backplate_position`, `backplate_at`, `equirect_picture`, `seen_environment`); env.wgsl's `env_sample_direction` is split out of `env_sample`, and the host paints pins into the environment table with the CPU's own `paint_pins` (`EnvTables::paint`), so both tracers sample the same table (see LIGHTING.md).

## The transport block

`src/transport.rs` packs what moves and, in spectral mode, the spectral tables, after the lighting block. `Frame.transport` is its float offset T, NONE when no part and no camera moves within the shutter and spectral mode is off. Offsets inside are relative to T.

```
T + 0   header, 4 floats: [version 1, instance map offset, camera keys offset, spectral offset] (0 when absent)
instance map: one float per GPU instance, the offset of its keys (0 for a still instance)
instance keys: [count, then count poses of 16 floats: translation (3), rotation quaternion (4), stretch (9, rows)]
camera keys: [count, then count keys of 8 floats: eye (3), 0, rotation quaternion (4)]
spectral tables (about 1.2 MB, mostly the uplift table), only while spectral mode is on
```

Keys are evenly spaced over the open shutter as the snapshot carries them, and a pose is the CPU's own `fsh_core::Pose`, so the kernel interpolates what the CPU's `MotionPath` interpolates: the segment from the clamped time, translation and stretch linearly, rotation by slerp along the shorter arc. The spectral tables come from the CPU crate's public spectral API (per nanometre from 360 to 830 the matching-function row and the illuminant, and the CPU's own `uplift_table.bin`), so the GPU never re-derives the specification. Constant colours get solved sigmoids on the host per material, shared by equal colours; materials that run a program look each colour up in the uplift table per hit. The block is rebuilt on every relight (lights, materials, instances, environment, the spectral switch or the camera's motion), so in spectral mode an edit uploads about 1.2 MB again.

`Instance` flag bit 8 (`INST_MOVING`) marks a part with motion keys. A path takes its shutter time from sampler dimension 4 (`DIM_TIME`, 0.5 for the picking sample) and every ray of the path, shadow and probe rays included, traces at it; a spectral path takes a hero wavelength from dimension 5. Light that a moving emissive part casts comes from its place at the middle of the shutter, as on the CPU.

**Moving parts and the traversal.** The top level of the BVH is built with boxes that cover each part's whole motion, and the software traversal places each moving instance at the ray's time at its leaf. A ray-query acceleration structure holds one transform per part, so a scene with a moving part always runs the software traversal, also on a device with ray queries (the traversal report gives the reason); a scene where only the camera moves keeps ray queries. A material edit in a moving scene resets the whole film, not a region, because the CPU's `same_layout` rule says the layout changed.

## The geometry block

`src/geo.rs` packs cutaways and rounded edges after the transport block. `Frame.geometry` is its float offset G, NONE when the scene has no usable cutaway (cutaways with a non-finite placement are skipped, as on the CPU) and no part wearing a rounded material. Offsets inside are relative to G.

```
G + 0   header: [version 1, cut_count, cut_offset, instance_offset, edge_offset (0 = none), instance_count, 0, 0]
cut records, 32 floats: [inv rows 0..2 (12), shape (0 plane, 1 box, 2 sphere, 3 cylinder), invert, cap (0 none,
        1 part material, 2 colour), capped_count, size.x|radius, size.y|height, size.z, capped_offset,
        colour rgb, specular_weight, capped bounds min (3), eta, capped bounds max (3), 0]
capped lists: GPU instance indices in snapshot order
instance records, 8 floats per GPU instance: [cut bits 0..15, cut bits 16..31, padded world bounds min (3), max (3)]
edge records, 2 floats per material record (snapshot materials, default, ground): [radius, round into other parts]
```

Which instances are capped follows the CPU's `CutScene::new` exactly: cut by a cutaway whose cap is not none, placed in the accel scene, closed (the CPU's own `is_closed` rule, answers cached per mesh across rebuilds) and not thin-walled. A colour cap shades with the built-in default material record with base colour, specular weight and eta taken from the cutaway's record. Every counted trace in `surface.wgsl` goes through `cut_closest` and `cut_occluded` when the scene has cutaways, so camera, bounce, shadow, catcher, ambient occlusion, centre-pixel and edge-probe rays all see the cut: a removed hit is traced past from its own distance (at most 64 removed surfaces) and the nearest cap in front of the kept hit wins. A cap hit is a hit of the cut part whose slot is `0x40000000 | cut << 1 | flip` (slots from 2^30 are never triangles). The cap search walks the capped instance's own mesh tree in software, so caps work with ray queries too. `edges.wgsl` is a line-by-line port of the CPU's `round_edges`, with the same sampler dimensions and draws.

## The fibre block

`src/fibres.rs` packs grown fibres and authored strands after the geometry block, one layer per instance that carries curves, in the snapshot's fibre order. `Frame.fibres` is its float offset F, NONE without fibres. Every number stored is a count or an index below 2^24 (the kernel derives section offsets from the counts), so a large block never needs offsets past exact floats.

```
F + 0   header: [version 1, layer_count, node_count, slot_count, root_count, point_count, 0, 0]
layers, 20 floats: [GPU instance, root node, first slot, segments per fibre, first root (-1 none), first point (-1 none),
        own colour (0|1), fibre roughness, own colour rgb, radial roughness, world bounds min (3), 0, max (3), 0]
nodes, 8 floats: [min (3), data, max (3), count]; interior data is the right child, a leaf's data its first slot
segments, 8 floats per slot: [p0 (3), r0, p1 (3), r1] in the instance's object space, leaf order
ids, 1 float per slot: the segment's index in its layer (fibre * segments per fibre + k)
roots, 3 floats per fibre: [GPU triangle slot (-1 none), weight of corner 1, weight of corner 2]
colours, 3 floats per point: ACEScg
```

The trees are fsh-accel's own `CurveBvh::from_polylines_with` exported by `gpu_export`, so both engines walk the same tree (one leaf per fibre). `fibres.wgsl` intersects each round segment (a truncated cone) in f32 after moving the origin to the ray's closest approach to the segment's middle, as the CPU does in f64, keeps only entering hits, and reports a hit as slot `0x20000000 | slot` (below the cap slots at 2^30). The counted traces in `surface.wgsl` test the fibres after the triangles with the triangle hit's distance as the limit, as `FibreScene` does. A fibre hit takes the fibre's point, its tangent blended toward the neighbouring segment, its outward normal, the material at its root triangle for grown fibres (through `shade_inputs`) or the instance's inputs for strands, and is shaded by the closure `CL_FIBRE`: a WGSL port of the Chiang, Bitterli, Tappan and Burley fibre BSDF (`FibreBsdf`), with the colour taken from the material's own fibre colour, else the strand colour, else the shaded base colour. The block is rebuilt on every relight; curve trees are kept per fibre set across rebuilds. A tree deeper than the 64-entry stack is refused as `bvh_depth`.

## Render passes

With passes asked for, each pixel's accumulation record is followed by pass records (64 bytes each): light passes take 28 floats, data passes 16 and each Cryptomatte pass 16, laid out by the CPU's `PassLayout` (`fsh_render_cpu::film`), so all 23 passes take 6 records (384 bytes) per pixel instead of 1. The integrator keeps the pass state in private variables and classifies every contribution with the CPU's rules (`lp_put`, `lp_scatter`, `lp_scatter_catcher`); Cryptomatte accumulates on the GPU in 8 slots per pixel; ambient occlusion traces one ray of `Band.ao_distance` per sample; ids are stored as index + 1 and mapped from accelerated instance indices to snapshot ones at readback, and uv is interpolated at readback from stored vertex indices. A film whose pass records would pass the device's buffer limit is refused with the Limit code `pass_memory`, and the job renders on the CPU. `GpuRenderer::set_passes(passes, ao_distance)` reallocates the film and resets; `pass_buffers()` reads the passes back in the CPU's shapes; on WebAssembly `GpuFramebuffer::pass_buffers` does so after `framebuffer_async`. [`OUTPUT.md`](OUTPUT.md) describes the passes themselves.

## The window's develop

The window's WebAssembly viewport develops its film on the GPU (fsh-wasm `present.rs`, `present.wgsl`, `develop.wgsl`, `effects.wgsl`, `look.rs`), in the order of `fsh_render_cpu::develop`: one compute pass resolves each film band (reading the beauty record at `pixel * max(pass_stride, 1)` with fsh-render-gpu's own `Band` and `AccumPixel`, taken from bindings.wgsl at load), then the planned grade, effect and display dispatches, then the existing blit. Its bindings are its own: group 0 holds the look uniform, the picture (rgba8unorm storage), the colour-space constants, a step uniform with a dynamic offset (512-byte stride), two working planes, a temporary, the blur pyramid and the OpenColorIO table; group 1 the film band. Matrices are computed with the CPU's double-precision code, and the 8-bit codes by the CPU quantizer's thresholds searched in the shader, so the encoding never differs. When two planes do not fit the storage binding limit, the effects are skipped for that frame. [`IMAGE.md`](IMAGE.md) describes the develop itself.

## Denoise pipelines

`src/denoise.rs` (`GpuDenoiser`) and `shaders/denoise.wgsl` port fsh-denoise to separate compute pipelines beside the megakernel (entry points `unpack`, `prefilter`, `prepare`, `firefly`, `level`, `refine`, `output`, and `alpha_variance`, `alpha_level`, `alpha_output` for coverage), one bind group layout of a parameter uniform with a dynamic offset and 8 storage bindings (the accumulation buffer read-only, albedo with depth, normal with a surface flag, extras, two ping-pong work planes, light, four atomic words), all in one command buffer, with only 16 bytes per pixel read back. It runs natively only: `GpuRenderer::develop` and `denoised` call `denoise_on_device` first, which declines (and the film is read back and denoised on the CPU) when the film is split into several bands (`denoise::fits`), on WebAssembly, or when the device denoiser fails (`denoise_note` says why). Pipelines are compiled on the first denoised develop. On lavapipe a denoised 16-sample still of the sample scene at 320 by 240 from the GPU renderer differs from the CPU renderer's by at most 1.1e-5 mean absolute at every quality (the engine does not report which side denoised; `denoise_note` is not surfaced in `render.status`).

## Shader modules

Thirty-three WGSL files live in `src/shaders/`, embedded into the binary; the thirty-two of the megakernel (`shaders.rs` `SOURCES`) are assembled by an `#include "file"` preprocessor (include once, `enable` lines hoisted to the top). During development `RendererOptions::shader_dir` loads them from a folder without rebuilding.

| Module | Holds |
| --- | --- |
| `bindings.wgsl` | constants, every struct, groups 0 and 1, run-time infinity and `is_inf_pos` (an infinity test on the bits, so a fast-math compiler cannot fold it), mask and instance helpers |
| `bindings_hw.wgsl` | `enable wgpu_ray_query;` and group 2 |
| `math.wgsl` | pure helpers with no bindings: NaN-safe min, max and clamp, an accurate `sin_cos`, frames, warps, MIS heuristics, ray offset |
| `features.wgsl` | the override constants `USE_LAMPS`, `USE_CATCHER`, `USE_NORMALS`, `USE_PROGRAMS`, `USE_PASSES`, `USE_LIGHTING`, `USE_MEDIA`, `USE_MOTION`, `USE_SPECTRAL`, `USE_CUTAWAYS`, `USE_EDGES`, `USE_FIBRES` |
| `media.wgsl` | the per-path medium stack (four entries), medium draws, transmittance, free-flight sampling, spectral tracking and the Henyey-Greenstein phase function |
| `motion.wgsl` | the path's shutter time, a moving part's pose at that time (`instance_at`), and the camera's pose at that time |
| `spectral.wgsl` | wavelength sampling, the matching functions, the uplift table lookups, blackbody lamps and the conversion of a path's light to ACEScg |
| `cutaway.wgsl` | cutaway shapes, the cut-aware closest-hit and occlusion traces, caps and cap shading |
| `edges.wgsl` | the rounded-edge normals, a port of the CPU's `round_edges` |
| `fibres.wgsl` | the fibre block's accessors, the round segment test, the curve tree walk per layer, fibre hit expansion and the fibre BSDF |
| `sampler.wgsl` | the sampler, bit-identical to `fsh-core` |
| `traverse_common.wgsl` | slab test, watertight triangle test, ray validity, world normal |
| `traverse_sw.wgsl` | the software two-level BVH traversal with an ordered 64-entry stack |
| `traverse_hw.wgsl` | the ray-query traversal |
| `trace.wgsl`, `trace_hw.wgsl` | one-line indirections; the assembler swaps one for the other to make the hardware kernel |
| `camera.wgsl` | pixel filters and the rays of every projection (perspective, orthographic, shifted, two fisheye mappings, equirectangular, cylindrical), the thin lens with round or bladed apertures and the anamorphic squeeze, pixel cones |
| `env.wgsl` | environment evaluation, pdf and sampling; the sun's limb darkening (`sun_limb`) |
| `lighting.wgsl` | accessors of the lighting block: lamp extras, IES rows, instance masks, pins, dome, pictures |
| `env_extras.wgsl` | pins, the finite dome lookup, backplate placement and the background image, and the environment seen by camera rays |
| `surface.wgsl` | ray spawning, hit points, shading normals from the strided vertex slots, `hit_ctx` and `shade_inputs` (the program, then the tint), counted traces |
| `texture.wgsl` | `tex_sample`: the texture directory, nearest, bilinear and trilinear filtering, repeat, clamp and mirror, the sRGB table, primaries to ACEScg |
| `procedural.wgsl` | the ten procedural patterns, with the CPU's integer hashing |
| `program.wgsl` | `HitCtx`, `run_program` over opcodes 0 to 24 (24 is the label projection), polynomial `atan2` and `acos` so projections do not depend on driver precision, `sanitize_inputs` |
| `lights.wgsl` | every lamp kind, emissive triangles, light choice; spread, edge softness and IES lookups |
| `catcher.wgsl` | the shadow catcher's sampler dimensions |
| `bsdf_tables.wgsl`, `bsdf.wgsl` | the energy-table lookups and the layered surface BSDF, with the thin-film Fresnel (`bsdf_add_film`) |
| `integrator.wgsl` | `path_sample`, the port of the CPU's path loop, with ray-cone footprints, the dispersion hero channel, light and shadow link tests and the render pass classifier; under `USE_MEDIA` volume scattering vertices, subsurface walks (each walk step is one iteration of the path loop) and nested dielectrics, and `medium_shadow`, a shadow ray's transmittance through media |
| `kernel.wgsl` | the megakernel entry (about 4,350 lines once assembled for software traversal, 4,268 for ray queries) |
| `adaptive.wgsl` | the adaptive-sampling pass that retires and revives pixels |
| `plumbing.wgsl` | the first placeholder kernel, kept as a minimal smoke test |
| `denoise.wgsl` | not part of the megakernel: the denoiser's own compute entry points (see Denoise pipelines), compiled alone by `denoise.rs` |

The integrator gives every heavy routine (closest-hit trace, occlusion trace, BSDF build, BSDF sample) one call site per loop iteration. Shader compilers that inline every call, SwiftShader among them, otherwise needed more than 5.7 GB to compile the kernel; even so the browser compile still runs out of memory, which is why the window falls back to streamed frames (see [`VIEWPORT.md`](VIEWPORT.md)).

Rules for kernel authors: never write an infinity, a NaN or the largest float as a constant expression (Chromium's compiler folds and rejects them; `f32_inf()` builds infinity at run time), compare against infinity on the bits (`is_inf_pos`), not with `!=` (Metal's fast math may fold that comparison; the traversal misses and the catcher test now do so), test new WGSL in Chromium as well as with naga, and keep the override constants to scene features that a material edit cannot change.

## Specialisation and kernel cache

The twelve override constants switch off the code for fibres (`USE_FIBRES`, on when the scene has a fibre block), lamps, the shadow catcher, authored normals, the material program interpreter (`USE_PROGRAMS`, on when some material record has `MAT_PROGRAM`), render passes (`USE_PASSES`, on when the renderer's pass set is not empty), the lighting block (`USE_LIGHTING`, on when the snapshot has one), media (`USE_MEDIA`, on when a placed part wears a material with a transmission depth, a medium priority or a subsurface weight), motion (`USE_MOTION`, on when a part or the camera moves within the shutter), spectral mode (`USE_SPECTRAL`), cutaways (`USE_CUTAWAYS`) and rounded edges (`USE_EDGES`) when a scene does not need them, so a scene without them runs the earlier arithmetic and renders byte for byte as before; the thin-film code has no constant and is in every kernel. Adaptive sampling is not a constant: the kernel skips retired pixels when the Frame's adaptive flag is set, so switching adaptive sampling on or off never compiles a kernel. The renderer keeps up to four compiled variants. `RendererOptions::features` asks for at least a set of features (`Features::NONE` means exactly the scene's own variant); by default the native renderer builds the scene's variant and the window uses the variant with everything on. A scene change uses the renderer's own variant or a kept one that covers the scene. Natively a missing variant is compiled when the scene changes; on WebAssembly, when no kept kernel covers the scene, the pass returns a shader error before any dispatch instead of drawing a wrong picture, `needs_specialise()` says so, and `specialise_async()` compiles the missing variant (it works on any target). The window does not call it yet. Where the driver offers a pipeline cache (Vulkan yes, OpenGL no) compiled kernels are kept on disk, keyed by adapter, driver, WGSL hash and constants.

## Render region

`GpuRenderer::set_region` takes a rectangle in output pixels (or none) and maps it through the resolution scale onto the film; with the Frame's region flag set, kernel invocations outside it return at once. Samples are kept when a region is set or cleared, the whole picture is still developed, and the statistics (samples, fewest, most, converged fraction) count only the region's pixels, so clearing a region lets adaptive sampling carry on over the rest of the film. The engine's `render.region` takes fractions of the image and keeps the region across device and preview-size changes; the CPU engine has no region pass yet and answers so in `region_note`. On lavapipe at 320x240 a region pass over a sixth of the image took 0.116 s against 1.137 s for the full film, and the pixels inside were bit-identical to a full-film render at the same samples.

**Region resets after an edit.** A different thing from the render region: when a material edit changes only some parts, `GpuRenderer::update_region(snapshot, instances, pad)` applies the new snapshot without a reset and clears only the first-hit rectangle of those instances (padded by 6 pixels), keeping the samples everywhere else, as the CPU engine does; it answers none when only a full reset will do. The engine uses it for every Region-level change, `library.apply` and assigning a new material included. On the product template at 320 by 240, applying a gold preset to one band cleared 5,600 of 76,800 pixels on both engines, the same rectangle, and every changed pixel lay inside it.

**Bent normals.** Like the CPU, the integrator bends a normal that a material program changed just enough that the mirror reflection stays 0.01 above the geometric horizon (`clamp_bent_normal`), so steep normal maps no longer leave black rims on polished metal.

## Traversal choice

`RendererOptions::traversal` is automatic, software or hardware, and the environment variable `FORMSHOT_GPU_TRAVERSAL` (software, hardware or auto) overrides it. Automatic picks ray queries when the device was opened with them, binds a third group with an acceleration structure, and the structures build. Hardware structures are one bottom-level structure per unique mesh, built straight from `tris`, and one top-level instance per placed instance with its world rows, its index as the custom index and its ray mask. After a closest hit the software path's watertight test is re-run on the committed triangle, so hit distances and barycentrics come out bit-identical to the software path. A transform or material change rebuilds only the top level; a changed mesh builds only its own bottom level. A missing feature, a failed build or a kernel that does not compile drops to the software traversal with a one-line reason; traversal never sends a job to the CPU. WebAssembly always uses the software traversal, since WebGPU offers no ray queries.

## Refusals and the fallback ladder

Before anything is uploaded, `Refusals::check` compares the scene with the adapter's limits.

| Kind | Codes | Effect |
| --- | --- | --- |
| Limit | resolution, nodes, triangles, vertices, instances, materials, lights, frame_width, frame_size, bvh_depth, environment_size, texture_memory (the tables block with the textures and the lighting block would pass the largest storage binding; raised at upload or by `set_textures`, which keeps the old pixels), pass_memory (the film's pass records would pass the device's buffer limit; `set_passes` keeps the old passes) | the GPU cannot hold the job; it renders on the CPU |
| Feature | adaptive_bands (adaptive sampling on a film larger than one binding); material_program (a material in use whose program fails its checks, needs more than 32 registers, uses an opcode outside `GPU_OPCODES` or a procedural outside `GPU_PROCEDURALS`, or reads a uv set past 4; such programs are not uploaded); media_depth (more than four parts that push a medium, that is closed solids with a transmission depth or a medium priority and subsurface parts, have world bounds that share a point, so a path could be inside more media than the kernel's stack of four holds); cutaways (more than 32 usable cutaways, or a flat-colour cap on a part whose material has a thin film); rounded_edges (a rounded part that a capping cutaway cuts, or a material that rounds into other parts while some part is capped); caustics (photon caustics are on); fibres (fibres or strands together with a usable cutaway or a rounded-edge material, or more fibre segments or points than the block indexes); vertex_colours (a part's mesh keeps colours that vary across it, which the kernel does not read yet) | the GPU picture would differ from the CPU's; the job renders on the CPU |

The engine session in `fsh-commands` then applies a ladder, and every rung leaves a plain note in `render.status`, in the reply to `render.set_device` and in the command line's output:

1. A refused scene renders on the CPU; the GPU stays selected and takes over again when the scene stops being refused.
2. A device that fails to open, or a renderer that fails to build, is remembered and the CPU takes over.
3. A device lost or an error during a pass ends that pass; the CPU finishes the job in place, and the adapter is listed as unavailable ("failed earlier in this session") so that `gpu` picks the next one.

`FORMSHOT_GPU_FAULT=refuse|open|pass` forces each rung for development, and `FORMSHOT_GPU_FEATURES=allow` lets the GPU draw scenes it lists only Feature refusals for.

## Device selection

`formshot-engine devices` lists `cpu` and one `gpu:<n>` per adapter, with backend, ray-query support and, when unavailable, the reason. `render.set_device` and the command line's `--device` take `cpu`, `gpu` (the preferred adapter: discrete, then integrated, virtual, other and CPU devices, non-OpenGL before OpenGL, ray queries as the tie-break) or `gpu:<n>`. An adapter is refused outright when it lacks compute, offers fewer than 8 storage buffers per stage, fewer than 2 bind groups, uniform bindings under 8192 bytes or workgroups under 8 by 8. Preferences > Rendering stores the choice, and the service applies it whenever an engine session starts.

## Trying it without a graphics card

Developers can run the GPU engine on the CPU through Mesa:

1. Install Mesa's software Vulkan driver, lavapipe (`mesa-vulkan-drivers` on Debian and Ubuntu), and find its ICD file (`lvp_icd.*.json`, usually under `/usr/share/vulkan/icd.d/`).
2. `VK_ICD_FILENAMES=<path to lvp_icd json> ./formshot cli devices` should list a Vulkan adapter with ray queries; without the variable the loader may only find OpenGL through llvmpipe, which also works.
3. `./formshot cli render sample out.png --device gpu --samples 16 --width 320 --height 240` renders on it, and `./formshot cli bench` times every device and prints each one's difference from the CPU picture.

Software Vulkan is slow (a 320 by 240 picture at 16 samples took about 3 s on two cores), and it says nothing about speed on real hardware.
