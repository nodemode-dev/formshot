mod aces;
mod agx;
mod colour;
mod effects;
mod fastmath;
mod grade;
mod ocio;
mod ocio_link;
mod quant;

pub use aces::{aces_encode, aces_srgb, aces_srgb_linear, aces_srgb_reference, odt_srgb_100, rrt};
pub use agx::{agx, agx_display, agx_display_linear, agx_rec2020, agx_sigmoid};
pub use fastmath::{exp2 as fast_exp2, log2 as fast_log2};
pub use quant::{srgb_quantizer, Quantizer};
pub use effects::{apply_effects, bloom, bloom_weight, chromatic_aberration, sharpen, vignette, vignette_gain};
pub use grade::{chosen_white, tone_masks, white_balance_matrix, Grade, MID_GREY, NEUTRAL_KELVIN, TINT_DUV, TONE_STOPS};
pub use ocio::{ocio_available, ocio_forget, ocio_info, ocio_processor, ocio_refusal, set_ocio_backend, OcioBackend, OcioConfigInfo, OcioDisplay, OcioProcessor, NO_OCIO};
pub use ocio_link::install_ocio;

use fsh_core::{srgb_encode, Rgb};
use fsh_scene::{ImageStyle, ToneMap};

/// A developed picture.
#[derive(Clone, Debug, PartialEq)]
pub struct Image {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Display-encoded 8-bit RGBA, straight alpha, row 0 at the top.
    pub rgba8: Vec<u8>,
    /// Scene-linear sRGB RGBA after exposure, grade and effects and before the display transform, straight alpha.
    pub linear: Vec<f32>,
}

/// A built-in display transform, for listings.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct DisplayTransformInfo {
    /// Name as `tone_map` takes it.
    pub name: &'static str,
    /// English label.
    pub label: &'static str,
    /// What it does.
    pub description: &'static str,
    /// Where it comes from.
    pub source: &'static str,
}

/// The built-in display transforms, the default first.
pub const DISPLAY_TRANSFORMS: &[DisplayTransformInfo] = &[
    DisplayTransformInfo {
        name: "neutral",
        label: "PBR Neutral",
        description: "Keeps base colours as authored up to 0.8 and compresses brighter light toward white with little hue shift.",
        source: "Khronos PBR Neutral tone mapper specification (Khronos Group, 2024)",
    },
    DisplayTransformInfo {
        name: "agx",
        label: "AgX",
        description: "Film-like curve over 16.5 stops with highlights that desaturate toward white.",
        source: "AgX base (T. Sobotka) as built for Blender 4 by E. Chow: Rec.2020 inset and outset matrices, the tunable sigmoid, 40% hue restoration",
    },
    DisplayTransformInfo {
        name: "aces",
        label: "ACES 1.3 sRGB",
        description: "The ACES 1.3 output transform for a 100 nit sRGB display in a dim surround.",
        source: "ACES 1.3 CTL reference (RRT.ctl and ODT.Academy.sRGB_100nits_dim.ctl), Academy of Motion Picture Arts and Sciences",
    },
    DisplayTransformInfo {
        name: "srgb",
        label: "sRGB (clipped)",
        description: "Linear light clipped to 0..1 and sRGB encoded; no curve.",
        source: "IEC 61966-2-1",
    },
    DisplayTransformInfo {
        name: "raw",
        label: "Raw",
        description: "Linear values clipped to 0..1 without any encoding, for data checks.",
        source: "none",
    },
];

/// Display value (0..1, encoded for an sRGB display) of a linear sRGB colour after exposure. AgX here enters from
/// linear sRGB and ACES from linear sRGB converted to ACEScg; `develop` feeds both from ACEScg. An OpenColorIO choice
/// has no per-colour form here and shows as PBR Neutral.
pub fn display(c: [f32; 3], tone: ToneMap) -> [f32; 3] {
    let c = [c[0].max(0.0), c[1].max(0.0), c[2].max(0.0)];
    let enc = |v: [f32; 3]| [srgb_encode(v[0].clamp(0.0, 1.0)), srgb_encode(v[1].clamp(0.0, 1.0)), srgb_encode(v[2].clamp(0.0, 1.0))];
    match tone {
        ToneMap::Neutral | ToneMap::Ocio(_) => enc(pbr_neutral(c)),
        ToneMap::Agx => agx(c),
        ToneMap::Aces => aces_srgb(Rgb::from_linear_srgb(c).to_array()),
        ToneMap::Srgb => enc(c),
        ToneMap::Raw => [c[0].clamp(0.0, 1.0), c[1].clamp(0.0, 1.0), c[2].clamp(0.0, 1.0)],
    }
}

