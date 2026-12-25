#include "bindings.wgsl"
#include "math.wgsl"
#include "sampler.wgsl"
#include "camera.wgsl"
#include "lights.wgsl"
#include "env_extras.wgsl"
#include "catcher.wgsl"
#include "features.wgsl"
#include "media.wgsl"
#include "spectral.wgsl"
#include "edges.wgsl"

const MAX_PASS_THROUGH: u32 = 64u;
const ROULETTE_MAX_Q: f32 = 0.95;
const UP: vec3<f32> = vec3<f32>(0.0, 1.0, 0.0);

struct SampleOut {
    radiance: vec3<f32>,
    alpha: f32,
    albedo: vec3<f32>,
    depth: f32,
    normal: vec3<f32>,
    hit: bool,
    instance: u32,
}

const LP_DIFFUSE: u32 = 1u;
const LP_SPECULAR: u32 = 2u;
const LP_TRANSMISSION: u32 = 3u;
const LP_CATCHER: u32 = 4u;
const LP_EMISSION: u32 = 5u;
const LP_ENVIRONMENT: u32 = 6u;
const LP_CATCHER_SHADOW: u32 = 7u;
const PASS_GROUP_LIGHT: u32 = 1u;
const PASS_GROUP_DATA: u32 = 2u;
const PASS_GROUP_CRYPTO_OBJECT: u32 = 4u;
const PASS_GROUP_CRYPTO_MATERIAL: u32 = 8u;
const PASS_LIGHT_FLOATS: u32 = 28u;
const PASS_GROUP_FLOATS: u32 = 16u;
const PD_AO: u32 = 0u;
const PD_SHADOW: u32 = 1u;
const PD_DEPTH: u32 = 2u;
const PD_ROUGHNESS: u32 = 3u;
const PD_POSITION: u32 = 4u;
const PD_INSTANCE: u32 = 7u;
const PD_VERTS: u32 = 8u;
const PD_BARY: u32 = 11u;
const CRYPTO_SLOTS: u32 = 8u;
const AO_DIM: u32 = 65536u;

var<private> pass_rec: u32;
var<private> pass_first: bool;
var<private> pass_cls: u32;
var<private> pass_scat: u32;
var<private> pass_pending: vec3<f32>;
var<private> pass_ao: f32;
var<private> pass_shadow: f32;

fn pass_on() -> bool {
    return USE_PASSES && band.pass_mask != 0u;
}

fn pass_word(r: u32, w: u32) -> f32 {
    switch w {
        case 3u: { return accum[r].alpha; }
        case 7u: { return accum[r].lum_sq; }
        case 11u: { return accum[r].depth; }
        case 12u: { return bitcast<f32>(accum[r].hits); }
        case 13u: { return bitcast<f32>(accum[r].count); }
        case 14u: { return bitcast<f32>(accum[r].spare0); }
        case 15u: { return bitcast<f32>(accum[r].spare1); }
        default: {
            if w < 3u {
                return accum[r].radiance[w];
            }
            if w < 7u {
                return accum[r].albedo[w - 4u];
            }
            return accum[r].normal[w - 8u];
        }
    }
}

fn pass_word_set(r: u32, w: u32, v: f32) {
    switch w {
        case 3u: { accum[r].alpha = v; }
        case 7u: { accum[r].lum_sq = v; }
        case 11u: { accum[r].depth = v; }
        case 12u: { accum[r].hits = bitcast<u32>(v); }
        case 13u: { accum[r].count = bitcast<u32>(v); }
        case 14u: { accum[r].spare0 = bitcast<u32>(v); }
        case 15u: { accum[r].spare1 = bitcast<u32>(v); }
        default: {
            if w < 3u {
                accum[r].radiance[w] = v;
            } else if w < 7u {
                accum[r].albedo[w - 4u] = v;
            } else {
                accum[r].normal[w - 8u] = v;
            }
        }
    }
}

fn pass_get(f: u32) -> f32 {
    return pass_word(pass_rec + f / 16u, f % 16u);
}

fn pass_set(f: u32, v: f32) {
    pass_word_set(pass_rec + f / 16u, f % 16u, v);
}

fn pass_add(f: u32, v: f32) {
    pass_set(f, pass_get(f) + v);
}

fn pass_off_data() -> u32 {
    return select(0u, PASS_LIGHT_FLOATS, (band.pass_mask & PASS_GROUP_LIGHT) != 0u);
}

fn pass_off_crypto_object() -> u32 {
    return pass_off_data() + select(0u, PASS_GROUP_FLOATS, (band.pass_mask & PASS_GROUP_DATA) != 0u);
}

fn pass_off_crypto_material() -> u32 {
    return pass_off_crypto_object() + select(0u, PASS_GROUP_FLOATS, (band.pass_mask & PASS_GROUP_CRYPTO_OBJECT) != 0u);
}

fn pass_begin(rec: u32, first: bool) {
    pass_rec = rec;
    pass_first = first;
    pass_cls = 0u;
    pass_scat = 0u;
    pass_pending = vec3<f32>(0.0);
    pass_ao = 1.0;
    pass_shadow = 0.0;
}

fn pass_end() {
    if pass_on() && (band.pass_mask & PASS_GROUP_DATA) != 0u {
        let d = pass_off_data();
        pass_add(d + PD_AO, pass_ao);
        pass_add(d + PD_SHADOW, pass_shadow);
    }
}

fn lp_slot(slot: u32, c: vec3<f32>) {
    if (band.pass_mask & PASS_GROUP_LIGHT) == 0u {
        return;
    }
    let o = 3u * slot;
    let v = spectral_film(c);
    pass_add(o, v.x);
    pass_add(o + 1u, v.y);
    pass_add(o + 2u, v.z);
}

