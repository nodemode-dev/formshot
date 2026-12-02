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
const FON_C1: f32 = 2.877933979e-1;
const FON_C2: f32 = 7.248824835e-2;
const FON_TWO_THIRDS: f32 = 6.666666865e-1;
const EON_EPS: f32 = 1e-7;
const SHEEN_R_MIN: f32 = 0.07;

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
    let sc = sin_cos(phi);
    let p1 = r * sc.y;
    var p2 = r * sc.x;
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

fn fon_albedo(mu_in: f32, sigma: f32) -> f32 {
    let mu = clamp(mu_in, 1e-4, 1.0);
    let a = 1.0 / (1.0 + FON_C1 * sigma);
    let b = sigma * a;
    let si = sqrt(maxf(1.0 - mu * mu, 0.0));
    let g = si * (acos(mu) - si * mu) + FON_TWO_THIRDS * ((si / mu) * (1.0 - si * si * si) - si);
    return a + b * INV_PI * g;
}

fn fon_average(sigma: f32) -> f32 {
    return (1.0 + FON_C2 * sigma) / (1.0 + FON_C1 * sigma);
}

fn eon_rho_ms(rho: vec3<f32>, avg: f32) -> vec3<f32> {
    return (rho * rho * avg) / max3s(vec3<f32>(1.0) - rho * (1.0 - avg), 1e-6);
}

fn eon_eval(rho: vec3<f32>, sigma: f32, wo: vec3<f32>, wi: vec3<f32>) -> vec3<f32> {
    let mo = wo.z;
    let mi = wi.z;
    if (mo <= 0.0 || mi <= 0.0) {
        return vec3<f32>(0.0);
    }
    let s = dot3(wi, wo) - mi * mo;
    var s_over_t = s;
    if (s > 0.0) {
        s_over_t = s / maxf(mi, mo);
    }
    let a = 1.0 / (1.0 + FON_C1 * sigma);
    let ss = rho * maxf(INV_PI * a * (1.0 + sigma * s_over_t), 0.0);
    let avg = fon_average(sigma);
    let k = maxf(1.0 - fon_albedo(mo, sigma), EON_EPS) * maxf(1.0 - fon_albedo(mi, sigma), EON_EPS)
        / maxf(1.0 - avg, EON_EPS);
    return (ss + eon_rho_ms(rho, avg) * (INV_PI * k)) * mi;
}

fn eon_albedo(rho: vec3<f32>, sigma: f32, mu: f32) -> vec3<f32> {
    let e = fon_albedo(mu, sigma);
    return rho * e + eon_rho_ms(rho, fon_average(sigma)) * maxf(1.0 - e, 0.0);
}

fn sheen_eval(r: f32, wo: vec3<f32>, wi: vec3<f32>) -> f32 {
    if (wo.z <= 0.0 || wi.z <= 0.0) {
        return 0.0;
    }
    let hn = try_normalize(wo + wi);
    if (!hn.ok) {
        return 0.0;
    }
    let h = hn.v;
    let inv = 1.0 / maxf(r, SHEEN_R_MIN);
    let sin2 = maxf(1.0 - h.z * h.z, 0.0);
    var p = 0.0;
    if (sin2 > 0.0) {
        p = pow(sin2, 0.5 * inv);
    }
    let d = (2.0 + inv) * p * (0.5 * INV_PI);
    let v = 1.0 / maxf(4.0 * (wi.z + wo.z - wi.z * wo.z), 1e-6);
    return d * v * wi.z;
}

struct Bsdf {
    ns: vec3<f32>,
    ng: vec3<f32>,
    tangent: vec3<f32>,
    rho: vec3<f32>,
    sigma: f32,
    metalness: f32,
    spec_weight: f32,
    spec_color: vec3<f32>,
    spec: Ggx,
    spec_delta: bool,
    eta_front: f32,
    eta_trans: f32,
    eta_back: f32,
    trans_weight: f32,
    trans_color: vec3<f32>,
    thin: bool,
    coat_weight: f32,
    coat_color: vec3<f32>,
    coat: Ggx,
    coat_delta: bool,
    coat_eta: f32,
    fuzz_weight: f32,
    fuzz_color: vec3<f32>,
    fuzz_r: f32,
    f82: F82,
    f_ms: vec3<f32>,
    e_avg: f32,
    emission: vec3<f32>,
    opacity: f32,
}

