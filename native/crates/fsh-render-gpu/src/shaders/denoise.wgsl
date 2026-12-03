struct DnParams {
    width: u32,
    height: u32,
    step: u32,
    records: u32,
    wide: u32,
    use_depth: u32,
    pad0: u32,
    pad1: u32,
    sigma_l: f32,
    sigma_a: f32,
    sigma_z: f32,
    firefly: f32,
    z_lo: f32,
    z_hi: f32,
    strength: f32,
    pad2: f32,
}

@group(0) @binding(0) var<uniform> prm: DnParams;
@group(0) @binding(1) var<storage, read> accum: array<vec4<f32>>;
@group(0) @binding(2) var<storage, read_write> guide_a: array<vec4<f32>>;
@group(0) @binding(3) var<storage, read_write> guide_n: array<vec4<f32>>;
@group(0) @binding(4) var<storage, read_write> extra: array<vec4<f32>>;
@group(0) @binding(5) var<storage, read_write> wsrc: array<vec4<f32>>;
@group(0) @binding(6) var<storage, read_write> wdst: array<vec4<f32>>;
@group(0) @binding(7) var<storage, read_write> light: array<vec4<f32>>;
@group(0) @binding(8) var<storage, read_write> flags: array<atomic<u32>, 4>;

const LUMA_R: f32 = 0.27222872;
const LUMA_G: f32 = 0.67408177;
const LUMA_B: f32 = 0.05368952;
const ALBEDO_FLOOR: f32 = 0.03;
const EPS_LUM: f32 = 1.0e-4;
const EPS_DEPTH: f32 = 1.0e-3;
const SURFACE_NORMAL: f32 = 0.5;
const MAX_EXPONENT: f32 = 30.0;
const LOG2_E: f32 = 1.4426950408889634;
const LN_2: f32 = 0.6931471805599453;
const RAY_MASK: u32 = 0x7fffffffu;
const NOISY_FLAG: u32 = 0xfffffffcu;

fn luma(c: vec3<f32>) -> f32 {
    return LUMA_R * c.x + LUMA_G * c.y + LUMA_B * c.z;
}

fn finite(v: f32) -> bool {
    return (bitcast<u32>(v) & 0x7f800000u) != 0x7f800000u;
}

fn nan(v: f32) -> bool {
    return (bitcast<u32>(v) & 0x7fffffffu) > 0x7f800000u;
}

fn clean(v: f32) -> f32 {
    if finite(v) {
        return max(v, 0.0);
    }
    return 0.0;
}

fn clean3(c: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(clean(c.x), clean(c.y), clean(c.z));
}

fn exp_neg(x0: f32) -> f32 {
    if nan(x0) || x0 >= 87.0 {
        return 0.0;
    }
    let x = max(x0, 0.0);
    let t = x * LOG2_E;
    let i = i32(t);
    let v = -((t - f32(i)) * LN_2);
    let p = 1.0 + v * (1.0 + v * (0.5 + v * (1.0 / 6.0 + v * (1.0 / 24.0 + v * (1.0 / 120.0 + v * (1.0 / 720.0 + v * (1.0 / 5040.0)))))));
    return p * bitcast<f32>(u32(127 - i) << 23u);
}

fn normal_weight(a: vec3<f32>, b: vec3<f32>) -> f32 {
    var d = max(a.x * b.x + a.y * b.y + a.z * b.z, 0.0);
    d = d * d;
    d = d * d;
    d = d * d;
    d = d * d;
    d = d * d;
    d = d * d;
    return d * d;
}

fn k3(k: i32) -> f32 {
    if k == 1 {
        return 0.5;
    }
    return 0.25;
}

fn k5(k: i32) -> f32 {
    if k == 2 {
        return 0.375;
    }
    if k == 1 || k == 3 {
        return 0.25;
    }
    return 0.0625;
}

struct Mean {
    radiance: vec3<f32>,
    alpha: f32,
    variance: f32,
    albedo: vec3<f32>,
    normal: vec3<f32>,
    depth: f32,
    hit_fraction: f32,
    count: u32,
    rays: u32,
}

