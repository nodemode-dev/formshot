use std::collections::{BTreeMap, HashMap};
use std::sync::Arc;

use fsh_scene::fsh_materials::{srgb8_table, ColourSpace, Texels, TextureImage, TextureLevel, TextureSet};
use fsh_scene::{RenderSnapshot, RenderTexture};
use serde_json::{json, Value};

pub const EMBED_SCHEME: &str = "fshot:";
const PACK_MAGIC: u32 = 0x5854_5346;
const PACK_VERSION: u32 = 1;
const STORAGE_RGBA8: u32 = 0;
const STORAGE_F32: u32 = 1;
const MAX_SIDE: u32 = 16384;

#[derive(Clone, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct Ident {
    pub path: String,
    pub colour_space: ColourSpace,
    pub mipmaps: bool,
}

impl Ident {
    pub fn of(t: &RenderTexture) -> Self {
        Self { path: t.path.clone(), colour_space: t.colour_space, mipmaps: t.mipmaps }
    }

    pub fn new(path: &str, colour_space: &str, mipmaps: bool) -> Result<Self, String> {
        let cs = ColourSpace::parse(colour_space).ok_or_else(|| format!("{colour_space:?} is not a colour space"))?;
        Ok(Self { path: path.to_string(), colour_space: cs, mipmaps })
    }
}

enum Entry {
    Ready { image: Arc<TextureImage>, generation: u64 },
    Failed(String),
}

/// Decoded images of the window session by (path, colour space, mipmaps), shared by `Arc` with the renderer.
#[derive(Default)]
pub struct TextureStore {
    entries: HashMap<Ident, Entry>,
    generation: u64,
}

/// What a scene hands the viewport: the set in snapshot order and a tag that changes whenever any image does.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct SceneTextures {
    pub set: TextureSet,
    pub tag: Vec<(Ident, u64)>,
}

impl TextureStore {
    pub fn put(&mut self, id: Ident, image: TextureImage) {
        self.generation += 1;
        self.entries.insert(id, Entry::Ready { image: Arc::new(image), generation: self.generation });
    }

    pub fn fail(&mut self, id: Ident, reason: String) {
        self.entries.insert(id, Entry::Failed(reason));
    }

    pub fn settled(&self, id: &Ident) -> bool {
        self.entries.contains_key(id)
    }

    /// Releases every image the snapshot no longer names.
    pub fn retain_for(&mut self, snap: &RenderSnapshot) -> usize {
        let before = self.entries.len();
        let wanted: Vec<Ident> = snap.textures.iter().map(Ident::of).collect();
        self.entries.retain(|id, _| wanted.contains(id));
        before - self.entries.len()
    }

    pub fn scene_textures(&self, snap: &RenderSnapshot) -> SceneTextures {
        let mut out = SceneTextures::default();
        for t in &snap.textures {
            let id = Ident::of(t);
            match self.entries.get(&id) {
                Some(Entry::Ready { image, generation }) => {
                    out.set.images.push(Some(image.clone()));
                    out.tag.push((id, *generation));
                }
                _ => {
                    out.set.images.push(None);
                    out.tag.push((id, 0));
                }
            }
        }
        out
    }

    pub fn bytes(&self) -> usize {
        self.entries
            .values()
            .map(|e| match e {
                Entry::Ready { image, .. } => image.levels.iter().map(|l| texel_bytes(&l.texels)).sum(),
                Entry::Failed(_) => 0,
            })
            .sum()
    }

    /// The snapshot's textures with their state: ready, failed (with the reason), or pending.
    pub fn listing(&self, snap: &RenderSnapshot, embedded: &BTreeMap<String, Vec<u8>>) -> Value {
        let list: Vec<Value> = snap
            .textures
            .iter()
            .enumerate()
            .map(|(i, t)| {
                let id = Ident::of(t);
                let (state, reason, size) = match self.entries.get(&id) {
                    Some(Entry::Ready { image, .. }) => ("ready", Value::Null, image.levels.first().map_or(json!(null), |l| json!([l.width, l.height]))),
                    Some(Entry::Failed(r)) => ("failed", json!(r), Value::Null),
                    None => ("pending", Value::Null, Value::Null),
                };
                let member = t.path.strip_prefix(EMBED_SCHEME);
                json!({
                    "index": i,
                    "key": t.key.raw(),
                    "path": t.path,
                    "colour_space": t.colour_space,
                    "mipmaps": t.mipmaps,
                    "embedded": member.is_some(),
                    "held": member.is_some_and(|m| embedded.contains_key(m)),
                    "state": state,
                    "reason": reason,
                    "size": size,
                })
            })
            .collect();
        json!({"textures": list, "bytes": self.bytes()})
    }
}

fn texel_bytes(t: &Texels) -> usize {
    match t {
        Texels::Rgba8(v) => v.len(),
        Texels::RgbaF32(v) => v.len() * 4,
    }
}

