use crate::deflate::{crc32, crc32_update, zlib_compress, zlib_decompress};
use crate::error::{malformed, IoError, Result};
use crate::picture::{Picture, Samples};

const SIGNATURE: [u8; 8] = [137, 80, 78, 71, 13, 10, 26, 10];
const ADAM7: [(usize, usize, usize, usize); 7] =
    [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4), (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)];

/// True when the bytes start with the PNG signature.
pub fn is_png(bytes: &[u8]) -> bool {
    bytes.starts_with(&SIGNATURE)
}

fn chunk(out: &mut Vec<u8>, kind: &[u8; 4], data: &[u8]) {
    out.extend_from_slice(&(data.len() as u32).to_be_bytes());
    out.extend_from_slice(kind);
    out.extend_from_slice(data);
    let c = crc32_update(crc32_update(0xFFFF_FFFF, kind), data) ^ 0xFFFF_FFFF;
    out.extend_from_slice(&c.to_be_bytes());
}

fn paeth(a: u8, b: u8, c: u8) -> u8 {
    let p = a as i16 + b as i16 - c as i16;
    let (pa, pb, pc) = ((p - a as i16).abs(), (p - b as i16).abs(), (p - c as i16).abs());
    if pa <= pb && pa <= pc {
        a
    } else if pb <= pc {
        b
    } else {
        c
    }
}

/// Encodes a picture as PNG (8 or 16 bits per sample, 1 to 4 channels).
pub fn write_png(p: &Picture) -> Result<Vec<u8>> {
    p.check()?;
    if p.width == 0 || p.height == 0 || p.width > i32::MAX as u32 || p.height > i32::MAX as u32 {
        return Err(IoError::InvalidData(format!("PNG size {}x{} is not allowed", p.width, p.height)));
    }
    let (depth, bps) = match p.samples {
        Samples::U8(_) => (8u8, 1usize),
        Samples::U16(_) => (16u8, 2usize),
    };
    let ctype = match p.channels {
        1 => 0u8,
        2 => 4,
        3 => 2,
        _ => 6,
    };
    let bpp = p.channels as usize * bps;
    let row = p.width as usize * bpp;
    let mut raw_rows: Vec<u8> = Vec::with_capacity(row * p.height as usize);
    match &p.samples {
        Samples::U8(v) => raw_rows.extend_from_slice(v),
        Samples::U16(v) => raw_rows.extend(v.iter().flat_map(|s| s.to_be_bytes())),
    }
    let mut filtered = Vec::with_capacity((row + 1) * p.height as usize);
    let zero = vec![0u8; row];
    let mut cand = vec![vec![0u8; row]; 5];
    for y in 0..p.height as usize {
        let cur = &raw_rows[y * row..(y + 1) * row];
        let up = if y == 0 { &zero[..] } else { &raw_rows[(y - 1) * row..y * row] };
        for i in 0..row {
            let a = if i >= bpp { cur[i - bpp] } else { 0 };
            let c = if i >= bpp { up[i - bpp] } else { 0 };
            let b = up[i];
            cand[0][i] = cur[i];
            cand[1][i] = cur[i].wrapping_sub(a);
            cand[2][i] = cur[i].wrapping_sub(b);
            cand[3][i] = cur[i].wrapping_sub(((a as u16 + b as u16) / 2) as u8);
            cand[4][i] = cur[i].wrapping_sub(paeth(a, b, c));
        }
        let score = |v: &[u8]| v.iter().map(|&x| (x as i8).unsigned_abs() as u64).sum::<u64>();
        let best = (0..5).min_by_key(|&f| score(&cand[f])).unwrap_or(0);
        filtered.push(best as u8);
        filtered.extend_from_slice(&cand[best]);
    }
    let mut out = SIGNATURE.to_vec();
    let mut ihdr = Vec::with_capacity(13);
    ihdr.extend_from_slice(&p.width.to_be_bytes());
    ihdr.extend_from_slice(&p.height.to_be_bytes());
    ihdr.extend_from_slice(&[depth, ctype, 0, 0, 0]);
    chunk(&mut out, b"IHDR", &ihdr);
    let z = zlib_compress(&filtered);
    for part in z.chunks(1 << 20) {
        chunk(&mut out, b"IDAT", part);
    }
    chunk(&mut out, b"IEND", &[]);
    Ok(out)
}

/// Encodes 8-bit RGBA as PNG.
pub fn write_png_rgba8(width: u32, height: u32, rgba: &[u8]) -> Result<Vec<u8>> {
    write_png(&Picture::rgba8(width, height, rgba.to_vec())?)
}

/// Encodes 16-bit RGB as PNG.
pub fn write_png_rgb16(width: u32, height: u32, rgb: &[u16]) -> Result<Vec<u8>> {
    write_png(&Picture::rgb16(width, height, rgb.to_vec())?)
}

