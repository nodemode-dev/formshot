#include "bindings.wgsl"
#include "math.wgsl"
#include "bsdf.wgsl"
#include "trace.wgsl"
#include "features.wgsl"

const FIBRE_SLOT: u32 = 0x20000000u;
const FIBRE_LAYER_FLOATS: u32 = 20u;
const FIBRE_NODE_FLOATS: u32 = 8u;
const FIBRE_SEG_FLOATS: u32 = 8u;
const FIBRE_IOR: f32 = 1.55;
const FIBRE_SCALE_TILT: f32 = 0.034906585;
const FIBRE_LN_2: f32 = 0.693147180559945309417;

struct FibreSeg {
    p0: vec3<f32>,
    r0: f32,
    p1: vec3<f32>,
    r1: f32,
}

struct SegHit {
    t: f32,
    along: f32,
    across: f32,
    n: vec3<f32>,
    ok: bool,
}

struct FibreInfo {
    ok: bool,
    p: vec3<f32>,
    tangent: vec3<f32>,
    normal: vec3<f32>,
    colour: vec3<f32>,
    has_colour: bool,
    own: vec3<f32>,
    has_own: bool,
    roughness: f32,
    radial: f32,
    root: u32,
    b1: f32,
    b2: f32,
}

struct FibreBsdf {
    x: vec3<f32>,
    n: vec3<f32>,
    colour: vec3<f32>,
    sigma_a: vec3<f32>,
    v: vec4<f32>,
    s: f32,
    sin2k: vec3<f32>,
    cos2k: vec3<f32>,
}

struct FibreLocal {
    ok: bool,
    x: vec3<f32>,
    y: vec3<f32>,
    z: vec3<f32>,
    sin_o: f32,
    cos_o: f32,
    phi_o: f32,
    gamma_o: f32,
    gamma_t: f32,
    a0: vec3<f32>,
    a1: vec3<f32>,
    a2: vec3<f32>,
    a3: vec3<f32>,
}

fn fibres_on() -> bool {
    return USE_FIBRES && frame.fibres != NONE;
}

fn fibre_is_slot(slot: u32) -> bool {
    return slot != NONE && slot < 0x40000000u && slot >= FIBRE_SLOT;
}

fn fbf(i: u32) -> f32 {
    return tables[frame.fibres + i];
}

fn fbu(i: u32) -> u32 {
    return u32(tables[frame.fibres + i]);
}

fn fbv(i: u32) -> vec3<f32> {
    return vec3<f32>(fbf(i), fbf(i + 1u), fbf(i + 2u));
}

fn fibre_layer(l: u32) -> u32 {
    return 8u + l * FIBRE_LAYER_FLOATS;
}

fn fibre_nodes_at() -> u32 {
    return 8u + fbu(1u) * FIBRE_LAYER_FLOATS;
}

fn fibre_segs_at() -> u32 {
    return fibre_nodes_at() + fbu(2u) * FIBRE_NODE_FLOATS;
}

fn fibre_ids_at() -> u32 {
    return fibre_segs_at() + fbu(3u) * FIBRE_SEG_FLOATS;
}

fn fibre_roots_at() -> u32 {
    return fibre_ids_at() + fbu(3u);
}

fn fibre_colours_at() -> u32 {
    return fibre_roots_at() + 3u * fbu(4u);
}

fn fibre_node(i: u32) -> BvhNode {
    let o = fibre_nodes_at() + i * FIBRE_NODE_FLOATS;
    return BvhNode(fbv(o), fbu(o + 3u), fbv(o + 4u), fbu(o + 7u));
}

fn fibre_seg(slot: u32) -> FibreSeg {
    let o = fibre_segs_at() + slot * FIBRE_SEG_FLOATS;
    return FibreSeg(fbv(o), fbf(o + 3u), fbv(o + 4u), fbf(o + 7u));
}

fn fibre_seg_id(slot: u32) -> u32 {
    return fbu(fibre_ids_at() + slot);
}

