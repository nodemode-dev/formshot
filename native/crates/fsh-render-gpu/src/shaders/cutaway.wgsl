#include "bindings.wgsl"
#include "math.wgsl"
#include "traverse_common.wgsl"
#include "trace.wgsl"
#include "features.wgsl"
#include "program.wgsl"
#include "bsdf.wgsl"

const CAP_SLOT: u32 = 0x40000000u;
const MAX_CUT_SKIPS: u32 = 64u;
const CUT_FLOATS: u32 = 32u;
const GEO_INSTANCE_FLOATS: u32 = 8u;
const CAP_NONE: u32 = 0u;
const CAP_COLOUR: u32 = 2u;
const F32_NEG_INF_BITS: u32 = 0xff800000u;

struct Cut {
    inv: array<vec4<f32>, 3>,
    shape: u32,
    invert: bool,
    cap: u32,
    capped: u32,
    size: vec3<f32>,
    list: u32,
    colour: vec3<f32>,
    weight: f32,
    bmin: vec3<f32>,
    eta: f32,
    bmax: vec3<f32>,
}

struct Spans {
    count: u32,
    a: vec2<f32>,
    b: vec2<f32>,
}

fn geo_f(i: u32) -> f32 {
    return tables[frame.geometry + i];
}

fn geo_u(i: u32) -> u32 {
    return u32(geo_f(i));
}

fn cut_count() -> u32 {
    if !USE_CUTAWAYS || frame.geometry == NONE {
        return 0u;
    }
    return geo_u(1u);
}

fn cut_is_cap(slot: u32) -> bool {
    return slot != NONE && slot >= CAP_SLOT;
}

fn f32_neg_inf() -> f32 {
    return bitcast<f32>(F32_NEG_INF_BITS | (frame.flags & 0u));
}

fn is_inf_neg(x: f32) -> bool {
    return bitcast<u32>(x) == F32_NEG_INF_BITS;
}

fn cut_load(c: u32) -> Cut {
    let o = geo_u(2u) + c * CUT_FLOATS;
    var r: Cut;
    for (var k = 0u; k < 3u; k += 1u) {
        r.inv[k] = vec4<f32>(geo_f(o + 4u * k), geo_f(o + 4u * k + 1u), geo_f(o + 4u * k + 2u), geo_f(o + 4u * k + 3u));
    }
    r.shape = u32(geo_f(o + 12u));
    r.invert = geo_f(o + 13u) != 0.0;
    r.cap = u32(geo_f(o + 14u));
    r.capped = u32(geo_f(o + 15u));
    r.size = vec3<f32>(geo_f(o + 16u), geo_f(o + 17u), geo_f(o + 18u));
    r.list = u32(geo_f(o + 19u));
    r.colour = vec3<f32>(geo_f(o + 20u), geo_f(o + 21u), geo_f(o + 22u));
    r.weight = geo_f(o + 23u);
    r.bmin = vec3<f32>(geo_f(o + 24u), geo_f(o + 25u), geo_f(o + 26u));
    r.eta = geo_f(o + 27u);
    r.bmax = vec3<f32>(geo_f(o + 28u), geo_f(o + 29u), geo_f(o + 30u));
    return r;
}

fn cut_instance_bits(g: u32) -> u32 {
    let o = geo_u(3u) + g * GEO_INSTANCE_FLOATS;
    return geo_u(o) | (geo_u(o + 1u) << 16u);
}

fn cut_inside(c: Cut, p: vec3<f32>) -> bool {
    switch c.shape {
        case 0u: { return p.z > 0.0; }
        case 1u: { return abs(p.x) < 0.5 * c.size.x && abs(p.y) < 0.5 * c.size.y && abs(p.z) < 0.5 * c.size.z; }
        case 2u: { return dot3(p, p) < c.size.x * c.size.x; }
        default: { return abs(p.y) < 0.5 * c.size.y && p.x * p.x + p.z * p.z < c.size.x * c.size.x; }
    }
}

fn cut_removes(c: Cut, p: vec3<f32>) -> bool {
    return cut_inside(c, instance_point(c.inv, p)) != c.invert;
}

fn cut_removed(g: u32, p: vec3<f32>, except: u32) -> bool {
    let bits = cut_instance_bits(g);
    if bits == 0u {
        return false;
    }
    let n = cut_count();
    for (var c = 0u; c < n; c += 1u) {
        if (bits & (1u << c)) != 0u && c != except && cut_removes(cut_load(c), p) {
            return true;
        }
    }
    return false;
}

