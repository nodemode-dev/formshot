#include "bindings.wgsl"

const SOBOL_DIMENSIONS: u32 = 64u;
const DIM_PIXEL: u32 = 0u;
const DIM_LENS: u32 = 2u;
const DIM_TIME: u32 = 4u;
const DIM_WAVELENGTH: u32 = 5u;
const DIM_BOUNCE_BASE: u32 = 6u;
const DIMS_PER_BOUNCE: u32 = 8u;
const BOUNCE_BSDF: u32 = 0u;
const BOUNCE_LIGHT: u32 = 2u;
const BOUNCE_LIGHT_SELECT: u32 = 4u;
const BOUNCE_LOBE: u32 = 5u;
const BOUNCE_ROULETTE: u32 = 6u;
const BOUNCE_SPARE: u32 = 7u;
const PCG_STREAM_INC: vec2<u32> = vec2<u32>(0x1ba2fcbfu, 0u);
const PCG_MULT: vec2<u32> = vec2<u32>(0x4c957f2du, 0x5851f42du);

struct PixelSampler {
    pixel_seed: u32,
    sample: u32,
    index: u32,
}

fn bounce_dim(bounce: u32, offset: u32) -> u32 {
    return DIM_BOUNCE_BASE + bounce * DIMS_PER_BOUNCE + offset;
}

fn hash_u32(x0: u32) -> u32 {
    var x = x0;
    x ^= x >> 16u;
    x *= 0x7feb352du;
    x ^= x >> 15u;
    x *= 0x846ca68bu;
    x ^= x >> 16u;
    return x;
}

fn hash_combine(a: u32, b: u32) -> u32 {
    return hash_u32(hash_u32(a + 0x9e3779b9u) ^ b);
}

fn hash3(a: u32, b: u32, c: u32) -> u32 {
    return hash_combine(hash_combine(a, b), c);
}

fn scramble_bits(x0: u32, seed: u32) -> u32 {
    var x = x0 + seed;
    x ^= x * 0x3c6ef372u;
    x *= 0x2c1b3c6du;
    x ^= x * 0xa54ff53au;
    x += ((seed << 16u) | (seed >> 16u)) ^ 0x510e527fu;
    x ^= x * 0x9e3779b8u;
    x *= 0x297a2d39u;
    return x;
}

fn owen_scramble(x: u32, seed: u32) -> u32 {
    return reverseBits(scramble_bits(reverseBits(x), seed));
}

fn sobol_direction(dim: u32, bit: u32) -> u32 {
    let i = dim * 32u + bit;
    return sobol.v[i >> 2u][i & 3u];
}

fn sobol_value(index: u32, dim: u32) -> u32 {
    var r = 0u;
    var i = index;
    var b = 0u;
    loop {
        if i == 0u {
            break;
        }
        if (i & 1u) == 1u {
            r ^= sobol_direction(dim, b);
        }
        i >>= 1u;
        b += 1u;
    }
    return r;
}

fn u64_add(a: vec2<u32>, b: vec2<u32>) -> vec2<u32> {
    let lo = a.x + b.x;
    return vec2<u32>(lo, a.y + b.y + select(0u, 1u, lo < a.x));
}

fn mul32_wide(a: u32, b: u32) -> vec2<u32> {
    let a0 = a & 0xffffu;
    let a1 = a >> 16u;
    let b0 = b & 0xffffu;
    let b1 = b >> 16u;
    let p00 = a0 * b0;
    let p01 = a0 * b1;
    let p10 = a1 * b0;
    let p11 = a1 * b1;
    let mid = (p00 >> 16u) + (p01 & 0xffffu) + (p10 & 0xffffu);
    return vec2<u32>((p00 & 0xffffu) | (mid << 16u), p11 + (p01 >> 16u) + (p10 >> 16u) + (mid >> 16u));
}

fn u64_mul(a: vec2<u32>, b: vec2<u32>) -> vec2<u32> {
    let w = mul32_wide(a.x, b.x);
    return vec2<u32>(w.x, w.y + a.x * b.y + a.y * b.x);
}

fn u64_shr(a: vec2<u32>, n: u32) -> vec2<u32> {
    if n == 0u {
        return a;
    }
    if n < 32u {
        return vec2<u32>((a.x >> n) | (a.y << (32u - n)), a.y >> n);
    }
    return vec2<u32>(a.y >> (n - 32u), 0u);
}

fn hash_u64(x0: vec2<u32>) -> vec2<u32> {
    var x = u64_add(x0, vec2<u32>(0x7f4a7c15u, 0x9e3779b9u));
    x = u64_mul(x ^ u64_shr(x, 30u), vec2<u32>(0x1ce4e5b9u, 0xbf58476du));
    x = u64_mul(x ^ u64_shr(x, 27u), vec2<u32>(0x133111ebu, 0x94d049bbu));
    return x ^ u64_shr(x, 31u);
}

fn pcg_step(state: vec2<u32>, inc: vec2<u32>) -> vec2<u32> {
    return u64_add(u64_mul(state, PCG_MULT), inc);
}

fn pcg_output(old: vec2<u32>) -> u32 {
    let xorshifted = u64_shr(u64_shr(old, 18u) ^ old, 27u).x;
    let rot = old.y >> 27u;
    return (xorshifted >> rot) | (xorshifted << ((32u - rot) & 31u));
}

fn pcg_advanced(seed: vec2<u32>, inc: vec2<u32>, delta0: u32) -> vec2<u32> {
    var state = pcg_step(vec2<u32>(0u, 0u), inc);
    state = pcg_step(u64_add(state, seed), inc);
    var cur_mult = PCG_MULT;
    var cur_plus = inc;
    var acc_mult = vec2<u32>(1u, 0u);
    var acc_plus = vec2<u32>(0u, 0u);
    var delta = delta0;
    loop {
        if delta == 0u {
            break;
        }
        if (delta & 1u) == 1u {
            acc_mult = u64_mul(acc_mult, cur_mult);
            acc_plus = u64_add(u64_mul(acc_plus, cur_mult), cur_plus);
        }
        cur_plus = u64_mul(u64_add(cur_mult, vec2<u32>(1u, 0u)), cur_plus);
        cur_mult = u64_mul(cur_mult, cur_mult);
        delta >>= 1u;
    }
    return u64_add(u64_mul(acc_mult, state), acc_plus);
}

fn sampler_new(pixel: u32, sample: u32, seed: u32) -> PixelSampler {
    let pixel_seed = hash3(pixel, seed, 0x0f5a17c3u);
    let index = owen_scramble(sample, hash_combine(pixel_seed, 0xa511e9b3u));
    return PixelSampler(pixel_seed, sample, index);
}

fn sampler_u32(s: PixelSampler, dim: u32) -> u32 {
    if dim < SOBOL_DIMENSIONS {
        return owen_scramble(sobol_value(s.index, dim), hash_combine(s.pixel_seed, dim));
    }
    let seed = hash_u64(vec2<u32>(s.sample, s.pixel_seed));
    return pcg_output(pcg_advanced(seed, PCG_STREAM_INC, dim - SOBOL_DIMENSIONS));
}

fn sampler_1d(s: PixelSampler, dim: u32) -> f32 {
    return f32(sampler_u32(s, dim) >> 8u) * (1.0 / 16777216.0);
}

fn sampler_2d(s: PixelSampler, dim: u32) -> vec2<f32> {
    return vec2<f32>(sampler_1d(s, dim), sampler_1d(s, dim + 1u));
}