fn fibre_seg_test(s: FibreSeg, o: vec3<f32>, d: vec3<f32>, tmin: f32, tmax: f32) -> SegHit {
    var miss = SegHit(0.0, 0.0, 0.0, vec3<f32>(0.0), false);
    let a = s.p1 - s.p0;
    let len = sqrt(dot3(a, a));
    if !(len > 0.0) || !finite_f32(len) {
        return miss;
    }
    let w = a / len;
    let k = (s.r1 - s.r0) / len;
    let dd = dot3(d, d);
    if dd <= 0.0 {
        return miss;
    }
    let mid = s.p0 + a * 0.5 - o;
    let tc = dot3(mid, d) / dd;
    let oc = o + d * tc - s.p0;
    let dw = dot3(d, w);
    let ow = dot3(oc, w);
    let ro = s.r0 + k * ow;
    let dp = d - w * dw;
    let q0 = oc - w * ow;
    let qa = dot3(dp, dp) - dw * dw * k * k;
    if qa <= dd * 1.0e-7 {
        return miss;
    }
    let qb = dot3(q0, d) - ro * k * dw;
    let qc = dot3(q0, q0) - ro * ro;
    let disc = qb * qb - qa * qc;
    if disc < 0.0 {
        return miss;
    }
    let sq = sqrt(disc);
    for (var i = 0u; i < 2u; i += 1u) {
        let root = select((-qb + sq) / qa, (-qb - sq) / qa, i == 0u);
        let t = root + tc;
        if t <= tmin || t >= tmax {
            continue;
        }
        let sd = ow + root * dw;
        if sd < 0.0 || sd > len {
            continue;
        }
        if s.r0 + k * sd <= 0.0 {
            continue;
        }
        let q = q0 + dp * root;
        let ql = length3(q);
        if !(ql > 0.0) {
            continue;
        }
        if dot3(q, d) / ql - k * dw >= 0.0 {
            continue;
        }
        let n = q / ql;
        let b = cross3(w, d);
        let bl = length3(b);
        var across = 0.0;
        if bl > 0.0 {
            across = clamp(dot3(n, b) / bl, -1.0, 1.0);
        }
        return SegHit(t, sd / len, across, n, true);
    }
    return miss;
}

fn fibre_trace(ray: TraceRay, mask: u32, tmax_in: f32, any: bool) -> TraceHit {
    var best = trace_miss();
    if !fibres_on() || !ray_is_valid(ray) {
        return best;
    }
    var tmax = tmax_in;
    let top = ray_pre(ray.origin, ray.dir);
    let layers = fbu(1u);
    for (var l = 0u; l < layers; l += 1u) {
        let L = fibre_layer(l);
        let g = fbu(L);
        let rec = instances[g];
        if (rec.mask & mask) == 0u {
            continue;
        }
        let wb = BvhNode(fbv(L + 12u), 0u, fbv(L + 16u), 0u);
        if is_inf_pos(slab_test(top, wb, ray.tmin, tmax)) {
            continue;
        }
        let o = instance_point(rec.inv, ray.origin);
        let d = instance_vector(rec.inv, ray.dir);
        let local = ray_pre(o, d);
        let root = fbu(L + 1u);
        if is_inf_pos(slab_test(local, fibre_node(root), ray.tmin, tmax)) {
            continue;
        }
        var stack_node: array<u32, TRACE_STACK>;
        var stack_t: array<f32, TRACE_STACK>;
        var sp = 0u;
        var node = root;
        var found = false;
        var hn = vec3<f32>(0.0);
        loop {
            let n = fibre_node(node);
            if n.info != 0u {
                for (var s = n.data; s < n.data + n.info; s += 1u) {
                    let sh = fibre_seg_test(fibre_seg(s), o, d, ray.tmin, tmax);
                    if sh.ok {
                        tmax = sh.t;
                        best = TraceHit(sh.t, g, FIBRE_SLOT | s, sh.along, sh.across, vec3<f32>(0.0));
                        hn = sh.n;
                        found = true;
                        if any {
                            return best;
                        }
                    }
                }
            } else {
                let li = node + 1u;
                let ri = n.data;
                let tl = slab_test(local, fibre_node(li), ray.tmin, tmax);
                let tr = slab_test(local, fibre_node(ri), ray.tmin, tmax);
                let hl = !is_inf_pos(tl);
                let hr = !is_inf_pos(tr);
                if hl && hr {
                    let left_first = tl <= tr;
                    if sp < TRACE_STACK {
                        stack_node[sp] = select(li, ri, left_first);
                        stack_t[sp] = select(tl, tr, left_first);
                        sp += 1u;
                    }
                    node = select(ri, li, left_first);
                    continue;
                } else if hl {
                    node = li;
                    continue;
                } else if hr {
                    node = ri;
                    continue;
                }
            }
            var done = false;
            loop {
                if sp == 0u {
                    done = true;
                    break;
                }
                sp -= 1u;
                if stack_t[sp] <= tmax {
                    node = stack_node[sp];
                    break;
                }
            }
            if done {
                break;
            }
        }
        if found {
            let wn = try_normalize(instance_normal(rec.inv, hn));
            best.ng = select(hn, wn.v, wn.ok);
        }
    }
    return best;
}

