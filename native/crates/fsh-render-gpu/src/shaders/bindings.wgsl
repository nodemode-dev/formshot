const NONE: u32 = 0xffffffffu;
const WORKGROUP_X: u32 = 8u;
const WORKGROUP_Y: u32 = 8u;
const TRACE_STACK: u32 = 64u;
const F32_INF_BITS: u32 = 0x7f800000u;

const COUNT_MASK: u32 = 0xffu;
const MASK_SHIFT: u32 = 8u;

const INST_FLIP: u32 = 1u;
const INST_IN_TREE: u32 = 2u;
const INST_TINT: u32 = 4u;
const INST_NORMALS: u32 = 8u;
const INST_UV_SHIFT: u32 = 4u;
const INST_UV_MASK: u32 = 7u;
const INST_TANGENTS: u32 = 128u;
const MAT_PROGRAM: u32 = 1u;
const MED_SOLID: u32 = 1u;
const MED_NESTS: u32 = 2u;
const MED_INTERIOR: u32 = 4u;
const MED_SCATTERS: u32 = 8u;
const MED_NULL: u32 = 16u;
const MED_SSS: u32 = 32u;

const M_CAMERA: u32 = 1u;
const M_SHADOW: u32 = 2u;
const M_DIFFUSE: u32 = 4u;
const M_GLOSSY: u32 = 8u;
const M_TRANSMISSION: u32 = 16u;

const LIGHT_RECT: u32 = 0u;
const LIGHT_DISC: u32 = 1u;
const LIGHT_POINT: u32 = 2u;
const LIGHT_SPHERE: u32 = 3u;
const LIGHT_SPOT: u32 = 4u;
const LIGHT_DIRECTIONAL: u32 = 5u;
const LIGHT_SUN: u32 = 6u;
const LIGHT_EMISSIVE: u32 = 7u;
const EMISSIVE_STRIDE: u32 = 20u;
const LF_CAMERA: u32 = 1u;
const LF_SPECULAR: u32 = 2u;
const LF_LIGHTS_SURFACES: u32 = 4u;
const LF_SHADOWS: u32 = 8u;
const LF_TWO_SIDED: u32 = 16u;

const PROJ_PERSPECTIVE: u32 = 0u;
const PROJ_ORTHOGRAPHIC: u32 = 1u;
const PROJ_SHIFTED: u32 = 2u;
const PROJ_FISHEYE_EQUIDISTANT: u32 = 3u;
const PROJ_FISHEYE_EQUISOLID: u32 = 4u;
const PROJ_EQUIRECTANGULAR: u32 = 5u;
const PROJ_CYLINDRICAL: u32 = 6u;
const FILTER_BOX: u32 = 0u;
const FILTER_TENT: u32 = 1u;
const FILTER_GAUSSIAN: u32 = 2u;
const BG_ENVIRONMENT: u32 = 0u;
const BG_COLOUR: u32 = 1u;
const BG_TRANSPARENT: u32 = 2u;
const FRAME_BSDF_TABLES: u32 = 1u;
const FRAME_HW_TLAS: u32 = 2u;
const FRAME_ADAPTIVE: u32 = 4u;
const FRAME_REGION: u32 = 8u;

const BSDF_NM: u32 = 32u;
const BSDF_NR: u32 = 32u;
const BSDF_NX: u32 = 16u;
const BSDF_NS: u32 = 16u;

const ACESCG_LUMINANCE: vec3<f32> = vec3<f32>(0.27222872, 0.67408177, 0.05368952);

