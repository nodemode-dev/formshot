#include "bindings.wgsl"
#include "math.wgsl"
#include "bsdf.wgsl"
#include "texture.wgsl"
#include "procedural.wgsl"

const PROGRAM_HEADER: u32 = 8u;
const PROGRAM_REGISTERS: u32 = 32u;

const OP_CONST: u32 = 1u;
const OP_INPUT: u32 = 2u;
const OP_SWIZZLE: u32 = 3u;
const OP_COMBINE: u32 = 4u;
const OP_ADD: u32 = 5u;
const OP_SUB: u32 = 6u;
const OP_MUL: u32 = 7u;
const OP_DIV: u32 = 8u;
const OP_MIN: u32 = 9u;
const OP_MAX: u32 = 10u;
const OP_POW: u32 = 11u;
const OP_LERP: u32 = 12u;
const OP_CLAMP: u32 = 13u;
const OP_INVERT: u32 = 14u;
const OP_LUMINANCE: u32 = 15u;
const OP_RAMP: u32 = 16u;
const OP_XFORM2: u32 = 17u;
const OP_PROJECT: u32 = 18u;
const OP_TEX: u32 = 19u;
const OP_TEXBOX: u32 = 20u;
const OP_NORMAL_MAP: u32 = 21u;
const OP_BUMP: u32 = 22u;
const OP_PROC: u32 = 23u;
const OP_LABEL: u32 = 24u;

const IN_POSITION: u32 = 0u;
const IN_POSITION_OBJECT: u32 = 1u;
const IN_NORMAL: u32 = 2u;
const IN_GEOMETRIC_NORMAL: u32 = 3u;
const IN_NORMAL_OBJECT: u32 = 4u;
const IN_UV: u32 = 5u;
const IN_TANGENT: u32 = 6u;
const IN_FOOTPRINT: u32 = 7u;

const FIELD_NORMAL: u32 = 20u;
const FIELD_DISPLACEMENT: u32 = 21u;

struct HitCtx {
    p: vec3<f32>,
    footprint: f32,
    p_object: vec3<f32>,
    uv_count: u32,
    ng: vec3<f32>,
    tangent_sign: f32,
    ns: vec3<f32>,
    n_object: vec3<f32>,
    uv01: vec4<f32>,
    uv23: vec4<f32>,
    dpdu: vec3<f32>,
    dpdv: vec3<f32>,
    dpdu_object: vec3<f32>,
    dpdv_object: vec3<f32>,
    tangent: vec3<f32>,
}

struct ProgramView {
    code: u32,
    count: u32,
    consts: u32,
    nconsts: u32,
    outputs: u32,
    noutputs: u32,
}

fn program_view(offset: u32) -> ProgramView {
    let n = u32(tables[offset + 2u]);
    let k = u32(tables[offset + 3u]);
    let o = u32(tables[offset + 4u]);
    let code = offset + PROGRAM_HEADER;
    let consts = code + 4u * n;
    return ProgramView(code, n, consts, k, consts + k, o);
}

fn pk(pv: ProgramView, i: u32) -> f32 {
    if i >= pv.nconsts {
        return 0.0;
    }
    return tables[pv.consts + i];
}

fn pk4(pv: ProgramView, i: u32) -> vec4<f32> {
    return vec4<f32>(pk(pv, i), pk(pv, i + 1u), pk(pv, i + 2u), pk(pv, i + 3u));
}

fn reg(r: ptr<function, array<vec4<f32>, 32>>, n: u32) -> vec4<f32> {
    if n >= PROGRAM_REGISTERS {
        return vec4<f32>(0.0);
    }
    return (*r)[n];
}

fn unit_or(v: vec3<f32>, d: vec3<f32>) -> vec3<f32> {
    let r = try_normalize(v);
    if r.ok && finite_v3(r.v) {
        return r.v;
    }
    return d;
}

fn pow_rs(x: f32, y: f32) -> f32 {
    var r: f32;
    if y == 0.0 || x == 1.0 {
        r = 1.0;
    } else if x == 0.0 {
        r = select(f32_inf(), 0.0, y > 0.0);
    } else {
        r = pow(x, y);
    }
    return select(0.0, r, finite_f32(r));
}

