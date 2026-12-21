#include "bindings.wgsl"
#include "math.wgsl"
#include "bsdf.wgsl"
#include "program.wgsl"
#include "trace.wgsl"
#include "features.wgsl"
#include "cutaway.wgsl"
#include "fibres.wgsl"

var<private> traced_rays: u32;

fn trace_closest_counted(ray: TraceRay, mask: u32) -> TraceHit {
    traced_rays += 1u;
    if cut_count() > 0u {
        return cut_closest(ray, mask);
    }
    if USE_FIBRES {
        return fibre_closest(ray, mask, trace_closest(ray, mask));
    }
    return trace_closest(ray, mask);
}

fn trace_occluded_counted(ray: TraceRay, mask: u32) -> bool {
    traced_rays += 1u;
    if cut_count() > 0u {
        return cut_occluded(ray, mask);
    }
    if USE_FIBRES && fibre_occluded(ray, mask) {
        return true;
    }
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
    let rec = instance_at(inst);
    let t = tris[slot];
    let c0 = instance_point(rec.world, t.c0);
    let c1 = instance_point(rec.world, t.c1);
    let c2 = instance_point(rec.world, t.c2);
    return c0 * (1.0 - u - v) + c1 * u + c2 * v;
}

fn shading_normal(inst: u32, slot: u32, b1: f32, b2: f32) -> Normalized {
    let rec = instance_at(inst);
    if !USE_NORMALS || (rec.flags & INST_NORMALS) == 0u {
        return Normalized(vec3<f32>(0.0), false);
    }
    let t = tris[slot];
    let stride = vertex_stride(rec.flags);
    let na = verts[rec.vertex_base + t.i0 * stride].v.xyz;
    let nb = verts[rec.vertex_base + t.i1 * stride].v.xyz;
    let nc = verts[rec.vertex_base + t.i2 * stride].v.xyz;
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

fn vertex_slot(rec: Instance, corner: u32, slot: u32) -> vec4<f32> {
    return verts[rec.vertex_base + corner * vertex_stride(rec.flags) + slot].v;
}

fn hit_ctx(inst: u32, slot: u32, b1: f32, b2: f32, p: vec3<f32>, ng: vec3<f32>, ns: vec3<f32>, footprint: f32) -> HitCtx {
    let rec = instance_at(inst);
    let t = tris[slot];
    let b0 = 1.0 - b1 - b2;
    var c: HitCtx;
    c.p = p;
    c.footprint = footprint;
    c.p_object = t.c0 * b0 + t.c1 * b1 + t.c2 * b2;
    c.ng = ng;
    c.ns = ns;
    var n_object = unit_or(cross3(t.c1 - t.c0, t.c2 - t.c0), vec3<f32>(0.0, 0.0, 1.0));
    if (rec.flags & INST_NORMALS) != 0u {
        let n = vertex_slot(rec, t.i0, 0u).xyz * b0 + vertex_slot(rec, t.i1, 0u).xyz * b1 + vertex_slot(rec, t.i2, 0u).xyz * b2;
        n_object = unit_or(n, n_object);
    }
    c.n_object = n_object;
    c.tangent_sign = 1.0;
    let sets = vertex_uv_sets(rec.flags);
    let first = select(0u, 1u, (rec.flags & INST_NORMALS) != 0u);
    c.uv_count = sets;
    var ok = false;
    if sets > 0u {
        let a0 = vertex_slot(rec, t.i0, first);
        let a1 = vertex_slot(rec, t.i1, first);
        let a2 = vertex_slot(rec, t.i2, first);
        c.uv01 = a0 * b0 + a1 * b1 + a2 * b2;
        if sets > 2u {
            c.uv23 = vertex_slot(rec, t.i0, first + 1u) * b0 + vertex_slot(rec, t.i1, first + 1u) * b1 + vertex_slot(rec, t.i2, first + 1u) * b2;
        }
        let d1 = a1.xy - a0.xy;
        let d2 = a2.xy - a0.xy;
        let det = d1.x * d2.y - d1.y * d2.x;
        let p1 = t.c1 - t.c0;
        let p2 = t.c2 - t.c0;
        if finite_f32(det) && abs(det) >= 1e-12 {
            let inv = 1.0 / det;
            let du = (p1 * d2.y - p2 * d1.y) * inv;
            let dv = (p2 * d1.x - p1 * d2.x) * inv;
            if finite_v3(du) && finite_v3(dv) {
                c.dpdu_object = du;
                c.dpdv_object = dv;
                c.dpdu = instance_vector(rec.world, du);
                c.dpdv = instance_vector(rec.world, dv);
                ok = true;
            }
        }
    }
    if !ok {
        let fw = orthonormal_basis(ns);
        let fo = orthonormal_basis(c.n_object);
        c.dpdu = fw.t;
        c.dpdv = fw.b;
        c.dpdu_object = fo.t;
        c.dpdv_object = fo.b;
    }
    if (rec.flags & INST_TANGENTS) != 0u {
        let last = vertex_stride(rec.flags) - 1u;
        let tg = vertex_slot(rec, t.i0, last) * b0 + vertex_slot(rec, t.i1, last) * b1 + vertex_slot(rec, t.i2, last) * b2;
        let tw = instance_vector(rec.world, tg.xyz);
        let tu = try_normalize(tw - ns * dot3(ns, tw));
        if tu.ok && finite_v3(tu.v) {
            c.tangent = tu.v;
            let flip = select(1.0, -1.0, (rec.flags & INST_FLIP) != 0u);
            c.tangent_sign = select(flip, -flip, tg.w < 0.0);
        }
    }
    return c;
}

fn shade_inputs(inst: u32, slot: u32, b1: f32, b2: f32, p: vec3<f32>, ng: vec3<f32>, ns: ptr<function, vec3<f32>>, footprint: f32) -> BsdfInputs {
    let rec = instances[inst];
    var m = bsdf_inputs(rec.material);
    if USE_PROGRAMS {
        let mat = materials[rec.material];
        if (mat.flags & MAT_PROGRAM) != 0u && mat.program != NONE {
            let ctx = hit_ctx(inst, slot, b1, b2, p, ng, *ns, footprint);
            run_program(mat.program, ctx, &m, ns);
        }
    }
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