fn bsdf_new(s: BsdfInputs, frame: ShadingFrame, eta_in: f32) -> Bsdf {
    let ng = normalize_or(frame.ng, vec3<f32>(0.0, 0.0, 1.0));
    var ns = normalize_or(frame.n, ng);
    if (dot3(ns, ng) < 0.0) {
        ns = -ns;
    }
    var tangent = vec3<f32>(0.0);
    if (finite_v3(frame.t)) {
        tangent = frame.t;
    }
    var eta = s.specular_ior;
    if (finite_f32(eta_in) && eta_in > 0.0) {
        eta = clamp(eta_in, 0.25, 4.0);
    }
    let exterior = s.specular_ior / eta;
    let cw = s.coat_weight;
    var rb = s.specular_roughness;
    if (cw > 0.0) {
        let rc = s.coat_roughness;
        let rb2 = rb * rb;
        let rc2 = rc * rc;
        let q = rb2 * rb2 + 2.0 * (rc2 * rc2);
        var root = 0.0;
        if (q > 0.0) {
            root = pow(q, 0.25);
        }
        rb = lerpf(rb, minf(root, 1.0), cw);
    }
    let spec = ggx_from_roughness(rb, s.specular_anisotropy);
    let coat = ggx_from_roughness(s.coat_roughness, 0.0);
    var under = clamp(s.specular_ior / lerpf(exterior, s.coat_ior, cw), 0.25, 4.0);
    if (cw > 0.0 && under < 1.0 && eta >= 1.0) {
        under = 1.0 / under;
    }
    let eta_front = eta_from_weight(under, s.specular_weight);
    let eta_trans = eta_from_weight(eta, s.specular_weight);
    let eta_back = 1.0 / eta_trans;
    let coat_eta = clamp(s.coat_ior / exterior, 0.25, 4.0);
    let rho = s.base_color * s.base_weight;
    let f82 = f82_new(rho, s.specular_color);
    var e_avg = 1.0;
    if (!spec.delta) {
        e_avg = bsdf_table_cond_avg(ggx_alpha_eff(spec.g));
    }
    let fa = f82_average(f82);
    let f_ms = (fa * fa * e_avg) / max3s(vec3<f32>(1.0) - fa * (1.0 - e_avg), 1e-6);
    return Bsdf(
        ns,
        ng,
        tangent,
        rho,
        s.base_diffuse_roughness,
        s.base_metalness,
        s.specular_weight,
        s.specular_color,
        spec.g,
        spec.delta,
        eta_front,
        eta_trans,
        eta_back,
        s.transmission_weight,
        s.transmission_color,
        s.thin_walled != 0u,
        cw,
        s.coat_color,
        coat.g,
        coat.delta,
        coat_eta,
        s.fuzz_weight,
        s.fuzz_color,
        s.fuzz_roughness,
        f82,
        f_ms,
        e_avg,
        s.emission,
        s.opacity,
    );
}

fn bsdf_built_delta_only(b: Bsdf) -> bool {
    let diffuse = (1.0 - b.metalness) * (1.0 - b.trans_weight) * max_element3(b.rho) > 0.0;
    let rough_spec = !b.spec_delta;
    let rough_coat = b.coat_weight > 0.0 && !b.coat_delta;
    return !(b.fuzz_weight > 0.0 || diffuse || rough_spec || rough_coat);
}

const L_FUZZ: u32 = 0u;
const L_COAT: u32 = 1u;
const L_METAL: u32 = 2u;
const L_SPEC_R: u32 = 3u;
const L_SPEC_T: u32 = 4u;
const L_DIFFUSE: u32 = 5u;
const L_COUNT: u32 = 6u;
const BSDF_BEND: f32 = 0.01;
const BSDF_ETA_PASS: f32 = 1e-3;

