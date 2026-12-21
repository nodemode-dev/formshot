use bytemuck::{Pod, Zeroable};

/// Absent index or offset.
pub const NONE: u32 = u32::MAX;
/// Workgroup width of every kernel.
pub const WORKGROUP_X: u32 = 8;
/// Workgroup height of every kernel.
pub const WORKGROUP_Y: u32 = 8;
/// Storage buffers bound by the main kernel (the WebGPU default limit).
pub const MIN_STORAGE_BUFFERS: u32 = 8;
/// Smallest uniform binding the kernel needs (the Sobol table).
pub const MIN_UNIFORM_BINDING: u64 = 8192;
/// Entries in the WGSL traversal stack; a scene whose `stack_bound` exceeds it is refused.
pub const TRACE_STACK: u32 = 64;
/// Byte stride of one band record in the band uniform buffer.
pub const BAND_STRIDE: u64 = 256;
/// Low byte of `BvhNode::info`: leaf count (0 = interior).
pub const COUNT_MASK: u32 = 0xff;
/// Shift of the upper 24 bits of `BvhNode::info`: the visibility mask on top-level nodes, the mesh's first triangle
/// slot on a mesh root (hardware traversal maps a primitive index to a slot with it).
pub const MESH_BASE_SHIFT: u32 = 8;
/// First triangle slots must stay below this to fit a mesh root's `info`.
pub const MESH_BASE_LIMIT: u32 = 1 << 24;
/// Bind groups the hardware traversal kernel uses (scene, film, acceleration structure).
pub const HW_BIND_GROUPS: u32 = 3;
/// Largest instance index a top-level instance's 24-bit custom index can carry.
pub const HW_CUSTOM_LIMIT: u32 = 1 << 24;

/// Bind group of scene data.
pub const GROUP_SCENE: u32 = 0;
/// Bind group of the film.
pub const GROUP_FILM: u32 = 1;
/// Bind group of the hardware acceleration structure (ray-query variant only).
pub const GROUP_HW: u32 = 2;

/// Group 0: `Frame` uniform.
pub const B_FRAME: u32 = 0;
/// Group 0: Sobol direction numbers, uniform.
pub const B_SOBOL: u32 = 1;
/// Group 0: `array<BvhNode>`.
pub const B_NODES: u32 = 2;
/// Group 0: `array<Triangle>`.
pub const B_TRIS: u32 = 3;
/// Group 0: `array<Vertex>` vertex attribute slots (normals, uv sets, tangents).
pub const B_VERTS: u32 = 4;
/// Group 0: `array<Instance>`.
pub const B_INSTANCES: u32 = 5;
/// Group 0: `array<Material>`.
pub const B_MATERIALS: u32 = 6;
/// Group 0: `array<Light>`.
pub const B_LIGHTS: u32 = 7;
/// Group 0: `array<f32>` environment and BSDF tables.
pub const B_TABLES: u32 = 8;
/// Group 1: `Band` uniform.
pub const B_BAND: u32 = 0;
/// Group 1: `array<AccumPixel>`, read-write.
pub const B_ACCUM: u32 = 1;
/// Group 2: top-level acceleration structure.
pub const B_TLAS: u32 = 0;

