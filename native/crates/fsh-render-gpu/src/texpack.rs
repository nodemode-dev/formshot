use fsh_materials::{srgb8_table, Texels, TextureImage, TextureLevel, TextureSet};

use crate::layout::NONE;

/// Floats of the directory header: image count, LUT offset, two zero words.
pub const TEXTURE_HEADER: usize = 4;
/// Floats per image record: levels, colour space, storage, first level record offset.
pub const TEXTURE_RECORD: usize = 4;
/// Floats per level record: width, height, texel offset high 16 bits, low 16 bits.
pub const LEVEL_RECORD: usize = 4;
/// Floats of the sRGB decode table.
pub const SRGB_LUT: usize = 256;
/// `storage` word: four 8-bit channels in two floats per texel (`r + 256 g`, `b + 256 a`).
pub const STORAGE_RGBA8: u32 = 0;
/// `storage` word: four floats per texel.
pub const STORAGE_RGBAF32: u32 = 1;
/// `storage` word: three 8-bit channels in one float per texel (`r + 256 g + 65536 b`, exact below 2^24) and alpha 1,
/// for 8-bit images whose every alpha byte is 255 (half the memory of `STORAGE_RGBA8`).
pub const STORAGE_RGB8: u32 = 2;

fn storage(levels: &[TextureLevel]) -> u32 {
    let opaque = |l: &TextureLevel| matches!(&l.texels, Texels::Rgba8(v) if v.as_chunks::<4>().0.iter().all(|t| t[3] == 255));
    match levels.first().map(|l| &l.texels) {
        Some(Texels::RgbaF32(_)) => STORAGE_RGBAF32,
        _ if levels.iter().all(opaque) => STORAGE_RGB8,
        _ => STORAGE_RGBA8,
    }
}

fn floats_per_texel(storage: u32) -> usize {
    match storage {
        STORAGE_RGB8 => 1,
        STORAGE_RGBA8 => 2,
        _ => 4,
    }
}

fn level_ok(w: u32, h: u32, texels: &Texels) -> bool {
    let n = w as usize * h as usize * 4;
    w > 0
        && h > 0
        && match texels {
            Texels::Rgba8(v) => v.len() == n,
            Texels::RgbaF32(v) => v.len() == n,
        }
}

/// The levels the CPU sampler uses: the leading run of well-formed levels with the storage of level 0.
fn usable(img: &TextureImage) -> &[TextureLevel] {
    let Some(first) = img.levels.first() else { return &[] };
    let rgba8 = matches!(first.texels, Texels::Rgba8(_));
    let n = img.levels.iter().take_while(|l| level_ok(l.width, l.height, &l.texels) && matches!(l.texels, Texels::Rgba8(_)) == rgba8).count();
    &img.levels[..n]
}

/// Floats the texture block of `set` takes in `tables` (0 when there is nothing to pack).
pub fn block_len(set: Option<&TextureSet>) -> usize {
    let Some(set) = set.filter(|s| !s.images.is_empty()) else { return 0 };
    let mut n = TEXTURE_HEADER + TEXTURE_RECORD * set.images.len() + SRGB_LUT;
    for levels in set.images.iter().flatten().map(|i| usable(i)) {
        n += LEVEL_RECORD * levels.len();
        let per = floats_per_texel(storage(levels));
        for l in levels {
            n += per * l.width as usize * l.height as usize;
        }
    }
    n
}

/// Appends the texture block of `set` to `tables` and returns the float offset of its directory (`NONE` when there is
/// nothing to pack). Every offset inside the block is relative to the directory, so the words stay exact floats
/// however far into `tables` the block starts. An image that is missing or whose level 0 is malformed gets zero levels
/// and samples its fallback; levels after a malformed one are left out, as the CPU sampler ignores them.
pub fn append(set: Option<&TextureSet>, tables: &mut Vec<f32>) -> u32 {
    let Some(set) = set.filter(|s| !s.images.is_empty()) else { return NONE };
    let dir = tables.len();
    tables.reserve(block_len(Some(set)));
    let count = set.images.len();
    let images: Vec<Option<(&TextureImage, &[TextureLevel], u32)>> = set
        .images
        .iter()
        .map(|i| i.as_deref().map(|i| (i, usable(i))).filter(|(_, l)| !l.is_empty()).map(|(i, l)| (i, l, storage(l))))
        .collect();
    let level_records: usize = images.iter().flatten().map(|(_, l, _)| l.len()).sum();
    let lut = TEXTURE_HEADER + TEXTURE_RECORD * count + LEVEL_RECORD * level_records;
    tables.extend_from_slice(&[count as f32, lut as f32, 0.0, 0.0]);
    let mut level_at = TEXTURE_HEADER + TEXTURE_RECORD * count;
    for img in &images {
        match img {
            Some((i, levels, storage)) => {
                tables.extend_from_slice(&[levels.len() as f32, i.colour_space.code() as f32, *storage as f32, level_at as f32]);
                level_at += LEVEL_RECORD * levels.len();
            }
            None => tables.extend_from_slice(&[0.0; TEXTURE_RECORD]),
        }
    }
    let mut texel_at = lut + SRGB_LUT;
    for (_, levels, storage) in images.iter().flatten() {
        for l in levels.iter() {
            let at = texel_at as u64;
            tables.extend_from_slice(&[l.width as f32, l.height as f32, (at >> 16) as f32, (at & 0xffff) as f32]);
            texel_at += floats_per_texel(*storage) * l.width as usize * l.height as usize;
        }
    }
    tables.extend_from_slice(srgb8_table());
    for (_, levels, storage) in images.iter().flatten() {
        for l in levels.iter() {
            match &l.texels {
                Texels::Rgba8(v) if *storage == STORAGE_RGB8 => {
                    tables.extend(v.as_chunks::<4>().0.iter().map(|t| t[0] as f32 + 256.0 * t[1] as f32 + 65536.0 * t[2] as f32));
                }
                Texels::Rgba8(v) => {
                    for t in v.as_chunks::<4>().0 {
                        tables.push(t[0] as f32 + 256.0 * t[1] as f32);
                        tables.push(t[2] as f32 + 256.0 * t[3] as f32);
                    }
                }
                Texels::RgbaF32(v) => tables.extend_from_slice(v),
            }
        }
    }
    dir as u32
}
