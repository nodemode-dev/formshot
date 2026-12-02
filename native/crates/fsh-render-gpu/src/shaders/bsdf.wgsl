#include "bindings.wgsl"
#include "math.wgsl"
#include "bsdf_tables.wgsl"

const LOBE_REFLECTION: u32 = 1u;
const LOBE_TRANSMISSION: u32 = 2u;
const LOBE_DIFFUSE: u32 = 4u;
const LOBE_GLOSSY: u32 = 8u;
const LOBE_DELTA: u32 = 16u;

const GGX_ALPHA_DELTA: f32 = 1e-3;
const GGX_ALPHA_MIN: f32 = 1e-4;
const F82_P5: f32 = 4.626643956e-1;
const F82_MU_BAR_P6: f32 = 5.665278807e-2;
const F82_INV_21: f32 = 4.761904851e-2;
const F82_INV_126: f32 = 7.936508395e-3;

struct BsdfInputs {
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
}

struct ShadingFrame {
    n: vec3<f32>,
    ng: vec3<f32>,
    t: vec3<f32>,
    b: vec3<f32>,
}

struct BsdfEval {
    value: vec3<f32>,
    pdf: f32,
}

struct BsdfSample {
    wi: vec3<f32>,
    weight: vec3<f32>,
    pdf: f32,
    flags: u32,
    eta: f32,
    valid: u32,
}

fn fresnel_dielectric(cos_i: f32, eta: f32) -> f32 {
    let ci = clamp(cos_i, 0.0, 1.0);
    let s2t = (1.0 - ci * ci) / (eta * eta);
    if (s2t >= 1.0) {
        return 1.0;
    }
    let ct = sqrt(maxf(1.0 - s2t, 0.0));
    let rs = (ci - eta * ct) / (ci + eta * ct);
    let rp = (eta * ci - ct) / (eta * ci + ct);
    let f = 0.5 * (rs * rs + rp * rp);
    if (finite_f32(f)) {
        return clamp(f, 0.0, 1.0);
    }
    return 1.0;
}

fn refract_dir(wo: vec3<f32>, n: vec3<f32>, eta: f32) -> Normalized {
    let ci = dot3(wo, n);
    let s2t = maxf(1.0 - ci * ci, 0.0) / (eta * eta);
    if (s2t >= 1.0) {
        return Normalized(vec3<f32>(0.0), false);
    }
    let ct = sqrt(1.0 - s2t);
    return try_normalize(-wo / eta + n * (ci / eta - ct));
}

fn eta_from_weight(eta: f32, weight: f32) -> f32 {
    if (abs(eta - 1.0) < 1e-6) {
        return 1.0;
    }
    let e = select(1.0 / eta, eta, eta >= 1.0);
    let r = (e - 1.0) / (e + 1.0);
    let s = sqrt(clamp(r * r * weight, 0.0, 0.36));
    let e2 = clamp((1.0 + s) / (1.0 - s), 1.0, 4.0);
    return select(1.0 / e2, e2, eta >= 1.0);
}

struct F82 {
    f0: vec3<f32>,
    b: vec3<f32>,
}

fn f82_new(f0: vec3<f32>, tint: vec3<f32>) -> F82 {
    let fs = f0 + (vec3<f32>(1.0) - f0) * F82_P5;
    let b = fs * (vec3<f32>(1.0) - tint) / F82_MU_BAR_P6;
    return F82(f0, b);
}

fn f82_eval(f: F82, mu_in: f32) -> vec3<f32> {
    let mu = clamp(mu_in, 0.0, 1.0);
    let m = 1.0 - mu;
    let m5 = m * m * m * m * m;
    return clamp01_3(f.f0 + (vec3<f32>(1.0) - f.f0) * m5 - f.b * (mu * m5 * m));
}

fn f82_average(f: F82) -> vec3<f32> {
    return clamp01_3(f.f0 + (vec3<f32>(1.0) - f.f0) * F82_INV_21 - f.b * F82_INV_126);
}

struct Ggx {
    ax: f32,
    ay: f32,
}

struct GgxBuilt {
    g: Ggx,
    delta: bool,
}

struct GgxEval {
    core: f32,
    pdf: f32,
    c: f32,
    ok: bool,
}

fn ggx_iso(alpha: f32) -> Ggx {
    let a = maxf(alpha, GGX_ALPHA_MIN);
    return Ggx(a, a);
}

fn ggx_from_roughness(roughness: f32, anisotropy: f32) -> GgxBuilt {
    let a2 = roughness * roughness;
    let k = 1.0 - anisotropy;
    let at = minf(a2 * sqrt(2.0 / (1.0 + k * k)), 1.0);
    let ab = k * at;
    let delta = maxf(at, ab) < GGX_ALPHA_DELTA;
    return GgxBuilt(Ggx(maxf(at, GGX_ALPHA_MIN), maxf(ab, GGX_ALPHA_MIN)), delta);
}

