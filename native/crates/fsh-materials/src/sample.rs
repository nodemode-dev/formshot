use crate::program::{Filter, Wrap};
use crate::texture::{srgb8_table, ColourSpace, Texels, TextureImage, TextureLevel, TextureSampler, TextureSet};
use fsh_core::{srgb_decode, srgb_encode, Vec2};

type V4 = [f32; 4];

fn decode8(c: u8, srgb: bool, alpha: bool) -> f32 {
    if srgb && !alpha {
        srgb8_table()[c as usize]
    } else {
        c as f32 / 255.0
    }
}

fn encode8(v: f32, srgb: bool, alpha: bool) -> u8 {
    let v = if v.is_finite() { v.clamp(0.0, 1.0) } else { 0.0 };
    let e = if srgb && !alpha { srgb_encode(v) } else { v };
    (e * 255.0).round().clamp(0.0, 255.0) as u8
}

/// Folds a texel coordinate into `0..n` by the wrap mode (repeat: euclidean modulo; clamp: to the edge; mirror:
/// period `2n`, reflected).
pub fn wrap_index(i: i64, n: usize, wrap: Wrap) -> usize {
    let n = n.max(1) as i64;
    let r = match wrap {
        Wrap::Repeat => i.rem_euclid(n),
        Wrap::Clamp => i.clamp(0, n - 1),
        Wrap::Mirror => {
            let m = i.rem_euclid(2 * n);
            if m >= n {
                2 * n - 1 - m
            } else {
                m
            }
        }
    };
    r as usize
}

impl TextureLevel {
    /// True when the texel storage matches the size.
    pub fn is_valid(&self) -> bool {
        let n = self.width as usize * self.height as usize * 4;
        n > 0
            && match &self.texels {
                Texels::Rgba8(v) => v.len() == n,
                Texels::RgbaF32(v) => v.len() == n,
            }
    }

    /// Linear RGBA of texel (x, y) (row 0 at the top); 8-bit sRGB rgb decoded by `srgb8_table` when `srgb`.
    pub fn texel(&self, x: usize, y: usize, srgb: bool) -> V4 {
        let i = (y * self.width as usize + x) * 4;
        match &self.texels {
            Texels::Rgba8(v) => match v.get(i..i + 4) {
                Some(p) => [decode8(p[0], srgb, false), decode8(p[1], srgb, false), decode8(p[2], srgb, false), decode8(p[3], srgb, true)],
                None => [0.0; 4],
            },
            Texels::RgbaF32(v) => match v.get(i..i + 4) {
                Some(p) => [p[0], p[1], p[2], p[3]],
                None => [0.0; 4],
            },
        }
    }

    /// The next mip level: `max(1, w/2) x max(1, h/2)` texels, each the mean of the 2x2 block at (2x, 2y) in linear
    /// values (indices clamped to this level), re-encoded to this level's storage: sRGB rgb as
    /// `round(srgb_encode(mean) * 255)`, other 8-bit channels as `(a + b + c + d + 2) / 4` in integers (the
    /// mean rounded half up, exactly), floats as the plain mean.
    pub fn half(&self, srgb: bool) -> TextureLevel {
        let (w, h) = (self.width as usize, self.height as usize);
        let (nw, nh) = ((w / 2).max(1), (h / 2).max(1));
        if !self.is_valid() {
            let texels = match &self.texels {
                Texels::Rgba8(_) => Texels::Rgba8(vec![0; nw * nh * 4]),
                Texels::RgbaF32(_) => Texels::RgbaF32(vec![0.0; nw * nh * 4]),
            };
            return TextureLevel { width: nw as u32, height: nh as u32, texels };
        }
        let blocks = (0..nh).flat_map(|y| {
            let (y0, y1) = ((2 * y).min(h - 1), (2 * y + 1).min(h - 1));
            (0..nw).map(move |x| {
                let (x0, x1) = ((2 * x).min(w - 1), (2 * x + 1).min(w - 1));
                [(y0 * w + x0) * 4, (y0 * w + x1) * 4, (y1 * w + x0) * 4, (y1 * w + x1) * 4]
            })
        });
        let texels = match &self.texels {
            Texels::Rgba8(v) => {
                let t = srgb8_table();
                let mut out = Vec::with_capacity(nw * nh * 4);
                for [a, b, c, d] in blocks {
                    for k in 0..4 {
                        let q = [v[a + k], v[b + k], v[c + k], v[d + k]];
                        out.push(if srgb && k < 3 {
                            encode8((t[q[0] as usize] + t[q[1] as usize] + t[q[2] as usize] + t[q[3] as usize]) * 0.25, true, false)
                        } else {
                            ((q.iter().map(|&x| x as u32).sum::<u32>() + 2) / 4) as u8
                        });
                    }
                }
                Texels::Rgba8(out)
            }
            Texels::RgbaF32(v) => {
                let mut out = Vec::with_capacity(nw * nh * 4);
                for [a, b, c, d] in blocks {
                    for k in 0..4 {
                        out.push((v[a + k] + v[b + k] + v[c + k] + v[d + k]) * 0.25);
                    }
                }
                Texels::RgbaF32(out)
            }
        };
        TextureLevel { width: nw as u32, height: nh as u32, texels }
    }

