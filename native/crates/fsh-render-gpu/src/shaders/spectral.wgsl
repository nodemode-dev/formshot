#include "bindings.wgsl"
#include "math.wgsl"
#include "sampler.wgsl"
#include "features.wgsl"
#include "motion.wgsl"
#include "lights.wgsl"

const TR_SPECTRAL: u32 = 3u;
const SP_CIE: u32 = 0u;
const SP_Z: u32 = 1u;
const SP_COEFFS: u32 = 2u;
const SP_INSTANCES: u32 = 3u;
const SP_LAMPS: u32 = 4u;
const SP_CIE_COUNT: u32 = 471u;
const SP_RECORD_FLOATS: u32 = 20u;
const SP_LAMP_FLOATS: u32 = 8u;
const SP_LAMP_LOOKUP: u32 = 0u;
const SP_LAMP_EMITTER: u32 = 1u;
const SP_LAMP_BLACKBODY: u32 = 2u;
const UPLIFT_RES: u32 = 32u;
const SIGMOID_LIMIT: f32 = 1.0e4;
const LAMBDA_MIN: f32 = 360.0;
const LAMBDA_SPAN: f32 = 470.0;
const EMITTER_PEAK: f32 = 0.5;
const D_LINE_INV_SQ: f32 = 2.896629;

var<private> wl_on: bool;
var<private> wl_lambda: vec3<f32>;
var<private> wl_t: vec3<f32>;
var<private> wl_white: vec3<f32>;
var<private> wl_f0: vec3<f32>;
var<private> wl_f1: vec3<f32>;
var<private> wl_f2: vec3<f32>;

fn spectral_on() -> bool {
    return USE_SPECTRAL && frame.transport != NONE && transport_offset(TR_SPECTRAL) != 0u;
}

fn sp_block(word: u32) -> u32 {
    return frame.transport + u32(tables[frame.transport + transport_offset(TR_SPECTRAL) + word]);
}

fn sample_visible_wavelength(u: f32) -> f32 {
    let a = clamp(0.8569106 - 1.827502 * clamp(u, 0.0, 1.0), -0.999999, 0.999999);
    return clamp(538.0 - 138.88889 * atanh(a), LAMBDA_MIN, LAMBDA_MIN + LAMBDA_SPAN);
}

fn visible_wavelength_pdf(l: f32) -> f32 {
    if !(l >= LAMBDA_MIN && l <= LAMBDA_MIN + LAMBDA_SPAN) {
        return 0.0;
    }
    let c = cosh(0.0072 * (l - 538.0));
    return 0.003939804 / (c * c);
}

fn cie_at(l: f32) -> vec4<f32> {
    let last = f32(SP_CIE_COUNT - 1u);
    let x = clampf(l - LAMBDA_MIN, 0.0, last);
    let i = min(u32(x), SP_CIE_COUNT - 2u);
    let f = x - f32(i);
    let o = sp_block(SP_CIE) + 4u * i;
    let a = vec4<f32>(tables[o], tables[o + 1u], tables[o + 2u], tables[o + 3u]);
    let b = vec4<f32>(tables[o + 4u], tables[o + 5u], tables[o + 6u], tables[o + 7u]);
    return a + (b - a) * f;
}

fn begin_wavelengths(sp: PixelSampler) {
    wl_on = spectral_on();
    if !wl_on {
        return;
    }
    let u = sampler_1d(sp, DIM_WAVELENGTH);
    var film: array<vec3<f32>, 3>;
    for (var k = 0u; k < 3u; k += 1u) {
        var v = u + f32(k) / 3.0;
        if v >= 1.0 {
            v -= 1.0;
        }
        let l = sample_visible_wavelength(v);
        let pdf = visible_wavelength_pdf(l);
        let c = cie_at(l);
        wl_lambda[k] = l;
        wl_t[k] = (l - LAMBDA_MIN) / LAMBDA_SPAN;
        wl_white[k] = c.w;
        film[k] = select(vec3<f32>(0.0), c.xyz / (3.0 * pdf), pdf > 0.0);
    }
    wl_f0 = film[0];
    wl_f1 = film[1];
    wl_f2 = film[2];
}