/// Khronos PBR Neutral tone mapper, per its specification.
pub fn pbr_neutral(c: [f32; 3]) -> [f32; 3] {
    const START: f32 = 0.8 - 0.04;
    const DESAT: f32 = 0.15;
    let x = c[0].min(c[1]).min(c[2]);
    let offset = if x < 0.08 { x - 6.25 * x * x } else { 0.04 };
    let mut v = [c[0] - offset, c[1] - offset, c[2] - offset];
    let peak = v[0].max(v[1]).max(v[2]);
    if peak < START {
        return v;
    }
    let d = 1.0 - START;
    let new_peak = 1.0 - d * d / (peak + d - START);
    let k = new_peak / peak;
    let g = 1.0 - 1.0 / (DESAT * (peak - new_peak) + 1.0);
    for ch in v.iter_mut() {
        *ch = *ch * k * (1.0 - g) + new_peak * g;
    }
    v
}

fn mul3(m: &[[f32; 3]; 3], v: [f32; 3]) -> [f32; 3] {
    [
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    ]
}

/// ACES filmic approximation fitted by Stephen Hill (RRT and ODT fit with its input and output matrices), linear out.
pub fn aces_fitted(c: [f32; 3]) -> [f32; 3] {
    const INPUT: [[f32; 3]; 3] = [[0.59719, 0.35458, 0.04823], [0.07600, 0.90834, 0.01566], [0.02840, 0.13383, 0.83777]];
    const OUTPUT: [[f32; 3]; 3] = [[1.60475, -0.53108, -0.07367], [-0.10208, 1.10813, -0.00605], [-0.00327, -0.07276, 1.07602]];
    let v = mul3(&INPUT, c);
    let fit = |x: f32| (x * (x + 0.024_578_6) - 0.000_090_537) / (x * (0.983_729 * x + 0.432_951) + 0.238_081);
    mul3(&OUTPUT, [fit(v[0]), fit(v[1]), fit(v[2])])
}

/// How a film smaller than the output is enlarged.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Upscale {
    /// The film pixel whose area holds the output pixel centre.
    Nearest,
    /// Bilinear between the four nearest film pixel centres, edges clamped.
    #[default]
    Bilinear,
}

/// Enlarges row-major radiance and coverage from `sw` x `sh` to `dw` x `dh`. Output pixel centre (x + 0.5, y + 0.5)
/// maps to film position ((x + 0.5) * sw / dw, (y + 0.5) * sh / dh); nearest takes the pixel containing it,
/// bilinear blends the pixel centres around it (position minus 0.5, clamped to the film).
pub fn upscale(radiance: &[Rgb], alpha: &[f32], sw: u32, sh: u32, dw: u32, dh: u32, mode: Upscale) -> (Vec<Rgb>, Vec<f32>) {
    let (sw, sh, dw, dh) = (sw as usize, sh as usize, dw as usize, dh as usize);
    let n = dw * dh;
    let mut out_r = Vec::with_capacity(n);
    let mut out_a = Vec::with_capacity(n);
    if sw == 0 || sh == 0 || radiance.len() < sw * sh || alpha.len() < sw * sh {
        return (vec![Rgb::BLACK; n], vec![0.0; n]);
    }
    let kx = sw as f32 / dw.max(1) as f32;
    let ky = sh as f32 / dh.max(1) as f32;
    for y in 0..dh {
        let fy = (y as f32 + 0.5) * ky;
        for x in 0..dw {
            let fx = (x as f32 + 0.5) * kx;
            match mode {
                Upscale::Nearest => {
                    let i = (fy as usize).min(sh - 1) * sw + (fx as usize).min(sw - 1);
                    out_r.push(radiance[i]);
                    out_a.push(alpha[i]);
                }
                Upscale::Bilinear => {
                    let px = (fx - 0.5).clamp(0.0, (sw - 1) as f32);
                    let py = (fy - 0.5).clamp(0.0, (sh - 1) as f32);
                    let (x0, y0) = (px as usize, py as usize);
                    let (x1, y1) = ((x0 + 1).min(sw - 1), (y0 + 1).min(sh - 1));
                    let (tx, ty) = (px - x0 as f32, py - y0 as f32);
                    let at = |xx: usize, yy: usize| yy * sw + xx;
                    let r = (radiance[at(x0, y0)] * (1.0 - tx) + radiance[at(x1, y0)] * tx) * (1.0 - ty)
                        + (radiance[at(x0, y1)] * (1.0 - tx) + radiance[at(x1, y1)] * tx) * ty;
                    let a = (alpha[at(x0, y0)] * (1.0 - tx) + alpha[at(x1, y0)] * tx) * (1.0 - ty)
                        + (alpha[at(x0, y1)] * (1.0 - tx) + alpha[at(x1, y1)] * tx) * ty;
                    out_r.push(r);
                    out_a.push(a);
                }
            }
        }
    }
    (out_r, out_a)
}

/// Develops mean radiance (ACEScg) and coverage into display and linear buffers.
pub fn develop(radiance: &[Rgb], alpha: &[f32], width: u32, height: u32, style: &ImageStyle, transparent: bool) -> Image {
    develop_into(radiance, alpha, width, height, style, transparent, None)
}