    /// Bilinear lookup at `uv` (v up): `x = u w - 0.5`, `y = (1 - v) h - 0.5`, the four texels wrapped, decoded,
    /// then weighted.
    pub fn bilinear(&self, uv: Vec2, wrap: Wrap, srgb: bool) -> V4 {
        let (w, h) = (self.width as usize, self.height as usize);
        let x = uv.x * w as f32 - 0.5;
        let y = (1.0 - uv.y) * h as f32 - 0.5;
        let (fx0, fy0) = (x.floor(), y.floor());
        let (fx, fy) = (x - fx0, y - fy0);
        let (ix, iy) = (fx0 as i64, fy0 as i64);
        let (x0, x1) = (wrap_index(ix, w, wrap), wrap_index(ix.saturating_add(1), w, wrap));
        let (y0, y1) = (wrap_index(iy, h, wrap), wrap_index(iy.saturating_add(1), h, wrap));
        let (a, b, c, d) = (self.texel(x0, y0, srgb), self.texel(x1, y0, srgb), self.texel(x0, y1, srgb), self.texel(x1, y1, srgb));
        [0, 1, 2, 3].map(|k| (a[k] * (1.0 - fx) + b[k] * fx) * (1.0 - fy) + (c[k] * (1.0 - fx) + d[k] * fx) * fy)
    }

    /// Nearest texel at `uv`: `floor(u w)`, `floor((1 - v) h)`, wrapped.
    pub fn nearest(&self, uv: Vec2, wrap: Wrap, srgb: bool) -> V4 {
        let (w, h) = (self.width as usize, self.height as usize);
        let x = wrap_index((uv.x * w as f32).floor() as i64, w, wrap);
        let y = wrap_index(((1.0 - uv.y) * h as f32).floor() as i64, h, wrap);
        self.texel(x, y, srgb)
    }
}

impl TextureImage {
    /// An image from 8-bit RGBA texels (sRGB encoded when `colour_space` is sRGB), with its mip pyramid when
    /// `mipmaps`; `None` when the texel count does not match the size.
    pub fn from_rgba8(width: u32, height: u32, texels: Vec<u8>, colour_space: ColourSpace, mipmaps: bool) -> Option<TextureImage> {
        Self::from_level(TextureLevel { width, height, texels: Texels::Rgba8(texels) }, colour_space, mipmaps)
    }

    /// An image from linear float RGBA texels; values that are not finite (NaN or infinite, as EXR and HDR files may
    /// hold) become 0 so filtering never spreads them.
    pub fn from_rgba_f32(width: u32, height: u32, mut texels: Vec<f32>, colour_space: ColourSpace, mipmaps: bool) -> Option<TextureImage> {
        for v in texels.iter_mut().filter(|v| !v.is_finite()) {
            *v = 0.0;
        }
        Self::from_level(TextureLevel { width, height, texels: Texels::RgbaF32(texels) }, colour_space, mipmaps)
    }

