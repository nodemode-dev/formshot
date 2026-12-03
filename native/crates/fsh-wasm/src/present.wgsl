FILM_STRUCTS

struct Look {
    gain: f32,
    tone: u32,
    transparent: u32,
    premultiply: u32,
    width: u32,
    height: u32,
    grade: u32,
    effects: u32,
    wb: mat3x3<f32>,
    tones: vec4<f32>,
    grading: vec4<f32>,
    lens: vec4<f32>,
    vig: vec4<f32>,
    shaper: vec4<f32>,
    bloom: vec4<f32>,
    sharp: vec4<f32>,
}

@group(0) @binding(0) var<uniform> look: Look;
@group(0) @binding(1) var picture: texture_storage_2d<rgba8unorm, write>;
@group(1) @binding(B_BAND) var<uniform> band: Band;
@group(1) @binding(B_ACCUM) var<storage, read_write> accum: array<AccumPixel>;

fn finite3(c: vec3<f32>) -> bool {
    return all(abs(c) < vec3<f32>(3.0e38));
}

@compute @workgroup_size(8, 8, 1)
fn resolve(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= band.width || gid.y >= band.rows {
        return;
    }
    let y = band.y0 + gid.y;
    let acc = accum[(gid.y * band.width + gid.x) * max(band.pass_stride, 1u)];
    var r = vec3<f32>(0.0);
    var a = 0.0;
    if acc.count > 0u {
        let n = f32(acc.count);
        r = acc.radiance / n;
        a = clamp(acc.alpha / n, 0.0, 1.0);
    }
    var c = r;
    if look.transparent != 0u {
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
    img[y * look.width + gid.x] = vec4<f32>(grade(c * look.gain), a);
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
