//! Thumbnails of finished output files, for the render window's list of a folder.

use fsh_io::{decode_image, ImagePixels};

/// A decoded picture: RGBA, display-referred 0..1, straight alpha.
struct Rgba {
    width: u32,
    height: u32,
    px: Vec<[f32; 4]>,
}

fn srgb(v: f32) -> f32 {
    let v = if v.is_finite() { v.clamp(0.0, 1.0) } else { 0.0 };
    if v <= 0.003_130_8 {
        12.92 * v
    } else {
        1.055 * v.powf(1.0 / 2.4) - 0.055
    }
}

fn from_linear(width: u32, height: u32, v: &[f32]) -> Rgba {
    let px = v
        .as_chunks::<4>()
        .0
        .iter()
        .map(|p| {
            let a = if p[3].is_finite() { p[3].clamp(0.0, 1.0) } else { 1.0 };
            let k = if a > 1.0e-4 && a < 1.0 { 1.0 / a } else { 1.0 };
            [srgb(p[0] * k), srgb(p[1] * k), srgb(p[2] * k), a]
        })
        .collect();
    Rgba { width, height, px }
}

fn be16(b: &[u8], at: usize) -> Option<u16> {
    Some(u16::from_be_bytes([*b.get(at)?, *b.get(at + 1)?]))
}

fn be32(b: &[u8], at: usize) -> Option<u32> {
    Some(u32::from_be_bytes([*b.get(at)?, *b.get(at + 1)?, *b.get(at + 2)?, *b.get(at + 3)?]))
}

fn packbits(src: &[u8], want: usize) -> Option<Vec<u8>> {
    let mut out = Vec::with_capacity(want);
    let mut i = 0;
    while i < src.len() && out.len() < want {
        let n = src[i] as i8;
        i += 1;
        if n >= 0 {
            let k = n as usize + 1;
            out.extend_from_slice(src.get(i..i + k)?);
            i += k;
        } else if n != -128 {
            let b = *src.get(i)?;
            i += 1;
            out.extend(std::iter::repeat_n(b, (1 - n as isize) as usize));
        }
    }
    (out.len() >= want).then(|| {
        out.truncate(want);
        out
    })
}

/// The composite of a PSD (RGB, 8 or 16 bits, raw or PackBits), which FormShot writes as the beauty.
fn psd(b: &[u8]) -> Result<Rgba, String> {
    let bad = || "not a PSD file FormShot can read (RGB, 8 or 16 bits, raw or PackBits composite)".to_string();
    if b.get(0..4) != Some(b"8BPS") || be16(b, 4) != Some(1) {
        return Err(bad());
    }
    let channels = be16(b, 12).ok_or_else(bad)? as usize;
    let height = be32(b, 14).ok_or_else(bad)?;
    let width = be32(b, 18).ok_or_else(bad)?;
    let depth = be16(b, 22).ok_or_else(bad)?;
    if be16(b, 24) != Some(3) || !(depth == 8 || depth == 16) || channels < 3 || width == 0 || height == 0 {
        return Err(bad());
    }
    let mut at = 26usize;
    for _ in 0..3 {
        at = at.checked_add(4 + be32(b, at).ok_or_else(bad)? as usize).ok_or_else(bad)?;
    }
    let compression = be16(b, at).ok_or_else(bad)?;
    at += 2;
    let bpc = depth as usize / 8;
    let row = width as usize * bpc;
    let plane = row * height as usize;
    let used = channels.min(4);
    let planes: Vec<Vec<u8>> = match compression {
        0 => (0..used).map(|c| b.get(at + c * plane..at + (c + 1) * plane).map(<[u8]>::to_vec).ok_or_else(bad)).collect::<Result<_, _>>()?,
        1 => {
            let rows = channels * height as usize;
            let mut src = at + 2 * rows;
            let mut out = Vec::with_capacity(used);
            for c in 0..used {
                let mut p = Vec::with_capacity(plane);
                for y in 0..height as usize {
                    let n = be16(b, at + 2 * (c * height as usize + y)).ok_or_else(bad)? as usize;
                    p.extend(packbits(b.get(src..src + n).ok_or_else(bad)?, row).ok_or_else(bad)?);
                    src += n;
                }
                out.push(p);
            }
            out
        }
        _ => return Err(bad()),
    };
    let n = width as usize * height as usize;
    let get = |p: &[u8], i: usize| if bpc == 1 { p[i] as f32 / 255.0 } else { u16::from_be_bytes([p[2 * i], p[2 * i + 1]]) as f32 / 65535.0 };
    let px = (0..n).map(|i| [get(&planes[0], i), get(&planes[1], i), get(&planes[2], i), if used > 3 { get(&planes[3], i) } else { 1.0 }]).collect();
    Ok(Rgba { width, height, px })
}