fn fibre_closest(ray: TraceRay, mask: u32, h: TraceHit) -> TraceHit {
    if !fibres_on() {
        return h;
    }
    var tmax = ray.tmax;
    if h.instance != NONE {
        tmax = h.t;
    }
    let f = fibre_trace(ray, mask, tmax, false);
    if f.instance != NONE {
        return f;
    }
    return h;
}

fn fibre_occluded(ray: TraceRay, mask: u32) -> bool {
    return fibres_on() && fibre_trace(ray, mask, ray.tmax, true).instance != NONE;
}

fn fibre_seg_dir(slot: u32) -> Normalized {
    let s = fibre_seg(slot);
    return try_normalize(s.p1 - s.p0);
}

fn fibre_info(h: TraceHit) -> FibreInfo {
    var out: FibreInfo;
    out.ok = false;
    out.root = NONE;
    let layers = fbu(1u);
    var L = NONE;
    for (var l = 0u; l < layers; l += 1u) {
        if fbu(fibre_layer(l)) == h.instance {
            L = fibre_layer(l);
            break;
        }
    }
    if L == NONE {
        return out;
    }
    let rec = instances[h.instance];
    let slot = h.slot & ~FIBRE_SLOT;
    let seg = fibre_seg(slot);
    let per = max(fbu(L + 3u), 1u);
    let id = fibre_seg_id(slot);
    let k = id % per;
    let own = try_normalize(seg.p1 - seg.p0);
    if !own.ok {
        return out;
    }
    var local_t = own.v;
    if h.u < 0.5 && k > 0u && slot > 0u && fibre_seg_id(slot - 1u) == id - 1u {
        let nd = fibre_seg_dir(slot - 1u);
        if nd.ok {
            let w = 0.5 - h.u;
            local_t = normalize_or(own.v * (1.0 - w) + nd.v * w, own.v);
        }
    } else if h.u >= 0.5 && k + 1u < per && fibre_seg_id(slot + 1u) == id + 1u {
        let nd = fibre_seg_dir(slot + 1u);
        if nd.ok {
            let w = h.u - 0.5;
            local_t = normalize_or(own.v * (1.0 - w) + nd.v * w, own.v);
        }
    }
    let tg = try_normalize(instance_vector(rec.world, local_t));
    if !tg.ok {
        return out;
    }
    let r = rec.world;
    let ln = try_normalize(r[0].xyz * h.ng.x + r[1].xyz * h.ng.y + r[2].xyz * h.ng.z);
    if !ln.ok {
        return out;
    }
    let rad = seg.r0 + (seg.r1 - seg.r0) * h.u;
    out.p = instance_point(rec.world, seg.p0 + (seg.p1 - seg.p0) * h.u + ln.v * rad);
    out.tangent = tg.v;
    out.normal = h.ng;
    let fibre = id / per;
    out.has_colour = fbf(L + 5u) >= 0.0;
    if out.has_colour {
        let i = fibre_colours_at() + 3u * (fbu(L + 5u) + fibre * (per + 1u) + k);
        let a = fbv(i);
        let b = fbv(i + 3u);
        out.colour = a + (b - a) * clamp(h.u, 0.0, 1.0);
    }
    out.has_own = fbf(L + 6u) != 0.0;
    out.own = fbv(L + 8u);
    out.roughness = fbf(L + 7u);
    out.radial = fbf(L + 11u);
    if fbf(L + 4u) >= 0.0 {
        let o = fibre_roots_at() + 3u * (fbu(L + 4u) + fibre);
        let s = fbf(o);
        if s >= 0.0 {
            out.root = u32(s);
            out.b1 = fbf(o + 1u);
            out.b2 = fbf(o + 2u);
        }
    }
    out.ok = true;
    return out;
}

fn fpow4(x: f32) -> f32 {
    let x2 = x * x;
    return x2 * x2;
}

fn fpow20(x: f32) -> f32 {
    let x4 = fpow4(x);
    let x16 = fpow4(x4);
    return x16 * x4;
}

