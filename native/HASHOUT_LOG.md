# native HASHOUT_LOG

Living log for the Rust engine side, _v0.5.0. Read the map and the TOC first; entries are anchored by file and symbol, and removed code is quoted in full. Entries are appended to their crate's section as each part lands; the GPU engine's entries (fsh-render-gpu, last) carry the buffer layout contract, the WGSL module map and the recipe for running it on software Vulkan, GL and WebGPU, and docs/GPU-ENGINE.md restates them as tables.

## Org-navi-map

```text
native/
  Cargo.toml                              workspace members; fsh-py and fsh-wasm left out of default-members
  Cargo.lock                              shared lock (rayon, serde, serde_json, wgpu 30 with naga, bytemuck, pollster, pyo3, wasm-bindgen and their dependencies)
  crates/fsh-core/src/lib.rs              modules, flat re-exports, ENGINE_VERSION
  crates/fsh-core/src/macros.rs           componentwise!, indexable!, vector_ops! for Vec2/3/4 and Rgb
  crates/fsh-core/src/math.rs             constants, Vec2/3/4, Frame, Quat, Mat4, Transform, ray offset, Ray, Aabb
  crates/fsh-core/src/color.rs            Rgb (ACEScg), matrices, sRGB transfer, hex, blackbody
  crates/fsh-core/src/ids.rs              render_id!, doc_key!, RenderId, DocKey, KeyGen
  crates/fsh-core/src/units.rs            LengthUnit
  crates/fsh-core/src/sampler.rs          hashes, Pcg32, Owen scramble, generated Sobol, dimension layout, PixelSampler
  crates/fsh-core/src/sampling.rs         warps, pdfs, MIS heuristics
  crates/fsh-core/src/error.rs            CoreError, Result
  crates/fsh-accel/src/build.rs           binned SAH builder shared by mesh and top trees, flatten
  crates/fsh-accel/src/tri.rs             RayPre, slab test, watertight triangle test, triangle_area
  crates/fsh-accel/src/mesh.rs            MeshBvh: build, helpers, traversal, Intersector
  crates/fsh-accel/src/scene.rs           masks, Hit, Intersector, Instance, Scene (two levels, refit, rebuild)
  crates/fsh-accel/src/error.rs           AccelError, Result
  crates/fsh-materials/src/inputs.rs      SurfaceInputs and sanitized()
  crates/fsh-materials/src/fresnel.rs     dielectric Fresnel, refract, specular weight to ior, F82-tint conductor
  crates/fsh-materials/src/ggx.rs         anisotropic GGX, Smith, VNDF sampling, reflection and transmission cores
  crates/fsh-materials/src/lobes.rs       EON diffuse, fuzz
  crates/fsh-materials/src/tables.rs      directional-albedo tables built at first use, warm_up
  crates/fsh-materials/src/bsdf.rs        Bsdf, BsdfSample, LobeFlags, ShadingFrame
  crates/fsh-materials/src/program.rs     Program, Instr, Op (25 opcodes with 24 Label), Field (22), NEED_* bits, encode, encode_f32, decode, check, disassemble
  crates/fsh-materials/src/interp.rs      HitContext, Shaded, Program::evaluate, fold (the pure-op evaluator the compiler shares)
  crates/fsh-materials/src/texture.rs     ColourSpace, srgb8_table, TextureSet, TextureImage, TextureLevel, Texels, TextureSampler, NoTextures
  crates/fsh-materials/src/sample.rs      mip builder, impl TextureSampler for TextureSet, wrap_index
  crates/fsh-materials/src/film.rs        Airy thin-film reflectance (Belcour and Barla), s/p Fresnel with phases, Gulbrandsen, FilmLayer
  crates/fsh-materials/src/optics.rs      Optics (film and Cauchy dispersion), dispersion_channel, thin_film_dielectric, thin_film_conductor
  crates/fsh-materials/src/procedural.rs  ProcKind, ProcOutput, procedural(); procedural/common.rs, noise.rs, cells.rs, patterns.rs hold the ten kinds
  crates/fsh-scene/src/error.rs           SceneError with code()
  crates/fsh-scene/src/ser.rs             serde with-helpers for fsh-core types
  crates/fsh-scene/src/mesh.rs            Mesh, validation, compute_normals
  crates/fsh-scene/src/primitives.rs      Primitive: plane, cube, uv_sphere, cylinder
  crates/fsh-scene/src/material.rs        SurfaceParams, Material, TextureRef, TextureRole
  crates/fsh-scene/src/node.rs            Trs, RayVisibility, Light, Cutaway, NodeKind, Node
  crates/fsh-scene/src/settings.rs        Camera, Sky, Environment, Ground, ToneMap, ImageStyle, RenderSettings, DocumentInfo
  crates/fsh-scene/src/document.rs        DocumentData, Document
  crates/fsh-scene/src/tx.rs              Tx, UndoOp, UndoRecord, Document::restore
  crates/fsh-scene/src/command.rs         ChangeLevel, MergeKey, argument structs, commands! table, resolve, apply
  crates/fsh-scene/src/catalogue.rs       catalogue(), catalogue_json(), CommandInfo, schemas
  crates/fsh-scene/src/history.rs         History
  crates/fsh-scene/src/editor.rs          Editor: execute, dispatch, undo, redo, groups, barrier
  crates/fsh-scene/src/selection.rs       Selection, SelectionLevel, SelectMode
  crates/fsh-scene/src/snapshot.rs        RenderSnapshot, flatten, SCENE_UNITS_PER_NIT
  crates/fsh-scene/src/slots.rs           MaterialInput, TextureSlot, MapProjection, UvTransform, CoordSpace, Channel
  crates/fsh-scene/src/graph.rs           MaterialGraph, GraphNode, GraphOp (18 kinds), Link, SocketRef, SocketValue, kind catalogue, validation, order
  crates/fsh-scene/src/types.rs           the 18 material types, ParamSpec, METALS, preset graphs (wood, stone, paint_metallic) and the optional brushed bump
  crates/fsh-scene/src/compile.rs         TextureTable, base_inputs, compile_material (folding, dead code, register allocation)
  crates/fsh-scene/src/labels.rs          Label (projected image labels), frame, consts for opcode 24, validation, the label command arguments
  crates/fsh-scene/src/preview.rs         bake_preview, preview_hit, PreviewMaps for the window's raster material view
  crates/fsh-io/src/                      raw scene, glTF/GLB, OBJ+MTL, STL, PLY readers, clean-up, convert, GLB writer, deflate, PNG, HDR, EXR
  crates/fsh-io/src/zip.rs                in-memory ZIP reader for 3MF packages (stored and deflated, ZIP64 sizes, CRC and bomb checks)
  crates/fsh-io/src/threemf.rs            3MF reader: units, build items, components, materials, colour and texture groups
  crates/fsh-io/src/fbx.rs                FBX reader on ufbx (native only): nodes, meshes, materials, texture slots, embedded images
  crates/fsh-io/src/triangulate.rs        ear clipping in the Newell plane, fan fallback (OBJ and PLY polygons)
  crates/fsh-io/src/tangents.rs           MikkTSpace tangents through bevy_mikktspace
  crates/fsh-io/src/jpeg.rs               read_jpeg on zune-jpeg (baseline and progressive), is_jpeg, JPEG_MAX_SIDE
  crates/fsh-io/src/picture.rs            decode_image, detect_image, DecodedImage, ImagePixels; the OpenEXR reader (NONE, RLE, ZIPS, ZIP, PIZ, PXR24)
  crates/fsh-io/src/watch.rs              Watch (progress, stage, cancel flag) shared by readers, the clean-up, fsh-cad and import jobs
  crates/fsh-io/src/family/               hand-offs from the Form family: app.rs (who wrote a file), gof.rs (GoF folders), maps.rs (FormSurface map names), surface.rs (FormSurface export folders), handoff.rs (inspect and read)
  crates/fsh-cad/src/lib.rs               the CAD crate root: STEP and IGES through FormCAD's kernel worker into a RawScene
  crates/fsh-cad/src/locate.rs, client.rs worker search (env, beside the app, user cache) and the JSON-lines client with kill on cancel and timeout
  crates/fsh-cad/src/mesh.rs, quality.rs  the worker's .mesh tessellation file, quality presets and custom chord and angle
  crates/fsh-cad/src/read.rs, probe.rs    read(): bodies to nodes, colours to materials, shared shapes to instances; probe() without tessellation
  crates/fsh-cad/src/scan.rs, error.rs    STEP and IGES headers, IGES solid colours, STEP face colours read from the file; CadError with code()
  crates/fsh-format/src/                  zip, canonical json, meshbin, version, project save/load, journal, session and recovery, platform (wall clock, process id, file-system guard)
  crates/fsh-format/src/sha256.rs         FIPS 180-4 SHA-256 for texture member names
  crates/fsh-render-cpu/src/              geometry, env, sky, lights, emissive, camera, film, integrator, denoise, develop, renderer, clock, spec (the GPU port's specification)
  crates/fsh-commands/src/                engine session, dispatch, catalogue, alias table, background render, summary, samples, GLB export
  crates/fsh-commands/src/view.rs, meshes.rs  view.pick, view.frame, view.bounds, scene.meshes, scene.mesh_data
  crates/fsh-commands/src/device.rs, gpu.rs   PreviewRenderer, device list and choice, GpuPreview, the fallback ladder
  crates/fsh-commands/src/journal.rs      CrashJournal over fsh-format's Session; clock.rs, the one time source
  crates/fsh-commands/src/textures.rs     texture_image, TextureCache (load, lookup), LoadedTextures, texture_location: snapshot textures to a TextureSet
  crates/fsh-commands/src/ext/mod.rs      ExtCommand, commands(), dispatch(): the command groups added from 0.5.0 on, one module each
  crates/fsh-commands/src/ext/import.rs   import.probe, import.start, import.status, import.cancel, file.reimport, file.import and file.open schemas
  crates/fsh-commands/src/ext/import/     options.rs, run.rs (prepare and apply), probe.rs, jobs.rs, source.rs, reimport.rs, textures.rs (embedding)
  crates/fsh-commands/src/ext/cad.rs      cad.status, scene.retessellate, the CAD branch of file.import and import jobs
  crates/fsh-commands/src/ext/handoff.rs  handoff.inspect, handoff.open
  crates/fsh-commands/src/ext/materials.rs  material.types, material.node_kinds, material.program, material.preview_maps
  crates/fsh-commands/src/ext/library.rs  library.list, get, favorite, recent, apply, save, remove, thumbnail, thumbnails
  crates/fsh-commands/src/ext/library/    locate.rs, preset.rs, store.rs, search.rs, state.rs, ball.rs, thumbs.rs, apply.rs, sha256.rs
  crates/fsh-cli/src/main.rs              formshot-engine: render (--device), info, convert, devices, bench, catalogue, dispatch (--journal), version, help
  crates/fsh-py/src/lib.rs                pyo3 binding fsh_py (python feature, Session(journal=...)), pyproject.toml for maturin
  crates/fsh-wasm/src/lib.rs, session.rs, mirror.rs  wasm-bindgen binding: catalogue, Session, Scene, the service mirror, the host clock
  crates/fsh-wasm/src/viewport.rs, tracer.rs, present.rs, present.wgsl  GpuViewport: GpuRenderer passes, resolve and present to a WebGPU canvas
  crates/fsh-accel/src/gpu.rs             flat export of the two-level BVH for the GPU engine (GpuBvh, gpu_export, gpu_export_top)
  crates/fsh-render-gpu/src/lib.rs        modules, exports, refusals() plan text, available()
  crates/fsh-render-gpu/src/context.rs    GpuContext, ContextOptions, AdapterReport, LimitsReport
  crates/fsh-render-gpu/src/layout.rs     every host struct (Pod), binding numbers, flags, size asserts
  crates/fsh-render-gpu/src/refusals.rs   Refusals::check before upload, Refusals::stack, SizeEstimate
  crates/fsh-render-gpu/src/host.rs       HostScene: snapshot to upload records, no device
  crates/fsh-render-gpu/src/scene.rs      GpuScene: group 0 buffers and partial updates (Changes)
  crates/fsh-render-gpu/src/accum.rs      Accumulator (row bands), GpuFramebuffer, readback
  crates/fsh-render-gpu/src/pipeline.rs   Kernel::build and build_variant, driver pipeline cache, constants
  crates/fsh-render-gpu/src/renderer.rs   GpuRenderer: the driver, Features, time budget, scale, adaptive, readback
  crates/fsh-render-gpu/src/shaders.rs    embedded WGSL table, assemble, assemble_variant, shader_hash
  crates/fsh-render-gpu/src/sky.rs, env.rs, lights.rs, emissive.rs  ports of the CPU's environment, light and emissive tables
  crates/fsh-render-gpu/src/bsdf_tables.rs  BsdfTables: fsh-materials' energy tables packed into `tables`
  crates/fsh-render-gpu/src/hwaccel.rs    HwAccel: BLAS per mesh, TLAS, group 2 (native only)
  crates/fsh-render-gpu/src/traversal.rs  TraversalMode, Traversal, TraversalReport, GpuStats, AccelReport
  crates/fsh-render-gpu/src/validate.rs   naga validation and the layout comparison (feature validate)
  crates/fsh-render-gpu/src/shaders/      24 WGSL modules (see the module map below and docs/GPU-ENGINE.md)
  crates/fsh-render-gpu/src/shaders/procedural.wgsl  the WGSL port of the ten procedural kinds (self-contained)
  crates/fsh-render-gpu/src/shaders/texture.wgsl     tex_sample: the texture directory, nearest, bilinear, trilinear, wraps, sRGB LUT, primaries
  crates/fsh-render-gpu/src/shaders/program.wgsl     HitCtx, run_program: the material program interpreter (opcodes 0 to 24), sanitize_inputs
  crates/fsh-render-gpu/src/texpack.rs    append, block_len: a TextureSet packed into the tables block
  crates/fsh-wasm/src/textures.rs         Ident, TextureStore, SceneTextures, decode, pack and unpack for the window's texture worker
```

## Contents

