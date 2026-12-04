#include "bindings.wgsl"
#include "math.wgsl"
#include "env.wgsl"
#include "surface.wgsl"
#include "lighting.wgsl"

const CHOICE_NONE: u32 = 0u;
const CHOICE_ENV: u32 = 1u;
const CHOICE_LAMP: u32 = 2u;
const CHOICE_EMISSIVE: u32 = 3u;

struct LightChoice {
    kind: u32,
    index: u32,
    prob: f32,
}

struct LightSample {
    wi: vec3<f32>,
    pdf: f32,
    radiance: vec3<f32>,
    delta: bool,
    aim: vec3<f32>,
    has_aim: bool,
    shadows: bool,
    valid: bool,
}

struct LampHit {
    t: f32,
    pdf: f32,
    radiance: vec3<f32>,
    hit: bool,
}

struct EmissivePick {
    k: u32,
    p: f32,
}

fn no_light() -> LightSample {
    return LightSample(vec3<f32>(0.0), 0.0, vec3<f32>(0.0), false, vec3<f32>(0.0), false, false, false);
}

fn tword(i: u32) -> u32 {
    return bitcast<u32>(tables[i]);
}

fn has_emissive() -> bool {
    return frame.emissive != NONE;
}

fn lamp_count() -> u32 {
    return select(frame.light_count, frame.light_count - 1u, has_emissive() && frame.light_count > 0u);
}

fn emissive_prob() -> f32 {
    if !has_emissive() || frame.light_count == 0u {
        return 0.0;
    }
    return lights[frame.light_count - 1u].prob;
}

fn emissive_record(k: u32) -> u32 {
    return tword(frame.emissive + 2u) + k * EMISSIVE_STRIDE;
}

fn emissive_corner(r: u32, c: u32) -> vec3<f32> {
    let o = r + 3u * c;
    return vec3<f32>(tables[o], tables[o + 1u], tables[o + 2u]);
}

fn emissive_normal(r: u32) -> vec3<f32> {
    return vec3<f32>(tables[r + 9u], tables[r + 10u], tables[r + 11u]);
}

fn emissive_pick(u: f32) -> EmissivePick {
    let n = tword(frame.emissive);
    let cdf = tword(frame.emissive + 1u);
    if n == 0u {
        return EmissivePick(NONE, 0.0);
    }
    var k = clamp(cdf_partition(cdf, n + 1u, u), 1u, n) - 1u;
    loop {
        if k + 1u >= n || tables[emissive_record(k) + 16u] > 0.0 {
            break;
        }
        k += 1u;
    }
    let p = tables[emissive_record(k) + 16u];
    if p > 0.0 {
        return EmissivePick(k, p);
    }
    return EmissivePick(NONE, 0.0);
}

fn emissive_index(inst: u32, slot: u32) -> u32 {
    if !has_emissive() {
        return NONE;
    }
    let m = tword(tword(frame.emissive + 3u) + inst);
    if m == NONE {
        return NONE;
    }
    let base = tword(m);
    let count = tword(m + 1u);
    if slot < base || slot >= base + count {
        return NONE;
    }
    return tword(m + 2u + slot - base);
}

fn emissive_radiance(r: u32, q: vec3<f32>, b1: f32, b2: f32, wo: vec3<f32>) -> vec3<f32> {
    let inst = tword(r + 17u);
    let slot = tword(r + 18u);
    let ng = emissive_normal(r);
    let time = path_time;
    path_time = MOTION_STILL;
    let sn = shading_normal(inst, slot, b1, b2);
    var ns = select(ng, sn.v, sn.ok);
    let m = shade_inputs(inst, slot, b1, b2, q, ng, &ns, 0.0);
    path_time = time;
    return bsdf_emitted(m, make_shading_frame(ns, ng), m.eta, wo) * m.opacity;
}

