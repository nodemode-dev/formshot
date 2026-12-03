# The GPU engine

`native/crates/fsh-render-gpu` renders the same picture as the CPU path tracer (`fsh-render-cpu`) on a graphics card, through wgpu 30 compute shaders written in WGSL. This page describes the engine as it is in the repository: its shape, the rule that ties it to the CPU, the buffers it uploads, its shader modules, how it chooses a traversal, when it refuses, and what has and has not run. The rationale behind each part is in [`native/HASHOUT_LOG.md`](../native/HASHOUT_LOG.md) under fsh-render-gpu; [`ARCHITECTURE.md`](ARCHITECTURE.md) places the engine in the whole app.

## What has run

The engine has run only on software implementations: Vulkan on lavapipe (Mesa's CPU Vulkan, which also offers ray queries), Vulkan on SwiftShader, OpenGL on llvmpipe, and WebGPU in headless Chromium on SwiftShader. Metal and Direct3D 12 have not been run, and hardware ray queries have not run on ray-tracing hardware. In the browser the full path-tracing kernel has never finished compiling: SwiftShader's shader compiler runs out of memory on it (above 4 GB). Every number on this page comes from those software runs.

## Shape

- **One megakernel.** One invocation is one pixel taking its samples in order (`@workgroup_size(8, 8)`). The host dispatches once per band of rows. Materials are data, parameter records in a buffer, and texture slots, graphs and labels are a material program the kernel interprets from the `tables` buffer, so changing a material never compiles a shader (a scene that starts using programs compiles the interpreter variant once).
- **Two traversal paths behind one interface.** Every module calls `trace_closest(ray, mask) -> TraceHit` and `trace_occluded(ray, mask) -> bool`. The software path walks FormShot's own two-level BVH, flattened from `fsh-accel` into storage buffers; it runs wherever compute runs (Vulkan, Metal, Direct3D 12, OpenGL with compute, WebGPU). The hardware path uses ray queries over acceleration structures built by the driver, where the adapter offers them.
- **Bands.** The film is split into row bands that each fit one storage binding (2048 by 1536 needs two at 128 MiB). Natively a pass is split further into dispatches of about 0.1 s over interleaved rows, checking the cancel flag between them, so no dispatch runs long enough to trip an operating system's GPU watchdog.
- **Readback.** The film holds the same running sums as the CPU's `PixelSums`. Develop (exposure, tone map, denoise) runs through `fsh-render-cpu`'s own develop step after a readback; in the window the WebAssembly build resolves and tone maps on the GPU instead.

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

The residual sits on the horizon rows: last-bit rounding of near-horizontal camera rays, and with ray queries the shadow catcher's grazing occlusion probes. A change to sampling, lights or materials lands on the CPU first and is then ported.

## Bind groups

Twelve bindings in at most three groups. The scene and film groups use exactly 8 storage buffers per stage, the WebGPU default limit; a new kind of data is packed into `tables` or a uniform, never into a new storage binding.

| Group | Binding | WGSL | Element | Holds |
| --- | --- | --- | --- | --- |
| 0 | 0 | `var<uniform> frame: Frame` | 304 B | camera, film, settings, counts, offsets, the render region and the texture directory offset |
| 0 | 1 | `var<uniform> sobol: Sobol` | 8192 B | Sobol direction numbers, 64 dimensions by 32 bits |
| 0 | 2 | `var<storage, read> nodes: array<BvhNode>` | 32 B | top level, then every mesh's nodes |
| 0 | 3 | `var<storage, read> tris: array<Triangle>` | 48 B | object-space corners in leaf order |
| 0 | 4 | `var<storage, read> verts: array<Vertex>` | 16 B | per-vertex attribute slots: authored normals, and uv sets and tangents of meshes that run a material program |
| 0 | 5 | `var<storage, read> instances: array<Instance>` | 128 B | placed instances |
| 0 | 6 | `var<storage, read> materials: array<Material>` | 160 B | surface parameter records with program offsets, thin film and dispersion |
| 0 | 7 | `var<storage, read> lights: array<Light>` | 96 B | lamps, sun and the emissive group |
| 0 | 8 | `var<storage, read> tables: array<f32>` | 4 B | environment, BSDF energy, textures, material programs and emissive tables |
| 1 | 0 | `var<uniform> band: Band` | 48 B in a 256 B slot | the band and the adaptive settings |
| 1 | 1 | `var<storage, read_write> accum: array<AccumPixel>` | 64 B | the band's running sums |
| 2 | 0 | `var tlas: acceleration_structure` | | ray-query variant only |

Every buffer holds at least one zeroed element. Counts come from the Frame, never from `arrayLength()`, because a buffer can be larger than its contents after a scene shrinks. The host structs in `src/layout.rs` and the WGSL structs in `src/shaders/bindings.wgsl` are compared member by member (name, order, offset, size) by the `validate` feature; change both or neither.

## Struct layouts

Offsets are in bytes; `vec3` fields take 12 bytes and share their 16-byte row with the scalar after them.

**Frame (304).**

| Offset | Fields |
| --- | --- |
| 0 | cam_position, cam_projection (0 perspective, 1 orthographic) |
| 16 | cam_right, cam_tan_x |
| 32 | cam_up, cam_tan_y |
| 48 | cam_forward, cam_aperture (lens radius, 0 for a pinhole) |
| 64 | cam_focus, cam_half_w, cam_half_h, emissive (float offset of the emissive block) |
| 80 | width, height, film_w, film_h |
| 96 | seed, max_bounces, max_transmission, roulette_start |
| 112 | indirect_clamp, roughness_floor, filter_kind (0 box, 1 tent, 2 Gaussian), filter_param |
| 128 | background (0 environment, 1 colour, 2 transparent), ground_on, ground_height, ground_reflection |
| 144 | background_colour, ground_material |
| 160 | env_w, env_h, env_total, env_scale |
| 176 | env_cos_r, env_sin_r, env_black, env_pixels |
| 192 | env_func, env_cond, env_marg, light_count |
| 208 | env_prob, lamp_total, instance_count, material_count |
| 224 | top_count, node_count, triangle_count, stack_bound |
| 240 | bsdf_cond, bsdf_cond_avg, bsdf_diel, bsdf_sheen (float offsets into `tables`) |
| 256 | flags (bit 0 BSDF tables present, bit 1 acceleration structure bound, bit 2 adaptive sampling on, bit 3 render region on), revision, samples, pass_index |
| 272 | region_x0, region_y0, region_x1, region_y1 (film pixels; with flag bit 3, pixels outside return at once) |
| 288 | textures (float offset of the texture directory in `tables`, NONE when the scene samples no texture), pad0, pad1, pad2 |

The first 76 bytes are the camera block: a camera move writes only those. Camera values are derived exactly as the CPU's `CameraModel` derives them.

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

**Material (160).** The constant block of the material's compiled program (`program.base`, which for a material without slots, graph or labels equals the sanitized parameters), as the sanitized surface inputs of `fsh-materials`: base colour and weight, specular colour, metalness, transmission colour, diffuse roughness, coat colour, specular weight, fuzz colour, specular roughness, emission (already in scene units), specular ior, anisotropy, transmission weight, coat weight and roughness, coat ior, fuzz weight and roughness, opacity, then thin_walled, eta, program (the float offset in `tables` of the material's encoded program, NONE for a constant or refused program) and flags (bit 0 `MAT_PROGRAM`: run the program), then at 144 to 160 film_weight, film_thickness (micrometres), film_ior and dispersion (the Cauchy slope; 0 for none), written from the material's parameters, never by a program. Materials that share one program share one blob. The records are the snapshot's materials, then the default material, then the ground.