fn unfilter(data: &mut [u8], w: usize, h: usize, bits_pp: usize) -> Result<()> {
    let row = (w * bits_pp).div_ceil(8);
    let bpp = bits_pp.div_ceil(8).max(1);
    let stride = row + 1;
    for y in 0..h {
        let (before, rest) = data.split_at_mut(y * stride);
        let prev: Option<&[u8]> = if y == 0 { None } else { Some(&before[(y - 1) * stride + 1..y * stride]) };
        let ft = rest[0];
        let cur = &mut rest[1..stride];
        for i in 0..row {
            let a = if i >= bpp { cur[i - bpp] } else { 0 };
            let b = prev.map_or(0, |p| p[i]);
            let c = if i >= bpp { prev.map_or(0, |p| p[i - bpp]) } else { 0 };
            cur[i] = match ft {
                0 => cur[i],
                1 => cur[i].wrapping_add(a),
                2 => cur[i].wrapping_add(b),
                3 => cur[i].wrapping_add(((a as u16 + b as u16) / 2) as u8),
                4 => cur[i].wrapping_add(paeth(a, b, c)),
                _ => return malformed(format!("unknown PNG filter type {ft}")),
            };
        }
    }
    Ok(())
}

struct Header {
    w: usize,
    h: usize,
    depth: usize,
    ctype: u8,
    interlace: bool,
}

impl Header {
    fn src_channels(&self) -> usize {
        match self.ctype {
            0 | 3 => 1,
            4 => 2,
            2 => 3,
            _ => 4,
        }
    }

    fn raw_size(&self, w: usize, h: usize) -> usize {
        if w == 0 || h == 0 {
            0
        } else {
            h * ((w * self.src_channels() * self.depth).div_ceil(8) + 1)
        }
    }
}

/// Decodes a PNG of any standard colour type and bit depth (palette expanded, transparency applied).
pub fn read_png(bytes: &[u8]) -> Result<Picture> {
    if !is_png(bytes) {
        return malformed("not a PNG file");
    }
    let mut at = 8;
    let mut hdr: Option<Header> = None;
    let mut palette: Vec<[u8; 3]> = Vec::new();
    let mut trns: Vec<u8> = Vec::new();
    let mut idat: Vec<u8> = Vec::new();
    let mut ended = false;
    while at + 12 <= bytes.len() {
        let len = u32::from_be_bytes([bytes[at], bytes[at + 1], bytes[at + 2], bytes[at + 3]]) as usize;
        let kind = [bytes[at + 4], bytes[at + 5], bytes[at + 6], bytes[at + 7]];
        let Some(end) = (at + 8).checked_add(len).filter(|&e| e + 4 <= bytes.len()) else {
            return malformed("a PNG chunk runs past the end of the file");
        };
        let data = &bytes[at + 8..end];
        let crc = u32::from_be_bytes([bytes[end], bytes[end + 1], bytes[end + 2], bytes[end + 3]]);
        if crc != crc32(&bytes[at + 4..end]) {
            return malformed(format!("PNG chunk {} fails its checksum", String::from_utf8_lossy(&kind)));
        }
        at = end + 4;
        match &kind {
            b"IHDR" => {
                if data.len() != 13 {
                    return malformed("IHDR has the wrong size");
                }
                let w = u32::from_be_bytes([data[0], data[1], data[2], data[3]]) as usize;
                let h = u32::from_be_bytes([data[4], data[5], data[6], data[7]]) as usize;
                let (depth, ctype) = (data[8] as usize, data[9]);
                let ok = match ctype {
                    0 => [1, 2, 4, 8, 16].contains(&depth),
                    3 => [1, 2, 4, 8].contains(&depth),
                    2 | 4 | 6 => [8, 16].contains(&depth),
                    _ => false,
                };
                if !ok || w == 0 || h == 0 || w > i32::MAX as usize || h > i32::MAX as usize {
                    return malformed(format!("unsupported PNG header ({w}x{h}, depth {depth}, colour type {ctype})"));
                }
                if data[10] != 0 || data[11] != 0 || data[12] > 1 {
                    return malformed("unknown PNG compression, filter or interlace method");
                }
                hdr = Some(Header { w, h, depth, ctype, interlace: data[12] == 1 });
            }
            b"PLTE" => palette = data.as_chunks::<3>().0.iter().map(|c| [c[0], c[1], c[2]]).collect(),
            b"tRNS" => trns = data.to_vec(),
            b"IDAT" => idat.extend_from_slice(data),
            b"IEND" => {
                ended = true;
                break;
            }
            _ => {}
        }
    }
    let h = hdr.ok_or_else(|| IoError::Malformed("PNG has no IHDR".into()))?;
    if !ended {
        return malformed("PNG has no IEND");
    }
    if h.ctype == 3 && palette.is_empty() {
        return malformed("palette PNG without PLTE");
    }
    let expected: usize = if h.interlace {
        ADAM7
            .iter()
            .map(|&(x0, y0, dx, dy)| h.raw_size((h.w + dx - 1 - x0) / dx, (h.h + dy - 1 - y0) / dy))
            .sum()
    } else {
        h.raw_size(h.w, h.h)
    };
    if expected as u64 > idat.len() as u64 * 1032 + 1024 {
        return malformed("PNG declares more pixels than its compressed data can hold");
    }
    let mut raw = zlib_decompress(&idat, expected)?;
    if raw.len() != expected {
        return malformed(format!("PNG image data holds {} bytes, expected {expected}", raw.len()));
    }
    let out_ch = match h.ctype {
        0 => 1 + (!trns.is_empty()) as usize,
        3 => 3 + (!trns.is_empty()) as usize,
        2 => 3 + (!trns.is_empty()) as usize,
        4 => 2,
        _ => 4,
    };
    let mut pix = vec![0u16; h.w * h.h * out_ch];
    let bits_pp = h.src_channels() * h.depth;
    let mut off = 0;
    let passes: Vec<(usize, usize, usize, usize)> = if h.interlace { ADAM7.to_vec() } else { vec![(0, 0, 1, 1)] };
    for (x0, y0, dx, dy) in passes {
        let pw = (h.w + dx - 1 - x0) / dx;
        let ph = (h.h + dy - 1 - y0) / dy;
        let size = h.raw_size(pw, ph);
        if size == 0 {
            continue;
        }
        let part = &mut raw[off..off + size];
        off += size;
        unfilter(part, pw, ph, bits_pp)?;
        let stride = (pw * bits_pp).div_ceil(8) + 1;
        for y in 0..ph {
            let row = &part[y * stride + 1..(y + 1) * stride];
            for x in 0..pw {
                let dst = ((y0 + y * dy) * h.w + x0 + x * dx) * out_ch;
                write_pixel(&h, row, x, &palette, &trns, &mut pix[dst..dst + out_ch])?;
            }
        }
    }
    let samples = if h.depth == 16 {
        Samples::U16(pix)
    } else {
        let scale = match h.depth {
            1 => 255,
            2 => 85,
            4 => 17,
            _ => 1,
        };
        let is_index = h.ctype == 3;
        Samples::U8(
            pix.into_iter()
                .enumerate()
                .map(|(i, v)| if is_index || (h.ctype == 0 && i % out_ch == 1) { v as u8 } else { (v * scale) as u8 })
                .collect(),
        )
    };
    Picture::new(h.w as u32, h.h as u32, out_ch as u8, samples)
}

