const PI: f32 = 3.14159265358979323846;
const TWO_PI: f32 = 6.28318530717958647692;
const HALF_PI: f32 = 1.57079632679489661923;
const QUARTER_PI: f32 = 0.785398163397448309616;
const INV_PI: f32 = 0.318309886183790671538;
const INV_2PI: f32 = 0.159154943091895335769;
const INV_4PI: f32 = 0.0795774715459476678845;
const ONE_MINUS_EPSILON: f32 = 0.99999994;
const RAY_OFFSET_ABS: f32 = 1.0e-6;
const RAY_OFFSET_REL: f32 = 1.52587890625e-5;
const SIGN_BIT: u32 = 0x80000000u;
const EXP_BITS: u32 = 0x7f800000u;
const SC_FOUR_OVER_PI: f32 = 1.27323954473516;
const SC_DP1: f32 = 0.78515625;
const SC_DP2: f32 = 2.4187564849853515625e-4;
const SC_DP3: f32 = 3.77489497744594108e-8;

struct LocalFrame {
    t: vec3<f32>,
    b: vec3<f32>,
    n: vec3<f32>,
}

struct Normalized {
    v: vec3<f32>,
    ok: bool,
}

fn finite_f32(x: f32) -> bool {
    return (bitcast<u32>(x) & EXP_BITS) != EXP_BITS;
}

fn nan_f32(x: f32) -> bool {
    let b = bitcast<u32>(x);
    return (b & EXP_BITS) == EXP_BITS && (b & 0x007fffffu) != 0u;
}

fn finite_v3(v: vec3<f32>) -> bool {
    return finite_f32(v.x) && finite_f32(v.y) && finite_f32(v.z);
}

fn copysign_one(x: f32) -> f32 {
    return select(1.0, -1.0, (bitcast<u32>(x) & SIGN_BIT) != 0u);
}

fn maxf(a: f32, b: f32) -> f32 {
    if (nan_f32(a)) {
        return b;
    }
    if (nan_f32(b)) {
        return a;
    }
    return max(a, b);
}

fn minf(a: f32, b: f32) -> f32 {
    if (nan_f32(a)) {
        return b;
    }
    if (nan_f32(b)) {
        return a;
    }
    return min(a, b);
}

fn clampf(v: f32, lo: f32, hi: f32) -> f32 {
    return minf(maxf(v, lo), hi);
}

fn saturate_nan0(v: f32) -> f32 {
    if (v >= 0.0) {
        if (v <= 1.0) {
            return v;
        }
        return 1.0;
    }
    return 0.0;
}

fn lerpf(a: f32, b: f32, t: f32) -> f32 {
    return a + (b - a) * t;
}

fn safe_sqrt(v: f32) -> f32 {
    return sqrt(maxf(v, 0.0));
}

fn safe_acos(v: f32) -> f32 {
    return acos(clampf(v, -1.0, 1.0));
}

fn safe_asin(v: f32) -> f32 {
    return asin(clampf(v, -1.0, 1.0));
}

fn sin_cos(x: f32) -> vec2<f32> {
    let ax = abs(x);
    var j = u32(ax * SC_FOUR_OVER_PI);
    var y = f32(j);
    if ((j & 1u) == 1u) {
        j += 1u;
        y += 1.0;
    }
    j = j & 7u;
    let z = ((ax - y * SC_DP1) - y * SC_DP2) - y * SC_DP3;
    let zz = z * z;
    let ps = ((-1.9515295891e-4 * zz + 8.3321608736e-3) * zz - 1.6666654611e-1) * zz * z + z;
    let pc = ((2.443315711809948e-5 * zz - 1.388731625493765e-3) * zz + 4.166664568298827e-2) * zz * zz - 0.5 * zz + 1.0;
    let swap = j == 2u || j == 6u;
    var s = select(ps, pc, swap);
    var c = select(pc, ps, swap);
    if (j > 3u) {
        s = -s;
    }
    if (x < 0.0) {
        s = -s;
    }
    if (j == 2u || j == 4u) {
        c = -c;
    }
    return vec2<f32>(s, c);
}

