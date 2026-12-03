const PROC_SEED_MIX: vec3<u32> = vec3<u32>(0x9E3779B9u, 0x85EBCA6Bu, 0xC2B2AE35u);
const PROC_OCTAVE_MIX: u32 = 0x632BE5ABu;
const PROC_CHANNEL_MIX: u32 = 0x2545F491u;
const PROC_COORD_LIMIT: f32 = 1.0e9;
const PROC_SEED_LIMIT: f32 = 4294967040.0;
const PROC_TURBULENCE_MEAN: f32 = 0.2199;

fn proc_pcg3d(v0: vec3<u32>) -> vec3<u32> {
    var v = v0 * 1664525u + 1013904223u;
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    v ^= v >> vec3<u32>(16u);
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    return v;
}

fn proc_hash(c: vec3<i32>, seed: u32) -> vec3<u32> {
    return proc_pcg3d(bitcast<vec3<u32>>(c) + seed * PROC_SEED_MIX);
}

fn proc_unit(h: u32) -> f32 {
    return f32(h >> 8u) * (1.0 / 16777216.0);
}

fn proc_octave_seed(seed: u32, i: u32) -> u32 {
    return seed + i * PROC_OCTAVE_MIX;
}

fn proc_channel_seed(seed: u32, c: u32) -> u32 {
    return seed + c * PROC_CHANNEL_MIX;
}

fn proc_finite(x: f32) -> bool {
    return (bitcast<u32>(x) & 0x7f800000u) != 0x7f800000u;
}

fn proc_seed(v: f32) -> u32 {
    if (proc_finite(v) && v > 0.0) {
        return u32(min(v, PROC_SEED_LIMIT));
    }
    return 0u;
}

fn proc_coord(v: f32) -> f32 {
    if (proc_finite(v)) {
        return clamp(v, -PROC_COORD_LIMIT, PROC_COORD_LIMIT);
    }
    return 0.0;
}

fn proc_num(v: f32) -> f32 {
    return select(0.0, v, proc_finite(v));
}