struct BsdfCtx {
    frame: LocalFrame,
    ng: vec3<f32>,
    wo: vec3<f32>,
    eta: f32,
    eta_r: f32,
    r_opaque: f32,
    r_trans: f32,
    front: bool,
    ok: bool,
    w: array<vec3<f32>, 6>,
    a: array<vec3<f32>, 6>,
    sel: array<f32, 6>,
    delta: u32,
    e_o: f32,
    ms_p: f32,
    above: vec3<f32>,
}

fn ctx_delta(c: ptr<function, BsdfCtx>, i: u32) -> bool {
    return ((*c).delta & (1u << i)) != 0u;
}

fn bsdf_diel(mu: f32, g: Ggx, eta: f32) -> vec2<f32> {
    return bsdf_table_diel(mu, ggx_alpha_eff(g), eta);
}

fn interface_albedo(b: Bsdf, c: ptr<function, BsdfCtx>, mu: f32) -> vec2<f32> {
    let eta = (*c).eta;
    if (b.spec_delta) {
        let f = fresnel_dielectric(mu, eta);
        return vec2<f32>(f, 1.0 - f);
    }
    let er = bsdf_diel(mu, b.spec, eta).x;
    if (ctx_delta(c, L_SPEC_T)) {
        return vec2<f32>(er, maxf(1.0 - er, 0.0));
    }
    if (b.thin) {
        let e1 = bsdf_table_cond(mu, ggx_alpha_eff(b.spec));
        return vec2<f32>(er, maxf(e1 - er, 0.0));
    }
    return bsdf_diel(mu, b.spec, eta);
}

