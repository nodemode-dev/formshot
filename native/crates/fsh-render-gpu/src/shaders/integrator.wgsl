#include "bindings.wgsl"
#include "math.wgsl"
#include "sampler.wgsl"
#include "camera.wgsl"
#include "lights.wgsl"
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
}

fn background(d: vec3<f32>, from_camera: bool) -> vec3<f32> {
    if frame.background == BG_COLOUR {
        return frame.background_colour;
    }
    if frame.background == BG_TRANSPARENT && from_camera {
        return vec3<f32>(0.0);
    }
    return env_eval(d);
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

fn centre_instance(x: u32, y: u32) -> u32 {
    let ray = camera_ray(f32(x) + 0.5, f32(y) + 0.5, vec2<f32>(0.5, 0.5));
    let h = trace_closest_counted(ray, M_CAMERA);
    if h.instance == NONE {
        return NONE;
    }
    if ground_distance(ray, h.t) != f32_inf() {
        return NONE;
    }
    return h.instance;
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

fn path_sample(x: u32, y: u32, pixel: u32, sample: u32) -> SampleOut {
    let sp = sampler_new(pixel, sample, frame.seed);
    let jit = filter_offset(sampler_2d(sp, DIM_PIXEL));
    var ray = camera_ray(f32(x) + 0.5 + jit.x, f32(y) + 0.5 + jit.y, sampler_2d(sp, DIM_LENS));
    var out = SampleOut(vec3<f32>(0.0), 0.0, vec3<f32>(0.0), 0.0, vec3<f32>(0.0), false);
    var l = vec3<f32>(0.0);
    var tp = vec3<f32>(1.0);
    var mask = M_CAMERA;
    var vertex = 0u;
    var bounces = 0u;
    var trans = 0u;
    var camera_chain = true;
    var direct = true;
    var arrive_direct = true;
    var prev_delta = true;
    var prev_pdf = 0.0;
    var rr_scale = 1.0;
    var eta_scale = 1.0;
    var regularize = false;
    var first = true;
    var passes = 0u;
    var pending = false;
    var pending_hit = trace_miss();

    loop {
        var h: TraceHit;
        if pending {
            h = pending_hit;
            pending = false;
        } else {
            h = trace_closest_counted(ray, mask);
        }
        let hit_geo = h.instance != NONE;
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

        if t_ground != f32_inf() {
            var p = ray.origin + ray.dir * t_ground;
            p = vec3<f32>(p.x, frame.ground_height, p.z);
            let d = normalize_or(ray.dir, vec3<f32>(0.0));
            let b = background(d, vertex == 0u);
            let f = catcher_ratio(sp, vertex, p);
            if first {
                out.albedo = vec3<f32>(1.0);
                out.normal = UP;
                out.depth = t_ground * length3(ray.dir);
                out.hit = true;
            }
            let refl = frame.ground_reflection;
            if refl > 0.0 {
                let gm = bsdf_inputs(frame.ground_material);
                let bs = bsdf_sample(gm, make_shading_frame(UP, UP), 1.5, -d, sampler_1d(sp, bounce_dim(vertex, BOUNCE_LOBE)),
                    sampler_2d(sp, bounce_dim(vertex, BOUNCE_BSDF)));
                if bs.valid != 0u {
                    let r2 = ray_spawn(p, UP, bs.wi);
                    let h2 = trace_closest_counted(r2, M_GLOSSY);
                    if h2.instance != NONE {
                        add_light(&l, tp * b * (f * (1.0 - refl)), true, rr_scale);
                        if first {
                            out.alpha = 1.0 - f * (1.0 - refl);
                            first = false;
                        }
                        tp = tp * bs.weight * refl;
                        ray = r2;
                        pending = true;
                        pending_hit = h2;
                        camera_chain = false;
                        prev_delta = true;
                        arrive_direct = true;
                        direct = true;
                        mask = M_GLOSSY;
                        bounces += 1u;
                        vertex += 1u;
                        continue;
                    }
                }
            }
            add_light(&l, tp * b * f, true, rr_scale);
            if first {
                out.alpha = 1.0 - f;
            }
            break;
        }

        if !hit_geo {
            if camera_chain {
                add_light(&l, tp * background(normalize_or(ray.dir, vec3<f32>(0.0)), vertex == 0u), true, rr_scale);
            } else if !env_is_black() {
                let d = normalize_or(ray.dir, vec3<f32>(0.0));
                let le = env_eval(d);
                var w = 1.0;
                if !prev_delta {
                    w = power_heuristic(1.0, prev_pdf, 1.0, frame.env_prob * env_pdf(d));
                }
                add_light(&l, tp * le * w, arrive_direct, rr_scale);
            }
            break;
        }

        let p = hit_point(h.instance, h.slot, h.u, h.v);
        let ng = h.ng;
        let sn = shading_normal(h.instance, h.slot, h.u, h.v);
        let ns = select(ng, sn.v, sn.ok);
        var m = instance_inputs(h.instance);
        if regularize {
            m = bsdf_regularized(m, frame.roughness_floor);
        }
        let dir = normalize_or(ray.dir, vec3<f32>(0.0));
        let wo = -dir;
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
        let bsdf = bsdf_new(m, make_shading_frame(ns, ng), instance_eta(h.instance));
        var ctx = bsdf_prepare(bsdf, wo);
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

        if !bsdf_built_delta_only(bsdf) {
            let choice = light_pick(sampler_1d(sp, bounce_dim(vertex, BOUNCE_LIGHT_SELECT)));
            if choice.kind != CHOICE_NONE {
                let ls = sample_light(choice, p, sampler_2d(sp, bounce_dim(vertex, BOUNCE_LIGHT)));
                let pdf_l = ls.pdf * choice.prob;
                if ls.valid && pdf_l > 0.0 && !is_black3(ls.radiance) {
                    let ev = bsdf_eval_ctx(bsdf, &ctx, ls.wi);
                    if !is_black3(ev.value) {
                        var visible = true;
                        if ls.shadows {
                            var sr = ray_spawn(p, ng, ls.wi);
                            if ls.has_aim {
                                sr = ray_spawn_to(p, ng, ls.aim);
                            }
                            visible = !trace_occluded_counted(sr, M_SHADOW);
                        }
                        if visible {
                            var w = 1.0;
                            if !ls.delta {
                                w = power_heuristic(1.0, pdf_l, 1.0, ev.pdf);
                            }
                            add_light(&l, tp * ev.value * ls.radiance * (w / pdf_l), direct, rr_scale);
                        }
                    }
                }
            }
        }

        let bs = bsdf_sample_ctx(bsdf, &ctx, sampler_1d(sp, bounce_dim(vertex, BOUNCE_LOBE)), sampler_2d(sp, bounce_dim(vertex, BOUNCE_BSDF)));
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
        if !finite_v3(tp) || is_black3(tp) {
            break;
        }
        arrive_direct = direct;
        direct = direct && spec;
        camera_chain = camera_chain && spec;
        prev_delta = spec;
        prev_pdf = bs.pdf;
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
        vertex += 1u;
    }

    if finite_v3(l) {
        out.radiance = l;
    }
    return out;
}