fn le16(b: &[u8], at: usize) -> Option<u16> {
    Some(u16::from_le_bytes([*b.get(at)?, *b.get(at + 1)?]))
}

fn le32(b: &[u8], at: usize) -> Option<u32> {
    Some(u32::from_le_bytes([*b.get(at)?, *b.get(at + 1)?, *b.get(at + 2)?, *b.get(at + 3)?]))
}

/// The first page of a little-endian TIFF as FormShot writes it: chunky strips, none or Deflate, predictor 1, 2 or 3,
/// 8 or 16-bit unsigned or 32-bit float samples, 1 to 4 per pixel.
fn tiff(b: &[u8]) -> Result<Rgba, String> {
    let bad = |why: &str| format!("not a TIFF file FormShot can read: {why}");
    if b.get(0..4) != Some(&[0x49, 0x49, 42, 0]) {
        return Err(bad("only little-endian classic TIFF"));
    }
    let ifd = le32(b, 4).ok_or_else(|| bad("header"))? as usize;
    let count = le16(b, ifd).ok_or_else(|| bad("directory"))? as usize;
    let mut tags = std::collections::BTreeMap::new();
    for e in 0..count {
        let at = ifd + 2 + 12 * e;
        let (tag, kind, n) = (le16(b, at).ok_or_else(|| bad("tag"))?, le16(b, at + 2).unwrap_or(0), le32(b, at + 4).unwrap_or(0) as usize);
        let size = match kind {
            3 => 2,
            4 => 4,
            _ => 1,
        };
        let data = if n * size <= 4 { at + 8 } else { le32(b, at + 8).ok_or_else(|| bad("tag"))? as usize };
        let vals: Vec<u32> = (0..n.min(1 << 20))
            .map(|i| match kind {
                3 => le16(b, data + 2 * i).map(u32::from),
                4 => le32(b, data + 4 * i),
                _ => b.get(data + i).map(|v| *v as u32),
            })
            .collect::<Option<_>>()
            .ok_or_else(|| bad("tag values"))?;
        tags.insert(tag, vals);
    }
    let one = |t: u16, d: u32| tags.get(&t).and_then(|v| v.first().copied()).unwrap_or(d);
    let (width, height) = (one(256, 0), one(257, 0));
    let spp = one(277, 1) as usize;
    let bits = one(258, 8);
    let format = one(339, 1);
    let compression = one(259, 1);
    let predictor = one(317, 1);
    if width == 0 || height == 0 || !(1..=4).contains(&spp) || one(284, 1) != 1 {
        return Err(bad("size or layout"));
    }
    if !matches!((bits, format), (8, 1) | (16, 1) | (32, 3)) || !matches!(compression, 1 | 8) {
        return Err(bad("sample type or compression"));
    }
    let bps = bits as usize / 8;
    let row = width as usize * spp * bps;
    let rps = one(278, height).max(1) as usize;
    let offsets = tags.get(&273).ok_or_else(|| bad("strips"))?;
    let counts = tags.get(&279).ok_or_else(|| bad("strips"))?;
    let mut raw = Vec::with_capacity(row * height as usize);
    for (s, (&o, &c)) in offsets.iter().zip(counts).enumerate() {
        let rows = rps.min(height as usize - (s * rps).min(height as usize));
        let src = b.get(o as usize..o as usize + c as usize).ok_or_else(|| bad("strip"))?;
        let mut strip = if compression == 8 { fsh_io::deflate::zlib_decompress(src, rows * row).map_err(|e| e.to_string())? } else { src.to_vec() };
        strip.resize(rows * row, 0);
        for r in strip.chunks_exact_mut(row) {
            match (predictor, bps) {
                (2, 1) => (spp..row).for_each(|i| r[i] = r[i].wrapping_add(r[i - spp])),
                (2, 2) => {
                    for i in spp..row / 2 {
                        let v = u16::from_le_bytes([r[2 * i], r[2 * i + 1]]).wrapping_add(u16::from_le_bytes([r[2 * (i - spp)], r[2 * (i - spp) + 1]]));
                        r[2 * i..2 * i + 2].copy_from_slice(&v.to_le_bytes());
                    }
                }
                (3, _) => {
                    (spp..row).for_each(|i| r[i] = r[i].wrapping_add(r[i - spp]));
                    let tmp = r.to_vec();
                    let wc = row / bps;
                    for k in 0..wc {
                        for byte in 0..bps {
                            r[bps * k + byte] = tmp[(bps - byte - 1) * wc + k];
                        }
                    }
                }
                _ => {}
            }
        }
        raw.extend(strip);
        if raw.len() >= row * height as usize {
            break;
        }
    }
    raw.resize(row * height as usize, 0);
    let n = width as usize * height as usize;
    let sample = |i: usize| -> f32 {
        match bps {
            1 => raw[i] as f32 / 255.0,
            2 => u16::from_le_bytes([raw[2 * i], raw[2 * i + 1]]) as f32 / 65535.0,
            _ => f32::from_le_bytes([raw[4 * i], raw[4 * i + 1], raw[4 * i + 2], raw[4 * i + 3]]),
        }
    };
    let colours = if spp >= 3 { 3 } else { 1 };
    let mut v = Vec::with_capacity(n * 4);
    for p in 0..n {
        let s = |c: usize| sample(p * spp + c.min(spp - 1));
        let (r, g, bl) = if colours == 3 { (s(0), s(1), s(2)) } else { (s(0), s(0), s(0)) };
        let a = if spp == 2 || spp == 4 { s(spp - 1) } else { 1.0 };
        v.extend_from_slice(&[r, g, bl, a]);
    }
    if bps == 4 {
        return Ok(from_linear(width, height, &v));
    }
    Ok(Rgba { width, height, px: v.as_chunks::<4>().0.to_vec() })
}