/// `Frame::cam_projection`: perspective.
pub const PROJ_PERSPECTIVE: u32 = 0;
/// `Frame::cam_projection`: orthographic.
pub const PROJ_ORTHOGRAPHIC: u32 = 1;
/// `Frame::cam_projection`: shifted perspective.
pub const PROJ_SHIFTED: u32 = 2;
/// `Frame::cam_projection`: equidistant fisheye.
pub const PROJ_FISHEYE_EQUIDISTANT: u32 = 3;
/// `Frame::cam_projection`: equisolid-angle fisheye.
pub const PROJ_FISHEYE_EQUISOLID: u32 = 4;
/// `Frame::cam_projection`: equirectangular panorama.
pub const PROJ_EQUIRECTANGULAR: u32 = 5;
/// `Frame::cam_projection`: cylindrical panorama.
pub const PROJ_CYLINDRICAL: u32 = 6;
/// `Frame::filter_kind`: box.
pub const FILTER_BOX: u32 = 0;
/// `Frame::filter_kind`: tent, `filter_param` is the radius.
pub const FILTER_TENT: u32 = 1;
/// `Frame::filter_kind`: Gaussian, `filter_param` is sigma.
pub const FILTER_GAUSSIAN: u32 = 2;
/// `Frame::background`: environment.
pub const BG_ENVIRONMENT: u32 = 0;
/// `Frame::background`: flat colour.
pub const BG_COLOUR: u32 = 1;
/// `Frame::background`: transparent.
pub const BG_TRANSPARENT: u32 = 2;
/// `Frame::flags`: the BSDF energy tables are present in `tables`.
pub const FRAME_BSDF_TABLES: u32 = 1 << 0;
/// `Frame::flags`: group 2 holds a top-level acceleration structure.
pub const FRAME_HW_TLAS: u32 = 1 << 1;
/// `Frame::flags`: adaptive sampling is on; the megakernel skips retired pixels.
pub const FRAME_ADAPTIVE: u32 = 1 << 2;
/// `Frame::flags`: passes add samples only to film pixels inside `region_x0..region_x1`, `region_y0..region_y1`.
pub const FRAME_REGION: u32 = 1 << 3;

/// `Instance::flags`: the transform swaps handedness.
pub const INST_FLIP: u32 = 1 << 0;
/// `Instance::flags`: the instance is in the top tree.
pub const INST_IN_TREE: u32 = 1 << 1;
/// `Instance::flags`: `tint` replaces the material's base colour.
pub const INST_TINT: u32 = 1 << 2;
/// `Instance::flags`: the mesh's vertex slots start with authored normals.
pub const INST_NORMALS: u32 = 1 << 3;
/// `Instance::flags`: shift of the 3-bit count of uv sets in the mesh's vertex slots (0..=4).
pub const INST_UV_SHIFT: u32 = 4;
/// `Instance::flags`: mask of the uv set count after the shift.
pub const INST_UV_MASK: u32 = 7;
/// `Instance::flags`: the mesh's vertex slots end with a tangent and sign.
pub const INST_TANGENTS: u32 = 1 << 7;
/// Uv sets the vertex record carries; a program reading more is refused (`material_program`).
pub const MAX_GPU_UV_SETS: u32 = 4;

/// `Material::flags`: the material runs the program at `Material::program` (a float offset into `tables`).
pub const MAT_PROGRAM: u32 = 1 << 0;

/// `Material::medium_flags`: a closed transmissive solid (transmission on, not thin-walled).
pub const MED_SOLID: u32 = 1 << 0;
/// `Material::medium_flags`: the solid takes part in nesting (priority above 0).
pub const MED_NESTS: u32 = 1 << 1;
/// `Material::medium_flags`: the solid's interior absorbs or scatters (`interior_*` hold its coefficients).
pub const MED_INTERIOR: u32 = 1 << 2;
/// `Material::medium_flags`: the interior scatters in some channel.
pub const MED_SCATTERS: u32 = 1 << 3;
/// `Material::medium_flags`: an index-matched, fully transmissive, uncoated boundary that shadow rays leaving a
/// medium pass.
pub const MED_NULL: u32 = 1 << 4;
/// `Material::medium_flags`: subsurface random walk (`sss_*` hold its coefficients and mix weight).
pub const MED_SSS: u32 = 1 << 5;
/// Entries of the per-path medium stack in the kernel; a scene that could put a path inside more media (walks
/// included) at once is refused (`media_depth`).
pub const MEDIUM_STACK: u32 = 4;

/// Visibility bit: camera rays.
pub const M_CAMERA: u32 = 1;
/// Visibility bit: shadow rays.
pub const M_SHADOW: u32 = 2;
/// Visibility bit: diffuse bounces.
pub const M_DIFFUSE: u32 = 4;
/// Visibility bit: glossy bounces.
pub const M_GLOSSY: u32 = 8;
/// Visibility bit: transmission bounces.
pub const M_TRANSMISSION: u32 = 16;