fn cut_slab(o: f32, d: f32, half: f32, span: vec3<f32>) -> vec3<f32> {
    if span.z == 0.0 {
        return span;
    }
    if d == 0.0 {
        return select(vec3<f32>(0.0), span, abs(o) < half);
    }
    var a = (-half - o) / d;
    var b = (half - o) / d;
    if !(a < b) {
        let t = a;
        a = b;
        b = t;
    }
    let s = vec2<f32>(max(span.x, a), min(span.y, b));
    return select(vec3<f32>(0.0), vec3<f32>(s, 1.0), s.x < s.y);
}

fn cut_quadratic(a: f32, b: f32, c: f32) -> vec3<f32> {
    if a == 0.0 {
        return select(vec3<f32>(0.0), vec3<f32>(f32_neg_inf(), f32_inf(), 1.0), c < 0.0);
    }
    let disc = b * b - a * c;
    if nan_f32(disc) || disc <= 0.0 {
        return vec3<f32>(0.0);
    }
    let s = sqrt(disc);
    return vec3<f32>((-b - s) / a, (-b + s) / a, 1.0);
}

fn cut_shape_span(c: Cut, o: vec3<f32>, d: vec3<f32>) -> vec3<f32> {
    let all = vec3<f32>(f32_neg_inf(), f32_inf(), 1.0);
    var span = vec3<f32>(0.0);
    switch c.shape {
        case 0u: {
            if d.z == 0.0 {
                span = select(vec3<f32>(0.0), all, o.z > 0.0);
            } else {
                let t = -o.z / d.z;
                span = select(vec3<f32>(f32_neg_inf(), t, 1.0), vec3<f32>(t, f32_inf(), 1.0), d.z > 0.0);
            }
        }
        case 1u: {
            span = cut_slab(o.z, d.z, 0.5 * c.size.z, cut_slab(o.y, d.y, 0.5 * c.size.y, cut_slab(o.x, d.x, 0.5 * c.size.x, all)));
        }
        case 2u: {
            span = cut_quadratic(dot3(d, d), dot3(o, d), dot3(o, o) - c.size.x * c.size.x);
        }
        default: {
            let q = cut_quadratic(d.x * d.x + d.z * d.z, o.x * d.x + o.z * d.z, o.x * o.x + o.z * o.z - c.size.x * c.size.x);
            span = cut_slab(o.y, d.y, 0.5 * c.size.y, q);
        }
    }
    if span.z != 0.0 && (nan_f32(span.x) || nan_f32(span.y)) {
        return vec3<f32>(0.0);
    }
    return span;
}

fn cut_span_ends(c: Cut, ray: TraceRay) -> Spans {
    let o = instance_point(c.inv, ray.origin);
    let d = instance_vector(c.inv, ray.dir);
    let s = cut_shape_span(c, o, d);
    var out = Spans(0u, vec2<f32>(0.0), vec2<f32>(0.0));
    if !c.invert {
        if s.z != 0.0 {
            out.count = 1u;
            out.a = s.xy;
        }
        return out;
    }
    if s.z == 0.0 {
        out.count = 1u;
        out.a = vec2<f32>(f32_neg_inf(), f32_inf());
        return out;
    }
    if !is_inf_neg(s.x) {
        out.a = vec2<f32>(f32_neg_inf(), s.x);
        out.count = 1u;
    }
    if !is_inf_pos(s.y) {
        let e = vec2<f32>(s.y, f32_inf());
        if out.count == 0u {
            out.a = e;
        } else {
            out.b = e;
        }
        out.count += 1u;
    }
    return out;
}

fn cut_normal(c: Cut, p: vec3<f32>) -> vec3<f32> {
    let l = instance_point(c.inv, p);
    var n = l;
    switch c.shape {
        case 0u: { n = vec3<f32>(0.0, 0.0, 1.0); }
        case 1u: {
            let r = vec3<f32>(abs(l.x) / c.size.x, abs(l.y) / c.size.y, abs(l.z) / c.size.z);
            if r.x >= r.y && r.x >= r.z {
                n = vec3<f32>(copysign_one(l.x), 0.0, 0.0);
            } else if r.y >= r.z {
                n = vec3<f32>(0.0, copysign_one(l.y), 0.0);
            } else {
                n = vec3<f32>(0.0, 0.0, copysign_one(l.z));
            }
        }
        case 2u: { n = l; }
        default: {
            let rho = sqrt(l.x * l.x + l.z * l.z);
            if abs(abs(l.y) - 0.5 * c.size.y) < abs(rho - c.size.x) {
                n = vec3<f32>(0.0, copysign_one(l.y), 0.0);
            } else {
                n = vec3<f32>(l.x, 0.0, l.z);
            }
        }
    }
    let w = try_normalize(instance_normal(c.inv, n));
    return select(vec3<f32>(0.0, 0.0, 1.0), w.v, w.ok && finite_v3(w.v));
}