fn bsdf_prepare(b: Bsdf, wo_in: vec3<f32>) -> BsdfCtx {
    var c: BsdfCtx;
    c.ok = false;
    let won = try_normalize(wo_in);
    if (!won.ok) {
        return c;
    }
    let wo_w = won.v;
    let side = dot3(b.ng, wo_w);
    if (!(abs(side) > 1e-9)) {
        return c;
    }
    let front = side > 0.0;
    let interior = !front && b.trans_weight > 0.0 && !b.thin;
    var ng = b.ng;
    var ns = b.ns;
    if (!front) {
        ng = -b.ng;
        ns = -b.ns;
    }
    let cn = dot3(ns, wo_w);
    if (cn < BSDF_BEND) {
        ns = normalize_or(ns + wo_w * (BSDF_BEND - cn), ng);
    }
    let frame = frame_from_normal_tangent(ns, b.tangent);
    let wl = to_local(frame, wo_w);
    let wo = normalize_or(vec3<f32>(wl.x, wl.y, maxf(wl.z, 1e-4)), vec3<f32>(0.0, 0.0, 1.0));
    let mu = wo.z;
    c.frame = frame;
    c.ng = ng;
    c.wo = wo;
    c.eta = 1.0;
    c.eta_r = 1.0;
    c.r_opaque = 0.0;
    c.r_trans = 0.0;
    c.front = front;
    c.ok = true;
    c.e_o = 1.0;
    c.ms_p = 0.0;
    c.above = vec3<f32>(1.0);
    c.delta = 0u;
    if (b.coat_delta) {
        c.delta |= 1u << L_COAT;
    }
    if (b.spec_delta) {
        c.delta |= (1u << L_METAL) | (1u << L_SPEC_R);
    }
    if (interior) {
        c.eta = b.eta_back;
        c.eta_r = b.eta_back;
        if (b.spec_delta || abs(c.eta - 1.0) < BSDF_ETA_PASS) {
            c.delta |= 1u << L_SPEC_T;
        }
        let e = interface_albedo(b, &c, mu);
        let norm = 1.0 / maxf(e.x + e.y, 1e-4);
        c.r_trans = norm;
        c.w[L_SPEC_R] = vec3<f32>(1.0);
        c.a[L_SPEC_R] = vec3<f32>(e.x * norm);
        c.w[L_SPEC_T] = vec3<f32>(norm);
        c.a[L_SPEC_T] = vec3<f32>(e.y);
        c.above = vec3<f32>(0.0);
    } else {
        c.eta = b.eta_trans;
        c.eta_r = b.eta_front;
        if (b.spec_delta || (!b.thin && abs(c.eta - 1.0) < BSDF_ETA_PASS)) {
            c.delta |= 1u << L_SPEC_T;
        }
        var fuzz_a = 1.0;
        if (b.fuzz_weight > 0.0) {
            let e = clamp(bsdf_table_sheen(mu, b.fuzz_r), 0.0, 1.0);
            c.w[L_FUZZ] = b.fuzz_color * b.fuzz_weight;
            c.a[L_FUZZ] = vec3<f32>(e);
            fuzz_a = 1.0 - b.fuzz_weight * e;
        }
        var coat_a = vec3<f32>(1.0);
        let cw = b.coat_weight;
        if (cw > 0.0) {
            var e: f32;
            if (b.coat_delta) {
                e = fresnel_dielectric(mu, b.coat_eta);
            } else {
                e = bsdf_diel(mu, b.coat, b.coat_eta).x;
            }
            c.w[L_COAT] = vec3<f32>(fuzz_a * cw);
            c.a[L_COAT] = vec3<f32>(e);
            coat_a = vec3<f32>(1.0 - cw) + b.coat_color * (cw * maxf(1.0 - e, 0.0));
        }
        let above = coat_a * fuzz_a;
        c.above = above;
        if (b.metalness > 0.0) {
            var e = 1.0;
            if (!b.spec_delta) {
                e = clamp(bsdf_table_cond(mu, ggx_alpha_eff(b.spec)), 0.0, 1.0);
            }
            c.e_o = e;
            if (b.spec_delta || 1.0 - b.e_avg < 1e-4) {
                c.ms_p = 0.0;
            } else {
                c.ms_p = 1.0 - e;
            }
            c.w[L_METAL] = above * (b.metalness * b.spec_weight);
            c.a[L_METAL] = f82_eval(b.f82, mu) * e + b.f_ms * (1.0 - e);
        }
        let dw = above * (1.0 - b.metalness);
        if (max_element3(dw) > 0.0) {
            let tw = b.trans_weight;
            let e = interface_albedo(b, &c, mu);
            let er = e.x;
            let et = e.y;
            var norm: f32;
            if (b.thin && !b.spec_delta) {
                norm = 1.0 / maxf(bsdf_table_cond(mu, ggx_alpha_eff(b.spec)), 1e-4);
            } else {
                norm = 1.0 / maxf(er + et, 1e-4);
            }
            var erf: f32;
            if (c.eta_r == c.eta) {
                erf = er;
            } else if (b.spec_delta) {
                erf = fresnel_dielectric(mu, c.eta_r);
            } else {
                erf = bsdf_diel(mu, b.spec, c.eta_r).x;
            }
            c.r_opaque = 1.0 - tw;
            c.r_trans = tw * norm;
            c.w[L_SPEC_R] = dw * b.spec_color;
            c.a[L_SPEC_R] = vec3<f32>(c.r_opaque * erf + c.r_trans * er);
            c.w[L_SPEC_T] = dw * b.trans_color * (tw * norm);
            c.a[L_SPEC_T] = vec3<f32>(et);
            c.w[L_DIFFUSE] = dw * ((1.0 - tw) * maxf(1.0 - erf, 0.0));
            c.a[L_DIFFUSE] = eon_albedo(b.rho, b.sigma, mu);
        }
    }
    var total = 0.0;
    for (var i = 0u; i < L_COUNT; i++) {
        let l = luminance(c.w[i] * c.a[i]);
        var p = 0.0;
        if (finite_f32(l) && l > 0.0) {
            p = l;
        }
        c.sel[i] = p;
        total += p;
    }
    if (total > 0.0 && finite_f32(total)) {
        for (var i = 0u; i < L_COUNT; i++) {
            c.sel[i] /= total;
        }
    } else {
        for (var i = 0u; i < L_COUNT; i++) {
            c.sel[i] = 0.0;
        }
    }
    return c;
}

