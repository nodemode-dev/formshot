#include "bindings.wgsl"
#include "math.wgsl"
#include "sampler.wgsl"

const MEDIA_DIM_BASE: u32 = 1048576u;
const MEDIUM_STACK: u32 = 4u;
const MED_WALK: u32 = 0x80000000u;
const MED_WALK_PRIORITY: u32 = 0xffffffffu;
const MAX_NULL_COLLISIONS: u32 = 4096u;
const MAJORANT_SCALE: f32 = 2.0;
const MIN_POSITIVE: f32 = 1.17549435e-38;
const G_ISOTROPIC: f32 = 1e-3;
const G_MAX: f32 = 0.99;
const TRACK_PASS: u32 = 0u;
const TRACK_SCATTER: u32 = 1u;
const TRACK_ABSORB: u32 = 2u;

struct MedStack {
    items: array<vec4<u32>, 4>,
    len: u32,
    next: u32,
}

struct MediumCoeffs {
    sigma_a: vec3<f32>,
    g: f32,
    sigma_s: vec3<f32>,
    ok: bool,
}

struct MedSegment {
    weight: vec3<f32>,
    distance: f32,
    scatter: bool,
}

struct MedTrack {
    kind: u32,
    x: f32,
}

fn med_draw(sp: PixelSampler, draws: ptr<function, u32>) -> f32 {
    let d = MEDIA_DIM_BASE + *draws;
    *draws += 1u;
    return sampler_1d(sp, d);
}

fn med_is_walk(e: vec4<u32>) -> bool {
    return (e.y & MED_WALK) != 0u;
}

fn med_material(e: vec4<u32>) -> u32 {
    return e.y & ~MED_WALK;
}

fn med_rank_ge(a: vec4<u32>, b: vec4<u32>) -> bool {
    let wa = med_is_walk(a);
    let wb = med_is_walk(b);
    if wa != wb {
        return wa;
    }
    if a.z != b.z {
        return a.z > b.z;
    }
    return a.w >= b.w;
}

fn med_top(s: ptr<function, MedStack>, exclude: u32) -> u32 {
    var best = NONE;
    for (var k = 0u; k < (*s).len; k += 1u) {
        let e = (*s).items[k];
        if e.x == exclude {
            continue;
        }
        if best == NONE || med_rank_ge(e, (*s).items[best]) {
            best = k;
        }
    }
    return best;
}

fn med_push(s: ptr<function, MedStack>, e: vec4<u32>) {
    if (*s).len == MEDIUM_STACK {
        for (var k = 0u; k + 1u < MEDIUM_STACK; k += 1u) {
            (*s).items[k] = (*s).items[k + 1u];
        }
        (*s).len -= 1u;
    }
    (*s).items[(*s).len] = vec4<u32>(e.x, e.y, e.z, (*s).next);
    (*s).next += 1u;
    (*s).len += 1u;
}

fn med_remove(s: ptr<function, MedStack>, instance: u32) -> bool {
    var at = NONE;
    for (var k = 0u; k < (*s).len; k += 1u) {
        if (*s).items[k].x == instance {
            at = k;
        }
    }
    if at == NONE {
        return false;
    }
    for (var k = at; k + 1u < (*s).len; k += 1u) {
        (*s).items[k] = (*s).items[k + 1u];
    }
    (*s).len -= 1u;
    return true;
}

fn med_cross(s: ptr<function, MedStack>, instance: u32, material: u32, entering: bool) {
    if entering {
        med_push(s, vec4<u32>(instance, material, materials[material].medium_priority, 0u));
    } else {
        med_remove(s, instance);
    }
}

fn med_enter_walk(s: ptr<function, MedStack>, instance: u32, material: u32) {
    med_push(s, vec4<u32>(instance, material | MED_WALK, MED_WALK_PRIORITY, 0u));
}

fn med_walk(s: ptr<function, MedStack>) -> u32 {
    let k = med_top(s, NONE);
    if k != NONE && med_is_walk((*s).items[k]) {
        return k;
    }
    return NONE;
}

fn med_coeffs(e: vec4<u32>) -> MediumCoeffs {
    let m = materials[med_material(e)];
    if med_is_walk(e) {
        return MediumCoeffs(m.sss_a, m.sss_g, m.sss_s, true);
    }
    if (m.medium_flags & MED_INTERIOR) != 0u {
        return MediumCoeffs(m.interior_a, m.interior_g, m.interior_s, true);
    }
    return MediumCoeffs(vec3<f32>(0.0), 0.0, vec3<f32>(0.0), false);
}

fn med_current(s: ptr<function, MedStack>) -> MediumCoeffs {
    let k = med_top(s, NONE);
    if k == NONE {
        return MediumCoeffs(vec3<f32>(0.0), 0.0, vec3<f32>(0.0), false);
    }
    var c = med_coeffs((*s).items[k]);
    if c.ok && !(max_element3(c.sigma_a + c.sigma_s) > 0.0) {
        c.ok = false;
    }
    return c;
}

fn med_is_false_hit(s: ptr<function, MedStack>, instance: u32, priority: u32) -> bool {
    let k = med_top(s, instance);
    return k != NONE && !med_is_walk((*s).items[k]) && (*s).items[k].z > priority;
}

fn med_exterior_ior(s: ptr<function, MedStack>, instance: u32) -> f32 {
    var best = NONE;
    for (var k = 0u; k < (*s).len; k += 1u) {
        let e = (*s).items[k];
        if e.x == instance || e.z == 0u || med_is_walk(e) {
            continue;
        }
        if best == NONE || med_rank_ge(e, (*s).items[best]) {
            best = k;
        }
    }
    if best == NONE {
        return 0.0;
    }
    return materials[med_material((*s).items[best])].medium_ior;
}