struct Frame {
    cam_position: vec3<f32>,
    cam_projection: u32,
    cam_right: vec3<f32>,
    cam_tan_x: f32,
    cam_up: vec3<f32>,
    cam_tan_y: f32,
    cam_forward: vec3<f32>,
    cam_aperture: f32,
    cam_focus: f32,
    cam_half_w: f32,
    cam_half_h: f32,
    cam_shift_x: f32,
    cam_shift_y: f32,
    cam_aspect: f32,
    cam_fish_fov: f32,
    cam_fish_edge: f32,
    cam_blades: u32,
    cam_blade_rot: f32,
    cam_squeeze: f32,
    emissive: u32,
    width: u32,
    height: u32,
    film_w: f32,
    film_h: f32,
    seed: u32,
    max_bounces: u32,
    max_transmission: u32,
    roulette_start: u32,
    indirect_clamp: f32,
    roughness_floor: f32,
    filter_kind: u32,
    filter_param: f32,
    background: u32,
    ground_on: u32,
    ground_height: f32,
    ground_reflection: f32,
    background_colour: vec3<f32>,
    ground_material: u32,
    env_w: u32,
    env_h: u32,
    env_total: f32,
    env_scale: f32,
    env_cos_r: f32,
    env_sin_r: f32,
    env_black: u32,
    env_pixels: u32,
    env_func: u32,
    env_cond: u32,
    env_marg: u32,
    light_count: u32,
    env_prob: f32,
    lamp_total: f32,
    instance_count: u32,
    material_count: u32,
    top_count: u32,
    node_count: u32,
    triangle_count: u32,
    stack_bound: u32,
    bsdf_cond: u32,
    bsdf_cond_avg: u32,
    bsdf_diel: u32,
    bsdf_sheen: u32,
    flags: u32,
    revision: u32,
    samples: u32,
    pass_index: u32,
    region_x0: u32,
    region_y0: u32,
    region_x1: u32,
    region_y1: u32,
    textures: u32,
    lighting: u32,
    walk_steps: u32,
    transport: u32,
    geometry: u32,
    fibres: u32,
    pad4: u32,
    pad5: u32,
}

struct Sobol {
    v: array<vec4<u32>, 512>,
}

struct BvhNode {
    min: vec3<f32>,
    data: u32,
    max: vec3<f32>,
    info: u32,
}

struct Triangle {
    c0: vec3<f32>,
    i0: u32,
    c1: vec3<f32>,
    i1: u32,
    c2: vec3<f32>,
    i2: u32,
}

struct Vertex {
    v: vec4<f32>,
}

struct Instance {
    world: array<vec4<f32>, 3>,
    inv: array<vec4<f32>, 3>,
    tint: vec3<f32>,
    material: u32,
    root: u32,
    vertex_base: u32,
    mask: u32,
    flags: u32,
}

struct Material {
    base_color: vec3<f32>,
    base_weight: f32,
    specular_color: vec3<f32>,
    base_metalness: f32,
    transmission_color: vec3<f32>,
    base_diffuse_roughness: f32,
    coat_color: vec3<f32>,
    specular_weight: f32,
    fuzz_color: vec3<f32>,
    specular_roughness: f32,
    emission: vec3<f32>,
    specular_ior: f32,
    specular_anisotropy: f32,
    transmission_weight: f32,
    coat_weight: f32,
    coat_roughness: f32,
    coat_ior: f32,
    fuzz_weight: f32,
    fuzz_roughness: f32,
    opacity: f32,
    thin_walled: u32,
    eta: f32,
    program: u32,
    flags: u32,
    film_weight: f32,
    film_thickness: f32,
    film_ior: f32,
    dispersion: f32,
    interior_a: vec3<f32>,
    interior_g: f32,
    interior_s: vec3<f32>,
    medium_ior: f32,
    sss_a: vec3<f32>,
    sss_g: f32,
    sss_s: vec3<f32>,
    sss_weight: f32,
    medium_flags: u32,
    medium_priority: u32,
    medium_pad0: u32,
    medium_pad1: u32,
}

struct Light {
    kind: u32,
    flags: u32,
    prob: f32,
    cdf: f32,
    emission: vec3<f32>,
    area: f32,
    p: vec3<f32>,
    radius: f32,
    u: vec3<f32>,
    cos_inner: f32,
    v: vec3<f32>,
    cos_outer: f32,
    n: vec3<f32>,
    importance: f32,
}

struct Band {
    y0: u32,
    rows: u32,
    width: u32,
    first_pixel: u32,
    row_step: u32,
    row_phase: u32,
    adapt_warmup: u32,
    adapt_on: u32,
    adapt_threshold: f32,
    adapt_revive: f32,
    adapt_floor: f32,
    pass_mask: u32,
    pass_stride: u32,
    ao_distance: f32,
    pad0: u32,
    pad1: u32,
}

