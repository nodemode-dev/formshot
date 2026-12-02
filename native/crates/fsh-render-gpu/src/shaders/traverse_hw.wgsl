#include "bindings.wgsl"
#include "bindings_hw.wgsl"
#include "traverse_common.wgsl"

const HW_MASK_BITS: u32 = 0xffu;

fn mesh_tri_base(root: u32) -> u32 {
    return nodes[root].info >> MASK_SHIFT;
}

fn hw_ray_ok(ray: TraceRay, mask: u32) -> bool {
    return frame.top_count != 0u && (mask & HW_MASK_BITS) != 0u && ray_is_valid(ray) && ray.tmax > 0.0;
}

fn hw_committed(ray: TraceRay, mask: u32, flags: u32) -> RayIntersection {
    var rq: ray_query;
    rayQueryInitialize(&rq, tlas, RayDesc(flags, mask & HW_MASK_BITS, max(ray.tmin, 0.0), ray.tmax, ray.origin, ray.dir));
    while rayQueryProceed(&rq) {
    }
    return rayQueryGetCommittedIntersection(&rq);
}

fn trace_closest(ray: TraceRay, mask: u32) -> TraceHit {
    if !hw_ray_ok(ray, mask) {
        return trace_miss();
    }
    let c = hw_committed(ray, mask, RAY_FLAG_NONE);
    if c.kind != RAY_QUERY_INTERSECTION_TRIANGLE {
        return trace_miss();
    }
    let inst = c.instance_custom_data;
    let rec = instances[inst];
    let slot = mesh_tri_base(rec.root) + c.primitive_index;
    var h = TraceHit(c.t, inst, slot, c.barycentrics.x, c.barycentrics.y, vec3<f32>(0.0, 0.0, 0.0));
    let local = ray_pre(instance_point(rec.inv, ray.origin), instance_vector(rec.inv, ray.dir));
    let w = triangle_test(local, tris[slot], ray.tmin, ray.tmax);
    if w.x >= 0.0 {
        h.t = w.x;
        h.u = w.y;
        h.v = w.z;
    }
    h.ng = hit_world_normal(h);
    return h;
}

fn trace_occluded(ray: TraceRay, mask: u32) -> bool {
    if !hw_ray_ok(ray, mask) {
        return false;
    }
    let c = hw_committed(ray, mask, RAY_FLAG_TERMINATE_ON_FIRST_HIT);
    return c.kind != RAY_QUERY_INTERSECTION_NONE;
}
