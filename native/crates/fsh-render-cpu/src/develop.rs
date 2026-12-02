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
    /// Scene-linear sRGB RGBA after exposure and before the display transform, straight alpha.
    pub linear: Vec<f32>,
}

/// Display value (0..1, encoded for an sRGB display) of a linear sRGB colour after exposure.
pub fn display(c: [f32; 3], tone: ToneMap) -> [f32; 3] {
    let c = [c[0].max(0.0), c[1].max(0.0), c[2].max(0.0)];
    let enc = |v: [f32; 3]| [srgb_encode(v[0].clamp(0.0, 1.0)), srgb_encode(v[1].clamp(0.0, 1.0)), srgb_encode(v[2].clamp(0.0, 1.0))];
    match tone {
        ToneMap::Neutral => enc(pbr_neutral(c)),
        ToneMap::Agx => {
            let v = agx(c);
            [v[0].clamp(0.0, 1.0), v[1].clamp(0.0, 1.0), v[2].clamp(0.0, 1.0)]
        }
        ToneMap::Aces => enc(aces_fitted(c)),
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

/// AgX (Troy Sobotka) for Rec.709 input: inset, log2 encoding over the published range, sigmoid, outset; returns display values.
pub fn agx(c: [f32; 3]) -> [f32; 3] {
    const INSET: [[f32; 3]; 3] = [
        [0.842_479_06, 0.078_433_6, 0.079_223_745],
        [0.042_328_24, 0.878_468_64, 0.079_166_13],
        [0.042_375_655, 0.078_433_6, 0.879_143],
    ];
    const OUTSET: [[f32; 3]; 3] = [
        [1.196_879, -0.098_020_88, -0.099_029_74],
        [-0.052_896_85, 1.151_903_1, -0.098_961_18],
        [-0.052_971_635, -0.098_043_45, 1.151_073_7],
    ];
    const MIN_EV: f32 = -12.473_931;
    const MAX_EV: f32 = 4.026_069;
    let v = mul3(&INSET, c);
    let enc = |x: f32| ((x.max(1.0e-10).log2()).clamp(MIN_EV, MAX_EV) - MIN_EV) / (MAX_EV - MIN_EV);
    let curve = |x: f32| {
        let x2 = x * x;
        let x4 = x2 * x2;
        15.5 * x4 * x2 - 40.14 * x4 * x + 31.96 * x4 - 6.868 * x2 * x + 0.4298 * x2 + 0.1191 * x - 0.002_32
    };
    let s = [curve(enc(v[0])), curve(enc(v[1])), curve(enc(v[2]))];
    let o = mul3(&OUTSET, s);
    let lin = |x: f32| srgb_encode(x.max(0.0).powf(2.2).clamp(0.0, 1.0));
    [lin(o[0]), lin(o[1]), lin(o[2])]
}

/// ACES filmic approximation fitted by Stephen Hill (RRT and ODT fit with its input and output matrices), linear out.
pub fn aces_fitted(c: [f32; 3]) -> [f32; 3] {
    const INPUT: [[f32; 3]; 3] = [[0.59719, 0.35458, 0.04823], [0.07600, 0.90834, 0.01566], [0.02840, 0.13383, 0.83777]];
    const OUTPUT: [[f32; 3]; 3] = [[1.60475, -0.53108, -0.07367], [-0.10208, 1.10813, -0.00605], [-0.00327, -0.07276, 1.07602]];
    let v = mul3(&INPUT, c);
    let fit = |x: f32| (x * (x + 0.024_578_6) - 0.000_090_537) / (x * (0.983_729 * x + 0.432_951) + 0.238_081);
    mul3(&OUTPUT, [fit(v[0]), fit(v[1]), fit(v[2])])
}

/// Develops mean radiance (ACEScg) and coverage into display and linear buffers.
pub fn develop(radiance: &[Rgb], alpha: &[f32], width: u32, height: u32, style: &ImageStyle, transparent: bool) -> Image {
    let n = width as usize * height as usize;
    let mut rgba8 = Vec::with_capacity(n * 4);
    let mut linear = Vec::with_capacity(n * 4);
    let gain = if style.exposure.is_finite() { 2.0f32.powf(style.exposure.clamp(-20.0, 20.0)) } else { 1.0 };
    for i in 0..n {
        let r = radiance.get(i).copied().unwrap_or(Rgb::BLACK);
        let a = alpha.get(i).copied().unwrap_or(0.0).clamp(0.0, 1.0);
        let (c, a) = if transparent {
            if a > 1.0e-4 {
                (r / a, a)
            } else {
                (Rgb::BLACK, 0.0)
            }
        } else {
            (r, 1.0)
        };
        let c = if c.is_finite() { c * gain } else { Rgb::BLACK };
        let s = c.to_linear_srgb();
        let s = [s[0].max(0.0), s[1].max(0.0), s[2].max(0.0)];
        linear.extend_from_slice(&[s[0], s[1], s[2], a]);
        let d = display(s, style.tone_map);
        for v in d {
            rgba8.push((v * 255.0 + 0.5).clamp(0.0, 255.0) as u8);
        }
        rgba8.push((a * 255.0 + 0.5).clamp(0.0, 255.0) as u8);
    }
    Image { width, height, rgba8, linear }
}