fn spec_fresnel(c: ptr<function, BsdfCtx>, cos: f32) -> f32 {
    var f = (*c).r_trans * fresnel_dielectric(cos, (*c).eta);
    if ((*c).r_opaque > 0.0) {
        f += (*c).r_opaque * fresnel_dielectric(cos, (*c).eta_r);
    }
    return f;
}

fn eval_lobe(b: Bsdf, c: ptr<function, BsdfCtx>, i: u32, wi: vec3<f32>) -> BsdfEval {
    let wo = (*c).wo;
    let none = BsdfEval(vec3<f32>(0.0), 0.0);
    switch i {
        case 0u: {
            return BsdfEval(vec3<f32>(sheen_eval(b.fuzz_r, wo, wi)), uniform_hemisphere_pdf());
        }
        case 1u: {
            let r = ggx_reflection(b.coat, wo, wi);
            if (!r.ok) {
                return none;
            }
            return BsdfEval(vec3<f32>(r.core * fresnel_dielectric(r.c, b.coat_eta)), r.pdf);
        }
        case 2u: {
            var v = vec3<f32>(0.0);
            var p = 0.0;
            let r = ggx_reflection(b.spec, wo, wi);
            if (r.ok) {
                v = f82_eval(b.f82, r.c) * r.core;
                p = (1.0 - (*c).ms_p) * r.pdf;
            }
            if ((*c).ms_p > 0.0) {
                let ei = clamp(bsdf_table_cond(wi.z, ggx_alpha_eff(b.spec)), 0.0, 1.0);
                let k = (1.0 - (*c).e_o) * (1.0 - ei) * INV_PI / (1.0 - b.e_avg);
                v += b.f_ms * (k * wi.z);
                p += (*c).ms_p * wi.z * INV_PI;
            }
            return BsdfEval(v, p);
        }
        case 3u: {
            let r = ggx_reflection(b.spec, wo, wi);
            if (!r.ok) {
                return none;
            }
            return BsdfEval(vec3<f32>(r.core * spec_fresnel(c, r.c)), r.pdf);
        }
        case 4u: {
            let eta = (*c).eta;
            if (b.thin) {
                let r = ggx_reflection(b.spec, wo, vec3<f32>(wi.x, wi.y, -wi.z));
                if (!r.ok) {
                    return none;
                }
                return BsdfEval(vec3<f32>(r.core * (1.0 - fresnel_dielectric(r.c, eta))), r.pdf);
            }
            let r = ggx_transmission(b.spec, wo, wi, eta);
            if (!r.ok) {
                return none;
            }
            let f = 1.0 - fresnel_dielectric(r.c, eta);
            return BsdfEval(vec3<f32>(r.core * f / (eta * eta)), r.pdf);
        }
        default: {
            return BsdfEval(eon_eval(b.rho, b.sigma, wo, wi), maxf(wi.z, 0.0) * INV_PI);
        }
    }
}

fn bsdf_eval_ctx(b: Bsdf, c: ptr<function, BsdfCtx>, wi_in: vec3<f32>) -> BsdfEval {
    let win = try_normalize(wi_in);
    if (!(*c).ok || !win.ok) {
        return BsdfEval(vec3<f32>(0.0), 0.0);
    }
    let wi_w = win.v;
    let wi = to_local((*c).frame, wi_w);
    let geo_refl = dot3((*c).ng, wi_w) > 0.0;
    var value = vec3<f32>(0.0);
    var pdf = 0.0;
    for (var i = 0u; i < L_COUNT; i++) {
        if (ctx_delta(c, i) || (*c).sel[i] <= 0.0) {
            continue;
        }
        var ok: bool;
        if (i == L_SPEC_T) {
            ok = !geo_refl && wi.z < 0.0;
        } else {
            ok = geo_refl && wi.z > 0.0;
        }
        if (!ok) {
            continue;
        }
        let e = eval_lobe(b, c, i, wi);
        value += (*c).w[i] * e.value;
        pdf += (*c).sel[i] * e.pdf;
    }
    if (geo_refl && wi.z > 0.0 && !b.thin && !ctx_delta(c, L_SPEC_T) && (*c).sel[L_SPEC_T] > 0.0) {
        let r = ggx_reflection(b.spec, (*c).wo, wi);
        if (r.ok && (1.0 - r.c * r.c) >= (*c).eta * (*c).eta) {
            pdf += (*c).sel[L_SPEC_T] * r.pdf;
        }
    }
    if (finite_v3(value) && finite_f32(pdf)) {
        return BsdfEval(non_negative3(value), maxf(pdf, 0.0));
    }
    return BsdfEval(vec3<f32>(0.0), 0.0);
}

