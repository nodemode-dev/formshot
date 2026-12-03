struct Spaces {
    acescg_to_srgb: mat3x3<f32>,
    ap1_to_rec2020: mat3x3<f32>,
    rec2020_to_rec709: mat3x3<f32>,
    agx_inset: mat3x3<f32>,
    agx_outset: mat3x3<f32>,
    ap1_to_ap0: mat3x3<f32>,
    ap0_to_ap1: mat3x3<f32>,
    ap1_to_xyz: mat3x3<f32>,
    odt_to_rec709: mat3x3<f32>,
    rrt_sat: mat3x3<f32>,
    odt_sat: mat3x3<f32>,
    ap1_y: vec4<f32>,
    agx: vec4<f32>,
    rrt_k: vec4<f32>,
    rrt_k2: vec4<f32>,
    odt_k: vec4<f32>,
    odt_k2: vec4<f32>,
    srgb_q: array<vec4<f32>, 64>,
    aces_q: array<vec4<f32>, 64>,
}

@group(0) @binding(4) var<uniform> spaces: Spaces;
@group(0) @binding(9) var<storage, read> lut: array<f32>;

const LUMA: vec3<f32> = vec3<f32>(0.27222872, 0.67408177, 0.05368952);
const HALF_MIN: f32 = 5.9604645e-8;
const HALF_MAX: f32 = 65504.0;
const ACES_TINY: f32 = 1.0e-10;

fn lum(c: vec3<f32>) -> f32 {
    return LUMA.x * c.x + LUMA.y * c.y + LUMA.z * c.z;
}

