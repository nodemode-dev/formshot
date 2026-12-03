use super::{par_map, with_alpha, zlib, Effort, ExrCompression, ExrOptions, LayeredImage, Precision};
use crate::error::{IoError, Result};

const MAGIC: [u8; 4] = [0x76, 0x2f, 0x31, 0x01];
const RESERVED: [&str; 15] = [
    "channels",
    "compression",
    "dataWindow",
    "displayWindow",
    "lineOrder",
    "pixelAspectRatio",
    "screenWindowCenter",
    "screenWindowWidth",
    "chromaticities",
    "name",
    "type",
    "chunkCount",
    "version",
    "tiles",
    "view",
];

/// f32 to IEEE half, rounding to nearest even; finite values beyond the half range clamp to +-65504, infinities and
/// NaN stay as they are.
pub(crate) fn f32_to_half(v: f32) -> u16 {
    let x = v.to_bits();
    let sign = ((x >> 16) & 0x8000) as u16;
    let exp = ((x >> 23) & 0xff) as i32;
    let man = x & 0x7f_ffff;
    if exp == 255 {
        return sign | 0x7c00 | if man != 0 { 0x200 | (man >> 13) as u16 } else { 0 };
    }
    let e = exp - 112;
    if e >= 31 {
        return sign | 0x7bff;
    }
    if e <= 0 {
        if e < -10 {
            return sign;
        }
        let m = man | 0x80_0000;
        let shift = (14 - e) as u32;
        let half = m >> shift;
        let rem = m & ((1 << shift) - 1);
        let mid = 1 << (shift - 1);
        let r = if rem > mid || (rem == mid && half & 1 == 1) { half + 1 } else { half };
        return sign | r as u16;
    }
    let half = ((e as u32) << 10) | (man >> 13);
    let rem = man & 0x1fff;
    let r = if rem > 0x1000 || (rem == 0x1000 && half & 1 == 1) { half + 1 } else { half };
    sign | r.min(0x7bff) as u16
}

struct Channel<'a> {
    name: String,
    half: bool,
    data: &'a [f32],
    stride: usize,
    offset: usize,
}

struct Part<'a> {
    name: String,
    channels: Vec<Channel<'a>>,
}

fn attr(out: &mut Vec<u8>, name: &str, kind: &str, value: &[u8]) {
    out.extend_from_slice(name.as_bytes());
    out.push(0);
    out.extend_from_slice(kind.as_bytes());
    out.push(0);
    out.extend_from_slice(&(value.len() as i32).to_le_bytes());
    out.extend_from_slice(value);
}

fn attr_name(key: &str) -> String {
    let clean: String = key.chars().filter(|c| !c.is_control()).collect::<String>().trim().to_string();
    let clean = if clean.is_empty() { "comment".to_string() } else { clean };
    let clean = if RESERVED.contains(&clean.as_str()) { format!("formshot/{clean}") } else { clean };
    let mut s = clean;
    while s.len() > 255 {
        s.pop();
    }
    s
}

