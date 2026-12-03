#include "bindings.wgsl"
#include "math.wgsl"

const CDF_FRACTION_MAX: f32 = 0.999999;

struct CdfPick {
    k: u32,
    f: f32,
}

struct EnvSample {
    wi: vec3<f32>,
    pdf: f32,
    radiance: vec3<f32>,
    valid: bool,
}

fn env_is_black() -> bool {
    return frame.env_black != 0u;
}

fn env_to_local(d: vec3<f32>) -> vec3<f32> {
    let c = frame.env_cos_r;
    let s = frame.env_sin_r;
    return vec3<f32>(c * d.x - s * d.z, d.y, s * d.x + c * d.z);
}

fn env_to_world(d: vec3<f32>) -> vec3<f32> {
    let c = frame.env_cos_r;
    let s = frame.env_sin_r;
    return vec3<f32>(c * d.x + s * d.z, d.y, -s * d.x + c * d.z);
}

fn cdf_partition(base: u32, len: u32, goal: f32) -> u32 {
    var lo = 0u;
    var hi = len;
    loop {
        if lo >= hi {
            break;
        }
        let mid = lo + (hi - lo) / 2u;
        if tables[base + mid] <= goal {
            lo = mid + 1u;
        } else {
            hi = mid;
        }
    }
    return lo;
}

fn invert_cdf(base: u32, len: u32, goal: f32) -> CdfPick {
    let n = select(len - 1u, 0u, len == 0u);
    if n == 0u {
        return CdfPick(0u, 0.5);
    }
    var k = clamp(cdf_partition(base, len, goal), 1u, n) - 1u;
    loop {
        if k + 1u >= n {
            break;
        }
        let a = tables[base + k];
        let b = tables[base + k + 1u];
        if !(nan_f32(b) || nan_f32(a) || b <= a) {
            break;
        }
        k += 1u;
    }
    let span = tables[base + k + 1u] - tables[base + k];
    var f = 0.5;
    if span > 0.0 {
        f = clamp((goal - tables[base + k]) / span, 0.0, CDF_FRACTION_MAX);
    }
    return CdfPick(k, f);
}

fn env_eval(d: vec3<f32>) -> vec3<f32> {
    if frame.env_scale <= 0.0 {
        return vec3<f32>(0.0);
    }
    let w = frame.env_w;
    let h = frame.env_h;
    let uv = equirect_uv_from_dir(env_to_local(d));
    let x = uv.x * f32(w) - 0.5;
    let y = clamp(uv.y * f32(h) - 0.5, 0.0, f32(h - 1u));
    let xf = floor(x);
    let yf = floor(y);
    let fx = x - xf;
    let fy = y - yf;
    var i0 = i32(xf) % i32(w);
    if i0 < 0 {
        i0 += i32(w);
    }
    let i0u = u32(i0);
    let i1 = (i0u + 1u) % w;
    let j0 = min(u32(yf), h - 1u);
    let j1 = min(j0 + 1u, h - 1u);
    let a = env_pixel(j0 * w + i0u) * (1.0 - fx) + env_pixel(j0 * w + i1) * fx;
    let b = env_pixel(j1 * w + i0u) * (1.0 - fx) + env_pixel(j1 * w + i1) * fx;
    return (a * (1.0 - fy) + b * fy) * frame.env_scale;
}

fn env_pdf(d: vec3<f32>) -> f32 {
    if env_is_black() {
        return 0.0;
    }
    let l = env_to_local(d);
    let uv = equirect_uv_from_dir(l);
    let st = sqrt(maxf(1.0 - l.y * l.y, 0.0));
    if st <= 1.0e-6 {
        return 0.0;
    }
    let w = frame.env_w;
    let h = frame.env_h;
    let i = min(u32(uv.x * f32(w)), w - 1u);
    let j = min(u32(uv.y * f32(h)), h - 1u);
    return tables[frame.env_func + j * w + i] / frame.env_total / (2.0 * PI * PI * st);
}

fn env_sample(u: vec2<f32>) -> EnvSample {
    var out = env_sample_direction(u);
    if out.valid {
        out.radiance = env_eval(out.wi);
    }
    return out;
}

fn env_sample_direction(u: vec2<f32>) -> EnvSample {
    var out = EnvSample(vec3<f32>(0.0), 0.0, vec3<f32>(0.0), false);
    if env_is_black() {
        return out;
    }
    let w = frame.env_w;
    let h = frame.env_h;
    let row_pick = invert_cdf(frame.env_marg, h + 1u, u.y * frame.env_total);
    let j = row_pick.k;
    let row = frame.env_cond + j * (w + 1u);
    let col_pick = invert_cdf(row, w + 1u, u.x * tables[row + w]);
    let i = col_pick.k;
    let uv = vec2<f32>((f32(i) + col_pick.f) / f32(w), (f32(j) + row_pick.f) / f32(h));
    let local = dir_from_equirect_uv(uv);
    let st = sqrt(maxf(1.0 - local.y * local.y, 0.0));
    let f = tables[frame.env_func + j * w + i];
    if st <= 1.0e-6 || nan_f32(f) || f <= 0.0 {
        return out;
    }
    out.pdf = f / frame.env_total / (2.0 * PI * PI * st);
    out.wi = normalize_or(env_to_world(local), vec3<f32>(0.0));
    out.valid = true;
    return out;
}

const SUN_LIMB_R: array<f32, 6> = array<f32, 6>(0.36727697, 1.6394106, -2.1133325, 2.7004502, -1.9371694, 0.5669718);
const SUN_LIMB_G: array<f32, 6> = array<f32, 6>(0.32386595, 1.6598053, -1.8729266, 2.2059467, -1.4804338, 0.4100593);
const SUN_LIMB_B: array<f32, 6> = array<f32, 6>(0.22978875, 1.6410288, -1.3228279, 1.4324876, -0.91369087, 0.24211106);

fn sun_limb_poly(c: array<f32, 6>, mu: f32) -> f32 {
    return ((((c[5] * mu + c[4]) * mu + c[3]) * mu + c[2]) * mu + c[1]) * mu + c[0];
}

fn sun_limb(wi: vec3<f32>, centre: vec3<f32>, sin2_half: f32) -> vec3<f32> {
    let s = cross3(wi, centre);
    let x = minf(dot3(s, s) / maxf(sin2_half, 1.0e-20), 1.0);
    let mu = sqrt(maxf(1.0 - x, 0.0));
    return vec3<f32>(sun_limb_poly(SUN_LIMB_R, mu), sun_limb_poly(SUN_LIMB_G, mu), sun_limb_poly(SUN_LIMB_B, mu));
}