fn spectral_film(l: vec3<f32>) -> vec3<f32> {
    if !wl_on {
        return l;
    }
    return l.x * wl_f0 + l.y * wl_f1 + l.z * wl_f2;
}

fn sigmoid_at(c: vec3<f32>, t: f32) -> f32 {
    let x = (c.x * t + c.y) * t + c.z;
    let s = 0.5 + 0.5 * x / sqrt(1.0 + x * x);
    if finite_f32(s) {
        return s;
    }
    return select(0.0, 1.0, x > 0.0);
}

fn sigmoid_wl(c: vec3<f32>) -> vec3<f32> {
    return vec3<f32>(sigmoid_at(c, wl_t.x), sigmoid_at(c, wl_t.y), sigmoid_at(c, wl_t.z));
}

fn sigmoid_flat(v: f32) -> vec3<f32> {
    if nan_f32(v) || v <= 0.0 {
        return vec3<f32>(0.0, 0.0, -SIGMOID_LIMIT);
    }
    if v >= 1.0 {
        return vec3<f32>(0.0, 0.0, SIGMOID_LIMIT);
    }
    let x = (2.0 * v - 1.0) / (2.0 * sqrt(v * (1.0 - v)));
    return vec3<f32>(0.0, 0.0, clamp(x, -SIGMOID_LIMIT, SIGMOID_LIMIT));
}

fn uplift_lookup(rgb: vec3<f32>) -> vec3<f32> {
    var c = vec3<f32>(0.0);
    for (var k = 0u; k < 3u; k += 1u) {
        c[k] = select(0.0, clamp(rgb[k], 0.0, 1.0), finite_f32(rgb[k]));
    }
    if c.x == c.y && c.y == c.z {
        return sigmoid_flat(c.x);
    }
    var i = 2u;
    if c.x >= c.y && c.x >= c.z {
        i = 0u;
    } else if c.y >= c.z {
        i = 1u;
    }
    let z = c[i];
    let last = f32(UPLIFT_RES - 1u);
    let x = clamp(c[(i + 1u) % 3u] / z * last, 0.0, last);
    let y = clamp(c[(i + 2u) % 3u] / z * last, 0.0, last);
    let zt = sp_block(SP_Z);
    var below = 0u;
    for (var k = 0u; k < UPLIFT_RES; k += 1u) {
        if tables[zt + k] <= z {
            below += 1u;
        }
    }
    let zi = min(max(below, 1u) - 1u, UPLIFT_RES - 2u);
    let z0 = tables[zt + zi];
    let zf = clamp((z - z0) / (tables[zt + zi + 1u] - z0), 0.0, 1.0);
    let xi = min(u32(x), UPLIFT_RES - 2u);
    let yi = min(u32(y), UPLIFT_RES - 2u);
    let xf = x - f32(xi);
    let yf = y - f32(yi);
    let base = sp_block(SP_COEFFS);
    var out = vec3<f32>(0.0);
    for (var dz = 0u; dz < 2u; dz += 1u) {
        let wz = select(1.0 - zf, zf, dz == 1u);
        for (var dy = 0u; dy < 2u; dy += 1u) {
            let wy = select(1.0 - yf, yf, dy == 1u);
            for (var dx = 0u; dx < 2u; dx += 1u) {
                let w = wz * wy * select(1.0 - xf, xf, dx == 1u);
                if w == 0.0 {
                    continue;
                }
                let o = base + ((((i * UPLIFT_RES) + zi + dz) * UPLIFT_RES + yi + dy) * UPLIFT_RES + xi + dx) * 3u;
                out += w * vec3<f32>(tables[o], tables[o + 1u], tables[o + 2u]);
            }
        }
    }
    return out;
}

fn emitter_wl(sigmoid: vec3<f32>, scale: f32) -> vec3<f32> {
    if !(scale > 0.0) {
        return vec3<f32>(0.0);
    }
    return sigmoid_wl(sigmoid) * wl_white * scale;
}