/// `Light::kind` values.
pub const LIGHT_RECT: u32 = 0;
/// Disc.
pub const LIGHT_DISC: u32 = 1;
/// Point.
pub const LIGHT_POINT: u32 = 2;
/// Sphere.
pub const LIGHT_SPHERE: u32 = 3;
/// Spot.
pub const LIGHT_SPOT: u32 = 4;
/// Directional (delta) sun.
pub const LIGHT_DIRECTIONAL: u32 = 5;
/// Sun disc.
pub const LIGHT_SUN: u32 = 6;
/// The emissive-triangle group: the last record when `Frame::emissive` is set; never hit or sampled as a lamp.
pub const LIGHT_EMISSIVE: u32 = 7;
/// Floats per emissive triangle record in `tables`: corners 0..9, normal 9..12, area 12, emission 13..16, pmf 16,
/// instance 17, slot 18, two-sided 19 (u32 words stored by bit pattern).
pub const EMISSIVE_STRIDE: u32 = 20;
/// Floats of the emissive block header: triangle count, cdf offset, record offset, instance map offset.
pub const EMISSIVE_HEADER: u32 = 4;
/// `Light::flags`: visible to camera rays.
pub const LF_CAMERA: u32 = 1 << 0;
/// `Light::flags`: visible in specular chains.
pub const LF_SPECULAR: u32 = 1 << 1;
/// `Light::flags`: lights surfaces (diffuse or specular).
pub const LF_LIGHTS_SURFACES: u32 = 1 << 2;
/// `Light::flags`: casts shadows.
pub const LF_SHADOWS: u32 = 1 << 3;
/// `Light::flags`: emits from both faces.
pub const LF_TWO_SIDED: u32 = 1 << 4;

/// BSDF table: cosine samples per row.
pub const BSDF_NM: u32 = 32;
/// BSDF table: roughness rows.
pub const BSDF_NR: u32 = 32;
/// BSDF table: dielectric eta steps per side.
pub const BSDF_NX: u32 = 16;
/// BSDF table: sheen roughness rows.
pub const BSDF_NS: u32 = 16;

/// Camera, integrator, environment, counts, the render region, the texture directory offset (`textures`, a float
/// offset into `tables`, `NONE` without textures), the lighting block offset (`lighting`, `NONE` when the lighting
/// is neutral), the most scattering events of one subsurface walk (`walk_steps`, the integrator settings'
/// `max_subsurface_steps`), the transport word (motion and spectral) and the geometry block offset (`geometry`,
/// cutaways and rounded edges, `NONE` when the scene has neither); uniform at group 0 binding 0 (352 bytes).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct Frame {
    pub cam_position: [f32; 3],
    pub cam_projection: u32,
    pub cam_right: [f32; 3],
    pub cam_tan_x: f32,
    pub cam_up: [f32; 3],
    pub cam_tan_y: f32,
    pub cam_forward: [f32; 3],
    pub cam_aperture: f32,
    pub cam_focus: f32,
    pub cam_half_w: f32,
    pub cam_half_h: f32,
    pub cam_shift_x: f32,
    pub cam_shift_y: f32,
    pub cam_aspect: f32,
    pub cam_fish_fov: f32,
    pub cam_fish_edge: f32,
    pub cam_blades: u32,
    pub cam_blade_rot: f32,
    pub cam_squeeze: f32,
    pub emissive: u32,
    pub width: u32,
    pub height: u32,
    pub film_w: f32,
    pub film_h: f32,
    pub seed: u32,
    pub max_bounces: u32,
    pub max_transmission: u32,
    pub roulette_start: u32,
    pub indirect_clamp: f32,
    pub roughness_floor: f32,
    pub filter_kind: u32,
    pub filter_param: f32,
    pub background: u32,
    pub ground_on: u32,
    pub ground_height: f32,
    pub ground_reflection: f32,
    pub background_colour: [f32; 3],
    pub ground_material: u32,
    pub env_w: u32,
    pub env_h: u32,
    pub env_total: f32,
    pub env_scale: f32,
    pub env_cos_r: f32,
    pub env_sin_r: f32,
    pub env_black: u32,
    pub env_pixels: u32,
    pub env_func: u32,
    pub env_cond: u32,
    pub env_marg: u32,
    pub light_count: u32,
    pub env_prob: f32,
    pub lamp_total: f32,
    pub instance_count: u32,
    pub material_count: u32,
    pub top_count: u32,
    pub node_count: u32,
    pub triangle_count: u32,
    pub stack_bound: u32,
    pub bsdf_cond: u32,
    pub bsdf_cond_avg: u32,
    pub bsdf_diel: u32,
    pub bsdf_sheen: u32,
    pub flags: u32,
    pub revision: u32,
    pub samples: u32,
    pub pass_index: u32,
    pub region_x0: u32,
    pub region_y0: u32,
    pub region_x1: u32,
    pub region_y1: u32,
    pub textures: u32,
    pub lighting: u32,
    pub walk_steps: u32,
    pub transport: u32,
    pub geometry: u32,
    pub fibres: u32,
    pub pad4: u32,
    pub pad5: u32,
}