struct AccumPixel {
    radiance: vec3<f32>,
    alpha: f32,
    albedo: vec3<f32>,
    lum_sq: f32,
    normal: vec3<f32>,
    depth: f32,
    hits: u32,
    count: u32,
    spare0: u32,
    spare1: u32,
}

struct TraceRay {
    origin: vec3<f32>,
    tmin: f32,
    dir: vec3<f32>,
    tmax: f32,
}

struct TraceHit {
    t: f32,
    instance: u32,
    slot: u32,
    u: f32,
    v: f32,
    ng: vec3<f32>,
}

@group(0) @binding(0) var<uniform> frame: Frame;
@group(0) @binding(1) var<uniform> sobol: Sobol;
@group(0) @binding(2) var<storage, read> nodes: array<BvhNode>;
@group(0) @binding(3) var<storage, read> tris: array<Triangle>;
@group(0) @binding(4) var<storage, read> verts: array<Vertex>;
@group(0) @binding(5) var<storage, read> instances: array<Instance>;
@group(0) @binding(6) var<storage, read> materials: array<Material>;
@group(0) @binding(7) var<storage, read> lights: array<Light>;
@group(0) @binding(8) var<storage, read> tables: array<f32>;
@group(1) @binding(0) var<uniform> band: Band;
@group(1) @binding(1) var<storage, read_write> accum: array<AccumPixel>;

fn f32_inf() -> f32 {
    return bitcast<f32>(F32_INF_BITS | (frame.flags & 0u));
}

fn is_inf_pos(x: f32) -> bool {
    return bitcast<u32>(x) == F32_INF_BITS;
}

fn node_count(n: BvhNode) -> u32 {
    return n.info & COUNT_MASK;
}

fn node_mask(n: BvhNode) -> u32 {
    return n.info >> MASK_SHIFT;
}

fn mask24(m: u32) -> u32 {
    return (m & 0x007fffffu) | select(0u, 0x00800000u, (m >> 23u) != 0u);
}

fn luminance(c: vec3<f32>) -> f32 {
    return ACESCG_LUMINANCE.x * c.x + ACESCG_LUMINANCE.y * c.y + ACESCG_LUMINANCE.z * c.z;
}

fn instance_point(r: array<vec4<f32>, 3>, p: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(
        r[0].x * p.x + r[0].y * p.y + r[0].z * p.z + r[0].w,
        r[1].x * p.x + r[1].y * p.y + r[1].z * p.z + r[1].w,
        r[2].x * p.x + r[2].y * p.y + r[2].z * p.z + r[2].w,
    );
}

fn instance_vector(r: array<vec4<f32>, 3>, v: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(
        r[0].x * v.x + r[0].y * v.y + r[0].z * v.z,
        r[1].x * v.x + r[1].y * v.y + r[1].z * v.z,
        r[2].x * v.x + r[2].y * v.y + r[2].z * v.z,
    );
}

fn instance_normal(inv: array<vec4<f32>, 3>, n: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(
        inv[0].x * n.x + inv[1].x * n.y + inv[2].x * n.z,
        inv[0].y * n.x + inv[1].y * n.y + inv[2].y * n.z,
        inv[0].z * n.x + inv[1].z * n.y + inv[2].z * n.z,
    );
}

fn vertex_uv_sets(flags: u32) -> u32 {
    return (flags >> INST_UV_SHIFT) & INST_UV_MASK;
}

fn vertex_stride(flags: u32) -> u32 {
    return select(0u, 1u, (flags & INST_NORMALS) != 0u) + (vertex_uv_sets(flags) + 1u) / 2u + select(0u, 1u, (flags & INST_TANGENTS) != 0u);
}

fn env_pixel(i: u32) -> vec3<f32> {
    let o = frame.env_pixels + 3u * i;
    return vec3<f32>(tables[o], tables[o + 1u], tables[o + 2u]);
}