fn spectral_emitted(c: vec3<f32>) -> vec3<f32> {
    if !wl_on {
        return c;
    }
    if !finite_v3(c) {
        return vec3<f32>(0.0);
    }
    let n = max(c, vec3<f32>(0.0));
    let m = max(max(n.x, n.y), n.z) / EMITTER_PEAK;
    if !(m > 0.0) {
        return vec3<f32>(0.0);
    }
    return emitter_wl(uplift_lookup(n / m), m);
}

fn spectral_record(inst: u32) -> u32 {
    let map = sp_block(SP_INSTANCES);
    let r = u32(tables[map + inst]);
    return select(NONE, frame.transport + r, r != 0u);
}

fn sp_read3(o: u32) -> vec3<f32> {
    return vec3<f32>(tables[o], tables[o + 1u], tables[o + 2u]);
}

fn spectral_inputs(inst: u32, m: ptr<function, BsdfInputs>) {
    if !wl_on {
        return;
    }
    let r = spectral_record(inst);
    if r != NONE {
        (*m).base_color = sigmoid_wl(sp_read3(r));
        (*m).specular_color = sigmoid_wl(sp_read3(r + 3u));
        (*m).transmission_color = sigmoid_wl(sp_read3(r + 6u));
        (*m).coat_color = sigmoid_wl(sp_read3(r + 9u));
        (*m).fuzz_color = sigmoid_wl(sp_read3(r + 12u));
        (*m).emission = emitter_wl(sp_read3(r + 15u), tables[r + 18u]);
        return;
    }
    (*m).base_color = sigmoid_wl(uplift_lookup((*m).base_color));
    (*m).specular_color = sigmoid_wl(uplift_lookup((*m).specular_color));
    (*m).transmission_color = sigmoid_wl(uplift_lookup((*m).transmission_color));
    (*m).coat_color = sigmoid_wl(uplift_lookup((*m).coat_color));
    (*m).fuzz_color = sigmoid_wl(uplift_lookup((*m).fuzz_color));
    (*m).emission = spectral_emitted((*m).emission);
}

fn spectral_ior(ior_d: f32, dispersion: f32) -> f32 {
    let um = max(wl_lambda.x * 1.0e-3, 0.1);
    return ior_d + (ior_d - 1.0) * dispersion * (1.0 / (um * um) - D_LINE_INV_SQ);
}

fn spectral_lamp(i: u32, le: vec3<f32>) -> vec3<f32> {
    if !wl_on {
        return le;
    }
    let o = sp_block(SP_LAMPS) + i * SP_LAMP_FLOATS;
    let mode = u32(tables[o]);
    if mode == SP_LAMP_EMITTER {
        return emitter_wl(sp_read3(o + 1u), tables[o + 4u]) * luminance(le);
    }
    if mode == SP_LAMP_BLACKBODY {
        let b = frame.transport + u32(tables[o + 5u]);
        var v = vec3<f32>(0.0);
        let last = f32(SP_CIE_COUNT - 1u);
        for (var k = 0u; k < 3u; k += 1u) {
            let x = clampf(wl_lambda[k] - LAMBDA_MIN, 0.0, last);
            let j = min(u32(x), SP_CIE_COUNT - 2u);
            let a = tables[b + j];
            v[k] = a + (tables[b + j + 1u] - a) * (x - f32(j));
        }
        return v * luminance(le);
    }
    return spectral_emitted(le);
}

fn spectral_emissive(k: u32, li: vec3<f32>) -> vec3<f32> {
    if !wl_on {
        return li;
    }
    let inst = u32(tables[emissive_record(k) + 17u]);
    let r = spectral_record(inst);
    if r != NONE && tables[r + 19u] > 0.0 {
        return emitter_wl(sp_read3(r + 15u), tables[r + 18u]) * (luminance(li) / tables[r + 19u]);
    }
    return spectral_emitted(li);
}

fn spectral_light(c: LightChoice, li: vec3<f32>) -> vec3<f32> {
    if !wl_on {
        return li;
    }
    if c.kind == CHOICE_LAMP {
        return spectral_lamp(c.index, li);
    }
    if c.kind == CHOICE_EMISSIVE {
        return spectral_emissive(c.index, li);
    }
    return spectral_emitted(li);
}