fn smooth_step(e0: f32, e1: f32, x: f32) -> f32 {
    let t = saturate_nan0((x - e0) / (e1 - e0));
    return t * t * (3.0 - 2.0 * t);
}

fn dot3(a: vec3<f32>, b: vec3<f32>) -> f32 {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}

fn cross3(a: vec3<f32>, b: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);
}

fn length3(v: vec3<f32>) -> f32 {
    return sqrt(dot3(v, v));
}

fn try_normalize(v: vec3<f32>) -> Normalized {
    let l = length3(v);
    if (l > 0.0 && finite_f32(l)) {
        return Normalized(v / l, true);
    }
    return Normalized(vec3<f32>(0.0), false);
}

fn normalize_or(v: vec3<f32>, fallback: vec3<f32>) -> vec3<f32> {
    let r = try_normalize(v);
    return select(fallback, r.v, r.ok);
}

fn max_element3(v: vec3<f32>) -> f32 {
    return maxf(maxf(v.x, v.y), v.z);
}

fn is_black3(c: vec3<f32>) -> bool {
    return c.x == 0.0 && c.y == 0.0 && c.z == 0.0;
}

fn non_negative3(c: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(select(0.0, c.x, c.x > 0.0), select(0.0, c.y, c.y > 0.0), select(0.0, c.z, c.z > 0.0));
}

fn clamp01_3(c: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(clampf(c.x, 0.0, 1.0), clampf(c.y, 0.0, 1.0), clampf(c.z, 0.0, 1.0));
}

fn max3s(c: vec3<f32>, s: f32) -> vec3<f32> {
    return vec3<f32>(maxf(c.x, s), maxf(c.y, s), maxf(c.z, s));
}

fn orthonormal_basis(n: vec3<f32>) -> LocalFrame {
    let sign = copysign_one(n.z);
    let a = -1.0 / (sign + n.z);
    let b = n.x * n.y * a;
    let t = vec3<f32>(1.0 + sign * n.x * n.x * a, sign * b, -sign * n.x);
    let bt = vec3<f32>(b, sign + n.y * n.y * a, -n.y);
    return LocalFrame(t, bt, n);
}

fn frame_from_normal(n: vec3<f32>) -> LocalFrame {
    return orthonormal_basis(n);
}

fn frame_from_normal_tangent(n: vec3<f32>, tangent: vec3<f32>) -> LocalFrame {
    let r = try_normalize(tangent - n * dot3(n, tangent));
    if (r.ok) {
        return LocalFrame(r.v, cross3(n, r.v), n);
    }
    return orthonormal_basis(n);
}

fn to_local(f: LocalFrame, v: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(dot3(v, f.t), dot3(v, f.b), dot3(v, f.n));
}

fn to_world(f: LocalFrame, v: vec3<f32>) -> vec3<f32> {
    return f.t * v.x + f.b * v.y + f.n * v.z;
}

fn reflect_about(wo: vec3<f32>, n: vec3<f32>) -> vec3<f32> {
    return n * (2.0 * dot3(wo, n)) - wo;
}

fn spherical_direction(sin_theta: f32, cos_theta: f32, phi: f32) -> vec3<f32> {
    let st = clampf(sin_theta, -1.0, 1.0);
    let sc = sin_cos(phi);
    return vec3<f32>(st * sc.y, st * sc.x, clampf(cos_theta, -1.0, 1.0));
}

fn spherical_theta(v: vec3<f32>) -> f32 {
    return safe_acos(v.z);
}

fn spherical_phi(v: vec3<f32>) -> f32 {
    let p = atan2(v.y, v.x);
    return select(p, p + TWO_PI, p < 0.0);
}

fn equirect_uv_from_dir(d: vec3<f32>) -> vec2<f32> {
    let u = 0.5 + atan2(d.x, -d.z) * INV_2PI;
    let v = safe_acos(d.y) * INV_PI;
    return vec2<f32>(u - floor(u), v);
}