**Light (96).** kind (0 rectangle, 1 disc, 2 point, 3 sphere, 4 spot, 5 directional, 6 sun, 7 the emissive group), flags (camera, specular, lights surfaces, shadows, two-sided), prob and cdf (the CPU's selection table), then emission and area, position and radius, u and cos_inner, v and cos_outer, normal and importance.

**Band (48).** y0, rows, width, first_pixel, row_step, row_phase, then the adaptive settings: warm-up, on, threshold, revive, floor, and a pad word.

**AccumPixel (64).** radiance and alpha, albedo and the sum of squared luminance, normal and depth, hit count and sample count: the CPU's `PixelSums`. Two spare words hold the first-hit instance (for picking and region resets) and the retired flag (bit 31) with the traced-ray count.

## The tables buffer

One `array<f32>` holds five blocks in this order, each found through Frame or material offsets. All integers stored in it are exact floats below 2^24.

| Block | Contents |
| --- | --- |
| Environment | pixels (width by height by 3, row 0 at the zenith, before the scale), the luminance function, the row CDFs (width + 1 per row) and the marginal (height + 1) |
| BSDF energy | a 16-word header (magic "FSBT", version 1, dimensions, offsets), then conductor `[32 roughness][32 mu]`, its average `[32]`, dielectric `[2 sides][16 eta][32 roughness][32 mu][reflect, transmit]` and sheen `[16 roughness][32 mu]`: 67,120 floats |
| Textures | at `Frame.textures` = D, offsets inside relative to D: `[N, lut, 0, 0]`; N records `[levels, colour space (0 srgb, 1 linear, 2 acescg, 3 data), storage (0 rgba8, 1 rgbaf32, 2 opaque rgb8), first level record]`; level records `[width, height, texel offset >> 16, texel offset & 0xffff]`; the 256 floats of the sRGB decode table; texels, rgba8 as two floats `r + 256 g` and `b + 256 a`, rgbaf32 as four, and storage 2 (an 8-bit image whose alpha is 255 in every level) as one float `r + 256 g + 65536 b`, which halves the memory of opaque images (three Khronos samples that the 128 MiB binding of lavapipe refused now fit). A missing image, or one whose first level is malformed, has 0 levels and samples the fallback; levels after a malformed one are left out, as on the CPU. The block is the engine's `TextureSet`, in the snapshot's texture order, packed by `texpack.rs` |
| Programs | each non-constant material's `Program::encode_f32()` blob (see [`MATERIALS.md`](MATERIALS.md)), pointed at by its record's `program` |
| Emissive | a header (count and offsets), the triangle CDF, 20-float records (three corners, normal, area, emission, probability, instance, slot, two-sided) and per-instance slot maps |

`GpuRenderer::set_textures(Option<TextureSet>)` repacks the texture block and resets the film; a material edit rewrites the program blobs; an environment change moves every later offset and so rewrites the material records; a change in which meshes need uv sets rebuilds geometry.

## Shader modules

Twenty-four WGSL files live in `src/shaders/`, embedded into the binary and assembled by an `#include "file"` preprocessor (include once, `enable` lines hoisted to the top). During development `RendererOptions::shader_dir` loads them from a folder without rebuilding.

| Module | Holds |
| --- | --- |
| `bindings.wgsl` | constants, every struct, groups 0 and 1, run-time infinity, mask and instance helpers |
| `bindings_hw.wgsl` | `enable wgpu_ray_query;` and group 2 |
| `math.wgsl` | pure helpers with no bindings: NaN-safe min, max and clamp, an accurate `sin_cos`, frames, warps, MIS heuristics, ray offset |
| `features.wgsl` | the override constants `USE_LAMPS`, `USE_CATCHER`, `USE_NORMALS`, `USE_PROGRAMS` |
| `sampler.wgsl` | the sampler, bit-identical to `fsh-core` |
| `traverse_common.wgsl` | slab test, watertight triangle test, ray validity, world normal |
| `traverse_sw.wgsl` | the software two-level BVH traversal with an ordered 64-entry stack |
| `traverse_hw.wgsl` | the ray-query traversal |
| `trace.wgsl`, `trace_hw.wgsl` | one-line indirections; the assembler swaps one for the other to make the hardware kernel |
| `camera.wgsl` | pixel filters, pinhole, thin lens and orthographic rays |
| `env.wgsl` | environment evaluation, pdf and sampling |
| `surface.wgsl` | ray spawning, hit points, shading normals from the strided vertex slots, `hit_ctx` and `shade_inputs` (the program, then the tint), counted traces |
| `texture.wgsl` | `tex_sample`: the texture directory, nearest, bilinear and trilinear filtering, repeat, clamp and mirror, the sRGB table, primaries to ACEScg |
| `procedural.wgsl` | the ten procedural patterns, with the CPU's integer hashing |
| `program.wgsl` | `HitCtx`, `run_program` over opcodes 0 to 24 (24 is the label projection), polynomial `atan2` and `acos` so projections do not depend on driver precision, `sanitize_inputs` |
| `lights.wgsl` | every lamp kind, emissive triangles, light choice |
| `catcher.wgsl` | the shadow catcher's sampler dimensions |
| `bsdf_tables.wgsl`, `bsdf.wgsl` | the energy-table lookups and the layered surface BSDF, with the thin-film Fresnel (`bsdf_add_film`) |
| `integrator.wgsl` | `path_sample`, the port of the CPU's path loop, with ray-cone footprints and the dispersion hero channel |
| `kernel.wgsl` | the megakernel entry (about 4,350 lines once assembled for software traversal, 4,268 for ray queries) |
| `adaptive.wgsl` | the adaptive-sampling pass that retires and revives pixels |
| `plumbing.wgsl` | the first placeholder kernel, kept as a minimal smoke test |

The integrator gives every heavy routine (closest-hit trace, occlusion trace, BSDF build, BSDF sample) one call site per loop iteration. Shader compilers that inline every call, SwiftShader among them, otherwise needed more than 5.7 GB to compile the kernel; even so the browser compile still runs out of memory, which is why the window falls back to streamed frames (see [`VIEWPORT.md`](VIEWPORT.md)).

Rules for kernel authors: never write an infinity, a NaN or the largest float as a constant expression (Chromium's compiler folds and rejects them; `f32_inf()` builds infinity at run time), test new WGSL in Chromium as well as with naga, and keep the override constants to scene features that a material edit cannot change.

## Specialisation and kernel cache

The four override constants switch off the code for lamps, the shadow catcher, authored normals and the material program interpreter (`USE_PROGRAMS`, on when some material record has `MAT_PROGRAM`) when a scene does not need it; the thin-film code has no constant and is in every kernel. Adaptive sampling is not a constant: the kernel skips retired pixels when the Frame's adaptive flag is set, so switching adaptive sampling on or off never compiles a kernel. The renderer keeps up to four compiled variants. `RendererOptions::features` asks for at least a set of features (`Features::NONE` means exactly the scene's own variant); by default the native renderer builds the scene's variant and the window uses the variant with everything on. A scene change uses the renderer's own variant or a kept one that covers the scene. Natively a missing variant is compiled when the scene changes; on WebAssembly, when no kept kernel covers the scene, the pass returns a shader error before any dispatch instead of drawing a wrong picture, `needs_specialise()` says so, and `specialise_async()` compiles the missing variant (it works on any target). The window does not call it yet. Where the driver offers a pipeline cache (Vulkan yes, OpenGL no) compiled kernels are kept on disk, keyed by adapter, driver, WGSL hash and constants.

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
| Limit | resolution, nodes, triangles, vertices, instances, materials, lights, frame_width, frame_size, bvh_depth, environment_size, texture_memory (the tables block with the textures would pass the largest storage binding; raised at upload or by `set_textures`, which keeps the old pixels) | the GPU cannot hold the job; it renders on the CPU |
| Feature | adaptive_bands (adaptive sampling on a film larger than one binding); material_program (a material in use whose program fails its checks, needs more than 32 registers, uses an opcode outside `GPU_OPCODES` or a procedural outside `GPU_PROCEDURALS`, or reads a uv set past 4; such programs are not uploaded) | the GPU picture would differ from the CPU's; the job renders on the CPU |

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