fn bump_step(c: HitCtx) -> vec2<f32> {
    let eps = clampf(0.5 * c.footprint, 1e-6, 1e-2);
    let lu = length3(c.dpdu);
    let lv = length3(c.dpdv);
    let du = select(0.0, eps / lu, lu > 0.0 && finite_f32(lu));
    let dv = select(0.0, eps / lv, lv > 0.0 && finite_f32(lv));
    return vec2<f32>(du, dv);
}

fn uv_footprint(c: HitCtx) -> f32 {
    let area = length3(cross3(c.dpdu, c.dpdv));
    if area > 0.0 && finite_f32(area) {
        return c.footprint / sqrt(area);
    }
    return 0.0;
}

fn ctx_uv(c: HitCtx, uv_set: u32) -> vec2<f32> {
    let s = select(uv_set, 0u, uv_set >= c.uv_count);
    switch s {
        case 1u: {
            return c.uv01.zw;
        }
        case 2u: {
            return c.uv23.xy;
        }
        case 3u: {
            return c.uv23.zw;
        }
        default: {
            return c.uv01.xy;
        }
    }
}

fn read_input(c: HitCtx, which: u32, offset: u32, uv_set: u32) -> vec4<f32> {
    let d = bump_step(c);
    var s = vec2<f32>(0.0);
    if offset == 1u {
        s = vec2<f32>(d.x, 0.0);
    } else if offset == 2u {
        s = vec2<f32>(0.0, d.y);
    }
    let fp = c.footprint;
    switch which {
        case IN_POSITION: {
            return vec4<f32>(c.p + c.dpdu * s.x + c.dpdv * s.y, fp);
        }
        case IN_POSITION_OBJECT: {
            return vec4<f32>(c.p_object + c.dpdu_object * s.x + c.dpdv_object * s.y, fp);
        }
        case IN_NORMAL: {
            return vec4<f32>(c.ns, 0.0);
        }
        case IN_GEOMETRIC_NORMAL: {
            return vec4<f32>(c.ng, 0.0);
        }
        case IN_NORMAL_OBJECT: {
            return vec4<f32>(c.n_object, 0.0);
        }
        case IN_UV: {
            let uv = ctx_uv(c, uv_set);
            return vec4<f32>(uv.x + s.x, uv.y + s.y, uv_footprint(c), 0.0);
        }
        case IN_TANGENT: {
            return vec4<f32>(c.tangent, c.tangent_sign);
        }
        case IN_FOOTPRINT: {
            return vec4<f32>(fp, 0.0, 0.0, 0.0);
        }
        default: {
            return vec4<f32>(0.0);
        }
    }
}

fn tangent_frame(c: HitCtx, n: vec3<f32>) -> LocalFrame {
    let has = dot3(c.tangent, c.tangent) > 0.0;
    let raw = select(c.dpdu, c.tangent, has);
    var t = orthonormal_basis(n).t;
    let tr = try_normalize(raw - n * dot3(n, raw));
    if tr.ok && finite_v3(tr.v) {
        t = tr.v;
    }
    var sign = 1.0;
    if has {
        sign = select(1.0, -1.0, c.tangent_sign < 0.0);
    } else if dot3(cross3(n, t), c.dpdv) < 0.0 {
        sign = -1.0;
    }
    return LocalFrame(t, cross3(n, t) * sign, n);
}

fn normal_map(c: HitCtx, col: vec4<f32>, strength: f32, flip_y: bool) -> vec4<f32> {
    let n = c.ns;
    let f = tangent_frame(c, n);
    var x = (2.0 * col.x - 1.0) * strength;
    var y = (2.0 * col.y - 1.0) * strength;
    let z = 2.0 * col.z - 1.0;
    if flip_y {
        y = -y;
    }
    if !finite_f32(x) || !finite_f32(y) {
        x = 0.0;
        y = 0.0;
    }
    return vec4<f32>(unit_or(f.t * x + f.b * y + n * maxf(z, 0.0), n), 0.0);
}

fn bump_normal(c: HitCtx, base: vec4<f32>, h: vec4<f32>) -> vec4<f32> {
    let n = unit_or(base.xyz, c.ns);
    let d = bump_step(c);
    let dhdu = select(0.0, (h.y - h.x) / d.x, d.x > 0.0);
    let dhdv = select(0.0, (h.z - h.x) / d.y, d.y > 0.0);
    let r1 = cross3(c.dpdv, n);
    let r2 = cross3(n, c.dpdu);
    let det = dot3(c.dpdu, r1);
    let grad = (r1 * dhdu + r2 * dhdv) * select(1.0, -1.0, det < 0.0);
    return vec4<f32>(unit_or(n * abs(det) - grad, n), 0.0);
}

