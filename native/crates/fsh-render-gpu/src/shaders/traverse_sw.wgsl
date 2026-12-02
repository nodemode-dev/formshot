#include "bindings.wgsl"

const SLAB_ROBUST: f32 = 1.00000036;
const F32_SIGN_BIT: u32 = 0x80000000u;

struct RayPre {
    org: vec3<f32>,
    inv: vec3<f32>,
    rx: vec3<f32>,
    ry: vec3<f32>,
    rz: vec3<f32>,
}

fn fmin_cpu(a: f32, b: f32) -> f32 {
    return select(b, a, a < b);
}

fn fmax_cpu(a: f32, b: f32) -> f32 {
    return select(b, a, a > b);
}

fn is_finite_f32(x: f32) -> bool {
    return (bitcast<u32>(x) & F32_INF_BITS) != F32_INF_BITS;
}

fn is_finite_v3(v: vec3<f32>) -> bool {
    return is_finite_f32(v.x) && is_finite_f32(v.y) && is_finite_f32(v.z);
}

fn recip_cpu(x: f32) -> f32 {
    if x == 0.0 {
        return bitcast<f32>((bitcast<u32>(x) & F32_SIGN_BIT) | F32_INF_BITS | (frame.flags & 0u));
    }
    return 1.0 / x;
}

fn dot_cpu(a: vec3<f32>, b: vec3<f32>) -> f32 {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}

fn axis_unit(axis: u32, s: f32) -> vec3<f32> {
    var v = vec3<f32>(0.0, 0.0, 0.0);
    v[axis] = s;
    return v;
}

fn max_dimension(d: vec3<f32>) -> u32 {
    let a = abs(d);
    if a.x > a.y {
        return select(2u, 0u, a.x > a.z);
    }
    return select(2u, 1u, a.y > a.z);
}

fn ray_pre(org: vec3<f32>, dir: vec3<f32>) -> RayPre {
    let kz = max_dimension(dir);
    var kx = select(kz + 1u, 0u, kz == 2u);
    var ky = select(kx + 1u, 0u, kx == 2u);
    let dz = dir[kz];
    if dz < 0.0 {
        let t = kx;
        kx = ky;
        ky = t;
    }
    let sx = dir[kx] / dz;
    let sy = dir[ky] / dz;
    let sz = 1.0 / dz;
    return RayPre(
        org,
        vec3<f32>(recip_cpu(dir.x), recip_cpu(dir.y), recip_cpu(dir.z)),
        axis_unit(kx, 1.0) + axis_unit(kz, -sx),
        axis_unit(ky, 1.0) + axis_unit(kz, -sy),
        axis_unit(kz, sz),
    );
}

fn slab_test(r: RayPre, n: BvhNode, tmin: f32, tmax: f32) -> f32 {
    let x0 = (n.min.x - r.org.x) * r.inv.x;
    let x1 = (n.max.x - r.org.x) * r.inv.x;
    let y0 = (n.min.y - r.org.y) * r.inv.y;
    let y1 = (n.max.y - r.org.y) * r.inv.y;
    let z0 = (n.min.z - r.org.z) * r.inv.z;
    let z1 = (n.max.z - r.org.z) * r.inv.z;
    let near = fmax_cpu(fmax_cpu(fmax_cpu(fmin_cpu(x0, x1), fmin_cpu(y0, y1)), fmin_cpu(z0, z1)), tmin);
    let far = fmin_cpu(fmin_cpu(fmin_cpu(fmax_cpu(x0, x1), fmax_cpu(y0, y1)), fmax_cpu(z0, z1)) * SLAB_ROBUST, tmax);
    if near <= far {
        return near;
    }
    return f32_inf();
}

fn diff_of_products(a: f32, b: f32, c: f32, d: f32) -> f32 {
    let w = c * d;
    let e = fma(-c, d, w);
    let f = fma(a, b, -w);
    return f + e;
}

fn triangle_test(r: RayPre, t: Triangle, tmin: f32, tmax: f32) -> vec3<f32> {
    let a = t.c0 - r.org;
    let b = t.c1 - r.org;
    let c = t.c2 - r.org;
    let ax = dot_cpu(a, r.rx);
    let ay = dot_cpu(a, r.ry);
    let bx = dot_cpu(b, r.rx);
    let by = dot_cpu(b, r.ry);
    let cx = dot_cpu(c, r.rx);
    let cy = dot_cpu(c, r.ry);
    var u = cx * by - cy * bx;
    var v = ax * cy - ay * cx;
    var w = bx * ay - by * ax;
    if u == 0.0 || v == 0.0 || w == 0.0 {
        u = diff_of_products(cx, by, cy, bx);
        v = diff_of_products(ax, cy, ay, cx);
        w = diff_of_products(bx, ay, by, ax);
    }
    let miss = vec3<f32>(-1.0, 0.0, 0.0);
    if (u < 0.0 || v < 0.0 || w < 0.0) && (u > 0.0 || v > 0.0 || w > 0.0) {
        return miss;
    }
    let det = u + v + w;
    if det == 0.0 {
        return miss;
    }
    let tt = u * dot_cpu(a, r.rz) + v * dot_cpu(b, r.rz) + w * dot_cpu(c, r.rz);
    let rcp = 1.0 / det;
    let th = tt * rcp;
    if th > tmin && th < tmax {
        return vec3<f32>(th, v * rcp, w * rcp);
    }
    return miss;
}