fn fibre_i0(x: f32) -> f32 {
    let x2 = x * x;
    var val = 0.0;
    var term = 1.0;
    for (var i = 0u; i < 10u; i += 1u) {
        if i > 0u {
            term *= x2 / (4.0 * f32(i * i));
        }
        val += term;
    }
    return val;
}

fn fibre_log_i0(x: f32) -> f32 {
    if x > 12.0 {
        return x + 0.5 * (-log(TWO_PI) + log(1.0 / x) + 1.0 / (8.0 * x));
    }
    return log(fibre_i0(x));
}

fn fibre_mp(cos_i: f32, cos_o: f32, sin_i: f32, sin_o: f32, v: f32) -> f32 {
    let a = cos_i * cos_o / v;
    let b = sin_i * sin_o / v;
    var m = 0.0;
    if v <= 0.1 {
        m = exp(fibre_log_i0(a) - b - 1.0 / v + FIBRE_LN_2 + log(1.0 / (2.0 * v)));
    } else {
        m = (exp(-b) * fibre_i0(a)) / (sinh(1.0 / v) * 2.0 * v);
    }
    if finite_f32(m) {
        return maxf(m, 0.0);
    }
    return 0.0;
}

fn fibre_logistic(x_in: f32, s: f32) -> f32 {
    let x = abs(x_in);
    let e = exp(-x / s);
    return e / (s * (1.0 + e) * (1.0 + e));
}

fn fibre_logistic_cdf(x: f32, s: f32) -> f32 {
    return 1.0 / (1.0 + exp(-x / s));
}

fn fibre_trimmed_logistic(x: f32, s: f32, a: f32, b: f32) -> f32 {
    return fibre_logistic(x, s) / (fibre_logistic_cdf(b, s) - fibre_logistic_cdf(a, s));
}

fn fibre_sample_logistic(u: f32, s: f32, a: f32, b: f32) -> f32 {
    let k = fibre_logistic_cdf(b, s) - fibre_logistic_cdf(a, s);
    let x = -s * log(1.0 / (u * k + fibre_logistic_cdf(a, s)) - 1.0);
    if finite_f32(x) {
        return clamp(x, a, b);
    }
    return 0.0;
}

fn fibre_phi(p: u32, gamma_o: f32, gamma_t: f32) -> f32 {
    let fp = f32(p);
    return 2.0 * fp * gamma_t - 2.0 * gamma_o + fp * PI;
}

fn fibre_wrap(x_in: f32) -> f32 {
    var x = x_in;
    for (var i = 0u; i < 16u && x > PI; i += 1u) {
        x -= TWO_PI;
    }
    for (var i = 0u; i < 16u && x < -PI; i += 1u) {
        x += TWO_PI;
    }
    return x;
}

fn fibre_np(dphi: f32, p: u32, s: f32, gamma_o: f32, gamma_t: f32) -> f32 {
    return fibre_trimmed_logistic(fibre_wrap(dphi - fibre_phi(p, gamma_o, gamma_t)), s, -PI, PI);
}

fn fibre_sigma_one(x: f32, d: f32) -> f32 {
    let l = log(clamp(x, 1.0e-4, 1.0)) / d;
    return l * l;
}

fn fibre_new(colour_in: vec3<f32>, roughness: f32, radial: f32, tangent: vec3<f32>, normal: vec3<f32>) -> FibreBsdf {
    var f: FibreBsdf;
    let bm = clamp(roughness, 0.0, 1.0);
    let t = 0.726 * bm + 0.812 * bm * bm + 3.7 * fpow20(bm);
    let v0 = maxf(t * t, 1.0e-4);
    f.v = vec4<f32>(v0, 0.25 * v0, 4.0 * v0, 4.0 * v0);
    let bn = clamp(radial, 0.0, 1.0);
    f.s = maxf(sqrt(PI / 8.0) * (0.265 * bn + 1.194 * bn * bn + 5.372 * fpow20(bn) * bn * bn), 1.0e-3);
    var s2 = vec3<f32>(0.0);
    var c2 = vec3<f32>(0.0);
    s2.x = sin(FIBRE_SCALE_TILT);
    c2.x = sqrt(maxf(1.0 - s2.x * s2.x, 0.0));
    s2.y = 2.0 * c2.x * s2.x;
    c2.y = c2.x * c2.x - s2.x * s2.x;
    s2.z = 2.0 * c2.y * s2.y;
    c2.z = c2.y * c2.y - s2.y * s2.y;
    f.sin2k = s2;
    f.cos2k = c2;
    let c = clamp01_3(colour_in);
    f.colour = c;
    let b2 = bn * bn;
    let d = 5.969 - 0.215 * bn + 2.532 * b2 - 10.73 * b2 * bn + 5.574 * b2 * b2 + 0.245 * b2 * b2 * bn;
    f.sigma_a = vec3<f32>(fibre_sigma_one(c.x, d), fibre_sigma_one(c.y, d), fibre_sigma_one(c.z, d));
    f.x = normalize_or(tangent, vec3<f32>(0.0, 1.0, 0.0));
    f.n = normalize_or(normal, vec3<f32>(0.0, 0.0, 1.0));
    return f;
}