fn xform2(a: vec4<f32>, sx: f32, sy: f32, cs: f32, sn: f32, ox: f32, oy: f32) -> vec4<f32> {
    let u = a.x * sx;
    let v = a.y * sy;
    return vec4<f32>(cs * u - sn * v + ox, sn * u + cs * v + oy, a.z * maxf(abs(sx), abs(sy)), a.w);
}

fn atan_p(x_in: f32) -> f32 {
    let s = select(1.0, -1.0, x_in < 0.0);
    var x = abs(x_in);
    var y = 0.0;
    if x > 2.414213562373095 {
        y = HALF_PI;
        x = -1.0 / x;
    } else if x > 0.4142135623730950 {
        y = QUARTER_PI;
        x = (x - 1.0) / (x + 1.0);
    }
    let z = x * x;
    y += (((8.05374449538e-2 * z - 1.38776856032e-1) * z + 1.99777106478e-1) * z - 3.33329491539e-1) * z * x + x;
    return s * y;
}

fn atan2_p(y: f32, x: f32) -> f32 {
    if x == 0.0 {
        if y > 0.0 {
            return HALF_PI;
        }
        if y < 0.0 {
            return -HALF_PI;
        }
        return 0.0;
    }
    var z = atan_p(y / x);
    if x < 0.0 {
        z += select(PI, -PI, y < 0.0);
    }
    return z;
}

fn asin_small(x: f32) -> f32 {
    let z = x * x;
    return ((((4.2163199048e-2 * z + 2.4181311049e-2) * z + 4.5470025998e-2) * z + 7.4953002686e-2) * z + 1.6666752422e-1) * z * x + x;
}

fn acos_p(x: f32) -> f32 {
    if x < -0.5 {
        return PI - 2.0 * asin_small(sqrt(0.5 * (1.0 + x)));
    }
    if x > 0.5 {
        return 2.0 * asin_small(sqrt(0.5 * (1.0 - x)));
    }
    return HALF_PI - asin_small(x);
}

fn project(a: vec4<f32>, kind: u32) -> vec4<f32> {
    if kind == 1u {
        let r = maxf(sqrt(a.x * a.x + a.z * a.z), 1e-3);
        return vec4<f32>(atan2_p(a.x, a.z) / TWO_PI + 0.5, a.y, a.w * maxf(1.0 / (TWO_PI * r), 1.0), 0.0);
    }
    if kind == 2u {
        let len = sqrt(a.x * a.x + a.y * a.y + a.z * a.z);
        var v = 0.5;
        if len > 0.0 {
            v = acos_p(clampf(a.y / len, -1.0, 1.0)) * INV_PI;
        }
        return vec4<f32>(atan2_p(a.x, a.z) / TWO_PI + 0.5, v, a.w * INV_PI / maxf(len, 1e-3), 0.0);
    }
    return vec4<f32>(a.x, a.y, a.w, 0.0);
}

fn ramp(pv: ProgramView, x_in: f32, at: u32, mode: u32) -> vec4<f32> {
    let want = u32(maxf(pk(pv, at), 0.0));
    let room = select(0u, (pv.nconsts - at - 1u) / 5u, pv.nconsts > at + 1u);
    let n = min(want, room);
    if n == 0u {
        return vec4<f32>(0.0);
    }
    let s = at + 1u;
    let x = select(0.0, x_in, finite_f32(x_in));
    if x <= pk(pv, s) {
        return pk4(pv, s + 1u);
    }
    for (var i = 1u; i < n; i += 1u) {
        let p1 = pk(pv, s + 5u * i);
        if x < p1 {
            let p0 = pk(pv, s + 5u * (i - 1u));
            let c0 = pk4(pv, s + 5u * (i - 1u) + 1u);
            if mode == 1u {
                return c0;
            }
            let c1 = pk4(pv, s + 5u * i + 1u);
            let span = p1 - p0;
            var t = select(1.0, (x - p0) / span, span > 0.0);
            if mode == 2u {
                t = smooth_step(0.0, 1.0, t);
            }
            return c0 + (c1 - c0) * t;
        }
    }
    return pk4(pv, s + 5u * (n - 1u) + 1u);
}

