#include "bindings.wgsl"
#include "sampler.wgsl"

const PLUMBING_PCG_DIM: u32 = 70u;
const SLAB_ROBUST: f32 = 1.00000036;

fn plumbing_ray(fx: f32, fy: f32) -> TraceRay {
    let sx = 2.0 * fx / frame.film_w - 1.0;
    let sy = 1.0 - 2.0 * fy / frame.film_h;
    if frame.cam_projection == PROJ_ORTHOGRAPHIC {
        let o = frame.cam_position + frame.cam_right * (sx * frame.cam_half_w) + frame.cam_up * (sy * frame.cam_half_h);
        return TraceRay(o, 0.0, frame.cam_forward, f32_inf());
    }
    let dn = normalize(vec3<f32>(sx * frame.cam_tan_x, sy * frame.cam_tan_y, -1.0));
    let w = normalize(frame.cam_right * dn.x + frame.cam_up * dn.y - frame.cam_forward * dn.z);
    return TraceRay(frame.cam_position, 0.0, w, f32_inf());
}

fn plumbing_slab(r: TraceRay, n: BvhNode) -> f32 {
    let inv = 1.0 / r.dir;
    let t0 = (n.min - r.origin) * inv;
    let t1 = (n.max - r.origin) * inv;
    let lo = min(t0, t1);
    let hi = max(t0, t1);
    let near = max(max(max(lo.x, lo.y), lo.z), r.tmin);
    let far = min(min(min(hi.x, hi.y), hi.z) * SLAB_ROBUST, r.tmax);
    return select(-1.0, near, near <= far);
}

@compute @workgroup_size(8, 8, 1)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= band.width || gid.y >= band.rows {
        return;
    }
    let x = gid.x;
    let y = band.y0 + gid.y;
    let p = (gid.y * band.width + x) * max(band.pass_stride, 1u);
    let pixel = y * frame.width + x;
    var acc = accum[p];
    for (var s = 0u; s < frame.samples; s += 1u) {
        let sp = sampler_new(pixel, acc.count, frame.seed);
        let j = sampler_2d(sp, DIM_PIXEL);
        let ray = plumbing_ray(f32(x) + j.x, f32(y) + j.y);
        var t = -1.0;
        if frame.top_count > 0u {
            t = plumbing_slab(ray, nodes[0]);
        }
        let hit = t >= 0.0;
        let value = vec3<f32>(select(0.0, 1.0, hit), select(0.0, t, hit), sampler_1d(sp, PLUMBING_PCG_DIM));
        acc.radiance += value;
        let l = luminance(value);
        acc.lum_sq += l * l;
        acc.alpha += select(0.0, 1.0, hit);
        acc.albedo += vec3<f32>(j.x, j.y, sampler_1d(sp, SOBOL_DIMENSIONS - 1u));
        acc.normal += ray.dir;
        if hit {
            acc.depth += t;
            acc.hits += 1u;
        }
        acc.count += 1u;
    }
    accum[p] = acc;
}