fn fibre_local(f: FibreBsdf, wo: vec3<f32>) -> FibreLocal {
    var l: FibreLocal;
    l.ok = false;
    let x = f.x;
    let zr = try_normalize(wo - x * dot3(x, wo));
    var z = orthonormal_basis(x).t;
    if zr.ok && finite_v3(zr.v) {
        z = zr.v;
    }
    let y = cross3(z, x);
    let sin_o = clamp(dot3(wo, x), -1.0, 1.0);
    let cos_o = sqrt(maxf(1.0 - sin_o * sin_o, 0.0));
    let phi_o = atan2(dot3(wo, z), dot3(wo, y));
    let h = clamp(dot3(f.n, y), -ONE_MINUS_EPSILON, ONE_MINUS_EPSILON);
    let gamma_o = asin(h);
    let eta = FIBRE_IOR;
    let sin_t = sin_o / eta;
    let cos_t = sqrt(maxf(1.0 - sin_t * sin_t, 0.0));
    let etap = sqrt(maxf(eta * eta - sin_o * sin_o, 0.0)) / maxf(cos_o, 1.0e-6);
    let sin_gt = clamp(h / etap, -1.0, 1.0);
    let cos_gt = sqrt(maxf(1.0 - sin_gt * sin_gt, 0.0));
    let gamma_t = asin(sin_gt);
    let path = 2.0 * cos_gt / maxf(cos_t, 1.0e-6);
    let tr = exp(-f.sigma_a * path);
    let cos_gamma_o = sqrt(maxf(1.0 - h * h, 0.0));
    let fr = fresnel_dielectric(cos_o * cos_gamma_o, eta);
    l.a0 = vec3<f32>(fr);
    l.a1 = tr * ((1.0 - fr) * (1.0 - fr));
    l.a2 = l.a1 * tr * fr;
    let denom = max(vec3<f32>(1.0) - tr * fr, vec3<f32>(1.0e-6));
    l.a3 = l.a2 * tr * fr / denom;
    if !(finite_f32(sin_o) && finite_f32(phi_o) && finite_f32(gamma_o)) {
        return l;
    }
    l.x = x;
    l.y = y;
    l.z = z;
    l.sin_o = sin_o;
    l.cos_o = cos_o;
    l.phi_o = phi_o;
    l.gamma_o = gamma_o;
    l.gamma_t = gamma_t;
    l.ok = true;
    return l;
}

fn fibre_tilted(f: FibreBsdf, p: u32, sin_o: f32, cos_o: f32) -> vec2<f32> {
    var s = sin_o;
    var c = cos_o;
    if p == 0u {
        s = sin_o * f.cos2k.y - cos_o * f.sin2k.y;
        c = cos_o * f.cos2k.y + sin_o * f.sin2k.y;
    } else if p == 1u {
        s = sin_o * f.cos2k.x + cos_o * f.sin2k.x;
        c = cos_o * f.cos2k.x - sin_o * f.sin2k.x;
    } else if p == 2u {
        s = sin_o * f.cos2k.z + cos_o * f.sin2k.z;
        c = cos_o * f.cos2k.z - sin_o * f.sin2k.z;
    }
    return vec2<f32>(s, abs(c));
}

fn fibre_lobe_pdf(l: FibreLocal) -> vec4<f32> {
    let w = vec4<f32>(maxf(luminance(l.a0), 0.0), maxf(luminance(l.a1), 0.0), maxf(luminance(l.a2), 0.0), maxf(luminance(l.a3), 0.0));
    let sum = w.x + w.y + w.z + w.w;
    if sum > 0.0 && finite_f32(sum) {
        return w / sum;
    }
    return vec4<f32>(1.0, 0.0, 0.0, 0.0);
}