fn proc_smooth(e0: f32, e1: f32, x: f32) -> f32 {
    let t = clamp((x - e0) / (e1 - e0), 0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
}

fn proc_aa(r: f32) -> f32 {
    return 1.0 - proc_smooth(0.5, 1.0, r);
}

fn proc_lerp(a: f32, b: f32, t: f32) -> f32 {
    return a + (b - a) * t;
}

fn proc_mix3(a: vec4<f32>, b: vec4<f32>, t: f32) -> vec4<f32> {
    return vec4<f32>(proc_lerp(a.x, b.x, t), proc_lerp(a.y, b.y, t), proc_lerp(a.z, b.z, t), 1.0);
}

fn proc_footprint(v: vec4<f32>) -> f32 {
    if (proc_finite(v.w) && v.w > 0.0) {
        return v.w;
    }
    return 0.0;
}

fn proc_position(v: vec4<f32>, scale: f32) -> vec3<f32> {
    return vec3<f32>(proc_coord(v.x * scale), proc_coord(v.y * scale), proc_coord(v.z * scale));
}

fn proc_arg(args: ptr<function, array<vec4<f32>, 12>>, count: u32, i: u32) -> vec4<f32> {
    if (i >= count || i >= 12u) {
        return vec4<f32>(0.0);
    }
    return (*args)[i];
}

fn proc_fade(t: f32) -> f32 {
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

fn proc_grad(h0: u32, x: f32, y: f32, z: f32) -> f32 {
    let h = h0 & 15u;
    let u = select(y, x, h < 8u);
    var v = z;
    if (h < 4u) {
        v = y;
    } else if (h == 12u || h == 14u) {
        v = x;
    }
    let a = select(-u, u, (h & 1u) == 0u);
    let b = select(-v, v, (h & 2u) == 0u);
    return a + b;
}

fn proc_corner(i: vec3<i32>, d: vec3<i32>, f: vec3<f32>, seed: u32) -> f32 {
    let h = proc_hash(i + d, seed).x;
    return proc_grad(h, f.x - f32(d.x), f.y - f32(d.y), f.z - f32(d.z));
}

fn proc_perlin(p: vec3<f32>, seed: u32) -> f32 {
    let fl = floor(p);
    let i = vec3<i32>(fl);
    let f = p - fl;
    let u = proc_fade(f.x);
    let v = proc_fade(f.y);
    let w = proc_fade(f.z);
    let x00 = proc_lerp(proc_corner(i, vec3<i32>(0, 0, 0), f, seed), proc_corner(i, vec3<i32>(1, 0, 0), f, seed), u);
    let x10 = proc_lerp(proc_corner(i, vec3<i32>(0, 1, 0), f, seed), proc_corner(i, vec3<i32>(1, 1, 0), f, seed), u);
    let x01 = proc_lerp(proc_corner(i, vec3<i32>(0, 0, 1), f, seed), proc_corner(i, vec3<i32>(1, 0, 1), f, seed), u);
    let x11 = proc_lerp(proc_corner(i, vec3<i32>(0, 1, 1), f, seed), proc_corner(i, vec3<i32>(1, 1, 1), f, seed), u);
    return proc_lerp(proc_lerp(x00, x10, v), proc_lerp(x01, x11, v), w);
}

fn proc_fractal(p: vec3<f32>, seed: u32, octaves: f32, lacunarity: f32, gain0: f32, fw: f32, turbulent: bool) -> f32 {
    let n = select(1.0, clamp(octaves, 1.0, 16.0), proc_finite(octaves));
    let whole = floor(n);
    let part = n - whole;
    let count = u32(whole) + select(0u, 1u, part > 0.0);
    let lac = select(2.0, clamp(lacunarity, 0.0, 16.0), proc_finite(lacunarity));
    let gain = select(0.5, clamp(gain0, 0.0, 4.0), proc_finite(gain0));
    var sum = 0.0;
    var norm = 0.0;
    var amp = 1.0;
    var freq = 1.0;
    for (var i = 0u; i < count; i++) {
        let weight = select(amp, amp * part, f32(i) >= whole);
        let q = vec3<f32>(p.x * freq, p.y * freq, p.z * freq);
        var v = proc_perlin(q, proc_octave_seed(seed, i));
        if (turbulent) {
            v = abs(v) - PROC_TURBULENCE_MEAN;
        }
        sum += weight * proc_aa(fw * freq) * v;
        norm += weight;
        amp *= gain;
        freq *= lac;
    }
    if (norm > 0.0) {
        return sum / norm;
    }
    return 0.0;
}

fn proc_unit_value(n: f32) -> f32 {
    return clamp(0.5 + 0.5 * n, 0.0, 1.0);
}

fn proc_fractal_out(output: u32, p: vec3<f32>, seed: u32, octaves: f32, lacunarity: f32, gain: f32, fw: f32) -> vec4<f32> {
    if (output == 1u) {
        let r = proc_unit_value(proc_fractal(p, proc_channel_seed(seed, 0u), octaves, lacunarity, gain, fw, false));
        let g = proc_unit_value(proc_fractal(p, proc_channel_seed(seed, 1u), octaves, lacunarity, gain, fw, false));
        let b = proc_unit_value(proc_fractal(p, proc_channel_seed(seed, 2u), octaves, lacunarity, gain, fw, false));
        return vec4<f32>(r, g, b, 1.0);
    }
    return vec4<f32>(proc_unit_value(proc_fractal(p, seed, octaves, lacunarity, gain, fw, false)));
}

fn proc_noise(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let scale = proc_num(proc_arg(args, count, 1u).x);
    let detail = clamp(proc_num(proc_arg(args, count, 2u).x), 0.0, 15.0);
    let roughness = proc_num(proc_arg(args, count, 3u).x);
    let distortion = proc_num(proc_arg(args, count, 4u).x);
    let seed = proc_seed(proc_arg(args, count, 5u).x);
    let fw = proc_footprint(v) * abs(scale);
    var p = proc_position(v, scale);
    if (distortion != 0.0) {
        let dx = distortion * proc_aa(fw) * proc_perlin(p, proc_channel_seed(seed, 17u));
        let dy = distortion * proc_aa(fw) * proc_perlin(p, proc_channel_seed(seed, 18u));
        let dz = distortion * proc_aa(fw) * proc_perlin(p, proc_channel_seed(seed, 19u));
        p = vec3<f32>(p.x + dx, p.y + dy, p.z + dz);
    }
    return proc_fractal_out(output, p, seed, detail + 1.0, 2.0, roughness, fw);
}

fn proc_fbm(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let scale = proc_num(proc_arg(args, count, 1u).x);
    let octaves = proc_num(proc_arg(args, count, 2u).x);
    let lacunarity = proc_num(proc_arg(args, count, 3u).x);
    let gain = proc_num(proc_arg(args, count, 4u).x);
    let seed = proc_seed(proc_arg(args, count, 5u).x);
    let fw = proc_footprint(v) * abs(scale);
    return proc_fractal_out(output, proc_position(v, scale), seed, octaves, lacunarity, gain, fw);
}

const PROC_FAR: f32 = 1.0e30;
const PROC_VORONOI_MEAN: array<f32, 18> = array<f32, 18>(
    0.4801, 0.7027, 0.2227, 0.7498, 1.0003, 0.2498, 0.3749, 0.6250, 0.2501,
    0.5205, 0.7171, 0.1963, 0.7659, 1.0520, 0.2866, 0.4205, 0.5793, 0.1585,
);

struct ProcNearest {
    f1: f32,
    f2: f32,
    point: vec3<f32>,
    hash: vec3<u32>,
}

fn proc_mode(v: f32, hi: u32) -> u32 {
    return min(u32(clamp(proc_num(v), 0.0, 255.0)), hi);
}

fn proc_distance(d: vec3<f32>, metric: u32) -> f32 {
    let a = abs(d);
    if (metric == 1u) {
        return a.x + a.y + a.z;
    }
    if (metric == 2u) {
        return max(max(a.x, a.y), a.z);
    }
    return sqrt(d.x * d.x + d.y * d.y + d.z * d.z);
}

fn proc_nearest(p: vec3<f32>, seed: u32, randomness: f32, metric: u32) -> ProcNearest {
    let fl = floor(p);
    let i = vec3<i32>(fl);
    let f = p - fl;
    var best = ProcNearest(PROC_FAR, PROC_FAR, vec3<f32>(0.5), vec3<u32>(0u));
    for (var dz = -1; dz <= 1; dz++) {
        for (var dy = -1; dy <= 1; dy++) {
            for (var dx = -1; dx <= 1; dx++) {
                let h = proc_hash(i + vec3<i32>(dx, dy, dz), seed);
                let pt = vec3<f32>(
                    f32(dx) + 0.5 + randomness * (proc_unit(h.x) - 0.5),
                    f32(dy) + 0.5 + randomness * (proc_unit(h.y) - 0.5),
                    f32(dz) + 0.5 + randomness * (proc_unit(h.z) - 0.5),
                );
                let d = proc_distance(vec3<f32>(pt.x - f.x, pt.y - f.y, pt.z - f.z), metric);
                if (d < best.f1) {
                    best.f2 = best.f1;
                    best.f1 = d;
                    best.point = pt;
                    best.hash = h;
                } else if (d < best.f2) {
                    best.f2 = d;
                }
            }
        }
    }
    best.point = vec3<f32>(fl.x + best.point.x, fl.y + best.point.y, fl.z + best.point.z);
    return best;
}

fn proc_flakes(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let scale = proc_num(proc_arg(args, count, 1u).x);
    let density = clamp(proc_num(proc_arg(args, count, 2u).x), 0.0, 1.0);
    let spread = clamp(proc_num(proc_arg(args, count, 3u).x), 0.0, 1.0);
    let seed = proc_seed(proc_arg(args, count, 4u).x);
    let t = proc_aa(proc_footprint(v) * abs(scale));
    let n = proc_nearest(proc_position(v, scale), seed, 1.0, 0u);
    let h = proc_pcg3d(n.hash);
    let on = proc_unit(h.x) < density;
    let mask = proc_lerp(density, select(0.0, 1.0, on), t);
    var tilt = vec3<f32>(0.0, 0.0, 1.0);
    if (on) {
        let cos_t = 1.0 - proc_unit(h.y) * spread;
        let sin_t = sqrt(max(1.0 - cos_t * cos_t, 0.0));
        let phi = PROC_TAU * proc_unit(h.z);
        tilt = vec3<f32>(sin_t * cos(phi), sin_t * sin(phi), cos_t);
    }
    var m = vec3<f32>(tilt.x * t, tilt.y * t, proc_lerp(1.0, tilt.z, t));
    let len = sqrt(m.x * m.x + m.y * m.y + m.z * m.z);
    if (len > 0.0) {
        m = vec3<f32>(m.x / len, m.y / len, m.z / len);
    } else {
        m = vec3<f32>(0.0, 0.0, 1.0);
    }
    if (output == 1u) {
        return vec4<f32>(mask);
    }
    if (output == 2u) {
        return vec4<f32>(0.5 + 0.5 * m.x, 0.5 + 0.5 * m.y, 0.5 + 0.5 * m.z, 1.0);
    }
    return vec4<f32>(m, 0.0);
}

fn proc_voronoi(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let scale = proc_num(proc_arg(args, count, 1u).x);
    let randomness = clamp(proc_num(proc_arg(args, count, 2u).x), 0.0, 1.0);
    let settings = proc_arg(args, count, 3u);
    let seed = proc_seed(settings.x);
    let metric = proc_mode(settings.y, 2u);
    let feature = proc_mode(settings.z, 2u);
    let t = proc_aa(proc_footprint(v) * abs(scale));
    let n = proc_nearest(proc_position(v, scale), seed, randomness, metric);
    if (output == 1u) {
        let h = proc_pcg3d(n.hash);
        return vec4<f32>(proc_lerp(0.5, proc_unit(h.x), t), proc_lerp(0.5, proc_unit(h.y), t), proc_lerp(0.5, proc_unit(h.z), t), 1.0);
    }
    if (output == 2u) {
        if (scale == 0.0) {
            return v;
        }
        let w = vec3<f32>(n.point.x / scale, n.point.y / scale, n.point.z / scale);
        return vec4<f32>(proc_lerp(v.x, w.x, t), proc_lerp(v.y, w.y, t), proc_lerp(v.z, w.z, t), v.w);
    }
    var d = n.f1;
    if (feature == 1u) {
        d = n.f2;
    } else if (feature == 2u) {
        d = n.f2 - n.f1;
    }
    let mean = proc_lerp(PROC_VORONOI_MEAN[metric * 3u + feature], PROC_VORONOI_MEAN[9u + metric * 3u + feature], randomness);
    return vec4<f32>(proc_lerp(mean, d, t));
}

const PROC_TAU: f32 = 6.28318530717958647692;
const PROC_PI: f32 = 3.14159265358979323846;
const PROC_CHECKER_OFFSET: f32 = 1.0e-4;

fn proc_checker(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let scale = proc_num(proc_arg(args, count, 1u).x);
    let p = proc_position(v, scale);
    let i = vec3<i32>(floor(p + vec3<f32>(PROC_CHECKER_OFFSET)));
    let parity = (i.x + i.y + i.z) & 1;
    let pick = select(0.0, 1.0, parity == 0);
    let fac = proc_lerp(0.5, pick, proc_aa(proc_footprint(v) * abs(scale)));
    if (output == 1u) {
        return vec4<f32>(fac);
    }
    return proc_mix3(proc_arg(args, count, 3u), proc_arg(args, count, 2u), fac);
}

fn proc_grey(output: u32, value: f32, colour_output: u32) -> vec4<f32> {
    if (output == colour_output) {
        return vec4<f32>(value, value, value, 1.0);
    }
    return vec4<f32>(value);
}

fn proc_wave(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let scale = proc_num(proc_arg(args, count, 1u).x);
    let distortion = proc_num(proc_arg(args, count, 2u).x);
    let detail = clamp(proc_num(proc_arg(args, count, 3u).x), 0.0, 15.0);
    let phase = proc_num(proc_arg(args, count, 4u).x);
    let settings = proc_arg(args, count, 5u);
    let seed = proc_seed(settings.x);
    let rings = proc_mode(settings.y, 1u) == 1u;
    let profile = proc_mode(settings.z, 2u);
    let fw = proc_footprint(v) * abs(scale);
    let p = proc_position(v, scale);
    var s = p.x;
    if (rings) {
        s = sqrt(p.x * p.x + p.y * p.y + p.z * p.z);
    }
    if (distortion != 0.0) {
        s += distortion * proc_fractal(p, seed, detail + 1.0, 2.0, 0.5, fw, false);
    }
    s += phase;
    let fr = s - floor(s);
    var y = 0.5 - 0.5 * cos(PROC_TAU * fr);
    if (profile == 1u) {
        y = fr;
    } else if (profile == 2u) {
        y = 1.0 - abs(2.0 * fr - 1.0);
    }
    return proc_grey(output, proc_lerp(0.5, y, proc_aa(fw * (1.0 + abs(distortion)))), 1u);
}

const PROC_FINE_ACROSS: f32 = 3.1;
const PROC_FINE_ALONG: f32 = 0.6;

fn proc_brushed(args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let lines = abs(proc_num(proc_arg(args, count, 1u).x));
    let length = max(abs(proc_num(proc_arg(args, count, 2u).x)), 1.0e-6);
    let strength = proc_num(proc_arg(args, count, 3u).x);
    let seed = proc_seed(proc_arg(args, count, 4u).x);
    let w = proc_footprint(v);
    let x = proc_coord(v.x);
    let y = proc_coord(v.y);
    let z = proc_coord(v.z);
    let qa = vec3<f32>(proc_coord(x / length), proc_coord(y * lines), proc_coord(z * lines));
    let a = proc_perlin(qa, seed) * proc_aa(max(w * lines, w / length));
    let fine = lines * PROC_FINE_ACROSS;
    let short = length * PROC_FINE_ALONG;
    let qb = vec3<f32>(proc_coord(x / short), proc_coord(y * fine), proc_coord(z * fine));
    let b = proc_perlin(qb, proc_octave_seed(seed, 1u)) * proc_aa(max(w * fine, w / short));
    return vec4<f32>(clamp(0.5 + strength * (0.6 * a + 0.4 * b), 0.0, 1.0));
}

const PROC_GRAIN_ACROSS: f32 = 6.0;
const PROC_GRAIN_ALONG: f32 = 0.1875;
const PROC_WOBBLE_ACROSS: f32 = 0.1;
const PROC_WOBBLE_ALONG: f32 = 0.0125;
const PROC_RING_MEAN: f32 = 0.25;

fn proc_wood(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let scale = proc_num(proc_arg(args, count, 1u).x);
    let rings = abs(proc_num(proc_arg(args, count, 2u).x));
    let distortion = proc_num(proc_arg(args, count, 3u).x);
    let seed = proc_seed(proc_arg(args, count, 6u).x);
    let fw = proc_footprint(v) * abs(scale);
    let p = proc_position(v, scale);
    let wa = rings * PROC_WOBBLE_ACROSS;
    let wl = rings * PROC_WOBBLE_ALONG;
    let wq = vec3<f32>(proc_coord(p.x * wa), proc_coord(p.y * wl), proc_coord(p.z * wa));
    let wobble = proc_fractal(wq, seed, 2.0, 2.0, 0.5, fw * wa, false);
    let r = sqrt(p.x * p.x + p.z * p.z);
    let t = r * rings + distortion * 2.0 * wobble;
    let s = t - floor(t);
    let ring = proc_lerp(PROC_RING_MEAN, s * s * s, proc_aa(fw * rings * (1.0 + 0.3 * abs(distortion))));
    let ga = rings * PROC_GRAIN_ACROSS;
    let gl = rings * PROC_GRAIN_ALONG;
    let q = vec3<f32>(proc_coord(p.x * ga), proc_coord(p.y * gl), proc_coord(p.z * ga));
    let grain = proc_perlin(q, proc_octave_seed(seed, 7u)) * proc_aa(fw * ga);
    let value = clamp(0.85 * ring + 0.15 * (0.5 + grain), 0.0, 1.0);
    if (output == 1u) {
        return vec4<f32>(value);
    }
    return proc_mix3(proc_arg(args, count, 4u), proc_arg(args, count, 5u), value);
}

fn proc_gradient(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let p = proc_position(v, 1.0);
    let w = proc_footprint(v);
    let kind = proc_mode(proc_arg(args, count, 1u).y, 3u);
    var value = clamp(p.x, 0.0, 1.0);
    if (kind == 1u) {
        let x = clamp(p.x, 0.0, 1.0);
        value = x * x;
    } else if (kind == 2u) {
        let r = sqrt(p.x * p.x + p.y * p.y);
        value = 0.5;
        if (r > 0.0) {
            let angle = atan2(p.y, p.x) / PROC_TAU + 0.5;
            value = proc_lerp(0.5, angle, proc_aa(w / (PROC_TAU * r)));
        }
    } else if (kind == 3u) {
        value = max(1.0 - sqrt(p.x * p.x + p.y * p.y + p.z * p.z), 0.0);
    }
    if (output == 1u) {
        return vec4<f32>(value, value, value, 1.0);
    }
    return vec4<f32>(value);
}

const PROC_TURBULENCE_FREQUENCY: f32 = 3.0;
const PROC_VEIN_MEAN: f32 = 0.1309;

fn proc_marble(output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    let v = proc_arg(args, count, 0u);
    let scale = proc_num(proc_arg(args, count, 1u).x);
    let veins = proc_num(proc_arg(args, count, 2u).x);
    let distortion = proc_num(proc_arg(args, count, 3u).x);
    let seed = proc_seed(proc_arg(args, count, 6u).x);
    let fw = proc_footprint(v) * abs(scale);
    let p = proc_position(v, scale);
    let q = vec3<f32>(proc_coord(p.x * PROC_TURBULENCE_FREQUENCY), proc_coord(p.y * PROC_TURBULENCE_FREQUENCY), proc_coord(p.z * PROC_TURBULENCE_FREQUENCY));
    let turbulence = PROC_TURBULENCE_MEAN + proc_fractal(q, seed, 5.0, 2.0, 0.5, fw * PROC_TURBULENCE_FREQUENCY, true);
    let phase = veins * p.x + distortion * 2.0 * turbulence;
    let fr = phase - floor(phase);
    let u = 1.0 - sin(PROC_PI * fr);
    let u2 = u * u;
    let vein = u2 * u2;
    let value = proc_lerp(PROC_VEIN_MEAN, vein, proc_aa(fw * abs(veins) * (1.0 + abs(distortion))));
    if (output == 1u) {
        return vec4<f32>(value);
    }
    return proc_mix3(proc_arg(args, count, 4u), proc_arg(args, count, 5u), value);
}

fn procedural(kind: u32, output: u32, args: ptr<function, array<vec4<f32>, 12>>, count: u32) -> vec4<f32> {
    switch kind {
        case 0u: {
            return proc_noise(output, args, count);
        }
        case 1u: {
            return proc_fbm(output, args, count);
        }
        case 2u: {
            return proc_voronoi(output, args, count);
        }
        case 3u: {
            return proc_checker(output, args, count);
        }
        case 4u: {
            return proc_gradient(output, args, count);
        }
        case 5u: {
            return proc_wave(output, args, count);
        }
        case 6u: {
            return proc_brushed(args, count);
        }
        case 7u: {
            return proc_flakes(output, args, count);
        }
        case 8u: {
            return proc_wood(output, args, count);
        }
        case 9u: {
            return proc_marble(output, args, count);
        }
        default: {
            return vec4<f32>(0.0);
        }
    }
}
