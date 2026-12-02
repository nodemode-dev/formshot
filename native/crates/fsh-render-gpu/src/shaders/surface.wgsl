#include "bindings.wgsl"
#include "math.wgsl"
#include "bsdf.wgsl"
#include "trace.wgsl"
#include "features.wgsl"

var<private> traced_rays: u32;

fn trace_closest_counted(ray: TraceRay, mask: u32) -> TraceHit {
    traced_rays += 1u;
    return trace_closest(ray, mask);
}

fn trace_occluded_counted(ray: TraceRay, mask: u32) -> bool {
    traced_rays += 1u;
    return trace_occluded(ray, mask);
}

fn ray_spawn(p: vec3<f32>, ng: vec3<f32>, d: vec3<f32>) -> TraceRay {
    return TraceRay(offset_ray_origin(p, ng, d), 0.0, d, f32_inf());
}

fn ray_spawn_to(p: vec3<f32>, ng: vec3<f32>, q: vec3<f32>) -> TraceRay {
    let o = offset_ray_origin(p, ng, q - p);
    let d = q - o;
    let len = length3(d);
    if len > 0.0 && finite_f32(len) {
        let shrink = RAY_OFFSET_ABS + RAY_OFFSET_REL * max_element3(abs(q));
        return TraceRay(o, 0.0, d / len, maxf(len - shrink, 0.0));
    }
    return TraceRay(o, 0.0, vec3<f32>(0.0, 1.0, 0.0), 0.0);
}

fn shadow_ray(p: vec3<f32>, ng: vec3<f32>, wi: vec3<f32>, aim: vec3<f32>, has_aim: bool) -> TraceRay {
    if has_aim {
        return ray_spawn_to(p, ng, aim);
    }
    return ray_spawn(p, ng, wi);
}

fn hit_point(inst: u32, slot: u32, u: f32, v: f32) -> vec3<f32> {
    let rec = instances[inst];
    let t = tris[slot];
    let c0 = instance_point(rec.world, t.c0);
    let c1 = instance_point(rec.world, t.c1);
    let c2 = instance_point(rec.world, t.c2);
    return c0 * (1.0 - u - v) + c1 * u + c2 * v;
}

fn shading_normal(inst: u32, slot: u32, b1: f32, b2: f32) -> Normalized {
    let rec = instances[inst];
    if !USE_NORMALS || rec.vertex_base == NONE {
        return Normalized(vec3<f32>(0.0), false);
    }
    let t = tris[slot];
    let na = verts[rec.vertex_base + t.i0].normal;
    let nb = verts[rec.vertex_base + t.i1].normal;
    let nc = verts[rec.vertex_base + t.i2].normal;
    let r = try_normalize(instance_normal(rec.inv, na * (1.0 - b1 - b2) + nb * b1 + nc * b2));
    return Normalized(r.v, r.ok && finite_v3(r.v));
}

fn instance_inputs(inst: u32) -> BsdfInputs {
    let rec = instances[inst];
    var m = bsdf_inputs(rec.material);
    if (rec.flags & INST_TINT) != 0u {
        m.base_color = rec.tint;
    }
    return m;
}

fn instance_eta(inst: u32) -> f32 {
    return materials[instances[inst].material].eta;
}

fn make_shading_frame(ns: vec3<f32>, ng: vec3<f32>) -> ShadingFrame {
    return ShadingFrame(ns, ng, vec3<f32>(0.0), vec3<f32>(0.0));
}
