use crate::math::Vec2;
use std::sync::OnceLock;

/// Number of dimensions served by Owen-scrambled Sobol; later dimensions come from a hashed PCG32 stream.
pub const SOBOL_DIMENSIONS: u32 = 64;

/// 2D: sub-pixel jitter (dims 0, 1).
pub const DIM_PIXEL: u32 = 0;
/// 2D: thin-lens aperture position (dims 2, 3).
pub const DIM_LENS: u32 = 2;
/// 1D: shutter time (dim 4).
pub const DIM_TIME: u32 = 4;
/// 1D: wavelength or spectral channel choice (dim 5).
pub const DIM_WAVELENGTH: u32 = 5;
/// First dimension of bounce 0.
pub const DIM_BOUNCE_BASE: u32 = 6;
/// Dimensions consumed per bounce.
pub const DIMS_PER_BOUNCE: u32 = 8;
/// Bounce offset, 2D: BSDF direction.
pub const BOUNCE_BSDF: u32 = 0;
/// Bounce offset, 2D: position on the chosen light.
pub const BOUNCE_LIGHT: u32 = 2;
/// Bounce offset, 1D: which light to sample.
pub const BOUNCE_LIGHT_SELECT: u32 = 4;
/// Bounce offset, 1D: which BSDF lobe to sample.
pub const BOUNCE_LOBE: u32 = 5;
/// Bounce offset, 1D: Russian roulette.
pub const BOUNCE_ROULETTE: u32 = 6;
/// Bounce offset, 1D: spare (layer choice, transmission tracking).
pub const BOUNCE_SPARE: u32 = 7;

/// Dimension of `offset` within bounce `bounce` (bounce 0 is the camera-ray hit).
#[inline]
pub const fn bounce_dim(bounce: u32, offset: u32) -> u32 {
    DIM_BOUNCE_BASE + bounce * DIMS_PER_BOUNCE + offset
}

/// Stateless 32-bit integer hash (lowbias32 finaliser).
#[inline]
pub const fn hash_u32(mut x: u32) -> u32 {
    x ^= x >> 16;
    x = x.wrapping_mul(0x7feb_352d);
    x ^= x >> 15;
    x = x.wrapping_mul(0x846c_a68b);
    x ^= x >> 16;
    x
}

/// Order-dependent combination of two 32-bit values into a hash.
#[inline]
pub const fn hash_combine(a: u32, b: u32) -> u32 {
    hash_u32(hash_u32(a.wrapping_add(0x9e37_79b9)) ^ b)
}

/// Order-dependent hash of three 32-bit values.
#[inline]
pub const fn hash3(a: u32, b: u32, c: u32) -> u32 {
    hash_combine(hash_combine(a, b), c)
}