fn fibre_a(l: FibreLocal, p: u32) -> vec3<f32> {
    if p == 0u {
        return l.a0;
    }
    if p == 1u {
        return l.a1;
    }
    return l.a2;
}

fn fibre_eval_local(f: FibreBsdf, l: FibreLocal, wi: vec3<f32>) -> BsdfEval {
    let sin_i = clamp(dot3(wi, l.x), -1.0, 1.0);
    let cos_i = sqrt(maxf(1.0 - sin_i * sin_i, 0.0));
    let phi_i = atan2(dot3(wi, l.z), dot3(wi, l.y));
    let dphi = phi_i - l.phi_o;
    let sel = fibre_lobe_pdf(l);
    var v = vec3<f32>(0.0);
    var pdf = 0.0;
    for (var p = 0u; p < 3u; p += 1u) {
        let t = fibre_tilted(f, p, l.sin_o, l.cos_o);
        let m = fibre_mp(cos_i, t.y, sin_i, t.x, f.v[p]);
        let n = fibre_np(dphi, p, f.s, l.gamma_o, l.gamma_t);
        v += fibre_a(l, p) * (m * n);
        pdf += sel[p] * m * n;
    }
    let m = fibre_mp(cos_i, l.cos_o, sin_i, l.sin_o, f.v.w);
    v += l.a3 * (m * INV_2PI);
    pdf += sel.w * m * INV_2PI;
    return BsdfEval(non_negative3(v), maxf(pdf, 0.0));
}

fn fibre_eval(f: FibreBsdf, wo: vec3<f32>, wi: vec3<f32>) -> BsdfEval {
    let l = fibre_local(f, wo);
    if !l.ok {
        return BsdfEval(vec3<f32>(0.0), 0.0);
    }
    return fibre_eval_local(f, l, wi);
}

fn fibre_sample(f: FibreBsdf, wo: vec3<f32>, u_lobe: f32, u: vec2<f32>) -> BsdfSample {
    let l = fibre_local(f, wo);
    if !l.ok {
        return bsdf_no_sample();
    }
    let sel = fibre_lobe_pdf(l);
    var ul = 0.0;
    if finite_f32(u_lobe) {
        ul = clamp(u_lobe, 0.0, ONE_MINUS_EPSILON);
    }
    var p = 3u;
    for (var i = 0u; i < 3u; i += 1u) {
        if ul < sel[i] {
            p = i;
            ul /= sel[i];
            break;
        }
        ul -= sel[i];
    }
    if p == 3u {
        if sel.w > 0.0 {
            ul = clamp(ul / sel.w, 0.0, ONE_MINUS_EPSILON);
        } else {
            ul = 0.5;
        }
    }
    let t = fibre_tilted(f, p, l.sin_o, l.cos_o);
    let v = f.v[p];
    let u1 = clamp(u.x, 1.0e-5, 1.0);
    let cos_theta = 1.0 + v * log(u1 + (1.0 - u1) * exp(-2.0 / v));
    let sin_theta = sqrt(maxf(1.0 - cos_theta * cos_theta, 0.0));
    let cos_phi = cos(TWO_PI * u.y);
    let sin_i = clamp(-cos_theta * t.x + sin_theta * cos_phi * t.y, -1.0, 1.0);
    let cos_i = sqrt(maxf(1.0 - sin_i * sin_i, 0.0));
    var dphi = TWO_PI * ul;
    if p < 3u {
        dphi = fibre_phi(p, l.gamma_o, l.gamma_t) + fibre_sample_logistic(ul, f.s, -PI, PI);
    }
    let phi_i = l.phi_o + dphi;
    let wr = try_normalize(l.x * sin_i + l.y * (cos_i * cos(phi_i)) + l.z * (cos_i * sin(phi_i)));
    if !wr.ok {
        return bsdf_no_sample();
    }
    let e = fibre_eval_local(f, l, wr.v);
    if nan_f32(e.pdf) || e.pdf <= 0.0 || !finite_f32(e.pdf) {
        return bsdf_no_sample();
    }
    let weight = e.value * (1.0 / e.pdf);
    if !finite_v3(weight) || is_black3(weight) {
        return bsdf_no_sample();
    }
    return BsdfSample(wr.v, weight, e.pdf, LOBE_GLOSSY | LOBE_REFLECTION, 1.0, 1u);
}