/// `Instance::flags`: the instance moves within the shutter; its motion keys are in the transport block.
pub const INST_MOVING: u32 = 1 << 8;

/// Byte offset of `Frame::samples`, written alone before each pass.
pub const FRAME_SAMPLES_OFFSET: u64 = 296;
/// Bytes at the start of `Frame` that hold the camera (position through `cam_squeeze`), written alone on a camera move.
pub const FRAME_CAMERA_BYTES: u64 = 108;

/// Sobol direction numbers, dimension `d` bit `b` at flat index `d * 32 + b`; uniform at group 0 binding 1.
#[repr(C)]
#[derive(Clone, Copy, Debug, PartialEq, Pod, Zeroable)]
pub struct Sobol {
    pub v: [[u32; 4]; 512],
}

/// One BVH node (32 bytes); fsh_accel::GpuNode with `meta` named `info` (`meta` is reserved in WGSL).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct BvhNode {
    pub min: [f32; 3],
    pub data: u32,
    pub max: [f32; 3],
    pub info: u32,
}

/// One triangle in leaf order (48 bytes): object-space corners, each with its mesh-relative vertex index.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct Triangle {
    pub c0: [f32; 3],
    pub i0: u32,
    pub c1: [f32; 3],
    pub i1: u32,
    pub c2: [f32; 3],
    pub i2: u32,
}

/// One 16-byte vertex attribute slot. A mesh's vertices are `stride` slots each (`vertex_stride`), in this order and
/// only for what the mesh carries: authored normal (xyz, w 0), uv sets 0 and 1 (u0, v0, u1, v1), uv sets 2 and 3,
/// tangent (xyz, handedness sign in w). Uvs are packed as the mesh stores them (v pointing up). The instance flags
/// say which are present.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct Vertex {
    pub v: [f32; 4],
}

/// Slots per vertex for a mesh with the given attributes.
pub fn vertex_stride(normals: bool, uv_sets: u32, tangents: bool) -> u32 {
    u32::from(normals) + uv_sets.min(MAX_GPU_UV_SETS).div_ceil(2) + u32::from(tangents)
}

/// One instance (128 bytes).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct Instance {
    pub world: [[f32; 4]; 3],
    pub inv: [[f32; 4]; 3],
    pub tint: [f32; 3],
    pub material: u32,
    pub root: u32,
    pub vertex_base: u32,
    pub mask: u32,
    pub flags: u32,
}

/// Sanitized surface inputs of one material (240 bytes), mirroring fsh_materials::SurfaceInputs, then the thin film
/// and dispersion of fsh_materials::Optics, then the medium the material's part encloses (fsh_render_cpu's `Medium`):
/// interior and subsurface coefficients, the medium's index of refraction, its nesting priority and `MED_*` flags.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct Material {
    pub base_color: [f32; 3],
    pub base_weight: f32,
    pub specular_color: [f32; 3],
    pub base_metalness: f32,
    pub transmission_color: [f32; 3],
    pub base_diffuse_roughness: f32,
    pub coat_color: [f32; 3],
    pub specular_weight: f32,
    pub fuzz_color: [f32; 3],
    pub specular_roughness: f32,
    pub emission: [f32; 3],
    pub specular_ior: f32,
    pub specular_anisotropy: f32,
    pub transmission_weight: f32,
    pub coat_weight: f32,
    pub coat_roughness: f32,
    pub coat_ior: f32,
    pub fuzz_weight: f32,
    pub fuzz_roughness: f32,
    pub opacity: f32,
    pub thin_walled: u32,
    pub eta: f32,
    pub program: u32,
    pub flags: u32,
    pub film_weight: f32,
    pub film_thickness: f32,
    pub film_ior: f32,
    pub dispersion: f32,
    pub interior_a: [f32; 3],
    pub interior_g: f32,
    pub interior_s: [f32; 3],
    pub medium_ior: f32,
    pub sss_a: [f32; 3],
    pub sss_g: f32,
    pub sss_s: [f32; 3],
    pub sss_weight: f32,
    pub medium_flags: u32,
    pub medium_priority: u32,
    pub medium_pad0: u32,
    pub medium_pad1: u32,
}