fn write_pixel(h: &Header, row: &[u8], x: usize, palette: &[[u8; 3]], trns: &[u8], out: &mut [u16]) -> Result<()> {
    let sample = |k: usize| -> u16 {
        match h.depth {
            16 => u16::from_be_bytes([row[k * 2], row[k * 2 + 1]]),
            8 => row[k] as u16,
            d => {
                let bit = k * d;
                let byte = row[bit / 8];
                let shift = 8 - d - (bit % 8);
                ((byte >> shift) as u16) & ((1 << d) - 1)
            }
        }
    };
    let n = h.src_channels();
    match h.ctype {
        3 => {
            let i = sample(x) as usize;
            let c = palette.get(i).ok_or_else(|| IoError::Malformed(format!("palette index {i} is out of range")))?;
            out[0] = c[0] as u16;
            out[1] = c[1] as u16;
            out[2] = c[2] as u16;
            if out.len() == 4 {
                out[3] = trns.get(i).copied().unwrap_or(255) as u16;
            }
        }
        0 => {
            let g = sample(x);
            out[0] = g;
            if out.len() == 2 {
                let key = if trns.len() >= 2 { u16::from_be_bytes([trns[0], trns[1]]) } else { u16::MAX };
                let opaque = if h.depth == 16 { 65535 } else { 255 };
                out[1] = if g == key { 0 } else { opaque };
            }
        }
        2 => {
            for (c, o) in out.iter_mut().take(3).enumerate() {
                *o = sample(x * 3 + c);
            }
            if out.len() == 4 {
                let key: Vec<u16> =
                    trns.as_chunks::<2>().0.iter().take(3).map(|k| u16::from_be_bytes([k[0], k[1]])).collect();
                let opaque = if h.depth == 16 { 65535 } else { 255 };
                out[3] = if key.len() == 3 && key[..] == out[..3] { 0 } else { opaque };
            }
        }
        _ => {
            for (c, o) in out.iter_mut().take(n).enumerate() {
                *o = sample(x * n + c);
            }
        }
    }
    Ok(())
}