fn extension(path: &str) -> String {
    let name = path.rsplit(['/', '\\']).next().unwrap_or(path);
    name.rsplit_once('.').map(|(_, e)| e.to_ascii_lowercase()).unwrap_or_default()
}

fn rgba8_from(width: u32, height: u32, channels: u8, data: &[u8]) -> Vec<u8> {
    let n = (width * height) as usize;
    let mut out = Vec::with_capacity(n * 4);
    for p in data.chunks_exact(channels as usize).take(n) {
        match channels {
            1 => out.extend_from_slice(&[p[0], p[0], p[0], 255]),
            2 => out.extend_from_slice(&[p[0], p[0], p[0], p[1]]),
            3 => out.extend_from_slice(&[p[0], p[1], p[2], 255]),
            _ => out.extend_from_slice(&p[..4]),
        }
    }
    out
}

fn rgbaf32_from(width: u32, height: u32, channels: u8, data: &[f32], alpha: f32) -> Vec<f32> {
    let n = (width * height) as usize;
    let mut out = Vec::with_capacity(n * 4);
    for p in data.chunks_exact(channels as usize).take(n) {
        match channels {
            1 => out.extend_from_slice(&[p[0], p[0], p[0], alpha]),
            2 => out.extend_from_slice(&[p[0], p[0], p[0], p[1]]),
            3 => out.extend_from_slice(&[p[0], p[1], p[2], alpha]),
            _ => out.extend_from_slice(&p[..4]),
        }
    }
    out
}

fn level0(bytes: &[u8], path: &str, cs: ColourSpace) -> Result<TextureLevel, String> {
    let fail = |e: fsh_io::IoError| e.to_string();
    let ext = extension(path);
    if bytes.starts_with(&[0x89, b'P', b'N', b'G']) {
        let p = fsh_io::read_png(bytes).map_err(fail)?;
        let texels = match &p.samples {
            fsh_io::Samples::U8(v) => Texels::Rgba8(rgba8_from(p.width, p.height, p.channels, v)),
            fsh_io::Samples::U16(v) => {
                let lin: Vec<f32> = v
                    .iter()
                    .enumerate()
                    .map(|(i, &s)| {
                        let x = s as f32 / 65535.0;
                        let is_alpha = matches!((p.channels, i % p.channels as usize), (2, 1) | (4, 3));
                        if cs == ColourSpace::Srgb && !is_alpha {
                            fsh_core::srgb_decode(x)
                        } else {
                            x
                        }
                    })
                    .collect();
                Texels::RgbaF32(rgbaf32_from(p.width, p.height, p.channels, &lin, 1.0))
            }
        };
        return Ok(TextureLevel { width: p.width, height: p.height, texels });
    }
    if bytes.starts_with(b"#?") {
        let p = fsh_io::read_hdr(bytes).map_err(fail)?;
        return Ok(TextureLevel { width: p.width, height: p.height, texels: Texels::RgbaF32(rgbaf32_from(p.width, p.height, p.channels, &p.data, 1.0)) });
    }
    if bytes.starts_with(&[0xFF, 0xD8, 0xFF]) || ext == "jpg" || ext == "jpeg" {
        return Err("JPEG pictures are not decoded by this engine build yet".into());
    }
    if bytes.starts_with(&[0x76, 0x2F, 0x31, 0x01]) || ext == "exr" {
        return Err("OpenEXR pictures are not decoded by this engine build yet".into());
    }
    Err("the file is not a PNG, JPEG, Radiance HDR or OpenEXR picture".into())
}

fn decoded(texels: &Texels, i: usize, srgb: bool) -> [f32; 4] {
    match texels {
        Texels::Rgba8(v) => {
            let t = srgb8_table();
            let q = &v[i * 4..i * 4 + 4];
            let c = |b: u8| if srgb { t[b as usize] } else { b as f32 / 255.0 };
            [c(q[0]), c(q[1]), c(q[2]), q[3] as f32 / 255.0]
        }
        Texels::RgbaF32(v) => [v[i * 4], v[i * 4 + 1], v[i * 4 + 2], v[i * 4 + 3]],
    }
}

fn encode8(v: f32, srgb: bool) -> u8 {
    let e = if srgb { fsh_core::srgb_encode(v) } else { v };
    (e.clamp(0.0, 1.0) * 255.0).round() as u8
}