/// Whether a single-part OpenEXR's channel list holds a bare `A` (fsh-io would otherwise take a pass layer's `.A`).
fn exr_has_alpha(b: &[u8]) -> bool {
    let cstr = |at: usize| b.get(at..).and_then(|s| s.iter().position(|c| *c == 0)).map(|n| (&b[at..at + n], at + n + 1));
    let mut at = 8;
    while let Some((name, next)) = cstr(at) {
        if name.is_empty() {
            return false;
        }
        let Some((kind, next)) = cstr(next) else { return false };
        let Some(size) = b.get(next..next + 4).map(|s| u32::from_le_bytes([s[0], s[1], s[2], s[3]]) as usize) else { return false };
        let value = next + 4;
        if name == b"channels" && kind == b"chlist" {
            let mut c = value;
            while let Some((ch, after)) = cstr(c) {
                if ch.is_empty() || after > value + size {
                    return false;
                }
                if ch == b"A" {
                    return true;
                }
                c = after + 16;
            }
            return false;
        }
        at = value + size;
    }
    false
}

fn decode(name: &str, bytes: &[u8]) -> Result<(Rgba, &'static str), String> {
    if bytes.starts_with(b"8BPS") {
        return Ok((psd(bytes)?, "psd"));
    }
    if bytes.starts_with(&[0x49, 0x49, 42, 0]) || bytes.starts_with(&[0x4d, 0x4d, 0, 42]) {
        return Ok((tiff(bytes)?, "tiff"));
    }
    let d = decode_image(name, bytes).map_err(|e| e.to_string())?;
    let format = match d.format {
        fsh_io::ImageFormat::Png => "png",
        fsh_io::ImageFormat::Jpeg => "jpeg",
        fsh_io::ImageFormat::Hdr => "hdr",
        fsh_io::ImageFormat::Exr => "exr",
    };
    let img = match d.pixels {
        ImagePixels::Rgba8(v) => Rgba { width: d.width, height: d.height, px: v.as_chunks::<4>().0.iter().map(|p| p.map(|c| c as f32 / 255.0)).collect() },
        ImagePixels::Rgba16(v) => Rgba { width: d.width, height: d.height, px: v.as_chunks::<4>().0.iter().map(|p| p.map(|c| c as f32 / 65535.0)).collect() },
        ImagePixels::RgbaF32(mut v) => {
            if matches!(d.format, fsh_io::ImageFormat::Exr) && !exr_has_alpha(bytes) {
                v.as_chunks_mut::<4>().0.iter_mut().for_each(|p| p[3] = 1.0);
            }
            from_linear(d.width, d.height, &v)
        }
    };
    Ok((img, format))
}