fn mean_at(i: u32) -> Mean {
    let base = i * prm.records * 4u;
    let r0 = accum[base];
    let r1 = accum[base + 1u];
    let r2 = accum[base + 2u];
    let r3 = bitcast<vec4<u32>>(accum[base + 3u]);
    var m: Mean;
    m.radiance = vec3<f32>(0.0);
    m.alpha = 0.0;
    m.variance = 0.0;
    m.albedo = vec3<f32>(0.0);
    m.normal = vec3<f32>(0.0);
    m.depth = 0.0;
    m.hit_fraction = 0.0;
    m.count = r3.y;
    m.rays = r3.w & RAY_MASK;
    if r3.y == 0u {
        return m;
    }
    let n = f32(r3.y);
    let rn = 1.0 / n;
    m.radiance = vec3<f32>(r0.x * rn, r0.y * rn, r0.z * rn);
    m.alpha = r0.w / n;
    let l = luma(m.radiance);
    m.variance = max(r1.w / n - l * l, 0.0) / n;
    if r3.x > 0u {
        let k = f32(r3.x);
        let rk = 1.0 / k;
        m.albedo = vec3<f32>(r1.x * rk, r1.y * rk, r1.z * rk);
        let len = sqrt(r2.x * r2.x + r2.y * r2.y + r2.z * r2.z);
        if len > 0.0 && finite(len) {
            let rl = 1.0 / len;
            m.normal = vec3<f32>(r2.x * rl, r2.y * rl, r2.z * rl);
        }
        m.depth = r2.w / k;
    }
    m.hit_fraction = f32(r3.x) / n;
    return m;
}

fn index_of(gid: vec3<u32>) -> i32 {
    if gid.x >= prm.width || gid.y >= prm.height {
        return -1;
    }
    return i32(gid.y * prm.width + gid.x);
}

fn inside(x: i32, y: i32) -> bool {
    return x >= 0 && y >= 0 && x < i32(prm.width) && y < i32(prm.height);
}

fn at(x: i32, y: i32) -> u32 {
    return u32(y) * prm.width + u32(x);
}

fn surface(i: u32) -> bool {
    return guide_n[i].w > 0.5;
}

@compute @workgroup_size(8, 8, 1)
fn unpack(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let m = mean_at(i);
    let f = m.hit_fraction;
    let a = clean3(vec3<f32>(m.albedo.x * f, m.albedo.y * f, m.albedo.z * f));
    var v = vec3<f32>(m.normal.x * f, m.normal.y * f, m.normal.z * f);
    v = vec3<f32>(select(0.0, v.x, finite(v.x)), select(0.0, v.y, finite(v.y)), select(0.0, v.z, finite(v.z)));
    let len = sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
    var nrm = vec3<f32>(0.0);
    if len > SURFACE_NORMAL {
        nrm = vec3<f32>(v.x / len, v.y / len, v.z / len);
    }
    let surf = nrm.x != 0.0 || nrm.y != 0.0 || nrm.z != 0.0;
    var z = 0.0;
    if prm.use_depth != 0u {
        z = clean(m.depth);
    }
    guide_a[i] = vec4<f32>(min(a, vec3<f32>(1.0)), z);
    guide_n[i] = vec4<f32>(nrm, select(0.0, 1.0, surf));
    extra[i] = vec4<f32>(0.0, 0.0, clean(m.variance), m.alpha);
    if m.count > 0u {
        atomicMax(&flags[0], ~m.count);
    }
    if m.rays > 0u {
        let old = atomicAdd(&flags[1], m.rays);
        if old > 0xffffffffu - m.rays {
            atomicAdd(&flags[2], 1u);
        }
    }
}

@compute @workgroup_size(8, 8, 1)
fn prefilter(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let ga = guide_a[i];
    let gn = guide_n[i];
    if atomicLoad(&flags[0]) < NOISY_FLAG {
        wsrc[i] = ga;
        wdst[i] = gn;
        return;
    }
    let x = i32(gid.x);
    let y = i32(gid.y);
    let si = surface(i);
    var sa = vec3<f32>(0.0);
    var sn = vec3<f32>(0.0);
    var ws = 0.0;
    for (var ky = 0; ky < 3; ky += 1) {
        let yy = y + ky - 1;
        if yy < 0 || yy >= i32(prm.height) {
            continue;
        }
        for (var kx = 0; kx < 3; kx += 1) {
            let xx = x + kx - 1;
            if xx < 0 || xx >= i32(prm.width) {
                continue;
            }
            let j = at(xx, yy);
            if surface(j) != si {
                continue;
            }
            let k = k3(kx) * k3(ky);
            let aj = guide_a[j];
            let nj = guide_n[j];
            sa = vec3<f32>(sa.x + k * aj.x, sa.y + k * aj.y, sa.z + k * aj.z);
            sn = vec3<f32>(sn.x + k * nj.x, sn.y + k * nj.y, sn.z + k * nj.z);
            ws += k;
        }
    }
    wsrc[i] = vec4<f32>(sa.x / ws, sa.y / ws, sa.z / ws, ga.w);
    let v = vec3<f32>(sn.x / ws, sn.y / ws, sn.z / ws);
    let len = sqrt(v.x * v.x + v.y * v.y + v.z * v.z);
    var o = vec3<f32>(0.0);
    if si && len > 0.0 {
        o = vec3<f32>(v.x / len, v.y / len, v.z / len);
    }
    wdst[i] = vec4<f32>(o, gn.w);
}