fn smooth_mask(e0: f32, inv_width: f32, x: f32) -> f32 {
    let t = clamp((x - e0) * inv_width, 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
}

fn grade(c0: vec3<f32>) -> vec3<f32> {
    var c = c0;
    if (look.grade & 1u) != 0u {
        c = look.wb * c;
    }
    if (look.grade & 2u) != 0u {
        let y = lum(c);
        var ev = -100.0;
        if y > 1.0e-30 {
            ev = log2(max(y, 1.0e-30) * (1.0 / 0.18));
        }
        let bs = smooth_mask(-8.0, 0.25, ev);
        let sm = smooth_mask(-2.5, 0.4, ev);
        let mh = smooth_mask(0.0, 0.4, ev);
        let hw = smooth_mask(3.0, 0.25, ev);
        let m = vec4<f32>(1.0 - bs, bs - sm, mh - hw, hw);
        let t = look.tones;
        c = c * exp2(t.x * m.x + t.y * m.y + t.z * m.z + t.w * m.w);
    }
    if (look.grade & 4u) != 0u {
        let y = lum(c);
        c = vec3<f32>(y) + look.grading.x * (c - vec3<f32>(y));
    }
    if (look.grade & 8u) != 0u {
        let g = look.grading.y;
        var o = vec3<f32>(0.0);
        for (var i = 0u; i < 3u; i++) {
            let v = c[i];
            if v > 0.0 {
                o[i] = 0.18 * exp2(clamp(g * log2(max(v, 1.0e-30) * (1.0 / 0.18)), -126.0, 127.0));
            }
        }
        c = o;
    }
    return c;
}

fn threshold(table: u32, i: u32) -> f32 {
    if table == 1u {
        return spaces.aces_q[i / 4u][i % 4u];
    }
    return spaces.srgb_q[i / 4u][i % 4u];
}

fn code(x: f32, table: u32) -> f32 {
    var v = 0.0;
    if x > 0.0 {
        v = min(x, 1.0);
    }
    var k = 0u;
    for (var s = 128u; s > 0u; s = s >> 1u) {
        if threshold(table, k + s) <= v {
            k += s;
        }
    }
    return f32(k);
}

fn codes(c: vec3<f32>, table: u32) -> vec3<f32> {
    return vec3<f32>(code(c.x, table), code(c.y, table), code(c.z, table));
}

fn plain(v: f32) -> f32 {
    let t = v * 255.0 + 0.5;
    if !(t > 0.0) {
        return 0.0;
    }
    return floor(min(t, 255.0));
}

fn plains(c: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(plain(c.x), plain(c.y), plain(c.z));
}

fn pbr_neutral(c: vec3<f32>) -> vec3<f32> {
    let start = 0.8 - 0.04;
    let desat = 0.15;
    let x = min(min(c.x, c.y), c.z);
    var offset = 0.04;
    if x < 0.08 {
        offset = x - 6.25 * x * x;
    }
    let v = c - vec3<f32>(offset);
    let peak = max(max(v.x, v.y), v.z);
    if peak < start {
        return v;
    }
    let d = 1.0 - start;
    let new_peak = 1.0 - d * d / (peak + d - start);
    let k = new_peak / peak;
    let g = 1.0 - 1.0 / (desat * (peak - new_peak) + 1.0);
    return v * k * (1.0 - g) + vec3<f32>(new_peak * g);
}

fn agx_sigmoid(x: f32) -> f32 {
    let a = spaces.agx;
    var s = a.w;
    if x < a.x {
        s = a.z;
    }
    let z = 2.4 * (x - a.x) / s;
    if !(z > 0.0) {
        return a.y;
    }
    return s * (z / pow(1.0 + pow(z, 1.5), 1.0 / 1.5)) + a.y;
}

fn agx_hue(c: vec3<f32>) -> f32 {
    let mx = max(max(c.x, c.y), c.z);
    let d = mx - min(min(c.x, c.y), c.z);
    if !(d > 0.0) {
        return -1.0;
    }
    var h: f32;
    if c.x == mx {
        h = (c.y - c.z) / d;
    } else if c.y == mx {
        h = 2.0 + (c.z - c.x) / d;
    } else {
        h = 4.0 + (c.x - c.y) / d;
    }
    if h < 0.0 {
        h = h + 6.0;
    }
    return h / 6.0;
}

fn agx_with_hue(c: vec3<f32>, h0: f32) -> vec3<f32> {
    let v = max(max(c.x, c.y), c.z);
    let mn = min(min(c.x, c.y), c.z);
    if v <= 0.0 {
        return c;
    }
    let s = (v - mn) / v;
    var h = h0 - trunc(h0);
    if h < 0.0 {
        h = h + 1.0;
    }
    let h6 = h * 6.0;
    let i = min(i32(h6), 5);
    let f = h6 - f32(i);
    let p = v * (1.0 - s);
    let q = v * (1.0 - s * f);
    let t = v * (1.0 - s * (1.0 - f));
    switch i {
        case 0: { return vec3<f32>(v, t, p); }
        case 1: { return vec3<f32>(q, v, p); }
        case 2: { return vec3<f32>(p, v, t); }
        case 3: { return vec3<f32>(p, q, v); }
        case 4: { return vec3<f32>(t, p, v); }
        default: { return vec3<f32>(v, p, q); }
    }
}

fn agx_formed(v: f32) -> f32 {
    let n = clamp((log2(max(v, 1.0e-10) * (1.0 / 0.18)) + 10.0) / 16.5, 0.0, 1.0);
    let y = clamp(agx_sigmoid(n), 0.0, 1.0);
    if y <= 0.0 {
        return 0.0;
    }
    return pow(y, 2.4);
}

fn agx_linear(rec2020: vec3<f32>) -> vec3<f32> {
    let inset = spaces.agx_inset * max(rec2020, vec3<f32>(0.0));
    let h1 = agx_hue(inset);
    let formed = vec3<f32>(agx_formed(inset.x), agx_formed(inset.y), agx_formed(inset.z));
    var mixed = formed;
    var h2 = agx_hue(formed);
    if h1 >= 0.0 && h2 >= 0.0 {
        if h2 - h1 > 0.5 {
            h2 = h2 - 1.0;
        } else if h2 - h1 < -0.5 {
            h2 = h2 + 1.0;
        }
        mixed = agx_with_hue(formed, h1 + 0.4 * (h2 - h1));
    }
    let o = clamp(spaces.agx_outset * mixed, vec3<f32>(0.0), vec3<f32>(1.0));
    return clamp(spaces.rec2020_to_rec709 * o, vec3<f32>(0.0), vec3<f32>(1.0));
}

const RRT_LOW: array<f32, 6> = array<f32, 6>(-4.0, -4.0, -3.1573766, -0.48525, 1.8477325, 1.8477325);
const RRT_HIGH: array<f32, 6> = array<f32, 6>(-0.71854824, 2.0810306, 3.668124, 4.0, 4.0, 4.0);
const ODT_LOW: array<f32, 10> = array<f32, 10>(-1.69897, -1.69897, -1.4779, -1.2291, -0.8648, -0.448, 0.00518, 0.45110803, 0.9113744, 0.9113744);
const ODT_HIGH: array<f32, 10> = array<f32, 10>(0.5154387, 0.8470438, 1.1358, 1.3802, 1.5197, 1.5985, 1.6467, 1.6746091, 1.6878733, 1.6878733);
const LOG10_2: f32 = 0.30102999566;
const LOG2_10: f32 = 3.32192809489;

fn quad(c0: f32, c1: f32, c2: f32, t: f32) -> f32 {
    return t * t * (0.5 * c0 - c1 + 0.5 * c2) + t * (-c0 + c1) + (0.5 * c0 + 0.5 * c1);
}

fn rrt_spline(x: f32) -> f32 {
    let k = spaces.rrt_k;
    let k2 = spaces.rrt_k2;
    let logx = log2(max(x, HALF_MIN)) * LOG10_2;
    var logy: f32;
    if logx <= k.x {
        logy = logx * k2.y + (k.w - k2.y * k.x);
    } else if logx < k.y {
        let kc = 3.0 * (logx - k.x) / (k.y - k.x);
        let j = min(u32(kc), 3u);
        logy = quad(RRT_LOW[j], RRT_LOW[j + 1u], RRT_LOW[j + 2u], kc - f32(j));
    } else if logx < k.z {
        let kc = 3.0 * (logx - k.y) / (k.z - k.y);
        let j = min(u32(kc), 3u);
        logy = quad(RRT_HIGH[j], RRT_HIGH[j + 1u], RRT_HIGH[j + 2u], kc - f32(j));
    } else {
        logy = logx * k2.z + (k2.x - k2.z * k.z);
    }
    return exp2(logy * LOG2_10);
}

fn odt_spline(x: f32) -> f32 {
    let k = spaces.odt_k;
    let k2 = spaces.odt_k2;
    let logx = log2(max(x, HALF_MIN)) * LOG10_2;
    var logy: f32;
    if logx <= k.x {
        logy = logx * k2.y + (k.w - k2.y * k.x);
    } else if logx < k.y {
        let kc = 7.0 * (logx - k.x) / (k.y - k.x);
        let j = min(u32(kc), 7u);
        logy = quad(ODT_LOW[j], ODT_LOW[j + 1u], ODT_LOW[j + 2u], kc - f32(j));
    } else if logx < k.z {
        let kc = 7.0 * (logx - k.y) / (k.z - k.y);
        let j = min(u32(kc), 7u);
        logy = quad(ODT_HIGH[j], ODT_HIGH[j + 1u], ODT_HIGH[j + 2u], kc - f32(j));
    } else {
        logy = logx * k2.z + (k2.x - k2.z * k.z);
    }
    return exp2(logy * LOG2_10);
}

fn aces_pair(x: f32) -> f32 {
    return odt_spline(rrt_spline(clamp(x, 3.8146973e-6, 65536.0)));
}

fn aces_saturation(c: vec3<f32>) -> f32 {
    let mx = max(max(c.x, c.y), c.z);
    let mn = min(min(c.x, c.y), c.z);
    return (max(mx, ACES_TINY) - max(mn, ACES_TINY)) / max(mx, 1.0e-2);
}

fn aces_yc(c: vec3<f32>) -> f32 {
    let chroma = sqrt(max(c.z * (c.z - c.y) + c.y * (c.y - c.x) + c.x * (c.x - c.z), 0.0));
    return (c.z + c.y + c.x + 1.75 * chroma) / 3.0;
}

fn sigmoid_shaper(x: f32) -> f32 {
    let t = max(1.0 - abs(x / 2.0), 0.0);
    var sign = 0.0;
    if x > 0.0 {
        sign = 1.0;
    } else if x < 0.0 {
        sign = -1.0;
    }
    return (1.0 + sign * (1.0 - t * t)) / 2.0;
}

fn glow_fwd(yc: f32, gain: f32, mid: f32) -> f32 {
    if yc <= 2.0 / 3.0 * mid {
        return gain;
    }
    if yc >= 2.0 * mid {
        return 0.0;
    }
    return gain * (mid / yc - 0.5);
}

fn cubic_basis_shaper(x: f32, w: f32) -> f32 {
    if !(x > -w / 2.0 && x < w / 2.0) {
        return 0.0;
    }
    let kc = (x + w / 2.0) * 4.0 / w;
    let j = u32(kc);
    let t = kc - f32(j);
    var y: f32;
    switch j {
        case 3u: { y = t * t * t * (-1.0 / 6.0) + t * t * (3.0 / 6.0) + t * (-3.0 / 6.0) + 1.0 / 6.0; }
        case 2u: { y = t * t * t * (3.0 / 6.0) + t * t * (-6.0 / 6.0) + t * 0.0 + 4.0 / 6.0; }
        case 1u: { y = t * t * t * (-3.0 / 6.0) + t * t * (3.0 / 6.0) + t * (3.0 / 6.0) + 1.0 / 6.0; }
        case 0u: { y = t * t * t * (1.0 / 6.0); }
        default: { return 0.0; }
    }
    return y * 1.5;
}

fn sweeteners(aces: vec3<f32>) -> vec3<f32> {
    var a = aces;
    let sat = aces_saturation(a);
    let s = sigmoid_shaper((sat - 0.4) / 0.2);
    let glow = 1.0 + glow_fwd(aces_yc(a), 0.05 * s, 0.08);
    a = a * glow;
    let u = 2.0 * a.x - a.y - a.z;
    let v = 1.7320508 * (a.y - a.z);
    if u > 0.0 && abs(v) < 2.4142136 * u {
        var h = atan2(v, u) * 57.29577951308232;
        if h < 0.0 {
            h = h + 360.0;
        }
        if h < -180.0 {
            h = h + 360.0;
        } else if h > 180.0 {
            h = h - 360.0;
        }
        let hw = cubic_basis_shaper(h, 135.0);
        a.x = a.x + hw * sat * (0.03 - a.x) * (1.0 - 0.82);
    }
    a = max(a, vec3<f32>(0.0));
    let pre = clamp(spaces.ap0_to_ap1 * a, vec3<f32>(0.0), vec3<f32>(HALF_MAX));
    return spaces.rrt_sat * pre;
}

fn aces_linear(acescg: vec3<f32>) -> vec3<f32> {
    let pre = sweeteners(spaces.ap1_to_ap0 * acescg);
    let post = vec3<f32>(aces_pair(pre.x), aces_pair(pre.y), aces_pair(pre.z));
    var lin = (post - vec3<f32>(0.02)) / (48.0 - 0.02);
    let y = dot(spaces.ap1_y.xyz, lin);
    if y > 0.0 {
        lin = lin * exp2((0.9811 - 1.0) * log2(y));
    } else {
        lin = vec3<f32>(0.0);
    }
    lin = spaces.odt_sat * lin;
    let xyz = spaces.ap1_to_xyz * lin;
    return clamp(spaces.odt_to_rec709 * xyz, vec3<f32>(0.0), vec3<f32>(1.0));
}

fn lut_node(r: u32, g: u32, b: u32) -> vec3<f32> {
    let n = u32(look.shaper.w);
    let i = ((b * n + g) * n + r) * 3u;
    return vec3<f32>(lut[i], lut[i + 1u], lut[i + 2u]);
}

fn ocio_lut(c: vec3<f32>) -> vec3<f32> {
    let n = u32(look.shaper.w);
    let top = f32(n - 1u);
    let u = clamp((log2(max(c, vec3<f32>(0.0)) + vec3<f32>(look.shaper.x)) - vec3<f32>(look.shaper.y)) * look.shaper.z, vec3<f32>(0.0), vec3<f32>(1.0)) * top;
    let i = min(vec3<u32>(floor(u)), vec3<u32>(n - 2u));
    let f = u - vec3<f32>(i);
    let c000 = lut_node(i.x, i.y, i.z);
    let c111 = lut_node(i.x + 1u, i.y + 1u, i.z + 1u);
    if f.x >= f.y {
        if f.y >= f.z {
            return (1.0 - f.x) * c000 + (f.x - f.y) * lut_node(i.x + 1u, i.y, i.z) + (f.y - f.z) * lut_node(i.x + 1u, i.y + 1u, i.z) + f.z * c111;
        }
        if f.x >= f.z {
            return (1.0 - f.x) * c000 + (f.x - f.z) * lut_node(i.x + 1u, i.y, i.z) + (f.z - f.y) * lut_node(i.x + 1u, i.y, i.z + 1u) + f.y * c111;
        }
        return (1.0 - f.z) * c000 + (f.z - f.x) * lut_node(i.x, i.y, i.z + 1u) + (f.x - f.y) * lut_node(i.x + 1u, i.y, i.z + 1u) + f.y * c111;
    }
    if f.x >= f.z {
        return (1.0 - f.y) * c000 + (f.y - f.x) * lut_node(i.x, i.y + 1u, i.z) + (f.x - f.z) * lut_node(i.x + 1u, i.y + 1u, i.z) + f.z * c111;
    }
    if f.y >= f.z {
        return (1.0 - f.y) * c000 + (f.y - f.z) * lut_node(i.x, i.y + 1u, i.z) + (f.z - f.x) * lut_node(i.x, i.y + 1u, i.z + 1u) + f.x * c111;
    }
    return (1.0 - f.z) * c000 + (f.z - f.y) * lut_node(i.x, i.y, i.z + 1u) + (f.y - f.x) * lut_node(i.x, i.y + 1u, i.z + 1u) + f.x * c111;
}

fn display_codes(c: vec3<f32>) -> vec3<f32> {
    let s = max(spaces.acescg_to_srgb * c, vec3<f32>(0.0));
    switch look.tone {
        case 1u: { return codes(agx_linear(spaces.ap1_to_rec2020 * c), 0u); }
        case 2u: { return codes(aces_linear(c), 1u); }
        case 3u: { return codes(s, 0u); }
        case 4u: { return plains(min(s, vec3<f32>(1.0))); }
        case 5u: { return plains(ocio_lut(c)); }
        default: { return codes(pbr_neutral(s), 0u); }
    }
}

@compute @workgroup_size(8, 8, 1)
fn display(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= look.width || gid.y >= look.height {
        return;
    }
    let p = img[step.src + gid.y * look.width + gid.x];
    let a = plain(p.w) / 255.0;
    let d = display_codes(p.xyz) / 255.0;
    var out = vec4<f32>(d, a);
    if look.premultiply != 0u {
        out = vec4<f32>(d * a, a);
    }
    textureStore(picture, vec2<i32>(i32(gid.x), i32(gid.y)), out);
}