fn tex_box(pv: ProgramView, c: HitCtx, flags: u32, t: u32, a: vec4<f32>, k: u32) -> vec4<f32> {
    let fallback = pk4(pv, k);
    let sx = pk(pv, k + 4u);
    let sy = pk(pv, k + 5u);
    let cs = pk(pv, k + 6u);
    let sn = pk(pv, k + 7u);
    let ox = pk(pv, k + 8u);
    let oy = pk(pv, k + 9u);
    let blend = clampf(pk(pv, k + 10u), 0.0, 1.0) * 0.5;
    let n = select(c.n_object, c.ns, (flags & 16u) != 0u);
    let q = max(abs(n) - vec3<f32>(blend), vec3<f32>(0.0));
    let q2 = q * q;
    var w = q2 * q2;
    let sum = w.x + w.y + w.z;
    if sum > 0.0 && finite_f32(sum) {
        w = w / sum;
    } else {
        let an = abs(n);
        var d = 2u;
        if an.x > an.y {
            if an.x > an.z {
                d = 0u;
            }
        } else if an.y > an.z {
            d = 1u;
        }
        w = vec3<f32>(select(0.0, 1.0, d == 0u), select(0.0, 1.0, d == 1u), select(0.0, 1.0, d == 2u));
    }
    let wrap = flags & 3u;
    let mode = (flags >> 2u) & 3u;
    var out = vec4<f32>(0.0);
    for (var axis = 0u; axis < 3u; axis += 1u) {
        if w[axis] <= 0.0 {
            continue;
        }
        var plane = vec2<f32>(a.x, a.y);
        if axis == 0u {
            plane = vec2<f32>(a.z, a.y);
        } else if axis == 1u {
            plane = vec2<f32>(a.x, a.z);
        }
        let uv = xform2(vec4<f32>(plane, a.w, 0.0), sx, sy, cs, sn, ox, oy);
        out += tex_sample(t, uv.xy, uv.z, wrap, mode, fallback) * w[axis];
    }
    return out;
}

fn label_coords(pv: ProgramView, flags: u32, a: vec4<f32>, k: u32, nobj: vec4<f32>) -> vec4<f32> {
    let origin = vec3<f32>(pk(pv, k), pk(pv, k + 1u), pk(pv, k + 2u));
    let right = vec3<f32>(pk(pv, k + 3u), pk(pv, k + 4u), pk(pv, k + 5u));
    let up = vec3<f32>(pk(pv, k + 6u), pk(pv, k + 7u), pk(pv, k + 8u));
    let nrm = vec3<f32>(pk(pv, k + 9u), pk(pv, k + 10u), pk(pv, k + 11u));
    let d = a.xyz - origin;
    let u = dot3(d, right) + 0.5;
    let v = dot3(d, up) + 0.5;
    let w = dot3(d, nrm);
    let fu = a.w * maxf(length3(right), length3(up));
    var inside = u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0 && w >= -1.0 && w <= 1.0;
    if (flags & 1u) != 0u {
        inside = inside && dot3(nobj.xyz, normalize_or(nrm, vec3<f32>(0.0))) > 0.0;
    }
    return vec4<f32>(u, v, fu, select(0.0, 1.0, inside));
}

fn run_proc(pv: ProgramView, r: ptr<function, array<vec4<f32>, 32>>, kind: u32, output: u32, at: u32) -> vec4<f32> {
    var args: array<vec4<f32>, 12>;
    let n = min(u32(maxf(pk(pv, at), 0.0)), 12u);
    for (var j = 0u; j < n; j += 1u) {
        args[j] = reg(r, u32(pk(pv, at + 1u + j)));
    }
    return procedural(kind, output, &args, n);
}