fn lp_put(pre: u32, extra: u32, c: vec3<f32>) {
    if !pass_on() {
        return;
    }
    let s = pass_scat + extra;
    if s == 0u {
        lp_slot(pre, c);
        return;
    }
    let direct = s == 1u;
    switch pass_cls {
        case 1u: { lp_slot(select(1u, 0u, direct), c); }
        case 2u: { lp_slot(select(3u, 2u, direct), c); }
        case 3u: { lp_slot(4u, c); }
        case 4u: { lp_slot(8u, c); }
        default: { pass_pending += c; }
    }
}

fn lp_scatter(valid: bool, flags: u32) {
    if !pass_on() {
        return;
    }
    if pass_cls == 0u {
        pass_cls = LP_DIFFUSE;
        if valid && (flags & LOBE_DIFFUSE) == 0u {
            pass_cls = select(LP_SPECULAR, LP_TRANSMISSION, (flags & LOBE_TRANSMISSION) != 0u);
        }
        let p = pass_pending;
        pass_pending = vec3<f32>(0.0);
        lp_put(0u, 1u, p);
    }
    pass_scat += 1u;
}

fn lp_scatter_catcher() {
    if !pass_on() {
        return;
    }
    if pass_cls == 0u {
        pass_cls = LP_CATCHER;
    }
    pass_scat += 1u;
}

fn crypto_add(base: u32, id: f32) {
    for (var j = 0u; j < CRYPTO_SLOTS; j += 1u) {
        let cur = pass_get(base + 2u * j);
        if cur == id {
            pass_add(base + 2u * j + 1u, 1.0);
            return;
        }
        if cur == 0.0 {
            pass_set(base + 2u * j, id);
            pass_set(base + 2u * j + 1u, 1.0);
            return;
        }
    }
}

fn pass_ambient(sp: PixelSampler, p: vec3<f32>, n: vec3<f32>) -> f32 {
    if band.ao_distance <= 0.0 {
        return 1.0;
    }
    let d = to_world(frame_from_normal(n), cosine_hemisphere(sampler_2d(sp, AO_DIM)));
    var r = ray_spawn(p, n, d);
    r.tmax = band.ao_distance;
    return select(1.0, 0.0, trace_occluded_counted(r, M_SHADOW));
}

fn pass_capture(sp: PixelSampler, depth: f32, p: vec3<f32>, n: vec3<f32>, rough: f32, h: TraceHit, has_inst: bool) {
    if !pass_on() {
        return;
    }
    if (band.pass_mask & PASS_GROUP_DATA) != 0u {
        pass_ao = pass_ambient(sp, p, n);
        if pass_first {
            let d = pass_off_data();
            pass_set(d + PD_DEPTH, depth);
            pass_set(d + PD_ROUGHNESS, rough);
            pass_set(d + PD_POSITION, p.x);
            pass_set(d + PD_POSITION + 1u, p.y);
            pass_set(d + PD_POSITION + 2u, p.z);
            if has_inst {
                let t = pass_triangle(h);
                pass_set(d + PD_INSTANCE, f32(h.instance + 1u));
                pass_set(d + PD_VERTS, f32(t.i0));
                pass_set(d + PD_VERTS + 1u, f32(t.i1));
                pass_set(d + PD_VERTS + 2u, f32(t.i2));
                pass_set(d + PD_BARY, h.u);
                pass_set(d + PD_BARY + 1u, h.v);
            }
        }
    }
    if has_inst {
        if (band.pass_mask & PASS_GROUP_CRYPTO_OBJECT) != 0u {
            crypto_add(pass_off_crypto_object(), f32(h.instance + 1u));
        }
        if (band.pass_mask & PASS_GROUP_CRYPTO_MATERIAL) != 0u {
            crypto_add(pass_off_crypto_material(), f32(instances[h.instance].material + 1u));
        }
    }
}

const CL_SURFACE: u32 = 0u;
const CL_SSS: u32 = 1u;
const CL_EXIT: u32 = 2u;
const CL_FIBRE: u32 = 3u;

fn exit_inputs() -> BsdfInputs {
    let one = vec3<f32>(1.0);
    return BsdfInputs(one, 1.0, one, 0.0, one, 0.0, one, 0.0, one, 0.3, vec3<f32>(0.0), 1.5, 0.0, 0.0, 0.0, 0.0, 1.6, 0.0, 0.5, 1.0, 0u, 1.0);
}

const CONE_MIN_COS: f32 = 0.05;
const NORMAL_CLAMP_LIFT: f32 = 0.01;

fn clamp_bent_normal(ns: vec3<f32>, ng: vec3<f32>, wo: vec3<f32>) -> vec3<f32> {
    let ngf = select(ng, -ng, dot3(ng, wo) < 0.0);
    let r = ns * (2.0 * dot3(wo, ns)) - wo;
    let d = dot3(r, ngf);
    if d >= NORMAL_CLAMP_LIFT {
        return ns;
    }
    let h = normalize_or(wo + normalize_or(r + ngf * (NORMAL_CLAMP_LIFT - d), vec3<f32>(0.0)), vec3<f32>(0.0));
    return select(ns, h, finite_v3(h));
}

fn cone_widening(flags: u32, m: BsdfInputs) -> f32 {
    if (flags & LOBE_DELTA) != 0u {
        return 0.0;
    }
    if (flags & LOBE_DIFFUSE) != 0u {
        return 2.0;
    }
    let r = clampf(m.specular_roughness, 0.0, 1.0);
    return 2.0 * r * r;
}

