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
    pad: u32,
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

struct Display {
    gain: f32,
    tone: u32,
    transparent: u32,
    premultiply: u32,
}

@group(0) @binding(0) var<uniform> display: Display;
@group(0) @binding(1) var picture: texture_storage_2d<rgba8unorm, write>;
@group(1) @binding(B_BAND) var<uniform> band: Band;
@group(1) @binding(B_ACCUM) var<storage, read_write> accum: array<AccumPixel>;

const TONE_NEUTRAL: u32 = 0u;
const TONE_AGX: u32 = 1u;
const TONE_ACES: u32 = 2u;
const TONE_SRGB: u32 = 3u;

fn srgb_encode(v: f32) -> f32 {
    if v <= 0.0031308 {
        return max(v, 0.0) * 12.92;
    }
    return 1.055 * pow(v, 1.0 / 2.4) - 0.055;
}

fn encode3(c: vec3<f32>) -> vec3<f32> {
    let v = clamp(c, vec3<f32>(0.0), vec3<f32>(1.0));
    return vec3<f32>(srgb_encode(v.x), srgb_encode(v.y), srgb_encode(v.z));
}

fn pbr_neutral(c: vec3<f32>) -> vec3<f32> {
    let start = 0.8 - 0.04;
    let desat = 0.15;
    let x = min(min(c.x, c.y), c.z);
    var offset = 0.04;
    if x < 0.08 {
        offset = x - 6.25 * x * x;
    }
    var v = c - vec3<f32>(offset);
    let peak = max(max(v.x, v.y), v.z);
    if peak < start {
        return v;
    }
    let d = 1.0 - start;
    let new_peak = 1.0 - d * d / (peak + d - start);
    let k = new_peak / peak;
    let g = 1.0 - 1.0 / (desat * (peak - new_peak) + 1.0);
    return v * k * (1.0 - g) + vec3<f32>(new_peak * g);
}

fn agx_curve(x: f32) -> f32 {
    let x2 = x * x;
    let x4 = x2 * x2;
    return 15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.00232;
}

fn agx_enc(x: f32) -> f32 {
    let min_ev = -12.473931;
    let max_ev = 4.026069;
    return (clamp(log2(max(x, 1.0e-10)), min_ev, max_ev) - min_ev) / (max_ev - min_ev);
}

fn agx_lin(x: f32) -> f32 {
    return srgb_encode(clamp(pow(max(x, 0.0), 2.2), 0.0, 1.0));
}

fn agx(c: vec3<f32>) -> vec3<f32> {
    let inset = mat3x3<f32>(
        vec3<f32>(0.84247906, 0.04232824, 0.042375655),
        vec3<f32>(0.0784336, 0.87846864, 0.0784336),
        vec3<f32>(0.079223745, 0.07916613, 0.879143),
    );
    let outset = mat3x3<f32>(
        vec3<f32>(1.196879, -0.05289685, -0.052971635),
        vec3<f32>(-0.09802088, 1.1519031, -0.09804345),
        vec3<f32>(-0.09902974, -0.09896118, 1.1510737),
    );
    let v = inset * c;
    let s = vec3<f32>(agx_curve(agx_enc(v.x)), agx_curve(agx_enc(v.y)), agx_curve(agx_enc(v.z)));
    let o = outset * s;
    return clamp(vec3<f32>(agx_lin(o.x), agx_lin(o.y), agx_lin(o.z)), vec3<f32>(0.0), vec3<f32>(1.0));
}

fn aces_fit(x: f32) -> f32 {
    return (x * (x + 0.0245786) - 0.000090537) / (x * (0.983729 * x + 0.432951) + 0.238081);
}

fn aces(c: vec3<f32>) -> vec3<f32> {
    let input = mat3x3<f32>(
        vec3<f32>(0.59719, 0.07600, 0.02840),
        vec3<f32>(0.35458, 0.90834, 0.13383),
        vec3<f32>(0.04823, 0.01566, 0.83777),
    );
    let output = mat3x3<f32>(
        vec3<f32>(1.60475, -0.10208, -0.00327),
        vec3<f32>(-0.53108, 1.10813, -0.07276),
        vec3<f32>(-0.07367, -0.00605, 1.07602),
    );
    let v = input * c;
    return output * vec3<f32>(aces_fit(v.x), aces_fit(v.y), aces_fit(v.z));
}

fn to_display(c: vec3<f32>, tone: u32) -> vec3<f32> {
    let p = max(c, vec3<f32>(0.0));
    switch tone {
        case TONE_NEUTRAL: { return encode3(pbr_neutral(p)); }
        case TONE_AGX: { return agx(p); }
        case TONE_ACES: { return encode3(aces(p)); }
        case TONE_SRGB: { return encode3(p); }
        default: { return clamp(p, vec3<f32>(0.0), vec3<f32>(1.0)); }
    }
}

fn finite3(c: vec3<f32>) -> bool {
    return all(abs(c) < vec3<f32>(3.0e38));
}

@compute @workgroup_size(8, 8, 1)
fn resolve(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= band.width || gid.y >= band.rows {
        return;
    }
    let y = band.y0 + gid.y;
    let acc = accum[gid.y * band.width + gid.x];
    var out = vec4<f32>(0.0, 0.0, 0.0, 0.0);
    if acc.count > 0u {
        let n = f32(acc.count);
        let r = acc.radiance / n;
        var a = clamp(acc.alpha / n, 0.0, 1.0);
        var c = r;
        if display.transparent != 0u {
            if a > 1.0e-4 {
                c = r / a;
            } else {
                c = vec3<f32>(0.0);
                a = 0.0;
            }
        } else {
            a = 1.0;
        }
        if !finite3(c) {
            c = vec3<f32>(0.0);
        }
        c = c * display.gain;
        let acescg_to_srgb = mat3x3<f32>(
            vec3<f32>(1.705051, -0.13025642, -0.024003357),
            vec3<f32>(-0.6217921, 1.1408047, -0.12896898),
            vec3<f32>(-0.08325887, -0.010548319, 1.1529723),
        );
        let d = to_display(acescg_to_srgb * c, display.tone);
        out = vec4<f32>(d, a);
        if display.premultiply != 0u {
            out = vec4<f32>(d * a, a);
        }
    }
    textureStore(picture, vec2<i32>(i32(gid.x), i32(y)), out);
}

struct Blit {
    @builtin(position) position: vec4<f32>,
    @location(0) uv: vec2<f32>,
}

@group(0) @binding(2) var shown: texture_2d<f32>;
@group(0) @binding(3) var shown_sampler: sampler;

@vertex
fn blit_vertex(@builtin(vertex_index) i: u32) -> Blit {
    let x = f32((i << 1u) & 2u);
    let y = f32(i & 2u);
    var o: Blit;
    o.position = vec4<f32>(x * 2.0 - 1.0, 1.0 - y * 2.0, 0.0, 1.0);
    o.uv = vec2<f32>(x, y);
    return o;
}

@fragment
fn blit_fragment(v: Blit) -> @location(0) vec4<f32> {
    return textureSample(shown, shown_sampler, v.uv);
}
