struct Step {
    src: u32,
    dst: u32,
    aux: u32,
    mode: u32,
    w: u32,
    h: u32,
    sw: u32,
    sh: u32,
    radius: u32,
    levels: u32,
    partial: u32,
    keep: u32,
    scale: f32,
    src_buf: u32,
    dst_buf: u32,
    aux_buf: u32,
    weights: array<vec4<f32>, 16>,
}

@group(0) @binding(5) var<uniform> step: Step;
@group(0) @binding(6) var<storage, read_write> img: array<vec4<f32>>;
@group(0) @binding(7) var<storage, read_write> tmp: array<vec4<f32>>;
@group(0) @binding(8) var<storage, read_write> pyr: array<vec4<f32>>;

var<workgroup> shared_a: array<vec3<f32>, 64>;
var<workgroup> shared_b: array<vec3<f32>, 64>;

fn fetch(buf: u32, i: u32) -> vec4<f32> {
    switch buf {
        case 0u: { return img[i]; }
        case 1u: { return tmp[i]; }
        default: { return pyr[i]; }
    }
}

fn put(buf: u32, i: u32, v: vec4<f32>) {
    switch buf {
        case 0u: { img[i] = v; }
        case 1u: { tmp[i] = v; }
        default: { pyr[i] = v; }
    }
}

fn weight(i: u32) -> f32 {
    return step.weights[i / 4u][i % 4u];
}

fn bloom_weight(y: f32) -> f32 {
    if y <= 0.0 {
        return 0.0;
    }
    let t = look.bloom.x;
    let knee = look.bloom.y;
    let hard = y - t;
    var soft = 0.0;
    if knee > 0.0 {
        let s = clamp(y - t + knee, 0.0, 2.0 * knee);
        soft = s * s / (4.0 * knee);
    }
    return clamp(max(soft, hard) / y, 0.0, 1.0);
}

fn bright(c: vec3<f32>) -> vec3<f32> {
    return c * bloom_weight(lum(c));
}

fn log_lum(c: vec3<f32>) -> f32 {
    return log2(max(lum(c), 1.0e-6));
}

fn source(i: u32) -> vec4<f32> {
    let p = fetch(step.src_buf, step.src + i);
    switch step.mode {
        case 1u: { return vec4<f32>(bright(p.xyz), 0.0); }
        case 2u: { return vec4<f32>(log_lum(p.xyz), 0.0, 0.0, 0.0); }
        default: { return p; }
    }
}

struct Tap {
    i0: u32,
    i1: u32,
    t: f32,
}

fn tap(p0: f32, n: u32) -> Tap {
    let p = clamp(p0, 0.0, f32(n - 1u));
    let i0 = u32(p);
    return Tap(i0, min(i0 + 1u, n - 1u), p - f32(i0));
}

@compute @workgroup_size(8, 8, 1)
fn lens(@builtin(global_invocation_id) gid: vec3<u32>) {
    let w = look.width;
    let h = look.height;
    if gid.x >= w || gid.y >= h {
        return;
    }
    let i = gid.y * w + gid.x;
    let p = img[step.src + i];
    var c = p.xyz;
    let cx = f32(w) / 2.0;
    let cy = f32(h) / 2.0;
    if (look.effects & 1u) != 0u {
        let x = f32(gid.x) + 0.5;
        let y = f32(gid.y) + 0.5;
        for (var k = 0u; k < 2u; k++) {
            let s = look.lens[k];
            let ch = k * 2u;
            let tx = tap(cx + (x - cx) * s - 0.5, w);
            let ty = tap(cy + (y - cy) * s - 0.5, h);
            let s00 = img[step.src + ty.i0 * w + tx.i0][ch];
            let s01 = img[step.src + ty.i0 * w + tx.i1][ch];
            let s10 = img[step.src + ty.i1 * w + tx.i0][ch];
            let s11 = img[step.src + ty.i1 * w + tx.i1][ch];
            let a = s00 + (s01 - s00) * tx.t;
            let b = s10 + (s11 - s10) * tx.t;
            c[ch] = a + (b - a) * ty.t;
        }
    }
    if (look.effects & 2u) != 0u {
        let dx = f32(gid.x) + 0.5 - cx;
        let dy = f32(gid.y) + 0.5 - cy;
        let ex = dx / look.vig.x;
        let ey = dy / look.vig.y;
        let r = sqrt(ex * ex + ey * ey) / look.vig.z;
        let t = 1.0 + (r * look.vig.w) * (r * look.vig.w);
        c = c * (1.0 / (t * t));
    }
    img[step.dst + i] = vec4<f32>(c, p.w);
}

@compute @workgroup_size(8, 8, 1)
fn halve(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= step.w || gid.y >= step.h {
        return;
    }
    let y0 = 2u * gid.y;
    let y1 = min(2u * gid.y + 1u, step.sh - 1u);
    let x0 = 2u * gid.x;
    let x1 = min(2u * gid.x + 1u, step.sw - 1u);
    let v = source(y0 * step.sw + x0) * 0.25 + source(y0 * step.sw + x1) * 0.25 + source(y1 * step.sw + x0) * 0.25 + source(y1 * step.sw + x1) * 0.25;
    put(step.dst_buf, step.dst + gid.y * step.w + gid.x, v);
}