fn med_transmittance(c: MediumCoeffs, distance: f32) -> vec3<f32> {
    let st = c.sigma_a + c.sigma_s;
    let pos = st > vec3<f32>(0.0);
    if is_inf_pos(distance) {
        return select(vec3<f32>(1.0), vec3<f32>(0.0), pos);
    }
    return select(vec3<f32>(1.0), exp(-st * distance), pos);
}

fn med_channel_probabilities(throughput: vec3<f32>) -> vec3<f32> {
    let a = non_negative3(throughput);
    let s = a.x + a.y + a.z;
    if s > 0.0 && finite_f32(s) {
        let u = 1.0 / 6.0;
        return vec3<f32>(u + 0.5 * a.x / s, u + 0.5 * a.y / s, u + 0.5 * a.z / s);
    }
    return vec3<f32>(1.0 / 3.0);
}

fn medium_segment(c: MediumCoeffs, length: f32, throughput: vec3<f32>, sp: PixelSampler, draws: ptr<function, u32>) -> MedSegment {
    if !(max_element3(c.sigma_s) > 0.0) {
        return MedSegment(med_transmittance(c, length), 0.0, false);
    }
    let st = c.sigma_a + c.sigma_s;
    let p = med_channel_probabilities(throughput);
    let u = med_draw(sp, draws);
    let ud = med_draw(sp, draws);
    var k = 2u;
    if u < p.x {
        k = 0u;
    } else if u < p.x + p.y {
        k = 1u;
    }
    if st[k] > 0.0 {
        let distance = -log(maxf(1.0 - ud, MIN_POSITIVE)) / st[k];
        if is_inf_pos(length) || distance < length {
            let tr = med_transmittance(c, distance);
            let pdf = p.x * st.x * tr.x + p.y * st.y * tr.y + p.z * st.z * tr.z;
            if !(pdf > 0.0 && finite_f32(pdf)) {
                return MedSegment(vec3<f32>(0.0), 0.0, false);
            }
            return MedSegment(tr * c.sigma_s * (1.0 / pdf), distance, true);
        }
    }
    let tr = med_transmittance(c, length);
    let pdf = p.x * tr.x + p.y * tr.y + p.z * tr.z;
    if pdf > 0.0 && finite_f32(pdf) {
        return MedSegment(tr * (1.0 / pdf), 0.0, false);
    }
    return MedSegment(vec3<f32>(0.0), 0.0, false);
}

fn medium_track(c: MediumCoeffs, length: f32, t: ptr<function, vec3<f32>>, sp: PixelSampler, draws: ptr<function, u32>) -> MedTrack {
    let st = c.sigma_a + c.sigma_s;
    let majorant = MAJORANT_SCALE * max_element3(st);
    if !(majorant > 0.0 && finite_f32(majorant)) {
        return MedTrack(TRACK_PASS, 0.0);
    }
    let sn = non_negative3(vec3<f32>(majorant) - st);
    let bounded = !is_inf_pos(length);
    var x = 0.0;
    for (var i = 0u; i < MAX_NULL_COLLISIONS; i += 1u) {
        x += -log(maxf(1.0 - med_draw(sp, draws), MIN_POSITIVE)) / majorant;
        if bounded && x >= length {
            return MedTrack(TRACK_PASS, 0.0);
        }
        let tt = non_negative3(*t);
        let pa = max_element3(tt * c.sigma_a);
        let ps = max_element3(tt * c.sigma_s);
        let pn = max_element3(tt * sn);
        let total = pa + ps + pn;
        if !(total > 0.0 && finite_f32(total)) {
            return MedTrack(TRACK_ABSORB, 0.0);
        }
        let u = med_draw(sp, draws) * total;
        if u < pa {
            return MedTrack(TRACK_ABSORB, 0.0);
        }
        if u < pa + ps {
            *t *= c.sigma_s * (total / (majorant * ps));
            return MedTrack(TRACK_SCATTER, x);
        }
        *t *= sn * (total / (majorant * pn));
    }
    return MedTrack(TRACK_ABSORB, 0.0);
}

fn hg_eval(cos_theta: f32, g0: f32) -> f32 {
    let g = clamp(g0, -G_MAX, G_MAX);
    if abs(g) < G_ISOTROPIC {
        return 0.25 * INV_PI;
    }
    let denom = maxf(1.0 + g * g - 2.0 * g * clamp(cos_theta, -1.0, 1.0), 1e-8);
    return 0.25 * INV_PI * (1.0 - g * g) / (denom * sqrt(denom));
}

fn hg_sample(d: vec3<f32>, g0: f32, u: vec2<f32>) -> vec4<f32> {
    let g = clamp(g0, -G_MAX, G_MAX);
    var c: f32;
    if abs(g) < G_ISOTROPIC {
        c = 1.0 - 2.0 * u.x;
    } else {
        let s = (1.0 - g * g) / (1.0 - g + 2.0 * g * u.x);
        c = (1.0 + g * g - s * s) / (2.0 * g);
    }
    c = clamp(c, -1.0, 1.0);
    let sn = sqrt(maxf(1.0 - c * c, 0.0));
    let phi = 2.0 * PI * u.y;
    let local = vec3<f32>(sn * cos(phi), sn * sin(phi), c);
    let wi = normalize_or(to_world(frame_from_normal(d), local), d);
    return vec4<f32>(wi, hg_eval(c, g));
}
