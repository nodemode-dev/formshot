use super::{par_map, to_u16, to_u8, to_u8_dithered, with_alpha, zlib, Alpha, ChannelMap, Depth, DisplayEncoding, LayeredImage, Metadata, PngOptions};
use crate::deflate::crc32_update;
use crate::error::Result;

const SIGNATURE: [u8; 8] = [137, 80, 78, 71, 13, 10, 26, 10];
const BAND: usize = 32;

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

fn keyword(k: &str) -> Vec<u8> {
    let mut out: Vec<u8> = Vec::new();
    for ch in k.chars() {
        let ok = (ch as u32) >= 0x21 && (ch as u32) <= 0xFF && ch != '\u{7f}' && !((0x80..0xA1).contains(&(ch as u32)));
        if ok {
            out.push(ch as u32 as u8);
        } else if ch == ' ' && out.last().is_some_and(|&b| b != b' ') {
            out.push(b' ');
        }
        if out.len() >= 79 {
            break;
        }
    }
    while out.last() == Some(&b' ') {
        out.pop();
    }
    if out.is_empty() {
        out.extend_from_slice(b"Comment");
    }
    out
}

fn text_chunks(out: &mut Vec<u8>, meta: &Metadata) {
    for (k, v) in meta.lines() {
        let mut data = keyword(&k);
        let latin = v.chars().all(|c| c == '\n' || ((c as u32) >= 0x20 && (c as u32) <= 0x7E));
        data.push(0);
        if latin {
            data.extend_from_slice(v.as_bytes());
            chunk(out, b"tEXt", &data);
        } else {
            data.extend_from_slice(&[0, 0, 0, 0]);
            data.extend_from_slice(v.replace('\0', " ").as_bytes());
            chunk(out, b"iTXt", &data);
        }
    }
}

fn colour_chunks(out: &mut Vec<u8>, display: &DisplayEncoding) {
    let chrm = |out: &mut Vec<u8>, p: &super::Chromaticities| {
        let mut d = Vec::with_capacity(32);
        for xy in [p.xy[3], p.xy[0], p.xy[1], p.xy[2]] {
            for v in xy {
                d.extend_from_slice(&((v * 100000.0).round() as u32).to_be_bytes());
            }
        }
        chunk(out, b"cHRM", &d);
    };
    match display {
        DisplayEncoding::Srgb => {
            chunk(out, b"sRGB", &[0]);
            chunk(out, b"gAMA", &45455u32.to_be_bytes());
            chrm(out, &super::Chromaticities::REC709);
        }
        DisplayEncoding::Gamma { gamma, primaries } => {
            let g = if *gamma > 0.0 { (100000.0 / gamma).round() as u32 } else { 100000 };
            chunk(out, b"gAMA", &g.to_be_bytes());
            chrm(out, primaries);
        }
        DisplayEncoding::Unspecified => {}
    }
}

pub(super) fn encode(image: &LayeredImage, o: &PngOptions) -> Result<Vec<u8>> {
    let layer = &image.beauty;
    let map = ChannelMap::of(layer, !o.drop_alpha);
    let data = with_alpha(layer, image.alpha, if map.alpha.is_some() { Alpha::Straight } else { Alpha::Premultiplied });
    let src_n = layer.channels.len();
    let pick = map.all();
    let n = pick.len();
    let ctype = match (map.grey(), map.alpha.is_some()) {
        (true, false) => 0u8,
        (true, true) => 4,
        (false, false) => 2,
        (false, true) => 6,
    };
    let (w, h) = (image.width as usize, image.height as usize);
    let bps = if o.depth == Depth::Sixteen { 2 } else { 1 };
    let bpp = n * bps;
    let row = w * bpp;
    let quant = |y: usize, out: &mut [u8]| {
        let src = &data[y * w * src_n..(y + 1) * w * src_n];
        let mut k = 0;
        for (x, px) in src.chunks_exact(src_n).enumerate() {
            for (c, p) in pick.iter().enumerate() {
                let v = p.map_or(0.0, |i| px[i]);
                if bps == 1 {
                    out[k] = if o.dither && *p != map.alpha { to_u8_dithered(v, x, y, c) } else { to_u8(v) };
                    k += 1;
                } else {
                    out[k..k + 2].copy_from_slice(&to_u16(v).to_be_bytes());
                    k += 2;
                }
            }
        }
    };
    let bands: Vec<usize> = (0..h).step_by(BAND).collect();
    let filtered = par_map(&bands, |&y0| {
        let y1 = (y0 + BAND).min(h);
        let mut prev = vec![0u8; row];
        let mut cur = vec![0u8; row];
        let mut cand = vec![vec![0u8; row]; 5];
        let mut out = Vec::with_capacity((row + 1) * (y1 - y0));
        if y0 > 0 {
            quant(y0 - 1, &mut prev);
        }
        for y in y0..y1 {
            quant(y, &mut cur);
            let b = bpp.min(row);
            cand[0].copy_from_slice(&cur);
            cand[1][..b].copy_from_slice(&cur[..b]);
            for i in b..row {
                cand[1][i] = cur[i].wrapping_sub(cur[i - b]);
            }
            for i in 0..row {
                cand[2][i] = cur[i].wrapping_sub(prev[i]);
            }
            for i in 0..b {
                cand[3][i] = cur[i].wrapping_sub(prev[i] / 2);
                cand[4][i] = cur[i].wrapping_sub(prev[i]);
            }
            for i in b..row {
                cand[3][i] = cur[i].wrapping_sub(((cur[i - b] as u16 + prev[i] as u16) / 2) as u8);
                cand[4][i] = cur[i].wrapping_sub(paeth(cur[i - b], prev[i], prev[i - b]));
            }
            let mut best = (u64::MAX, 0usize);
            for (f, c) in cand.iter().enumerate() {
                let score: u64 = c.iter().map(|&v| (v as i8).unsigned_abs() as u64).sum();
                if score < best.0 {
                    best = (score, f);
                }
            }
            out.push(best.1 as u8);
            out.extend_from_slice(&cand[best.1]);
            std::mem::swap(&mut prev, &mut cur);
        }
        out
    });
    let mut raw = Vec::with_capacity((row + 1) * h);
    for b in filtered {
        raw.extend_from_slice(&b);
    }
    let z = zlib::zlib(&raw, o.effort);
    drop(raw);
    let mut out = Vec::with_capacity(z.len() + 4096);
    out.extend_from_slice(&SIGNATURE);
    let mut ihdr = Vec::with_capacity(13);
    ihdr.extend_from_slice(&image.width.to_be_bytes());
    ihdr.extend_from_slice(&image.height.to_be_bytes());
    ihdr.extend_from_slice(&[(bps * 8) as u8, ctype, 0, 0, 0]);
    chunk(&mut out, b"IHDR", &ihdr);
    colour_chunks(&mut out, &image.metadata.display);
    text_chunks(&mut out, &image.metadata);
    for part in z.chunks(1 << 20) {
        chunk(&mut out, b"IDAT", part);
    }
    chunk(&mut out, b"IEND", &[]);
    Ok(out)
}