fn background(o: vec3<f32>, d: vec3<f32>, from_camera: bool, primary: bool, f: vec2<f32>) -> vec4<f32> {
    if primary && frame.background != BG_TRANSPARENT {
        let plate = backplate_at(f);
        if plate.w > 0.0 {
            return plate;
        }
    }
    if frame.background == BG_COLOUR {
        return vec4<f32>(frame.background_colour, 0.0);
    }
    if frame.background == BG_TRANSPARENT && from_camera {
        return vec4<f32>(0.0);
    }
    return vec4<f32>(seen_environment(o, d, primary && frame.background != BG_TRANSPARENT), 0.0);
}

fn add_light(l: ptr<function, vec3<f32>>, c0: vec3<f32>, direct: bool, rr_scale: f32) -> vec3<f32> {
    if !finite_v3(c0) {
        return vec3<f32>(0.0);
    }
    var c = non_negative3(c0);
    if !direct && frame.indirect_clamp > 0.0 {
        let ceiling = frame.indirect_clamp * rr_scale;
        let s = c.x + c.y + c.z;
        if s > ceiling {
            c *= ceiling / s;
        }
    }
    *l += c;
    return c;
}

fn ground_distance(ray: TraceRay, t_geo: f32) -> f32 {
    if !USE_CATCHER || frame.ground_on == 0u {
        return f32_inf();
    }
    if ray.dir.y < 0.0 && ray.origin.y > frame.ground_height {
        let tg = (frame.ground_height - ray.origin.y) / ray.dir.y;
        if tg > ray.tmin && tg < t_geo {
            return tg;
        }
    }
    return f32_inf();
}

const CHANNEL_DISPERSION: vec3<f32> = vec3<f32>(-6.2823046e-3, 5.049531e-1, 1.9850688);

fn dispersion_channel(u: f32) -> u32 {
    return min(u32(u * 3.0), 2u);
}

fn dispersion_ior(ior_d: f32, dispersion: f32, c: u32) -> f32 {
    let k = CHANNEL_DISPERSION;
    return ior_d + (ior_d - 1.0) * dispersion * k[c];
}

const MAX_LINK_LAYERS: u32 = 64u;

fn trace_occluded_linked(ray: TraceRay, mask_offset: u32) -> bool {
    var r = ray;
    for (var n = 0u; n < MAX_LINK_LAYERS; n += 1u) {
        let h = trace_closest_counted(r, M_SHADOW);
        if h.instance == NONE {
            return false;
        }
        if lt_mask_contains(mask_offset, h.instance) {
            return true;
        }
        r.tmin = h.t;
    }
    return true;
}

fn medium_shadow(ray: TraceRay, link: u32, shadows: bool, stack: MedStack) -> vec3<f32> {
    var s = stack;
    var r = ray;
    var tr = vec3<f32>(1.0);
    let len = length3(r.dir);
    for (var n = 0u; n < MAX_LINK_LAYERS; n += 1u) {
        let h = trace_closest_counted(r, M_SHADOW);
        let hit = h.instance != NONE;
        let c = med_current(&s);
        if c.ok {
            var d = f32_inf();
            if hit {
                d = maxf(h.t - r.tmin, 0.0) * len;
            } else if !is_inf_pos(r.tmax) {
                d = maxf(r.tmax - r.tmin, 0.0) * len;
            }
            tr *= med_transmittance(c, d);
        }
        if !hit {
            return tr;
        }
        let mi = instances[h.instance].material;
        if (materials[mi].medium_flags & MED_NULL) != 0u {
            med_cross(&s, h.instance, mi, dot3(r.dir, h.ng) < 0.0);
        } else if shadows && (link == NONE || lt_mask_contains(link, h.instance)) {
            return vec3<f32>(0.0);
        }
        if is_black3(tr) {
            return tr;
        }
        r.tmin = h.t;
    }
    return vec3<f32>(0.0);
}

fn lamp_visible(flags: u32, primary: bool, camera_chain: bool) -> bool {
    if primary {
        return (flags & LF_CAMERA) != 0u;
    }
    if camera_chain {
        return (flags & LF_SPECULAR) != 0u;
    }
    return (flags & LF_LIGHTS_SURFACES) != 0u;
}