fn emissive_sample(k: u32, pick_prob: f32, p: vec3<f32>, u: vec2<f32>) -> LightSample {
    var out = no_light();
    let r = emissive_record(k);
    let area = tables[r + 12u];
    let b = uniform_triangle(u);
    let q = emissive_corner(r, 0u) * b.x + emissive_corner(r, 1u) * b.y + emissive_corner(r, 2u) * b.z;
    let d = q - p;
    let d2 = dot3(d, d);
    if nan_f32(d2) || d2 <= 1.0e-12 || nan_f32(area) || area <= 0.0 {
        return out;
    }
    let wi = d / sqrt(d2);
    let cs = abs(dot3(emissive_normal(r), wi));
    if cs <= 1.0e-6 {
        return out;
    }
    let radiance = emissive_radiance(r, q, b.y, b.z, -wi);
    if is_black3(radiance) {
        return out;
    }
    out.wi = wi;
    out.radiance = radiance;
    out.pdf = pick_prob * d2 / (cs * area);
    out.aim = q;
    out.has_aim = true;
    out.shadows = true;
    out.valid = true;
    return out;
}

fn emissive_pdf(k: u32, group_prob: f32, dist: f32, wi: vec3<f32>) -> f32 {
    let r = emissive_record(k);
    let area = tables[r + 12u];
    let cs = abs(dot3(emissive_normal(r), wi));
    if cs <= 1.0e-6 || nan_f32(area) || area <= 0.0 {
        return 0.0;
    }
    return group_prob * tables[r + 16u] * dist * dist / (cs * area);
}

fn slot_cdf(i: u32, n: u32) -> f32 {
    if i < n {
        return lights[i].cdf;
    }
    return frame.lamp_total;
}

fn rescale_unit(u: f32, lo: f32, width: f32) -> f32 {
    if width > 0.0 {
        return clamp((u - lo) / width, 0.0, ONE_MINUS_EPSILON);
    }
    return 0.5;
}

fn light_slot(t: f32, total: f32) -> LightChoice {
    let none = LightChoice(CHOICE_NONE, 0u, 0.0);
    let n = frame.light_count;
    if n == 0u {
        return none;
    }
    var k = n + 1u;
    for (var i = 0u; i <= n; i += 1u) {
        if !(slot_cdf(i, n) <= t) {
            k = i;
            break;
        }
    }
    k = clamp(k, 1u, n) - 1u;
    loop {
        if k + 1u >= n || lights[k].prob > 0.0 {
            break;
        }
        k += 1u;
    }
    let p = lights[k].prob;
    if !(p > 0.0) {
        return none;
    }
    if lights[k].kind != LIGHT_EMISSIVE {
        return LightChoice(CHOICE_LAMP, k, p / total);
    }
    let e = emissive_pick(rescale_unit(t, lights[k].cdf, p));
    if e.k == NONE {
        return none;
    }
    return LightChoice(CHOICE_EMISSIVE, e.k, p / total * e.p);
}

fn light_pick(u: f32) -> LightChoice {
    if u < frame.env_prob {
        return LightChoice(CHOICE_ENV, 0u, frame.env_prob);
    }
    let total = frame.lamp_total;
    if !(total > 0.0) {
        return LightChoice(CHOICE_NONE, 0u, 0.0);
    }
    return light_slot(maxf(u - frame.env_prob, 0.0), 1.0);
}

fn light_pick_lamp(u: f32) -> LightChoice {
    let total = frame.lamp_total;
    if !(total > 0.0) {
        return LightChoice(CHOICE_NONE, 0u, 0.0);
    }
    return light_slot(u * total, total);
}

fn facing(l: Light, normal: vec3<f32>, w_from_light: vec3<f32>) -> f32 {
    let c = dot3(normal, w_from_light);
    if c > 0.0 {
        return c;
    }
    if (l.flags & LF_TWO_SIDED) != 0u {
        return -c;
    }
    return 0.0;
}