/// Stateless 64-bit integer hash (splitmix64 finaliser).
#[inline]
pub const fn hash_u64(mut x: u64) -> u64 {
    x = x.wrapping_add(0x9e37_79b9_7f4a_7c15);
    x = (x ^ (x >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
    x = (x ^ (x >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
    x ^ (x >> 31)
}

/// FNV-1a 64-bit hash of bytes (for seeds derived from names).
pub fn hash_bytes(bytes: &[u8]) -> u64 {
    let mut h: u64 = 0xcbf2_9ce4_8422_2325;
    for b in bytes {
        h ^= *b as u64;
        h = h.wrapping_mul(0x0000_0100_0000_01b3);
    }
    h
}

/// Maps 32 random bits to `[0, 1)` using the top 24 bits.
#[inline]
pub fn u32_to_unit_f32(x: u32) -> f32 {
    (x >> 8) as f32 * (1.0 / 16_777_216.0)
}

const PCG_MULT: u64 = 6_364_136_223_846_793_005;

/// PCG32 generator (XSH RR output, 64-bit state, selectable stream).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Pcg32 {
    state: u64,
    inc: u64,
}

impl Pcg32 {
    /// Generator seeded with `seed` on stream `stream`.
    pub fn new(seed: u64, stream: u64) -> Self {
        let mut g = Self { state: 0, inc: (stream << 1) | 1 };
        g.step();
        g.state = g.state.wrapping_add(seed);
        g.step();
        g
    }

    #[inline]
    fn step(&mut self) {
        self.state = self.state.wrapping_mul(PCG_MULT).wrapping_add(self.inc);
    }

    /// Next 32 random bits.
    #[inline]
    pub fn next_u32(&mut self) -> u32 {
        let old = self.state;
        self.step();
        let xorshifted = (((old >> 18) ^ old) >> 27) as u32;
        xorshifted.rotate_right((old >> 59) as u32)
    }

    /// Next value in `[0, 1)`.
    #[inline]
    pub fn next_f32(&mut self) -> f32 {
        u32_to_unit_f32(self.next_u32())
    }

    /// Next unbiased integer in `[0, bound)`; 0 when `bound` is 0.
    pub fn next_bounded(&mut self, bound: u32) -> u32 {
        if bound == 0 {
            return 0;
        }
        let threshold = bound.wrapping_neg() % bound;
        loop {
            let r = self.next_u32();
            if r >= threshold {
                return r % bound;
            }
        }
    }

    /// Skips `delta` outputs in O(log delta).
    pub fn advance(&mut self, mut delta: u64) {
        let (mut cur_mult, mut cur_plus) = (PCG_MULT, self.inc);
        let (mut acc_mult, mut acc_plus) = (1u64, 0u64);
        while delta > 0 {
            if delta & 1 == 1 {
                acc_mult = acc_mult.wrapping_mul(cur_mult);
                acc_plus = acc_plus.wrapping_mul(cur_mult).wrapping_add(cur_plus);
            }
            cur_plus = cur_mult.wrapping_add(1).wrapping_mul(cur_plus);
            cur_mult = cur_mult.wrapping_mul(cur_mult);
            delta >>= 1;
        }
        self.state = acc_mult.wrapping_mul(self.state).wrapping_add(acc_plus);
    }
}

#[inline]
const fn scramble_bits(mut x: u32, seed: u32) -> u32 {
    x = x.wrapping_add(seed);
    x ^= x.wrapping_mul(0x3c6e_f372);
    x = x.wrapping_mul(0x2c1b_3c6d);
    x ^= x.wrapping_mul(0xa54f_f53a);
    x = x.wrapping_add(seed.rotate_left(16) ^ 0x510e_527f);
    x ^= x.wrapping_mul(0x9e37_79b8);
    x = x.wrapping_mul(0x297a_2d39);
    x
}

/// Nested uniform (Owen) scramble of a 32-bit binary fraction, hash based; a bijection for each seed.
#[inline]
pub const fn owen_scramble(x: u32, seed: u32) -> u32 {
    scramble_bits(x.reverse_bits(), seed).reverse_bits()
}

struct SobolTable {
    v: [[u32; 32]; SOBOL_DIMENSIONS as usize],
}

fn poly_mulmod(a: u64, b: u64, p: u64, deg: u32) -> u64 {
    let mut r = 0u64;
    let mut a = a;
    let mut b = b;
    while b != 0 {
        if b & 1 == 1 {
            r ^= a;
        }
        b >>= 1;
        a <<= 1;
        if a >> deg & 1 == 1 {
            a ^= p;
        }
    }
    r
}

fn x_pow_mod(e: u64, p: u64, deg: u32) -> u64 {
    let mut result = 1u64;
    let mut base = if deg == 1 { 2 ^ p } else { 2 };
    let mut e = e;
    while e > 0 {
        if e & 1 == 1 {
            result = poly_mulmod(result, base, p, deg);
        }
        base = poly_mulmod(base, base, p, deg);
        e >>= 1;
    }
    result
}

fn is_primitive(p: u64, deg: u32) -> bool {
    let order = (1u64 << deg) - 1;
    if x_pow_mod(order, p, deg) != 1 {
        return false;
    }
    let mut n = order;
    let mut q = 2u64;
    while q * q <= n {
        if n.is_multiple_of(q) {
            if x_pow_mod(order / q, p, deg) == 1 {
                return false;
            }
            while n.is_multiple_of(q) {
                n /= q;
            }
        }
        q += 1;
    }
    if n > 1 && n != order && x_pow_mod(order / n, p, deg) == 1 {
        return false;
    }
    true
}

fn primitive_polynomials(count: usize) -> Vec<(u32, u32)> {
    let mut out = Vec::with_capacity(count);
    let mut deg = 1u32;
    while out.len() < count {
        let inner = if deg == 1 { 1 } else { 1u32 << (deg - 1) };
        for a in 0..inner {
            let p = (1u64 << deg) | ((a as u64) << 1) | 1;
            if is_primitive(p, deg) {
                out.push((deg, a));
                if out.len() == count {
                    break;
                }
            }
        }
        deg += 1;
    }
    out
}

fn directions(s: u32, a: u32, m: &[u32]) -> [u32; 32] {
    let s = s as usize;
    let mut v = [0u32; 32];
    for i in 0..32 {
        if i < s {
            v[i] = m[i] << (31 - i);
        } else {
            let mut x = v[i - s] ^ (v[i - s] >> s);
            for k in 1..s {
                if (a >> (s - 1 - k)) & 1 == 1 {
                    x ^= v[i - k];
                }
            }
            v[i] = x;
        }
    }
    v
}

const SEARCH_LOG2: usize = 7;
const SEARCH_POINTS: usize = 1 << SEARCH_LOG2;
const SEARCH_CANDIDATES: u32 = 64;
const SEARCH_FINALISTS: usize = 8;
const SEARCH_WINDOW: usize = 4;

fn first_points(v: &[u32; 32]) -> [u32; SEARCH_POINTS] {
    let mut p = [0u32; SEARCH_POINTS];
    for (i, out) in p.iter_mut().enumerate() {
        *out = sobol_with(v, i as u32);
    }
    p
}

fn pair_defects(a: &[u32; SEARCH_POINTS], b: &[u32; SEARCH_POINTS], cells: &mut [u8; SEARCH_POINTS]) -> u64 {
    let mut total = 0u64;
    for n in 1..=SEARCH_LOG2 {
        let count = 1usize << n;
        let weight = (SEARCH_POINTS >> n) as u64;
        for ax in 0..=n {
            let ay = n - ax;
            cells[..count].fill(0);
            for i in 0..count {
                let cx = if ax == 0 { 0 } else { (a[i] >> (32 - ax)) as usize };
                let cy = if ay == 0 { 0 } else { (b[i] >> (32 - ay)) as usize };
                cells[(cx << ay) | cy] = 1;
            }
            let empty = cells[..count].iter().filter(|c| **c == 0).count() as u64;
            total += empty * weight;
        }
    }
    total
}

fn build_table() -> SobolTable {
    let n = SOBOL_DIMENSIONS as usize;
    let polys = primitive_polynomials(n - 1);
    let mut v = [[0u32; 32]; SOBOL_DIMENSIONS as usize];
    let mut pts: Vec<[u32; SEARCH_POINTS]> = Vec::with_capacity(n);
    for (i, d) in v[0].iter_mut().enumerate() {
        *d = 1u32 << (31 - i);
    }
    pts.push(first_points(&v[0]));
    let mut cells = [0u8; SEARCH_POINTS];
    for dim in 1..n {
        let (s, a) = polys[dim - 1];
        let partner = if dim % 2 == 1 { Some(dim - 1) } else { None };
        let total = if s == 1 { 1 } else { SEARCH_CANDIDATES };
        let mut pool: Vec<(u64, [u32; 32], [u32; SEARCH_POINTS])> = Vec::with_capacity(total as usize);
        for c in 0..total {
            let mut rng = Pcg32::new(hash_u64(((dim as u64) << 32) | c as u64), 0x50b0_1d1e);
            let m: Vec<u32> = (1..=s).map(|k| if c == 0 { 1 } else { (rng.next_u32() & ((1u32 << k) - 1)) | 1 }).collect();
            let dv = directions(s, a, &m);
            let p = first_points(&dv);
            let score = partner.map_or(0, |j| pair_defects(&pts[j], &p, &mut cells));
            pool.push((score, dv, p));
        }
        let best_partner = pool.iter().map(|e| e.0).min().unwrap_or(0);
        pool.retain(|e| e.0 == best_partner);
        pool.truncate(SEARCH_FINALISTS);
        let mut priors: Vec<usize> = vec![0];
        if dim > 1 {
            priors.push(1);
        }
        for j in dim.saturating_sub(SEARCH_WINDOW)..dim {
            if !priors.contains(&j) {
                priors.push(j);
            }
        }
        priors.retain(|j| Some(*j) != partner);
        let mut best: Option<(u64, usize)> = None;
        for (i, (_, _, p)) in pool.iter().enumerate() {
            let score: u64 = priors.iter().map(|j| pair_defects(&pts[*j], p, &mut cells)).sum();
            if best.is_none_or(|(b, _)| score < b) {
                best = Some((score, i));
            }
        }
        let (_, dv, p) = pool.swap_remove(best.map_or(0, |b| b.1));
        v[dim] = dv;
        pts.push(p);
    }
    SobolTable { v }
}

fn table() -> &'static SobolTable {
    static TABLE: OnceLock<SobolTable> = OnceLock::new();
    TABLE.get_or_init(build_table)
}

#[inline]
fn sobol_with(v: &[u32; 32], index: u32) -> u32 {
    let mut r = 0u32;
    let mut i = index;
    let mut b = 0usize;
    while i != 0 {
        if i & 1 == 1 {
            r ^= v[b];
        }
        i >>= 1;
        b += 1;
    }
    r
}

/// Unscrambled Sobol point `index` in dimension `dim` as a 32-bit fraction; 0 for `dim >= 64`.
pub fn sobol_raw(index: u32, dim: u32) -> u32 {
    if dim < SOBOL_DIMENSIONS {
        sobol_with(&table().v[dim as usize], index)
    } else {
        0
    }
}

/// Builds the Sobol direction table now instead of on first use.
pub fn warm_up() {
    let _ = table();
}

/// Sampler state for one (pixel, sample, seed); every draw is a pure function of these and the dimension.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct PixelSampler {
    pixel_seed: u32,
    sample: u32,
    index: u32,
}

impl PixelSampler {
    /// State for `pixel` (row-major index y * width + x), `sample` and the render `seed`.
    #[inline]
    pub fn new(pixel: u32, sample: u32, seed: u32) -> Self {
        let pixel_seed = hash3(pixel, seed, 0x0f5a_17c3);
        let index = owen_scramble(sample, hash_combine(pixel_seed, 0xa511_e9b3));
        Self { pixel_seed, sample, index }
    }

    /// 32 random bits for `dim`.
    #[inline]
    pub fn get_u32(&self, dim: u32) -> u32 {
        if dim < SOBOL_DIMENSIONS {
            let s = sobol_with(&table().v[dim as usize], self.index);
            owen_scramble(s, hash_combine(self.pixel_seed, dim))
        } else {
            let key = ((self.pixel_seed as u64) << 32) | self.sample as u64;
            let mut rng = Pcg32::new(hash_u64(key), 0x0dd1_7e5f);
            rng.advance((dim - SOBOL_DIMENSIONS) as u64);
            rng.next_u32()
        }
    }

    /// Value in `[0, 1)` for `dim`.
    #[inline]
    pub fn get_1d(&self, dim: u32) -> f32 {
        u32_to_unit_f32(self.get_u32(dim))
    }

    /// Point in `[0, 1)^2` from dims `dim` and `dim + 1`.
    #[inline]
    pub fn get_2d(&self, dim: u32) -> Vec2 {
        Vec2::new(self.get_1d(dim), self.get_1d(dim.wrapping_add(1)))
    }
}

/// One sampler value in `[0, 1)`; pure function of its arguments.
#[inline]
pub fn sample_1d(pixel: u32, sample: u32, dim: u32, seed: u32) -> f32 {
    PixelSampler::new(pixel, sample, seed).get_1d(dim)
}

/// One sampler point in `[0, 1)^2` from dims `dim`, `dim + 1`; pure function of its arguments.
#[inline]
pub fn sample_2d(pixel: u32, sample: u32, dim: u32, seed: u32) -> Vec2 {
    PixelSampler::new(pixel, sample, seed).get_2d(dim)
}
