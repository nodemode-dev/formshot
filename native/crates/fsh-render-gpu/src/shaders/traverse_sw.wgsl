#include "bindings.wgsl"
#include "traverse_common.wgsl"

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
    if is_inf_pos(slab_test(top, nodes[0], tmin, tmax)) {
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
                let rec = instance_at(n.data);
                if (rec.mask & mask) != 0u && rec.root != NONE {
                    let o = instance_point(rec.inv, ray.origin);
                    let d = instance_vector(rec.inv, ray.dir);
                    local = ray_pre(o, d);
                    if !is_inf_pos(slab_test(local, nodes[rec.root], tmin, tmax)) {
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