- [fsh-core](#fsh-core)
- [fsh-accel](#fsh-accel)
- [fsh-materials](#fsh-materials)
- [fsh-scene](#fsh-scene)
- [fsh-io](#fsh-io)
- [fsh-format](#fsh-format)
- [fsh-cad](#fsh-cad)
- [fsh-render-cpu](#fsh-render-cpu)
- [fsh-commands](#fsh-commands)
- [fsh-cli](#fsh-cli)
- [fsh-py](#fsh-py)
- [fsh-wasm](#fsh-wasm)
- [fsh-render-gpu](#fsh-render-gpu)

## fsh-core

### crates/fsh-core/src/math.rs · conventions, Mat4, Transform
- refers-to: crates/fsh-core/src/math.rs :: Mat4, Mat4::inverse, Transform, Transform::look_at, Transform::normal, Transform::aabb
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Right-handed, Y up, metres, radians. `Mat4` is row-major `m[row][col]`, acts on column vectors (`p' = M p`) with translation in column 3; glTF's column-major arrays go through `from_cols_array` and `to_cols_array`. `Mat4::inverse` is the general cofactor inverse computed in f64 and returns `None` when singular or non-finite. `Transform` keeps `m` (local to world) and `inv`; translate, rotate, look_at and from_trs build the inverse analytically. `scale`, `from_trs`, `from_matrix` and `look_at` return `Result` (zero scale, singular matrix, eye equal to target) instead of panicking. `normal` uses the inverse transpose and does not normalise; `ray` keeps the direction unnormalised so `tmin` and `tmax` stay valid; `aabb` uses the per-element min/max method, tight and keeping an empty box empty. `look_at` returns camera to world, looking down local -Z with +Y up, falling back to world Y (or Z) when `up` is parallel to the view. Quaternions are (x, y, z, w), glTF order; `from_euler_xyz` applies X, then Y, then Z about the fixed axes. `Index` on vectors panics out of range (a programmer error, as with arrays); no other public function panics on bad input.

### crates/fsh-core/src/math.rs · ray origin offset, slab test, shading frame
- refers-to: crates/fsh-core/src/math.rs :: offset_ray_origin, Ray::spawn, Ray::spawn_to, Aabb::intersect_slab, Frame::from_normal, equirect_uv_from_dir
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Secondary rays move their origin along the geometric normal, flipped to the side the new direction leaves on, by `1e-6 + max|p_i| / 65536` metres; `spawn_to` gives a unit direction and shortens tmax by the same amount at the target end. If self-intersection shows at large coordinates, raise `RAY_OFFSET_REL`. The slab test widens tmax by `1 + 2*gamma(3)` for conservative hits; a ray lying exactly in a face plane can miss (NaN from 0 * inf), a measure-zero case. The local shading frame has the normal on +Z, built by the branchless method of Duff et al. 2017 (JCGT); checked right-handed, max error 1.9e-7. Lat-long: `u = 0.5 + atan2(x, -z)/2pi`, `v = acos(y)/pi`, so u = 0.5 is world -Z and v = 0 is +Y.

### crates/fsh-core/src/color.rs · Rgb in ACEScg
- refers-to: crates/fsh-core/src/color.rs :: Rgb, LINEAR_SRGB_TO_ACESCG, ACESCG_TO_LINEAR_SRGB, ACESCG_LUMINANCE, Rgb::from_kelvin, planckian_xy
- kind: rationale
- logged: v0.2.0 · 2026-12-02
`Rgb` is scene-linear ACEScg, a type apart from `Vec3`. The matrices were derived in-house from the primaries and white points: sRGB and Rec.709 (IEC 61966-2-1, ITU-R BT.709, D65 0.3127, 0.3290), AP1 (SMPTE ST 2065-1, Academy S-2014-004, ACES white 0.32168, 0.33767), Bradford adaptation from D65 to the ACES white. The forward matrix matches the widely published values; the reverse is its exact inverse, so the round trip is exact to f32 and sRGB white maps to (1, 1, 1). Luminance weights are the Y row of AP1 to XYZ: (0.27223, 0.67408, 0.05369). `from_kelvin` takes xy from the Kim et al. 2002 cubic-spline Planckian locus (clamped to 1667 to 25000 K), goes to XYZ, to linear sRGB without adaptation, then to ACEScg with Bradford, normalised to luminance 1. Because the locus passes slightly off D65, 6504 K gives (1.022, 0.989, 1.030) rather than exact white. Clippy's three "excessive precision" warnings are the published Kim coefficients, kept verbatim.

### crates/fsh-core/src/ids.rs · render ids and document keys
- refers-to: crates/fsh-core/src/ids.rs :: render_id!, doc_key!, RenderId, DocKey, KeyGen
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Render ids (`InstanceId`, `MeshId`, `MaterialId`, `LightId`, `TextureId`) are `#[repr(transparent)] u32` with `INVALID = u32::MAX` as the default. Document keys (`NodeId`, `MeshKey`, `MaterialKey`, `TextureKey`) are u64 with `NONE` as the default, `From<u64>`, Display and FromStr in decimal. The crate is std only, so there is no serde here: fsh-scene serialises keys through `ser::key` and friends. An optional `serde` feature on fsh-core is a possible later change for the lead.

### crates/fsh-core/src/sampler.rs · the deterministic sampler
- refers-to: crates/fsh-core/src/sampler.rs :: PixelSampler, sample_1d, sample_2d, owen_scramble, sobol_raw, warm_up, bounce_dim, Pcg32, hash_u32, hash_u64, hash_bytes
- kind: rationale
- logged: v0.2.0 · 2026-12-02
A pure function of (pixel, sample, dimension, seed). Dimensions 0 to 63 take the Sobol value Owen-scrambled with seed `hash_combine(pixel_seed, dim)`; dimensions 64 and up take a PCG32 seeded from `hash_u64(pixel_seed << 32 | sample)`, advanced by `dim - 64` in O(log) and read once. The Owen scramble reverses bits, applies our own hash (each step lets lower bits affect only higher bits), then reverses again. Sobol direction numbers are generated at first use (`OnceLock`, or `warm_up()`): dimension 0 is van der Corput; the rest use primitive polynomials over GF(2) in Joe and Kuo order, tested for primitivity by the multiplicative order of x; the initial odd `m_k` values are not copied from any table but chosen by a deterministic search (64 PCG-derived candidates per dimension, fewest empty elementary intervals against the 2D partner, then against dimensions 0, 1 and the previous four, over the first 128 unscrambled points). It costs 22 ms in release, about 0.5 s at opt-level 0, once per process. Every dimension is 1D-stratified (all 16-point bins exact across 64 dimensions); 14 of 32 partner pairs are perfect (0,6,2)-nets at 64 points, a limit of low-degree polynomials that more candidates did not improve. Layout: 0-1 pixel jitter, 2-3 lens, 4 time, 5 wavelength; each bounce uses 8 dimensions from `6 + 8*bounce` (0-1 BSDF direction, 2-3 light position, 4 light select, 5 lobe select, 6 roulette, 7 spare); 2D draws start on an even dimension; bounces 0 to 6 stay inside Sobol and bounce 7 crosses into PCG. Hashes: `hash_u32` is the public-domain lowbias32 finaliser, `hash_u64` the splitmix64 finaliser, `hash_bytes` FNV-1a 64; `Pcg32` is O'Neill's XSH RR with jump-ahead (first output for (42, 54) is 2707161783, matching the reference).

### crates/fsh-core · verification
- refers-to: crates/fsh-core :: (crate)
- kind: verification
- logged: v0.2.0 · 2026-12-02
`cargo check -p fsh-core` clean. A throwaway program in /home/claude/targets/core/scratch (outside the repo) printed the sampler values, the stratification counts, identical output across 4 threads, PCG advance equal to stepping, the M times M inverse maximum error (1.2e-7) and the colour round trip. No unit tests, by rule.

## fsh-accel

### crates/fsh-accel/src/tri.rs · watertight triangle test and box test
- refers-to: crates/fsh-accel/src/tri.rs :: RayPre, intersect_triangle, slab test, triangle_area
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Woop, Benthin and Wald, "Watertight Ray/Triangle Intersection", JCGT 2(1), 2013, without backface culling. Per ray: the dominant axis kz, kx and ky (swapped when dir[kz] < 0) and the shear. The shear is stored as three row vectors and each vertex's sheared coordinate is `dot(v - org, row)`; the rows hold only 1, 0 and the shear factor, so this rounds exactly like the paper's `A[kx] - Sx*A[kz]`, and a vertex shared between triangles is evaluated identically, which is what makes the test watertight. Edge functions that come out exactly zero are recomputed in f64, as the paper does. The result is t plus barycentrics `u` (corner 1) and `v` (corner 2). The box test follows Ize 2013, scaling the far value by `1 + 2*gamma(3)`; min and max are compare-and-select (half the instructions of `f32::min`), and NaN from `0 * inf` only widens the interval, so it never causes a false miss.

### crates/fsh-accel/src/build.rs · binned SAH build
- refers-to: crates/fsh-accel/src/build.rs :: Node, PrimRef, build, flatten
- kind: rationale
- logged: v0.2.0 · 2026-12-02
16 bins on all three axes, C_trav = C_isect = 1, costs compared without dividing by the parent area (flat boxes are fine). Leaves only when n <= 4 triangles (or 1 instance) and SAH prefers it. With no SAH split (all centroids equal) or at depth 48, an object-median split ordered by (centroid, id), which bounds depth below 96, the fixed traversal stack. Ranges of 4096 or more split with `rayon::join`; binning and bounds use `par_chunks` above 64k prims. All reductions are integer counts or exact min/max and the partition is a deterministic two-pointer pass, so the tree does not depend on the thread count (checked: a 1-thread build equals a 2-thread build, `MeshBvh: PartialEq`). A temporary boxed tree is flattened depth-first into 32-byte nodes: the left child at i+1, `data` holds the right child (interior, `meta == 0`) or the first slot (leaf, `meta` = count).

### crates/fsh-accel/src/mesh.rs · MeshBvh storage and traversal
- refers-to: crates/fsh-accel/src/mesh.rs :: MeshBvh, MeshBvh::build, skipped_count, closest_hit, occluded
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Valid triangles are copied into leaf order (`[Vec3; 3]`, 36 bytes each) for cache-friendly leaves with no index indirection, plus two maps (slot to source prim and back), so hits speak source triangle indices; about 76 bytes per triangle (15.1 MB for 200k). Out-of-range indices, non-finite corners and zero-area triangles are skipped and counted in `skipped_count()`; an index count not divisible by 3 is an error; empty meshes build to zero nodes. Invalid rays (non-finite, zero direction, NaN or crossed range) never hit. Traversal is iterative with a 96-entry on-stack array of (node, entry t), nearer child first, culling popped entries beyond the closest hit; `occluded` is the same code with a const generic that returns at the first hit. No allocation during queries, no unsafe (bounds checks remain, a small cost).

### crates/fsh-accel/src/scene.rs · two-level scene, refit, normals
- refers-to: crates/fsh-accel/src/scene.rs :: Scene, Instance, Hit, Intersector, refit_instances, rebuild_top, set_instance_mask, hit_point, MASK_CAMERA, MASK_SHADOW
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Instances hold `Arc<MeshBvh>`, a `Transform`, a u32 id and a u32 mask; the top tree has 1-instance leaves and a per-node OR of masks culls subtrees. Rays go to object space by `inv` without renormalising, so t is the same in both spaces. Instances with empty or non-finite world bounds stay in the list but out of the tree. `refit_instances` validates everything first, then walks nodes in reverse (7.6 us for 100 instances), and rebuilds the top tree instead when an instance enters or leaves it (`rebuild_top()` about 125 us for 100). `Hit::ng` is the world geometric normal, normalised, from the object normal by the inverse transpose and negated for handedness-swapping transforms: it always equals normalise((c1 - c0) x (c2 - c0)) and is not flipped toward the ray. Callers rebuild the hit point from the corners (`Scene::hit_point`), not `ray.at(t)`.

### crates/fsh-accel · limits and seams
- refers-to: crates/fsh-accel :: (crate); Cargo.lock
- kind: stub
- logged: v0.2.0 · 2026-12-02
Not done: SIMD or wide (BVH4/8) nodes (the profile shows about 21 interior visits per ray, time split between slab tests and node-fetch latency, so a BVH4 with SIMD box tests is next), spatial splits, motion blur, per-ray stack reuse. Refit keeps the top topology; call `rebuild_top()` after large motions. Adding rayon changed `Cargo.lock` (rayon 1.12, rayon-core, crossbeam-*, either).

### crates/fsh-accel · verification
- refers-to: crates/fsh-accel :: (crate)
- kind: verification
- logged: v0.2.0 · 2026-12-02
`cargo check -p fsh-accel` and clippy clean for the crate. A throwaway release program in /home/claude/targets/accel/scratch on 2 cores, a UV sphere of 200,704 triangles (896 degenerate pole triangles skipped) and 100 randomly rotated and scaled instances, some mirrored, some camera-only: mesh build 132 to 151 ms on 2 threads, 243 to 271 ms on 1, identical outputs, 197,759 nodes, depth 21; top build 0.13 ms; closest_hit 1.63 to 1.68 Mrays/s on 2 threads, 0.84 to 0.89 on one (53% hit); single mesh single thread 1.10 to 1.19 Mrays/s; occluded 1.64 to 1.75 Mrays/s with the same hit count. Against an independent f64 Moller-Trumbore loop over 1000 rays: 0 mismatches in t, instance, prim, id, hit point and normal orientation. 200,000 rays from inside the closed sphere aimed exactly at vertices: 0 leaks. NaN rays, zero directions, empty meshes, bad indices, NaN vertices, empty scenes and NaN transforms behaved as specified with no panics.

### crates/fsh-accel/src/gpu.rs · flat export for the GPU engine
- refers-to: crates/fsh-accel/src/gpu.rs :: Scene::gpu_export, gpu_export_top, GpuBvh, GpuNode, GpuTriangle, GpuInstanceGeometry, GpuMeshRange, gpu_mask24; src/scene.rs :: nodes, masks (pub(crate)); src/mesh.rs :: nodes, tris, prims (pub(crate))
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The GPU engine reads the CPU's own trees, flattened into one node array: `nodes[0 .. top_capacity)` is the top level (root at 0, unused slots zeroed), then each unique mesh's nodes in first-use instance order, every index absolute. A node is 32 bytes (min, data, max, info); `info & 0xff` is the leaf count, top-level nodes carry the compressed mask `mask24(m) = (m & 0x7fffff) | (m >> 23 != 0 ? 1 << 23 : 0)` in `info >> 8`, and since the ray-query work each mesh root carries its first triangle slot there. Triangles are 48 bytes of object-space corners in leaf order with each corner's vertex index within its mesh, and `slot_prims[slot]` maps back to the source triangle for picking and reports. `gpu_export_top` rewrites only the top level, for instance moves. Verified with a Rust port of the specified traversal over 60 instances and 200,000 random rays with 5 mask values: 0 mismatches in t, instance, prim, u and v (19,825 hits) and in occlusion, deterministic export, maximum stack 11 against a reported bound of 23.

## fsh-materials

### crates/fsh-materials/src/bsdf.rs · lobes and their sources
- refers-to: crates/fsh-materials/src/bsdf.rs :: Bsdf, Bsdf::new, eval, sample, pdf, albedo, emission; src/lobes.rs; src/ggx.rs; src/fresnel.rs
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Field meanings follow OpenPBR Surface. Diffuse: EON energy-preserving Oren-Nayar (Portsmouth, Kutz, Hill 2024/2025), Fujii single scatter plus the multiple-scatter term from the closed-form FON albedo, sampled by cosine (the paper's LTC sampler is not implemented). Specular: anisotropic GGX (Walter et al. 2007) with height-correlated Smith G2 = 1/(1+Lo+Li) (Heitz 2014) and visible-normal sampling (Heitz 2018, hemisphere projection). Dielectric Fresnel exact unpolarised. Metal: F82-tint as OpenPBR specifies (after Kutz et al. 2021, Hoffman 2019), F0 = base_weight*base_color, tint = specular_color, scaled by specular_weight, with F_avg = F0 + (1-F0)/21 - b/126 in closed form. Rough transmission: Walter's BTDF with the generalised half vector, laid out as PBRT v4; radiance mode divides by eta^2 and the sample reports `eta`; microfacet TIR during transmission sampling falls back to the mirror direction and the pdf includes that path. Coat: GGX dielectric at coat_ior over the exterior, attenuating below by `1 - w + w*coat_color*(1 - E_coat(mu_o))`, base roughness widened by `(r^4 + 2 rc^4)^(1/4)` mixed by coat weight. Fuzz: Charlie sheen (Estevez and Kulla 2017) with the visibility 1/(4(mu_i+mu_o-mu_i mu_o)) of Neubelt and Pettineo 2013, sampled uniformly; below attenuated by `1 - w*E_sheen(mu_o)`.

### crates/fsh-materials/src/bsdf.rs · layering, lobe selection, delta lobes
- refers-to: crates/fsh-materials/src/bsdf.rs :: Bsdf::sample, LobeFlags, BsdfSample
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Layering, albedo scaling, view only: `fuzz + (1 - fw E_fuzz) * [coat + coatA * (metal*metalness*spec_weight + (1-metalness) * dielectric)]`, with `dielectric = (1-T) * (specR(eta_r) + (1 - E_R(eta_r)) * diffuse) + T * (specR(eta_t) + specT(eta_t)) / (E_R+E_T)`. Attenuations depend only on wo: the white furnace stays exact and reciprocity is approximate. Lobe selection is proportional to luminance(weight times directional albedo at the actual wo) over six lobes, recomputed per call; sampling draws one lobe, then evaluates every non-delta lobe (one-sample MIS over lobes). A lobe is delta when its max alpha < 1e-3; otherwise alpha is floored at 1e-4. Transmission is delta when |eta-1| < 1e-3. For a delta sample `pdf` is the discrete lobe probability, `weight` the throughput, `value = weight * pdf`; never MIS-weight it. specular_weight converts to an effective ior (clamped 1 to 4) driving both Fresnel and refraction. Under a coat the base reflection ior is `specular_ior / mix(exterior, coat_ior, coat_weight)`, inverted when below 1 to avoid a spurious TIR edge; refraction keeps the uncoated ratio. From inside a transmissive solid only the interface lobes are active; volume absorption is the renderer's job. Opaque or thin surfaces seen from behind flip both normals; emission is front only unless thin-walled.

### crates/fsh-materials/src/bsdf.rs · shading-normal safety
- refers-to: crates/fsh-materials/src/bsdf.rs :: ShadingFrame, Bsdf::new, sample
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The shading normal is aligned with the geometric normal, then bent toward wo so `wo·ns >= 0.01`. A lobe contributes only where the geometric side (ng·wi) and the shading side (wi.z) agree with the lobe type, so reflection never reaches below the geometric surface (measured leak 0). Samples landing on the wrong shading side are rejected so the generating density equals the reported pdf; before this fix thin glass was biased by 11%.

### crates/fsh-materials/src/tables.rs · energy compensation tables
- refers-to: crates/fsh-materials/src/tables.rs :: warm_up, conductor E, dielectric E_R and E_T, sheen E
- kind: rationale
- logged: v0.2.0 · 2026-12-02
All computed by our own integration at first use and cached in a `OnceLock`. Metal (Kulla and Conty 2017): E(mu, alpha) and E_avg for GGX with F = 1, 32 roughness by 32 mu at 32x32 VNDF stratified samples, E_avg integrated from the interpolated table so compensation integrates exactly; the added lobe is `F_ms (1-E(mu_o))(1-E(mu_i)) / (pi (1-E_avg))` with `F_ms = F_avg^2 E_avg / (1 - F_avg(1-E_avg))`, sampled by cosine with probability 1 - E(mu_o). Rough dielectric: single-scatter E_R and E_T over 2 sides by 16 eta (x = (eta-1)/(eta+1) in 0 to 0.6) by 32 by 32 at 16x16 samples, lobes divided by E_R + E_T (Turquin 2019 albedo scaling on Kulla-Conty style tables; conserves energy, not reciprocal); built on std scoped threads, identical for any thread count. A 12-step eta grid was faster but put interior glass at 3% error, so 16 stays. Thin walls normalise by the F = 1 albedo. Sheen 16 by 32 at 32x32. Build time 0.32 to 0.8 s in release on the shared 2-core box: call `warm_up()` at engine start. `eval`, `sample`, `pdf`, `albedo` and `emission` never allocate.

### crates/fsh-materials · limits
- refers-to: crates/fsh-materials :: (crate)
- kind: stub
- logged: v0.2.0 · 2026-12-02
Not done: thin film, subsurface, dispersion, coat darkening, measured n,k metals; opacity is only stored (the renderer does stochastic pass-through). Anisotropic metal compensation uses isotropic tables (furnace 0.981 to 1.065 at roughness 1, anisotropy 0.7). Interior furnace 0.983 to 1.018. Thin-walled transmission is one interface mirrored through the surface, not a two-interface slab. Clippy: 4 deliberate `neg_cmp_op_on_partial_ord` (NaN-rejecting comparisons) and 1 `type_complexity`.

### crates/fsh-materials · verification
- refers-to: crates/fsh-materials :: (crate)
- kind: verification
- logged: v0.2.0 · 2026-12-02
Scratch program in /home/claude/targets/materials/scratch (release). White furnace by sampling, 65536 samples over roughness {0, .05, .1, .2, .35, .5, .7, .85, 1} by incidence {0, 20, 40, 60, 70, 80, 85} degrees: plastic 0.9963 to 1.0019, metal 0.9965 to 1.0093, glass 0.9949 to 1.0001, coated plastic 0.9975 to 1.0025, coated metal 0.9919 to 1.0006, thin glass 0.9954 to 1.0096, glass from inside 0.9834 to 1.0178, fuzz over plastic 0.9872 to 1.0049, anisotropic metal 0.9807 to 1.0654. Sample against pdf at 45 degrees, roughness 0.3 and 0.6, 262144 samples against a 1024x2048 sphere grid of eval: mean(value/pdf) within 0.0003 of the eval integral (0.003 for interior glass); eval at each sampled direction reproduced value and pdf with 0 mismatches; the pdf integral was 0.89 to 0.9996, the shortfall being VNDF samples below the horizon, expected for rough GGX. A NaN-laden material gave 0 NaN outputs.

### crates/fsh-materials/src/tables.rs · energy tables exported, serial on wasm32
- refers-to: crates/fsh-materials/src/tables.rs :: energy_tables, EnergyTables, fill_diel, diel_chunk; src/lib.rs :: re-exports
- kind: decision
- logged: v0.3.0 · 2026-12-02
`energy_tables() -> EnergyTables` hands out the dimensions, axes and `&'static` slices of the cached tables so the GPU engine uploads the very same numbers instead of rebuilding or copying them. Layouts, row-major with the last index fastest: cond `[32 rough][32 mu]`, cond_avg `[32]`, diel `[2 side][16 eta][32 rough][32 mu][E_R, E_T]`, sheen `[16 rough][32 mu]`. The dielectric build keeps its scoped threads natively and runs serially on wasm32, where `std::thread::scope` panics. Verified: a program compiling the previous tables.rs beside the new one found all 34,336 values bit-identical (native); clippy on native and wasm32 shows only the warnings that were there before. The wasm32 serial path was compiled; it ran in the browser engine only as part of the WebAssembly package.

### crates/fsh-materials/src/program.rs · the material program and its encoding
- refers-to: src/program.rs :: Program, Instr, Op, Field, Output, Wrap, Filter, REGISTERS, NEED_UV0..NEED_BUMP, Program::encode, encode_f32, decode, check, disassemble, is_constant
- kind: decision
- logged: v0.6.0 · 2026-12-02
Texture slots and material graphs compile to one flat register bytecode that both the CPU interpreter (`Program::evaluate`, called per hit by fsh-render-cpu) and the GPU interpreter (`program.wgsl`) run (this entry was first written before either tracer ran programs; see the fsh-render-cpu and fsh-render-gpu entries of the texture work), rather than to generated shader code: a material edit then never compiles a shader, and the CPU stays the specification. A `Program` holds `base` (the constant `SurfaceInputs`), `code` (instructions `{op, dst, flags, a, b, c}`), a constant pool, an output table applied in order after the code, the registers used (at most 32 vec4), `needs` bits (uv sets 0 to 3, tangent, textures, procedural, normal, bump) and the snapshot texture indices it samples. A constant program (`code` and `outputs` empty) is the zero-cost path: the renderer uses `base` and never calls the interpreter, and `base` equals 0.4.0's per-instance inputs bit for bit. 24 opcodes (Nop, Const, Input, Swizzle, Combine, Add to Pow, Lerp, Clamp, Invert, Luminance, Ramp, Xform2, Project, Tex, TexBox, NormalMap, Bump, Proc) and 22 fields; the table is in docs/MATERIALS.md. `encode()` writes words `0x4d50` magic, version 1, counts, registers, needs, then 4 words per instruction (`op | dst << 8 | flags << 16, a, b, c`, each below 2^24), constants, outputs `field | reg << 8`; `encode_f32()` is the same with every integer stored as an exact float, for the GPU `tables` buffer (the 8-storage-buffer budget is full, so no new binding).

### crates/fsh-materials/src/interp.rs · the interpreter
- refers-to: src/interp.rs :: HitContext, Shaded, Program::evaluate, fold
- kind: decision
- logged: v0.6.0 · 2026-12-02
`Program::evaluate(&HitContext, &dyn TextureSampler) -> Shaded` is a flat loop with no recursion (GPU friendly): registers start at zero, each instruction writes `dst`, then each output writes its field (floats take x, colours xyz, `Normal` xyz normalised with the incoming shading normal when not finite, `Displacement` x), then the inputs are sanitised. Bump is compiled as the height cone emitted three times at offset inputs (`Input` flags >> 4: 0 none, 1 along u, 2 along v) and the Mikkelsen 2010 surface gradient: `eps = clamp(0.5 * footprint, 1e-6, 1e-2)` metres, `dhdu = (h_u - h) / du`, `R1 = cross(dpdv, N)`, `R2 = cross(N, dpdu)`, `n' = normalize(|det| N - sign(det) (dhdu R1 + dhdv R2))`. `fold` is the pure-op evaluator the compiler's constant folding shares, so folded and run values agree exactly. `HitContext::default()` is a flat frame (+Z normal, +X dpdu, +Y dpdv). Displacement is compiled and stored, not applied per hit.

### crates/fsh-materials/src/texture.rs · texture pixels, colour spaces, the sampler seam
- refers-to: src/texture.rs :: ColourSpace, ColourSpace::to_shading, srgb8_table, TextureSet, TextureImage, TextureLevel, Texels, TextureSampler, NoTextures
- kind: decision
- logged: v0.6.0 · 2026-12-02
The pixel types live in fsh-materials (which has no fsh-scene dependency) so both renderers and the preview bake share them: `TextureSet {images: Vec<Option<Arc<TextureImage>>>}` in snapshot order (None samples the fallback), `TextureImage {colour_space, levels}`, `TextureLevel {width, height, texels}`, `Texels::Rgba8` or `RgbaF32`, row 0 at v = 1. `TextureSampler::sample(texture, uv, footprint, wrap, filter, fallback)` is the seam; `NoTextures` returns the fallback and was what `material.preview_maps` passed until the QA pass, which gave the bake the engine's cached `TextureSet` (logged under fsh-commands); both path tracers now sample real images (the `impl TextureSampler for TextureSet` in sample.rs, logged below). Mips, bilinear, nearest and trilinear filtering and the sRGB table are specified once for both engines in docs/MATERIALS.md.

### crates/fsh-materials/src/procedural.rs, procedural/ · the ten procedural kinds
- refers-to: src/procedural.rs :: ProcKind, ProcOutput, procedural; src/procedural/common.rs :: pcg3d, aa; src/procedural/noise.rs; src/procedural/cells.rs; src/procedural/patterns.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
`procedural(kind, output, args)` dispatches to noise 0, fbm 1, voronoi 2, checker 3, gradient 4, wave 5, brushed 6, flakes 7, wood 8, marble 9. `args[0]` is the coordinate (xyz metres, footprint w), then the kind's inputs in table order, then a settings vector (seed, mode 1, mode 2, 0) read at its fixed index; missing arguments read as zero, non-finite inputs as 0, coordinates are clamped to 1e9 before floor. Hashing is integer pcg3d (Jarzynski and Olano, JCGT 9(3), 2020) on u32 in Rust and WGSL alike, so patterns agree bit for bit in their integer parts; unit floats are `(h >> 8) * 2^-24`. Noise is Perlin's improved noise (SIGGRAPH 2002); fbm follows Musgrave; voronoi is Worley's 27-cell search; marble uses Perlin's 1985 turbulence. Anti-aliasing is frequency clamping: `aa(r) = 1 - smoothstep(0.5, 1, r)` with r the footprint over the feature length, each kind fading its detail to its measured mean (for example voronoi euclidean F1 0.4801 at randomness 0, 0.5205 at 1; marble veins 0.1309; wood rings 1/4). Flakes output 0 is a tangent-space normal and output 2 its normal-map colour, because a procedural sees no frame; the presets route the colour through a normal_map node. Formulas per kind are in docs/MATERIALS.md.

### crates/fsh-materials · program and procedural verification
- refers-to: crates/fsh-materials :: (crate)
- kind: verification
- logged: v0.6.0 · 2026-12-02
mat-core's throwaway program (/home/claude/t3/targets/mat-core/check, 40 checks, 0 failures): constant graphs fold into `base`; noise to ramp and bump graphs run; slot uv transform, channel and range and box projection match hand values on a grid; missing images fall back to the constants; bump of a linear height gives the analytic normal (-0.0995, 0, 0.995); a normal map with flip_y matches. Procedurals (/home/claude/t3/targets/procedurals/check): 45 cases (every kind, mode and output) written as panels at four extents and looked at; the same cases run in procedural.wgsl in a wgpu compute shader on lavapipe over 8192 points each, largest difference per kind noise, fbm, voronoi, checker and wood 0, gradient 5.4e-7, marble 2.4e-7, wave 1.2e-7, flakes 8.9e-8, brushed 6.0e-8; preset base colours averaged over 256 by 256 planes the same near and at 4 m (wood 0.400 against 0.399). `cargo clippy -p fsh-materials -p fsh-scene --all-targets -- -D warnings` clean. GPU work ran only on a software driver.

### crates/fsh-materials/src/sample.rs, texture.rs · the texture sampler
- refers-to: src/sample.rs :: impl TextureSampler for TextureSet, wrap_index; src/texture.rs :: TextureImage::from_rgba8, from_rgba16, from_rgba_f32, from_level, build_mips, stores_srgb, sample; TextureLevel::is_valid, texel, half, bilinear, nearest
- kind: decision
- logged: v0.6.0 · 2026-12-02
The sampler of docs/MATERIALS.md, which the GPU's `texture.wgsl` follows exactly. Choices the contract left open: `Rgba8` in srgb decodes rgb through `srgb8_table()` and alpha as i / 255, other spaces i / 255; mips of 8-bit sRGB rgb are `round(srgb_encode(mean of decoded) * 255)`, other 8-bit channels the exact integer mean `(a + b + c + d + 2) / 4` (a float formula rounds x.5 ties differently in f32 and f64), float levels the plain mean; odd sizes follow the contract literally (`w/2` floored, indices clamped); trilinear blends only when the fraction is above 0; a non-finite uv returns the fallback. Float storage is always linear: 16-bit PNGs become floats with `srgb_decode(i / 65535)` on rgb in srgb space, HDR and EXR floats are stored as read with NaN and infinities set to 0 (also when building from any float texels). A cached image without mips gets them when a later user wants trilinear. Verification: 26 hand checks (wraps, orientation, sRGB and primaries, mips, level choice, fallbacks); 800 random lookups against an independent numpy implementation within 1.2e-6 with identical mip bytes; 600 lookups on a texture seeded with NaN and infinities stay finite.

### crates/fsh-materials/src/film.rs, optics.rs, bsdf.rs · thin-film iridescence
- refers-to: src/film.rs :: airy, film_dielectric, film_conductor, gulbrandsen, FilmLayer; src/optics.rs :: Optics, thin_film_dielectric, thin_film_conductor; src/bsdf.rs :: Bsdf::new_optics, Ctx.film_n2
- kind: decision
- logged: v0.6.0 · 2026-12-02
OpenPBR 1.1's `thin_film_*` parameters, which the 0.4.0 BSDF ignored, follow Belcour and Barla (ACM TOG 36(4), 2017): the Airy sum of a film of ior n2 and thickness d (micrometres) over a dielectric or conductor base, three orders with Belcour's Gaussian sensitivity fits per XYZ component (phase folded into the fits; checked against direct integration of the Wyman CMF fit), unpolarised as the mean of s and p, then to ACEScg through rows of the XYZ-to-AP1 matrix (Bradford from equal energy to the ACES white) normalised so a flat reflectance maps to grey, with the DC term added directly and the result clamped to 0..1. Below 0.03 um the film fades to nothing (Belcour's thin limit). In the BSDF the film sits on the base below the coat (medium above = the coat mix); dielectric reflection is `lerp(F, Airy, weight)` per channel for the opaque and transmissive parts and transmission is 1 - F (lossless; a thin wall with specular_ior 1 is a soap bubble); metals blend F82 with the conductor Airy, the metal's n and k from Gulbrandsen with r = base colour and g = specular colour (an approximation OpenPBR suggests). Lobe albedos use the film at the exact angle for delta lobes and the F = 1 GGX table times the mean film change over four fixed visible-normal samples for rough ones. Optics are per material and constant: programs and textures never change them; `Bsdf::new` is unchanged (film inert), `Bsdf::new_optics` adds it. Verification: against an f64 spectral reference (exact per-wavelength Airy, 0.5 nm), dielectric bases mean 0.0030 per channel (max 0.117 at grazing), conductor bases mean 0.0118; the film Fresnel never exceeds 1 over 0 to 10 um; sampled white furnace 0.986 to 1.008 over seven angles for bubbles, filmed glass, metal, plastic and pearl; anodised titanium thicknesses give bronze, violet, blue, light blue, gold and magenta as the library names them.

### crates/fsh-materials/src/optics.rs · dispersion as one hero channel
- refers-to: src/optics.rs :: Optics::new, Optics::channel_ior, is_dispersive, dispersion_channel, ABBE_SPAN, CHANNEL_WAVELENGTHS, CHANNEL_DISPERSION
- kind: decision
- logged: v0.6.0 · 2026-12-02
OpenPBR 1.1: V_d = abbe / scale, a Cauchy law through n_d with that Abbe number, stored as the slope k = scale / (abbe (lambda_F^-2 - lambda_C^-2)), so `n_c = n_d + (n_d - 1) k D_c` with D_c = lambda_c^-2 - lambda_d^-2 = (-0.0062823046, 0.5049531, 1.9850688) um^-2 for ACEScg R, G, B. The channel wavelengths (588.2, 542.2, 452.6 nm) are those whose Cauchy ior equals each channel's sensitivity-weighted mean ior, the first-order exact choice; red sits near the d line and close to green, blue far away, so a prism shows three slit images. The renderer (both tracers, identically) picks c = floor(3u) from sampler dimension 5 (`DIM_WAVELENGTH`, reserved by fsh-core and unused until now, so no other draw moves) at a dispersive, transmissive, not thin-walled hit, sets specular_ior to n_c, and the first transmission sample multiplies the throughput by 3 on channel c and 0 elsewhere; next-event estimation before that point takes the same weight. Diamond (n_d 2.4175, V 55.3) gives 2.41742, 2.42428, 2.44415. Not done: dispersion inside a channel, on thin walls, in the catcher mirror, transparent shadows through dispersive glass.

## fsh-scene

### crates/fsh-scene/src/command.rs · ids and resolve
- refers-to: crates/fsh-scene/src/command.rs :: Command::resolve, commands!; src/document.rs :: DocumentData::next_key
- kind: rationale
- logged: v0.2.0 · 2026-12-02
One monotonic counter (`next_key`, saved in the JSON) serves nodes, meshes, materials and textures, as fsh-core's `KeyGen` intends, and is never rewound. `resolve` runs once inside `Editor::execute`, filling absent ids; history stores the resolved command, so redo recreates the same ids. A caller-supplied id must be fresh (non-zero, at least `next_key`, unused) or the result is `KeyNotFresh`. `scene.import` always remaps payload keys to fresh document keys, so importers can number 1..n and may also name existing document meshes or materials. `scene.duplicate` stores `new_ids` in pre-order. Commands come from one `commands!` table of name, highest level and description.

### crates/fsh-scene/src/command.rs · partial updates
- refers-to: crates/fsh-scene/src/command.rs :: PatchNode, PatchBlock, MaterialSetParams, CameraSet, merge
- kind: rationale
- logged: v0.2.0 · 2026-12-02
`scene.set_light`, `scene.set_cutaway`, `material.set_params`, `camera.set`, `environment.set`, `ground.set`, `image.set_style`, `render.set_settings` and `document.set_info` take `values`, a partial JSON object deep-merged onto the current block. When a tagged sub-object (`kind`, `mode` or `type`) changes variant it is replaced, not merged. Resolve stores the full merged block, so redo, merge and journal replay are exact; Rust callers may pass a whole serialised block.

### crates/fsh-scene/src/tx.rs, src/history.rs · undo, merge, groups
- refers-to: crates/fsh-scene/src/tx.rs :: Tx, UndoOp, UndoRecord, Document::restore; src/history.rs :: History; src/editor.rs :: Editor::undo, redo, begin_group, end_group, abandon_group, barrier
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Undo data sits beside the command (`Step { command, undo, level }`): the old value of each touched node, mesh, material or texture on first touch, plus whole small blocks (roots, cameras, environment). Undo restores them; redo re-applies the resolved command and records afresh. A command failing halfway is rolled back from its partial record. A command with a merge key (transform, light, cutaway and pivot by node; material params by key; camera by index; environment, ground, image, render) merges into the previous entry while the chain is open, keeping the earliest undo record and the latest command; `barrier()`, undo, redo, groups and any non-merging command close the chain. `begin_group` nests by counting and commits one entry when the outermost ends (truncating redo then); `abandon_group` reverts the steps since the innermost begin; undo and redo are refused while a group is open (`GroupOpen`). History limit 1000.

### crates/fsh-scene/src/command.rs · change levels and locks
- refers-to: crates/fsh-scene/src/command.rs :: ChangeLevel, apply; src/editor.rs :: Outcome
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The catalogue lists the highest level a command can produce; `Outcome.level` is the actual one (for example `camera.set` on an inactive camera, `render.set_settings` changing only samples or denoise, `material.set_params` on an unused material and `scene.set_light` on a hidden light are all None). A locked node or any descendant refuses transform, remove, reparent at either end, ray flags, part colour, pivot, light, cutaway, material assign and new children; rename, metadata, visibility and lock still work so it can be renamed and unlocked.

### crates/fsh-scene/src/node.rs · transforms and photometry
- refers-to: crates/fsh-scene/src/node.rs :: Trs, Trs::from_matrix, Light, LightShape, PowerUnit; src/snapshot.rs :: SCENE_UNITS_PER_NIT
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The local transform is an editable `Trs` (translation times rotation times scale). The pivot is gizmo data only. `scene.reparent` keeps the world placement by default by decomposing the matrix: shear is dropped and a negative determinant goes into scale z. Lights and cutaways point along local -Z, as the camera. Snapshot emission is colour normalised to luminance 1, times the photometric amount, times `SCENE_UNITS_PER_NIT` (0.01, so 1 scene unit = 100 nits). The amount is radiance in nits for rect and disc, intensity in cd for sphere and spot, illuminance in lux for the sun. Conversions: area lm to nits = phi/(pi A) (A doubled when two-sided); area cd to nits = I/A; point lm to cd = phi/4pi; spot lm to cd = phi/(2pi(1 - cos outer)); point or spot in nits = L pi r^2 (radius 0 reads the value as cd); sun in nits = L times the disc's solid angle, any other unit on a sun reads as lux. Material `emission_luminance` (nits) and the sky are to be scaled by the same constant in the renderer.

### crates/fsh-scene/src/snapshot.rs · flatten
- refers-to: crates/fsh-scene/src/snapshot.rs :: flatten, RenderSnapshot, Instance, RenderLight, RenderCamera, RenderCutaway
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Meshes are the document's own `Arc`s, so identity holds across flattens while a mesh is unchanged (a redo of `scene.add_primitive` rebuilds its mesh as a new Arc). Only meshes used by visible instances, with triangles, are emitted, in key order. Materials are every document material in key order, then the default at `default_material`. Hidden subtrees are skipped (hidden lights are off); ray masks AND down the tree. A cutaway's `instances` lists the cut instance indices (empty means all), and a cutaway whose targets have no visible instances is dropped. The camera resolves with look_at (falling back to a translation if eye equals target), sensor height = width / aspect.

### crates/fsh-scene/src/document.rs · serde and validation
- refers-to: crates/fsh-scene/src/document.rs :: Document::from_data, from_json, to_json; src/ser.rs
- kind: rationale
- logged: v0.2.0 · 2026-12-02
BTreeMap everywhere (serde_json is used without `preserve_order`, so `Value` maps are BTreeMaps too); no HashMap, so output order is stable. Mesh arrays are flat number lists; `Mesh` equality ignores cached bounds. Deserialising validates the tree (every root and child exists, parent links match, no node listed twice or unreachable, part references resolve, every block validates), recomputes mesh bounds, adds a default camera if the list is empty, clamps the active index and moves `next_key` past every stored key. The default display unit is metres; `units.set_display` changes only how lengths are shown.

### crates/fsh-scene · stubs and limits
- refers-to: crates/fsh-scene :: (crate); Cargo.lock
- kind: stub
- logged: v0.2.0 · 2026-12-02
Not implemented: unit rescale, model sets, multi-materials, studios, measurements, texture slots inside `SurfaceParams` (a material lists texture keys and each texture has a role). Cutaway targets are not cleaned when a target node is removed; flatten ignores unknown targets. `Mesh::triangle(t)` out of range is a programmer error. `cargo fetch` for serde and serde_json wrote `native/Cargo.lock`.

### crates/fsh-scene · verification
- refers-to: crates/fsh-scene :: (crate)
- kind: verification
- logged: v0.2.0 · 2026-12-02
`cargo check -p fsh-scene` clean; clippy reports nothing in this crate. The scratch program /home/claude/targets/scene/scratch built a document through `Editor::dispatch` only, undid everything, redid everything, round-tripped the JSON and every journalled command, and flattened: `commands=39 journal=24 depth=19 undos=19 nodes_after_undo=0 redos=19 redo_identical=true json_roundtrip=true cmd_roundtrip=true | snapshot: meshes=4 instances=8 materials=4 lights=1 cutaways=1 tris=9049 | catalogue=39 schema_bytes=38980 | mesh_arc_shared=true | changes=63 dirty=true`, with the expected refusals (locked node, specular_ior 0.5 out of 1..4, unknown command `scene.fly`). Three `material.set_params` calls merged as false, true, true. After reparenting under a part at y=0.25 the local translation was y=-0.25 and the world origin unchanged.

### crates/fsh-scene/src/types.rs · material types are presets of one model
- refers-to: src/types.rs :: MaterialType, ParamSpec, ParamKind, material_types, material_type, types_json, METALS, metal_colour, MaterialType::material, MaterialType::optional_graph
- kind: decision
- logged: v0.6.0 · 2026-12-02
There is one surface model (`SurfaceParams`, OpenPBR Surface names); a material type is only a preset of it: defaults, the parameters its page shows (`ParamSpec {field, kind, min, max, unit}`, `slot()` when a texture may drive it) and an optional preset graph. The 18 ids are final (the library and SEAMS use them): generic, plastic, plastic_clear, metal, metal_brushed, paint, paint_metallic, glass, glass_thin, liquid, gem, rubber, fabric, ceramic, diffuse, emissive, wood, stone. Defaults come from published values (PMMA 1.49, soda-lime 1.52, water 1.333 at 20 C and 589 nm, diamond 2.417 with Abbe 55) and are converted from linear sRGB to ACEScg. `METALS` lists ten textbook F0 values (Real-Time Rendering 4th ed. table 9.2) with a white edge tint. Preset graphs: wood (a wood node, 250 rings per metre, colours (0.48, 0.30, 0.15) and (0.20, 0.10, 0.04) to base_color), stone (a marble node, 8 veins per metre), paint_metallic (flakes at 2000 per metre, density 0.5, spread 0.25; the mask lerps roughness 0.35 to 0.12, metalness 0.5 to 0.9 and mixes two blues into base_color; the flake colour goes through normal_map into normal: 18 instructions, 9 registers). `optional_graph` (JSON `optional_graph`, null except metal_brushed) holds a brushed bump (1000 lines per metre, 2 cm streaks, 3e-5 m) that new materials do not get by default: 17 instructions, 8 registers. Because paint_metallic's base colour now comes from its graph, the page's base colour field changes nothing until the mix node is edited.

### crates/fsh-scene/src/slots.rs, material.rs · texture slots on materials
- refers-to: src/slots.rs :: MaterialInput, MaterialInput::slottable, TextureSlot, TextureSlot::for_input, MapProjection, UvTransform, CoordSpace, Channel; src/material.rs :: Material::slots, Material::graph, MATERIAL_FIELDS, texture_keys, validate_refs, map_textures
- kind: decision
- logged: v0.6.0 · 2026-12-02
`Material` gains `slots: BTreeMap<MaterialInput, TextureSlot>` and `graph: Option<Box<MaterialGraph>>`, both left out of the JSON when empty so older documents encode to the very same bytes and crash-journal fingerprints of older sessions still match. `MATERIAL_FIELDS` names every material field (`name, type_id, params, textures, slots, graph`) and is what fsh-format uses to tell known from preserved fields; a new material field is added there. Slots are allowed on base_color, specular_roughness, base_metalness, specular_weight, coat_weight, coat_roughness, emission_color, geometry_opacity, normal, bump and displacement. A slot names a document texture and carries projection (uv set, box, planar, cylindrical, spherical), transform, wrap, filter, colour space, channel, range, invert, multiply (glTF factor semantics), strength, flip_y and fallback; defaults reproduce the input's constant when the image is missing. Number inputs read rgb as ACEScg luminance, which is exact on grey maps. `map_textures` drops slots whose texture maps to None and nulls graph texture nodes, which is how `texture.remove` follows textures. Document validation (document.rs) checks slot and graph references through `validate_refs`, so a file naming a missing texture is refused on load.

### crates/fsh-scene/src/graph.rs · the material graph
- refers-to: src/graph.rs :: MaterialGraph, GraphNode, GraphOp, Link, SocketRef, SocketValue, SocketType, graph_kinds, graph_kind, graph_kinds_json, MaterialGraph::validate, order
- kind: decision
- logged: v0.6.0 · 2026-12-02
Nodes are a `BTreeMap<u32, GraphNode>` serialised as an object keyed by decimal strings and parsed back by a helper, because command arguments pass through serde's buffered content, which does not turn "1" into a number; links are kept sorted by (to, from); outputs map a material input to a node socket. Everything is stable (BTreeMaps, sorted links, no hashed floats), so a graph saves to the same bytes every time. 18 node kinds (constant, texture, mapping, mix, math, colour_ramp, normal_map, bump and the ten procedurals). Validation: non-zero ids, links naming existing sockets of the right direction, at most one link per input, no cycles, types that convert (float and colour by splat and luminance, vector and colour componentwise, float to vector by splat, normal only into normal or vector inputs), setting values in range, texture keys present, at most 256 nodes, and the material must compile within 32 registers. Graph outputs drive every input except bump (a graph bumps with a Bump node into normal).

### crates/fsh-scene/src/compile.rs, snapshot.rs, preview.rs · compiling, the snapshot and the preview bake
- refers-to: src/compile.rs :: compile_material, TextureTable, base_inputs; src/snapshot.rs :: RenderMaterial::program, RenderTexture, RenderSnapshot::textures; src/preview.rs :: bake_preview, preview_hit, PreviewMaps
- kind: decision
- logged: v0.6.0 · 2026-12-02
`compile_material` emits per input (graph output over slot over constant), folds pure ops through `fsh_materials::fold`, drops dead code and allocates registers by liveness, refusing past 32 (then `material.set_graph` fails). A slot or graph whose value does not vary folds into `base`. `base_inputs` is bit-identical to fsh-render-cpu's `surface_inputs(p, None)`. A material that fails to compile falls back to its constant program. The snapshot gives each `RenderMaterial` an `Arc<Program>` and lists `RenderTexture {key, path, colour_space, mipmaps}`, deduplicated by (path, colour space), so one image used for colour and for a number appears twice. `bake_preview` evaluates the program on a 1 m square in the object XY plane facing +Z (pixel (x, y) at uv `((x + 0.5) / size, 1 - (y + 0.5) / size)`, footprint 1 / size) into base colour, roughness, metalness and normal maps, which the window's raster material view samples by mesh uv0.

### crates/fsh-scene/src/command.rs, catalogue.rs · material and part-mesh commands
- refers-to: src/command.rs :: MaterialCreate, MaterialSetType, MaterialSetSlot, MaterialClearSlot, MaterialSetGraph, SetPartMesh; src/catalogue.rs :: MERGEABLE
- kind: decision
- logged: v0.6.0 · 2026-12-02
`material.create` takes `type` and `name` and starts from the type's preset (params and graph); resolve stores the full material and drops `type` and `name`, so journals replay exactly even if a preset changes. `material.set_type` gains `keep` (default true, the old behaviour, so old journals replay the same); `keep: false` resets params and graph, slots stay. `material.set_slot {key, input, slot, path?, colour_space?, texture_key?}` deep-merges a partial slot (with `path` a texture reference is added in the same step) and merges per (material, input) while dragging when no path is given. `material.clear_slot` and `material.set_graph` complete the set; the level is Region when parts wear the material, else None. `texture.remove` and `scene.import` follow textures into slots and graph nodes. `scene.set_part_mesh {id, mesh, remove_unused = true}` points a part at another existing mesh (added with `mesh.add` first, so journal lines stay small and shared meshes can be targeted): id, name, material, transform, metadata, children, selection and outside references stay, the old mesh is removed when unused, level Full, never merges; refusals `wrong_kind`, `unknown_mesh`, `locked`. It lets re-import and retessellation keep part ids. The scene table now has 43 commands (39 in 0.4.0).

### crates/fsh-scene · materials verification
- refers-to: crates/fsh-scene :: (crate)
- kind: verification
- logged: v0.6.0 · 2026-12-02
mat-core's check against a program built from the 0.4.0 tree: sample, spheres and product-white renders (160 by 90, 8 spp, 2 threads) byte-identical; every snapshot material constant with `base` equal to `surface_inputs` bit for bit; old `.fshot` files load and resave to identical bytes; 0.4.0 commands replay and a crashed 0.4.0 session recovers by its journal to the same document; all 18 types create, compile and round-trip; set_type keep and reset with undo; set_slot merges; document JSON keeps slots and graph. Procedurals' four preset graphs pass `validate_refs` and compile. `scene.set_part_mesh`: swapping a cube part to a sphere mesh kept its id and removed the unused cube mesh, undo brought both back, and the three refusals answered. `cargo clippy -p fsh-scene --all-targets -- -D warnings` clean, also for wasm32.

### crates/fsh-scene/src/labels.rs, material.rs, command.rs, catalogue.rs, compile.rs · labels
- refers-to: src/labels.rs :: Label, Label::active, Label::frame, Label::consts, validate_labels, LABEL_FIELDS, check_label_fields, MaterialLabelAdd, MaterialLabelSet, MaterialLabelRef, MaterialLabelMove; src/material.rs :: Material::labels, MATERIAL_FIELDS; src/command.rs; src/catalogue.rs :: MERGEABLE, label_schema; src/compile.rs :: label_layers; fsh-materials/src/program.rs :: Op::Label, LABEL_ONE_SIDED; fsh-materials/src/interp.rs :: fold
- kind: decision
- logged: v0.6.0 · 2026-12-02
A label is an image projected onto the part wearing the material, in that part's object space: `Label {id, name, texture, colour_space, origin, normal, up, size [w, h] m, rotation (radians about the normal), depth m, opacity, two_sided, visible, roughness?, metalness?}`. `Material.labels` is an ordered list left out of the JSON when empty (`MATERIAL_FIELDS` now has 7 entries), so older files encode to the same bytes; `texture_keys` and `map_textures` include label images, so `texture.remove` and `scene.import` follow labels with no further code; a type reset keeps labels like slots. Commands (undoable, Region level when parts wear the material): `material.label_add {key, label, index?, path?, colour_space?}` (ids are max + 1 within the material; `path` adds a texture reference), `material.label_set {key, id, label, path?}` (merges while dragging without `path`, merge key `key << 24 | id`), `material.label_remove`, `material.label_move {key, id, index}` (clamped); command partials refuse unknown fields, files stay lenient. Compiling: after slots and graph, each visible label with an image becomes opcode 24 `Label` on `Input 1` (object position) and `Input 4` (object normal), a `Tex` with clamp, trilinear and fallback (0, 0, 0, 0), and lerps: `a = tex.w * mask * opacity`, `base_color = lerp(base_color, tex, a)`, and roughness and metalness when the label sets them; later labels print over earlier ones; a material with no active label stays constant. The frame: right = up x normal so the image reads unmirrored from the front, rotation counter-clockwise seen from the front; consts are origin, right / width, up / height, normal / half depth. `MaterialCreate.material` became `Box<Material>` to keep the command enum within clippy's large-variant limit (JSON unchanged), and the library's apply boxes it too. Verification (labels): 86 checks, 0 failures: byte-identical files without labels, reload of labels, refusals, merge of four drags into one undo step, `texture.remove` and undo, `scene.import` remapping, opcode hand values (centre, edges, depth, one-sided facing, rotation, footprint), fold and evaluate agreeing; a labelled cube evaluated per face read upright on the front, nothing on the one-sided back, mirrored through on a two-sided back. The scene table now has 47 commands.

### crates/fsh-scene/src/compile.rs, command.rs, catalogue.rs, primitives.rs · procedural normals, merging graphs, the cylinder cap
- refers-to: src/compile.rs (procedural arm); src/command.rs :: MaterialSetGraph::merge; src/catalogue.rs :: MERGEABLE; src/primitives.rs :: cylinder
- kind: decision
- logged: v0.6.0 · 2026-12-02
Procedural normal outputs: a procedural sees no frame, so linking flakes `normal` straight to a material normal gave a wrong normal. Any procedural output typed Normal is now encoded as `0.5 n + 0.5` and passed through `NormalMap` at strength 1 (two extra instructions, opcodes the GPU already runs), so it is right in every frame; checked on 64 by 64 grids in three tangent frames against the colour-through-normal_map route, maximum difference 0. Merging graphs: `material.set_graph {key, graph, merge?}` (`merge` defaults to false and is left out of the JSON when false): consecutive merging calls on one material are one undo step until `history.barrier` or any other command; undo restores the first graph, redo replays the last. It is opt-in because always merging would fold separate structural edits (add, link, delete) into one step; the graph editor now uses it for value drags instead of a history group. Primitives: measuring the uv frames showed plane and sphere (which write `1 - v`) right-handed like the box and the cylinder's sides, and only the cylinder's top cap mirrored (24 of 96 triangles), so that cap's v now runs the other way; flipping plane and sphere, as suggested earlier, would have mirrored them. The seven templates rendered byte-identically before and after; only the cylinder's uv0 changed.

## fsh-io

### crates/fsh-io/src/gltf.rs, obj.rs, stl.rs, ply.rs · readers into the raw scene
- refers-to: crates/fsh-io/src/lib.rs :: detect_model, read_model, read_model_bytes; src/raw.rs :: RawScene; src/paths.rs :: Siblings
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Nodes are parent-first; one glTF primitive is one `RawMesh`, cached so shared glTF meshes stay shared. Raw colours are linear sRGB and UVs follow glTF (OBJ and PLY v flipped). Readers never panic: every declared size is checked against the bytes present before allocating (glTF accessors against their bufferView, PLY rows, STL 84 + 50n, PNG raw at most 1032 times IDAT, HDR at most 64 times the body). Required glTF extensions outside the list give `Unsupported`; cameras, lights, skins, animations and morph targets are ignored with a warning. Sibling files resolve only inside the model's canonical folder (`OutsideFolder` otherwise). OBJ n-gons are fans (a concave one can come out wrong). MTL Ns maps to roughness by alpha = sqrt(2 / (Ns + 2)), roughness = sqrt(alpha). Detection goes by content, then extension, then OBJ keywords.

### crates/fsh-io/src/clean.rs, convert.rs · clean-up and the import command
- refers-to: crates/fsh-io/src/clean.rs :: clean, CleanOptions, CleanReport, world_bounds; src/convert.rs :: to_import_command, surface_params, EMISSIVE_NITS_PER_UNIT
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Order: validate, weld (exact bit keys), normals (area weighted, 30 degrees), instances (translation offsets only), units (option, declared, else a guess from the bounds diagonal, flagged `unit_guessed`: the UI should ask then, since a 1.2 m model is guessed as cm), up axis (one linear map C, local transforms conjugated C M C^-1), floor and centre (root transforms only). Conversion pre-reserves keys from `doc.next_key()` in fsh-scene's `resolve_import` order, so payload keys equal final keys. Materials: linear sRGB to ACEScg, emission peak times 100 nits per unit; type_id glass, metal or generic.

### crates/fsh-io/src/png.rs, hdr.rs, exr.rs, deflate.rs · pictures without dependencies
- refers-to: crates/fsh-io/src/png.rs :: write_png, read_png; src/hdr.rs :: read_hdr, write_hdr; src/exr.rs :: write_exr; src/deflate.rs
- kind: rationale
- logged: v0.2.0 · 2026-12-02
PNG, zlib/deflate, CRC-32, Adler-32 and base64 are written in-house (no png or flate2). PNG 8 or 16 bit, 1 to 4 channels, read in every colour type with palette, tRNS and Adam7. Radiance HDR read (new and old RLE, flat) and written (new RLE). OpenEXR written only: single part, scanline, no compression, FLOAT channels.

### crates/fsh-io · stubs and verification
- refers-to: crates/fsh-io :: (crate)
- kind: verification
- logged: v0.2.0 · 2026-12-02
Not done: EXR reader, tangents, glTF texture transform, KHR_materials_volume values, variants; `write_glb` writes no textures and keeps scene units. `cargo check -p fsh-io` and clippy clean. The scratch program (/home/claude/targets/io/scratch) round-tripped a 3-mesh, 4-node scene through GLB, .gltf, OBJ+MTL, STL (binary and ASCII) and PLY (binary and ASCII) into `Editor::execute` and undo; escape.gltf gave `outside_folder`; about 2100 damage cases per model file and 1800 per picture format gave 0 panics. PNG decoded identically by PIL and libpng; HDR agreed with an independent decoder; EXR checked only by an independent parser.

### crates/fsh-io/src/lib.rs · nine formats, detect, probe
- refers-to: src/lib.rs :: ModelFormat (Gltf, Glb, Obj, Stl, Ply, ThreeMf, Fbx, Step, Iges), ModelFormat::ALL, from_extension, read_here, Format, detect, read_any, read_model_bytes, probe, Probe; src/clean.rs :: guess_unit, UnitGuess
- kind: decision
- logged: v0.6.0 · 2026-12-02
`ModelFormat` grew from five to nine members; `from_extension` knows gltf glb obj stl ply 3mf fbx step stp iges igs, and `detect(name, bytes)` (alias of `detect_model`) checks content first: 3MF is a ZIP holding a `.model` part, FBX the binary magic or `FBXHeaderExtension`, STEP `ISO-10303-21;`, IGES an `S` in column 73. `read_here()` is false for Step and Iges: `read_any` and `read_model_bytes` answer `IoError::Unsupported("STEP files are read by the CAD worker (fsh-cad), not by the mesh readers")` (code `unsupported`) and the engine sends those files to fsh-cad instead. On wasm32 FBX answers `Unsupported("FBX files are read by the desktop engine, not in the browser")`. `probe(path, &Watch) -> Probe {format, units_declared, units_guess, unit_guessed, up_axis, bounds (file units and axes), triangles, meshes, nodes, materials, warnings}` reads and cleans nothing into a document and is what `import.probe` answers for mesh formats. `guess_unit(diagonal) -> UnitGuess {unit, confidence, candidates}` keeps the 0.2.0 thresholds (diagonal under 0.5 metres, under 50 centimetres, else millimetres) and adds a confidence of 0.5 at a threshold rising to 0.95 one decade away, with candidate units that give a 5 mm to 20 m object, nearest to 25 cm first; a declared or given unit has confidence 1 and is never guessed.

### crates/fsh-io/src/zip.rs, threemf.rs · the 3MF reader
- refers-to: src/zip.rs :: (module); src/threemf.rs :: read_3mf
- kind: decision
- logged: v0.6.0 · 2026-12-02
XML goes through roxmltree 0.21 (MIT OR Apache-2.0) because a strict reader of our own (entities, namespaces, attribute normalisation) would be several hundred lines; DTDs are refused, and a model part that uses an undeclared namespace prefix (two of the consortium's own samples do) is parsed again with the prefix declared on the model element, with a warning. The ZIP reader is our own and in memory: end record search, ZIP64 sizes, stored and deflated members through the crate's inflate, sizes and offsets checked against the bytes, inflated size capped by the declared size and by 1032 times the compressed size, CRC-32 checked, encrypted members refused. Units come from the model's `unit` attribute (micron is read as millimetres with positions and translations scaled by 0.001; the default millimetre is always declared, so 3MF is never guessed); Z up. Build items and components (also across parts through the production extension's path) become nodes with their transforms; a component cycle, more than 64 levels or more than 2^20 nodes are refused; support and solidsupport objects are skipped with a warning. Each object is split per property bucket: a base material each (pbmetallic, pbspecular and translucent display properties map to metalness, roughness, transmission and IOR), a colour group as one flat material per colour when every corner agrees, otherwise one shared "Vertex colours" material, composite materials blended to vertex colours, texture groups with their UVs, multiproperties by their first layer with a warning. Objects used by several items share one mesh. Required extensions other than materials and production give a warning. Not read: slice, beam lattice, volumetric and boolean extensions.

### crates/fsh-io/src/fbx.rs · the FBX reader on ufbx
- refers-to: src/fbx.rs :: read_fbx; native/crates/fsh-io/Cargo.toml :: ufbx (cfg(not(target_arch = "wasm32")))
- kind: decision
- logged: v0.6.0 · 2026-12-02
ufbx 0.11 (MIT OR Unlicense; a C library compiled by `cc`, linked into native builds only) loads with target axes right-handed Y up and space conversion ModifyGeometry, geometry transforms baked (helper nodes when instanced), memory limit 3 GiB, and an open callback that refuses every external file. The file's unit is kept and declared (mm, cm, m, in, ft; any other scale is converted to metres). One raw mesh per (mesh, material part, material), reused across nodes; corners deduplicated by attribute index; colours taken as sRGB and linearised. Lambert and Phong materials come from the classic maps (Phong exponent through `roughness_from_phong`, Lambert roughness 0.9), every other shader type from ufbx's PBR maps (roughness inverted when the file stores glossiness). Cameras, lights, skins, blend shapes and NURBS are reported in warnings, animation ignored. Not done: NURBS tessellation, skin and blend-shape evaluation, a real left-handed file was never tried. The ufbx crate package carries no licence file; its Cargo.toml says MIT OR Unlicense and the upstream repository's LICENSE gives MIT or public domain.

### crates/fsh-io/src/triangulate.rs, obj.rs, ply.rs, stl.rs · polygons, groups and STL colours
- refers-to: src/triangulate.rs :: (module); src/obj.rs; src/ply.rs; src/stl.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
Faces with more than three corners (OBJ, and PLY faces with in-range indices) are ear-clipped in the Newell best-fit plane with a fan as fallback; above 512 corners a fan is used outright, because ear clipping is cubic in the worst case. This replaces 0.2.0's fans, which could come out wrong on concave polygons. OBJ `o` and `g` groups now become child nodes with one part per `usemtl` material. Binary STL facet colours (VisCAM/SolidView and Materialise conventions) become vertex colours. Every reader polls the cancel flag (`Watch::poll(i)`).

### crates/fsh-io/src/tangents.rs, raw.rs, convert.rs, glb_write.rs · tangents beside the meshes
- refers-to: src/tangents.rs :: (module); src/raw.rs :: RawScene::tangents, RawMesh::instance_of; src/convert.rs; src/glb_write.rs; src/clean.rs :: CleanOptions::generate_tangents
- kind: decision
- logged: v0.6.0 · 2026-12-02
Tangents are stored in `RawScene::tangents: Vec<Vec<Vec4>>`, indexed like the meshes, rather than as a new `RawMesh` field, because fsh-commands/src/export.rs builds `RawMesh` with a full struct literal. MikkTSpace through bevy_mikktspace 1 (Zlib AND (MIT OR Apache-2.0), pure Rust) runs only where a mesh has UVs and normals and no tangents of its own (`CleanOptions::generate_tangents`, default true), splitting vertices whose corners disagree; glTF TANGENT values are kept. `convert` copies them into `Mesh::tangents`. `RawMesh::instance_of` changed from `Option<(usize, Vec3)>` (a translation) to `Option<(usize, Mat4)>`, so instances may be rotated or mirrored; `write_glb` writes those children with a matrix. A producer that builds `RawMesh` by literal (fsh-cad) sets `instance_of: None`.

### crates/fsh-io/src/clean.rs, convert.rs, watch.rs · instancing under rotation, vertex colours, report fields
- refers-to: src/clean.rs :: clean, CleanReport; src/convert.rs :: VERTEX_COLOURS_KEY, VERTEX_COLOURS_MULTIPLY; src/watch.rs :: Stage::Tangents, Watch::poll
- kind: decision
- logged: v0.6.0 · 2026-12-02
Instancing: meshes are relabelled to first-appearance vertex order; a candidate with the same triangle list, or with every triangle's winding reversed (a mirrored copy), is aligned by the centroid and an orthonormal frame built from three far-apart corresponding vertices, then every vertex must agree within 1e-5 of the size plus 2e-6 of the distance from the origin and every normal within 1e-3. The correspondence comes from the shared triangle list, so no principal-axis sign has to be guessed. Translation-only copies keep the old exact test; scaled copies are not instanced. Bounds stay exact under rotation. Normal smoothing clusters the faces around any vertex with more than 256 faces into at most 64 normal clusters (dot 0.9999). Vertex colours that are white everywhere are dropped; a part whose mesh keeps colours gets node metadata `material.vertex_colours = multiply`, because the document's `Material` has no field for it (a material field would replace the key). `CleanReport` gains `meshes_given_tangents`, `white_colours_dropped`, `meshes_with_vertex_colours`, `instances_turned`, `unit_declared`, `unit_confidence`, `unit_candidates`. `Stage::Tangents` is stage value 9, "tangents".

### crates/fsh-io · reader verification
- refers-to: crates/fsh-io :: (crate)
- kind: verification
- logged: v0.6.0 · 2026-12-02
A throwaway program (/home/claude/t3/targets/imp-readers/check, outside the repo) ran detect, read, clean, conversion to `scene.import`, `Editor::execute` on a new document and a document JSON round trip on 94 files: 22 3MF Consortium samples (BSD 2-Clause), 8 Khronos glTF samples (CC0 and CC BY 4.0), 40 ufbx test files (MIT or Unlicense) and 24 own generated 3MF, FBX (ASCII, binary, zlib), OBJ, PLY and STL files, up to 977,202 triangles (grid.stl read 0.098 s, clean 0.670 s). Every file read except the deliberately broken ones, which failed with `malformed` or `invalid_data` (three ufbx NaN files, `badindex.3mf`, `cycle.3mf`). Fuzzing: 400 truncations, 1500 multi-bit flips and 375 four-byte stomps per file, over 40,000 cases plus 300 re-zipped packages with mutated model XML: 0 panics, no crash of the C library. Tangents were checked at every corner against dP/du, orthogonality, unit length and bitangent sign; instancing against an instancing-off run as point sets and through a GLB write and read back; normals of a 3000-segment sphere within 0.5 degrees; cancel at 100, 600 and 1500 ms on four large files. `cargo clippy -p fsh-io --all-targets -- -D warnings` clean; `cargo check -p fsh-io` and `-p fsh-wasm` for wasm32 pass. Cancel latency: there is no check inside ZIP inflate and roxmltree parsing (up to about 0.45 s on a 5 MB package) or inside one MikkTSpace call (about 0.2 s on 100k triangles). Not run: a real left-handed or very large FBX, any render of imported files.

### crates/fsh-io/src/raw.rs, convert.rs, clean.rs · texture slots from the readers
- refers-to: src/raw.rs :: RawScene::extras, RawScene::images, RawMaterialExtra, RawSlot, RawImage, EMBEDDED_PREFIX, extra_mut, add_image, image_of; src/convert.rs :: ALPHA_CUTOFF_KEY; src/clean.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
Readers now say how each texture drives a material input. `RawScene::extras: Vec<RawMaterialExtra>` (indexed like materials: `slots`, `specular_colour`, `coat_ior`, `sheen`, `attenuation`, `thin_walled`, `thin_film`, `abbe`, `anisotropy`, `alpha_cutoff`) and `RawScene::images: Vec<RawImage>` (images inside the file, named `#embedded:<i>`) are side tables rather than new fields on `RawMaterial` and `RawTexture`, because fsh-commands/src/export.rs and fsh-io/src/family/handoff.rs build those with full literals. A `RawSlot {input, texture, slot: TextureSlot}` carries fsh-scene's slot type. `convert` builds `Material.slots` (texture key filled in, the first slot per input wins, invalid slots dropped, slot textures added to `Material.textures`), applies the extension values to `SurfaceParams`, and marks parts with masked materials with `material.alpha_cutoff`. `clean` trims the extras to the material count and drops slots naming missing textures or inputs that take no slot.

### crates/fsh-io · the v-up uv convention
- refers-to: src/gltf.rs :: TEXCOORD reading, gltf_texture_transform; src/glb_write.rs; src/ply.rs; src/obj.rs; src/tangents.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
Every reader stores uvs with v pointing up: origin at the image's bottom left, row 0 of an image at v = 1, which is what the texture lookup of docs/MATERIALS.md reads. glTF TEXCOORD_n is stored as (u, 1 - v) and `write_glb` writes (u, 1 - v) back; OBJ, PLY, FBX and 3MF are v up in their files and are no longer flipped. Removed from the PLY reader: `uv.push(Vec2::new(g(tu), 1.0 - g(tv)));` became `uv.push(Vec2::new(g(tu), g(tv)));`, and from the OBJ reader `tex.push(Vec2::new(u, 1.0 - v));` became `tex.push(Vec2::new(u, v));`. glTF TANGENT w is kept as given: on NormalTangentMirrorTest (15,720 corners) and NormalTangentTest (23,322 corners) every file tangent lies along dP/du and every bitangent along dP/dv of the stored v-up uvs, and MikkTSpace on the stored uvs passes the same check on 100 % of corners. KHR_texture_transform is re-expressed on v-up uvs as F o T o F with F(u, v) = (u, 1 - v): rotation r, scale s, offset `(ox + sy sin r, 1 - oy - sy cos r)` (`gltf_texture_transform`), equal to glTF's lookup within 6e-8 on TextureTransformTest. Not changed here: fsh-scene's primitives (plane and sphere write 1 - v, box and cylinder write v as is; the polish pass measured these as all right-handed except the cylinder's top cap, which it fixed), and documents saved before this change hold imported uvs with v down.

### crates/fsh-io/src/gltf.rs · glTF materials to slots and parameters
- refers-to: src/gltf.rs :: read_material, gltf_texture_transform
- kind: decision
- logged: v0.6.0 · 2026-12-02
baseColorTexture to `base_color` (rgb, sRGB, multiply by the factor); metallicRoughnessTexture to `specular_roughness` (channel g) and `base_metalness` (channel b), data, multiply; normalTexture to `normal`, data, strength = `scale`; emissiveTexture to `emission_color`, sRGB, multiply, emissiveFactor times KHR_materials_emissive_strength giving colour and luminance (100 nits per unit); occlusionTexture recorded on the material only. BLEND and MASK add `geometry_opacity` from the base colour texture's alpha (multiply, sRGB space so one image entry serves both); MASK without a texture is 1 or 0 against the cutoff, and the cutoff is kept in `material.alpha_cutoff`; a textured MASK material now also gets a hard cutoff graph (convert.rs `cutoff_graph`, logged below). texCoord (and the transform's override) set the uv set; samplers map wrapS to repeat, clamp or mirror (a different wrapT gives a warning) and the filters to nearest, bilinear or trilinear. Extensions: clearcoat (weight, roughness, coat_ior 1.5, its two textures as slots; the clearcoat normal recorded only), transmission (thin walled unless KHR_materials_volume has thickness), ior, specular (weight, colour clamped to 1, the specular texture's alpha as a slot), sheen (fuzz weight from the colour's peak), volume (attenuation colour and distance to transmission colour and depth), iridescence (thin film; thickness the maximum, or the mean of minimum and maximum with a thickness texture, in micrometres), dispersion (Abbe 20 / d clamped 1..200, scale 1), anisotropy (strength only). Unmapped textures give one warning per material. Images without a PNG or JPEG fallback (KHR_texture_basisu, EXT_texture_webp) are skipped.

### crates/fsh-io/src/obj.rs, threemf.rs, fbx.rs · MTL, 3MF and FBX maps to slots
- refers-to: src/obj.rs :: map_options, png_has_alpha, has_alpha; src/threemf.rs; src/fbx.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
MTL: map_Kd to `base_color` (replacing Kd, no multiply, since Blender writes Kd 0.8 beside its maps), map_Ks to `specular_weight`, map_Ns to `specular_roughness` inverted, map_Pr to `specular_roughness`, map_Pm to `base_metalness`, bump to `bump` (0.001 m times -bm), norm or map_Kn to `normal`, map_d to `geometry_opacity` (alpha when the PNG has an alpha channel, else luminance), map_Ke to `emission_color` (Ke set to 1 when black), disp to `displacement` (0.01 m); options -o, -s, -clamp, -bm and -imfchan are read, others skipped with their arguments, and the rest of the line is the file name with its spaces. 3MF: texture2d parts are read from the package (up to 256 MiB) as images; tilestyleu sets the wrap (none becomes clamp), the filter maps auto, linear and nearest to trilinear, bilinear and nearest; one `base_color` slot over the tex2coord uvs. FBX: base colour or diffuse, roughness or glossiness (inverted), metalness, normal map, emission, specular to `specular_weight`, bump only without a normal map (0.001 m times BumpFactor), displacement (0.01 m times DisplacementFactor), opacity (transparency inverted unless the PNG carries alpha); UV sets by name (an unknown name falls back to set 0 with a warning, sets above 3 are clamped), `uv_to_texture` decomposed into rotation, scale and offset (a sheared matrix gives a warning); embedded content becomes an image once per texture element (`ignore_embedded: false`). Inputs that take no slot (transmission, specular colour, sheen, clearcoat normal, thickness, iridescence, anisotropy) keep their textures on the material without driving anything.

### crates/fsh-io/src/family/ · hand-offs from the other Form apps
- refers-to: src/family/mod.rs; src/family/app.rs :: FamilyApp, Origin, origin_of; src/family/gof.rs :: read_gof, is_gof_folder, GofManifest, GofEntry, GOF_MANIFEST, GOF_TARGETS; src/family/maps.rs :: read_maps, MapRef, texture_sets, template_of, set_name, role_name, MAP_EXTENSIONS; src/family/surface.rs :: read_surface, is_formsurface_obj, SurfaceExport; src/family/handoff.rs :: inspect, Inspection
- kind: decision
- logged: v0.6.0 · 2026-12-02
No family app sends anything to FormShot by name; the family's one hand-off format is GoF, FormSculpt's watched folder (`FORMSCULPT_GOF`, else `Formsculpt/GoF` in the home folder) with a manifest `gof.json` (`gof` 1, `app`, `up_axis`, `mm_per_unit`, `objects` each with `id, name, file, format, target, revision, vertices, triangles, sent, returns, units, scale`), which FormFabric also writes into. FormSurface writes map folders `<data>/exports/<stem>/<stem>_<map>.<ext>` (its own names and twelve templates, texture sets as `<material>_`, UDIM tiles as `.<udim>`) and an OBJ whose first line is `# FormSurface`. FormCAD writes GLB with `asset.generator` "FormCAD" and `extras` `{title, sourceUnit: "mm"}`, and 3MF with `Application` metadata. So the module reads, without any new association or URL scheme: `origin_of(path, bytes)` (the writer from the glTF generator and extras, the OBJ first comment, the 3MF metadata through a small central-directory reader), `read_gof` (entries whose target is `any` or `formshot`; `newest()` prefers those with the file present), `read_maps` (FormSurface's own names and every built-in template's suffixes to `MapRef {path, file, map, source, role, colour_space, uv_set, texture_set, udim, format}`), `read_surface` (maps named after the folder, the OBJ beside them, else `<data>/meshes/<stem>.{glb,gltf,obj,fbx}`) and `inspect(path, item) -> Inspection` with kinds `model`, `map_folder` and `gof_folder`, `read(watch) -> RawScene`, `metadata()`, `declared_unit()`, `materials_only()`, `maps()`, `to_json()`. Map roles: base colour, diffuse, albedo and BaseMap to `base_colour` (sRGB; linear in EXR and HDR), roughness, metallic to `metalness`, height and displacement to `bump`, normal, glTF, Unreal and Godot ORM to `occlusion_roughness_metalness`, opacity, emissive to `emission`; AO, curvature, thickness, position, world normal, MaskMap, MetallicSmoothness, Specular and Glossiness to `other`. What `other` and DirectX normals are is kept in node metadata `source.maps` (`source: "normal_dx"` and so on) because `TextureRef` has no field for it. FormFabric's percent-encoded absolute image URIs are decoded. Not done: 32-bit TIFF and PSD maps are marked sRGB (the bit depth is not read); custom FormSurface file-name templates are matched by known suffixes only; several UDIM tiles become separate textures of one role; FormSurface's OBJ carries no unit, so the clean-up guesses.

### crates/fsh-io/src/family/ · verification
- refers-to: crates/fsh-io/src/family :: (module)
- kind: verification
- logged: v0.6.0 · 2026-12-02
Real exports in /home/claude/t3/targets/handoff/corpus (outside the repo): FormSculpt's own engine wrote a GoF folder (Quad_sphere.glb for formsurface, Quad_sphere.obj for any, Torus.glb for blender, gof.json); FormFabric's own `formfabric.gof.send` merged Wrap_dress.glb (app formfabric, id 2000000), with a stand-in client writing a GLB shaped like ffb-io's writer; FormCAD's own `write_glb` and `write_3mf` wrote bracket.glb and bracket.3mf; three FormSurface folders were written by hand from the evidence (own names with the OBJ, the unreal template with two texture sets and UDIM 1001 and 1002, EXR glTF-template maps without a mesh). Through the release CLI `handoff.inspect` named the right app, kind, title, template, texture sets, roles and counts for all seven, and `handoff.open` of six succeeded with 21 texture references carrying roles and colour spaces. `cargo clippy -p fsh-io -p fsh-commands --all-targets -- -D warnings` clean. No family app ran as a live sender to a live FormShot desktop build.

### crates/fsh-io/src/jpeg.rs, picture.rs · one image decoder for textures
- refers-to: src/jpeg.rs :: read_jpeg, is_jpeg, JPEG_MAX_SIDE; src/picture.rs :: decode_image, detect_image, DecodedImage, ImageFormat, ImagePixels, half_to_f32; native/crates/fsh-io/Cargo.toml :: zune-jpeg
- kind: decision
- logged: v0.6.0 · 2026-12-02
Textures arrive as PNG (8 and 16 bit), JPEG, Radiance HDR and OpenEXR, and every decode goes through `decode_image(name, bytes) -> DecodedImage {width, height, format, channels, pixels: Rgba8 | Rgba16 | RgbaF32}`: the engine's loader, the window's texture worker (fsh-wasm) and the checks all call it. JPEG uses zune-jpeg 0.5 (resolved 0.5.15 with zune-core 0.5.4, `MIT OR Apache-2.0 OR Zlib`; builds for wasm32), the one dependency the texture work added, because a baseline and progressive decoder of our own would be large; greyscale stays one channel, YCbCr, RGB, CMYK and YCCK come out RGB, EXIF orientation is ignored, sides above 16384 are refused (`JPEG_MAX_SIDE`). OpenEXR is read in-house: single-part scanline files, compression NONE, RLE, ZIPS, ZIP, PIZ and PXR24, HALF, FLOAT and UINT channels, R G B A or Y, also `layer.R` names; tiled, deep, multi-part, B44 and DWA files answer `unsupported`. Verification (tex-cpu): JPEG against libjpeg through PIL, baseline, progressive, 4:2:0, grey and CMYK within 4 levels (mean under 0.45); EXR against the OpenEXR 3.5.5 library for every supported compression in half and float, and three of the library's sample images, bit-identical; B44 reports unsupported; 2000 damaged JPEGs and 1500 damaged files per EXR compression gave 0 panics. The environment loader in engine.rs read Radiance only at first; it now goes through `textures::environment_image` and reads EXR too (QA pass).

### crates/fsh-io/src/convert.rs · a hard alpha cutoff for glTF MASK materials
- refers-to: src/convert.rs :: cutoff_graph, ALPHA_CUTOFF_KEY
- kind: decision
- logged: v0.6.0 · 2026-12-02
glTF MASK materials whose alpha comes from a texture rendered as soft coverage. `convert` now gives such a material a graph that drives `geometry_opacity` with `clamp((alpha * factor - cutoff + 1e-4) * 1e4, 0, 1)` from a texture node built from the slot (same texture, projection, transform and wrap), so coverage is 0 or 1 at the cutoff in both tracers without a new opcode; `material.alpha_cutoff` stays on the parts. On AlphaBlendModeTest the cutoff panels now cut exactly at their arrows in CPU and GPU pictures (QA pass).

## fsh-format

### crates/fsh-format/src/project.rs, zip.rs · the .fshot file 1.0.0
- refers-to: crates/fsh-format/src/project.rs :: save_bytes, save_file, load_bytes, load_file, Preserved; src/zip.rs :: ZipWriter, ZipArchive; src/meshbin.rs; src/version.rs :: FORMAT_VERSION, MIGRATIONS
- kind: rationale
- logged: v0.2.0 · 2026-12-02
A stored ZIP (no compression, no ZIP64, fixed 1980-01-01 times, 4-byte aligned data) with a fixed member order: manifest.json, scene.json, materials/<key>.json, meshes/<key>.fshmesh, textures/<fnv64>-<len>.<ext>, preview.png, then unknown members kept from a newer writer. JSON is canonical (sorted keys, shortest numbers). Saving is byte-identical and atomic (temp file, sync, rename, directory sync). Loading is all or nothing and checks the container, names, CRCs, versions (different major refused, newer minor loads with a warning), the tree and every mesh member's counts before allocating. Deflate is refused rather than adding an inflate dependency. Unknown members and fields are preserved on the next save (unknown fields inside nodes are not). The full layout is in docs/FILE-FORMAT.md.

### crates/fsh-format/src/journal.rs, session.rs · crash journal and recovery
- refers-to: crates/fsh-format/src/session.rs :: Session, recover, RecoverableSession, RecoveryStrategy; src/journal.rs :: Journal, replay, replay_editor
- kind: rationale
- logged: v0.2.0 · 2026-12-02
One directory per session with a held lock, the origin document, journal.jsonl and four rotating snapshots. The session rebases (new origin) when a line would pass 8 MiB or when undo, redo, merge or a group end reaches past the origin, so undo older than the last rebase is lost after a crash while the visible state stays exact. Recovery tries origin plus journal, then the newest matching snapshot plus later entries, then the newest snapshot. `replay` returns `(Document, History)` but `Editor` cannot take a history, so use `replay_editor`; seam: `Editor::from_parts(doc, history)` in fsh-scene. Selection is not journalled. fsh-commands must call the matching `Session::record*` after every successful `Editor` call.

### crates/fsh-format · verification
- refers-to: crates/fsh-format :: (crate)
- kind: verification
- logged: v0.2.0 · 2026-12-02
`cargo check -p fsh-format` and clippy clean. Scratch (/home/claude/targets/format/scratch): saves identical twice and after reload; a newer minor kept unknown fields; a newer major refused with both versions named; 13 malformed files each refused with a named error; 33205 damage trials, 0 panics; journal recovery equal in document and history at every undo step. `unzip -t` and Python `zipfile.testzip()` accept the files.

### crates/fsh-format/src/platform.rs, project.rs, session.rs · wasm-safe clock and process id
- refers-to: src/platform.rs :: set_wall_clock, now_ms, process_id, HAS_FILE_SYSTEM, need_file_system; src/project.rs :: atomic_write, load_file; src/session.rs :: Session::start, recover
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`std::process::id()` and `SystemTime::now()` trap on wasm32, and `atomic_write` and the session journal called them. Both now go through platform.rs: `process_id()` (0 on wasm32), `now_ms()` (the host's wall clock once `set_wall_clock(fn() -> u64)` installs one, else 0 on wasm32). On wasm32 `atomic_write`, `load_file`, `Session::start` and `recover` answer "this build has no file system" instead of panicking; in-memory `save_bytes` and `load_bytes` work unchanged. Verified with `cargo check --target wasm32-unknown-unknown -p fsh-format` and `-p fsh-wasm`, and a Node probe of a wasm32 build: the four calls returned that error, a save and load round trip of 1,752 bytes matched, and the control `std::process::id()` trapped. Natively a killed engine's session was listed by `recover_list` with its real start time and pid. `lib.rs` allows `clippy::drop_non_drop` on wasm32 only (File has no Drop there).

### crates/fsh-format/src/project.rs, lib.rs · kept CAD sources under sources/
- refers-to: src/project.rs :: Project::keep_source, source_bytes, prune_sources, source_member, check_source_member, SOURCES_PREFIX, MAX_SOURCE_BYTES, Preserved::sources
- kind: decision
- logged: v0.6.0 · 2026-12-02
A STEP or IGES file imported through fsh-cad is kept inside the project so `scene.retessellate` works after the original is moved or deleted: `Project::keep_source(bytes, ext)` answers `fshot:sources/<16 hex digits of FNV-1a 64>.<ext>` and refuses files above 64 MiB (`MAX_SOURCE_BYTES`; such a file stays referenced by its path). Storage is the new field `Preserved::sources`, not a `Project` field, because every `Project {..}` literal in fsh-commands' engine.rs would have broken and engine.rs already carries `preserved` through `file.save` and `file.snapshot`. The manifest gains a `sources` list, written only when non-empty, and the members are written after the textures and before `preview.png`; loading checks the name, the size and that the content hash matches the name. No format version change: saves without sources are byte-identical to 0.4.0's, and the 0.4.0 reader keeps a source member through its own resave as an unknown member. Kept sources are not dropped from the session when an import is undone, since undo could bring the nodes back; since the polish pass a save writes only the sources some node names (`referenced_sources`, logged below).

### crates/fsh-format/src/project.rs, sha256.rs · texture members named by SHA-256
- refers-to: src/sha256.rs :: sha256, sha256_hex; src/project.rs :: texture_member, TEXTURES_PREFIX, MAX_EMBED_TEXTURE_BYTES, Project::embed_texture
- kind: decision
- logged: v0.6.0 · 2026-12-02
Embedded textures are now written as `textures/<first 32 hex digits of SHA-256>.<ext>` (`texture_member(bytes, ext)`); `embed_texture` uses that name and refuses images above 256 MiB (`MAX_EMBED_TEXTURE_BYTES`). Loading accepts both the new name, checked by SHA-256, and the 0.2.0 name `<fnv64>-<length>`, checked as before, so older projects open and resave byte-identical. SHA-256 is written in-house (FIPS 180-4) rather than adding a hashing crate; it equals `sha256sum` on 13 files of 0 to 100,000 bytes. Engines older than this change refuse a file holding the new member names ("is not named <hash>-<length>"); files without textures are unaffected. The material member's known fields come from `fsh_scene::MATERIAL_FIELDS` (`let mat_known = ... MATERIAL_FIELDS ...` replaced `keys_of(&Material::default())`, which no longer named `slots` and `graph`), so slots and graphs reload as live fields instead of preserved unknowns.

### crates/fsh-format/src/session.rs · sources in the crash journal
- refers-to: src/session.rs :: Session::keep_sources, Session::start, Recovered::sources
- kind: decision
- logged: v0.6.0 · 2026-12-02
A session folder holds kept CAD sources as files `sources/<hash>.<ext>`, written once each with the same name and hash check as project members; origins and snapshots are unchanged. `Session::start` copies the project's sources in, `keep_sources` adds new ones, and recovery reads the folder into `Recovered::sources` (a damaged copy is left out with a note), which fsh-commands puts back into `Preserved::sources`. Embedded textures reach the journal the existing way: the import code hands the session the textures and writes a snapshot when a new member arrived and no history group is open (restarting the journal instead left a zero-command session that recovery deletes, losing the import).

### crates/fsh-format · verification of sources and texture names
- refers-to: crates/fsh-format :: (crate)
- kind: verification
- logged: v0.6.0 · 2026-12-02
Against the 0.4.0 writer copied out of git: saves without sources were byte-identical; base files resaved identically; the 0.4.0 reader kept a source member through its own resave; a 65 MiB source and a damaged member were refused. A gearbox STEP import saved, reopened and resaved byte-identically with the source member equal to the STEP. Texture names: projects with glTF (11 models), OBJ, 3MF and FBX textures saved, were copied to a fresh folder, reopened by a new engine with every `fshot:` texture present, and resaved identically; an old-style project with a `<fnv>-<len>` member and a slot loaded and resaved byte-identically. Crash journal: an engine killed after a CAD import and a rename recovered by journal (5 entries, undo depth 2) with the STEP deleted, and retessellation worked from the recovered source; an engine killed after importing a textured GLB and an OBJ recovered with every member. `cargo check --target wasm32-unknown-unknown -p fsh-format` passes.

### crates/fsh-format/src/project.rs · a save writes only referenced sources and keeps the environment's member
- refers-to: src/project.rs :: referenced_sources, encode, prune_sources
- kind: decision
- logged: v0.6.0 · 2026-12-02
`referenced_sources(&Document)` collects the `fshot:sources/...` names that some node's `source.cad` metadata holds, and `encode` writes only those `sources/` members (and lists only those in the manifest). Pruning happens in the writer rather than on the kept project, so the session can still bring a source back when an undo restores its parts (imp-cad's reason for never pruning); `prune_sources` uses the same helper and is still unused. Run (polish): saves after an import, its removal, undo and redo held 1, 0, 1 and 0 source members, and the reopened undo save re-tessellated. `encode` also keeps the `textures/` member that an embedded environment image names (`environment.source.path = "fshot:textures/..."`), which is not a material texture and would otherwise be dropped (QA pass).

## fsh-cad

### crates/fsh-cad · a client of FormCAD's kernel worker
- refers-to: native/Cargo.toml :: members; crates/fsh-cad/Cargo.toml; src/lib.rs; src/error.rs :: CadError, CadError::code
- kind: decision
- logged: v0.6.0 · 2026-12-02
STEP and IGES are read by FormCAD's kernel worker (OpenCascade 8.0.1 behind a JSON-lines protocol), run as a child process, rather than by a CAD kernel linked into the engine. The crate depends on fsh-core, fsh-io and serde_json only (no new external dependency), produces an `fsh_io::RawScene` so the clean-up pass and `scene.import` are shared with every other format, reports progress and honours cancel through `fsh_io::Watch`, and is a native-only dependency of fsh-commands (it is not in the wasm32 tree). Errors are `CadError` (Missing, Start, Exited, Timeout, Protocol, Worker, File, Cancelled) with `code()` and `From<CadError> for fsh_io::IoError`. The engine never downloads the worker: the service or `./formshot cad fetch` does, and checks it.

### crates/fsh-cad/src/locate.rs, client.rs · finding and talking to the worker
- refers-to: src/locate.rs :: locate, Located, cache_dir, workers_dir, installed; src/client.rs :: Worker::start, Worker::call, Worker::hello, Worker::shutdown, PROTOCOL
- kind: decision
- logged: v0.6.0 · 2026-12-02
Search order: `FORMSHOT_CAD_WORKER` (a program, or a `.py` script run with the `venv` python beside it, else python3), then `formcad-kernel[.exe]` beside the running executable, then the newest tag folder (numeric sort) under `<cache>/formshot/workers/<tag>/formcad-kernel`. The cache is `FORMSHOT_CACHE`, else `$XDG_CACHE_HOME` or `~/.cache` (Linux), `~/Library/Caches` (macOS), `%LOCALAPPDATA%` (Windows); the service and the script use the same rules. The client writes `{"id", "method", "params"}` lines and reads `{"id", "result"}` or `{"id", "error": {"message"}}`; replies with another id and lines that are not JSON are skipped, as FormCAD does. `hello` must answer `protocol: 2` (`PROTOCOL`; a missing number is accepted as an older worker). Timeouts: `FORMSHOT_CAD_TIMEOUT` seconds per request (default 600) and for hello `FORMSHOT_CAD_HELLO_TIMEOUT` (default 120 s since the polish pass; it was a fixed 90 s, which cold starts on a loaded machine passed). On cancel or timeout the child is killed; its stderr tail is quoted in errors. The worker sends no progress, so progress is reading 0 at start, 0.02 after hello, 0.1 after the open, then 0.1 + 0.9 * body / bodies.

### crates/fsh-cad/src/mesh.rs, quality.rs · tessellation files and quality
- refers-to: src/mesh.rs :: parse; src/quality.rs :: Quality, from_json, to_json, to_text, from_text, deflection, custom
- kind: decision
- logged: v0.6.0 · 2026-12-02
`tessellate {id, linear, angular, path}` writes a `.mesh` file: an 18-word header (magic FCBM 0x4D424346, version 1, vertex, triangle, face, edge and edge-point and snap counts, 8 section offsets, total bytes, CRC-32 of the body), a 6-float bounding box (96 bytes in all), then float32 positions and normals, u32 indices, a face index per triangle and a face table `{face, first, count, kind}`; edges and snaps are not read. Above 4M triangles the worker answers "too fine" and fsh-cad retries with the linear deflection times 4, at most twice, with a warning. Quality presets are our own choices from measured results; chord is the largest triangle-to-surface distance as a fraction of the model's bounding-box diagonal, sent as `linear` in mm with a floor of 1e-4 mm, and angle is in degrees, sent in radians: draft 0.002 and 30, medium (default) 0.0005 and 20, high 0.00015 and 12, ultra 0.00005 and 6, custom `{chord, angle}` with 0 < chord <= 0.1 and angle 1..90. Node metadata stores the quality as text: the preset name or `chord,angle`.

### crates/fsh-cad/src/read.rs · bodies, colours and shared shapes
- refers-to: src/read.rs :: read, ReadOptions, CadRead, MeshTag, Body, CadFormat::detect, is_cad_path
- kind: decision
- logged: v0.6.0 · 2026-12-02
`read(path, &ReadOptions{quality, timeout, hello_timeout, worker}, &Watch)` opens the file with `xde_read {path, unit: "mm", pmi: false}` (older workers: `open_step`, `open_iges`), tessellates each body, and answers `CadRead {scene, tags, node_body, bodies, shared, format, diagonal_mm, linear_mm, angular_rad, occt, tag}`: a RawScene in metres, `unit = Metre`, `up_axis = Z`, assembly groups with identity transforms, body nodes carrying world placement, one RawMaterial per colour (the worker's `rgb` is linear), and one `MeshTag {body, slot}` per mesh. Bodies sharing a `def` label are tested for sharing: the affine map from four well-spread corresponding vertices of the two tessellations is solved and every vertex checked within a tolerance; if it holds the second body becomes the first body's mesh plus a node transform (the gearbox's four bolts share one mesh). A per-body `face_rgb` list, when a worker sends one, splits a body into one mesh per colour. Instancing in the clean pass stays off for CAD so the tags remain one per mesh.

### crates/fsh-cad/src/scan.rs, probe.rs · what the file says without the worker
- refers-to: src/scan.rs :: step, iges, step_face_colours, Header, IgesSolid, StepSolid; src/probe.rs :: probe
- kind: decision
- logged: v0.6.0 · 2026-12-02
The worker (formcad_kernel.py and kernel_xde.py in FormCAD) reports no progress, no face colours, no colours or names for IGES bodies (they come back as "<root> N" with `rgb: null`) and no instance matrices; these are asks for FormCAD's owner, and FormCAD was not edited. fsh-cad fills two gaps from the file itself. IGES: manifold solids (entity 186) in directory order with their colour (standard numbers 1 to 8 or a 314 definition, percent sRGB, linearised) and name (406 form 15, else the directory label), applied only when the solid count equals the body count, else a warning. STEP: STYLED_ITEM and OVER_RIDING_STYLED_ITEM on ADVANCED_FACE and FACE_SURFACE followed to COLOUR_RGB (sRGB, linearised) or a pre-defined colour name, listed per MANIFOLD_SOLID_BREP outer shell in shell order (the order the worker numbers faces); each body takes the face colours of the one solid with its face count, otherwise keeps its body colour with a warning; files above 256 MiB are not scanned; inner shells are not read. `probe(path, &ReadOptions, use_worker, &Watch)` reads the header (schema, name, writing system, declared unit, entity counts) and, with the worker, `xde_read` only (no tessellation): bodies, groups, faces, distinct shapes, colours in the file and the OCCT version; without the worker it answers the header with `worker: false` and the reason.

### crates/fsh-cad · verification
- refers-to: crates/fsh-cad :: (crate)
- kind: verification
- logged: v0.6.0 · 2026-12-02
With the real worker occt-8.0.1 for x86_64 Linux (7061 files, 1002 MB unpacked, fetched and verified by `setup/cad_worker fetch`; hello in 1.9 s): a gearbox STEP written by the worker's own `xde_write` gave 11 nodes, 4 colours and 4 bolts on 1 mesh, at 1802, 5388, 16192 and 53090 triangles for draft, medium, high and ultra (2 to 3 s each, mostly worker start); its IGES twin gave 8 flat bodies with no colour before scan.rs existed; afterwards a second sample, gearbox_a.iges, imported as Housing, Shaft, Bolt 1 to 4 and Knob with materials #7C95CB, #DADADD, #595959 and #E75959, 3 parts shared. MIT samples from mikedh/trimesh at 28802bd: featuretype.STEP 2276 to 17158 triangles; box_sides.STEP 10 bodies, 4 shared; two_color_cube.STEP read as two meshes, red and blue, after scan.rs; two_color_lines.STEP refused ("its one body is curves or points only"). A fine read (68,348 triangles, 5.4 s) cancelled at 1.8 s ended in 2.2 s with no worker process left; `FORMSHOT_CAD_TIMEOUT=1` gave `cad_worker_timeout` and killed the worker. A stand-in worker produced garbage lines, wrong ids, a damaged mesh, a crash, a missing result, a non-list of bodies, protocol 3, a slow answer and a cancel, each refused by name. `cargo clippy -p fsh-cad --all-targets -- -D warnings` clean. Not run: macOS and Windows (the `.exe` and `%LOCALAPPDATA%` paths are untested); progress inside one body's tessellation does not exist.

### crates/fsh-cad/src/read.rs, lib.rs · FORMSHOT_CAD_HELLO_TIMEOUT
- refers-to: src/read.rs :: HELLO_TIMEOUT_ENV, HELLO_TIMEOUT_SECS, hello_timeout, ReadOptions::default
- kind: decision
- logged: v0.6.0 · 2026-12-02
Cold worker starts on a loaded machine passed the fixed 90 s hello wait several times (cad-ui's runs). `hello_timeout()` reads `FORMSHOT_CAD_HELLO_TIMEOUT` (positive integer seconds) and defaults to 120 (`HELLO_TIMEOUT_SECS`); every worker start uses it: reads, probes and the `cad.status` probe. Run with a silent fake worker: with 3 and 7 the import and `cad.status` stopped after 3 s and 7 s, and the real worker still answered. The 120 s default itself was not timed.

## fsh-render-cpu

### crates/fsh-render-cpu/src/integrator.rs, lights.rs · the path tracer
- refers-to: crates/fsh-render-cpu/src/integrator.rs :: IntegratorSettings, Ctx::sample; src/lights.rs :: Lamp, LightSet; src/geometry.rs :: surface_inputs
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Deterministic: every number comes from `PixelSampler::new(y*width+x, sample, seed)` with fsh-core's dimension layout, and the tiles are ordered, so 1 and 2 threads give bit-identical buffers. One light sample per vertex, with the environment as one entry of the light selection (share clamped to 0.2..0.8 when lamps exist), power-heuristic MIS. Lamps have no geometry and never block. Emissive surfaces are found by BSDF sampling only. Bounces: 8 reflections, 12 transmissions, roulette from vertex 3. Indirect clamp 10 and a roughness floor of 0.3 after the first diffuse bounce. Opacity is stochastic pass-through, and transparent shadows are off.

### crates/fsh-render-cpu/src/sky.rs, env.rs, develop.rs, denoise.rs · environment, develop, denoiser
- refers-to: crates/fsh-render-cpu/src/sky.rs; src/env.rs :: EnvImage, EnvMap; src/develop.rs :: Image; src/denoise.rs; src/renderer.rs :: build_environment
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Sources: procedural sky and sun (own single-scattering model, E0 = 5 scene units so a white card reads about 0.8 at exposure 0), the studio sweep (`EnvironmentSource::Studio`, or the older `Hdri { path: "builtin:studio" }`), an HDR image passed in by the caller through `set_environment_image`, or a uniform colour. Shadow catcher: an analytic plane at `ground.height`, seen from camera and pure-specular chains, never lighting the product, with an optional GGX mirror reflection of the product. Develop: ACEScg mean times 2^exposure to linear sRGB, then PBR Neutral, AgX (minimal AgX fit), ACES (Hill fit), sRGB clip or Raw. The denoiser is five a-trous levels with SVGF edge-stopping on albedo-demodulated radiance, on a copy, alpha not denoised.

### crates/fsh-render-cpu · stubs and verification
- refers-to: crates/fsh-render-cpu :: (crate)
- kind: verification
- logged: v0.2.0 · 2026-12-02
Not done: adaptive sampling, emissive-triangle sampling, light tree, IES, caustics, media, volume absorption, cutaways, textures, region reset (every update but `update_display` resets). fsh-commands should load HDRIs and route `ChangeLevel::Display` to `update_display`. Clippy: 19 deliberate `neg_cmp_op_on_partial_ord`. Scratch (/home/claude/targets/rendercpu/scratch): four spheres, a rect light, the catcher and the studio at 640x480, 64 spp, 1 thread 70.1 s and 2 threads 78.3 s on a shared box; float buffers bit-identical; the picture was looked at (light, shadows, reflections, glass and coat as expected, no firefly at 64 spp).

### crates/fsh-render-cpu/src/renderer.rs, clock.rs · inline execution and the host clock
- refers-to: crates/fsh-render-cpu/src/renderer.rs :: Execution, Renderer::set_clock, render_pass_scaled, set_resolution_scale, film_size, scaled_size, MIN_RESOLUTION_SCALE; src/clock.rs :: Clock, default_clock
- kind: decision
- logged: v0.3.0 · 2026-12-02
`Execution` is `Pooled(n)` or `Inline`; wasm32 forces `Inline`, which makes no rayon call from this crate. fsh-accel's BVH build still uses rayon, so a native inline renderer still starts rayon's global pool (measured 1 thread before, 3 after); on wasm32 rayon-core falls back to the current thread. Time comes from `Clock = fn() -> f64`: `default_clock()` reads `Instant` natively and stands at 0 on wasm32 until the host installs one (`set_clock`), because `Instant::now()` panics on wasm32-unknown-unknown. A reduced-resolution pass renders a film of `max(1, round(side * s))` per side for s in [1/16, 1]; the camera keeps the output aspect (`CameraModel::with_aspect`), and `develop()` returns the output size, upscaled `Nearest` or `Bilinear` (default) from the film. `means()`, `instance_ids()`, `reset_region()` and `denoised()` work in film pixels.

### crates/fsh-render-cpu/src/film.rs · adaptive sampling, region reset, first-hit ids
- refers-to: crates/fsh-render-cpu/src/film.rs :: PixelSums.retired, PixelSums.instance, AdaptiveSettings, relative_error, update_adaptive, PixelRect, clear_region, instance_ids, NO_INSTANCE; src/renderer.rs :: reset_region, update_materials, instances_rect, Stats
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Adaptive: `err = sqrt(max(lum_sq/n - L^2, 0)/n) / max(L, lum_floor)`, infinite below 2 samples; a pixel retires when its count reaches the warm-up (16, at least 2), its error is under the threshold (0.02) and no 8-neighbour past the warm-up exceeds revive (4) times the threshold. Retirement is recomputed from the film sums after every pass, with no state of its own. With adaptive on, `Stats.samples` is `requested` (samples asked of active pixels by complete passes), so a loop `while samples < target` stays finite and monotone; `min_samples`, `max_samples` and `converged` report the spread. Region reset clears sums only and keeps timings; `update_materials` keeps the BVHs and the film when meshes, transforms and visibility match and rebuilds the light table, so pixels outside the rectangle keep stale reflections of the old material: pad with `PixelRect::padded`. The first-hit id buffer holds snapshot instance indices from the pixel-centre pinhole ray taken when a pixel's count is 0, `NO_INSTANCE` for a miss or when the catcher is nearer; records are looked up by `Hit::instance_id` (commit 6493d8c corrects f773fe8, which had kept the acceleration index).

### crates/fsh-render-cpu/src/emissive.rs, lights.rs · emissive surfaces as lights
- refers-to: crates/fsh-render-cpu/src/emissive.rs :: EmissiveTriangle, EmissiveSet; src/lights.rs :: LightChoice, LightSet, Lamp::record, LightSet::export; src/integrator.rs :: sample_light, IntegratorSettings.emissive_lights
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Instances whose emission times opacity is not black and which every indirect ray type sees become one light slot after the lamps, weighted by the sum over triangles of `lum(E) area sides / max(|centroid - centre|^2, r^2)`. Inside the slot a triangle is chosen by power from the light-choice number rescaled inside its slot (`u' = clamp((t - cdf[k]) / p_k, 0, 1 - eps/2)`), so no new sampler dimension is used. Barycentrics are `uniform_triangle(u)`; radiance is `Bsdf::new(..).emission(-wi) * opacity`, the same coat and fuzz attenuation and front-side rule as a hit; pdf `d^2 / (|n . wi| area)` times the selection probability. Hits on an emitter after a non-delta bounce are MIS-weighted against that pdf. `sample_light` is shared by next-event estimation and the shadow catcher, so an emissive panel now casts catcher shadows.

### crates/fsh-render-cpu/src/spec.rs · the specification the GPU port follows
- refers-to: crates/fsh-render-cpu/src/spec.rs :: DRAW_ORDER, catcher_dim, invert_cdf, EnvTable, LampKind, lamp_flags, LampRecord, LightTable, CameraTable; src/renderer.rs :: environment_table, light_table, camera_table
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`spec` is a public module so the GPU engine can check its own tables against the CPU's instead of copying private code. `DRAW_ORDER` lists every sampler draw with its condition: DIM_PIXEL 0 and DIM_LENS 2 (2D); per path vertex `bounce_dim(v, o) = 6 + 8v + o` with BSDF 0, LIGHT 2, LIGHT_SELECT 4, LOBE 5, ROULETTE 6, SPARE 7; catcher probes `64 + 4v + o`. The vertex counter rises on every BSDF bounce, opacity pass-through and catcher mirror bounce. The step order of `Ctx::sample`, the clamp rule (indirect contributions scaled to `10 rr_scale` in summed RGB, direct never clamped, NEE flagged by `direct`, hits by `arrive_direct`), the light-selection table (environment share clamped to 0.2..0.8), lamp and sun sampling, the catcher rule and the ray offset rule are written out in full in [docs/GPU-ENGINE.md](../docs/GPU-ENGINE.md); the code here is the authority when they differ.

### crates/fsh-render-cpu · verification of the turn-2 changes
- refers-to: crates/fsh-render-cpu :: (crate)
- kind: verification
- logged: v0.3.0 · 2026-12-02
Release program outside the repo, 2-core shared box. Sample scene 240x160 at 8 spp: float buffers bit-identical for `Pooled(1)`, `Pooled(2)` and `Inline`, denoised develop identical too, sample-scene hash 103ecc3c0cc449f3 unchanged across every commit. Adaptive at 64 requested spp: 58.3% of pixels retired, mean 38.9 spp, mean absolute difference to a 512 spp reference 0.00653 against 0.00781 for uniform 39 spp. Region reset: 35094 of 35094 outside pixels kept their bits and 3306 of 3306 inside were cleared; `update_materials` took 0.003 ms. Emissive scene (962 emitting triangles): NEE with MIS and BSDF-only references agree on mean luminance (0.08538 against 0.08525); variance over 8 seeds at 16 spp 3.36e-3 with MIS against 1.08e-2 without. Interaction at 480x320: a 1-spp pass 629 ms at scale 1, 176 ms at 0.5, 54 ms at 0.25. wasm32: `cargo check` and clippy pass; a cdylib probe under node 22 trapped in fsh-materials' threaded table build until that loop was made serial, then rendered 60x40 at 2 spp in 1.56 s with bits differing from native (libm differs). Clippy: 0 warnings for the crate (19 before). Not in the CPU path either: textures, IES, light tree, volumes, cutaways, caustics through the catcher.

### crates/fsh-render-cpu/src/geometry.rs, integrator.rs, emissive.rs, renderer.rs · material programs at hits
- refers-to: src/geometry.rs :: instance_inputs, instance_program, InstanceData::program, Geometry::hit_context, Geometry::shade, uv_derivatives; src/integrator.rs :: CONE_MIN_COS, cone_widening; src/emissive.rs; src/camera.rs; src/renderer.rs :: Renderer::set_textures, Renderer::textures
- kind: decision
- logged: v0.6.0 · 2026-12-02
Constant materials take their inputs from `program.base` and then the part tint (replace `base_color`, sanitise again), as the GPU builds them (commit b902a15 moved this from `surface_inputs(params)`; they differ only when a slot or graph folds into the base, and the contract says base); renders of every template are byte-identical to the 0.4.0 engine with and without tints. A non-constant material keeps its `Arc<Program>` on the instance; at a hit `Geometry::hit_context` builds the `HitContext`: object position from the mesh corners, object normal from interpolated normals or the triangle normal, uv sets with one entry per vertex (contiguous from set 0, up to 4) read as stored, dP/du and dP/dv from uv set 0 by the triangle solve (an orthonormal frame around ns when the mapping is missing or `|det| < 1e-12`), the mesh tangent interpolated, transformed and made orthogonal to ns, its sign negated on mirroring instances. `Geometry::shade` runs `Program::evaluate` with the renderer's `TextureSet` and then the tint; its normal is the BSDF frame's and the first-hit normal AOV's; eta is `Bsdf::relative_ior` of the evaluated inputs. The anisotropy tangent of the frame stays zero, as before. Emissive light selection still weighs triangles by the constant emission, but a sampled point on a programmed emitter evaluates the program (footprint 0), so textured emission agrees between light samples and hits. Footprints are ray cones (Akenine-Moller et al., Ray Tracing Gems ch. 20): perspective spread `atan(2 tan_y / film_h)`, orthographic width `2 half_h / film_h`, width grows by spread times distance per segment (opacity pass-through and the catcher mirror included), footprint `|width + spread * distance| / max(|ng . dir|, 0.05)`, and after a bounce spread grows by `2 r^2` with r = 1 for diffuse lobes, the specular roughness for glossy ones and 0 for delta lobes; no curvature term. `Renderer::set_textures(Option<TextureSet>)` resets accumulation. Verification (tex-cpu): eight template renders and a five-tint sample byte-identical to the 0.4.0 engine; BoxTextured, TextureCoordinateTest, TextureTransformTest, AlphaBlendModeTest and NormalTangentMirrorTest pictures looked at and in place; bump from a height map and a normal map computed from the same heights shade alike (mean 0.03 of 255). A tilted normal map on flat geometry can send mirror reflections below the geometric surface, which the BSDF rejects, so smooth metals show a dark rim there.

### crates/fsh-render-cpu/src/geometry.rs, integrator.rs, spec.rs · thin film and dispersion, and where they meet programs
- refers-to: src/geometry.rs :: surface_optics, instance_optics, InstanceData::optics; src/integrator.rs; src/spec.rs :: DRAW_ORDER; fsh-materials :: Bsdf::new_optics, dispersion_channel
- kind: decision
- logged: v0.6.0 · 2026-12-02
Each instance carries `optics: Optics` from its material's `params` (`surface_optics`) beside its program; optics are never driven by programs. The integration of the texture and optics work fixed the order at a hit: first the shaded inputs (the program's when the instance has one, with the cone footprint, else the constant inputs) and its eta; then roughness regularisation and the opacity pass-through; then, for a dispersive, transmissive, not thin-walled instance, the hero channel from `DIM_WAVELENGTH` shifts the evaluated `specular_ior` to `n_c` (so a textured ior still disperses) and sets eta; then the BSDF is built with `Bsdf::new_optics` when the instance has a film, else `Bsdf::new`. `spec::DRAW_ORDER` lists the dispersion channel draw. Verification (optics): every template and a scene of four library glass, water and acrylic presets render byte-identically to the 0.4.0 engine at each step (12 of 12 files); pictures of soap bubbles, the six anodised titanium and two pearl presets, an SF11 prism (three slit images) and a diamond (coloured fire) looked at.

### crates/fsh-render-cpu/src/integrator.rs · clamping bent normals
- refers-to: src/integrator.rs :: clamp_bent_normal
- kind: decision
- logged: v0.6.0 · 2026-12-02
Steep normal or bump maps sent mirror directions below the geometric surface, which the BSDF rejects, so polished metals showed black rims (NormalTangentMirrorTest's gold columns). A normal that a material program changed is now bent towards the geometric normal (facing the viewer) just enough that the mirror reflection of the view direction stays 0.01 above the horizon, after Keller et al. 2017 (the technique used in Iray). Normals no program touched are left alone, so the templates stay byte-identical. The GPU integrator has the same function.

## fsh-commands

### crates/fsh-commands/src/catalogue.rs, alias.rs · one catalogue, one alias table
- refers-to: crates/fsh-commands/src/catalogue.rs :: ENGINE_COMMANDS, catalogue_value; src/alias.rs :: ALIASES, translate; src/lib.rs :: catalogue, VERSION
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The catalogue has 75 entries: 39 document commands from fsh-scene, 25 engine commands (app, selection, history, camera.frame, file, render) and 11 alias entries (node.set_visible, node.set_locked, node.rename, node.remove, document.new, open, import, save, close, undo, redo) listed with `alias_of`. Its shape is `{engine, version, format_version, commands, aliases}`; each command carries `name`, `group`, `description`, `args` and `inputSchema` (the same JSON Schema), `change` (none, display, region or full), `mutates`, `mergeable` and `annotations.readOnlyHint`, true only for app.version, app.catalogue, scene.summary, render.status and render.frame. Every rename and the window's short argument forms (camera.set, environment.set, image.set_style, render.set_settings, used when `values` is absent) live in `ALIASES` alone and are published in the catalogue, so the window, the command line and MCP all see the same mapping.

### crates/fsh-commands/src/engine.rs, summary.rs · the session, ids and replies
- refers-to: crates/fsh-commands/src/engine.rs :: Engine, dispatch, render_still, StillOptions, StillReport, encode_image, parse_tone_map; src/summary.rs; src/util.rs :: numeric_keys; src/error.rs :: EngineError
- kind: rationale
- logged: v0.2.0 · 2026-12-02
The summary sends every id and key as a decimal string; before a document command runs, string ids in `id`, `ids`, `parent`, `key`, `mesh`, `material`, `mesh_key`, `new_ids` and `targets` become numbers, and replies list created ids as strings. `scene.summary` is exactly the window's shape plus extras (inherited visibility, depth, children, part mesh and material, cameras, ground, materials, counts, history labels). Mutating commands answer `{ok, name, change, created, merged, revision, dirty}` with the actual change level. Errors carry the engine's message and a stable `code()`; in dispatch mode they are `{"id", "error": {"message", "code"}}`, which the service maps to 422. Change levels: none refreshes only the sample target, display calls `update_display` and keeps samples, full and region re-flatten and `set_snapshot` (mesh BVHs reused by Arc identity); camera edits use `update_camera`; undo and redo use their outcome level. file.new builds templates and the `sample` demo (src/sample.rs, through `Editor::dispatch` only); file.import is one history group (import, root rename, framing when the document had no parts); GLB export (src/export.rs) writes visible parts and groups only. HDRIs: Radiance .hdr only, cached by path; a failure becomes a warning and the studio is used.

### crates/fsh-commands/src/render.rs · background render
- refers-to: crates/fsh-commands/src/render.rs :: RenderControl, Held, Status, Live, RenderState
- kind: rationale
- logged: v0.2.0 · 2026-12-02
One worker thread waits until running, not converged and no hold pending, locks the renderer, adds one pass and develops it into the kept frame. Passes are 1 sample for the first two, then sized to about 0.35 s from the measured time per sample, at most 16. A dispatch that must touch the renderer raises a hold count and the shared interrupt flag (fsh-render-cpu skips tiles not yet started), takes the lock, applies the change and releases. `has_renderer` is an atomic flag: an earlier version took the renderer mutex directly and starved behind the worker (dispatches waited 15 to 45 s); after the fix every dispatch in the script returned in under 31 ms while rendering. render.start `{width, height, samples}` sets a view override (clamped to 4096) without touching the document's size; render.stop keeps samples. render.frame caches its PNG by frame serial; with no frame `png_base64` is null, which the service turns into 204.

### crates/fsh-commands · stubs and verification
- refers-to: crates/fsh-commands :: (crate); crates/fsh-scene/src/editor.rs :: Editor::from_parts; crates/fsh-scene/src/settings.rs :: EnvironmentSource::Studio; crates/fsh-render-cpu/src/renderer.rs :: build_environment
- kind: verification
- logged: v0.2.0 · 2026-12-02
Not done: a region-specific reset (treated as full), journal wiring (fsh-format's `Session` is not driven by the engine yet; where the session root lives is still to decide), progress events (the window polls), loading `fshot:` embedded environment images. `selection.set` accepts ids that do not exist, and `render.still` holds the session lock for its whole run. Hand edits outside the crate: `Editor::from_parts(doc, history)` in fsh-scene, `EnvironmentSource::Studio` (serialised `{"kind": "studio"}`) with its arm in `Environment::validate`, and the `Studio` arm in fsh-render-cpu's `build_environment`. Through a real service on 127.0.0.1:8392 with the release binary as `FORMSHOT_ENGINE`: `/api/engine/catalogue` gave 75 commands, dispatch was 403 without the window key and 200 with it, `/api/render/frame` gave a 320x240 PNG, an unknown node gave 422, MCP tools/list gave 75 tools with 5 read-only. A dispatch script outside the repo drove every window command name and three refusals (nothing_to_undo, unknown_command, unknown_node). Clippy over the default members: fsh-core 3, fsh-materials 5, fsh-render-cpu 19, every other crate 0.

### crates/fsh-commands/src/view.rs, meshes.rs · viewport services
- refers-to: src/view.rs :: node_list, bounds, bounds_json, frame_values, PickCache, camera_ray, pick; src/meshes.rs :: MeshView, mesh_data; src/catalogue.rs :: view.pick, view.frame, view.bounds, scene.meshes, scene.mesh_data
- kind: rationale
- logged: v0.3.0 · 2026-12-02
fsh-commands now depends on fsh-accel for picking. `view.pick {x, y, width, height}` casts the active camera's pinhole ray (the same as `CameraModel`) through the CPU BVH, with mesh BVHs kept by mesh Arc in `PickCache`, and answers `{node, distance, point, normal, locked}`: visible parts only (hidden subtrees are not in the snapshot), ray flags ignored (a camera-invisible part is still pickable, as the raster modes draw it), locked parts reported with `locked: true`. `view.bounds {nodes?}` answers world `{min, max, center, radius}` and refuses an unknown node or an empty view. `view.frame {nodes?, fill?=0.8, width?, height?}` keeps the view direction, fits the bounds (orthographic cameras set `ortho_height`), takes the aspect from width and height when given, and is fenced by history barriers so it never merges with a `camera.set` drag. `scene.meshes {}` lists meshes `{key, vertices, triangles, revision}` and instances `{node, mesh, world (16 numbers, row-major), material, color (display sRGB), visible, selected}` with a content revision that moves when the instance listing or a mesh Arc changes (display colour included, so a base-colour drag moves it on purpose). `scene.mesh_data {key}` answers base64 little-endian f32 positions and normals and u32 indices, computing normals when the mesh has none; the service serves the same as binary.

### crates/fsh-commands/src/device.rs, render.rs · one renderer abstraction, interaction regimes
- refers-to: src/device.rs :: PreviewRenderer, DeviceInfo, devices, create, CpuPreview; src/render.rs :: Ctl.moving, Ctl.scale, set_interaction, Status.regime; src/catalogue.rs :: render.devices, render.set_device, render.interaction, render.status
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The render worker drives `Box<dyn PreviewRenderer>`, the one place a renderer is abstracted, so the CPU and the GPU engines plug in behind the same calls. `render.interaction {active}` tells the engine the camera is moving: passes drop to 1 sample at a reduced scale and `render.status` reports `regime` (moving, refining, settled), `resolution_scale`, `device` and `backend`. `render.devices` and `render.set_device {id}` list and select the device for the preview and for stills; ids are `cpu`, `gpu` (the best adapter) and `gpu:<n>`, and other unknown ids are refused. The choice is kept in the engine session only; the service re-sends stored preferences at each session start. Mutating replies carry `reset` (none, display, region, full).

### crates/fsh-commands/src/journal.rs · the crash journal, now driven
- refers-to: src/journal.rs :: CrashJournal::record, begin, end, barrier, restart, close; src/engine.rs :: Engine::set_journal_root, file.recover_list, file.recover
- kind: rationale
- logged: v0.3.0 · 2026-12-02
fsh-format's `Session` journal is finally driven by the engine: `Engine::set_journal_root(Some(dir))` starts a session folder under `dir`, every editor mutation is recorded after it applies (with history groups and barriers), a snapshot is written every 100 entries, and `Drop` closes the journal. A write failure stops the journal and is reported in `file.recover_list`, never raised into the command that caused it. `file.recover_list {}` answers `{sessions: [{session, project, app_version, started_ms, modified_ms, commands, journal_error}], journal: {root, session, error}}` (journal null when the engine keeps none); `file.recover {session}` restores the document and its undo history and answers the strategy used (journal, snapshot plus journal, or snapshot), notes, commands replayed and discarded. The CLI's `dispatch --journal DIR` (or `FORMSHOT_JOURNAL_DIR`) and the service (`<data>/sessions`) turn it on; fsh-py takes `Session(journal=...)`; the WebAssembly session keeps none (fsh-format's journal uses `SystemTime` and `process::id`, which panic on wasm32). There is no recovery dialog in the window yet: recovery is these two commands, reachable from the command line, MCP and the palette.

### crates/fsh-commands · viewport services verification
- refers-to: crates/fsh-commands :: (crate)
- kind: verification
- logged: v0.3.0 · 2026-12-02
Release build. `view.pick` at the centre of the sample (640x480) hit node 7, the gold sphere, at 3.13 m with the point on its 0.3 m radius; a corner missed; a locked part reported `locked: true`; a hidden part was not hit; width 0 was refused. `view.frame` gave change full, merged false, and the following `camera.set` did not merge into it. `scene.meshes` on the sample: 4 meshes, 18,444 triangles, 4 instances, equal to `formshot-engine info`. Crash: `dispatch --journal` killed with SIGKILL mid-session, then `file.recover_list` and `file.recover` restored the document and 3 undo steps (journal strategy, 9 entries), and the same through the service after killing its child. Clippy on fsh-commands and fsh-cli: only the existing `chunks_exact` lint in `encode_image`.

### crates/fsh-commands/src/gpu.rs, device.rs · device selection and the fallback ladder
- refers-to: src/gpu.rs :: adapters, preferred, refusal, open, GpuPreview, FEATURES_ENV, FAULT_ENV; src/device.rs :: devices, preferred_gpu, open, Opened, fallback_note, failure_note, RegionReset; src/render.rs :: Build, request, fall_back, note, failed; src/engine.rs :: resolve_device, set_device, StillJob
- kind: rationale
- logged: v0.3.0 · 2026-12-02
fsh-commands depends, natively only, on fsh-render-gpu and pollster; wasm32 builds get stubs that report no GPU. Adapters are enumerated once per process. `preferred` follows the GPU crate's order (discrete, integrated, virtual, other, CPU; non-GL first; ray queries). The ladder, top to bottom: (1) before a job, `Refusals::check` against the adapter's limits; a refused scene renders on the CPU and `render.set_device` replies with the reason as `note` while keeping `selected` as asked. (2) Opening the device and building the renderer run inside `catch_unwind`; a failure is recorded and the CPU takes over with a note. (3) A device error or loss during a pass makes the next pass fail with `gpu_failed`; the worker falls back to the CPU in place, the CPU finishes the job, and `render.devices` then lists that adapter unavailable, "failed earlier in this session", so `gpu` picks the next adapter. (4) A refused scene that stops being refused returns to the selected GPU. Stills (`render.still`, the CLI) run as a job on the render thread through the selected device and can fall back mid-render; `StillReport` carries `device`, `backend` and `note`. Renderer builds are requests made on the render thread, so a dispatch never waits on a GPU compile. `GpuPreview` honours resolution scale and adaptive sampling (adaptive only when the film is one band) but resets fully on material edits (the GPU renderer has no update without reset). Development switches: `FORMSHOT_GPU_FEATURES=allow` ignores Feature refusals (Limit refusals still fall back); `FORMSHOT_GPU_FAULT=refuse|open|pass` forces each rung of the ladder.

### crates/fsh-commands/src/render.rs · moving, ladder and settled
- refers-to: src/render.rs :: plan, Moving, Ladder, Full, SETTLE, set_viewport, Held::restarted_full; src/catalogue.rs :: render.viewport; src/engine.rs :: render.status fields
- kind: rationale
- logged: v0.3.0 · 2026-12-02
While the camera moves, passes are 1 sample at `scale = sqrt(budget / measured full-size sample cost)`, floored at 480 pixels on the long side, with 20% hysteresis; 150 ms after the last move (`SETTLE`) the regime turns to refining and climbs a ladder of 0.25, 0.5 and 1, skipping rungs below the moving scale or when a full pass already fits the budget; settled means the target is reached or every pixel converged. `render.viewport {quality?, budget_ms?, adaptive?}` sets the budget (smooth 16 ms, balanced 33 ms, sharp 66 ms) and adaptive sampling (default warm-up 16), answering `render.status`. `render.status` now carries state, samples, target, width, height, device, backend, selected, preparing, regime, resolution_scale, budget_ms, adaptive, min_samples, max_samples, converged_fraction and note. A region edit answers `region {rect, cleared, total}`: material edits on the CPU reset the instances' screen rectangle padded by 6 pixels and keep the rest; adaptive progress after a region reset counts from the reset. A race was fixed where convergence, set after releasing the renderer, could undo a newer start.

### crates/fsh-commands/src/clock.rs, engine.rs, summary.rs · one clock, the project snapshot, richer summaries
- refers-to: src/clock.rs :: set_clock, source, Moment; src/engine.rs :: file.snapshot, State.content, write_file; src/summary.rs :: nodes transform, world, trs, shape, size, camera fields; src/meshes.rs :: metalness, roughness, material_params
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Every timing goes through `clock::Moment`: natively `Instant`, on wasm32 standing still until the host installs a clock (`set_clock`, first call wins; the browser engine installs `performance.now()/1000`), because `Instant::now()` panics there; the CPU renderer gets the same clock. `file.snapshot {}` answers the current document as `.fshot` bytes (`fshot_b64`, bytes, revision, `content_revision`) with no preview picture and path, history and dirty untouched; it is how the window's engine copies the service's document exactly. `scene.summary` carries `content_revision`, which moves on every change except `camera.set` and `camera.set_active` and on every document install, so a poller can skip unchanged scenes. On wasm32 `write_file` refuses ("this build has no file system") instead of reaching fsh-format's atomic write, which panics on `process::id`. Summary nodes gain `transform` and `world` (16 numbers, row-major) and `trs`; lights gain `shape` and `size`; cameras gain position, target, up, projection, focal and sensor sizes, aspect, `fov_x`, `fov_y`, ortho sizes, focus and f-number; `scene.meshes` instances gain `metalness`, `roughness` and `material_params`. The catalogue has 87 entries: 39 document commands, 37 engine commands and 11 aliases.

### crates/fsh-commands · device and fallback verification
- refers-to: crates/fsh-commands :: (crate)
- kind: verification
- logged: v0.3.0 · 2026-12-02
Release CLI. `devices` without an ICD: cpu and gpu:0 (GL, llvmpipe); with lavapipe: cpu, gpu:0 Vulkan with ray queries, gpu:1 GL. `render sample --device gpu --samples 16 --width 320 --height 240` on lavapipe: `device: gpu:0 (Vulkan)`, 3.39 s including a 2.77 s scene build, 4,613,858 rays (CPU 4,613,856 in 5.86 s). Interaction on gpu:0 at 640x360: moving at 0.75 (the 480-pixel floor), refining at 1.0, samples accumulating while moving; adaptive on: converged fraction 0.52, 16 to 45 samples at 34 s. Each `FORMSHOT_GPU_FAULT` value drew on the CPU with the matching note; with `pass`, gpu:0 was lost, the CPU finished 16 of 16, `render.devices` listed gpu:0 unavailable, `render.set_device gpu` chose gpu:1 and a still there fell back with its own note. `file.snapshot` gave 549,663 bytes that `info` reads as 4 parts and 18,444 triangles; `camera.set` left `content_revision` at 2 and `environment.set` moved it to 3. Region edit at 320x240: a gold material change cleared 6,889 of 76,800 pixels. Not triggered: a real device loss (only the forced one); return to the GPU after a refusal clears; Windows, macOS, real GPUs.

### crates/fsh-commands/src/render.rs, device.rs, gpu.rs, engine.rs, catalogue.rs · render jobs, render.region and reply meta
- refers-to: src/render.rs :: job, frame, set_region, region; src/device.rs :: PreviewRenderer::set_region, NO_REGION, region_pixels; src/gpu.rs :: GpuPreview set_region; src/engine.rs :: render.region, render.status job region region_note, render.frame job, Engine::revisions, Engine::reply_meta; src/catalogue.rs :: render.region, envelope
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Render jobs: the session numbers each full restart (a new renderer, a full-film reset from an edit or camera move, a new preview size; not region resets or display changes), tags frames with the job, and resets the counters at once. `render.status` carries `job`; `render.frame` carries `job` and answers `png_base64: null` until the current job has a frame, so a client never shows the previous camera's picture (during an orbit on the CPU that is common, and the window keeps its last picture). `file.save` previews and `file.export_image` use the current job's frame only. `render.region {x, y, width, height}` (fractions 0..1) or `{clear: true}` answers render.status plus `ok`, `change: "none"` and `applied`; the region lives in the session and follows device and preview-size changes. The GPU preview applies it (and again after a snapshot changes the size); the CPU answers `applied: false` with `region_note` "render regions are not supported on this device yet (cpu)" and renders the whole image, because fsh-render-cpu has no public way to restrict passes to a rectangle. `render.status` gains `region {x, y, width, height, active} | null` and `region_note`. `Engine::revisions()` and `Engine::reply_meta()` give `{revision, content_revision}` for the dispatch transport, and the catalogue documents it in a top-level `envelope` section. The catalogue has 88 entries (render.region added). Verified through `formshot-engine dispatch`: after `render.start` 320x240, stop, `environment.set` and start, status read `job 2, samples 0` and frame null until the first new pass, on the CPU and on lavapipe (the old build reported the previous film's 5 samples and picture); with a region on gpu:0 the image converged to 32 samples in 0.8 s and the picture showed a clean band through the region, and after clear the whole film resumed and converged in 5.4 s.

### crates/fsh-commands/src/ext/mod.rs, engine.rs · command groups in their own modules
- refers-to: src/ext/mod.rs :: ExtCommand, commands, dispatch; src/engine.rs :: Engine::dispatch_value, State, Engine::changed, refresh_render, install_editor, import, clean_options, has_parts, title_from, frame_values; src/catalogue.rs :: catalogue_value
- kind: decision
- logged: v0.6.0 · 2026-12-02
From 0.5.0 on, each new command group lives in one module under `src/ext/` (import, cad, handoff, materials, library), so several people could write groups at once without touching the same lines. A module lists `ExtCommand {name, description, level, mutates, read_only, schema}` entries in `pub(super) static COMMANDS` and answers its names in `dispatch`, returning `None` for any other. The modules were reserved as empty files before their owners started (the reserved-module pattern), so ownership was settled by path. `catalogue_value` appends `ext::commands()` after the engine commands. `dispatch_value` needed `|| crate::ext::commands().any(|c| c.name == name)` beside the `ENGINE_COMMANDS` test: without it every ext name answered `unknown_command`, because the `other => crate::ext::dispatch` arm was unreachable. engine.rs opened what the groups need as `pub(crate)`: `State` and its fields `editor`, `path`, `kept`, `revision`, `content`, `journal`, `jobs`; `State::note`, `note_begin`, `note_end`, `note_sources` (new); `Engine::changed`, `refresh_render`, `install_editor`, `import`; `clean_options`, `has_parts`, `title_from`, `frame_values`. `dispatch_value` also calls `crate::ext::import::pump(self, &mut st)` before every command, and `install_editor` calls `crate::ext::import::document_changed(st)`. The catalogue now holds 114 entries by count of the tables (43 document, 38 engine, 22 ext, 11 aliases); `./formshot agents sync` regenerates the tool reference.

### crates/fsh-commands/src/engine.rs · Engine::import delegates
- refers-to: src/engine.rs :: Engine::import; src/ext/import.rs :: import_now; src/ext/import/run.rs :: prepare, apply
- kind: decision
- logged: v0.6.0 · 2026-12-02
`Engine::import` now sends CAD files to `crate::ext::cad::import` and everything else to `crate::ext::import::import_now`, whose `prepare` (read, clean, convert, merge, annotate, embed textures, without a document) and `apply` (one history group: the import, the root rename and framing, then `engine.changed`) split the old body so jobs can run `prepare` on a worker thread. The CAD branch must stay at the top. The `use fsh_io::{...}` line lost `ImportOptions` and `Watch`. The removed body, quoted in full:

```rust
    fn import(&self, st: &mut State, path: &Path, args: &Value, frame: Option<bool>) -> Result<Value> {
        let empty = json!({});
        let opts = args.get("options").unwrap_or(&empty);
        let clean = clean_options(opts)?;
        let import = ImportOptions { parent: None, wrap_in_group: get_bool(opts, "wrap_in_group").unwrap_or(true) };
        let was_empty = !has_parts(st.editor.document());
        let (cmd, report) = fsh_io::import_file(path, st.editor.document(), &clean, &import, &Watch::new())?;
        let label = format!("Import {}", get_str(args, "name").map(str::to_string).unwrap_or_else(|| title_from(path)));
        st.editor.begin_group(&label);
        st.note_begin(&label);
        let result = (|| -> Result<Outcome> {
            let out = st.editor.execute(cmd)?;
            st.note(&out);
            if let Some(name) = get_str(args, "name").filter(|n| !n.is_empty()) {
                let stem = title_from(Path::new(name));
                let roots: Vec<u64> = out
                    .created
                    .iter()
                    .copied()
                    .filter(|k| st.editor.document().node(NodeId::from_raw(*k)).is_some_and(|n| n.parent.is_none() && n.name == title_from(path)))
                    .collect();
                for r in roots {
                    let renamed = st.editor.dispatch("scene.rename", json!({"id": r, "name": stem}))?;
                    st.note(&renamed);
                }
            }
            if frame.unwrap_or(was_empty) {
                if let Ok(values) = frame_values(st.editor.document(), 1.15) {
                    let index = st.editor.document().active_camera_index();
                    let framed = st.editor.dispatch("camera.set", json!({"index": index, "values": values}))?;
                    st.note(&framed);
                }
            }
            Ok(out)
        })();
        let out = match result {
            Ok(o) => {
                st.editor.end_group()?;
                st.note_end();
                o
            }
            Err(e) => {
                if let Ok(back) = st.editor.abandon_group() {
                    st.note(&back);
                }
                return Err(e);
            }
        };
        let mut reply = self.changed(st, &Outcome { level: ChangeLevel::Full, ..out }, false);
        reply["name"] = json!("file.import");
        reply["report"] = json!({
            "triangles_dropped": report.triangles_dropped,
            "vertices_welded": report.vertices_welded,
            "unused_vertices_removed": report.unused_vertices_removed,
            "meshes_given_normals": report.meshes_given_normals,
            "instances_found": report.instances_found,
            "unit": report.unit.as_str(),
            "unit_guessed": report.unit_guessed,
            "up_axis": report.up_axis.as_str(),
            "warnings": report.warnings,
        });
        Ok(reply)
    }
```

### crates/fsh-commands/src/ext/import.rs, import/options.rs, import/run.rs, import/source.rs · options and source tracking
- refers-to: src/ext/import.rs :: COMMANDS, file_import_schema, file_open_schema, import_now, pump, dispatch; src/ext/import/options.rs :: ImportArgs::parse, CadQuality, properties; src/ext/import/run.rs :: prepare, apply, merge_under_group, payload_max_key; src/ext/import/source.rs :: annotate, absolute, import_top, file_name
- kind: decision
- logged: v0.6.0 · 2026-12-02
`file.import` keeps its 0.4.0 arguments and takes new top-level ones: `units` (auto, mm, cm, m, in, ft), `up_axis` (auto, y, z), `stand_on_floor`, `center`, `frame`, `merge`, `cad_quality` (draft, medium, high, ultra or `{chord, angle}`). `ImportArgs::parse` reads the old `options` object first (through `clean_options`), then the top-level names, which win; "auto" leaves the old value. Old calls give byte-identical documents and replies apart from the new `source.*` metadata (checked on five calls). `merge: true` guarantees one top group; otherwise several roots get a wrap group as before. The reply adds `options` (the resolved options) and `source` (the absolute path). Imported nodes carry `source.path` (canonical absolute path) and `source.node` (names joined by `/`, empty for a group holding the whole file); the import's top nodes also carry `source.options` (the geometry options with the resolved units and up axis) so a re-read cannot flip a unit guess. `file.open` of a model takes the same options (`file_open_schema()`); the catalogue's `file.import` and `file.open` schemas come from this module.

### crates/fsh-commands/src/ext/import/jobs.rs · import jobs
- refers-to: src/ext/import/jobs.rs :: Jobs, start, status, cancel, pump, document_changed
- kind: decision
- logged: v0.6.0 · 2026-12-02
`import.start` runs `prepare` (or fsh-cad's read for STEP and IGES, reading taking 90 % of `fraction`) on a worker thread against an empty document and answers `{job}` at once; the change is applied on the next dispatch by `pump`, because the worker cannot take the session lock (the Engine is not in an Arc). A result is never applied while a history group is open (stage `waiting`); jobs apply oldest first, one history group each, so an import is one undo step and one journal command. Cancel raises the Watch flag and drops the receiver, so a late result is discarded and the document stays untouched; a CAD cancel kills the worker. Jobs live in the engine's `State` (`Jobs {list, generation}`): they end with their engine (Drop cancels the running ones), another engine cannot see them, and `document_changed` (from `install_editor`: new, open, close, recover) cancels running jobs and marks them `stale`, with `error {code: "stale"}`; the pump also refuses any result from an older generation. Job ids come from one process-wide counter. On wasm32 the work runs inline. This replaced wave 1's process-wide table keyed by the engine's address, under which a dropped engine's job stayed until the process ended and another engine at the same address could apply it; removed:

```rust
static JOBS: Mutex<BTreeMap<u64, Job>> = Mutex::new(BTreeMap::new());
static NEXT: AtomicU64 = AtomicU64::new(1);

fn jobs() -> MutexGuard<'static, BTreeMap<u64, Job>> {
    JOBS.lock().unwrap_or_else(|p| p.into_inner())
}

fn owner(engine: &Engine) -> usize {
    engine as *const Engine as usize
}
```

### crates/fsh-commands/src/ext/import/probe.rs, reimport.rs · probe and re-import
- refers-to: src/ext/import/probe.rs :: (module); src/ext/import/reimport.rs :: (module), replace_mesh
- kind: decision
- logged: v0.6.0 · 2026-12-02
`import.probe {path, worker?}` changes nothing and answers `{path, bytes, name, format, units_declared, units_guess, unit_guessed, up_axis, up_axis_declared, bounds {min, max, size, size_m}, triangles, meshes, nodes, materials, textures, images_in_file, texture_slots, warnings}`; STEP and IGES go to `cad::probe` (triangles and meshes null, plus a `cad` block). `file.reimport {nodes?}` reads each source file again with its stored options and matches parts by `source.node`, then by a name unique on both sides, then by a shape unique on both sides (so a renamed part keeps its material). Matched parts keep transform and material and take the file's name only if the person had not renamed them; reshaped parts get the new mesh through `mesh.add` plus `scene.set_part_mesh`, so they keep their ids (wave 1 rebuilt them with new ids before that command existed); new parts arrive; missing parts are hidden and marked `source.missing = "true"`, cleared when they return. A file whose top changes between a part and a group is split or wrapped so matching still works. CAD files are re-read through `cad::reread` at the quality the parts carry now, and matched parts take the file's `cad.*` and `source.cad` tags. One undo step. Re-import does not refresh a texture whose image changed in the source; new parts get the new images. The reply: `matched, added, hidden, updated, files: [{path, matched, added, hidden, updated, warnings, report, textures, error?}]`.

### crates/fsh-commands/src/ext/import/textures.rs · embedding imported textures
- refers-to: src/ext/import/textures.rs :: embed, Embeds, keep, journal_textures; src/ext/import/run.rs :: Prepared::textures
- kind: decision
- logged: v0.6.0 · 2026-12-02
After the clean-up, `prepare` reads each distinct texture uri (`#embedded:<i>` images and absolute files that exist), sniffs the content and embeds PNG, JPEG, Radiance HDR and OpenEXR as `fshot:textures/<sha256-32>.<ext>`, deduplicated by content; WebP, KTX2, DDS, GIF, BMP, TIFF and unknown content are skipped and their slots dropped. Files above 256 MiB keep their absolute path with a warning; missing files keep their reference, made absolute inside the model's folder, so the slot samples its fallback; textures outside the model's folder are reported missing. `apply` adds the members to `State.kept.textures` and hands the crash journal the textures with a snapshot. The reply carries `textures: {embedded, referenced, missing, skipped, members, bytes}`. Two one-line visibility changes outside the module: `State.journal` and `CrashJournal.session` are `pub(crate)`.

### crates/fsh-commands/src/journal.rs, engine.rs · textures and sources reach the crash journal
- refers-to: src/journal.rs :: CrashJournal::start, CrashJournal::restart, CrashJournal::keep_sources, CrashJournal.session; src/engine.rs :: State::note_sources, file.recover
- kind: decision
- logged: v0.6.0 · 2026-12-02
`CrashJournal::start` and `restart` take the kept `&Project` instead of its textures map, so a new session starts with the project's embedded textures and its kept CAD sources; the four call sites in engine.rs pass `&st.kept`. `State::note_sources` hands newly kept sources to `CrashJournal::keep_sources` after a CAD import; textures go through `journal_textures` in ext/import/textures.rs (which needs `CrashJournal.session` as `pub(crate)`). `file.recover` puts `Recovered::sources` back into `Preserved::sources`, so retessellation works after a recovery even when the original STEP is gone (run: 498 to 4740 triangles from the recovered source).

### crates/fsh-commands/src/ext/cad.rs · the CAD branch and retessellation
- refers-to: src/ext/cad.rs :: COMMANDS, is_cad, read_cad, prepare, apply, import, probe, reread, keep_source, Reread; native/crates/fsh-commands/Cargo.toml :: fsh-cad (native only)
- kind: decision
- logged: v0.6.0 · 2026-12-02
`cad.status {probe?}` answers `{available, path, tag, origin, cache, installed[], protocol, capabilities, reason?, code?}` (with probe also `occt`, `worker_protocol`, `methods`); `capabilities` lists progress, body_colours, face_colours, iges_colours, instance_transforms and pmi, each `{supported, reason}`; on wasm32 it answers `available: false`. CAD imports read options like `file.import` (the older top-level spellings `unit`, `centre` and `wrap_in_group` are no longer read; they were never in the schema), keep the source in the project, and tag nodes: every node `source.path` and `source.node`, parts also `source.cad` (`fshot:sources/...` when kept, else the path), `cad.mesh` (`body:slot`), `cad.quality`, `cad.unit`, `cad.up`; top nodes `source.options`. The reply adds `cad {format, bodies, shared, quality, linear_mm, angular_deg, diagonal_mm, occt, worker_tag, source, kept, triangles}`, `options` and `source`. `merge` also wraps a file whose single top node is a part. `scene.retessellate {nodes?, quality}` groups CAD parts by source, unit and up axis, re-reads from the kept bytes (else the path, else `source.path`) with floor, centre and instancing off so the frame matches, adds one mesh per changed mesh and calls `scene.set_part_mesh` per part with `cad.quality` updated, in one history group; ids, names, transforms, materials, visibility, selection and shared meshes stay; locked parts are skipped with a warning; it runs inline (no job, no cancel). Wave 1 rebuilt each part with `scene.add_part`, copied its settings, reparented its children and removed the old one, changing ids; that path is gone.

### crates/fsh-commands/src/ext/handoff.rs · hand-off commands
- refers-to: src/ext/handoff.rs :: COMMANDS, dispatch
- kind: decision
- logged: v0.6.0 · 2026-12-02
`handoff.inspect {path, item?, read = true}` (read-only) answers the inspection (`kind, app, app_name, writer, title, model, format, design_unit, materials_only, gof, entry, mesh_from, template, texture_sets, maps[], roles, warnings`) plus `contents {meshes, triangles, nodes, materials[], textures, unit, up_axis, warnings}` when read; a read error lands in `contents.error`. `handoff.open {path, item?, as: add|new, frame?}` (Full): `new` installs a fresh empty-studio document titled after the hand-off outside the undo history, like `file.new`; either way the arrival is one history group labelled `Hand-off from <App>: <title>`, framed when the scene had no parts. Clean-up uses the `file.import` defaults with the GoF entry's `units`. Materials no mesh uses (maps without a mesh) arrive in the same `scene.import` payload. Every arriving node records `source.app`, `source.path`, `source.node` and `source.handoff`; roots also `source.title`, `source.writer`, `source.folder`, `source.design_unit`, `source.gof.*`, `source.template` and `source.maps`. Each map is a document texture with role and colour space, listed on its material (not yet as slots). Four engine.rs visibility lines were needed (`State::note`, `note_begin`, `note_end`, `frame_values`).

### crates/fsh-commands/src/ext/materials.rs · read-only material commands
- refers-to: src/ext/materials.rs :: COMMANDS, dispatch
- kind: decision
- logged: v0.6.0 · 2026-12-02
`material.types` (the 18 types with params, shown specs, preset and optional graphs, and the ten measured metals in ACEScg), `material.node_kinds` (the 18 graph kinds with sockets, defaults and settings), `material.program {key}` (constant flag, instructions, registers, needs, constants, outputs, encoded words, disassembly, base, textures) and `material.preview_maps {key, size = 128 (16..512)}` (four base64 PNGs and flat `values`, baked at first with `NoTextures`, now with the engine's texture cache). `material.get` was missing at first, so the material page and the graph editor read the project snapshot; the polish pass added it (logged below) and both now use it.

### crates/fsh-commands/src/ext/library.rs, library/ · the material library commands
- refers-to: src/ext/library.rs :: COMMANDS, dispatch; src/ext/library/locate.rs; preset.rs :: build_params, Preset::material, GraphMode, procedurals_live; store.rs; search.rs; state.rs; ball.rs; thumbs.rs; apply.rs; sha256.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
Nine commands (shapes in docs/LIBRARY.md): `library.list`, `get`, `favorite`, `recent`, `apply`, `save`, `remove`, `thumbnail`, `thumbnails`. Root: `FORMSHOT_LIBRARY` (must hold `materials/index.json`), then the bundle places Tauri's `resource_dir` uses (`../Resources/library` on macOS, `library` or `resources/library` beside the program on Windows, `../lib/FormShot/library`, `$APPDIR/usr/lib/FormShot/library` and `/usr/lib/FormShot/library` on Linux), then `assets/library` in any folder above the program. Reading is strict (unknown top-level or `params` keys refused with the preset named, values checked, `SurfaceParams::validate()`), and the index is checked against every file: each problem is one warning in `library.list` and the preset is left out, never a crash. Apply builds `SurfaceParams::default()`, then the type's preset, then `params`, gives the material its type graph tuned to the preset (wood colour1 1.3 and colour2 0.55 times base_color, marble 1.08 and 0.45, the flake lerps around the preset's roughness and metalness, found through the graph's outputs), reuses an identical material already in the document, and is one undo step at Region level. Favourites and recent (24) are in `<user data>/formshot/library/state.json`, re-read on every call and written atomically, so the CLI and the service agree. User presets are `user/<slug>` files under `<user data>/formshot/library/materials/` with licence `NOASSERTION`. Thumbnails render on one background worker thread per process with its own document and renderer, so dispatch is never blocked (a `library.list` answered in 0.02 s with twelve renders queued). SHA-256 is in-house (no hashing crate in the workspace then).

### crates/fsh-commands/src/ext/library/thumbs.rs, ball.rs · thumbnails
- refers-to: src/ext/library/thumbs.rs; src/ext/library/ball.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
The scene is our own ball: a 0.5 m sphere with a 0.035 m inset band between polar angles 1.22 and 1.46 rad, tilted 0.42 rad about X and turned -0.5 rad about Y, on a lathed pedestal (foot 0.36 m, neck 0.17 m), about 21k triangles with UV set 0; the pedestal wears a near-black plastic. The built-in studio environment, the shadow-catcher ground, one 1.4 by 1.0 m area key light of 1500 lm at 5600 K up left, a 64 mm lens on a 36 mm sensor at (0, 1.0, 2.55) looking at (0, 0.57, 0), square, 48 samples, 10 bounces, seed 7, the denoiser at strength 1, all cores on the CPU tracer. An emitting preset lowers the exposure by log2(nits x 0.01 / 1.5) stops. Cache: `<user cache>/formshot/library/thumbs/<sha256>-<size>.png`; a `.look` marker holds the scene version and whether procedurals were live ("ball-2 flat" then; "ball-4" since the QA pass changed the preset graphs), and when it differs the PNGs are dropped once per process. Bump the "ball-N" string in thumbs.rs whenever the scene changes. `procedurals_live()` evaluates the wood procedural at four points; it was run only against the neutral stub (false, so `library.get` said `graph: "flat"`). With the procedurals and the CPU program wiring now in the tree it should answer true, so thumbnails render the tuned type graph and the look marker drops the old flat pictures; that was not run. About 9 to 14 s per 128 px picture on a loaded 2-core machine.

### crates/fsh-commands/src/meshes.rs · uv0, tangents and material revisions for the raster view
- refers-to: src/meshes.rs :: scene.mesh_data, scene.meshes
- kind: decision
- logged: v0.6.0 · 2026-12-02
`scene.mesh_data` adds `uv0_b64` (f32 u, v per vertex) and `tangents_b64` (f32 xyz and a sign of exactly 1 or -1) only when the mesh carries them with one entry per vertex. `scene.meshes` adds `materials: [{key, revision}]` and per instance `tinted` (the part colour replaces the material's base colour, as in the tracers). A material's revision is a per-session counter that moves when its fingerprint changes: FNV of its JSON plus, for each texture it names, the path and, for absolute paths, the file's length and modified time; geometry, transform, assignment and selection changes do not move it. The catalogue descriptions of these two commands were not updated and do not mention the new fields.

### crates/fsh-commands · import, CAD, hand-off and library verification
- refers-to: crates/fsh-commands :: (crate)
- kind: verification
- logged: v0.6.0 · 2026-12-02
All through the release `formshot-engine dispatch`. Import: probe leaves the document and content revision unchanged; a job and its undo behave like a synchronous import; a 1.8 million triangle OBJ (70 MB) cancelled at 23 % with the document unchanged; two parallel jobs applied in turn; a job started before `file.new` reported stale with nothing applied; a second engine saw no jobs. Re-import of renamed, added, removed and reshaped parts gave matched 3, added 1, hidden 1, updated 1 with undo exact; save and reopen identity on 10 models with 2 option sets, all equal. CAD: a gearbox STEP job finished in 1.2 to 5.4 s as one undo step; retessellation draft to ultra (498 to 13,640 triangles) kept every part id, the assigned material, a hidden bolt, the selection and the shared bolt mesh, with undo and redo exact; re-import of a changed STEP matched 10, updated 7, kept ids. Hand-offs: six opens succeeded, one undo removed a whole hand-off, save, reopen and save gave identical JSON members. Library: 249 presets in twelve categories with no warnings; searches ("gold" 15, "brushed steel" 1, "gÖLD Polished" finds gold-polished first); apply on the product-white template at part, group and same_material scope with reuse and four exact undos; save, remove, favourites and recent across processes; a corrupted library copy gave 247 presets and seven warnings; discovery in development, macOS, Linux and Windows folder layouts; twelve thumbnails looked at. Raster data: mesh blocks for a plane, a sphere and an imported cube with tangents read back with the right counts. `cargo clippy -p fsh-commands -p fsh-cli --all-targets -- -D warnings` clean; `cargo check --target wasm32-unknown-unknown -p fsh-commands` passes. Not run: macOS and Windows, a desktop bundle.

### crates/fsh-commands/src/textures.rs, engine.rs, render.rs, device.rs, gpu.rs · loading textures and handing them to the renderers
- refers-to: src/textures.rs :: texture_image, texture_location, TextureCache::load, TextureCache::lookup, LoadedTextures; src/engine.rs :: State.textures, request_renderer, update_request, refresh_render, render_start, render.status, StillJob; src/render.rs :: Build.textures, Build::with_textures, RenderControl::update_request_textures; src/device.rs :: PreviewRenderer::set_textures, CpuPreview::set_textures; src/gpu.rs :: GpuPreview::set_textures
- kind: decision
- logged: v0.6.0 · 2026-12-02
The engine loads every `RenderTexture` of the snapshot into a `TextureSet` and hands it to whichever renderer runs, exactly like the environment image. One decode per (path, colour space, file length, modified time); embedded `fshot:` members use their length and time 0, since their names hold a content hash; relative paths resolve against the document's folder (the working folder when unsaved). `load` keeps only the current list's images, `lookup` keeps everything. The set is handed over when the texture list, the folder or a file's stamp changed, checked on every Region and Full refresh and on `render.start`, which resets the whole film and starts a new render job (reply `reset: "full"`); so a file repainted on disk shows at the next render start, and an unchanged file is not re-read. Missing or undecodable images are `None` (programs sample their fallbacks): their messages go to the reply's `warnings` when newly found and to `render.status.textures {count, loaded, missing, warnings}`; the render never fails. `PreviewRenderer::set_textures(Option<TextureSet>)` has a no-op default; the CPU preview calls `Renderer::set_textures`; `GpuPreview::set_textures` (lead commit 1cb3180) passes the set to `GpuRenderer::set_textures` and stops the device with the `texture_memory` refusal when the pixels do not fit, so the worker falls back to the CPU; still jobs carry the set too. Decoding happens on the dispatch thread under the session lock (a 4K image takes a fraction of a second); performance of programmed materials was not measured. `material.preview_maps` passed `NoTextures` until the QA pass gave it the cache's `lookup` set. Verified through dispatch: a missing file and a broken PNG gave warnings while rendering continued; a JPEG slot loaded; clearing a slot dropped its texture; save, reopen and a still kept it; a file overwritten on disk was picked up by the next `render.start`.

### crates/fsh-commands/src/ext/materials.rs, ext/library/apply.rs · material.labels and the boxed material
- refers-to: src/ext/materials.rs :: material.labels; src/ext/library/apply.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
`material.labels {key}` (read-only) answers `{key, labels: [Label JSON plus path and image_size [w, h] or null]}`, the image size read from PNG and JPEG headers (relative paths also tried beside the open project), for the Labels section. The library's apply builds its `material.create` payload with a boxed material since labels made `MaterialCreate.material` a `Box<Material>` (lead commit a665f28; JSON unchanged). The catalogue now counts 119 entries from the tables: 47 document, 38 engine, 23 ext and 11 aliases.

### crates/fsh-commands/src/ext/materials.rs, ext/cad.rs · material.get and cad.parts
- refers-to: src/ext/materials.rs :: material.get; src/ext/cad.rs :: cad.parts
- kind: decision
- logged: v0.6.0 · 2026-12-02
Both window views that read the project snapshot (moving every mesh on each read) now ask the engine. `material.get {key | material}` (read-only) answers `{key, material: <Material JSON as stored>, used_textures: [keys], textures: {"<key>": TextureRef} for every document texture (the graph editor's chooser lists them all), program: {ok, constant, instructions, registers, needs, outputs, textures, encoded_words} or {ok: false, error}}`; a missing or unknown key is `invalid_arguments`. `cad.parts {nodes?}` (read-only, also in wasm builds) answers `{parts: [{id, name, source, path, quality, unit, up}]}` for parts carrying `source.cad`, nodes expanding to their subtrees. The catalogue now counts 121 entries by the tables: 47 document, 38 engine, 25 ext, 11 aliases.

### crates/fsh-commands/src/textures.rs, engine.rs · images named by path in commands are embedded
- refers-to: src/textures.rs :: embed_command_path, lookup, environment_image, EnvImage; src/engine.rs :: load_env_image, hdri_path, journal_embedded, textures_unjournaled; src/ext/import.rs :: textures
- kind: decision
- logged: v0.6.0 · 2026-12-02
An image chosen in the window stayed an absolute path, so a moved project lost it. Before a scene command runs, `embed_command_path` rewrites the image path of `material.set_slot {path}`, `material.label_add` and `label_set {path}`, `texture.add {texture.path}` and `environment.set` with an HDRI to `fshot:textures/<sha256-32>.<ext>` and keeps the bytes in `State.kept.textures`, when the content sniffs as PNG, JPEG, HDR or EXR and holds at most 256 MiB; missing files, other formats and larger files keep their path. Relative paths start at the document's folder (the working folder for an unsaved document). The resolved command (journal and redo) therefore names the member. New members reach the crash journal at once, or at `history.end_group` when a group is open (an embed inside a group used to reach no journal, and a recovered session could not even be saved); the import path shares `journal_textures`. Environments: `load_env_image` reads `fshot:` members and EXR as well as Radiance HDR through `environment_image` (shared with fsh-wasm). Run (QA): save, move the `.fshot`, delete the sources, reopen and render with every texture loaded; identical resave; crash recovery; HDR and EXR of the same Poly Haven environment within 0.0015 at 64 spp; an embedded HDRI rendered after the move.

### crates/fsh-commands/src/ext/materials.rs, textures.rs · preview maps from the texture cache
- refers-to: src/ext/materials.rs :: preview; src/textures.rs :: lookup, TextureCache::lookup
- kind: decision
- logged: v0.6.0 · 2026-12-02
`material.preview_maps` compiles the preview's own texture table and samples it through the session's cache (`textures::lookup`, which keeps every image cached), so the window's Material preview shows image slots and labels instead of fallbacks. Checked: the base colour map shows a test image upright (red at the top left) and a label.

### crates/fsh-commands/src/device.rs, gpu.rs, render.rs · region resets on both tracers, textures kept on fallback
- refers-to: src/device.rs :: changed_instances, REGION_PAD, PreviewRenderer::fallback_textures; src/gpu.rs :: GpuPreview::update_region; src/render.rs :: fall_back
- kind: decision
- logged: v0.6.0 · 2026-12-02
A material edit should restart only the screen rectangle of the parts that wear it. `changed_instances` refused any change in the material count and compared the default material by index (which is `materials.len()`), so `library.apply` or assigning a new material always reset the whole film; it now allows the count to change and compares the default material by content. `GpuPreview::update_region` always reset fully; it now applies the snapshot without a reset and clears only the changed parts' first-hit rectangle (padded by `REGION_PAD`, 6 pixels), like the CPU. Run on the product template (`library.apply metal/gold-polished` on Band at 24 to 28 samples): CPU and lavapipe both answered `reset: region` with rectangle [110, 126, 210, 182] and 5,600 of 76,800 pixels cleared, the job unchanged, every changed pixel inside the rectangle. The GPU preview also remembers its texture set (`fallback_textures`), and `fall_back` hands it to the CPU renderer that takes over after a device failure, which before drew plain constants (checked with `FORMSHOT_GPU_FAULT=pass`).

### crates/fsh-commands/src/ext/library/preset.rs, thumbs.rs · preset graphs that match the presets
- refers-to: src/ext/library/preset.rs :: Preset::material, granular_stone; src/ext/library/thumbs.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
Looking at thumbnails showed every metallic paint blue (the paint_metallic graph's flake mix was never tuned to the preset; it now mixes around 1.5 times the preset's base colour) and every stone with marble veins; non-marble stones (concrete, limestone, sandstone, slate, travertine, granite) now get a fractal mottling graph (`granular_stone`; granite uses 4 mm Voronoi grains). The look marker is `ball-4`, so older pictures are dropped. Wood presets still read as flat tones at 128 px: their rings (250 per metre) are finer than a pixel on a 1 m ball, so the anti-aliasing correctly shows the mean.

## fsh-cli

### crates/fsh-cli/src/main.rs · the formshot-engine command line
- refers-to: crates/fsh-cli/src/main.rs :: main; crates/fsh-commands/src/engine.rs :: render_still, StillOptions
- kind: rationale
- logged: v0.2.0 · 2026-12-02
Binary `formshot-engine` with the subcommands render, info, convert, catalogue, dispatch, version and help, and hand-written argument parsing. render, convert and info use a session without a worker thread; `--denoise` is opt-in (the document's default is ignored here). Stills build their own renderer from the document with overrides (size, samples, seed, exposure, tone map, transparent), pass in chunks of up to 8 samples and write PNG, HDR (RGB) or EXR (RGBA) by extension. info prints counts, bounds, materials, environment, render settings and the import report for models, or the raw object with `--json`. dispatch reads JSON lines, flushes every reply, answers a non-JSON line with `{"id": null, "error": ...}`, parses string `args` as JSON and exits 0 when stdin closes. Exit codes: 0 success, 1 failure (message on stderr), 2 usage.

### crates/fsh-cli · verification
- refers-to: crates/fsh-cli :: (crate)
- kind: verification
- logged: v0.2.0 · 2026-12-02
`cargo build --release -p fsh-cli`: 1 min 00 s the first time on 2 cores, 23 s to rebuild. `render sample` at 640x480, 64 spp: 76.3 s on 1 thread (0.95 Mrays/s) and 37.7 s on 2 threads (1.93 Mrays/s), and the two PNGs are byte-identical (`cmp`). The picture was looked at: studio sweep, red plastic cube, gold sphere, clear glass sphere, blue coated cylinder, soft shadows, slight noise in the shadows at 64 spp. A 256 spp denoised hero took 153.6 s. `convert sample out.glb`, `info out.glb` (5 nodes, 4 parts, 18,444 triangles, 4 materials), `convert out.glb out.fshot` (10 stored members), `info out.fshot` (same counts, format 1.0.0); `render out.glb` and `render out.fshot` at 32 spp gave byte-identical PNGs.

### crates/fsh-cli/src/main.rs · dispatch with a journal
- refers-to: crates/fsh-cli/src/main.rs :: dispatch --journal
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`formshot-engine dispatch --journal DIR` (default `$FORMSHOT_JOURNAL_DIR`, else none) keeps a crash journal in a session folder under DIR; the service starts its child with `--journal <data>/sessions`. A dispatch child killed with SIGKILL was recovered with `file.recover_list` and `file.recover` (see fsh-commands).

### crates/fsh-cli/src/main.rs · devices, --device and bench
- refers-to: crates/fsh-cli/src/main.rs :: devices, render --device, bench; Cargo.toml :: fsh-io
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`formshot-engine devices [--json]` lists the CPU and every GPU adapter with backend, ray queries, availability and the reason when unavailable. `render --device cpu|gpu|gpu:<n>` selects the engine and prints `device: <id> (<backend>)`, plus `note:` when the GPU refused or failed and the CPU drew. `bench [--samples 16 --width 320 --height 240 --threads 0 --json]` renders the sample scene on every device in HDR and prints seconds, rays, Mrays/s and the mean absolute linear difference from the CPU picture (`mad_vs_cpu` in JSON); fsh-cli depends on fsh-io for that. The usage text names `FORMSHOT_GPU_FEATURES` and `FORMSHOT_GPU_FAULT`. Bench on lavapipe, 320x240 at 16 spp: cpu 5.453 s, 0.85 Mrays/s; gpu:0 Vulkan 3.132 s, 1.47 Mrays/s, difference 0.00001; gpu:1 GL 6.809 s, 0.68 Mrays/s, difference 0.00001; 4.61 Mrays each, 20 s wall.

### crates/fsh-cli/src/main.rs · meta on every dispatch reply
- refers-to: crates/fsh-cli/src/main.rs :: dispatch; crates/fsh-commands/src/engine.rs :: Engine::reply_meta
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Every `dispatch` reply line, whether result, error or unreadable request, carries `meta: {revision, content_revision}`, and the usage text says so. The field is additive: a client reading `result` by id is unaffected. Run: `scene.summary` gave revision 1, content 1; `file.new` 2 and 2; `camera.set` 3 and 2; `environment.set` 4 and 3; `selection.clear` 5 and 3; an unknown command's error and an unreadable line both carried meta. Release CLI after the change: `render sample --samples 16` on the CPU 2.83 s, 4,613,856 rays; `--device gpu` on lavapipe 2.36 s, 4,613,858 rays.

### crates/fsh-cli/src/main.rs · import options, probe and reimport
- refers-to: src/main.rs :: probe, reimport, USAGE
- kind: decision
- logged: v0.6.0 · 2026-12-02
`render`, `convert` and `info` take import options for model files: `--units` (auto, mm, cm, m, in, ft), `--up` (auto, y, z), `--floor[=no]`, `--center[=yes]`, `--merge[=yes]`; a note says they apply to model files only. Models load through `import.start` with the stage on stderr, so STEP and IGES go through the CAD worker here too. New subcommands: `probe <file> [--json]` (`import.probe`) and `reimport <project.fshot> [output.fshot] [--json]` (`file.reimport` on every imported model, then save). `info` on a model adds the probe and the options the import used. There is no `--cad-quality` option; the CAD default quality (medium) applies. Run: options, info, probe and reimport, with `convert` output byte-identical to the previous build; `info` and `probe` on the gearbox IGES and STEP.

## fsh-py

### crates/fsh-py/src/lib.rs, pyproject.toml · the Python binding
- refers-to: crates/fsh-py/src/lib.rs :: Session; crates/fsh-py/pyproject.toml
- kind: rationale
- logged: v0.2.0 · 2026-12-02
pyo3 0.22 binding `fsh_py` (abi3-py39) behind the `python` feature; maturin is set with `module-name = "fsh_py"` and `features = ["python"]`. `Session` is a frozen pyclass holding an `Engine` (Send and Sync through its mutexes); `dispatch` runs inside `py.allow_threads`, so polling `render.status` from other threads works. Refusals raise RuntimeError with the engine's message, which the service maps to 422. pyo3 and its dependencies are in Cargo.lock but reachable only through fsh-py, which is outside the default members. Verification: `cargo check -p fsh-py --features python` passes (Python 3.13 headers). No wheel was built (maturin is not installed), so the service's `fsh_py` transport has not run.

### crates/fsh-py/src/lib.rs · the journal through the binding
- refers-to: crates/fsh-py/src/lib.rs :: Session(journal=None), set_journal_root
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`Session(journal=None)` (or `FORMSHOT_JOURNAL_DIR`) calls `Engine::set_journal_root`, and `set_journal_root(root)` changes it later, so the binding transport keeps the same crash journal as the dispatch process; the service passes `<data>/sessions`. Built with the python feature and imported: the journal folder was created and the interaction regime worked through the binding.

## fsh-wasm

### crates/fsh-wasm/src/lib.rs · the WebAssembly binding
- refers-to: crates/fsh-wasm/src/lib.rs :: catalogue, Session::dispatch
- kind: rationale
- logged: v0.2.0 · 2026-12-02
wasm-bindgen 0.2 binding with `catalogue()` and `Session.dispatch`. The session uses `EngineOptions { threaded: false, threads: 1 }`, so passes run inside render.status and render.frame calls. fsh-render-cpu still builds a rayon pool, which cannot spawn on wasm32 without threads, so `render.start` will answer the renderer's thread-pool error there until fsh-render-cpu gains a current-thread path (seam). Verification: `cargo check -p fsh-wasm` passes natively and `cargo metadata` parses. Not built for wasm32: the stable toolchain here has no wasm32 standard library and there is no wasm-pack.

### crates/fsh-wasm/src/session.rs, mirror.rs · the engine in the window
- refers-to: crates/fsh-wasm/src/session.rs :: Session, Scene, load_project, load_model, mirror_has, mirror_mesh, mirror_apply; src/mirror.rs; src/lib.rs :: catalogue, version, install_clock
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The entry above is superseded. The package (`--target web`, default export `init`) exports `catalogue()`, `version()`, `Session` (the document, commands and undo in the window: `dispatch(name, argsJson)`, `revision()`, `load_project(bytes)` for `.fshot`, `load_model(bytes, name)` for glb, embedded gltf, obj, stl and ply, the mirror calls and `scene()`), `Scene` (a render snapshot: `revision`, `size`, `counts`), `scene_refusals(scene)` and `create_viewport(canvas, scene, maxSide)`. The window's session is a mirror of the service's: with `file.snapshot` in the catalogue it loads the exact `.fshot` bytes; otherwise it stages changed meshes (`GET /api/engine/mesh/{key}` or `scene.mesh_data`) and rebuilds the document with `mirror_apply`, which is lossy (no lights, materials from type presets plus display colours, the service machine's HDRI paths unreadable). Since the clock fix, `install_clock()` gives the engine `performance.now()/1000` and the render commands are no longer refused: render.start, status, frame and develop work in the window session on the CPU path; render.still answers "cannot be written: this build has no file system". The session keeps no crash journal.

### crates/fsh-wasm/src/viewport.rs, tracer.rs, present.rs, present.wgsl · WebGPU in the window
- refers-to: crates/fsh-wasm/src/viewport.rs :: GpuViewport, create_viewport, frame, set_scene, set_camera, interaction, resize, set_target, stop, resume, status, read_picture; src/tracer.rs; src/present.rs; src/present.wgsl
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`tracer.rs` is a thin wrapper over `GpuRenderer` (`with_context`, `set_snapshot`, `update_camera`, `set_resolution`, `set_resolution_scale`, `submit`, `accumulator`, `refusals`), so the window runs the same driver as the native engine with no private copy of the dispatch; WebAssembly always uses the software traversal and `Features::ALL`. Each `frame()` (called from requestAnimationFrame) submits a pass sized to about 40 ms (at most 16 spp) with one frame in flight, then the present step: a compute resolve reads the film bands through the accumulator's own bind groups, takes the mean, divides out transparency, applies exposure, ACEScg to linear sRGB and the tone map (Neutral, AgX, ACES, sRGB, Raw, ported from fsh-render-cpu's develop) and sRGB encoding into an rgba8unorm storage texture, then a fullscreen triangle blits it to the canvas (premultiplied when the canvas offers it). Moving uses `set_resolution_scale(0.5)` and 1 sample per pass; the render size is capped by `maxSide`. `frame()` throws on device loss or a GPU error so the window can fall back. `status()` reports samples, target, regime, adapter, sizes, frames, passes, kernel name, hash and line count, device bytes and error; `read_picture()` reads the presented picture back on request. Dependencies on wasm32 only: fsh-render-cpu, fsh-render-gpu, bytemuck, js-sys, wasm-bindgen-futures, web-sys (HtmlCanvasElement) and wgpu with `std, webgpu, wgsl` (all MIT or Apache-2.0; bytemuck also Zlib).

### crates/fsh-wasm · what ran and what did not
- refers-to: crates/fsh-wasm :: (crate); setup/engine_wasm
- kind: verification
- logged: v0.3.0 · 2026-12-02
Build: `./formshot engine wasm` with `FSH_WASM_TARGET_DIR`, wasm-bindgen 0.2.130 (the version Cargo.lock pins): cargo output 4.9 MB, `fsh_wasm_bg.wasm` 3.66 MB (1.02 MB gzip -9), `fsh_wasm.js` 93 KB; the first wasm build took 3 min 48 s; no wasm-opt. Node 22 with the package: catalogue 87, `file.snapshot` listed, a 96x72 CPU render at 4 spp in 1.9 s with a PNG frame, a `.fshot` loaded into a second Session in 35 ms with equal counts, a CLI-exported GLB loaded in 72 ms, junk bytes refused, a rebuilt mirror equal in counts, transforms (max difference 0), colours, camera and settings. Natively on lavapipe, the renderer-API sequence the viewport uses (4 x `submit(2)` read through `accumulator()`) equalled `render_pass(8)` bit for bit on 14,400 of 14,400 pixels. Headless Chromium (SwiftShader WebGPU): with the earlier placeholder kernel the viewport presented frames (create 359 to 469 ms, 1 sample per pass at 0.5 to 1.3 s, read back correctly), orbiting dropped to half size, a service edit came through the poll within 7 s, and destroying the GPUDevice handed over to streamed frames. With the real megakernel `create_viewport` never finished: SwiftShader's compiler grew to 4,000 MB and was OOM-killed at about 107 s (a compile-only page with every override constant off reached 3,827 MB at 100 s and died the same way). So the path tracer in the window has not drawn a frame anywhere. Not run: a real GPU, Safari or Firefox WebGPU, Tauri, the premultiplied transparent path (SwiftShader offered Opaque only). Clippy clean on wasm32 and native.

### crates/fsh-wasm/src/textures.rs, session.rs, tracer.rs, viewport.rs · textures in the window's engine
- refers-to: src/textures.rs :: Ident, TextureStore, SceneTextures, decode, pack, unpack; src/session.rs :: textures, take_embedded, put_texture, fail_texture, decode_texture, Scene::counts; src/lib.rs :: decode_texture; src/tracer.rs :: Tracer::set_textures; src/viewport.rs :: create_viewport, set_scene
- kind: decision
- logged: v0.6.0 · 2026-12-02
The window session's snapshot already compiles programs (`Editor::new(doc).snapshot()`); only the old meshes-mode mirror, used when the engine has no `file.snapshot`, rebuilds materials from presets and so carries no slots, graphs or textures. Images are decoded once per (path, colour space, mipmaps) into a `TextureStore` whose decoded images are `Arc`s shared with the renderer's set; `retain_for(snapshot)` releases what the document no longer names; failures are kept with their reason. Embedded `fshot:textures/...` members come out of the snapshot the mirror already loads (`take_embedded` hands them out once and drops the bytes); outside files come from the service's texture route. `decode` (also exported as `decode_texture` for the window's worker, with a flat little-endian `pack`/`unpack`) now calls fsh-io's `decode_image` and fsh-materials' `TextureImage::from_*` builders (lead commit de35daf replaced tex-wasm's interim PNG and HDR decoder, about 140 lines), so the window decodes PNG, JPEG, HDR and EXR exactly as the engine does. `Tracer::set_textures` is the one call site of `GpuRenderer::set_textures`; `create_viewport` and `set_scene` hand a set over before the snapshot update when the scene's texture tag changed, so the film restarts once; status gains `textures`, `textures_ready`, `textures_wired`. Verified in Node: textures listed, PNG (8 and 16 bit), CC0 brick maps and a damaged PNG decoded or refused with the reason; an integration copy's packed images were byte-identical between the interim decoder and fsh-io's (level 0 and all mips). No textured picture was drawn by the window's GPU viewport: SwiftShader cannot compile the kernel and no real GPU was available.

### crates/fsh-wasm/src/session.rs, viewport.rs, tracer.rs · the embedded environment in the window
- refers-to: src/session.rs; src/viewport.rs; src/tracer.rs; Scene::counts (environment_image)
- kind: decision
- logged: v0.6.0 · 2026-12-02
The window session never handed environment pixels to its tracer, so the in-window path tracer showed the studio for an HDRI scene. It now decodes an environment image embedded in the project (through fsh-commands' `environment_image`) and the viewport hands it to the tracer when the path changes; `Scene.counts()` reports `environment_image`. Environments still referenced by an outside path show the studio in the window, but new ones are embedded by `environment.set`. Checked natively (a throwaway program loading a project reported a 1024 by 512 environment) and by wasm32 clippy; no browser frame was drawn.

## fsh-render-gpu

### crates/fsh-render-gpu/src/lib.rs · placeholder for the GPU tracer
- refers-to: crates/fsh-render-gpu/src/lib.rs :: ARRIVES_IN, refusals, available
- kind: stub
- logged: v0.2.0 · 2026-12-02
No rendering. `ARRIVES_IN` names the version the GPU tracer is planned for, `refusals()` lists what the GPU engine does not do by plan phase, and `available()` returns false. Clippy reports nothing in this crate. The GPU tracer must match `fsh-render-cpu`'s pictures within a stated tolerance when it lands.

### crates/fsh-render-gpu/src/context.rs, refusals.rs, error.rs · adapters, devices and refusals
- refers-to: src/context.rs :: GpuContext, ContextOptions, AdapterReport, LimitsReport, AdapterReport::device_entry; src/refusals.rs :: Refusals::check, Refusals::stack, Refusal, SizeEstimate; src/error.rs :: GpuError, GpuError::code
- kind: rationale
- logged: v0.3.0 · 2026-12-02
The placeholder above is superseded: the crate is a wgpu 30.0.1 compute engine (native: wgpu's default features, so Vulkan, Metal, Direct3D 12 and GL; wasm32: `std, webgpu, wgsl`). `GpuContext::adapters` lists every adapter with its limits; `new` prefers discrete, then integrated, virtual, other and CPU devices, non-GL before GL, ray queries as the tie-break; `open_index` opens "gpu:<n>"; `request` is the async path WebAssembly uses. The device is opened with the adapter's own limits raised to their maxima, plus `EXPERIMENTAL_RAY_QUERY` and `PIPELINE_CACHE` when offered. An adapter is refused when it lacks compute, has fewer than 8 storage buffers per stage, fewer than 2 bind groups, uniform bindings under 8192 bytes or workgroups under 8x8. `Refusals::check(snapshot, limits)` runs before any upload: a Limit refusal (resolution, nodes, triangles, vertices, instances, materials, lights, frame_width, frame_size, bvh_depth above `TRACE_STACK` 64, environment_size) stops the job; a Feature refusal means the GPU picture would differ from the CPU's, and the engine sends that job to the CPU. Errors carry a stable `code()`.

### crates/fsh-render-gpu/src/layout.rs, shaders/bindings.wgsl · the buffer layout contract
- refers-to: src/layout.rs :: Frame, Sobol, BvhNode, Triangle, Vertex, Instance, Material, Light, Band, AccumPixel, binding constants; src/shaders/bindings.wgsl; src/validate.rs :: layout_report
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Host structs are bytemuck `Pod` with compile-time size asserts, mirrored member for member in bindings.wgsl; the `validate` feature (naga) compares name, order, offset and size of all 10 structs, so never change one side alone. Group 0 (scene): 0 `frame` uniform Frame 272 B; 1 `sobol` uniform 8192 B (`v: array<vec4<u32>, 512>`, dimension d bit b at `d*32 + b`, host `sobol_raw(1 << b, d)`); 2 `nodes` BvhNode 32 B; 3 `tris` Triangle 48 B; 4 `verts` Vertex 16 B (authored normals only); 5 `instances` Instance 128 B; 6 `materials` Material 144 B; 7 `lights` Light 96 B; 8 `tables` f32. Group 1 (film): 0 `band` uniform Band 48 B in a 256-byte slot per band; 1 `accum` AccumPixel 64 B, the band's sub-range. Group 2 (ray-query variant only): 0 `tlas`. That is exactly 8 storage buffers per stage, the WebGPU default limit (SwiftShader gives 10): never add a storage binding; pack new data into `tables` or a uniform. Every buffer holds at least one zeroed element, and counts come from the Frame, never `arrayLength()`, because buffers may be larger than their contents after a shrink.
Frame (272): camera block 0..76 (position, projection, right, tan_x, up, tan_y, forward, aperture, focus, half_w, half_h, then `emissive`, the float offset of the emissive block, which replaced `cam_pad`), width, height, film_w, film_h at 80; seed, max_bounces, max_transmission, roulette_start at 96; indirect_clamp, roughness_floor, filter_kind (0 box, 1 tent, 2 gaussian), filter_param at 112; background (0 env, 1 colour, 2 transparent), ground_on, ground_height, ground_reflection at 128; background_colour, ground_material at 144; env_w, env_h, env_total, env_scale at 160; env_cos_r, env_sin_r, env_black, env_pixels at 176; env_func, env_cond, env_marg, light_count at 192; env_prob, lamp_total, instance_count, material_count at 208; top_count, node_count, triangle_count, stack_bound at 224; bsdf_cond, bsdf_cond_avg, bsdf_diel, bsdf_sheen at 240; flags (bit0 BSDF tables present, bit1 TLAS bound), revision, samples, pass_index at 256. Camera fields are derived exactly as `CameraModel::new`; a camera move writes only the 76-byte block (`FRAME_CAMERA_BYTES`).
Instance (128): world rows 0..48 (three vec4, w = translation), inverse rows 48..96, tint at 96 (valid with flag bit2), material 108, root 112 (absolute mesh root node, NONE for an empty mesh), vertex_base 116 (NONE without authored normals), mask 120 (M_CAMERA 1, M_SHADOW 2, M_DIFFUSE 4, M_GLOSSY 8, M_TRANSMISSION 16), flags 124 (bit0 flips handedness, bit1 in the top tree, bit2 has tint). Material (144): the sanitized `SurfaceInputs` in vec3 plus scalar rows, then thin_walled, eta (`relative_ior(inputs, 1.0)`, ground 1.5), program (NONE, reserved for bytecode) and flags; records are the snapshot materials, then the default material, then the ground (`frame.ground_material`). Light (96): kind (0 rect, 1 disc, 2 point, 3 sphere, 4 spot, 5 directional, 6 sun, 7 the emissive group), flags (camera, specular, lights_surfaces, shadows, two_sided), prob, cdf, then emission, area, p, radius, u, cos_inner, v, cos_outer, n, importance. Band (48): y0, rows, width, first_pixel, row_step, row_phase, adapt_warmup, adapt_on, adapt_threshold, adapt_revive, adapt_floor, pad. AccumPixel (64): fsh-render-cpu's `PixelSums` (radiance, alpha, albedo, lum_sq, normal, depth, hits, count) plus spare0 (first-hit instance) and spare1 (bit 31 retired, low 31 bits traced rays).
`tables` holds, from float 0: environment pixels (`env_w*env_h*3`, row 0 at the zenith, before `env_scale`), func, the row cdfs and the marginal; then the BSDF energy block (offsets in `bsdf_*`); then the emissive block (offset in `emissive`).

### crates/fsh-render-gpu/src/host.rs, scene.rs, accum.rs, pipeline.rs, shaders.rs · upload, film and kernels
- refers-to: src/host.rs :: HostScene; src/scene.rs :: GpuScene, Changes; src/accum.rs :: Accumulator, GpuFramebuffer; src/pipeline.rs :: Kernel::build, CacheStatus, cache_file; src/shaders.rs :: SOURCES, KERNELS, assemble, assemble_with, shader_hash; src/sky.rs, env.rs, lights.rs
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`HostScene::build` turns a snapshot into the exact upload records with no device (so WebAssembly shares it). `GpuScene` holds group 0 and writes partial updates, reported as `Changes {frame, geometry, instances, materials, lights, environment, rebound, bytes}`: meshes differing by Arc, or a different instance count or mesh choice, rebuild everything (unchanged mesh BVHs reused); transform, ray flag, tint or material changes rebuild the top level and write `nodes[0..top_capacity]` and `instances`; material changes write `materials`; environment changes write `tables` and `lights`; the frame is always rewritten. Measured bytes: camera 272 (76 after gpuint's camera block), instance move 1,008, material 1,280, environment rotation 10.49 MB, mesh change 12.1 MB, no rebind needed. The `Accumulator` splits the film into row bands that each fit one storage binding (2048x1536 needs 2 at 128 MiB). WGSL is embedded (`include_str!`) and assembled by `#include "file"` (include-once, `enable` lines hoisted); `RendererOptions::shader_dir` loads it from a folder during development. Kernels are built inside an error scope and use the driver pipeline cache on disk where the device has one (Vulkan yes, GL no), keyed by adapter, driver, WGSL hash and constants. sky.rs, env.rs and lights.rs are operation-for-operation copies of the CPU's private code; gpuint later checked them against cpu2's exported tables (0 mismatches).

### crates/fsh-render-gpu · run recipe for software GPU testing
- refers-to: crates/fsh-render-gpu :: (crate); crates/fsh-cli/src/main.rs :: devices, bench
- kind: rationale
- logged: v0.3.0 · 2026-12-02
No physical GPU is needed to run the engine. Measured on the Linux build machine (Mesa 26.0.8): wgpu on Vulkan through lavapipe, `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json <program>`, offers compute, `EXPERIMENTAL_RAY_QUERY`, a pipeline cache, 48 storage buffers per stage and 128 MiB bindings; Vulkan through SwiftShader, `VK_ICD_FILENAMES=<chromium>/vk_swiftshader_icd.json`, offers compute and a pipeline cache but no ray queries and only 10 storage buffers per stage; with no ICD set the Vulkan loader finds nothing and wgpu sees only the GL adapter (llvmpipe through EGL, headless, 16 storage buffers, no pipeline cache, no ray queries). Paths are those of that machine: install Mesa's lavapipe (`mesa-vulkan-drivers` on Debian and Ubuntu) and point `VK_ICD_FILENAMES` at its `lvp_icd.json`. Then `formshot-engine devices` lists the adapters, `formshot-engine render sample out.png --device gpu` renders, and `formshot-engine bench` compares every device with the CPU. Browser WebGPU: headless Chromium driven by Playwright with `--enable-unsafe-webgpu --enable-features=Vulkan --use-angle=swiftshader --use-webgpu-adapter=swiftshader`, pages served from `python3 -m http.server --bind 127.0.0.1`, waiting with `page.wait_for_function`; `--dump-dom --virtual-time-budget` does not wait for WebGPU promises. Headless Chromium never composites a WebGPU canvas (chrome://gpu: "Compositing: Software only"), so pictures are read back, not screenshotted. Rule for kernel authors: never write an infinity, NaN or `3.4028235e38` as a constant expression (Tint constant-folds and rejects them while naga accepts them; `f32_inf()` builds infinity at run time), and test WGSL in Chromium as well as naga.

### crates/fsh-render-gpu · verification of the foundation
- refers-to: crates/fsh-render-gpu :: (crate)
- kind: verification
- logged: v0.3.0 · 2026-12-02
naga 30 validated every assembled file and found all 10 structs equal member by member. The placeholder kernel read back against a CPU replica (96x72, 2 passes of 3 samples) on lavapipe, llvmpipe GL and SwiftShader Vulkan: count 0 mismatches, sampler sums bit-identical to fsh-core's `PixelSampler` (Sobol, Owen scramble and the PCG dimensions at and above 64 in 64-bit maths over two u32), depth within 3.8e-6; headless Chromium (Tint on SwiftShader) gave 0 difference once the infinity constant was fixed. 2048x1536 in 2 bands: 3.1M pixels, sums identical. A pipeline cache written cold by one renderer loaded warm by the next on lavapipe and SwiftShader; GL reports "Off: the device has no driver pipeline cache". A broken shader in the folder override was refused with a validation error. No device loss and no uncaptured errors. wgpu is compiled by a plain workspace build because fsh-render-gpu is a default member.

### crates/fsh-render-gpu/src/shaders/bsdf.wgsl, bsdf_tables.wgsl, math.wgsl, src/bsdf_tables.rs · the BSDF on the GPU
- refers-to: src/shaders/bsdf.wgsl :: bsdf_new, bsdf_prepare, bsdf_eval_ctx, bsdf_sample_ctx, bsdf_albedo_ctx, bsdf_emitted_ctx, bsdf_built_delta_only, bsdf_eval, bsdf_pdf, bsdf_sample, bsdf_emitted, bsdf_is_delta_only, bsdf_inputs_tinted, bsdf_regularized; src/shaders/bsdf_tables.wgsl; src/shaders/math.wgsl :: sin_cos, maxf, minf, clampf; src/bsdf_tables.rs :: BsdfTables
- kind: rationale
- logged: v0.3.0 · 2026-12-02
A port of fsh-materials in the same order of operations: every lobe, guard and branch of `Bsdf::new`, `prepare`, `eval_ctx`, `sample`, `sample_lobe`, `sample_delta`, `interface_albedo` and `pick`, and the table index arithmetic. Constants the CPU computes in f32 (FON_C1, FON_C2, the F82 powers, 1/21, 1/126) are embedded as the CPU's exact f32 values, and `powi(4)` is two squarings as LLVM expands it. WGSL's `max`, `min` and `clamp` make no NaN promise, so `maxf`, `minf` and `clampf` test bits to follow Rust's rules; finiteness is read from exponent bits, never from an infinity constant. Vulkan allows `sin` and `cos` an absolute error of 2^-11 and SwiftShader uses it (579 of 52,000 sampled directions moved by more than 1e-3), so `sin_cos` is a Cody-Waite reduction with minimax polynomials, within 2 ulp, used by every sampler; `acos` and `atan2` still come from the driver. The integrator builds once per hit (`bsdf_new` then `bsdf_prepare` into a function-local `BsdfCtx` passed by pointer, which avoids dynamic indexing of value arrays) and calls the `_ctx` functions; the one-call functions are kept and are bit-identical. `bsdf_emission` returns raw emission (an "is emitter" test) and `bsdf_emitted` is the CPU's view-dependent `Bsdf::emission`. Tables: `BsdfTables` packs fsh-materials' `energy_tables()` into one f32 block (16-word header: magic "FSBT" 0x54425346, version 1, dimensions 32, 32, 16, 16, offsets 16, 1040, 1072, 66608, total 67,120 floats, eta_x_max 0.6) appended to `tables` after the environment; the Frame's `bsdf_*` offsets and flag bit0 point at it, and without the flag the lookups return neutral values. Names owned by bindings.wgsl (`Frame`, `luminance`) are not redeclared, so the local frame is `LocalFrame`.

### crates/fsh-render-gpu · BSDF parity
- refers-to: crates/fsh-render-gpu/src/shaders/bsdf.wgsl :: (module)
- kind: verification
- logged: v0.3.0 · 2026-12-02
A harness outside the repo ran 52,000 cases (13 groups of 4,000: plastic, rough plastic, anisotropic metal, mirror, rough and smooth and thin glass, coated, coated metal, fuzz, emissive coated, mixed and 64 random materials; bent shading normals, random tangents, 20% off-material eta, 30% back-side wo) against the CPU on lavapipe, llvmpipe GL, SwiftShader Vulkan and Chromium WebGPU (Tint on SwiftShader). Results agreed in structure on all four: eval value within 7.8e-3 relative (13 of 52,000 cases above 1e-3), pdf 7.9e-3, sample weight 3.6e-3 (1 case), sample pdf 9.0e-3 (23), albedo 2.3e-5, emission 8.2e-7; lobe choice, validity, flags, delta-only test, eta, opacity and relative ior 0 differences; no sampled direction off by more than 4.9e-5. Every case above 1e-3 is a near-delta lobe or a sample at u within 3e-5 of 1, where one ulp of input moves the CPU's own value by the same amount: float conditioning, not a port difference. The ctx path was bit-identical to the one-call functions in 52,000 of 52,000 cases on every route. math.wgsl against fsh-core: exact for the basis, ray offset and heuristics, within 3 ulp for the warps. Chromium compiled the BSDF test kernel in 14 to 32 s, lavapipe in 0.7 to 0.9 s.

### crates/fsh-render-gpu/src/shaders/kernel.wgsl, integrator.wgsl · the megakernel
- refers-to: src/shaders/kernel.wgsl :: main; src/shaders/integrator.wgsl :: path_sample, add_light, background, ground_distance; src/shaders/features.wgsl :: USE_LAMPS, USE_CATCHER, USE_NORMALS, USE_ADAPTIVE; src/renderer.rs :: KERNEL_ENTRY, ADAPTIVE_ENTRY, Features
- kind: rationale
- logged: v0.3.0 · 2026-12-02
One invocation is one pixel taking `frame.samples` samples in order, `@workgroup_size(8, 8)`, one dispatch per band. Row `ly = band.row_phase + gid.y * band.row_step` (interleaved rows let a pass be split under a time budget), film index `ly * width + x`, sampler pixel id `y * frame.width + x` as on the CPU, sample index = the pixel's own count. When the count is 0 the first iteration also traces the pixel-centre pinhole ray and stores the instance it hits in spare0. `path_sample` follows `Ctx::sample` step for step with the CPU's draw dimensions, but restructured so every heavy routine has one call site per loop iteration: SwiftShader inlines every call, and the first version, with 6 traversal and 4 BSDF-build call sites, needed more than 5.7 GB to compile. So the catcher's mirror probe is a `mirror` state resolved by the next iteration's single closest-hit trace, and shadow rays (catcher probes or the NEE ray, at most 2) go through one `trace_occluded` loop. Materials are data: a material edit writes records and never compiles. Override constants specialise per scene (lamps or a sun present, catcher on, authored normals present, adaptive on); natively up to 4 compiled specialisations are kept, most recent first, and a features change recompiles synchronously; WebAssembly always uses `Features::ALL`. adaptive.wgsl is a second small kernel that retires and revives pixels from the sums alone, with its settings in the band words.

### crates/fsh-render-gpu/src/shaders/ · WGSL module map
- refers-to: src/shaders.rs :: SOURCES, KERNELS, TRACE_MODULE, TRACE_HW_MODULE
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Twenty-one files, all in `SOURCES`, each pulling in what it needs through `#include` (include-once). Leaves: `bindings.wgsl` (constants, structs, groups 0 and 1, `f32_inf`, mask and instance helpers, `env_pixel`), `math.wgsl` (pure helpers, no bindings), `features.wgsl` (the four override constants, `RETIRED_BIT`, `RAY_COUNT_MASK`). `sampler.wgsl`: fsh-core's sampler, bit-identical. `bindings_hw.wgsl`: `enable wgpu_ray_query;` and group 2. `traverse_common.wgsl`: slab test, watertight triangle test, ray validity, world normal. `traverse_sw.wgsl`: the two-level BVH traversal; `traverse_hw.wgsl`: ray queries. `trace.wgsl` and `trace_hw.wgsl` are one-line indirections to them, swapped by the assembler, so every other module includes `trace.wgsl` and the hardware kernel is the same source with one name mapped. `camera.wgsl` (filters, pinhole, thin lens, orthographic), `env.wgsl` (eval, pdf, sample, `invert_cdf`), `surface.wgsl` (ray spawning, hit point, shading normal, tinted inputs, counted trace wrappers), `lights.wgsl` (all lamp kinds, emissive triangles, light choice), `catcher.wgsl` (catcher dimensions), `bsdf_tables.wgsl`, `bsdf.wgsl`, `integrator.wgsl` (`path_sample`). Entry kernels (`KERNELS`): `kernel.wgsl` (`KERNEL_ENTRY`, about 3,400 lines and 98 KB assembled), `adaptive.wgsl` (`ADAPTIVE_ENTRY`) and `plumbing.wgsl`, the first placeholder kept as a minimal smoke kernel.

### crates/fsh-render-gpu/src/renderer.rs, accum.rs, emissive.rs · the driver
- refers-to: src/renderer.rs :: GpuRenderer::render_pass, render_pass_scaled, submit, set_resolution_scale, set_upscale, set_adaptive, reset_region, update_camera, framebuffer, framebuffer_async, means, instance_ids, instances_rect, denoised, develop, develop_means, stats, accumulator, device_lost, DEFAULT_TIME_BUDGET; src/accum.rs :: write_bands, clear_region, GpuFramebuffer; src/emissive.rs :: EmissiveTable
- kind: rationale
- logged: v0.3.0 · 2026-12-02
`GpuRenderer` has the CPU `Renderer`'s shape. Native `render_pass` splits a pass into dispatches of about 0.1 s (`DEFAULT_TIME_BUDGET`, `set_time_budget`) over interleaved rows and checks the cancel flag between them; one 640x480 sample costs 0.6 to 0.8 s on lavapipe, so a pass is never one long dispatch (the Windows two-second watchdog). `submit` records one dispatch without waiting, for WebAssembly. Resolution scale, upscale, adaptive settings, region reset and the first-hit ids follow the CPU's rules and meanings; readback refreshes `stats()` with the CPU's `Stats` meanings (rays from the per-pixel counters, samples from the readback). `develop` runs through fsh-render-cpu's develop and denoiser, and `develop_means` does the same for a WebAssembly readback. `EmissiveTable` copies the CPU's emissive set build in the same order with the same f64 sums, packed into `tables` as a header (count, cdf, records, map offsets), the cdf, 20-float records (3 corners, normal, area, emission, pmf, accelerated instance, slot, two-sided) and per-instance slot maps; the emissive group is light record kind 7, last. After a device loss every call fails with `GpuError::DeviceLost`. Refusals added: `adaptive_bands` (Feature: adaptive sampling on a film larger than one storage binding, since neighbours across band edges are not seen) and `environment_size` (Limit: an HDRI whose tables exceed one binding). The `integrator` and `bsdf_tables` refusals are gone.

### crates/fsh-render-gpu · megakernel parity and what did not run
- refers-to: crates/fsh-render-gpu :: (crate)
- kind: verification
- logged: v0.3.0 · 2026-12-02
Traversal: 19,200 camera rays with mixed masks and tmax against fsh-accel: 0 closest-hit and 0 occlusion mismatches, t bit-identical, on lavapipe and llvmpipe GL. Light tables against fsh-render-cpu's exported tables, 4 scenes: 0 mismatches, 396 emissive triangles bit-identical. Parity at 320x240 and 16 spp, CPU on 2 threads against the GPU, mean absolute difference of mean ACEScg radiance per channel: sample (studio, area light, catcher, plastic, gold, glass, coat) 0.00001 on lavapipe and on GL; emissive 0.00003; glass (rough, tinted, thin-walled) 0.00001; sky and sun with a 0.035 thin lens 0.00000; no pixel off by more than 0.02 in any channel. The residual is last-bit rounding of near-horizontal camera rays (fused multiply-add on llvmpipe) flipping a few samples onto the catcher plane; the difference images are black except that horizon line. Driver at 160x120: camera block 76 bytes and a moved camera bit-identical to a fresh renderer; instance ids 19,200 of 19,200 equal to the CPU; rays 160,446 on both; region reset kept 17,200 of 17,200 outside and cleared 2,000 of 2,000 inside; adaptive retired 16,330 on both with equal flags. naga validates all 21 files; `cargo check` of the crate, fsh-commands and fsh-cli natively and of the crate for wasm32 is clean. Not run: any real GPU. In headless Chromium the kernel compiles in Tint (after replacing the literal 3.4028235e38), but SwiftShader's shader compiler is OOM-killed at 5.3 to 5.7 GB even after the one-call-site restructure, and at 4 GB with every override constant off; software WebGPU needs a split kernel (wavefront: trace, shade, shadow) or a smaller preview kernel.

### crates/fsh-render-gpu/src/hwaccel.rs, shaders/traverse_hw.wgsl · hardware ray queries
- refers-to: src/hwaccel.rs :: HwAccel::new, rebuild, layout, group, report, hw_layout_entries; src/shaders/traverse_hw.wgsl :: trace_closest, trace_occluded; src/shaders/traverse_common.wgsl; src/host.rs :: mesh_bases; src/scene.rs :: triangle_buffer, set_hw_tlas
- kind: rationale
- logged: v0.3.0 · 2026-12-02
Bottom level: one BLAS per unique non-empty mesh, built straight from the `tris` buffer (Float32x3 at stride 16, `first_vertex = 3 * tri_base`, non-indexed, `OPAQUE`, `PREFER_FAST_TRACE`), so no vertex copy; the triangle buffer gets `BLAS_INPUT` usage when the device has ray queries. Top level: one instance per accelerated instance in the top tree, transform = its world rows, custom index = its index in `instances` (24 bits), mask = `instance.mask & 0xff`; capacity grows by powers of two and the TLAS and its bind group are reused while the count fits. Contract addition: a mesh root node's `info >> 8` holds the mesh's first triangle slot, so `slot = (nodes[instance.root].info >> 8) + primitive_index`; a slot past 2^24 disables hardware traversal. Closest hit uses `RAY_FLAG_NONE` and then re-runs the software path's watertight test on the committed triangle in object space, so t, u and v come out bit-identical whenever the two agree (always, in every run here); otherwise the hardware values are kept. Occlusion uses `RAY_FLAG_TERMINATE_ON_FIRST_HIT` and is not refined. Rays with a zero or non-finite direction, tmax at or below 0 or no usable mask bits miss as in software; tmin is clamped to 0 for Vulkan. Rebuild rules after each snapshot: nothing for camera or material changes; top level only for transform, mask, tint or material assignment; new BLAS only for meshes whose `Arc<MeshBvh>` changed. wgpu 30 does not implement acceleration-structure update, so the top level is rebuilt (created with update allowed, for when it does). Every build runs inside validation and out-of-memory error scopes, so a failed build becomes a fallback note, never an uncaptured error. The storage-buffer count stays at 8; the TLAS is the only binding of group 2. On wasm32 hwaccel.rs is compiled out: WebGPU offers no ray queries.

### crates/fsh-render-gpu/src/traversal.rs, pipeline.rs · choosing and falling back
- refers-to: src/traversal.rs :: TraversalMode, Traversal, TraversalReport, AccelReport, GpuStats, TRAVERSAL_ENV; src/pipeline.rs :: Kernel::build_variant; src/renderer.rs :: RendererOptions::traversal, settle_traversal, fall_back, traversal, statistics; src/context.rs :: AdapterReport::traversal, traversal_reason
- kind: decision
- logged: v0.3.0 · 2026-12-02
`RendererOptions::traversal` is `Auto` (default), `Software` or `Hardware`; `FORMSHOT_GPU_TRAVERSAL=software|hardware|auto` wins over the option, and any other value is ignored with a note. Automatic means hardware when the device was opened with ray queries, binds 3 groups and 1 acceleration structure per stage and the structures build, else software. Forced hardware on a device without the feature, a failed build or a hardware kernel that does not compile falls back to software with `fallback: true` and a one-line reason. A kernel compile failure is sticky for that renderer; a structure failure is retried on the next snapshot. Kernels are keyed by (features, traversal). Nothing is added to `refusals()`, so traversal never sends a job to the CPU. `AdapterReport` says which traversal an automatic renderer starts with on each adapter ("Hardware: the adapter offers ray queries", "Software: the adapter offers no ray queries").

### crates/fsh-render-gpu · ray-query verification (software Vulkan only)
- refers-to: crates/fsh-render-gpu :: (crate)
- kind: verification
- logged: v0.3.0 · 2026-12-02
Everything ran on lavapipe, Mesa's CPU implementation of Vulkan, which offers wgpu's `EXPERIMENTAL_RAY_QUERY` and builds structures on the CPU. No ray-tracing hardware was available: Vulkan ray tracing on NVIDIA, AMD or Intel, Direct3D 12 DXR and Metal ray queries are all untested, and lavapipe's build and trace times say nothing about real GPUs. naga: 24 reports OK, including the software kernels with default capabilities and the hardware kernel with only `RAY_QUERY` added (3,328 lines). Traversal at 160x120 with masks 1, 2, 4 and 31: 3,152 of 3,152 hits bit-identical to software in t, u, v and ng; occlusion 0 mismatches against the CPU BVH and against software (without the watertight refinement only 486 were bit-identical). Parity at 320x240 and 16 spp against the CPU: sample 0.000010, emissive 0.000051, glass 0.000011, skydof 0.000001 mean absolute difference, all of the residual in the shadow catcher's grazing occlusion probes near the horizon (the emissive scene with the catcher off: 76,800 of 76,800 pixels identical to software). Forcing non-opaque geometry with a watertight confirm halved that residual but was not adopted, since it gives up the opaque fast path on real hardware for a gain far below the tolerance. Rebuilds: moving one instance rebuilt only the top level (0.0006 s, 1,104 bytes) and gave a picture bit-identical to a fresh renderer; a new mesh Arc built 1 BLAS and reused 3. Choice and fallback: every combination of option, variable, GL adapter, empty scene and a broken traverse_hw.wgsl behaved as above with `refusals()` and `take_errors()` empty. Not exercised: more than 2^24 slots or instances, out-of-memory during a build; structure memory is not counted in `device_bytes()` (wgpu does not report it).

### crates/fsh-render-gpu/src/renderer.rs, scene.rs, layout.rs, shaders/kernel.wgsl · adaptive as a frame flag, kernel variants, render region
- refers-to: src/layout.rs :: FRAME_ADAPTIVE, FRAME_REGION, Frame region_x0..region_y1; src/shaders/bindings.wgsl; src/shaders/features.wgsl; src/shaders/kernel.wgsl :: main; src/scene.rs :: run_flags, region, set_adaptive_flag, set_region; src/renderer.rs :: Features::NONE, covers, union, of, RendererOptions::features, needs_specialise, specialise_async, kernel_features, set_adaptive, set_region, region, film_region, KERNEL_SLOTS; src/validate.rs
- kind: decision
- logged: v0.3.0 · 2026-12-02
The megakernel entry above is superseded in three points. (1) Adaptive sampling is no longer an override constant: `USE_ADAPTIVE` is gone, the kernel skips retired pixels when `frame.flags & FRAME_ADAPTIVE` (bit 2) is set, and `set_adaptive` only writes the flag, so turning adaptive on or off never recompiles and every toggle uses one kernel hash; `Features` keeps lamps, catcher and normals. (2) `RendererOptions::features: Option<Features>` means "at least these": `Some(Features::NONE)` builds exactly the scene's variant, the default keeps the scene variant natively and every feature on WebAssembly. The renderer uses its own variant, else a cached one that `covers` the scene, else returns `GpuError::Shader` before any dispatch ("no compiled kernel covers this scene; call specialise_async"); `needs_specialise()` tells the caller, `specialise_async().await` compiles on any target, `kernel_features()` reports what is compiled, and up to `KERNEL_SLOTS` kernels are kept on every target. (3) Render region: Frame grows to 288 bytes with `region_x0, region_y0, region_x1, region_y1` (film pixels) and flag `FRAME_REGION` (bit 3); pixels outside the region return at once. `set_region(Option<PixelRect>)` takes output pixels and maps them through the resolution scale (`film_region`); samples are kept on set and clear, the whole picture is still developed, and statistics (samples, min, max, converged) count only region pixels, so clearing a region lets adaptive sampling resume the rest of the film. `run_flags` and the region survive host rebuilds. Anyone holding a copy of the Frame layout must take the 16 new bytes.

### crates/fsh-render-gpu · adaptive flag, variants and region verification
- refers-to: crates/fsh-render-gpu :: (crate)
- kind: verification
- logged: v0.3.0 · 2026-12-02
On lavapipe at 320x240 with the shader cache off: before the change the first switch to adaptive took 1.01 s in `set_adaptive` and 5.34 s for the next pass (a new pipeline); after it every toggle took 0.000 s and the next 1-spp pass 0.13 to 0.24 s. Through the engine (release builds, shader cache off) the first switch reached 3 samples in 0.67 s instead of 7.18 s. Parity against the CPU is unchanged: sample 0.000010, spheres 0.000010, daylight 0.000001, a scene without lights and catcher 0.000011 mean absolute difference at 16 spp; adaptive retired flags 76,799 or 76,800 of 76,800 equal. Variants: `Some(Features::NONE)` built the scene's own kernel; an ALL renderer on a plain scene reported `needs_specialise`, `specialise_async` compiled in 0.99 s, a second call compiled nothing, and the two kernels drew 19,200 of 19,200 pixels bit-identical. Region (rect 80..240 x 60..120): 9,600 of 9,600 pixels inside reached 6 samples bit-identical to a full-film renderer, 67,200 of 67,200 outside kept 2; a region pass took 0.116 s against 1.137 s for the full film. naga: 24 reports OK, Frame 62 members and 288 bytes on both sides. Not run: a real GPU, the region on llvmpipe GL separately, a region over a film split into several bands; the wasm32 path (`specialise_async` awaited in the window) was compiled for wasm32 and run natively only, and the window does not call it yet.

### crates/fsh-render-gpu/src/shaders/procedural.wgsl · the procedural port
- refers-to: src/shaders/procedural.wgsl :: procedural, proc_*, PROC_*, ProcNearest; src/shaders.rs
- kind: decision
- logged: v0.6.0 · 2026-12-02
`fn procedural(kind: u32, output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32>` ports fsh-materials' ten kinds with the same pcg3d integer hashing, argument order and anti-aliasing, so the patterns agree with the CPU's: their integer parts bit for bit, floats within 1e-4 (largest measured 5.4e-7). The module is self-contained (helpers prefixed `proc_`, `PROC_`, `ProcNearest`); it is now in shaders.rs's table and included by `program.wgsl`, whose `Proc` opcode calls it (GPU texture work, logged below). The interpreter passes at most 16 arguments, the WGSL array holds 12, and the largest kind uses 7. A check assembled kernel.wgsl with its includes plus procedural.wgsl into a shader module on lavapipe with no messages (no name clashes). Software driver only.

### crates/fsh-render-gpu/src/layout.rs, bindings.wgsl, validate.rs · vertex slots, Frame.textures, the 160-byte material
- refers-to: src/layout.rs :: Vertex, vertex_stride, INST_NORMALS, INST_UV_SHIFT, INST_UV_MASK, INST_TANGENTS, MAX_GPU_UV_SETS, MAT_PROGRAM, Frame::textures, Material::program, Material::set_optics; src/shaders/bindings.wgsl :: vertex_uv_sets, vertex_stride; src/validate.rs :: program_report
- kind: decision
- logged: v0.6.0 · 2026-12-02
This supersedes the layouts of the Turn 2 entries above. `Vertex` is one 16-byte attribute slot `{v: [f32; 4]}`; a mesh owns `stride * vertex_count` slots from `Instance.vertex_base`, in this order when present: the authored normal (xyz, 0) with `INST_NORMALS` (bit 3), uv sets 0 and 1 as (u0, v0, u1, v1) and sets 2 and 3 likewise, `ceil(n / 2)` slots for n = `(flags >> 4) & 7` sets, and the tangent (xyz, sign) with `INST_TANGENTS` (bit 7). Uvs are packed as the mesh stores them (v up). Uvs and tangents are packed only for meshes worn by an instance whose program is not constant, so constant scenes keep 16 bytes per vertex with normals; a glTF mesh with normals, one uv set and tangents costs 48. Frame grows from 288 to 304 bytes: `textures` (float offset of the texture directory in `tables`, NONE without textures) at 288, then three pad words. Material grows from 144 to 160 bytes: the record holds `program.base` (identical to the old inputs for constant programs), `program` (float offset of the material's `encode_f32()` blob, NONE for constant or refused programs) with flags bit 0 `MAT_PROGRAM`, and at 144..160 `film_weight, film_thickness, film_ior, dispersion` written by `set_optics` from the material's params (the optics work; host.rs's `build_materials` applies both). Materials sharing one `Arc<Program>` share one blob. naga validated 27 reports with Frame at 66 members and 304 bytes and every struct member by member; `program_report` checks that every admitted opcode has an `OP_<NAME>` constant of the contract's value.

### crates/fsh-render-gpu/src/texpack.rs, host.rs, scene.rs, renderer.rs, refusals.rs · programs and textures in tables
- refers-to: src/texpack.rs :: append, block_len; src/host.rs :: build_materials, append_programs, mesh_attributes, attributes_match, textures_start, programs_start, set_textures; src/scene.rs :: GpuScene::set_textures, TEXTURE_MEMORY; src/renderer.rs :: GpuRenderer::set_textures, Features::programs; src/refusals.rs :: program_refusal, GPU_OPCODES, GPU_PROCEDURALS
- kind: decision
- logged: v0.6.0 · 2026-12-02
The 8 storage bindings are taken, so programs and texels go into `tables`, whose blocks are now: environment, BSDF energy, textures, program blobs, emissive. The texture block at `Frame.textures` = D holds offsets relative to D (so they stay exact floats however long the environment is): `[N, lut, 0, 0]`, N records `[levels, colour space (0 srgb, 1 linear, 2 acescg, 3 data), storage (0 rgba8, 1 rgbaf32), first level record]` (levels 0 for a missing image or a malformed level 0; levels after a malformed one are left out, as the CPU stops there), level records `[width, height, texel offset >> 16, texel offset & 0xffff]`, the 256 floats of `srgb8_table()`, then texels (rgba8 as `r + 256 g` and `b + 256 a`, rgbaf32 as four floats). A texture index past N samples the fallback. `GpuScene::set_textures` uploads only what changed; material edits rewrite blobs; an environment change rewrites material records (program offsets move); a change in packed attributes rebuilds geometry. A fourth `Features` member, `programs` (`USE_PROGRAMS`), removes the interpreter at pipeline creation for scenes without programs; WebAssembly always builds every feature, so the window's kernel grows. Refusals: `material_program` (Feature) for a used material whose program fails `check()`, needs more than 32 registers, uses an opcode outside `GPU_OPCODES` (0 to 24), reads a uv set past 4 or a procedural outside `GPU_PROCEDURALS` (all ten); refused programs are not uploaded and the job renders on the CPU. `texture_memory` (Limit) when `tables` would exceed `max_storage_buffer_binding_size`, from `set_textures` (pixels kept until new ones fit) or a full upload; through `GpuPreview::set_textures` it stops the device so the CPU takes over. Not provoked in a run.

### crates/fsh-render-gpu/src/shaders/texture.wgsl, program.wgsl, surface.wgsl, integrator.wgsl, lights.wgsl, camera.wgsl, features.wgsl · the interpreter in WGSL
- refers-to: src/shaders/texture.wgsl :: tex_sample; src/shaders/program.wgsl :: HitCtx, run_program, atan2_p, acos_p, sanitize_inputs; src/shaders/surface.wgsl :: hit_ctx, shade_inputs, shading_normal; src/shaders/integrator.wgsl :: camera_cone, cone_widening, CONE_MIN_COS, dispersion_channel, dispersion_ior; src/shaders/lights.wgsl; src/shaders/camera.wgsl :: camera_cone; src/shaders/features.wgsl :: USE_PROGRAMS; src/shaders.rs :: SOURCES
- kind: decision
- logged: v0.6.0 · 2026-12-02
`tex_sample(t, uv, footprint, wrap, mode, fallback)` reads the directory and filters as the CPU sampler does. `run_program(offset, ctx, &m, &ns)` runs every opcode 0 to 24 (24 is `Label`) from the blob and calls `procedural(kind, output, &args, count)` from procedural.wgsl; `sanitize_inputs` ports `SurfaceInputs::sanitized` and sets `eta = specular_ior`. `atan2` and `acos` are Cephes polynomials (`atan2_p`, `acos_p`), because lavapipe's driver versions moved projected uvs by up to 6e-4. `shade_inputs` in surface.wgsl builds `HitCtx` exactly as the CPU's `hit_context` and runs the program (behind `USE_PROGRAMS` and `MAT_PROGRAM`), then the tint; emissive triangle samples in lights.wgsl run it at the sample point with footprint 0. The integrator carries the CPU's ray cone, so footprints match. The merged integrator.wgsl keeps the CPU's order at a hit: `shade_inputs`, regularisation, opacity, `eta = m.eta`, then the material record's optics: a dispersive transmissive hit draws `DIM_WAVELENGTH` and shifts the evaluated `specular_ior` (`dispersion_ior`), and `bsdf_add_film` adds the film after `bsdf_new` (bsdf.wgsl ports the Airy film; the rough film albedo is averaged over visible normals as on the CPU). The kernel assembles to about 4,350 lines (software) and 4,268 (hardware), against about 3,400 before; the film code is compiled into every kernel (no override constant for it).

### crates/fsh-render-gpu · programs, textures and optics verification (software drivers only)
- refers-to: crates/fsh-render-gpu :: (crate)
- kind: verification
- logged: v0.6.0 · 2026-12-02
On lavapipe: constant scenes against the CPU at 320 by 240, 16 spp, unchanged (sample and spheres 0.000010, product-white 0.000004, daylight 0.000001). 77 programs at 64 random hit contexts each, every SurfaceInputs field, eta and the normal compared with `Program::evaluate`: largest difference 1.4e-5, apart from bump through cylindrical and spherical projections (up to 3.7e-3 on 31 of 2560 values, where the CPU itself moves by 1.9e-2 for a one-ulp nudge of the hit) and procedural outputs compared while procedural.wgsl was still a stub. A textured sample scene (uv checker, a normal map with roughness from alpha, box-projected colour and bump, a spherical checker; 128 px textures with mips) against tex-cpu's CPU tracer: mean absolute difference 0.000083, 0.079 % of pixels over 0.02, with ray queries and with software traversal. Optics scenes against the CPU on lavapipe: soap bubbles 0.00001, the anodised and pearl presets 0.00001, an SF11 prism and a diamond 0.00000, a rough prism 0.00007; on llvmpipe GL bubbles 0.00001 and the prism 0.00000. Not run: a real GPU, Metal, Direct3D 12, SwiftShader or browser WebGPU with programs, the `texture_memory` refusal, a texture block past 2^24 floats.

### crates/fsh-render-gpu/src/texpack.rs, shaders/texture.wgsl · storage 2, opaque 8-bit texels in one float
- refers-to: src/texpack.rs :: STORAGE_RGBA8, STORAGE_RGBAF32, STORAGE_RGB8, storage; src/shaders/texture.wgsl :: TEX_STORAGE_RGB8
- kind: decision
- logged: v0.6.0 · 2026-12-02
Three Khronos samples (NormalTangentMirrorTest 145 MB of tables, WaterBottle 190 MB, AlphaBlendModeTest 156 MB) were refused by lavapipe's 128 MiB binding (`texture_memory`) and drawn by the CPU. An 8-bit image whose every level has alpha 255 now packs as storage 2 (`STORAGE_RGB8`): one float per texel, `r + 256 g + 65536 b` (an exact integer below 2^24), instead of two; storage 0 (rgba8, two floats) and 1 (rgbaf32, four) are unchanged. All three now render on the GPU within 0.0008 of the CPU. MATERIALS_SEAMS.md section 6 lists storage 0 and 1 only; docs/GPU-ENGINE.md now lists all three.

### crates/fsh-render-gpu/src/renderer.rs, shaders/integrator.wgsl · region updates and the bent-normal clamp
- refers-to: src/renderer.rs :: GpuRenderer::update_region, apply_snapshot, set_snapshot; src/shaders/integrator.wgsl :: clamp_bent_normal
- kind: decision
- logged: v0.6.0 · 2026-12-02
`set_snapshot` is split into `apply_snapshot` and the reset, and `update_region(snapshot, instances, pad)` applies a snapshot without resetting and clears only the first-hit rectangle of the given instances (answering the rectangle, or none when a full reset is needed), so a material edit on the GPU restarts only the edited parts as on the CPU. `clamp_bent_normal` ports the CPU's clamp of program-changed normals. QA table at 320 by 240 and 16 spp against the CPU on lavapipe, ray queries and software traversal: 30 scenes (textures, labels, procedurals, thin film, dispersion, normal maps, alpha blend and mask, the library, under the sky and under an HDRI), every mean absolute difference at most 0.0009 and no NaN. First renders of a programs scene after a new build compile that kernel variant (15 to 35 s on lavapipe, then cached).

### (workspace) · clippy clean under the pinned toolchain
- refers-to: crates/fsh-core/src/color.rs :: planckian_xy; crates/fsh-materials/src/bsdf.rs :: Bsdf::sample, Bsdf::prepare; crates/fsh-materials/src/tables.rs :: DielGroup, fill_diel; crates/fsh-scene/src/mesh.rs :: compute_normals; crates/fsh-io/src/clean.rs; crates/fsh-io/src/gltf.rs; crates/fsh-io/src/png.rs
- kind: decision
- logged: v0.4.0 · 2026-12-02
CI's engine job runs `./formshot engine check`, which is clippy over the whole workspace with `-D warnings` on the pinned 1.99.1. It failed on main from the 0.2.0 merge on: first on three fsh-core literals, and those errors hid the crates behind them. `planckian_xy` keeps the Kim et al. coefficients as published, with `clippy::excessive_precision` allowed on that one function (each literal rounds to the same f32 either way). `Bsdf::sample` and `Bsdf::prepare` keep their negated comparisons (`!(pdf > 0.0)`, `!(wl.z < 0.0)`, `!(side.abs() > 1e-9)`) because they are also true for NaN, which is how a broken sample is rejected; the rewrite clippy suggests would let NaN through, so `clippy::neg_cmp_op_on_partial_ord` is allowed on those two functions instead. `fill_diel` names its worker groups with a `DielGroup` alias (type_complexity). Fixed-size records are read with `as_chunks::<N>()` instead of `chunks_exact(N)` (the 1.99 lint chunks_exact_to_as_chunks): triangle indices in `compute_normals` and in the clean-up pass, glTF positions and UVs, the PNG palette and tRNS.

### (workspace) · clippy and identity after the lint fixes
- refers-to: crates/fsh-cli :: render, convert, info, bench
- kind: verification
- logged: v0.4.0 · 2026-12-02
Run: `./formshot engine check` passes (cargo check and clippy over the workspace, all targets, `-D warnings`); the same two commands with an empty target folder took 118 s on 2 cores. The fixed release engine against the one built before the fixes: `render sample` (320x240, 8 spp, CPU) byte-identical, 1 and 2 threads byte-identical, the sample written as GLB, imported and rendered byte-identical, `info` identical; `bench` on lavapipe Vulkan and llvmpipe GL still 0.00001 mean absolute difference from the CPU picture.
