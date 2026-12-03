use super::common::{aa, channel_seed, footprint, hash, lerp, num, octave_seed, position, seed_of, splat, V4};

pub(super) const TURBULENCE_MEAN: f32 = 0.2199;

fn fade(t: f32) -> f32 {
    t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
}

fn grad(h: u32, x: f32, y: f32, z: f32) -> f32 {
    let h = h & 15;
    let u = if h < 8 { x } else { y };
    let v = if h < 4 {
        y
    } else if h == 12 || h == 14 {
        x
    } else {
        z
    };
    let a = if h & 1 == 0 { u } else { -u };
    let b = if h & 2 == 0 { v } else { -v };
    a + b
}

pub(super) fn perlin(p: [f32; 3], seed: u32) -> f32 {
    let fl = [p[0].floor(), p[1].floor(), p[2].floor()];
    let i = [fl[0] as i32, fl[1] as i32, fl[2] as i32];
    let (x, y, z) = (p[0] - fl[0], p[1] - fl[1], p[2] - fl[2]);
    let (u, v, w) = (fade(x), fade(y), fade(z));
    let g = |dx: i32, dy: i32, dz: i32| {
        let h = hash([i[0].wrapping_add(dx), i[1].wrapping_add(dy), i[2].wrapping_add(dz)], seed)[0];
        grad(h, x - dx as f32, y - dy as f32, z - dz as f32)
    };
    let x00 = lerp(g(0, 0, 0), g(1, 0, 0), u);
    let x10 = lerp(g(0, 1, 0), g(1, 1, 0), u);
    let x01 = lerp(g(0, 0, 1), g(1, 0, 1), u);
    let x11 = lerp(g(0, 1, 1), g(1, 1, 1), u);
    lerp(lerp(x00, x10, v), lerp(x01, x11, v), w)
}

pub(super) struct Fractal {
    pub octaves: f32,
    pub lacunarity: f32,
    pub gain: f32,
}

pub(super) fn fractal(p: [f32; 3], seed: u32, f: &Fractal, fw: f32, turbulent: bool) -> f32 {
    let n = if f.octaves.is_finite() { f.octaves.clamp(1.0, 16.0) } else { 1.0 };
    let whole = n.floor();
    let part = n - whole;
    let count = whole as u32 + u32::from(part > 0.0);
    let lac = if f.lacunarity.is_finite() { f.lacunarity.clamp(0.0, 16.0) } else { 2.0 };
    let gain = if f.gain.is_finite() { f.gain.clamp(0.0, 4.0) } else { 0.5 };
    let mut sum = 0.0;
    let mut norm = 0.0;
    let mut amp = 1.0;
    let mut freq = 1.0;
    for i in 0..count {
        let weight = if i as f32 >= whole { amp * part } else { amp };
        let q = [p[0] * freq, p[1] * freq, p[2] * freq];
        let mut v = perlin(q, octave_seed(seed, i));
        if turbulent {
            v = v.abs() - TURBULENCE_MEAN;
        }
        sum += weight * aa(fw * freq) * v;
        norm += weight;
        amp *= gain;
        freq *= lac;
    }
    if norm > 0.0 {
        sum / norm
    } else {
        0.0
    }
}

fn unit_value(n: f32) -> f32 {
    (0.5 + 0.5 * n).clamp(0.0, 1.0)
}

fn channels(output: u32, seed: u32, eval: impl Fn(u32) -> f32) -> V4 {
    if output == 1 {
        let c = [0, 1, 2].map(|k| unit_value(eval(channel_seed(seed, k))));
        [c[0], c[1], c[2], 1.0]
    } else {
        splat(unit_value(eval(seed)))
    }
}

pub(super) fn noise(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let detail = num(at(2)[0]).clamp(0.0, 15.0);
    let roughness = num(at(3)[0]);
    let distortion = num(at(4)[0]);
    let seed = seed_of(at(5)[0]);
    let fw = footprint(v) * scale.abs();
    let mut p = position(v, scale);
    if distortion != 0.0 {
        let d = [1u32, 2, 3].map(|k| distortion * aa(fw) * perlin(p, channel_seed(seed, k + 16)));
        p = [p[0] + d[0], p[1] + d[1], p[2] + d[2]];
    }
    let f = Fractal { octaves: detail + 1.0, lacunarity: 2.0, gain: roughness };
    channels(output, seed, |s| fractal(p, s, &f, fw, false))
}

pub(super) fn fbm(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let f = Fractal { octaves: num(at(2)[0]), lacunarity: num(at(3)[0]), gain: num(at(4)[0]) };
    let seed = seed_of(at(5)[0]);
    let fw = footprint(v) * scale.abs();
    let p = position(v, scale);
    channels(output, seed, |s| fractal(p, s, &f, fw, false))
}