fn dir_from_equirect_uv(uv: vec2<f32>) -> vec3<f32> {
    let phi = (uv.x - 0.5) * TWO_PI;
    let theta = uv.y * PI;
    let t = sin_cos(theta);
    let p = sin_cos(phi);
    return vec3<f32>(t.x * p.x, t.y, -t.x * p.y);
}

fn concentric_disk(u: vec2<f32>) -> vec2<f32> {
    let o = vec2<f32>(2.0 * u.x - 1.0, 2.0 * u.y - 1.0);
    if (o.x == 0.0 && o.y == 0.0) {
        return vec2<f32>(0.0);
    }
    var r: f32;
    var theta: f32;
    if (abs(o.x) > abs(o.y)) {
        r = o.x;
        theta = QUARTER_PI * (o.y / o.x);
    } else {
        r = o.y;
        theta = HALF_PI - QUARTER_PI * (o.x / o.y);
    }
    let sc = sin_cos(theta);
    return vec2<f32>(r * sc.y, r * sc.x);
}

fn cosine_hemisphere(u: vec2<f32>) -> vec3<f32> {
    let d = concentric_disk(u);
    return vec3<f32>(d.x, d.y, safe_sqrt(1.0 - d.x * d.x - d.y * d.y));
}

fn cosine_hemisphere_pdf(cos_theta: f32) -> f32 {
    return maxf(cos_theta, 0.0) * INV_PI;
}

fn uniform_hemisphere(u: vec2<f32>) -> vec3<f32> {
    let z = u.x;
    let r = safe_sqrt(1.0 - z * z);
    let sc = sin_cos(TWO_PI * u.y);
    return vec3<f32>(r * sc.y, r * sc.x, z);
}

fn uniform_hemisphere_pdf() -> f32 {
    return INV_2PI;
}

fn uniform_sphere(u: vec2<f32>) -> vec3<f32> {
    let z = 1.0 - 2.0 * u.x;
    let r = safe_sqrt(1.0 - z * z);
    let sc = sin_cos(TWO_PI * u.y);
    return vec3<f32>(r * sc.y, r * sc.x, z);
}

fn uniform_sphere_pdf() -> f32 {
    return INV_4PI;
}

fn uniform_cone(u: vec2<f32>, cos_max: f32) -> vec3<f32> {
    let z = 1.0 - u.x * (1.0 - cos_max);
    let r = safe_sqrt(1.0 - z * z);
    let sc = sin_cos(TWO_PI * u.y);
    return vec3<f32>(r * sc.y, r * sc.x, z);
}

fn uniform_cone_pdf(cos_max: f32) -> f32 {
    let s = TWO_PI * (1.0 - cos_max);
    return select(0.0, 1.0 / s, s > 0.0);
}

fn uniform_triangle(u: vec2<f32>) -> vec3<f32> {
    let su = safe_sqrt(u.x);
    let b0 = 1.0 - su;
    let b1 = u.y * su;
    return vec3<f32>(b0, b1, 1.0 - b0 - b1);
}

fn balance_heuristic(nf: f32, f_pdf: f32, ng: f32, g_pdf: f32) -> f32 {
    let f = nf * f_pdf;
    let g = ng * g_pdf;
    return select(0.0, f / (f + g), f + g > 0.0);
}

fn power_heuristic(nf: f32, f_pdf: f32, ng: f32, g_pdf: f32) -> f32 {
    let f = nf * f_pdf;
    let g = ng * g_pdf;
    if (!finite_f32(f) && !nan_f32(f)) {
        return 1.0;
    }
    let f2 = f * f;
    let g2 = g * g;
    if (f2 + g2 > 0.0) {
        return f2 / (f2 + g2);
    }
    return 0.0;
}

fn offset_ray_origin(p: vec3<f32>, ng: vec3<f32>, dir: vec3<f32>) -> vec3<f32> {
    let d = RAY_OFFSET_ABS + RAY_OFFSET_REL * max_element3(abs(p));
    let n = select(ng, -ng, dot3(ng, dir) < 0.0);
    return p + n * d;
}