/// `develop`, and for AgX and ACES also the display values before the 8-bit step, for files with more bits.
pub fn develop_precise(radiance: &[Rgb], alpha: &[f32], width: u32, height: u32, style: &ImageStyle, transparent: bool) -> (Image, Option<Vec<[f32; 3]>>) {
    let mut shown = matches!(style.tone_map, ToneMap::Agx | ToneMap::Aces).then(Vec::new);
    let image = develop_into(radiance, alpha, width, height, style, transparent, shown.as_mut());
    (image, shown)
}

fn develop_into(radiance: &[Rgb], alpha: &[f32], width: u32, height: u32, style: &ImageStyle, transparent: bool, precise: Option<&mut Vec<[f32; 3]>>) -> Image {
    let (w, h) = (width as usize, height as usize);
    let n = w * h;
    let gain = if style.exposure.is_finite() { 2.0f32.powf(style.exposure.clamp(-20.0, 20.0)) } else { 1.0 };
    let cover: Vec<f32> = (0..n)
        .map(|i| {
            let a = alpha.get(i).copied().unwrap_or(0.0).clamp(0.0, 1.0);
            if !transparent {
                1.0
            } else if a > 1.0e-4 {
                a
            } else {
                0.0
            }
        })
        .collect();
    let grade = Grade::new(style);
    let mut colour = vec![[0.0f32; 3]; n];
    effects::rows_mut(&mut colour, w, |y, row| {
        for (x, o) in row.iter_mut().enumerate() {
            let i = y * w + x;
            let r = radiance.get(i).copied().unwrap_or(Rgb::BLACK);
            let c = if !transparent {
                r
            } else if cover[i] > 0.0 {
                r / cover[i]
            } else {
                Rgb::BLACK
            };
            let c = if c.is_finite() { c * gain } else { Rgb::BLACK };
            *o = c.to_array();
        }
        if !grade.is_identity() {
            grade.apply_row(row);
        }
    });
    if !style.effects_off() {
        apply_effects(&mut colour, w, h, style);
    }
    if let Some(out) = precise {
        out.extend(colour.iter().map(|&c| match style.tone_map {
            ToneMap::Aces => aces_srgb_linear(c).map(|v| aces_encode(v.clamp(0.0, 1.0))),
            _ => agx_display_linear(colour::apply_f(&colour::matrices().ap1_to_rec2020, c)).map(|v| srgb_encode(v.clamp(0.0, 1.0))),
        }));
    }
    let ocio = match style.tone_map {
        ToneMap::Ocio(_) => ocio_processor(style.tone_map).ok(),
        _ => None,
    };
    let m = colour::matrices();
    let (qs, qa) = (quant::srgb_quantizer(), aces_quantizer());
    let mut rgba8 = vec![0u8; n * 4];
    let mut linear = vec![0f32; n * 4];
    let q = |v: f32| (v * 255.0 + 0.5).clamp(0.0, 255.0) as u8;
    effects::rows_mut(&mut linear, w * 4, |y, row| {
        for (x, o) in row.as_chunks_mut::<4>().0.iter_mut().enumerate() {
            let i = y * w + x;
            let s = Rgb::from_array(colour[i]).to_linear_srgb();
            *o = [s[0].max(0.0), s[1].max(0.0), s[2].max(0.0), cover[i]];
        }
    });
    effects::rows_mut(&mut rgba8, w * 4, |y, row| {
        let line = &colour[y * w..(y + 1) * w];
        let lin = &linear[y * w * 4..(y + 1) * w * 4];
        let shown: Option<Vec<[f32; 3]>> = ocio.as_ref().map(|p| {
            let mut v = line.to_vec();
            p.apply(&mut v);
            v
        });
        for (x, o) in row.as_chunks_mut::<4>().0.iter_mut().enumerate() {
            let s = [lin[4 * x], lin[4 * x + 1], lin[4 * x + 2]];
            let a = q(lin[4 * x + 3]);
            *o = match (&shown, style.tone_map) {
                (Some(v), _) => {
                    let d = v[x];
                    [q(d[0]), q(d[1]), q(d[2]), a]
                }
                (None, ToneMap::Agx) => {
                    let d = agx_display_linear(colour::apply_f(&m.ap1_to_rec2020, line[x]));
                    [qs.code(d[0]), qs.code(d[1]), qs.code(d[2]), a]
                }
                (None, ToneMap::Aces) => {
                    let d = aces_srgb_linear(line[x]);
                    [qa.code(d[0]), qa.code(d[1]), qa.code(d[2]), a]
                }
                (None, ToneMap::Srgb) => [qs.code(s[0]), qs.code(s[1]), qs.code(s[2]), a],
                (None, ToneMap::Raw) => [q(s[0].min(1.0)), q(s[1].min(1.0)), q(s[2].min(1.0)), a],
                (None, _) => {
                    let d = pbr_neutral(s);
                    [qs.code(d[0]), qs.code(d[1]), qs.code(d[2]), a]
                }
            };
        }
    });
    Image { width, height, rgba8, linear }
}

fn aces_quantizer() -> &'static quant::Quantizer {
    static Q: std::sync::OnceLock<quant::Quantizer> = std::sync::OnceLock::new();
    Q.get_or_init(|| quant::Quantizer::new(aces_encode))
}
