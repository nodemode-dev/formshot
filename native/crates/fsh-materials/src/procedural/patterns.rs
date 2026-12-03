use super::common::{aa, coord, footprint, lerp, mix3, mode, num, octave_seed, position, seed_of, splat, V4};
use super::noise::{fractal, perlin, Fractal, TURBULENCE_MEAN};
use std::f32::consts::{PI, TAU};

const CHECKER_OFFSET: f32 = 1.0e-4;

pub(super) fn checker(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let p = position(v, scale);
    let i = p.map(|x| (x + CHECKER_OFFSET).floor() as i32);
    let parity = i[0].wrapping_add(i[1]).wrapping_add(i[2]) & 1;
    let pick = if parity == 0 { 1.0 } else { 0.0 };
    let fac = lerp(0.5, pick, aa(footprint(v) * scale.abs()));
    if output == 1 {
        splat(fac)
    } else {
        mix3(at(3), at(2), fac)
    }
}

fn grey(output: u32, value: f32, colour_output: u32) -> V4 {
    if output == colour_output {
        [value, value, value, 1.0]
    } else {
        splat(value)
    }
}

pub(super) fn wave(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let distortion = num(at(2)[0]);
    let detail = num(at(3)[0]).clamp(0.0, 15.0);
    let phase = num(at(4)[0]);
    let settings = at(5);
    let seed = seed_of(settings[0]);
    let rings = mode(settings[1], 1) == 1;
    let profile = mode(settings[2], 2);
    let fw = footprint(v) * scale.abs();
    let p = position(v, scale);
    let mut s = if rings { (p[0] * p[0] + p[1] * p[1] + p[2] * p[2]).sqrt() } else { p[0] };
    if distortion != 0.0 {
        let f = Fractal { octaves: detail + 1.0, lacunarity: 2.0, gain: 0.5 };
        s += distortion * fractal(p, seed, &f, fw, false);
    }
    s += phase;
    let fr = s - s.floor();
    let y = match profile {
        1 => fr,
        2 => 1.0 - (2.0 * fr - 1.0).abs(),
        _ => 0.5 - 0.5 * (TAU * fr).cos(),
    };
    grey(output, lerp(0.5, y, aa(fw * (1.0 + distortion.abs()))), 1)
}

const FINE_ACROSS: f32 = 3.1;
const FINE_ALONG: f32 = 0.6;

pub(super) fn brushed(at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let lines = num(at(1)[0]).abs();
    let length = num(at(2)[0]).abs().max(1.0e-6);
    let strength = num(at(3)[0]);
    let seed = seed_of(at(4)[0]);
    let w = footprint(v);
    let (x, y, z) = (coord(v[0]), coord(v[1]), coord(v[2]));
    let qa = [coord(x / length), coord(y * lines), coord(z * lines)];
    let a = perlin(qa, seed) * aa((w * lines).max(w / length));
    let fine = lines * FINE_ACROSS;
    let short = length * FINE_ALONG;
    let qb = [coord(x / short), coord(y * fine), coord(z * fine)];
    let b = perlin(qb, octave_seed(seed, 1)) * aa((w * fine).max(w / short));
    splat((0.5 + strength * (0.6 * a + 0.4 * b)).clamp(0.0, 1.0))
}

const GRAIN_ACROSS: f32 = 6.0;
const GRAIN_ALONG: f32 = 0.1875;
const WOBBLE_ACROSS: f32 = 0.1;
const WOBBLE_ALONG: f32 = 0.0125;
const RING_MEAN: f32 = 0.25;

pub(super) fn wood(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let rings = num(at(2)[0]).abs();
    let distortion = num(at(3)[0]);
    let seed = seed_of(at(6)[0]);
    let fw = footprint(v) * scale.abs();
    let p = position(v, scale);
    let f = Fractal { octaves: 2.0, lacunarity: 2.0, gain: 0.5 };
    let (wa, wl) = (rings * WOBBLE_ACROSS, rings * WOBBLE_ALONG);
    let wobble = fractal([coord(p[0] * wa), coord(p[1] * wl), coord(p[2] * wa)], seed, &f, fw * wa, false);
    let r = (p[0] * p[0] + p[2] * p[2]).sqrt();
    let t = r * rings + distortion * 2.0 * wobble;
    let s = t - t.floor();
    let ring = lerp(RING_MEAN, s * s * s, aa(fw * rings * (1.0 + 0.3 * distortion.abs())));
    let (ga, gl) = (rings * GRAIN_ACROSS, rings * GRAIN_ALONG);
    let q = [coord(p[0] * ga), coord(p[1] * gl), coord(p[2] * ga)];
    let grain = perlin(q, octave_seed(seed, 7)) * aa(fw * ga);
    let value = (0.85 * ring + 0.15 * (0.5 + grain)).clamp(0.0, 1.0);
    if output == 1 {
        splat(value)
    } else {
        mix3(at(4), at(5), value)
    }
}

const TURBULENCE_FREQUENCY: f32 = 3.0;
const VEIN_MEAN: f32 = 0.1309;

pub(super) fn marble(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let scale = num(at(1)[0]);
    let veins = num(at(2)[0]);
    let distortion = num(at(3)[0]);
    let seed = seed_of(at(6)[0]);
    let fw = footprint(v) * scale.abs();
    let p = position(v, scale);
    let f = Fractal { octaves: 5.0, lacunarity: 2.0, gain: 0.5 };
    let q = p.map(|x| coord(x * TURBULENCE_FREQUENCY));
    let turbulence = TURBULENCE_MEAN + fractal(q, seed, &f, fw * TURBULENCE_FREQUENCY, true);
    let phase = veins * p[0] + distortion * 2.0 * turbulence;
    let fr = phase - phase.floor();
    let u = 1.0 - (PI * fr).sin();
    let u2 = u * u;
    let vein = u2 * u2;
    let value = lerp(VEIN_MEAN, vein, aa(fw * veins.abs() * (1.0 + distortion.abs())));
    if output == 1 {
        splat(value)
    } else {
        mix3(at(4), at(5), value)
    }
}

pub(super) fn gradient(output: u32, at: impl Fn(usize) -> V4) -> V4 {
    let v = at(0);
    let p = position(v, 1.0);
    let w = footprint(v);
    let value = match mode(at(1)[1], 3) {
        1 => {
            let x = p[0].clamp(0.0, 1.0);
            x * x
        }
        2 => {
            let r = (p[0] * p[0] + p[1] * p[1]).sqrt();
            if r > 0.0 {
                let angle = p[1].atan2(p[0]) / TAU + 0.5;
                lerp(0.5, angle, aa(w / (TAU * r)))
            } else {
                0.5
            }
        }
        3 => (1.0 - (p[0] * p[0] + p[1] * p[1] + p[2] * p[2]).sqrt()).max(0.0),
        _ => p[0].clamp(0.0, 1.0),
    };
    if output == 1 {
        [value, value, value, 1.0]
    } else {
        splat(value)
    }
}