fn sphere_hit(o: vec3<f32>, d: vec3<f32>, c: vec3<f32>, r: f32) -> f32 {
    let oc = o - c;
    let b = dot3(oc, d);
    let cc = dot3(oc, oc) - r * r;
    let disc = b * b - cc;
    if disc < 0.0 {
        return -1.0;
    }
    let s = sqrt(disc);
    let t0 = -b - s;
    let t1 = -b + s;
    if t0 > 0.0 {
        return t0;
    }
    if t1 > 0.0 {
        return t1;
    }
    return -1.0;
}

fn area_sample(l: Light, p: vec3<f32>, q: vec3<f32>) -> LightSample {
    var out = no_light();
    let d = q - p;
    let d2 = dot3(d, d);
    if nan_f32(d2) || d2 <= 1.0e-12 {
        return out;
    }
    let wi = d / sqrt(d2);
    let cs = facing(l, l.n, -wi);
    if cs <= 1.0e-6 {
        return out;
    }
    out.wi = wi;
    out.radiance = l.emission;
    out.pdf = d2 / (cs * l.area);
    out.aim = q;
    out.has_aim = true;
    out.valid = true;
    return out;
}

fn lt_shaped(e: LampExtra) -> bool {
    return e.spread != 0.0 || e.softness != 0.0;
}

fn lt_spread_factor(cos_t: f32, n: f32) -> f32 {
    if n == 0.0 {
        return 1.0;
    }
    return pow(maxf(cos_t, 0.0), n);
}

fn lt_rect_profile(e: LampExtra, s: f32, t: f32, cos_t: f32) -> f32 {
    if cos_t <= 0.0 {
        return 0.0;
    }
    var w = 1.0;
    if e.softness > 0.0 {
        w = smooth_step(0.0, e.softness, 1.0 - abs(s)) * smooth_step(0.0, e.softness, 1.0 - abs(t));
    }
    return w * lt_spread_factor(cos_t, e.spread);
}

fn lt_disc_profile(e: LampExtra, r: f32, cos_t: f32) -> f32 {
    if cos_t <= 0.0 {
        return 0.0;
    }
    var w = 1.0;
    if e.softness > 0.0 {
        w = smooth_step(0.0, e.softness, 1.0 - r);
    }
    return w * lt_spread_factor(cos_t, e.spread);
}

fn lt_shape_sample(l: Light, e: LampExtra, ls: LightSample, u: vec2<f32>) -> LightSample {
    var out = ls;
    let cs = facing(l, l.n, -ls.wi);
    var f = 0.0;
    if l.kind == LIGHT_RECT {
        f = lt_rect_profile(e, (u.x - 0.5) * 2.0, (u.y - 0.5) * 2.0, cs);
    } else {
        let dd = concentric_disk(u);
        f = lt_disc_profile(e, sqrt(dd.x * dd.x + dd.y * dd.y), cs);
    }
    if f <= 0.0 {
        return no_light();
    }
    out.radiance = ls.radiance * f;
    return out;
}

fn lt_ies_row(offset: u32, h: u32, v0: u32, t: f32) -> f32 {
    return lt_ies_value(offset, h, v0) * (1.0 - t) + lt_ies_value(offset, h, v0 + 1u) * t;
}

fn lt_ies_relative(offset: u32, gamma: f32, c: f32) -> f32 {
    let fv = clampf(gamma, 0.0, PI) / PI * 360.0;
    let v0 = min(u32(floor(fv)), 359u);
    let t = clampf(fv - f32(v0), 0.0, 1.0);
    if lt_ies_rows(offset) <= 1u {
        return lt_ies_row(offset, 0u, v0, t);
    }
    let wrapped = c - TWO_PI * floor(c / TWO_PI);
    let fc = wrapped / TWO_PI * 360.0;
    let base = floor(fc);
    let s = clampf(fc - base, 0.0, 1.0);
    let h0 = u32(base) % 360u;
    let h1 = (h0 + 1u) % 360u;
    return lt_ies_row(offset, h0, v0, t) * (1.0 - s) + lt_ies_row(offset, h1, v0, t) * s;
}