fn path_sample(x: u32, y: u32, pixel: u32, sample: u32, centre: bool) -> SampleOut {
    let sp = sampler_new(pixel, sample, frame.seed);
    var fx = f32(x) + 0.5;
    var fy = f32(y) + 0.5;
    var lens = vec2<f32>(0.5, 0.5);
    if !centre {
        let jit = filter_offset(sampler_2d(sp, DIM_PIXEL));
        fx += jit.x;
        fy += jit.y;
        lens = sampler_2d(sp, DIM_LENS);
    }
    begin_path_time(sp, centre);
    begin_wavelengths(sp);
    var ray = camera_ray(fx, fy, lens);
    let film_pos = vec2<f32>(fx / frame.film_w, fy / frame.film_h);
    let extras = env_extras_on();
    var out = SampleOut(vec3<f32>(0.0), 0.0, vec3<f32>(0.0), 0.0, vec3<f32>(0.0), false, NONE);
    if ray.tmax < 0.0 {
        return out;
    }
    var l = vec3<f32>(0.0);
    var tp = vec3<f32>(1.0);
    var mask = M_CAMERA;
    var vertex = 0u;
    var bounces = 0u;
    var trans = 0u;
    var camera_chain = true;
    var primary = true;
    var direct = true;
    var arrive_direct = true;
    var prev_delta = true;
    var prev_pdf = 0.0;
    var rr_scale = 1.0;
    var eta_scale = 1.0;
    var regularize = false;
    var first = true;
    var passes = 0u;
    var passed = 0.0;
    var mirror = false;
    var mirror_b = vec3<f32>(0.0);
    var mirror_f = 0.0;
    var mirror_w = vec3<f32>(0.0);
    var cone = camera_cone();
    var hero = false;
    var origin_inst = NONE;
    var med: MedStack;
    var med_draws = 0u;
    var med_skips = 0u;
    var med_scattered = false;
    var med_exiting = false;
    var walk_steps = 0u;
    var walk: MedFlight;

    loop {
        let h = trace_closest_counted(ray, mask);
        let hit_geo = h.instance != NONE;
        if centre {
            if hit_geo && is_inf_pos(ground_distance(ray, h.t)) {
                out.instance = h.instance;
            }
            return out;
        }
        if mirror {
            mirror = false;
            let refl = frame.ground_reflection;
            if !hit_geo {
                let c = add_light(&l, tp * mirror_b * mirror_f, true, rr_scale);
                lp_put(LP_CATCHER_SHADOW, 0u, c);
                if first {
                    out.alpha = 1.0 - mirror_f;
                }
                break;
            }
            let c = add_light(&l, tp * mirror_b * (mirror_f * (1.0 - refl)), true, rr_scale);
            lp_put(LP_CATCHER_SHADOW, 0u, c);
            lp_scatter_catcher();
            if first {
                out.alpha = 1.0 - mirror_f * (1.0 - refl);
                first = false;
            }
            tp = tp * mirror_w * refl;
            camera_chain = false;
            primary = false;
            prev_delta = true;
            arrive_direct = true;
            direct = true;
            bounces += 1u;
            vertex += 1u;
        }
        var med_vertex = false;
        var med_g = 0.0;
        var med_dist = 0.0;
        if USE_MEDIA {
            if med_exiting {
                med_exiting = false;
                let w = med_walk(&med);
                if w != NONE {
                    med_remove(&med, med.items[w].x);
                }
            }
            let w = med_walk(&med);
            if w != NONE {
                let wc = med_coeffs(med.items[w]);
                let len = select(f32_inf(), h.t * length3(ray.dir), hit_geo);
                if walk_steps == 0u {
                    walk = med_flight(tp, med_draw(sp, &med_draws));
                }
                let flown = med_flight_distance(&walk, wc, med_draw(sp, &med_draws));
                let scatters = !hit_geo || flown < len;
                if !med_flight_advance(&walk, wc, select(len, flown, scatters), scatters) {
                    break;
                }
                tp = walk.entry * walk.gain;
                if !finite_v3(tp) || is_black3(tp) {
                    break;
                }
                if scatters {
                    walk_steps += 1u;
                    if walk_steps > frame.walk_steps || is_inf_pos(flown) {
                        break;
                    }
                    let left = max_element3(tp) / max_element3(walk.entry);
                    if left < WALK_ROULETTE {
                        let keep = left / WALK_ROULETTE;
                        if med_draw(sp, &med_draws) >= keep {
                            break;
                        }
                        walk.gain *= 1.0 / keep;
                        tp = walk.entry * walk.gain;
                    }
                    let d = normalize_or(ray.dir, vec3<f32>(0.0));
                    let u0 = med_draw(sp, &med_draws);
                    let u1 = med_draw(sp, &med_draws);
                    let ps = hg_sample(d, wc.g, vec2<f32>(u0, u1));
                    ray = TraceRay(ray.origin + d * flown, 0.0, ps.xyz, f32_inf());
                    mask = M_TRANSMISSION;
                    continue;
                }
                med_exiting = true;
            }
            let c = med_current(&med);
            if c.ok && !med_exiting {
                let len = select(f32_inf(), h.t * length3(ray.dir), hit_geo);
                let sg = medium_segment(c, len, tp, sp, &med_draws);
                tp *= sg.weight;
                if !finite_v3(tp) || is_black3(tp) {
                    break;
                }
                if sg.scatter {
                    if bounces >= frame.max_bounces {
                        break;
                    }
                    med_vertex = true;
                    med_g = c.g;
                    med_dist = sg.distance;
                }
            }
        }
        let t_geo = select(f32_inf(), h.t, hit_geo);
        var t_ground = f32_inf();
        if camera_chain && !med_vertex {
            t_ground = ground_distance(ray, t_geo);
        }
        let t_near = min(t_geo, t_ground);

        if USE_LAMPS && !med_vertex {
            let lamps = lamp_count();
            for (var i = 0u; i < lamps; i += 1u) {
                if !lamp_visible(lights[i].flags, primary, camera_chain) {
                    continue;
                }
                if lt_present() && origin_inst != NONE && !lt_lights(lt_lamp(i), origin_inst) {
                    continue;
                }
                let lh = lamp_intersect(i, ray, t_near);
                if lh.hit {
                    var w = 1.0;
                    if !prev_delta {
                        w = power_heuristic(1.0, prev_pdf, 1.0, lights[i].prob * lh.pdf);
                    }
                    let c = add_light(&l, tp * spectral_lamp(i, lh.radiance) * w, arrive_direct, rr_scale);
                    lp_put(LP_EMISSION, 0u, c);
                }
            }
        }

        let catcher = !is_inf_pos(t_ground);
        if !catcher && !hit_geo && !med_vertex {
            if camera_chain {
                let bg = background(ray.origin, normalize_or(ray.dir, vec3<f32>(0.0)), primary, primary, film_pos);
                if bg.w > 0.0 && first {
                    out.alpha = 1.0;
                }
                let c = add_light(&l, tp * spectral_emitted(bg.xyz), true, rr_scale);
                lp_put(LP_ENVIRONMENT, 0u, c);
            } else if !env_is_black() || extras {
                let d = normalize_or(ray.dir, vec3<f32>(0.0));
                var le = env_eval(d);
                if extras {
                    le = env_radiance(ray.origin, d);
                }
                le = spectral_emitted(le);
                var w = 1.0;
                if !prev_delta {
                    w = power_heuristic(1.0, prev_pdf, 1.0, frame.env_prob * env_pdf(d));
                }
                let c = add_light(&l, tp * le * w, arrive_direct, rr_scale);
                lp_put(LP_ENVIRONMENT, 0u, c);
            }
            break;
        }

        let at_first = first;
        let dir = normalize_or(ray.dir, vec3<f32>(0.0));
        let wo = -dir;
        let seg = select(select(h.t, t_ground, catcher) * length3(ray.dir), med_dist, med_vertex);
        let footprint = abs(cone.x + cone.y * seg) / maxf(abs(dot3(h.ng, dir)), CONE_MIN_COS);
        var p: vec3<f32>;
        var ng = UP;
        var ns = UP;
        var m: BsdfInputs;
        var m_rgb: BsdfInputs;
        var eta = 1.5;
        var b = vec3<f32>(0.0);
        var film = vec3<f32>(0.0);
        var channel = NONE;
        var med_flags = 0u;
        var closure = CL_SURFACE;
        var is_fibre = false;
        var fib: FibreInfo;
        var fbsdf: FibreBsdf;
        if catcher {
            p = ray.origin + ray.dir * t_ground;
            p = vec3<f32>(p.x, frame.ground_height, p.z);
            b = spectral_emitted(background(ray.origin, dir, primary, primary, film_pos).xyz);
            m = bsdf_inputs(frame.ground_material);
            if first {
                out.albedo = vec3<f32>(1.0);
                out.normal = UP;
                out.depth = passed + t_ground * length3(ray.dir);
                out.hit = true;
                pass_capture(sp, out.depth, p, UP, m.specular_roughness, h, false);
            }
        } else if med_vertex {
            p = ray.origin + dir * med_dist;
        } else {
            ng = h.ng;
            let cap = USE_CUTAWAYS && cut_is_cap(h.slot);
            if USE_FIBRES && fibre_is_slot(h.slot) {
                fib = fibre_info(h);
                if !fib.ok {
                    break;
                }
                is_fibre = true;
            }
            if cap {
                p = ray.origin + ray.dir * h.t;
            } else if is_fibre {
                p = fib.p;
            } else {
                p = hit_point(h.instance, h.slot, h.u, h.v);
            }
            if USE_MEDIA && !med_exiting && !cap {
                let mi = instances[h.instance].material;
                let mr = materials[mi];
                if (mr.medium_flags & MED_NESTS) != 0u && med_is_false_hit(&med, h.instance, mr.medium_priority) {
                    med_cross(&med, h.instance, mi, dot3(dir, ng) < 0.0);
                    med_skips += 1u;
                    if med_skips > MAX_PASS_THROUGH {
                        break;
                    }
                    if first {
                        passed += h.t * length3(ray.dir);
                    }
                    ray = ray_spawn(p, ng, dir);
                    vertex += 1u;
                    continue;
                }
            }
            if cap || is_fibre {
                ns = ng;
            } else {
                let sn = shading_normal(h.instance, h.slot, h.u, h.v);
                ns = select(ng, sn.v, sn.ok);
            }
            let ns0 = ns;
            if cap {
                m = cap_shade_inputs(h, p, &ns, footprint);
            } else if is_fibre {
                if fib.root != NONE {
                    m = shade_inputs(h.instance, fib.root, fib.b1, fib.b2, p, ng, &ns, footprint);
                } else {
                    m = instance_inputs(h.instance);
                }
            } else {
                m = shade_inputs(h.instance, h.slot, h.u, h.v, p, ng, &ns, footprint);
            }
            if any(ns != ns0) {
                ns = clamp_bent_normal(ns, ng, wo);
            }
            if USE_EDGES && !is_fibre {
                let rounded = round_edges(sp, vertex, h, p, ng, ns0, ns);
                if rounded.ok {
                    ns = clamp_bent_normal(rounded.v, ng, wo);
                }
            }
            if regularize {
                m = bsdf_regularized(m, frame.roughness_floor);
            }
            if first {
                out.alpha = 1.0;
                out.hit = true;
                out.depth = passed + h.t * length3(ray.dir);
                out.normal = select(ns, -ns, dot3(ns, wo) < 0.0);
            }
            if m.opacity < 1.0 {
                let u = sampler_1d(sp, bounce_dim(vertex, BOUNCE_SPARE));
                if u >= m.opacity {
                    passes += 1u;
                    if passes > MAX_PASS_THROUGH {
                        break;
                    }
                    if first {
                        out.alpha = 0.0;
                        out.hit = false;
                        passed += h.t * length3(ray.dir);
                    }
                    ray = ray_spawn(p, ng, dir);
                    vertex += 1u;
                    continue;
                }
            }
            eta = m.eta;
            m_rgb = m;
            spectral_inputs(h.instance, &m);
            let optics = materials[instances[h.instance].material];
            if optics.dispersion > 0.0 && m.transmission_weight > 0.0 && m.thin_walled == 0u {
                if wl_on {
                    channel = 0u;
                    m.specular_ior = clamp(spectral_ior(m.specular_ior, optics.dispersion), 1.0, 4.0);
                } else {
                    channel = dispersion_channel(sampler_1d(sp, DIM_WAVELENGTH));
                    m.specular_ior = clamp(dispersion_ior(m.specular_ior, optics.dispersion, channel), 1.0, 4.0);
                }
                eta = m.specular_ior;
            }
            if USE_MEDIA {
                med_flags = optics.medium_flags;
                if (med_flags & MED_INTERIOR) != 0u {
                    m.transmission_color = vec3<f32>(1.0);
                }
                if (med_flags & MED_NESTS) != 0u {
                    let n = med_exterior_ior(&med, h.instance);
                    if n > 0.0 {
                        eta /= n;
                    }
                }
                if med_exiting {
                    med_exiting = false;
                    let w = med_walk(&med);
                    if w != NONE {
                        med_remove(&med, med.items[w].x);
                    }
                    closure = CL_EXIT;
                } else if !is_fibre && (med_flags & MED_SSS) != 0u && m.thin_walled == 0u && med_draw(sp, &med_draws) < optics.sss_weight {
                    closure = CL_SSS;
                }
            }
            if is_fibre && closure == CL_SURFACE {
                closure = CL_FIBRE;
                var fc = m.base_color;
                if fib.has_own {
                    fc = fib.own;
                } else if fib.has_colour {
                    fc = fib.colour;
                }
                fbsdf = fibre_new(fc, fib.roughness, fib.radial, fib.tangent, fib.normal);
            }
            film = vec3<f32>(optics.film_weight, optics.film_thickness, optics.film_ior);
        }
        cone.x += cone.y * seg;
        var bsdf: Bsdf;
        var ctx: BsdfCtx;
        var sss_entry = vec3<f32>(0.0);
        var sss_p = 0.0;
        var sss_ng = UP;
        if !med_vertex {
            var mb = m;
            var eb = eta;
            var fb = make_shading_frame(ns, ng);
            var wb = wo;
            if USE_MEDIA && closure == CL_EXIT {
                let n = select(-ng, ng, dot3(dir, ng) > 0.0);
                mb = exit_inputs();
                eb = 1.0;
                film = vec3<f32>(0.0);
                fb = make_shading_frame(n, n);
                wb = n;
            } else if USE_MEDIA && closure == CL_SSS {
                mb.base_metalness = 0.0;
                mb.base_weight = 0.0;
            }
            bsdf = bsdf_new(mb, fb, eb);
            bsdf_add_film(&bsdf, mb, eb, film.x, film.y, film.z);
            ctx = bsdf_prepare(bsdf, wb);
            if USE_MEDIA && closure == CL_SSS {
                if ctx.ok {
                    sss_entry = non_negative3(ctx.w[L_DIFFUSE] * eon_albedo(vec3<f32>(1.0), bsdf.sigma, ctx.wo.z));
                }
                let le = luminance(sss_entry);
                let ls_ = luminance(bsdf_albedo_ctx(&ctx));
                if le > 0.0 && finite_f32(le + ls_) {
                    sss_p = le / (le + ls_);
                }
                let gn = normalize_or(ng, vec3<f32>(0.0, 0.0, 1.0));
                sss_ng = select(gn, -gn, dot3(gn, wo) < 0.0);
            }
        }
        if !catcher && !med_vertex {
            if first {
                if USE_SPECTRAL && wl_on {
                    var ri = m_rgb;
                    ri.specular_ior = m.specular_ior;
                    var rb = bsdf_new(ri, make_shading_frame(ns, ng), eta);
                    bsdf_add_film(&rb, ri, eta, film.x, film.y, film.z);
                    var rc = bsdf_prepare(rb, wo);
                    out.albedo = bsdf_albedo_ctx(&rc);
                } else if closure == CL_FIBRE {
                    out.albedo = fbsdf.colour;
                } else {
                    out.albedo = bsdf_albedo_ctx(&ctx);
                }
                if USE_MEDIA && closure == CL_SSS {
                    out.albedo += sss_entry;
                }
                first = false;
                var ph = h;
                if is_fibre && fib.root != NONE {
                    ph.slot = fib.root;
                    ph.u = fib.b1;
                    ph.v = fib.b2;
                }
                pass_capture(sp, passed + h.t * length3(ray.dir), p,select(ng, -ng, dot3(ng, wo) < 0.0), m.specular_roughness, ph, true);
            }
            let e = bsdf_emitted_ctx(bsdf, &ctx);
            if !is_black3(e) && closure != CL_FIBRE {
                var w = 1.0;
                let k = emissive_index(h.instance, h.slot);
                if k != NONE && !prev_delta {
                    let dist = length3(p - ray.origin);
                    w = power_heuristic(1.0, prev_pdf, 1.0, emissive_pdf(k, emissive_prob(), dist, dir));
                }
                let c = add_light(&l, tp * e * w, arrive_direct, rr_scale);
                lp_put(LP_EMISSION, 0u, c);
            }
            if bounces >= frame.max_bounces {
                break;
            }
        }

        var choice = LightChoice(CHOICE_NONE, 0u, 0.0);
        var lu = vec2<f32>(0.0);
        if catcher {
            if (USE_LAMPS || has_emissive()) && frame.light_count > 0u {
                choice = light_pick_lamp(sampler_1d(sp, catcher_dim(vertex, 0u)));
                lu = sampler_2d(sp, catcher_dim(vertex, 1u));
            }
        } else if med_vertex {
            choice = light_pick(sampler_1d(sp, bounce_dim(vertex, BOUNCE_LIGHT_SELECT)));
            lu = sampler_2d(sp, bounce_dim(vertex, BOUNCE_LIGHT));
        } else if closure == CL_FIBRE || !bsdf_built_delta_only(bsdf) {
            choice = light_pick(sampler_1d(sp, bounce_dim(vertex, BOUNCE_LIGHT_SELECT)));
            lu = sampler_2d(sp, bounce_dim(vertex, BOUNCE_LIGHT));
            if lt_present() && choice.kind == CHOICE_LAMP && !lt_lights(lt_lamp(choice.index), h.instance) {
                choice.kind = CHOICE_NONE;
            }
        }
        var ls = no_light();
        if choice.kind == CHOICE_ENV && extras {
            let es = env_sample_from(p, lu, true);
            ls = LightSample(es.wi, es.pdf, es.radiance, false, vec3<f32>(0.0), false, true, es.valid);
        } else if choice.kind != CHOICE_NONE {
            ls = sample_light(choice, p, lu);
        }

        var shadow_rays: array<TraceRay, 2>;
        var shadow_value: array<vec3<f32>, 2>;
        var shadow_link = array<u32, 2>(NONE, NONE);
        var lamp_link = NONE;
        if lt_present() && choice.kind == CHOICE_LAMP {
            let e = lt_lamp(choice.index);
            if (e.flags & LT_CAST) != 0u {
                lamp_link = e.shadow;
            }
        }
        var shadows = 0u;
        var total = 0.0;
        var lit = 0.0;
        if catcher {
            if !env_is_black() {
                let es = env_sample_from(p, sampler_2d(sp, bounce_dim(vertex, BOUNCE_LIGHT)), extras);
                if es.valid && es.wi.y > 0.0 && es.pdf > 0.0 {
                    let c = luminance(es.radiance) * es.wi.y / es.pdf;
                    if finite_f32(c) && c > 0.0 {
                        total += c;
                        shadow_rays[shadows] = ray_spawn(p, UP, es.wi);
                        shadow_value[shadows] = vec3<f32>(c);
                        shadows += 1u;
                    }
                }
            }
            if ls.valid && ls.wi.y > 0.0 && ls.pdf > 0.0 {
                let c = luminance(ls.radiance) * ls.wi.y / (ls.pdf * choice.prob);
                if finite_f32(c) && c > 0.0 {
                    total += c;
                    if ls.shadows {
                        shadow_rays[shadows] = shadow_ray(p, UP, ls.wi, ls.aim, ls.has_aim);
                        shadow_value[shadows] = vec3<f32>(c);
                        shadow_link[shadows] = lamp_link;
                        shadows += 1u;
                    } else {
                        lit += c;
                    }
                }
            }
        } else if med_vertex {
            let pdf_l = ls.pdf * choice.prob;
            if choice.kind != CHOICE_NONE && ls.valid && pdf_l > 0.0 && finite_f32(pdf_l) && !is_black3(ls.radiance) {
                let phase = hg_eval(dot3(dir, ls.wi), med_g);
                if !nan_f32(phase) && phase > 0.0 {
                    var w = 1.0;
                    if !ls.delta {
                        w = power_heuristic(1.0, pdf_l, 1.0, phase);
                    }
                    shadow_rays[0] = shadow_ray(p, ls.wi, ls.wi, ls.aim, ls.has_aim);
                    shadow_value[0] = tp * spectral_light(choice, ls.radiance) * (phase * w / pdf_l);
                    shadow_link[0] = lamp_link;
                    shadows = 1u;
                }
            }
        } else if choice.kind != CHOICE_NONE {
            let pdf_l = ls.pdf * choice.prob;
            if ls.valid && pdf_l > 0.0 && !is_black3(ls.radiance) {
                ls.radiance = spectral_light(choice, ls.radiance);
                var ev: BsdfEval;
                if closure == CL_FIBRE {
                    ev = fibre_eval(fbsdf, wo, ls.wi);
                } else {
                    ev = bsdf_eval_ctx(bsdf, &ctx, ls.wi);
                }
                var ev_pdf = ev.pdf;
                if USE_MEDIA && closure == CL_SSS {
                    ev_pdf *= 1.0 - sss_p;
                }
                var f = ev.value;
                if channel != NONE && !hero && dot3(ls.wi, ng) * dot3(wo, ng) < 0.0 {
                    var one = vec3<f32>(0.0);
                    one[channel] = 3.0;
                    f *= one;
                }
                if !is_black3(f) {
                    var w = 1.0;
                    if !ls.delta {
                        w = power_heuristic(1.0, pdf_l, 1.0, ev_pdf);
                    }
                    let c = tp * f * ls.radiance * (w / pdf_l);
                    if ls.shadows {
                        shadow_rays[0] = shadow_ray(p, ng, ls.wi, ls.aim, ls.has_aim);
                        shadow_value[0] = c;
                        shadow_link[0] = lamp_link;
                        shadows = 1u;
                    } else {
                        let ca = add_light(&l, c, direct, rr_scale);
                        lp_put(0u, 1u, ca);
                    }
                }
            }
        }
        for (var k = 0u; k < shadows; k += 1u) {
            if USE_MEDIA && med_vertex {
                let tr = medium_shadow(shadow_rays[k], shadow_link[k], ls.shadows, med);
                if !is_black3(tr) {
                    let ca = add_light(&l, shadow_value[k] * tr, direct, rr_scale);
                    lp_put(0u, 1u, ca);
                }
                continue;
            }
            var blocked = false;
            if lt_present() && shadow_link[k] != NONE {
                blocked = trace_occluded_linked(shadow_rays[k], shadow_link[k]);
            } else {
                blocked = trace_occluded_counted(shadow_rays[k], M_SHADOW);
            }
            if !blocked {
                if catcher {
                    lit += shadow_value[k].x;
                } else {
                    let ca = add_light(&l, shadow_value[k], direct, rr_scale);
                    lp_put(0u, 1u, ca);
                }
            } else if !catcher && !med_vertex && at_first {
                pass_shadow = 1.0;
            }
        }

        let refl = frame.ground_reflection;
        var bs = bsdf_no_sample();
        var entered = false;
        if med_vertex {
            let ps = hg_sample(dir, med_g, sampler_2d(sp, bounce_dim(vertex, BOUNCE_BSDF)));
            bs = BsdfSample(ps.xyz, vec3<f32>(1.0), ps.w, LOBE_DIFFUSE | LOBE_REFLECTION, 1.0, 1u);
        } else if !catcher || refl > 0.0 {
            var ul = sampler_1d(sp, bounce_dim(vertex, BOUNCE_LOBE));
            let ub = sampler_2d(sp, bounce_dim(vertex, BOUNCE_BSDF));
            if USE_MEDIA && closure == CL_SSS && ul < sss_p {
                let local = cosine_hemisphere(ub);
                let pdf = sss_p * local.z * INV_PI;
                if !nan_f32(pdf) && pdf > 0.0 {
                    let wi = -normalize_or(to_world(frame_from_normal(sss_ng), local), sss_ng);
                    bs = BsdfSample(wi, sss_entry * (1.0 / sss_p), pdf, LOBE_DIFFUSE | LOBE_TRANSMISSION, 1.0, 1u);
                    entered = true;
                }
            } else {
                if USE_MEDIA && closure == CL_SSS {
                    ul = clamp((ul - sss_p) / (1.0 - sss_p), 0.0, ONE_MINUS_EPSILON);
                }
                if closure == CL_FIBRE {
                    bs = fibre_sample(fbsdf, wo, ul, ub);
                } else {
                    bs = bsdf_sample_ctx(bsdf, &ctx, ul, ub);
                }
                if USE_MEDIA && closure == CL_SSS && bs.valid != 0u {
                    bs.weight *= 1.0 / (1.0 - sss_p);
                    bs.pdf *= 1.0 - sss_p;
                }
            }
        }
        if catcher {
            var f = 1.0;
            if total > 0.0 {
                f = clamp(lit / total, 0.0, 1.0);
            }
            if at_first {
                pass_shadow = 1.0 - f;
            }
            if bs.valid != 0u {
                cone.y += cone_widening(bs.flags, m);
                mirror = true;
                mirror_b = b;
                mirror_f = f;
                mirror_w = bs.weight;
                ray = ray_spawn(p, UP, bs.wi);
                origin_inst = NONE;
                mask = M_GLOSSY;
                continue;
            }
            let c = add_light(&l, tp * b * f, true, rr_scale);
            lp_put(LP_CATCHER_SHADOW, 0u, c);
            if first {
                out.alpha = 1.0 - f;
            }
            break;
        }
        lp_scatter(bs.valid != 0u, bs.flags);
        if bs.valid == 0u {
            break;
        }
        let is_trans = (bs.flags & LOBE_TRANSMISSION) != 0u;
        let spec = (bs.flags & LOBE_DELTA) != 0u;
        let diffuse = (bs.flags & LOBE_DIFFUSE) != 0u;
        if USE_MEDIA && entered {
            med_enter_walk(&med, h.instance, instances[h.instance].material);
            walk_steps = 0u;
        } else if USE_MEDIA && !med_vertex && is_trans && (med_flags & (MED_INTERIOR | MED_NESTS)) != 0u {
            med_cross(&med, h.instance, instances[h.instance].material, dot3(wo, ng) > 0.0);
        }
        var keep = false;
        let keep_delta = prev_delta;
        let keep_pdf = prev_pdf;
        if USE_MEDIA {
            keep = !med_vertex && med_scattered && is_trans && spec && (med_flags & MED_NULL) != 0u;
            med_scattered = med_vertex || keep;
        }
        if is_trans {
            trans += 1u;
            if trans > frame.max_transmission {
                break;
            }
            if finite_f32(bs.eta) && bs.eta > 0.0 {
                eta_scale *= bs.eta * bs.eta;
            }
        } else {
            bounces += 1u;
        }
        tp *= bs.weight;
        if channel != NONE && is_trans && !hero {
            var one = vec3<f32>(0.0);
            one[channel] = 3.0;
            tp *= one;
            hero = true;
        }
        if !finite_v3(tp) || is_black3(tp) {
            break;
        }
        arrive_direct = direct;
        direct = direct && spec;
        camera_chain = camera_chain && spec;
        prev_delta = spec;
        prev_pdf = bs.pdf;
        if keep {
            prev_delta = keep_delta;
            prev_pdf = keep_pdf;
        }
        cone.y += cone_widening(bs.flags, m);
        if diffuse {
            regularize = true;
        }
        if is_trans {
            mask = M_TRANSMISSION;
        } else if diffuse {
            mask = M_DIFFUSE;
        } else {
            mask = M_GLOSSY;
        }
        if bounces + trans >= frame.roulette_start {
            let q = minf(max_element3(tp) * eta_scale, ROULETTE_MAX_Q);
            if nan_f32(q) || q <= 0.0 || sampler_1d(sp, bounce_dim(vertex, BOUNCE_ROULETTE)) >= q {
                break;
            }
            tp /= q;
            rr_scale /= q;
        }
        if med_vertex {
            ray = TraceRay(p, 0.0, bs.wi, f32_inf());
            origin_inst = NONE;
        } else {
            ray = ray_spawn(p, ng, bs.wi);
            origin_inst = h.instance;
        }
        primary = false;
        vertex += 1u;
    }

    l = spectral_film(l);
    if finite_v3(l) {
        out.radiance = l;
    }
    return out;
}