    /// An image from 16-bit RGBA samples, stored as linear floats: rgb `srgb_decode(i / 65535)` when the colour
    /// space is sRGB, otherwise `i / 65535`; alpha `i / 65535`.
    pub fn from_rgba16(width: u32, height: u32, samples: &[u16], colour_space: ColourSpace, mipmaps: bool) -> Option<TextureImage> {
        let srgb = colour_space == ColourSpace::Srgb;
        let texels = samples
            .iter()
            .enumerate()
            .map(|(i, &s)| {
                let v = s as f32 / 65535.0;
                if srgb && i % 4 != 3 {
                    srgb_decode(v)
                } else {
                    v
                }
            })
            .collect();
        Self::from_rgba_f32(width, height, texels, colour_space, mipmaps)
    }

    /// An image from its level 0, with the pyramid built when `mipmaps`.
    pub fn from_level(level0: TextureLevel, colour_space: ColourSpace, mipmaps: bool) -> Option<TextureImage> {
        if !level0.is_valid() {
            return None;
        }
        let mut img = TextureImage { colour_space, levels: vec![level0] };
        if mipmaps {
            img.build_mips();
        }
        Some(img)
    }

    /// Replaces levels 1.. with the pyramid built from level 0 down to 1 x 1.
    pub fn build_mips(&mut self) {
        self.levels.truncate(1);
        let srgb = self.stores_srgb();
        while let Some(last) = self.levels.last() {
            if (last.width <= 1 && last.height <= 1) || !last.is_valid() {
                break;
            }
            let next = last.half(srgb);
            self.levels.push(next);
        }
    }

    /// True when 8-bit texels hold sRGB-encoded rgb (decoded through `srgb8_table`).
    pub fn stores_srgb(&self) -> bool {
        self.colour_space == ColourSpace::Srgb
    }

    /// Filtered value at `uv` for a footprint `footprint` uv units wide, converted to shading space; `None` when the
    /// image has no usable level or `uv` is not finite.
    pub fn sample(&self, uv: Vec2, footprint: f32, wrap: Wrap, filter: Filter) -> Option<V4> {
        if !uv.x.is_finite() || !uv.y.is_finite() {
            return None;
        }
        let base = self.levels.first().filter(|l| l.is_valid())?;
        let srgb = self.stores_srgb();
        let v = match filter {
            Filter::Nearest => base.nearest(uv, wrap, srgb),
            Filter::Bilinear => base.bilinear(uv, wrap, srgb),
            Filter::Trilinear => {
                let usable = self.levels.iter().take_while(|l| l.is_valid()).count();
                let fp = if footprint.is_finite() { footprint.max(0.0) } else { 0.0 };
                let size = (fp * base.width as f32).max(fp * base.height as f32).max(1.0e-8);
                let lod = size.log2().clamp(0.0, (usable - 1) as f32);
                let l0 = lod.floor();
                let t = lod - l0;
                let i0 = l0 as usize;
                let a = self.levels[i0].bilinear(uv, wrap, srgb);
                if t > 0.0 && i0 + 1 < usable {
                    let b = self.levels[i0 + 1].bilinear(uv, wrap, srgb);
                    [0, 1, 2, 3].map(|k| a[k] + (b[k] - a[k]) * t)
                } else {
                    a
                }
            }
        };
        Some(self.colour_space.to_shading(v))
    }
}

impl TextureSampler for TextureSet {
    fn sample(&self, texture: u32, uv: Vec2, footprint: f32, wrap: Wrap, filter: Filter, fallback: [f32; 4]) -> [f32; 4] {
        self.get(texture).and_then(|img| img.sample(uv, footprint, wrap, filter)).unwrap_or(fallback)
    }
}