fn least_side(have_a: bool, a: f32, have_b: bool, b: f32) -> f32 {
    if have_a && have_b {
        return min(a, b);
    }
    if have_a {
        return a;
    }
    if have_b {
        return b;
    }
    return 0.0;
}

fn divisor(i: u32) -> vec3<f32> {
    if surface(i) {
        let a = guide_a[i].xyz;
        return vec3<f32>(max(a.x, ALBEDO_FLOOR), max(a.y, ALBEDO_FLOOR), max(a.z, ALBEDO_FLOOR));
    }
    return vec3<f32>(1.0);
}

@compute @workgroup_size(8, 8, 1)
fn prepare(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let x = i32(gid.x);
    let y = i32(gid.y);
    let si = surface(i);
    var g = vec2<f32>(0.0);
    if prm.use_depth != 0u && si {
        let zi = guide_a[i].w;
        let hl = x > 0 && surface(at(x - 1, y));
        let hr = x + 1 < i32(prm.width) && surface(at(x + 1, y));
        let hu = y > 0 && surface(at(x, y - 1));
        let hd = y + 1 < i32(prm.height) && surface(at(x, y + 1));
        var dl = 0.0;
        var dr = 0.0;
        var du = 0.0;
        var dd = 0.0;
        if hl {
            dl = abs(guide_a[at(x - 1, y)].w - zi);
        }
        if hr {
            dr = abs(guide_a[at(x + 1, y)].w - zi);
        }
        if hu {
            du = abs(guide_a[at(x, y - 1)].w - zi);
        }
        if hd {
            dd = abs(guide_a[at(x, y + 1)].w - zi);
        }
        g = vec2<f32>(least_side(hl, dl, hr, dr), least_side(hu, du, hd, dd));
    }
    let e = extra[i];
    extra[i] = vec4<f32>(g, e.z, e.w);
    let d = divisor(i);
    let c = clean3(mean_at(i).radiance);
    let l = vec3<f32>(c.x / d.x, c.y / d.y, c.z / d.z);
    var var0 = 0.0;
    if si {
        let dl = max(luma(d), ALBEDO_FLOOR);
        var0 = e.z / (dl * dl);
    }
    wsrc[i] = vec4<f32>(l, var0);
}

@compute @workgroup_size(8, 8, 1)
fn firefly(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let c = wsrc[i];
    var o = c;
    if prm.firefly > 0.0 && surface(i) {
        let x = i32(gid.x);
        let y = i32(gid.y);
        var m = -1.0;
        for (var dy = -1; dy <= 1; dy += 1) {
            let yy = y + dy;
            if yy < 0 || yy >= i32(prm.height) {
                continue;
            }
            for (var dx = -1; dx <= 1; dx += 1) {
                let xx = x + dx;
                if (dx == 0 && dy == 0) || xx < 0 || xx >= i32(prm.width) {
                    continue;
                }
                let j = at(xx, yy);
                if surface(j) {
                    m = max(m, luma(wsrc[j].xyz));
                }
            }
        }
        if m >= 0.0 {
            let l = luma(c.xyz);
            let lim = prm.firefly * m;
            if l > lim && l > 0.0 {
                let k = lim / l;
                o = vec4<f32>(c.x * k, c.y * k, c.z * k, c.w);
            }
        }
    }
    light[i] = o;
}