fn fold_op(op: u32, flags: u32, a: vec4<f32>, b: vec4<f32>, c: vec4<f32>) -> vec4<f32> {
    switch op {
        case OP_SWIZZLE: {
            return vec4<f32>(a[flags & 3u], a[(flags >> 2u) & 3u], a[(flags >> 4u) & 3u], a[(flags >> 6u) & 3u]);
        }
        case OP_COMBINE: {
            return vec4<f32>(a.x, b.x, c.x, 0.0);
        }
        case OP_ADD: {
            return a + b;
        }
        case OP_SUB: {
            return a - b;
        }
        case OP_MUL: {
            return a * b;
        }
        case OP_DIV: {
            return vec4<f32>(
                select(a.x / b.x, 0.0, b.x == 0.0),
                select(a.y / b.y, 0.0, b.y == 0.0),
                select(a.z / b.z, 0.0, b.z == 0.0),
                select(a.w / b.w, 0.0, b.w == 0.0),
            );
        }
        case OP_MIN: {
            return vec4<f32>(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z), minf(a.w, b.w));
        }
        case OP_MAX: {
            return vec4<f32>(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z), maxf(a.w, b.w));
        }
        case OP_POW: {
            return vec4<f32>(
                pow_rs(maxf(a.x, 0.0), b.x),
                pow_rs(maxf(a.y, 0.0), b.y),
                pow_rs(maxf(a.z, 0.0), b.z),
                pow_rs(maxf(a.w, 0.0), b.w),
            );
        }
        case OP_LERP: {
            return a + (b - a) * c.x;
        }
        case OP_CLAMP: {
            return vec4<f32>(clampf(a.x, b.x, c.x), clampf(a.y, b.y, c.y), clampf(a.z, b.z, c.z), clampf(a.w, b.w, c.w));
        }
        case OP_INVERT: {
            return vec4<f32>(1.0) - a;
        }
        case OP_LUMINANCE: {
            return vec4<f32>(luminance(a.xyz));
        }
        case OP_PROJECT: {
            return project(a, flags);
        }
        default: {
            return vec4<f32>(0.0);
        }
    }
}

fn unit_in(v: f32, d: f32) -> f32 {
    return select(d, clampf(v, 0.0, 1.0), finite_f32(v));
}

fn ior_in(v: f32, d: f32) -> f32 {
    return select(d, clampf(v, 1.0, 4.0), finite_f32(v) && v > 0.0);
}

fn col_in(c: vec3<f32>, d: vec3<f32>) -> vec3<f32> {
    if finite_v3(c) {
        return vec3<f32>(clampf(c.x, 0.0, 1.0), clampf(c.y, 0.0, 1.0), clampf(c.z, 0.0, 1.0));
    }
    return d;
}

fn sanitize_inputs(m: ptr<function, BsdfInputs>) {
    (*m).base_weight = unit_in((*m).base_weight, 1.0);
    (*m).base_color = col_in((*m).base_color, vec3<f32>(0.8));
    (*m).base_metalness = unit_in((*m).base_metalness, 0.0);
    (*m).base_diffuse_roughness = unit_in((*m).base_diffuse_roughness, 0.0);
    (*m).specular_weight = unit_in((*m).specular_weight, 1.0);
    (*m).specular_color = col_in((*m).specular_color, vec3<f32>(1.0));
    (*m).specular_roughness = unit_in((*m).specular_roughness, 0.3);
    (*m).specular_ior = ior_in((*m).specular_ior, 1.5);
    (*m).specular_anisotropy = unit_in((*m).specular_anisotropy, 0.0);
    (*m).transmission_weight = unit_in((*m).transmission_weight, 0.0);
    (*m).transmission_color = col_in((*m).transmission_color, vec3<f32>(1.0));
    (*m).coat_weight = unit_in((*m).coat_weight, 0.0);
    (*m).coat_color = col_in((*m).coat_color, vec3<f32>(1.0));
    (*m).coat_roughness = unit_in((*m).coat_roughness, 0.0);
    (*m).coat_ior = ior_in((*m).coat_ior, 1.6);
    (*m).fuzz_weight = unit_in((*m).fuzz_weight, 0.0);
    (*m).fuzz_color = col_in((*m).fuzz_color, vec3<f32>(1.0));
    (*m).fuzz_roughness = unit_in((*m).fuzz_roughness, 0.5);
    let e = (*m).emission;
    (*m).emission = select(vec3<f32>(0.0), max(e, vec3<f32>(0.0)), finite_v3(e));
    (*m).opacity = unit_in((*m).opacity, 1.0);
    (*m).eta = (*m).specular_ior;
}