fn cut_solo_bounds(g: u32) -> BvhNode {
    let o = geo_u(3u) + g * GEO_INSTANCE_FLOATS + 2u;
    return BvhNode(vec3<f32>(geo_f(o), geo_f(o + 1u), geo_f(o + 2u)), 0u, vec3<f32>(geo_f(o + 3u), geo_f(o + 4u), geo_f(o + 5u)), 0u);
}

fn box_contains(b: BvhNode, p: vec3<f32>) -> bool {
    return all(p >= b.min) && all(p <= b.max);
}

fn cut_solo_back(g: u32, origin: vec3<f32>, dir: vec3<f32>, tmin: f32) -> vec2<f32> {
    let miss = vec2<f32>(f32_inf(), 0.0);
    let rec = instances[g];
    if rec.root == NONE {
        return miss;
    }
    let local = ray_pre(instance_point(rec.inv, origin), instance_vector(rec.inv, dir));
    var tmax = f32_inf();
    var best = NONE;
    if is_inf_pos(slab_test(local, nodes[rec.root], tmin, tmax)) {
        return miss;
    }
    var stack_node: array<u32, TRACE_STACK>;
    var stack_t: array<f32, TRACE_STACK>;
    var sp = 0u;
    var node = rec.root;
    loop {
        let n = nodes[node];
        let count = node_count(n);
        var descend = NONE;
        if count != 0u {
            for (var k = n.data; k < n.data + count; k += 1u) {
                let h = triangle_test(local, tris[k], tmin, tmax);
                if h.x >= 0.0 {
                    tmax = h.x;
                    best = k;
                }
            }
        } else {
            let li = node + 1u;
            let ri = n.data;
            let tl = slab_test(local, nodes[li], tmin, tmax);
            let tr = slab_test(local, nodes[ri], tmin, tmax);
            let hl = !is_inf_pos(tl);
            let hr = !is_inf_pos(tr);
            if hl && hr {
                let left_first = tl <= tr;
                if sp < TRACE_STACK {
                    stack_node[sp] = select(li, ri, left_first);
                    stack_t[sp] = select(tl, tr, left_first);
                    sp += 1u;
                }
                descend = select(ri, li, left_first);
            } else if hl {
                descend = li;
            } else if hr {
                descend = ri;
            }
        }
        if descend != NONE {
            node = descend;
            continue;
        }
        var done = true;
        loop {
            if sp == 0u {
                break;
            }
            sp -= 1u;
            if stack_t[sp] <= tmax {
                node = stack_node[sp];
                done = false;
                break;
            }
        }
        if done {
            break;
        }
    }
    if best == NONE {
        return miss;
    }
    let ng = hit_world_normal(TraceHit(tmax, g, best, 0.0, 0.0, vec3<f32>(0.0)));
    return vec2<f32>(tmax, select(0.0, 1.0, dot3(ng, dir) > 0.0));
}

