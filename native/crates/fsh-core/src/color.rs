use crate::error::{CoreError, Result};

/// Scene-linear colour in ACEScg (AP1 primaries, ACES white); the engine's only colour type.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Rgb {
    pub r: f32,
    pub g: f32,
    pub b: f32,
}

componentwise!(Rgb { r, g, b });
indexable!(Rgb, 3 { 0 => r, 1 => g, 2 => b });

/// ACEScg luminance weights (Y row of the AP1 to XYZ matrix).
pub const ACESCG_LUMINANCE: [f32; 3] = [0.272_228_72, 0.674_081_77, 0.053_689_52];

/// Linear sRGB (Rec.709, D65) to ACEScg, Bradford-adapted D65 to ACES white; rows act on column vectors.
pub const LINEAR_SRGB_TO_ACESCG: [[f32; 3]; 3] = [
    [0.613_097_4, 0.339_523_15, 0.047_379_45],
    [0.070_193_72, 0.916_353_9, 0.013_452_4],
    [0.020_615_593, 0.109_569_77, 0.869_814_6],
];

/// ACEScg to linear sRGB (Rec.709, D65); exact inverse of `LINEAR_SRGB_TO_ACESCG`.
pub const ACESCG_TO_LINEAR_SRGB: [[f32; 3]; 3] = [
    [1.705_051, -0.621_792_1, -0.083_258_87],
    [-0.130_256_42, 1.140_804_7, -0.010_548_319],
    [-0.024_003_357, -0.128_968_98, 1.152_972_3],
];

const XYZ_TO_LINEAR_SRGB: [[f32; 3]; 3] = [
    [3.240_97, -1.537_383_2, -0.498_610_76],
    [-0.969_243_65, 1.875_967_5, 0.041_555_06],
    [0.055_630_08, -0.203_976_96, 1.056_971_5],
];

#[inline]
fn mul3(m: &[[f32; 3]; 3], v: [f32; 3]) -> [f32; 3] {
    [
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    ]
}

/// sRGB transfer function: linear to encoded (IEC 61966-2-1), negative input maps to 0.
#[inline]
pub fn srgb_encode(v: f32) -> f32 {
    if v <= 0.003_130_8 {
        v.max(0.0) * 12.92
    } else {
        1.055 * v.powf(1.0 / 2.4) - 0.055
    }
}

/// sRGB transfer function: encoded to linear (IEC 61966-2-1), negative input maps to 0.
#[inline]
pub fn srgb_decode(v: f32) -> f32 {
    if v <= 0.040_45 {
        v.max(0.0) / 12.92
    } else {
        ((v + 0.055) / 1.055).powf(2.4)
    }
}

/// CIE 1931 xy chromaticity of a blackbody at `kelvin` (Kim et al. cubic spline, clamped to 1667..25000 K).
#[allow(clippy::excessive_precision)]
pub fn planckian_xy(kelvin: f32) -> (f32, f32) {
    let t = 1000.0 / kelvin.clamp(1667.0, 25000.0);
    let (t2, t3) = (t * t, t * t * t);
    let x = if t >= 0.25 {
        -0.266_123_9 * t3 - 0.234_358_9 * t2 + 0.877_695_6 * t + 0.179_910
    } else {
        -3.025_846_9 * t3 + 2.107_037_9 * t2 + 0.222_634_7 * t + 0.240_390
    };
    let (x2, x3) = (x * x, x * x * x);
    let y = if t >= 0.45 {
        -1.106_381_4 * x3 - 1.348_110_2 * x2 + 2.185_558_3 * x - 0.202_196_83
    } else if t >= 0.25 {
        -0.954_947_6 * x3 - 1.374_185_9 * x2 + 2.091_370_2 * x - 0.167_488_67
    } else {
        3.081_758 * x3 - 5.873_386_7 * x2 + 3.751_13 * x - 0.370_014_83
    };
    (x, y)
}

impl Rgb {
    /// Black.
    pub const BLACK: Self = Self::splat(0.0);
    /// Equal-energy white (1, 1, 1).
    pub const WHITE: Self = Self::splat(1.0);

    /// Builds an ACEScg colour.
    #[inline]
    pub const fn new(r: f32, g: f32, b: f32) -> Self {
        Self { r, g, b }
    }

