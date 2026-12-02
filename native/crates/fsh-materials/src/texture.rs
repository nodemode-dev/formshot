use crate::program::{Filter, Wrap};
use fsh_core::Vec2;
use std::sync::Arc;

/// How texel values become shading values.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash, serde::Serialize, serde::Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ColourSpace {
    /// sRGB transfer and primaries: decode, then convert to ACEScg.
    #[default]
    Srgb,
    /// Linear values with sRGB primaries: convert to ACEScg.
    Linear,
    /// Linear ACEScg: used as stored.
    Acescg,
    /// Non-colour data (roughness, normals, heights): used as stored.
    Data,
}

impl ColourSpace {
    /// Directory code used by the GPU packing (0 srgb, 1 linear, 2 acescg, 3 data).
    pub fn code(self) -> u32 {
        self as u32
    }

    /// Converts a filtered, already decoded RGBA value to shading space: sRGB primaries to ACEScg for `srgb` and
    /// `linear`, unchanged for `acescg` and `data`; alpha is never changed.
    pub fn to_shading(self, v: [f32; 4]) -> [f32; 4] {
        match self {
            ColourSpace::Srgb | ColourSpace::Linear => {
                let c = fsh_core::Rgb::from_linear_srgb([v[0], v[1], v[2]]);
                [c.r, c.g, c.b, v[3]]
            }
            ColourSpace::Acescg | ColourSpace::Data => v,
        }
    }

    /// Parses "srgb", "linear", "acescg" or "data" (also "raw" and "non_color" for data).
    pub fn parse(s: &str) -> Option<ColourSpace> {
        match s.trim().to_ascii_lowercase().as_str() {
            "srgb" | "s_rgb" => Some(ColourSpace::Srgb),
            "linear" | "linear_srgb" => Some(ColourSpace::Linear),
            "acescg" | "aces_cg" => Some(ColourSpace::Acescg),
            "data" | "raw" | "non_color" | "non_colour" => Some(ColourSpace::Data),
            _ => None,
        }
    }
}

/// The exact sRGB decode of every 8-bit code (`srgb_decode(i / 255)`); both engines decode through this table.
pub fn srgb8_table() -> &'static [f32; 256] {
    static TABLE: std::sync::OnceLock<[f32; 256]> = std::sync::OnceLock::new();
    TABLE.get_or_init(|| core::array::from_fn(|i| fsh_core::srgb_decode(i as f32 / 255.0)))
}

/// Texel storage of one mip level, row-major, row 0 at v = 1 (the top of the image).
#[derive(Clone, Debug, PartialEq)]
pub enum Texels {
    /// Four bytes per texel (sRGB encoded when the image's colour space is sRGB).
    Rgba8(Vec<u8>),
    /// Four floats per texel.
    RgbaF32(Vec<f32>),
}

/// One mip level.
#[derive(Clone, Debug, PartialEq)]
pub struct TextureLevel {
    /// Width in texels.
    pub width: u32,
    /// Height in texels.
    pub height: u32,
    /// Texels.
    pub texels: Texels,
}

/// A decoded image with its mip pyramid (level 0 first).
#[derive(Clone, Debug, PartialEq)]
pub struct TextureImage {
    /// How texel values are interpreted.
    pub colour_space: ColourSpace,
    /// Mip levels, level 0 first; one level when mipmaps were not wanted.
    pub levels: Vec<TextureLevel>,
}

/// Pixels for every texture a snapshot names, in `RenderSnapshot::textures` order; `None` is a missing image.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct TextureSet {
    /// Images by snapshot texture index.
    pub images: Vec<Option<Arc<TextureImage>>>,
}

impl TextureSet {
    /// Image at a snapshot texture index.
    pub fn get(&self, texture: u32) -> Option<&TextureImage> {
        self.images.get(texture as usize).and_then(|i| i.as_deref())
    }
}

/// Texture lookups at a shading point; returns linear ACEScg (colour spaces) or raw values (data), RGBA.
pub trait TextureSampler {
    /// Filtered value of `texture` at `uv` for a footprint `footprint` uv units wide; `fallback` when it has no pixels.
    fn sample(&self, texture: u32, uv: Vec2, footprint: f32, wrap: Wrap, filter: Filter, fallback: [f32; 4]) -> [f32; 4];
}

/// A sampler without pixels: every lookup gives the fallback.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct NoTextures;

impl TextureSampler for NoTextures {
    fn sample(&self, _texture: u32, _uv: Vec2, _footprint: f32, _wrap: Wrap, _filter: Filter, fallback: [f32; 4]) -> [f32; 4] {
        fallback
    }
}