fn ray_is_valid(ray: TraceRay) -> bool {
    let d = ray.dir;
    return is_finite_v3(ray.origin) && is_finite_v3(d) && (d.x != 0.0 || d.y != 0.0 || d.z != 0.0) && ray.tmin < ray.tmax;
}

fn trace_miss() -> TraceHit {
    return TraceHit(f32_inf(), NONE, NONE, 0.0, 0.0, vec3<f32>(0.0, 0.0, 0.0));
}

fn node_hits_mask(i: u32, m24: u32) -> bool {
    return (node_mask(nodes[i]) & m24) != 0u;
}

fn trace_bvh(ray: TraceRay, mask: u32, any: bool) -> TraceHit {
    var best = trace_miss();
    if frame.top_count == 0u || !ray_is_valid(ray) {
        return best;
    }
    let m24 = mask24(mask);
    if !node_hits_mask(0u, m24) {
        return best;
    }
    let top = ray_pre(ray.origin, ray.dir);
    let tmin = ray.tmin;
    var tmax = ray.tmax;
    if slab_test(top, nodes[0], tmin, tmax) == f32_inf() {
        return best;
    }
    var stack_node: array<u32, TRACE_STACK>;
    var stack_t: array<f32, TRACE_STACK>;
    var sp = 0u;
    var node = 0u;
    var inst = NONE;
    var inst_sp = 0u;
    var local = top;
    loop {
        let n = nodes[node];
        let count = node_count(n);
        var descend = NONE;
        var tl = f32_inf();
        var tr = f32_inf();
        var interior = false;
        if inst == NONE {
            if count != 0u {
                let rec = instances[n.data];
                if (rec.mask & mask) != 0u && rec.root != NONE {
                    let o = instance_point(rec.inv, ray.origin);
                    let d = instance_vector(rec.inv, ray.dir);
                    local = ray_pre(o, d);
                    if slab_test(local, nodes[rec.root], tmin, tmax) != f32_inf() {
                        inst = n.data;
                        inst_sp = sp;
                        descend = rec.root;
                    }
                }
            } else {
                interior = true;
                let li = node + 1u;
                let ri = n.data;
                if node_hits_mask(li, m24) {
                    tl = slab_test(top, nodes[li], tmin, tmax);
                }
                if node_hits_mask(ri, m24) {
                    tr = slab_test(top, nodes[ri], tmin, tmax);
                }
            }
        } else if count != 0u {
            for (var k = n.data; k < n.data + count; k += 1u) {
                let h = triangle_test(local, tris[k], tmin, tmax);
                if h.x >= 0.0 {
                    tmax = h.x;
                    best = TraceHit(h.x, inst, k, h.y, h.z, vec3<f32>(0.0, 0.0, 0.0));
                    if any {
                        return best;
                    }
                }
            }
        } else {
            interior = true;
            tl = slab_test(local, nodes[node + 1u], tmin, tmax);
            tr = slab_test(local, nodes[n.data], tmin, tmax);
        }
        if interior {
            let li = node + 1u;
            let ri = n.data;
            let hl = tl != f32_inf();
            let hr = tr != f32_inf();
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
        var done = false;
        loop {
            if inst != NONE && sp == inst_sp {
                inst = NONE;
            }
            if sp == 0u {
                done = true;
                break;
            }
            sp -= 1u;
            let i = stack_node[sp];
            let t = stack_t[sp];
            if inst != NONE && sp < inst_sp {
                inst = NONE;
            }
            if t <= tmax {
                node = i;
                break;
            }
        }
        if done {
            break;
        }
    }
    return best;
}

fn hit_world_normal(h: TraceHit) -> vec3<f32> {
    let rec = instances[h.instance];
    let t = tris[h.slot];
    var n = instance_normal(rec.inv, cross(t.c1 - t.c0, t.c2 - t.c0));
    if (rec.flags & INST_FLIP) != 0u {
        n = -n;
    }
    let l = length(n);
    if l > 0.0 && is_finite_f32(l) {
        return n / l;
    }
    return vec3<f32>(0.0, 0.0, 0.0);
}

fn trace_closest(ray: TraceRay, mask: u32) -> TraceHit {
    var h = trace_bvh(ray, mask, false);
    if h.instance != NONE {
        h.ng = hit_world_normal(h);
    }
    return h;
}

fn trace_occluded(ray: TraceRay, mask: u32) -> bool {
    return trace_bvh(ray, mask, true).instance != NONE;
}
