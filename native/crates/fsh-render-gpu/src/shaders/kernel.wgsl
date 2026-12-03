#include "bindings.wgsl"
#include "integrator.wgsl"

@compute @workgroup_size(8, 8, 1)
fn main(@builtin(global_invocation_id) gid: vec3<u32>) {
    let step = max(band.row_step, 1u);
    let ly = band.row_phase + gid.y * step;
    if gid.x >= band.width || ly >= band.rows {
        return;
    }
    let x = gid.x;
    let y = band.y0 + ly;
    let p = ly * band.width + x;
    let pixel = y * frame.width + x;
    if (frame.flags & FRAME_REGION) != 0u && (x < frame.region_x0 || x >= frame.region_x1 || y < frame.region_y0 || y >= frame.region_y1) {
        return;
    }
    let rec = p * max(band.pass_stride, 1u);
    var acc = accum[rec];
    if (frame.flags & FRAME_ADAPTIVE) != 0u && (acc.spare1 & RETIRED_BIT) != 0u {
        return;
    }
    traced_rays = 0u;
    let centre = acc.count == 0u && frame.samples > 0u;
    let total = frame.samples + select(0u, 1u, centre);
    for (var s = 0u; s < total; s += 1u) {
        let first = centre && s == 0u;
        if USE_PASSES {
            pass_begin(rec + 1u, acc.count == 0u);
        }
        let o = path_sample(x, y, pixel, acc.count, first);
        if first {
            acc.spare0 = o.instance;
            continue;
        }
        if USE_PASSES {
            pass_end();
        }
        acc.radiance += o.radiance;
        acc.alpha += o.alpha;
        let lum = luminance(o.radiance);
        acc.lum_sq += lum * lum;
        if o.hit {
            acc.albedo += o.albedo;
            acc.normal += o.normal;
            acc.depth += o.depth;
            acc.hits += 1u;
        }
        acc.count += 1u;
    }
    acc.spare1 = (acc.spare1 & RETIRED_BIT) | ((acc.spare1 + traced_rays) & RAY_COUNT_MASK);
    accum[rec] = acc;
}