fn set_field(m: ptr<function, BsdfInputs>, field: u32, v: vec4<f32>) {
    switch field {
        case 0u: {
            (*m).base_weight = v.x;
        }
        case 1u: {
            (*m).base_color = v.xyz;
        }
        case 2u: {
            (*m).base_metalness = v.x;
        }
        case 3u: {
            (*m).base_diffuse_roughness = v.x;
        }
        case 4u: {
            (*m).specular_weight = v.x;
        }
        case 5u: {
            (*m).specular_color = v.xyz;
        }
        case 6u: {
            (*m).specular_roughness = v.x;
        }
        case 7u: {
            (*m).specular_ior = v.x;
        }
        case 8u: {
            (*m).specular_anisotropy = v.x;
        }
        case 9u: {
            (*m).transmission_weight = v.x;
        }
        case 10u: {
            (*m).transmission_color = v.xyz;
        }
        case 11u: {
            (*m).coat_weight = v.x;
        }
        case 12u: {
            (*m).coat_color = v.xyz;
        }
        case 13u: {
            (*m).coat_roughness = v.x;
        }
        case 14u: {
            (*m).coat_ior = v.x;
        }
        case 15u: {
            (*m).fuzz_weight = v.x;
        }
        case 16u: {
            (*m).fuzz_color = v.xyz;
        }
        case 17u: {
            (*m).fuzz_roughness = v.x;
        }
        case 18u: {
            (*m).emission = v.xyz;
        }
        case 19u: {
            (*m).opacity = v.x;
        }
        default: {}
    }
}

fn run_program(offset: u32, ctx: HitCtx, m: ptr<function, BsdfInputs>, ns: ptr<function, vec3<f32>>) {
    let pv = program_view(offset);
    var r: array<vec4<f32>, 32>;
    for (var pc = 0u; pc < pv.count; pc += 1u) {
        let at = pv.code + 4u * pc;
        let w0 = u32(tables[at]);
        let op = w0 & 255u;
        let dst = (w0 >> 8u) & 255u;
        let flags = (w0 >> 16u) & 255u;
        let ia = u32(tables[at + 1u]);
        let ib = u32(tables[at + 2u]);
        let ic = u32(tables[at + 3u]);
        let a = reg(&r, ia);
        var v = vec4<f32>(0.0);
        switch op {
            case OP_CONST: {
                v = pk4(pv, ia);
            }
            case OP_INPUT: {
                v = read_input(ctx, flags & 15u, flags >> 4u, ia);
            }
            case OP_RAMP: {
                v = ramp(pv, a.x, ib, flags);
            }
            case OP_XFORM2: {
                v = xform2(a, pk(pv, ib), pk(pv, ib + 1u), pk(pv, ib + 2u), pk(pv, ib + 3u), pk(pv, ib + 4u), pk(pv, ib + 5u));
            }
            case OP_TEX: {
                v = tex_sample(ib, a.xy, a.z, flags & 3u, (flags >> 2u) & 3u, pk4(pv, ic));
            }
            case OP_TEXBOX: {
                if ic + 11u <= pv.nconsts {
                    v = tex_box(pv, ctx, flags, ib, a, ic);
                }
            }
            case OP_NORMAL_MAP: {
                v = normal_map(ctx, a, reg(&r, ib).x, (flags & 1u) != 0u);
            }
            case OP_BUMP: {
                v = bump_normal(ctx, a, reg(&r, ib));
            }
            case OP_PROC: {
                v = run_proc(pv, &r, flags, ib, ia);
            }
            case OP_LABEL: {
                v = label_coords(pv, flags, a, ib, reg(&r, ic));
            }
            default: {
                v = fold_op(op, flags, a, reg(&r, ib), reg(&r, ic));
            }
        }
        if dst < PROGRAM_REGISTERS {
            r[dst] = v;
        }
    }
    for (var j = 0u; j < pv.noutputs; j += 1u) {
        let w = u32(tables[pv.outputs + j]);
        let field = w & 255u;
        let v = reg(&r, (w >> 8u) & 255u);
        if field == FIELD_NORMAL {
            let n = try_normalize(v.xyz);
            if n.ok && finite_v3(n.v) {
                *ns = n.v;
            }
        } else if field != FIELD_DISPLACEMENT {
            set_field(m, field, v);
        }
    }
    sanitize_inputs(m);
}
