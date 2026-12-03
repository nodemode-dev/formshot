#include "bindings.wgsl"
#include "math.wgsl"
#include "sampler.wgsl"
#include "camera.wgsl"
#include "lights.wgsl"
#include "env_extras.wgsl"
#include "catcher.wgsl"
#include "features.wgsl"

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

fn add_light(l: ptr<function, vec3<f32>>, c0: vec3<f32>, direct: bool, rr_scale: f32) {
    if !finite_v3(c0) {
        return;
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

fn lamp_visible(flags: u32, vertex: u32, camera_chain: bool) -> bool {
    if vertex == 0u {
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
    var mirror = false;
    var mirror_b = vec3<f32>(0.0);
    var mirror_f = 0.0;
    var mirror_w = vec3<f32>(0.0);
    var cone = camera_cone();
    var hero = false;
    var origin_inst = NONE;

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
                add_light(&l, tp * mirror_b * mirror_f, true, rr_scale);
                if first {
                    out.alpha = 1.0 - mirror_f;
                }
                break;
            }
            add_light(&l, tp * mirror_b * (mirror_f * (1.0 - refl)), true, rr_scale);
            if first {
                out.alpha = 1.0 - mirror_f * (1.0 - refl);
                first = false;
            }
            tp = tp * mirror_w * refl;
            camera_chain = false;
            prev_delta = true;
            arrive_direct = true;
            direct = true;
            bounces += 1u;
            vertex += 1u;
        }
        let t_geo = select(f32_inf(), h.t, hit_geo);
        var t_ground = f32_inf();
        if camera_chain {
            t_ground = ground_distance(ray, t_geo);
        }
        let t_near = min(t_geo, t_ground);

        if USE_LAMPS {
            let lamps = lamp_count();
            for (var i = 0u; i < lamps; i += 1u) {
                if !lamp_visible(lights[i].flags, vertex, camera_chain) {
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
                    add_light(&l, tp * lh.radiance * w, arrive_direct, rr_scale);
                }
            }
        }

        let catcher = !is_inf_pos(t_ground);
        if !catcher && !hit_geo {
            if camera_chain {
                let bg = background(ray.origin, normalize_or(ray.dir, vec3<f32>(0.0)), vertex == 0u, primary, film_pos);
                if bg.w > 0.0 && first {
                    out.alpha = 1.0;
                }
                add_light(&l, tp * bg.xyz, true, rr_scale);
            } else if !env_is_black() || extras {
                let d = normalize_or(ray.dir, vec3<f32>(0.0));
                var le = env_eval(d);
                if extras {
                    le = env_radiance(ray.origin, d);
                }
                var w = 1.0;
                if !prev_delta {
                    w = power_heuristic(1.0, prev_pdf, 1.0, frame.env_prob * env_pdf(d));
                }
                add_light(&l, tp * le * w, arrive_direct, rr_scale);
            }
            break;
        }

        let dir = normalize_or(ray.dir, vec3<f32>(0.0));
        let wo = -dir;
        let seg = select(h.t, t_ground, catcher) * length3(ray.dir);
        let footprint = abs(cone.x + cone.y * seg) / maxf(abs(dot3(h.ng, dir)), CONE_MIN_COS);
        cone.x += cone.y * seg;
        var p: vec3<f32>;
        var ng = UP;
        var ns = UP;
        var m: BsdfInputs;
        var eta = 1.5;
        var b = vec3<f32>(0.0);
        var film = vec3<f32>(0.0);
        var channel = NONE;
        if catcher {
            p = ray.origin + ray.dir * t_ground;
            p = vec3<f32>(p.x, frame.ground_height, p.z);
            b = background(ray.origin, dir, vertex == 0u, primary, film_pos).xyz;
            m = bsdf_inputs(frame.ground_material);
            if first {
                out.albedo = vec3<f32>(1.0);
                out.normal = UP;
                out.depth = t_ground * length3(ray.dir);
                out.hit = true;
            }
        } else {
            p = hit_point(h.instance, h.slot, h.u, h.v);
            ng = h.ng;
            let sn = shading_normal(h.instance, h.slot, h.u, h.v);
            ns = select(ng, sn.v, sn.ok);
            let ns0 = ns;
            m = shade_inputs(h.instance, h.slot, h.u, h.v, p, ng, &ns, footprint);
            if any(ns != ns0) {
                ns = clamp_bent_normal(ns, ng, wo);
            }
            if regularize {
                m = bsdf_regularized(m, frame.roughness_floor);
            }
            if first {
                out.alpha = 1.0;
                out.hit = true;
                out.depth = h.t * length3(ray.dir);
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
                    }
                    ray = ray_spawn(p, ng, dir);
                    vertex += 1u;
                    continue;
                }
            }
            eta = m.eta;
            let optics = materials[instances[h.instance].material];
            if optics.dispersion > 0.0 && m.transmission_weight > 0.0 && m.thin_walled == 0u {
                channel = dispersion_channel(sampler_1d(sp, DIM_WAVELENGTH));
                m.specular_ior = clamp(dispersion_ior(m.specular_ior, optics.dispersion, channel), 1.0, 4.0);
                eta = m.specular_ior;
            }
            film = vec3<f32>(optics.film_weight, optics.film_thickness, optics.film_ior);
        }
        var bsdf = bsdf_new(m, make_shading_frame(ns, ng), eta);
        bsdf_add_film(&bsdf, m, eta, film.x, film.y, film.z);
        var ctx = bsdf_prepare(bsdf, wo);
        if !catcher {
            if first {
                out.albedo = bsdf_albedo_ctx(&ctx);
                first = false;
            }
            let e = bsdf_emitted_ctx(bsdf, &ctx);
            if !is_black3(e) {
                var w = 1.0;
                let k = emissive_index(h.instance, h.slot);
                if k != NONE && !prev_delta {
                    let dist = length3(p - ray.origin);
                    w = power_heuristic(1.0, prev_pdf, 1.0, emissive_pdf(k, emissive_prob(), dist, dir));
                }
                add_light(&l, tp * e * w, arrive_direct, rr_scale);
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
        } else if !bsdf_built_delta_only(bsdf) {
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
        } else if choice.kind != CHOICE_NONE {
            let pdf_l = ls.pdf * choice.prob;
            if ls.valid && pdf_l > 0.0 && !is_black3(ls.radiance) {
                let ev = bsdf_eval_ctx(bsdf, &ctx, ls.wi);
                var f = ev.value;
                if channel != NONE && !hero && dot3(ls.wi, ng) * dot3(wo, ng) < 0.0 {
                    var one = vec3<f32>(0.0);
                    one[channel] = 3.0;
                    f *= one;
                }
                if !is_black3(f) {
                    var w = 1.0;
                    if !ls.delta {
                        w = power_heuristic(1.0, pdf_l, 1.0, ev.pdf);
                    }
                    let c = tp * f * ls.radiance * (w / pdf_l);
                    if ls.shadows {
                        shadow_rays[0] = shadow_ray(p, ng, ls.wi, ls.aim, ls.has_aim);
                        shadow_value[0] = c;
                        shadow_link[0] = lamp_link;
                        shadows = 1u;
                    } else {
                        add_light(&l, c, direct, rr_scale);
                    }
                }
            }
        }
        for (var k = 0u; k < shadows; k += 1u) {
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
                    add_light(&l, shadow_value[k], direct, rr_scale);
                }
            }
        }

        let refl = frame.ground_reflection;
        var bs = bsdf_no_sample();
        if !catcher || refl > 0.0 {
            bs = bsdf_sample_ctx(bsdf, &ctx, sampler_1d(sp, bounce_dim(vertex, BOUNCE_LOBE)), sampler_2d(sp, bounce_dim(vertex, BOUNCE_BSDF)));
        }
        if catcher {
            var f = 1.0;
            if total > 0.0 {
                f = clamp(lit / total, 0.0, 1.0);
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
            add_light(&l, tp * b * f, true, rr_scale);
            if first {
                out.alpha = 1.0 - f;
            }
            break;
        }
        if bs.valid == 0u {
            break;
        }
        let is_trans = (bs.flags & LOBE_TRANSMISSION) != 0u;
        let spec = (bs.flags & LOBE_DELTA) != 0u;
        let diffuse = (bs.flags & LOBE_DIFFUSE) != 0u;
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
        ray = ray_spawn(p, ng, bs.wi);
        origin_inst = h.instance;
        primary = false;
        vertex += 1u;
    }

    if finite_v3(l) {
        out.radiance = l;
    }
    return out;
}