struct LobePick {
    i: u32,
    u: f32,
}

fn pick_lobe(c: ptr<function, BsdfCtx>, u_in: f32) -> LobePick {
    var u = 0.0;
    if (finite_f32(u_in)) {
        u = clamp(u_in, 0.0, ONE_MINUS_EPSILON);
    }
    var acc = 0.0;
    var last = NONE;
    for (var i = 0u; i < L_COUNT; i++) {
        let p = (*c).sel[i];
        if (p <= 0.0) {
            continue;
        }
        last = i;
        if (u < acc + p) {
            return LobePick(i, clamp((u - acc) / p, 0.0, ONE_MINUS_EPSILON));
        }
        acc += p;
    }
    return LobePick(last, ONE_MINUS_EPSILON);
}

fn unit_sample(v: f32) -> f32 {
    if (finite_f32(v)) {
        return clamp(v, 0.0, ONE_MINUS_EPSILON);
    }
    return 0.5;
}

fn sample_lobe(b: Bsdf, c: ptr<function, BsdfCtx>, i: u32, ur: f32, u: vec2<f32>) -> Normalized {
    let wo = (*c).wo;
    switch i {
        case 0u: {
            return Normalized(uniform_hemisphere(u), true);
        }
        case 1u: {
            return Normalized(reflect_about(wo, ggx_sample_visible(b.coat, wo, u)), true);
        }
        case 2u: {
            if (ur < (*c).ms_p) {
                return Normalized(cosine_hemisphere(u), true);
            }
            return Normalized(reflect_about(wo, ggx_sample_visible(b.spec, wo, u)), true);
        }
        case 3u: {
            return Normalized(reflect_about(wo, ggx_sample_visible(b.spec, wo, u)), true);
        }
        case 4u: {
            let m = ggx_sample_visible(b.spec, wo, u);
            if (b.thin) {
                let r = reflect_about(wo, m);
                return Normalized(vec3<f32>(r.x, r.y, -r.z), true);
            }
            let t = refract_dir(wo, m, (*c).eta);
            if (t.ok) {
                return Normalized(t.v, t.v.z < 0.0);
            }
            let r = reflect_about(wo, m);
            return Normalized(r, r.z > 0.0);
        }
        default: {
            return Normalized(cosine_hemisphere(u), true);
        }
    }
}

struct DeltaSample {
    wl: vec3<f32>,
    f: vec3<f32>,
    trans: bool,
    ok: bool,
}

fn sample_delta(b: Bsdf, c: ptr<function, BsdfCtx>, i: u32) -> DeltaSample {
    let wo = (*c).wo;
    let mirror = vec3<f32>(-wo.x, -wo.y, wo.z);
    switch i {
        case 1u: {
            return DeltaSample(mirror, vec3<f32>(fresnel_dielectric(wo.z, b.coat_eta)), false, true);
        }
        case 2u: {
            return DeltaSample(mirror, f82_eval(b.f82, wo.z), false, true);
        }
        case 3u: {
            return DeltaSample(mirror, vec3<f32>(spec_fresnel(c, wo.z)), false, true);
        }
        case 4u: {
            let eta = (*c).eta;
            let f = 1.0 - fresnel_dielectric(wo.z, eta);
            if (b.thin || abs(eta - 1.0) < BSDF_ETA_PASS) {
                return DeltaSample(-wo, vec3<f32>(f), true, true);
            }
            let t = refract_dir(wo, vec3<f32>(0.0, 0.0, 1.0), eta);
            return DeltaSample(t.v, vec3<f32>(f / (eta * eta)), true, t.ok);
        }
        default: {
            return DeltaSample(vec3<f32>(0.0), vec3<f32>(0.0), false, false);
        }
    }
}