fn ggx_alpha_eff(g: Ggx) -> f32 {
    return sqrt(0.5 * (g.ax * g.ax + g.ay * g.ay));
}

fn ggx_d(g: Ggx, m: vec3<f32>) -> f32 {
    if (m.z <= 0.0) {
        return 0.0;
    }
    let x = m.x / g.ax;
    let y = m.y / g.ay;
    let k = x * x + y * y + m.z * m.z;
    return 1.0 / (PI * g.ax * g.ay * k * k);
}

fn ggx_lambda(g: Ggx, w: vec3<f32>) -> f32 {
    let z2 = w.z * w.z;
    if (z2 < 1e-14) {
        return 1e7;
    }
    let t = (g.ax * g.ax * w.x * w.x + g.ay * g.ay * w.y * w.y) / z2;
    return 0.5 * t / (sqrt(1.0 + t) + 1.0);
}

fn ggx_g1(g: Ggx, w: vec3<f32>) -> f32 {
    return 1.0 / (1.0 + ggx_lambda(g, w));
}

fn ggx_g2(g: Ggx, wo: vec3<f32>, wi: vec3<f32>) -> f32 {
    return 1.0 / (1.0 + ggx_lambda(g, wo) + ggx_lambda(g, wi));
}

fn ggx_sample_visible(g: Ggx, wo: vec3<f32>, u: vec2<f32>) -> vec3<f32> {
    let vh = normalize_or(vec3<f32>(g.ax * wo.x, g.ay * wo.y, maxf(wo.z, 0.0)), vec3<f32>(0.0, 0.0, 1.0));
    let l2 = vh.x * vh.x + vh.y * vh.y;
    var t1 = vec3<f32>(1.0, 0.0, 0.0);
    if (l2 > 1e-14) {
        t1 = vec3<f32>(-vh.y, vh.x, 0.0) / sqrt(l2);
    }
    let t2 = cross3(vh, t1);
    let r = sqrt(clamp(u.x, 0.0, 1.0));
    let phi = TWO_PI * u.y;
    let p1 = r * cos(phi);
    var p2 = r * sin(phi);
    let s = 0.5 * (1.0 + vh.z);
    p2 = (1.0 - s) * sqrt(maxf(1.0 - p1 * p1, 0.0)) + s * p2;
    let nh = t1 * p1 + t2 * p2 + vh * sqrt(maxf(1.0 - p1 * p1 - p2 * p2, 0.0));
    return normalize_or(vec3<f32>(g.ax * nh.x, g.ay * nh.y, maxf(nh.z, 1e-7)), vec3<f32>(0.0, 0.0, 1.0));
}

fn ggx_reflection(g: Ggx, wo: vec3<f32>, wi: vec3<f32>) -> GgxEval {
    let none = GgxEval(0.0, 0.0, 0.0, false);
    if (wo.z <= 0.0 || wi.z <= 0.0) {
        return none;
    }
    let hn = try_normalize(wo + wi);
    if (!hn.ok) {
        return none;
    }
    let h = hn.v;
    let c = dot3(wo, h);
    if (c <= 0.0) {
        return none;
    }
    let d = ggx_d(g, h);
    let core = d * ggx_g2(g, wo, wi) / (4.0 * wo.z);
    let pdf = ggx_g1(g, wo) * d / (4.0 * wo.z);
    if (finite_f32(core) && finite_f32(pdf)) {
        return GgxEval(core, pdf, c, true);
    }
    return none;
}

fn ggx_transmission(g: Ggx, wo: vec3<f32>, wi: vec3<f32>, eta: f32) -> GgxEval {
    let none = GgxEval(0.0, 0.0, 0.0, false);
    if (wo.z <= 0.0 || wi.z >= 0.0) {
        return none;
    }
    let mn = try_normalize(wo + wi * eta);
    if (!mn.ok) {
        return none;
    }
    let m = select(mn.v, -mn.v, mn.v.z < 0.0);
    let co = dot3(wo, m);
    let ci = dot3(wi, m);
    if (co <= 0.0 || ci >= 0.0) {
        return none;
    }
    let s = ci + co / eta;
    let denom = s * s;
    if (denom < 1e-12) {
        return none;
    }
    let d = ggx_d(g, m);
    let core = d * ggx_g2(g, wo, wi) * (-ci) * co / (wo.z * denom);
    let pdf = ggx_g1(g, wo) / wo.z * d * co * (-ci) / denom;
    if (finite_f32(core) && finite_f32(pdf)) {
        return GgxEval(core, pdf, co, true);
    }
    return none;
}