/// Box-filtered copy whose longer side is at most `size`.
fn shrink(img: &Rgba, size: u32) -> (u32, u32, Vec<u8>) {
    let long = img.width.max(img.height);
    let (w, h) = if long <= size {
        (img.width, img.height)
    } else {
        (((img.width as u64 * size as u64) / long as u64).max(1) as u32, ((img.height as u64 * size as u64) / long as u64).max(1) as u32)
    };
    let mut out = Vec::with_capacity(w as usize * h as usize * 4);
    for y in 0..h {
        let (y0, y1) = ((y as u64 * img.height as u64 / h as u64) as u32, (((y + 1) as u64 * img.height as u64).div_ceil(h as u64)) as u32);
        for x in 0..w {
            let (x0, x1) = ((x as u64 * img.width as u64 / w as u64) as u32, (((x + 1) as u64 * img.width as u64).div_ceil(w as u64)) as u32);
            let mut acc = [0f32; 4];
            let mut k = 0f32;
            for sy in y0..y1.max(y0 + 1).min(img.height) {
                for sx in x0..x1.max(x0 + 1).min(img.width) {
                    let p = img.px[(sy * img.width + sx) as usize];
                    acc[0] += p[0] * p[3];
                    acc[1] += p[1] * p[3];
                    acc[2] += p[2] * p[3];
                    acc[3] += p[3];
                    k += 1.0;
                }
            }
            let a = acc[3] / k.max(1.0);
            let c = |v: f32| if acc[3] > 0.0 { (v / acc[3]).clamp(0.0, 1.0) } else { 0.0 };
            let q = |v: f32| (v * 255.0 + 0.5) as u8;
            out.extend_from_slice(&[q(c(acc[0])), q(c(acc[1])), q(c(acc[2])), q(a.clamp(0.0, 1.0))]);
        }
    }
    (w, h, out)
}

/// A PNG thumbnail and the size of the picture it shows.
pub(crate) struct Thumb {
    pub png: Vec<u8>,
    pub width: u32,
    pub height: u32,
    pub source_width: u32,
    pub source_height: u32,
    pub format: &'static str,
}

/// A PNG thumbnail of the file at `path`, its longer side at most `size`.
pub(crate) fn thumbnail(path: &std::path::Path, size: u32) -> Result<Thumb, String> {
    let bytes = std::fs::read(path).map_err(|e| format!("cannot read {}: {e}", path.display()))?;
    let name = path.file_name().and_then(|n| n.to_str()).unwrap_or("");
    let (img, format) = decode(name, &bytes)?;
    if img.px.len() != img.width as usize * img.height as usize {
        return Err(format!("{} decoded to a picture of the wrong size", path.display()));
    }
    let (width, height, rgba) = shrink(&img, size);
    let png = fsh_io::write_png_rgba8(width, height, &rgba).map_err(|e| e.to_string())?;
    Ok(Thumb { png, width, height, source_width: img.width, source_height: img.height, format })
}