fn lt_ies_factor(e: LampExtra, w: vec3<f32>) -> f32 {
    let z = cross(e.x, e.y);
    let d = vec3<f32>(dot3(w, e.x), dot3(w, e.y), dot3(w, z));
    let gamma = acos_p(clampf(-d.z, -1.0, 1.0));
    let c = atan2_p(d.y, d.x) - e.ies_rotation;
    return lt_ies_relative(e.ies, gamma, c) * e.ies_scale;
}

fn lt_ies_toward(i: u32, origin: vec3<f32>, q: vec3<f32>) -> f32 {
    let e = lt_lamp(i);
    if (e.flags & LT_IES) == 0u {
        return 1.0;
    }
    return lt_ies_factor(e, normalize_or(q - origin, vec3<f32>(0.0)));
}

fn lamp_sample(i: u32, p: vec3<f32>, u: vec2<f32>) -> LightSample {
    let l = lights[i];
    var out = no_light();
    switch l.kind {
        case LIGHT_RECT: {
            out = area_sample(l, p, l.p + l.u * (u.x - 0.5) + l.v * (u.y - 0.5));
            if lt_present() && out.valid {
                let e = lt_lamp(i);
                if lt_shaped(e) {
                    out = lt_shape_sample(l, e, out, u);
                }
            }
        }
        case LIGHT_DISC: {
            let dd = concentric_disk(u);
            out = area_sample(l, p, l.p + l.u * dd.x + l.v * dd.y);
            if lt_present() && out.valid {
                let e = lt_lamp(i);
                if lt_shaped(e) {
                    out = lt_shape_sample(l, e, out, u);
                }
            }
        }
        case LIGHT_POINT, LIGHT_SPOT: {
            let d = l.p - p;
            let d2 = dot3(d, d);
            if nan_f32(d2) || d2 <= 0.0 {
                return out;
            }
            let wi = d / sqrt(d2);
            var radiance = l.emission / d2;
            if l.kind == LIGHT_SPOT {
                let fall = smooth_step(l.cos_outer, l.cos_inner, dot3(-wi, l.n));
                if fall <= 0.0 {
                    return out;
                }
                radiance = l.emission * (fall / d2);
            }
            out = LightSample(wi, 1.0, radiance, true, l.p, true, false, true);
        }
        case LIGHT_SPHERE: {
            let d = l.p - p;
            let dist2 = dot3(d, d);
            if dist2 <= l.radius * l.radius * 1.0001 {
                return out;
            }
            let dist = sqrt(dist2);
            let axis = d / dist;
            let cos_max = sqrt(maxf(1.0 - l.radius * l.radius / dist2, 0.0));
            let local = uniform_cone(u, cos_max);
            let wi = normalize_or(to_world(frame_from_normal(axis), local), vec3<f32>(0.0));
            var t = sphere_hit(p, wi, l.p, l.radius);
            if t < 0.0 {
                t = dist - l.radius;
            }
            out = LightSample(wi, uniform_cone_pdf(cos_max), l.emission, false, p + wi * t, true, false, true);
        }
        case LIGHT_DIRECTIONAL: {
            out = LightSample(l.n, 1.0, l.emission, true, vec3<f32>(0.0), false, false, true);
        }
        case LIGHT_SUN: {
            let wi = normalize_or(to_world(LocalFrame(l.u, l.v, l.n), uniform_cone(u, l.cos_outer)), vec3<f32>(0.0));
            var radiance = l.emission;
            if l.cos_inner > 0.0 {
                radiance = l.emission * sun_limb(wi, l.n, l.cos_inner);
            }
            out = LightSample(wi, uniform_cone_pdf(l.cos_outer), radiance, false, vec3<f32>(0.0), false, false, true);
        }
        default: {}
    }
    if lt_present() && out.valid && (l.kind == LIGHT_POINT || l.kind == LIGHT_SPOT || l.kind == LIGHT_SPHERE) {
        let f = lt_ies_toward(i, l.p, p);
        if f <= 0.0 {
            return no_light();
        }
        out.radiance = out.radiance * f;
    }
    out.shadows = (l.flags & LF_SHADOWS) != 0u;
    return out;
}