fn header(image: &LayeredImage, part: &Part, o: &ExrOptions, multipart: Option<usize>) -> Vec<u8> {
    let (w, h) = (image.width as i32, image.height as i32);
    let mut out = Vec::new();
    let mut ch = Vec::new();
    for c in &part.channels {
        ch.extend_from_slice(c.name.as_bytes());
        ch.push(0);
        ch.extend_from_slice(&(if c.half { 1i32 } else { 2i32 }).to_le_bytes());
        ch.extend_from_slice(&[0, 0, 0, 0]);
        ch.extend_from_slice(&1i32.to_le_bytes());
        ch.extend_from_slice(&1i32.to_le_bytes());
    }
    ch.push(0);
    attr(&mut out, "channels", "chlist", &ch);
    let comp = match o.compression {
        ExrCompression::None => 0u8,
        ExrCompression::Zips => 2,
        ExrCompression::Zip => 3,
        ExrCompression::Piz => 4,
    };
    attr(&mut out, "compression", "compression", &[comp]);
    let mut b = Vec::new();
    for v in [0i32, 0, w - 1, h - 1] {
        b.extend_from_slice(&v.to_le_bytes());
    }
    attr(&mut out, "dataWindow", "box2i", &b);
    attr(&mut out, "displayWindow", "box2i", &b);
    attr(&mut out, "lineOrder", "lineOrder", &[0]);
    attr(&mut out, "pixelAspectRatio", "float", &1.0f32.to_le_bytes());
    attr(&mut out, "screenWindowCenter", "v2f", &[0u8; 8]);
    attr(&mut out, "screenWindowWidth", "float", &1.0f32.to_le_bytes());
    if let Some(p) = image.metadata.scene_primaries {
        let v: Vec<u8> = p.xy.iter().flatten().flat_map(|f| f.to_le_bytes()).collect();
        attr(&mut out, "chromaticities", "chromaticities", &v);
    }
    if let Some(chunks) = multipart {
        attr(&mut out, "name", "string", part.name.as_bytes());
        attr(&mut out, "type", "string", b"scanlineimage");
        attr(&mut out, "chunkCount", "int", &(chunks as i32).to_le_bytes());
    }
    let m = &image.metadata;
    let mut seen: Vec<String> = Vec::new();
    let mut put = |out: &mut Vec<u8>, key: &str, kind: &str, value: &[u8]| {
        let name = attr_name(key);
        if !seen.contains(&name) {
            attr(out, &name, kind, value);
            seen.push(name);
        }
    };
    if let Some(s) = &m.software {
        put(&mut out, "software", "string", s.as_bytes());
    }
    if let Some(s) = &m.description {
        put(&mut out, "comments", "string", s.as_bytes());
    }
    if let Some(s) = &m.display_transform {
        put(&mut out, "formshot/displayTransform", "string", s.as_bytes());
    }
    if let Some(s) = &m.camera {
        put(&mut out, "formshot/camera", "string", s.as_bytes());
    }
    if let Some(s) = m.samples {
        put(&mut out, "formshot/samples", "int", &(s.min(i32::MAX as u32) as i32).to_le_bytes());
    }
    put(&mut out, "formshot/alpha", "string", if o.alpha == super::Alpha::Straight { b"straight" } else { b"premultiplied" });
    for (k, v) in &m.entries {
        put(&mut out, k, "string", v.as_bytes());
    }
    out.push(0);
    out
}

fn long_names(image: &LayeredImage, parts: &[Part]) -> bool {
    parts.iter().any(|p| p.name.len() > 31 || p.channels.iter().any(|c| c.name.len() > 31))
        || image.metadata.entries.iter().any(|(k, _)| attr_name(k).len() > 31)
}

fn zip_block(raw: &[u8]) -> Vec<u8> {
    let n = raw.len();
    let mut t = vec![0u8; n];
    let half = n.div_ceil(2);
    let (lo, hi) = t.split_at_mut(half);
    let pairs = raw.as_chunks::<2>().0;
    for ((l, h), p) in lo.iter_mut().zip(hi.iter_mut()).zip(pairs) {
        *l = p[0];
        *h = p[1];
    }
    if n % 2 == 1 {
        lo[half - 1] = raw[n - 1];
    }
    let mut p = t[0];
    for v in t.iter_mut().skip(1) {
        let d = (*v as i32 - p as i32 + 128 + 256) as u8;
        p = *v;
        *v = d;
    }
    zlib::zlib_one(&t, Effort::Fast)
}