fn blurred_variance(x: i32, y: i32) -> f32 {
    var s = 0.0;
    var ws = 0.0;
    for (var ky = 0; ky < 3; ky += 1) {
        let yy = y + ky - 1;
        if yy < 0 || yy >= i32(prm.height) {
            continue;
        }
        for (var kx = 0; kx < 3; kx += 1) {
            let xx = x + kx - 1;
            if xx < 0 || xx >= i32(prm.width) {
                continue;
            }
            let j = at(xx, yy);
            if surface(j) {
                let k = k3(kx) * k3(ky);
                s += k * wsrc[j].w;
                ws += k;
            }
        }
    }
    return s / ws;
}

@compute @workgroup_size(8, 8, 1)
fn level(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let c = wsrc[i];
    if !surface(i) {
        wdst[i] = c;
        return;
    }
    let x = i32(gid.x);
    let y = i32(gid.y);
    let stp = i32(prm.step);
    let gv = blurred_variance(x, y);
    let inv_sl = 1.0 / (prm.sigma_l * sqrt(max(gv, 0.0)) + EPS_LUM);
    let inv_sa = 1.0 / prm.sigma_a;
    let li = luma(c.xyz);
    let ai = guide_a[i];
    let ni = guide_n[i].xyz;
    let gr = extra[i].xy;
    let size = select(3, 5, prm.wide != 0u);
    let hk = size / 2;
    var s0 = 0.0;
    var s1 = 0.0;
    var s2 = 0.0;
    var sv = 0.0;
    var ws = 0.0;
    for (var ky = 0; ky < size; ky += 1) {
        let oy = ky - hk;
        let yy = y + oy * stp;
        if yy < 0 || yy >= i32(prm.height) {
            continue;
        }
        let hy = select(k3(ky), k5(ky), prm.wide != 0u);
        for (var kx = 0; kx < size; kx += 1) {
            let ox = kx - hk;
            let xx = x + ox * stp;
            if xx < 0 || xx >= i32(prm.width) {
                continue;
            }
            let j = at(xx, yy);
            if !surface(j) {
                continue;
            }
            let hx = select(k3(kx), k5(kx), prm.wide != 0u);
            let q = wsrc[j];
            let aj = guide_a[j];
            var e = abs(luma(q.xyz) - li) * inv_sl;
            e += (abs(ai.x - aj.x) + abs(ai.y - aj.y) + abs(ai.z - aj.z)) * inv_sa;
            if prm.use_depth != 0u {
                let plane = gr.x * f32(abs(ox) * stp) + gr.y * f32(abs(oy) * stp);
                let inv_z = 1.0 / (prm.sigma_z * plane + EPS_DEPTH * ai.w + 1.0e-6);
                e += abs(aj.w - ai.w) * inv_z;
            }
            if nan(e) || e >= MAX_EXPONENT {
                continue;
            }
            let k = (hx * hy) * normal_weight(ni, guide_n[j].xyz) * exp_neg(e);
            if k <= 0.0 {
                continue;
            }
            s0 += k * q.x;
            s1 += k * q.y;
            s2 += k * q.z;
            sv += k * k * q.w;
            ws += k;
        }
    }
    if ws > 0.0 {
        wdst[i] = vec4<f32>(s0 / ws, s1 / ws, s2 / ws, sv / (ws * ws));
    } else {
        wdst[i] = c;
    }
}

@compute @workgroup_size(8, 8, 1)
fn refine(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let c = wsrc[i];
    wdst[i] = c;
    if !surface(i) {
        return;
    }
    let x = i32(gid.x);
    let y = i32(gid.y);
    let ni = guide_n[i].xyz;
    var m0 = 0.0;
    var m1 = 0.0;
    var m2 = 0.0;
    var sk = 0.0;
    var vmax = 0.0;
    var ws = 0.0;
    for (var ky = 0; ky < 3; ky += 1) {
        let yy = y + ky - 1;
        if yy < 0 || yy >= i32(prm.height) {
            continue;
        }
        for (var kx = 0; kx < 3; kx += 1) {
            let xx = x + kx - 1;
            if xx < 0 || xx >= i32(prm.width) {
                continue;
            }
            let j = at(xx, yy);
            if !surface(j) {
                continue;
            }
            let k = k3(kx) * k3(ky) * normal_weight(ni, guide_n[j].xyz);
            if k <= 0.0 {
                continue;
            }
            let lj = light[j];
            let fj = wsrc[j];
            m0 += k * (lj.x - fj.x);
            m1 += k * (lj.y - fj.y);
            m2 += k * (lj.z - fj.z);
            sk += k * k;
            vmax = max(vmax, lj.w);
            ws += k;
        }
    }
    if ws <= 0.0 {
        return;
    }
    let m = vec3<f32>(m0 / ws, m1 / ws, m2 / ws);
    let sd = sqrt(max(sk * vmax / (ws * ws), 0.0));
    let z = abs(luma(m)) / (sd + 1.0e-6);
    let t = clamp((z - prm.z_lo) / (prm.z_hi - prm.z_lo), 0.0, 1.0);
    let g = t * t * (3.0 - 2.0 * t);
    if g > 0.0 {
        wdst[i] = vec4<f32>(max(c.x + g * m.x, 0.0), max(c.y + g * m.y, 0.0), max(c.z + g * m.z, 0.0), c.w);
    }
}

