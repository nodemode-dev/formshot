//! Spectral mode's part of the transport block: the observer and illuminant at every nanometre, the reflectance
//! uplift table, the solved spectra of constant instances and the spectrum of every lamp record, all taken from
//! fsh-render-cpu's spectral module (the specification) through its public API.
//!
//! ```text
//! S + 0   header, 8 floats: [cie, uplift z, uplift coefficients, instance map, lamps, 0, 0, 0] (offsets relative to T)
//! cie: 471 records of 4 floats, 360..830 nm: XYZ-to-ACEScg times the matching functions over the y-bar integral (3),
//!      the working white's illuminant times the y-bar integral
//! uplift z: 32 floats (`uplift_table_z`); uplift coefficients: the CPU's table, 3 x 32 x 32 x 32 x 3 floats
//! instance map: one float per GPU instance, the offset of its spectra record (0: the colours are looked up per hit)
//! record, 20 floats: base, specular, transmission, coat and fuzz sigmoids (3 each), the emission sigmoid (3), the
//!      emission scale, the luminance of the ACEScg emission, 0
//! lamps: 8 floats per light record: [mode (0 lookup per radiance, 1 solved emitter, 2 blackbody), sigmoid (3), scale,
//!      blackbody table offset, 0, 0]; a blackbody table is 471 floats, the spectrum at luminance 1 times the y-bar
//!      integral
//! ```

use std::collections::HashMap;
use std::sync::OnceLock;

use fsh_core::Rgb;
use fsh_materials::SurfaceInputs;
use fsh_render_cpu::spectral::{
    reflectance, uplift_table_z, Blackbody, Emitter, Sigmoid, Wavelengths, LAMBDA_MIN, UPLIFT_TABLE_RES,
};
use fsh_scene::RenderSnapshot;

use crate::layout::{Light, LIGHT_EMISSIVE, LIGHT_SUN};

/// Nanometre steps of the observer table (360 to 830 nm).
pub const CIE_COUNT: usize = 471;
/// Floats of one spectra record.
pub const RECORD_FLOATS: usize = 20;
/// Floats of one lamp spectrum.
pub const LAMP_FLOATS: usize = 8;
/// Floats of the spectral header.
pub const SPECTRAL_HEADER: usize = 8;
/// Lamp mode: uplift each radiance from the table.
pub const LAMP_LOOKUP: f32 = 0.0;
/// Lamp mode: the emitter solved for the lamp's colour, times the radiance's luminance.
pub const LAMP_EMITTER: f32 = 1.0;
/// Lamp mode: the blackbody of a Kelvin light, times the radiance's luminance.
pub const LAMP_BLACKBODY: f32 = 2.0;

static UPLIFT: &[u8] = include_bytes!("../../fsh-render-cpu/src/spectral/uplift_table.bin");

fn uplift_coefficients() -> &'static [f32] {
    static T: OnceLock<Vec<f32>> = OnceLock::new();
    T.get_or_init(|| {
        let n = 3 * UPLIFT_TABLE_RES * UPLIFT_TABLE_RES * UPLIFT_TABLE_RES * 3;
        if UPLIFT.len() == n * 4 {
            UPLIFT.as_chunks::<4>().0.iter().map(|b| f32::from_le_bytes(*b)).collect()
        } else {
            vec![0.0; n]
        }
    })
}

/// The path wavelengths whose hero is `lambda_nm`: the sample number the CPU's visible-range warp maps to it.
fn hero_at(lambda_nm: f64) -> Wavelengths {
    let a = ((538.0 - lambda_nm) / 138.888_89).tanh();
    let u = ((0.856_910_6 - a) / 1.827_502).clamp(0.0, 1.0 - f64::from(f32::EPSILON)) as f32;
    Wavelengths::sample(u)
}

/// Per nanometre: the film's matching-function row of the hero over its sampling weight, and the illuminant.
fn cie_table() -> &'static [f32] {
    static T: OnceLock<Vec<f32>> = OnceLock::new();
    T.get_or_init(|| {
        let white = Emitter { sigmoid: Sigmoid::ONE, scale: 1.0 };
        let mut out = Vec::with_capacity(CIE_COUNT * 4);
        for k in 0..CIE_COUNT {
            let w = hero_at(f64::from(LAMBDA_MIN) + k as f64);
            let f = w.film(Rgb::new(1.0, 0.0, 0.0));
            let s = 3.0 * w.pdf[0];
            out.extend_from_slice(&[f.r * s, f.g * s, f.b * s, w.emitter(&white).r]);
        }
        out
    })
}

