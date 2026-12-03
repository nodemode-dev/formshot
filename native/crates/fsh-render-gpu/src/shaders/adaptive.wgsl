#include "bindings.wgsl"
#include "math.wgsl"
#include "features.wgsl"

const NOT_WARM: f32 = -1.0;

fn pixel_error(q0: u32, warm: u32) -> f32 {
    let q = q0 * max(band.pass_stride, 1u);
    let count = accum[q].count;
    if count < warm {
        return NOT_WARM;
    }
    if count < 2u {
        return f32_inf();
    }
    let n = f32(count);
    let l = luminance(accum[q].radiance / n);
    let v = maxf(accum[q].lum_sq / n - l * l, 0.0) / n;
    let e = sqrt(v) / maxf(l, maxf(band.adapt_floor, 1.0e-6));
    if finite_f32(e) {
        return e;
    }
    return f32_inf();
}

@compute @workgroup_size(8, 8, 1)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= band.width || gid.y >= band.rows {
        return;
    }
    let p0 = gid.y * band.width + gid.x;
    let p = p0 * max(band.pass_stride, 1u);
    let rays = accum[p].spare1 & RAY_COUNT_MASK;
    if band.adapt_on == 0u {
        accum[p].spare1 = rays;
        return;
    }
    let warm = max(band.adapt_warmup, 2u);
    let e = pixel_error(p0, warm);
    var keep = e == NOT_WARM || e >= band.adapt_threshold;
    if !keep {
        let revive = band.adapt_threshold * band.adapt_revive;
        for (var dy = -1; dy <= 1; dy += 1) {
            for (var dx = -1; dx <= 1; dx += 1) {
                let nx = i32(gid.x) + dx;
                let ny = i32(gid.y) + dy;
                let inside = (dx != 0 || dy != 0) && nx >= 0 && ny >= 0 && nx < i32(band.width) && ny < i32(band.rows);
                if inside && pixel_error(u32(ny) * band.width + u32(nx), warm) > revive {
                    keep = true;
                }
            }
        }
    }
    accum[p].spare1 = select(rays | RETIRED_BIT, rays, keep);
}