fn next_level(l: &TextureLevel, srgb: bool) -> TextureLevel {
    let (w, h) = ((l.width / 2).max(1), (l.height / 2).max(1));
    let at = |x: u32, y: u32| (y.min(l.height - 1) * l.width + x.min(l.width - 1)) as usize;
    let mean = |x: u32, y: u32| {
        let mut s = [0.0f32; 4];
        for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
            let v = decoded(&l.texels, at(2 * x + dx, 2 * y + dy), srgb);
            for c in 0..4 {
                s[c] += v[c];
            }
        }
        s.map(|c| c * 0.25)
    };
    let texels = match &l.texels {
        Texels::Rgba8(_) => {
            let mut out = Vec::with_capacity((w * h * 4) as usize);
            for y in 0..h {
                for x in 0..w {
                    let m = mean(x, y);
                    out.extend_from_slice(&[encode8(m[0], srgb), encode8(m[1], srgb), encode8(m[2], srgb), encode8(m[3], false)]);
                }
            }
            Texels::Rgba8(out)
        }
        Texels::RgbaF32(_) => {
            let mut out = Vec::with_capacity((w * h * 4) as usize);
            for y in 0..h {
                for x in 0..w {
                    out.extend_from_slice(&mean(x, y));
                }
            }
            Texels::RgbaF32(out)
        }
    };
    TextureLevel { width: w, height: h, texels }
}

fn build_levels(first: TextureLevel, cs: ColourSpace, mipmaps: bool) -> Vec<TextureLevel> {
    let srgb = cs == ColourSpace::Srgb;
    let mut levels = vec![first];
    if !mipmaps {
        return levels;
    }
    while let Some(last) = levels.last().filter(|l| l.width > 1 || l.height > 1) {
        let next = next_level(last, srgb);
        levels.push(next);
    }
    levels
}

/// Decodes an image file into the renderer's texture form (level 0 and, when wanted, the mip pyramid). The one place
/// the window decodes pictures.
pub fn decode(bytes: &[u8], path: &str, cs: ColourSpace, mipmaps: bool) -> Result<TextureImage, String> {
    let first = level0(bytes, path, cs)?;
    if first.width == 0 || first.height == 0 || first.width > MAX_SIDE || first.height > MAX_SIDE {
        return Err(format!("the picture is {} x {} pixels; textures may be 1 to {MAX_SIDE} pixels a side", first.width, first.height));
    }
    Ok(TextureImage { colour_space: cs, levels: build_levels(first, cs, mipmaps) })
}

/// Flat little-endian form of a decoded image, for handing it from a decoding worker to the window session.
pub fn pack(image: &TextureImage) -> Vec<u8> {
    let storage = match image.levels.first().map(|l| &l.texels) {
        Some(Texels::RgbaF32(_)) => STORAGE_F32,
        _ => STORAGE_RGBA8,
    };
    let body: usize = image.levels.iter().map(|l| texel_bytes(&l.texels)).sum();
    let mut out = Vec::with_capacity(20 + image.levels.len() * 8 + body);
    for w in [PACK_MAGIC, PACK_VERSION, image.colour_space.code(), storage, image.levels.len() as u32] {
        out.extend_from_slice(&w.to_le_bytes());
    }
    for l in &image.levels {
        out.extend_from_slice(&l.width.to_le_bytes());
        out.extend_from_slice(&l.height.to_le_bytes());
    }
    for l in &image.levels {
        match &l.texels {
            Texels::Rgba8(v) => out.extend_from_slice(v),
            Texels::RgbaF32(v) => v.iter().for_each(|f| out.extend_from_slice(&f.to_le_bytes())),
        }
    }
    out
}

fn word(b: &[u8], i: usize) -> Option<u32> {
    b.get(i * 4..i * 4 + 4).map(|s| u32::from_le_bytes([s[0], s[1], s[2], s[3]]))
}

/// Reads the form `pack` writes; checks every size against the bytes.
pub fn unpack(b: &[u8], cs: ColourSpace) -> Result<TextureImage, String> {
    let bad = || "the decoded texture is damaged".to_string();
    if word(b, 0) != Some(PACK_MAGIC) || word(b, 1) != Some(PACK_VERSION) {
        return Err(bad());
    }
    if word(b, 2) != Some(cs.code()) {
        return Err("the decoded texture has another colour space".into());
    }
    let storage = word(b, 3).ok_or_else(bad)?;
    let count = word(b, 4).ok_or_else(bad)? as usize;
    if count == 0 || count > 32 || storage > STORAGE_F32 {
        return Err(bad());
    }
    let mut at = 20 + count * 8;
    let mut levels = Vec::with_capacity(count);
    for i in 0..count {
        let (w, h) = (word(b, 5 + i * 2).ok_or_else(bad)?, word(b, 6 + i * 2).ok_or_else(bad)?);
        if w == 0 || h == 0 || w > MAX_SIDE || h > MAX_SIDE {
            return Err(bad());
        }
        let n = (w * h * 4) as usize;
        let texels = if storage == STORAGE_RGBA8 {
            let s = b.get(at..at + n).ok_or_else(bad)?;
            at += n;
            Texels::Rgba8(s.to_vec())
        } else {
            let s = b.get(at..at + n * 4).ok_or_else(bad)?;
            at += n * 4;
            Texels::RgbaF32(s.as_chunks::<4>().0.iter().map(|c| f32::from_le_bytes(*c)).collect())
        };
        levels.push(TextureLevel { width: w, height: h, texels });
    }
    if at != b.len() {
        return Err(bad());
    }
    Ok(TextureImage { colour_space: cs, levels })
}