@compute @workgroup_size(8, 8, 1)
fn output(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let raw = mean_at(i).radiance;
    let alpha = extra[i].w;
    if !surface(i) {
        wdst[i] = vec4<f32>(raw, alpha);
        return;
    }
    let c = clean3(raw);
    let d = divisor(i);
    let b = wsrc[i];
    let f = vec3<f32>(b.x * d.x, b.y * d.y, b.z * d.z);
    let st = prm.strength;
    let o = vec3<f32>(c.x * (1.0 - st) + f.x * st, c.y * (1.0 - st) + f.y * st, c.z * (1.0 - st) + f.z * st);
    if finite(o.x) && finite(o.y) && finite(o.z) {
        wdst[i] = vec4<f32>(o, alpha);
    } else {
        wdst[i] = vec4<f32>(c, alpha);
    }
}

fn coverage(i: u32) -> f32 {
    return min(clean(extra[i].w), 1.0);
}

@compute @workgroup_size(8, 8, 1)
fn alpha_variance(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let x = i32(gid.x);
    let y = i32(gid.y);
    var m1 = 0.0;
    var m2 = 0.0;
    var ws = 0.0;
    for (var dy = -1; dy <= 1; dy += 1) {
        let yy = y + dy;
        if yy < 0 || yy >= i32(prm.height) {
            continue;
        }
        for (var dx = -1; dx <= 1; dx += 1) {
            let xx = x + dx;
            if xx < 0 || xx >= i32(prm.width) {
                continue;
            }
            let v = coverage(at(xx, yy));
            m1 += v;
            m2 += v * v;
            ws += 1.0;
        }
    }
    let a = m1 / ws;
    let b = m2 / ws;
    wdst[i] = vec4<f32>(coverage(i), max(b - a * a, 0.0), 0.0, 0.0);
}

@compute @workgroup_size(8, 8, 1)
fn alpha_level(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let x = i32(gid.x);
    let y = i32(gid.y);
    let stp = i32(prm.step);
    let c = wsrc[i];
    let ai = c.x;
    let inv = 1.0 / (4.0 * sqrt(c.y) + EPS_LUM);
    var sum = 0.0;
    var ws = 0.0;
    for (var ky = 0; ky < 3; ky += 1) {
        let yy = y + (ky - 1) * stp;
        if yy < 0 || yy >= i32(prm.height) {
            continue;
        }
        for (var kx = 0; kx < 3; kx += 1) {
            let xx = x + (kx - 1) * stp;
            if xx < 0 || xx >= i32(prm.width) {
                continue;
            }
            let aj = wsrc[at(xx, yy)].x;
            let k = k3(kx) * k3(ky) * exp(-abs(aj - ai) * inv);
            sum += k * aj;
            ws += k;
        }
    }
    var o = ai;
    if ws > 0.0 {
        o = sum / ws;
    }
    wdst[i] = vec4<f32>(o, c.y, 0.0, 0.0);
}

@compute @workgroup_size(8, 8, 1)
fn alpha_output(@builtin(global_invocation_id) gid: vec3<u32>) {
    let s = index_of(gid);
    if s < 0 {
        return;
    }
    let i = u32(s);
    let e = extra[i];
    let r = e.w;
    if r == 0.0 || r == 1.0 {
        return;
    }
    let c = min(clean(r), 1.0);
    let st = prm.strength;
    let o = c * (1.0 - st) + wsrc[i].x * st;
    var a = c;
    if finite(o) {
        a = clamp(o, 0.0, 1.0);
    }
    extra[i] = vec4<f32>(e.xyz, a);
}