@compute @workgroup_size(8, 8, 1)
fn blur_h(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= step.w || gid.y >= step.h {
        return;
    }
    let r = i32(step.radius);
    var acc = vec4<f32>(0.0);
    for (var k = 0; k <= 2 * r; k++) {
        let sx = u32(clamp(i32(gid.x) + k - r, 0, i32(step.w) - 1));
        acc = acc + source(gid.y * step.w + sx) * weight(u32(k));
    }
    put(step.dst_buf, step.dst + gid.y * step.w + gid.x, acc);
}

@compute @workgroup_size(8, 8, 1)
fn blur_v(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= step.w || gid.y >= step.h {
        return;
    }
    let r = i32(step.radius);
    var acc = vec4<f32>(0.0);
    for (var k = 0; k <= 2 * r; k++) {
        let sy = u32(clamp(i32(gid.y) + k - r, 0, i32(step.h) - 1));
        acc = acc + fetch(step.src_buf, step.src + sy * step.w + gid.x) * weight(u32(k));
    }
    put(step.dst_buf, step.dst + gid.y * step.w + gid.x, acc);
}

fn glow_at(x: u32, y: u32) -> vec4<f32> {
    if step.levels == 0u {
        let r = i32(step.radius);
        var acc = vec4<f32>(0.0);
        for (var k = 0; k <= 2 * r; k++) {
            let sy = u32(clamp(i32(y) + k - r, 0, i32(look.height) - 1));
            acc = acc + fetch(step.aux_buf, step.aux + sy * look.width + x) * weight(u32(k));
        }
        return acc;
    }
    let ty = tap((f32(y) + 0.5) / step.scale - 0.5, step.sh);
    let tx = tap((f32(x) + 0.5) / step.scale - 0.5, step.sw);
    let base = step.aux;
    let l0 = fetch(step.aux_buf, base + ty.i0 * step.sw + tx.i0) * (1.0 - ty.t) + fetch(step.aux_buf, base + ty.i1 * step.sw + tx.i0) * ty.t;
    let l1 = fetch(step.aux_buf, base + ty.i0 * step.sw + tx.i1) * (1.0 - ty.t) + fetch(step.aux_buf, base + ty.i1 * step.sw + tx.i1) * ty.t;
    return l0 * (1.0 - tx.t) + l1 * tx.t;
}

@compute @workgroup_size(8, 8, 1)
fn sums(@builtin(global_invocation_id) gid: vec3<u32>, @builtin(local_invocation_index) l: u32, @builtin(workgroup_id) wg: vec3<u32>, @builtin(num_workgroups) nw: vec3<u32>) {
    var b = vec3<f32>(0.0);
    var g = vec3<f32>(0.0);
    if gid.x < look.width && gid.y < look.height {
        b = bright(img[step.src + gid.y * look.width + gid.x].xyz);
        g = glow_at(gid.x, gid.y).xyz;
    }
    shared_a[l] = b;
    shared_b[l] = g;
    workgroupBarrier();
    for (var s = 32u; s > 0u; s = s >> 1u) {
        if l < s {
            shared_a[l] = shared_a[l] + shared_a[l + s];
            shared_b[l] = shared_b[l] + shared_b[l + s];
        }
        workgroupBarrier();
    }
    if l == 0u {
        let k = wg.y * nw.x + wg.x;
        pyr[step.partial + 2u * k] = vec4<f32>(shared_a[0], 0.0);
        pyr[step.partial + 2u * k + 1u] = vec4<f32>(shared_b[0], 0.0);
    }
}

@compute @workgroup_size(64, 1, 1)
fn reduce(@builtin(local_invocation_index) l: u32) {
    var b = vec3<f32>(0.0);
    var g = vec3<f32>(0.0);
    for (var k = l; k < step.w; k += 64u) {
        b = b + pyr[step.partial + 2u * k].xyz;
        g = g + pyr[step.partial + 2u * k + 1u].xyz;
    }
    shared_a[l] = b;
    shared_b[l] = g;
    workgroupBarrier();
    for (var s = 32u; s > 0u; s = s >> 1u) {
        if l < s {
            shared_a[l] = shared_a[l] + shared_a[l + s];
            shared_b[l] = shared_b[l] + shared_b[l + s];
        }
        workgroupBarrier();
    }
    if l == 0u {
        let sb = shared_a[0];
        let sg = shared_b[0];
        var keep = vec3<f32>(0.0);
        for (var c = 0u; c < 3u; c++) {
            if sg[c] > 0.0 {
                keep[c] = sb[c] / sg[c];
            }
        }
        pyr[step.keep] = vec4<f32>(keep, 0.0);
    }
}

@compute @workgroup_size(8, 8, 1)
fn bloom(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= look.width || gid.y >= look.height {
        return;
    }
    let i = gid.y * look.width + gid.x;
    let p = img[step.src + i];
    let keep = pyr[step.keep].xyz;
    let g = glow_at(gid.x, gid.y).xyz;
    let c = p.xyz + look.bloom.z * (g * keep - bright(p.xyz));
    img[step.dst + i] = vec4<f32>(c, p.w);
}

@compute @workgroup_size(8, 8, 1)
fn sharpen(@builtin(global_invocation_id) gid: vec3<u32>) {
    if gid.x >= look.width || gid.y >= look.height {
        return;
    }
    let i = gid.y * look.width + gid.x;
    let p = img[step.src + i];
    let l = log_lum(p.xyz);
    let g = exp2(clamp(look.sharp.x * (l - glow_at(gid.x, gid.y).x), -2.0, 2.0));
    img[step.dst + i] = vec4<f32>(p.xyz * g, p.w);
}
