#include "bindings.wgsl"
#include "math.wgsl"
#include "sampler.wgsl"
#include "features.wgsl"
#include "surface.wgsl"

const EDGE_DIM_BASE: u32 = 262144u;
const EDGE_DIMS_PER_VERTEX: u32 = 6u;
const EDGE_PROBES: u32 = 6u;
const EDGE_MAX_HITS: u32 = 8u;
const EDGE_PROBES_PER_AXIS: f32 = 2.0;
const EDGE_ANY_RAY: u32 = 31u;
const EDGE_SAME_NORMAL: f32 = 0.999999;
const EDGE_MIN_RELATIVE_RADIUS: f32 = 7.6293945e-6;

fn edges_on() -> bool {
    return USE_EDGES && frame.geometry != NONE && tables[frame.geometry + 4u] != 0.0;
}

fn edge_record(material: u32) -> vec2<f32> {
    let o = frame.geometry + u32(tables[frame.geometry + 4u]) + 2u * material;
    return vec2<f32>(tables[o], tables[o + 1u]);
}

fn edge_kernel(d2: f32, r2: f32) -> f32 {
    let x = 1.0 - d2 / r2;
    return x * x;
}

fn edge_cbrt(x: f32) -> f32 {
    if x <= 0.0 {
        return 0.0;
    }
    let y = pow(x, 1.0 / 3.0);
    return y - (y * y * y - x) / (3.0 * y * y);
}

fn edge_blends(g: u32) -> bool {
    let rec = instances[g];
    return (rec.mask & M_CAMERA) != 0u && materials[rec.material].opacity > 0.0;
}

fn edge_outward_sign(g: u32) -> f32 {
    let f = instances[g].flags;
    return select(1.0, -1.0, (f & INST_NORMALS) == 0u && (f & INST_FLIP) != 0u);
}

fn edge_axis(ng: vec3<f32>, fr: LocalFrame, k: u32) -> vec3<f32> {
    switch k % 3u {
        case 0u: { return ng; }
        case 1u: { return fr.t; }
        default: { return fr.b; }
    }
}

fn edge_density(offset: vec3<f32>, d2: f32, ng: vec3<f32>, axes_ng: vec3<f32>, fr: LocalFrame, r2: f32) -> f32 {
    var p = 0.0;
    for (var k = 0u; k < 3u; k += 1u) {
        let a = edge_axis(axes_ng, fr, k);
        let along = dot3(offset, a);
        p += edge_kernel(d2 - along * along, r2) * abs(dot3(ng, a));
    }
    return EDGE_PROBES_PER_AXIS * 3.0 * p / (PI * r2);
}

fn round_edges(sp: PixelSampler, vertex: u32, h: TraceHit, p: vec3<f32>, ng: vec3<f32>, ns_surf: vec3<f32>, ns: vec3<f32>) -> Normalized {
    let none = Normalized(vec3<f32>(0.0), false);
    if !edges_on() {
        return none;
    }
    let e = edge_record(instances[h.instance].material);
    let r = e.x;
    if r <= 0.0 || r <= EDGE_MIN_RELATIVE_RADIUS * max_element3(abs(p)) {
        return none;
    }
    let other = e.y != 0.0;
    let r2 = r * r;
    let fr = orthonormal_basis(ng);
    let own = edge_outward_sign(h.instance);
    let base = ns_surf * own;
    var sum = vec3<f32>(0.0);
    var bent = false;
    for (var k = 0u; k < EDGE_PROBES; k += 1u) {
        let ai = k / 2u;
        let a = edge_axis(ng, fr, ai);
        let du = edge_axis(ng, fr, ai + 1u);
        let dv = edge_axis(ng, fr, ai + 2u);
        let u = sampler_2d(sp, EDGE_DIM_BASE + vertex * EDGE_DIMS_PER_VERTEX + 2u * ai);
        let s = r * sqrt(maxf(1.0 - edge_cbrt(1.0 - u.x), 0.0));
        let cs = sin_cos(2.0 * PI * u.y);
        let half = sqrt(maxf(r2 - s * s, 0.0));
        if half <= 0.0 {
            continue;
        }
        let side = select(-1.0, 1.0, k % 2u == 0u);
        let q = p + (du * (s * cs.y) + dv * (s * cs.x)) * side;
        var ray = TraceRay(q + a * half, 0.0, -a, 2.0 * half);
        var found = 0u;
        var last = vec2<u32>(NONE, NONE);
        for (var j = 0u; j < 2u * EDGE_MAX_HITS && found < EDGE_MAX_HITS; j += 1u) {
            let x = trace_closest_counted(ray, EDGE_ANY_RAY);
            if x.instance == NONE {
                break;
            }
            ray.tmin = x.t;
            if x.instance == last.x && x.slot == last.y {
                continue;
            }
            last = vec2<u32>(x.instance, x.slot);
            found += 1u;
            if cut_is_cap(x.slot) || (x.instance != h.instance && !(other && edge_blends(x.instance))) {
                continue;
            }
            let xp = hit_point(x.instance, x.slot, x.u, x.v);
            let sn = shading_normal(x.instance, x.slot, x.u, x.v);
            let xns = select(x.ng, sn.v, sn.ok);
            let offset = xp - p;
            let d2 = dot3(offset, offset);
            let pdf = edge_density(offset, d2, x.ng, ng, fr, r2);
            if d2 >= r2 || pdf <= 0.0 {
                continue;
            }
            let n = xns * edge_outward_sign(x.instance);
            let facing = dot3(n, base);
            if facing < 0.0 {
                continue;
            }
            if facing < EDGE_SAME_NORMAL {
                bent = true;
            }
            sum += n * (edge_kernel(d2, r2) / pdf);
        }
    }
    if !bent {
        return none;
    }
    let rn = try_normalize(sum);
    if !rn.ok || !finite_v3(rn.v) {
        return none;
    }
    let rounded = rn.v * own;
    if all(ns == ns_surf) {
        return Normalized(rounded, true);
    }
    let b = try_normalize(ns + rounded - ns_surf);
    return Normalized(b.v, b.ok && finite_v3(b.v));
}
