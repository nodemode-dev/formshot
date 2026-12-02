#include "bindings.wgsl"
#include "math.wgsl"
#include "sampler.wgsl"
#include "lights.wgsl"

const CATCHER_DIM_BASE: u32 = 64u;
const CATCHER_DIMS_PER_VERTEX: u32 = 4u;

fn catcher_dim(vertex: u32, offset: u32) -> u32 {
    return CATCHER_DIM_BASE + vertex * CATCHER_DIMS_PER_VERTEX + offset;
}

fn catcher_ratio(sp: PixelSampler, vertex: u32, p: vec3<f32>) -> f32 {
    let up = vec3<f32>(0.0, 1.0, 0.0);
    var lit = 0.0;
    var total = 0.0;
    if !env_is_black() {
        let es = env_sample(sampler_2d(sp, bounce_dim(vertex, BOUNCE_LIGHT)));
        if es.valid {
            let cs = es.wi.y;
            if cs > 0.0 && es.pdf > 0.0 {
                let c = luminance(es.radiance) * cs / es.pdf;
                if finite_f32(c) && c > 0.0 {
                    total += c;
                    if !trace_occluded_counted(ray_spawn(p, up, es.wi), M_SHADOW) {
                        lit += c;
                    }
                }
            }
        }
    }
    if (USE_LAMPS || has_emissive()) && frame.light_count > 0u {
        let choice = light_pick_lamp(sampler_1d(sp, catcher_dim(vertex, 0u)));
        if choice.kind != CHOICE_NONE {
            let ls = sample_light(choice, p, sampler_2d(sp, catcher_dim(vertex, 1u)));
            if ls.valid {
                let cs = ls.wi.y;
                if cs > 0.0 && ls.pdf > 0.0 {
                    let c = luminance(ls.radiance) * cs / (ls.pdf * choice.prob);
                    if finite_f32(c) && c > 0.0 {
                        total += c;
                        var visible = true;
                        if ls.shadows {
                            var r = ray_spawn(p, up, ls.wi);
                            if ls.has_aim {
                                r = ray_spawn_to(p, up, ls.aim);
                            }
                            visible = !trace_occluded_counted(r, M_SHADOW);
                        }
                        if visible {
                            lit += c;
                        }
                    }
                }
            }
        }
    }
    if total > 0.0 {
        return clamp(lit / total, 0.0, 1.0);
    }
    return 1.0;
}