fn blackbody_table(b: &Blackbody) -> Vec<f32> {
    (0..CIE_COUNT).map(|k| hero_at(f64::from(LAMBDA_MIN) + k as f64).blackbody(b, 1.0).r).collect()
}

fn arr(c: Rgb) -> [f32; 3] {
    [c.r, c.g, c.b]
}

fn record(i: &SurfaceInputs) -> [f32; RECORD_FLOATS] {
    let mut r = [0.0f32; RECORD_FLOATS];
    for (k, c) in [i.base_color, i.specular_color, i.transmission_color, i.coat_color, i.fuzz_color].into_iter().enumerate() {
        r[3 * k..3 * k + 3].copy_from_slice(&reflectance(arr(c)).0);
    }
    let e = Emitter::solve(i.emission);
    r[15..18].copy_from_slice(&e.sigmoid.0);
    r[18] = e.scale;
    r[19] = i.emission.luminance();
    r
}

fn lamp_spectrum(l: &Light, block: &mut Vec<f32>, base: usize) -> [f32; LAMP_FLOATS] {
    let mut out = [0.0f32; LAMP_FLOATS];
    if l.kind == LIGHT_EMISSIVE || (l.kind == LIGHT_SUN && l.cos_inner > 0.0) {
        out[0] = LAMP_LOOKUP;
        return out;
    }
    let e = Rgb::new(l.emission[0], l.emission[1], l.emission[2]);
    if let Some(b) = Blackbody::detect(e) {
        out[0] = LAMP_BLACKBODY;
        out[5] = (base + block.len()) as f32;
        block.extend(blackbody_table(&b));
        return out;
    }
    let y = e.luminance();
    let s = if y > 0.0 && y.is_finite() { Emitter::solve(e / y) } else { Emitter::BLACK };
    out[0] = LAMP_EMITTER;
    out[1..4].copy_from_slice(&s.sigmoid.0);
    out[4] = s.scale;
    out
}

/// Appends the spectral tables to the transport block `block` (whose first float sits at T) for the GPU instances
/// `ids` and the light records `lights`; returns the sub-block's offset relative to T.
pub fn append(snap: &RenderSnapshot, ids: &[u32], lights: &[Light], block: &mut Vec<f32>) -> usize {
    let at = block.len();
    block.resize(at + SPECTRAL_HEADER, 0.0);
    block[at] = block.len() as f32;
    block.extend_from_slice(cie_table());
    block[at + 1] = block.len() as f32;
    block.extend((0..UPLIFT_TABLE_RES).map(uplift_table_z));
    block[at + 2] = block.len() as f32;
    block.extend_from_slice(uplift_coefficients());
    let map = block.len();
    block[at + 3] = map as f32;
    block.resize(map + ids.len(), 0.0);
    let mut memo: HashMap<[u32; 18], usize> = HashMap::new();
    for (k, &id) in ids.iter().enumerate() {
        let Some(inst) = snap.instances.get(id as usize) else { continue };
        let material = snap.materials.get(inst.material.index()).or_else(|| snap.materials.get(snap.default_material.index()));
        if material.is_some_and(|m| !m.program.is_constant()) {
            continue;
        }
        let i = crate::emissive::instance_inputs(snap, id as usize);
        let mut key = [0u32; 18];
        for (n, c) in [i.base_color, i.specular_color, i.transmission_color, i.coat_color, i.fuzz_color, i.emission].iter().enumerate() {
            key[3 * n..3 * n + 3].copy_from_slice(&arr(*c).map(f32::to_bits));
        }
        let r = match memo.get(&key) {
            Some(&r) => r,
            None => {
                let r = block.len();
                block.extend_from_slice(&record(&i));
                memo.insert(key, r);
                r
            }
        };
        block[map + k] = r as f32;
    }
    let lamps = block.len();
    block[at + 4] = lamps as f32;
    block.resize(lamps + lights.len().max(1) * LAMP_FLOATS, 0.0);
    let mut extra = Vec::new();
    let tail = lamps + lights.len().max(1) * LAMP_FLOATS;
    for (k, l) in lights.iter().enumerate() {
        let s = lamp_spectrum(l, &mut extra, tail);
        block[lamps + k * LAMP_FLOATS..lamps + (k + 1) * LAMP_FLOATS].copy_from_slice(&s);
    }
    block.extend(extra);
    at
}