fn bsdf_no_sample() -> BsdfSample {
    return BsdfSample(vec3<f32>(0.0), vec3<f32>(0.0), 0.0, 0u, 1.0, 0u);
}

fn bsdf_sample_ctx(b: Bsdf, c: ptr<function, BsdfCtx>, u_lobe: f32, u_in: vec2<f32>) -> BsdfSample {
    if (!(*c).ok) {
        return bsdf_no_sample();
    }
    let pk = pick_lobe(c, u_lobe);
    if (pk.i == NONE) {
        return bsdf_no_sample();
    }
    let i = pk.i;
    let u = vec2<f32>(unit_sample(u_in.x), unit_sample(u_in.y));
    if (ctx_delta(c, i)) {
        let d = sample_delta(b, c, i);
        if (!d.ok) {
            return bsdf_no_sample();
        }
        let wn = try_normalize(to_world((*c).frame, d.wl));
        if (!wn.ok) {
            return bsdf_no_sample();
        }
        let wi = wn.v;
        let side = dot3((*c).ng, wi);
        if ((d.trans && side >= 0.0) || (!d.trans && side <= 0.0)) {
            return bsdf_no_sample();
        }
        let p = (*c).sel[i];
        let weight = (*c).w[i] * d.f / p;
        if (!finite_v3(weight) || is_black3(weight)) {
            return bsdf_no_sample();
        }
        var flags = LOBE_DELTA | LOBE_REFLECTION;
        var eta = 1.0;
        if (d.trans) {
            flags = LOBE_DELTA | LOBE_TRANSMISSION;
            if (!b.thin) {
                eta = (*c).eta;
            }
        }
        return BsdfSample(wi, weight, p, flags, eta, 1u);
    }
    let s = sample_lobe(b, c, i, pk.u, u);
    if (!s.ok) {
        return bsdf_no_sample();
    }
    let wl = s.v;
    let tir_ok = i == L_SPEC_T && !b.thin && wl.z > 0.0;
    if (!tir_ok && ((i == L_SPEC_T && !(wl.z < 0.0)) || (i != L_SPEC_T && !(wl.z > 0.0)))) {
        return bsdf_no_sample();
    }
    let wn = try_normalize(to_world((*c).frame, wl));
    if (!wn.ok) {
        return bsdf_no_sample();
    }
    let wi = wn.v;
    let e = bsdf_eval_ctx(b, c, wi);
    if (!(e.pdf > 0.0) || !finite_f32(e.pdf) || !finite_v3(e.value) || is_black3(e.value)) {
        return bsdf_no_sample();
    }
    let trans = dot3((*c).ng, wi) < 0.0;
    var flags = LOBE_GLOSSY;
    if (i == L_DIFFUSE) {
        flags = LOBE_DIFFUSE;
    }
    var eta = 1.0;
    if (trans) {
        flags |= LOBE_TRANSMISSION;
        if (!b.thin) {
            eta = (*c).eta;
        }
    } else {
        flags |= LOBE_REFLECTION;
    }
    return BsdfSample(wi, e.value / e.pdf, e.pdf, flags, eta, 1u);
}

fn bsdf_inputs(material_index: u32) -> BsdfInputs {
    let m = materials[material_index];
    return BsdfInputs(
        m.base_color,
        m.base_weight,
        m.specular_color,
        m.base_metalness,
        m.transmission_color,
        m.base_diffuse_roughness,
        m.coat_color,
        m.specular_weight,
        m.fuzz_color,
        m.specular_roughness,
        m.emission,
        m.specular_ior,
        m.specular_anisotropy,
        m.transmission_weight,
        m.coat_weight,
        m.coat_roughness,
        m.coat_ior,
        m.fuzz_weight,
        m.fuzz_roughness,
        m.opacity,
        m.thin_walled,
        m.eta,
    );
}