fn lamp_intersect(i: u32, ray: TraceRay, tmax: f32) -> LampHit {
    let l = lights[i];
    var out = LampHit(0.0, 0.0, vec3<f32>(0.0), false);
    let o = ray.origin;
    let d = ray.dir;
    let dl = length3(d);
    if nan_f32(dl) || dl <= 0.0 {
        return out;
    }
    if l.kind == LIGHT_RECT || l.kind == LIGHT_DISC {
        let denom = dot3(d, l.n);
        if abs(denom) < 1.0e-9 {
            return out;
        }
        let t = dot3(l.p - o, l.n) / denom;
        if nan_f32(t) || t <= ray.tmin || t >= tmax {
            return out;
        }
        let q = o + d * t - l.p;
        let a = dot3(q, l.u) / dot3(l.u, l.u);
        let b = dot3(q, l.v) / dot3(l.v, l.v);
        var inside = a * a + b * b <= 1.0;
        if l.kind == LIGHT_RECT {
            inside = abs(a) <= 0.5 && abs(b) <= 0.5;
        }
        if !inside {
            return out;
        }
        let cs = facing(l, l.n, -(d / dl));
        if cs <= 1.0e-6 {
            return out;
        }
        let dist = t * dl;
        var le = l.emission;
        if lt_present() {
            let e = lt_lamp(i);
            if lt_shaped(e) {
                var f = lt_disc_profile(e, sqrt(a * a + b * b), cs);
                if l.kind == LIGHT_RECT {
                    f = lt_rect_profile(e, a * 2.0, b * 2.0, cs);
                }
                if f <= 0.0 {
                    return out;
                }
                le = l.emission * f;
            }
        }
        return LampHit(t, dist * dist / (cs * l.area), le, true);
    }
    if l.kind == LIGHT_SPHERE {
        let ts = sphere_hit(o, d / dl, l.p, l.radius);
        if ts < 0.0 {
            return out;
        }
        let t = ts / dl;
        if nan_f32(t) || t <= ray.tmin || t >= tmax {
            return out;
        }
        let oc = l.p - o;
        let dist2 = dot3(oc, oc);
        let cos_max = sqrt(maxf(1.0 - l.radius * l.radius / dist2, 0.0));
        var le = l.emission;
        if lt_present() {
            let f = lt_ies_toward(i, l.p, o);
            if f <= 0.0 {
                return out;
            }
            le = l.emission * f;
        }
        return LampHit(t, uniform_cone_pdf(cos_max), le, true);
    }
    if l.kind == LIGHT_SUN {
        if finite_f32(tmax) {
            return out;
        }
        if dot3(d / dl, l.n) >= l.cos_outer {
            var radiance = l.emission;
            if l.cos_inner > 0.0 {
                radiance = l.emission * sun_limb(d / dl, l.n, l.cos_inner);
            }
            return LampHit(f32_inf(), uniform_cone_pdf(l.cos_outer), radiance, true);
        }
    }
    return out;
}

fn sample_light(c: LightChoice, p: vec3<f32>, u: vec2<f32>) -> LightSample {
    if c.kind == CHOICE_ENV {
        let es = env_sample(u);
        return LightSample(es.wi, es.pdf, es.radiance, false, vec3<f32>(0.0), false, true, es.valid);
    }
    if c.kind == CHOICE_LAMP {
        return lamp_sample(c.index, p, u);
    }
    if c.kind == CHOICE_EMISSIVE {
        return emissive_sample(c.index, 1.0, p, u);
    }
    return no_light();
}