fn cut_cap(ray: TraceRay, mask: u32, end: f32) -> TraceHit {
    var best_b = 0.0;
    var best_back = 0.0;
    var best_c = NONE;
    var best_g = NONE;
    let pre = ray_pre(ray.origin, ray.dir);
    let n = cut_count();
    for (var ci = 0u; ci < n; ci += 1u) {
        let c = cut_load(ci);
        if c.cap == CAP_NONE || c.capped == 0u {
            continue;
        }
        if is_inf_pos(slab_test(pre, BvhNode(c.bmin, 0u, c.bmax, 0u), ray.tmin, end)) {
            continue;
        }
        let spans = cut_span_ends(c, ray);
        for (var s = 0u; s < spans.count; s += 1u) {
            let b = select(spans.a.y, spans.b.y, s == 1u);
            if is_inf_pos(b) || b <= ray.tmin || b >= end || (best_c != NONE && b > best_b) {
                continue;
            }
            let p = ray.origin + ray.dir * b;
            for (var k = 0u; k < c.capped; k += 1u) {
                let g = geo_u(c.list + k);
                if (instances[g].mask & mask) == 0u || !box_contains(cut_solo_bounds(g), p) || cut_removed(g, p, ci) {
                    continue;
                }
                let back = cut_solo_back(g, ray.origin, ray.dir, b);
                if is_inf_pos(back.x) || back.y == 0.0 {
                    continue;
                }
                if best_c == NONE || b < best_b || (b == best_b && back.x < best_back) {
                    best_b = b;
                    best_back = back.x;
                    best_c = ci;
                    best_g = g;
                }
            }
        }
    }
    if best_c == NONE {
        return trace_miss();
    }
    let p = ray.origin + ray.dir * best_b;
    let nrm = cut_normal(cut_load(best_c), p);
    let flip = dot3(nrm, ray.dir) > 0.0;
    return TraceHit(best_b, best_g, CAP_SLOT | (best_c << 1u) | select(0u, 1u, flip), 0.0, 0.0, select(nrm, -nrm, flip));
}

fn cut_closest(ray: TraceRay, mask: u32) -> TraceHit {
    var r = ray;
    var kept = trace_miss();
    var end = ray.tmax;
    var skips = 0u;
    var last = vec2<u32>(NONE, NONE);
    for (var i = 0u; i < 2u * MAX_CUT_SKIPS && skips < MAX_CUT_SKIPS; i += 1u) {
        let h = trace_closest(r, mask);
        if h.instance == NONE {
            end = ray.tmax;
            break;
        }
        end = h.t;
        if h.instance == last.x && h.slot == last.y {
            r.tmin = h.t;
            continue;
        }
        if cut_removed(h.instance, ray.origin + ray.dir * h.t, NONE) {
            r.tmin = h.t;
            last = vec2<u32>(h.instance, h.slot);
            skips += 1u;
            continue;
        }
        kept = h;
        break;
    }
    let cap = cut_cap(ray, mask, end);
    if cap.instance != NONE {
        return cap;
    }
    return kept;
}

fn cut_occluded(ray: TraceRay, mask: u32) -> bool {
    return trace_occluded(ray, mask) && cut_closest(ray, mask).instance != NONE;
}

fn cap_shade_inputs(h: TraceHit, p: vec3<f32>, ns: ptr<function, vec3<f32>>, footprint: f32) -> BsdfInputs {
    let c = cut_load((h.slot - CAP_SLOT) >> 1u);
    if c.cap == CAP_COLOUR {
        var m = bsdf_inputs(frame.material_count - 2u);
        m.base_color = c.colour;
        m.specular_weight = c.weight;
        m.eta = c.eta;
        return m;
    }
    let rec = instances[h.instance];
    var m = bsdf_inputs(rec.material);
    if USE_PROGRAMS {
        let mat = materials[rec.material];
        if (mat.flags & MAT_PROGRAM) != 0u && mat.program != NONE {
            var ctx: HitCtx;
            ctx.p = p;
            ctx.footprint = footprint;
            ctx.p_object = instance_point(rec.inv, p);
            ctx.uv_count = 0u;
            ctx.ng = h.ng;
            ctx.tangent_sign = 1.0;
            ctx.ns = *ns;
            ctx.n_object = normalize_or(instance_normal(rec.world, h.ng), vec3<f32>(0.0, 0.0, 1.0));
            let fw = orthonormal_basis(*ns);
            let fo = orthonormal_basis(ctx.n_object);
            ctx.dpdu = fw.t;
            ctx.dpdv = fw.b;
            ctx.dpdu_object = fo.t;
            ctx.dpdv_object = fo.b;
            run_program(mat.program, ctx, &m, ns);
        }
    }
    if (rec.flags & INST_TINT) != 0u {
        m.base_color = rec.tint;
    }
    return m;
}

fn pass_triangle(h: TraceHit) -> Triangle {
    if (USE_CUTAWAYS && cut_is_cap(h.slot)) || (USE_FIBRES && h.slot != NONE && h.slot >= 0x20000000u) {
        return Triangle(vec3<f32>(0.0), 0u, vec3<f32>(0.0), 0u, vec3<f32>(0.0), 0u);
    }
    return tris[h.slot];
}