impl Material {
    /// Writes the thin film and dispersion of `o`.
    pub fn set_optics(&mut self, o: &fsh_materials::Optics) {
        self.film_weight = o.film_weight;
        self.film_thickness = o.film_thickness;
        self.film_ior = o.film_ior;
        self.dispersion = o.dispersion;
    }
}

/// One analytic lamp with its selection probability (96 bytes).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct Light {
    pub kind: u32,
    pub flags: u32,
    pub prob: f32,
    pub cdf: f32,
    pub emission: [f32; 3],
    pub area: f32,
    pub p: [f32; 3],
    pub radius: f32,
    pub u: [f32; 3],
    pub cos_inner: f32,
    pub v: [f32; 3],
    pub cos_outer: f32,
    pub n: [f32; 3],
    pub importance: f32,
}

/// Which rows of the film one dispatch covers; one 256-byte slot per band in the band uniform buffer. With
/// `row_step` > 1 a dispatch covers band rows `row_phase, row_phase + row_step, ...` only. The `adapt_*` words carry
/// the adaptive sampling rule for the retire kernel (`adapt_on` 0 clears every retired flag). `pass_mask` holds the
/// `PASS_GROUP_*` bits of fsh_render_cpu's `PassLayout` (0 for the beauty alone), `pass_stride` the accumulation
/// records per pixel (1 for the beauty alone; pass floats follow the beauty record in the CPU's layout) and
/// `ao_distance` the ambient occlusion ray length.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct Band {
    pub y0: u32,
    pub rows: u32,
    pub width: u32,
    pub first_pixel: u32,
    pub row_step: u32,
    pub row_phase: u32,
    pub adapt_warmup: u32,
    pub adapt_on: u32,
    pub adapt_threshold: f32,
    pub adapt_revive: f32,
    pub adapt_floor: f32,
    pub pass_mask: u32,
    pub pass_stride: u32,
    pub ao_distance: f32,
    pub pad0: u32,
    pub pad1: u32,
}

/// Running sums of one pixel (64 bytes), the fields of fsh_render_cpu::PixelSums.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq, Pod, Zeroable)]
pub struct AccumPixel {
    pub radiance: [f32; 3],
    pub alpha: f32,
    pub albedo: [f32; 3],
    pub lum_sq: f32,
    pub normal: [f32; 3],
    pub depth: f32,
    pub hits: u32,
    pub count: u32,
    pub spare0: u32,
    pub spare1: u32,
}

const _: () = {
    assert!(std::mem::size_of::<Frame>() == 352);
    assert!(std::mem::size_of::<Sobol>() == 8192);
    assert!(std::mem::size_of::<BvhNode>() == 32);
    assert!(std::mem::size_of::<Triangle>() == 48);
    assert!(std::mem::size_of::<Vertex>() == 16);
    assert!(std::mem::size_of::<Instance>() == 128);
    assert!(std::mem::size_of::<Material>() == 240);
    assert!(std::mem::size_of::<Light>() == 96);
    assert!(std::mem::size_of::<Band>() == 64);
    assert!(std::mem::size_of::<AccumPixel>() == 64);
    assert!(std::mem::offset_of!(Frame, samples) as u64 == FRAME_SAMPLES_OFFSET);
    assert!(std::mem::offset_of!(Frame, emissive) as u64 == FRAME_CAMERA_BYTES);
};