fn bsdf_inputs_tinted(material_index: u32, tint: vec3<f32>, has_tint: bool) -> BsdfInputs {
    var m = bsdf_inputs(material_index);
    if (has_tint) {
        m.base_color = tint;
    }
    return m;
}

fn bsdf_regularized(m: BsdfInputs, roughness_floor: f32) -> BsdfInputs {
    var r = m;
    if (roughness_floor > 0.0) {
        r.specular_roughness = minf(maxf(m.specular_roughness, roughness_floor), 1.0);
        r.coat_roughness = minf(maxf(m.coat_roughness, roughness_floor), 1.0);
    }
    return r;
}

fn bsdf_eval(m: BsdfInputs, f: ShadingFrame, eta: f32, wo: vec3<f32>, wi: vec3<f32>) -> BsdfEval {
    let b = bsdf_new(m, f, eta);
    var c = bsdf_prepare(b, wo);
    return bsdf_eval_ctx(b, &c, wi);
}

fn bsdf_pdf(m: BsdfInputs, f: ShadingFrame, eta: f32, wo: vec3<f32>, wi: vec3<f32>) -> f32 {
    return bsdf_eval(m, f, eta, wo, wi).pdf;
}

fn bsdf_sample(m: BsdfInputs, f: ShadingFrame, eta: f32, wo: vec3<f32>, u_lobe: f32, u: vec2<f32>) -> BsdfSample {
    let b = bsdf_new(m, f, eta);
    var c = bsdf_prepare(b, wo);
    return bsdf_sample_ctx(b, &c, u_lobe, u);
}

fn bsdf_albedo_ctx(c: ptr<function, BsdfCtx>) -> vec3<f32> {
    if (!(*c).ok) {
        return vec3<f32>(0.0);
    }
    var s = vec3<f32>(0.0);
    for (var i = 0u; i < L_COUNT; i++) {
        s += (*c).w[i] * (*c).a[i];
    }
    return non_negative3(s);
}

fn bsdf_albedo_built(b: Bsdf, wo: vec3<f32>) -> vec3<f32> {
    var c = bsdf_prepare(b, wo);
    return bsdf_albedo_ctx(&c);
}

fn bsdf_albedo(m: BsdfInputs, f: ShadingFrame, wo: vec3<f32>) -> vec3<f32> {
    return bsdf_albedo_built(bsdf_new(m, f, m.eta), wo);
}

fn bsdf_emitted_ctx(b: Bsdf, c: ptr<function, BsdfCtx>) -> vec3<f32> {
    if (is_black3(b.emission)) {
        return vec3<f32>(0.0);
    }
    if ((*c).ok && ((*c).front || b.thin)) {
        return b.emission * (*c).above;
    }
    return vec3<f32>(0.0);
}

fn bsdf_emitted_built(b: Bsdf, wo: vec3<f32>) -> vec3<f32> {
    if (is_black3(b.emission)) {
        return vec3<f32>(0.0);
    }
    var c = bsdf_prepare(b, wo);
    return bsdf_emitted_ctx(b, &c);
}

fn bsdf_emitted(m: BsdfInputs, f: ShadingFrame, eta: f32, wo: vec3<f32>) -> vec3<f32> {
    if (is_black3(m.emission)) {
        return vec3<f32>(0.0);
    }
    return bsdf_emitted_built(bsdf_new(m, f, eta), wo);
}

fn bsdf_emission(m: BsdfInputs) -> vec3<f32> {
    return m.emission;
}

fn bsdf_opacity(m: BsdfInputs) -> f32 {
    return m.opacity;
}

fn bsdf_is_delta_only(m: BsdfInputs, f: ShadingFrame, eta: f32) -> bool {
    return bsdf_built_delta_only(bsdf_new(m, f, eta));
}

fn bsdf_relative_ior(m: BsdfInputs, exterior_ior: f32, entering: bool) -> f32 {
    var ext = 1.0;
    if (finite_f32(exterior_ior) && exterior_ior > 0.0) {
        ext = exterior_ior;
    }
    let eta = m.specular_ior / ext;
    return select(1.0 / eta, eta, entering);
}
