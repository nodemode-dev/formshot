pub(super) type V4 = [f32; 4];

const SEED_MIX: [u32; 3] = [0x9E37_79B9, 0x85EB_CA6B, 0xC2B2_AE35];
const OCTAVE_MIX: u32 = 0x632B_E5AB;
const CHANNEL_MIX: u32 = 0x2545_F491;
const COORD_LIMIT: f32 = 1.0e9;
const SEED_LIMIT: f32 = 4_294_967_040.0;

pub(super) fn pcg3d(v: [u32; 3]) -> [u32; 3] {
    let mut x = v[0].wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
    let mut y = v[1].wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
    let mut z = v[2].wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
    x = x.wrapping_add(y.wrapping_mul(z));
    y = y.wrapping_add(z.wrapping_mul(x));
    z = z.wrapping_add(x.wrapping_mul(y));
    x ^= x >> 16;
    y ^= y >> 16;
    z ^= z >> 16;
    x = x.wrapping_add(y.wrapping_mul(z));
    y = y.wrapping_add(z.wrapping_mul(x));
    z = z.wrapping_add(x.wrapping_mul(y));
    [x, y, z]
}

pub(super) fn hash(c: [i32; 3], seed: u32) -> [u32; 3] {
    pcg3d([
        (c[0] as u32).wrapping_add(seed.wrapping_mul(SEED_MIX[0])),
        (c[1] as u32).wrapping_add(seed.wrapping_mul(SEED_MIX[1])),
        (c[2] as u32).wrapping_add(seed.wrapping_mul(SEED_MIX[2])),
    ])
}

pub(super) fn unit(h: u32) -> f32 {
    (h >> 8) as f32 * (1.0 / 16_777_216.0)
}

pub(super) fn octave_seed(seed: u32, i: u32) -> u32 {
    seed.wrapping_add(i.wrapping_mul(OCTAVE_MIX))
}

pub(super) fn channel_seed(seed: u32, c: u32) -> u32 {
    seed.wrapping_add(c.wrapping_mul(CHANNEL_MIX))
}

pub(super) fn seed_of(v: f32) -> u32 {
    if v.is_finite() && v > 0.0 {
        v.min(SEED_LIMIT) as u32
    } else {
        0
    }
}

pub(super) fn coord(v: f32) -> f32 {
    if v.is_finite() {
        v.clamp(-COORD_LIMIT, COORD_LIMIT)
    } else {
        0.0
    }
}

pub(super) fn num(v: f32) -> f32 {
    if v.is_finite() {
        v
    } else {
        0.0
    }
}

pub(super) fn mode(v: f32, max: u32) -> u32 {
    (num(v).clamp(0.0, 255.0) as u32).min(max)
}

pub(super) fn smoothstep(e0: f32, e1: f32, x: f32) -> f32 {
    let t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

pub(super) fn aa(r: f32) -> f32 {
    1.0 - smoothstep(0.5, 1.0, r)
}

pub(super) fn lerp(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t
}

pub(super) fn splat(v: f32) -> V4 {
    [v, v, v, v]
}

pub(super) fn colour(c: [f32; 3]) -> V4 {
    [c[0], c[1], c[2], 1.0]
}

pub(super) fn mix3(a: V4, b: V4, t: f32) -> V4 {
    [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t), 1.0]
}

pub(super) fn footprint(v: V4) -> f32 {
    if v[3].is_finite() && v[3] > 0.0 {
        v[3]
    } else {
        0.0
    }
}

pub(super) fn position(v: V4, scale: f32) -> [f32; 3] {
    [coord(v[0] * scale), coord(v[1] * scale), coord(v[2] * scale)]
}