fn block(part: &Part, width: usize, y0: usize, y1: usize, comp: ExrCompression) -> Result<Vec<u8>> {
    let line: usize = part.channels.iter().map(|c| if c.half { 2 } else { 4 }).sum::<usize>() * width;
    let mut raw = vec![0u8; line * (y1 - y0)];
    let mut at = 0;
    for y in y0..y1 {
        for c in &part.channels {
            let row = &c.data[y * width * c.stride + c.offset..(y + 1) * width * c.stride];
            if c.half {
                let dst = raw[at..at + 2 * width].as_chunks_mut::<2>().0;
                for (d, s) in dst.iter_mut().zip(row.iter().step_by(c.stride)) {
                    *d = f32_to_half(*s).to_le_bytes();
                }
                at += 2 * width;
            } else {
                let dst = raw[at..at + 4 * width].as_chunks_mut::<4>().0;
                for (d, s) in dst.iter_mut().zip(row.iter().step_by(c.stride)) {
                    *d = s.to_le_bytes();
                }
                at += 4 * width;
            }
        }
    }
    let packed = match comp {
        ExrCompression::None => return Ok(raw),
        ExrCompression::Zips | ExrCompression::Zip => zip_block(&raw),
        ExrCompression::Piz => super::piz::encode(&raw, width, y1 - y0, &part.channels.iter().map(|c| c.half).collect::<Vec<_>>())?,
    };
    Ok(if packed.len() < raw.len() { packed } else { raw })
}

pub(super) fn encode(image: &LayeredImage, o: &ExrOptions) -> Result<Vec<u8>> {
    let converted: Vec<std::borrow::Cow<[f32]>> = image.layers().enumerate().map(|(k, l)| with_alpha(l, if k == 0 { image.alpha } else { o.alpha }, o.alpha)).collect();
    let mut parts: Vec<Part> = Vec::new();
    for (k, l) in image.layers().enumerate() {
        let half = o.precision == Precision::Half && !l.full_float;
        let stride = l.channels.len();
        let chans: Vec<Channel> = l
            .channels
            .iter()
            .enumerate()
            .map(|(i, c)| Channel {
                name: if k == 0 { c.clone() } else { format!("{}.{}", l.name, c) },
                half,
                data: &converted[k],
                stride,
                offset: i,
            })
            .collect();
        if o.multipart || parts.is_empty() {
            parts.push(Part { name: l.name.clone(), channels: chans });
        } else {
            parts[0].channels.extend(chans);
        }
    }
    for p in parts.iter_mut() {
        p.channels.sort_by(|a, b| a.name.as_bytes().cmp(b.name.as_bytes()));
        if p.channels.windows(2).any(|w| w[0].name == w[1].name) {
            return Err(IoError::InvalidData(format!("two OpenEXR channels in \"{}\" share a name", p.name)));
        }
    }
    let lines = match o.compression {
        ExrCompression::None | ExrCompression::Zips => 1,
        ExrCompression::Zip => 16,
        ExrCompression::Piz => 32,
    };
    let (w, h) = (image.width as usize, image.height as usize);
    let chunks = h.div_ceil(lines);
    let multipart = o.multipart.then_some(chunks);
    let headers: Vec<Vec<u8>> = parts.iter().map(|p| header(image, p, o, multipart)).collect();
    let mut flags: u32 = 2;
    if long_names(image, &parts) {
        flags |= 0x400;
    }
    if o.multipart {
        flags |= 0x1000;
    }
    let jobs: Vec<(usize, usize)> = (0..parts.len()).flat_map(|p| (0..chunks).map(move |c| (p, c))).collect();
    let blocks = par_map(&jobs, |&(p, c)| block(&parts[p], w, c * lines, ((c + 1) * lines).min(h), o.compression));
    let mut out = Vec::new();
    out.extend_from_slice(&MAGIC);
    out.extend_from_slice(&flags.to_le_bytes());
    for hd in &headers {
        out.extend_from_slice(hd);
    }
    if o.multipart {
        out.push(0);
    }
    let table = out.len();
    out.resize(table + jobs.len() * 8, 0);
    let total: usize = blocks.iter().map(|b| b.as_ref().map_or(0, |v| v.len() + 12)).sum();
    out.reserve(total);
    for (k, ((p, c), b)) in jobs.iter().zip(blocks).enumerate() {
        let b = b?;
        let at = out.len() as u64;
        out[table + k * 8..table + k * 8 + 8].copy_from_slice(&at.to_le_bytes());
        if o.multipart {
            out.extend_from_slice(&(*p as i32).to_le_bytes());
        }
        out.extend_from_slice(&((c * lines) as i32).to_le_bytes());
        out.extend_from_slice(&(b.len() as i32).to_le_bytes());
        out.extend_from_slice(&b);
    }
    Ok(out)
}