    /// Neutral grey of value `v`.
    #[inline]
    pub const fn gray(v: f32) -> Self {
        Self::splat(v)
    }

    /// Relative luminance Y in ACEScg.
    #[inline]
    pub fn luminance(self) -> f32 {
        ACESCG_LUMINANCE[0] * self.r + ACESCG_LUMINANCE[1] * self.g + ACESCG_LUMINANCE[2] * self.b
    }

    /// True when every component is exactly zero.
    #[inline]
    pub fn is_black(self) -> bool {
        self.r == 0.0 && self.g == 0.0 && self.b == 0.0
    }

    /// Negative and NaN components replaced by zero.
    #[inline]
    pub fn non_negative(self) -> Self {
        self.map(|v| if v > 0.0 { v } else { 0.0 })
    }

    /// Converts linear sRGB (Rec.709 primaries, D65) to ACEScg.
    #[inline]
    pub fn from_linear_srgb(c: [f32; 3]) -> Self {
        Self::from_array(mul3(&LINEAR_SRGB_TO_ACESCG, c))
    }

    /// Converts ACEScg to linear sRGB (Rec.709 primaries, D65); may be negative or above one.
    #[inline]
    pub fn to_linear_srgb(self) -> [f32; 3] {
        mul3(&ACESCG_TO_LINEAR_SRGB, self.to_array())
    }

    /// Converts transfer-encoded sRGB in `[0, 1]` to ACEScg.
    pub fn from_srgb(c: [f32; 3]) -> Self {
        Self::from_linear_srgb([srgb_decode(c[0]), srgb_decode(c[1]), srgb_decode(c[2])])
    }

    /// Converts ACEScg to transfer-encoded sRGB clamped to `[0, 1]` (no tone mapping).
    pub fn to_srgb(self) -> [f32; 3] {
        let l = self.to_linear_srgb();
        [
            crate::math::saturate(srgb_encode(l[0])),
            crate::math::saturate(srgb_encode(l[1])),
            crate::math::saturate(srgb_encode(l[2])),
        ]
    }

    /// Converts 8-bit sRGB to ACEScg.
    pub fn from_srgb8(c: [u8; 3]) -> Self {
        Self::from_srgb([c[0] as f32 / 255.0, c[1] as f32 / 255.0, c[2] as f32 / 255.0])
    }

    /// Converts ACEScg to 8-bit sRGB, clamped and rounded.
    pub fn to_srgb8(self) -> [u8; 3] {
        let e = self.to_srgb();
        [(e[0] * 255.0 + 0.5) as u8, (e[1] * 255.0 + 0.5) as u8, (e[2] * 255.0 + 0.5) as u8]
    }

    /// Parses `#rrggbb` or `rrggbb` as 8-bit sRGB into ACEScg.
    pub fn from_srgb_hex(s: &str) -> Result<Self> {
        let h = s.trim().trim_start_matches('#');
        if h.len() != 6 || !h.bytes().all(|b| b.is_ascii_hexdigit()) {
            return Err(CoreError::ParseColor(s.to_string()));
        }
        let p = |i: usize| u8::from_str_radix(&h[i..i + 2], 16).map_err(|_| CoreError::ParseColor(s.to_string()));
        Ok(Self::from_srgb8([p(0)?, p(2)?, p(4)?]))
    }

    /// Formats as `#rrggbb` 8-bit sRGB.
    pub fn to_srgb_hex(self) -> String {
        let c = self.to_srgb8();
        format!("#{:02x}{:02x}{:02x}", c[0], c[1], c[2])
    }

    /// Blackbody colour at `kelvin` with luminance 1; neutral near 6504 K (D65 is the display white).
    pub fn from_kelvin(kelvin: f32) -> Self {
        let (x, y) = planckian_xy(kelvin);
        let xyz = [x / y, 1.0, (1.0 - x - y) / y];
        let lin = mul3(&XYZ_TO_LINEAR_SRGB, xyz);
        let c = Self::from_linear_srgb(lin).non_negative();
        let l = c.luminance();
        if l > 0.0 {
            c / l
        } else {
            Self::WHITE
        }
    }
}
