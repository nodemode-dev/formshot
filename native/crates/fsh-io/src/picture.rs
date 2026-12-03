use crate::error::{IoError, Result};

/// Integer samples of a picture, row-major, channels interleaved.
#[derive(Clone, Debug, PartialEq)]
pub enum Samples {
    /// 8 bits per sample.
    U8(Vec<u8>),
    /// 16 bits per sample.
    U16(Vec<u16>),
}

impl Samples {
    /// Number of samples.
    pub fn len(&self) -> usize {
        match self {
            Samples::U8(v) => v.len(),
            Samples::U16(v) => v.len(),
        }
    }

    /// True when there are no samples.
    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }
}

/// An integer picture: 1 grey, 2 grey and alpha, 3 RGB or 4 RGBA channels.
#[derive(Clone, Debug, PartialEq)]
pub struct Picture {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Channels per pixel, 1..4.
    pub channels: u8,
    /// Samples, top row first.
    pub samples: Samples,
}

impl Picture {
    /// Checks the size and builds the picture.
    pub fn new(width: u32, height: u32, channels: u8, samples: Samples) -> Result<Self> {
        let p = Self { width, height, channels, samples };
        p.check()?;
        Ok(p)
    }

    /// 8-bit RGBA picture.
    pub fn rgba8(width: u32, height: u32, data: Vec<u8>) -> Result<Self> {
        Self::new(width, height, 4, Samples::U8(data))
    }

    /// 16-bit RGB picture.
    pub fn rgb16(width: u32, height: u32, data: Vec<u16>) -> Result<Self> {
        Self::new(width, height, 3, Samples::U16(data))
    }

    /// Checks channel count and sample count.
    pub fn check(&self) -> Result<()> {
        if !(1..=4).contains(&self.channels) {
            return Err(IoError::InvalidData(format!("{} channels (1 to 4 allowed)", self.channels)));
        }
        let need = self.width as u64 * self.height as u64 * self.channels as u64;
        if self.samples.len() as u64 != need {
            return Err(IoError::InvalidData(format!(
                "{}x{}x{} needs {need} samples, got {}",
                self.width,
                self.height,
                self.channels,
                self.samples.len()
            )));
        }
        Ok(())
    }
}

/// A floating-point picture (scene-linear), 3 (RGB) or 4 (RGBA) channels.
#[derive(Clone, Debug, PartialEq)]
pub struct FloatPicture {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Channels per pixel, 3 or 4.
    pub channels: u8,
    /// Values, top row first.
    pub data: Vec<f32>,
}

impl FloatPicture {
    /// Checks the size and builds the picture.
    pub fn new(width: u32, height: u32, channels: u8, data: Vec<f32>) -> Result<Self> {
        let p = Self { width, height, channels, data };
        p.check()?;
        Ok(p)
    }

    /// Checks channel count and value count.
    pub fn check(&self) -> Result<()> {
        if !(3..=4).contains(&self.channels) {
            return Err(IoError::InvalidData(format!("{} channels (3 or 4 allowed)", self.channels)));
        }
        let need = self.width as u64 * self.height as u64 * self.channels as u64;
        if self.data.len() as u64 != need {
            return Err(IoError::InvalidData(format!("{}x{} needs {need} values, got {}", self.width, self.height, self.data.len())));
        }
        Ok(())
    }

    /// RGB of pixel (x, y).
    pub fn rgb(&self, x: u32, y: u32) -> [f32; 3] {
        let i = (y as usize * self.width as usize + x as usize) * self.channels as usize;
        match self.data.get(i..i + 3) {
            Some(s) => [s[0], s[1], s[2]],
            None => [0.0; 3],
        }
    }
}

/// Image file formats `decode_image` reads.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum ImageFormat {
    /// PNG, 1 to 16 bits.
    Png,
    /// JPEG, baseline or progressive.
    Jpeg,
    /// Radiance RGBE.
    Hdr,
    /// OpenEXR, single-part scanline.
    Exr,
}

/// RGBA pixels, row-major, top row first. Integer pixels are as stored in the file (normally sRGB encoded);
/// float pixels are scene-linear.
#[derive(Clone, Debug, PartialEq)]
pub enum ImagePixels {
    /// 8 bits per channel.
    Rgba8(Vec<u8>),
    /// 16 bits per channel.
    Rgba16(Vec<u16>),
    /// 32-bit float per channel.
    RgbaF32(Vec<f32>),
}

/// A decoded image of any format `decode_image` reads, always expanded to four channels.
#[derive(Clone, Debug, PartialEq)]
pub struct DecodedImage {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Format it came from.
    pub format: ImageFormat,
    /// Channels in the file (1 grey, 2 grey and alpha, 3 RGB, 4 RGBA).
    pub channels: u8,
    /// Pixels.
    pub pixels: ImagePixels,
}

/// Detects an image format by content, then by the extension of `name` (png, jpg, jpeg, jpe, jfif, hdr, rgbe, exr).
pub fn detect_image(name: &str, bytes: &[u8]) -> Option<ImageFormat> {
    if crate::png::is_png(bytes) {
        return Some(ImageFormat::Png);
    }
    if crate::jpeg::is_jpeg(bytes) {
        return Some(ImageFormat::Jpeg);
    }
    if crate::hdr::is_hdr(bytes) {
        return Some(ImageFormat::Hdr);
    }
    if bytes.starts_with(&EXR_MAGIC) {
        return Some(ImageFormat::Exr);
    }
    let ext = std::path::Path::new(name).extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase);
    match ext.as_deref() {
        Some("png") => Some(ImageFormat::Png),
        Some("jpg" | "jpeg" | "jpe" | "jfif") => Some(ImageFormat::Jpeg),
        Some("hdr" | "rgbe") => Some(ImageFormat::Hdr),
        Some("exr") => Some(ImageFormat::Exr),
        _ => None,
    }
}

/// Decodes a PNG, JPEG, Radiance HDR or OpenEXR file into RGBA pixels (grey expanded, opaque alpha added).
pub fn decode_image(name: &str, bytes: &[u8]) -> Result<DecodedImage> {
    let format = detect_image(name, bytes).ok_or_else(|| IoError::UnknownFormat(name.to_string()))?;
    let (width, height, channels, pixels) = match format {
        ImageFormat::Png => integer_rgba(crate::png::read_png(bytes)?),
        ImageFormat::Jpeg => integer_rgba(crate::jpeg::read_jpeg(bytes)?),
        ImageFormat::Hdr => float_rgba(crate::hdr::read_hdr(bytes)?),
        ImageFormat::Exr => read_exr_rgba(bytes)?,
    };
    Ok(DecodedImage { width, height, format, channels, pixels })
}

fn expand<T: Copy>(src: &[T], channels: usize, opaque: T) -> Vec<T> {
    let mut out = Vec::with_capacity(src.len() / channels.max(1) * 4);
    for px in src.chunks_exact(channels.max(1)) {
        match channels {
            1 => out.extend_from_slice(&[px[0], px[0], px[0], opaque]),
            2 => out.extend_from_slice(&[px[0], px[0], px[0], px[1]]),
            3 => out.extend_from_slice(&[px[0], px[1], px[2], opaque]),
            _ => out.extend_from_slice(&px[..4]),
        }
    }
    out
}

fn integer_rgba(p: Picture) -> (u32, u32, u8, ImagePixels) {
    let c = p.channels as usize;
    let pixels = match &p.samples {
        Samples::U8(v) => ImagePixels::Rgba8(expand(v, c, u8::MAX)),
        Samples::U16(v) => ImagePixels::Rgba16(expand(v, c, u16::MAX)),
    };
    (p.width, p.height, p.channels, pixels)
}

fn float_rgba(p: FloatPicture) -> (u32, u32, u8, ImagePixels) {
    (p.width, p.height, p.channels, ImagePixels::RgbaF32(expand(&p.data, p.channels as usize, 1.0)))
}

const EXR_MAGIC: [u8; 4] = [0x76, 0x2f, 0x31, 0x01];
const EXR_MAX_SIDE: i64 = 16384;

fn exr_bad<T>(what: impl Into<String>) -> Result<T> {
    Err(IoError::Malformed(format!("EXR: {}", what.into())))
}

/// IEEE 754 half to single precision.
pub fn half_to_f32(h: u16) -> f32 {
    let sign = ((h as u32) & 0x8000) << 16;
    let exp = ((h >> 10) & 0x1f) as u32;
    let man = (h & 0x3ff) as u32;
    let bits = match exp {
        0 if man == 0 => sign,
        0 => {
            let mut e = 113u32;
            let mut m = man;
            while m & 0x400 == 0 {
                m <<= 1;
                e -= 1;
            }
            sign | (e << 23) | ((m & 0x3ff) << 13)
        }
        31 => sign | 0x7f80_0000 | (man << 13),
        _ => sign | ((exp + 112) << 23) | (man << 13),
    };
    f32::from_bits(bits)
}

struct ExrChannel {
    name: String,
    kind: u32,
}

fn le_i32(b: &[u8], at: usize) -> Option<i32> {
    b.get(at..at + 4).map(|s| i32::from_le_bytes([s[0], s[1], s[2], s[3]]))
}

fn cstr(b: &[u8], at: usize) -> Option<(String, usize)> {
    let end = at + b.get(at..)?.iter().position(|&c| c == 0)?;
    Some((String::from_utf8_lossy(&b[at..end]).into_owned(), end + 1))
}

fn exr_unpredict(raw: Vec<u8>) -> Vec<u8> {
    let mut t = raw;
    for i in 1..t.len() {
        t[i] = (t[i - 1] as i32 + t[i] as i32 - 128) as u8;
    }
    let half = t.len().div_ceil(2);
    let mut out = Vec::with_capacity(t.len());
    for i in 0..half {
        out.push(t[i]);
        if let Some(&v) = t.get(half + i) {
            out.push(v);
        }
    }
    out
}

fn exr_rle(data: &[u8], max_out: usize) -> Result<Vec<u8>> {
    let mut out = Vec::with_capacity(max_out);
    let mut i = 0;
    while i < data.len() {
        let n = data[i] as i8 as i32;
        i += 1;
        if n < 0 {
            let len = (-n) as usize;
            let Some(s) = data.get(i..i + len) else { return exr_bad("RLE run past the end") };
            out.extend_from_slice(s);
            i += len;
        } else {
            let Some(&v) = data.get(i) else { return exr_bad("RLE run past the end") };
            out.extend(std::iter::repeat_n(v, n as usize + 1));
            i += 1;
        }
        if out.len() > max_out {
            return exr_bad("RLE block larger than declared");
        }
    }
    Ok(out)
}

/// PXR24 chunk: zlib, then per line and channel the byte planes of differences (uint 4, half 2, float 3 high
/// bytes) summed back into values, written in the uncompressed line layout.
fn exr_pxr24(data: &[u8], width: usize, lines: usize, channels: &[ExrChannel]) -> Result<Vec<u8>> {
    let planes = |k: u32| match k {
        0 => 4,
        1 => 2,
        _ => 3,
    };
    let packed: usize = channels.iter().map(|c| planes(c.kind) * width).sum::<usize>() * lines;
    let raw = crate::deflate::zlib_decompress(data, packed)?;
    if raw.len() != packed {
        return exr_bad("PXR24 chunk decodes to the wrong size");
    }
    let mut out = Vec::with_capacity(lines * channels.iter().map(|c| if c.kind == 1 { 2 } else { 4 } * width).sum::<usize>());
    let mut at = 0;
    for _ in 0..lines {
        for c in channels {
            let np = planes(c.kind);
            let p = &raw[at..at + np * width];
            at += np * width;
            let mut pixel = 0u32;
            for j in 0..width {
                let mut diff = 0u32;
                for k in 0..np {
                    diff = (diff << 8) | p[k * width + j] as u32;
                }
                if c.kind == 2 {
                    diff <<= 8;
                }
                pixel = pixel.wrapping_add(diff);
                match c.kind {
                    1 => out.extend_from_slice(&(pixel as u16).to_le_bytes()),
                    _ => out.extend_from_slice(&pixel.to_le_bytes()),
                }
            }
        }
    }
    Ok(out)
}

fn read_exr_rgba(b: &[u8]) -> Result<(u32, u32, u8, ImagePixels)> {
    if !b.starts_with(&EXR_MAGIC) || b.len() < 8 {
        return exr_bad("not an OpenEXR file");
    }
    let flags = u32::from_le_bytes([b[4], b[5], b[6], b[7]]);
    if flags & 0xff != 2 {
        return exr_bad(format!("version {}", flags & 0xff));
    }
    if flags & 0x1a00 != 0 {
        return Err(IoError::Unsupported("tiled, deep or multi-part OpenEXR".into()));
    }
    let mut at = 8;
    let mut channels: Vec<ExrChannel> = Vec::new();
    let mut compression = 0u8;
    let mut window: Option<[i32; 4]> = None;
    loop {
        let Some((name, next)) = cstr(b, at) else { return exr_bad("header cut short") };
        at = next;
        if name.is_empty() {
            break;
        }
        let Some((kind, next)) = cstr(b, at) else { return exr_bad("header cut short") };
        let Some(size) = le_i32(b, next).filter(|s| *s >= 0) else { return exr_bad("attribute size") };
        let start = next + 4;
        let Some(value) = b.get(start..start + size as usize) else { return exr_bad("attribute past the end") };
        at = start + size as usize;
        match (name.as_str(), kind.as_str()) {
            ("channels", "chlist") => {
                let mut c = 0;
                while c < value.len() && value[c] != 0 {
                    let Some((cn, n2)) = cstr(value, c) else { return exr_bad("channel list") };
                    let (Some(k), Some(xs), Some(ys)) = (le_i32(value, n2), le_i32(value, n2 + 8), le_i32(value, n2 + 12)) else {
                        return exr_bad("channel list");
                    };
                    if xs != 1 || ys != 1 {
                        return Err(IoError::Unsupported("subsampled OpenEXR channels".into()));
                    }
                    if !(0..=2).contains(&k) {
                        return exr_bad(format!("channel type {k}"));
                    }
                    channels.push(ExrChannel { name: cn, kind: k as u32 });
                    c = n2 + 16;
                }
            }
            ("compression", _) => compression = value.first().copied().unwrap_or(0),
            ("dataWindow", "box2i") if value.len() >= 16 => {
                let v: Vec<i32> = (0..4).filter_map(|i| le_i32(value, i * 4)).collect();
                window = Some([v[0], v[1], v[2], v[3]]);
            }
            _ => {}
        }
    }
    let Some([x0, y0, x1, y1]) = window else { return exr_bad("no data window") };
    let (w, h) = (x1 as i64 - x0 as i64 + 1, y1 as i64 - y0 as i64 + 1);
    if w <= 0 || h <= 0 || w > EXR_MAX_SIDE || h > EXR_MAX_SIDE {
        return exr_bad(format!("size {w}x{h}"));
    }
    let (w, h) = (w as usize, h as usize);
    let lines = match compression {
        0..=2 => 1,
        3 => 16,
        4 => 32,
        5 => 16,
        c => return Err(IoError::Unsupported(format!("OpenEXR compression {c} (none, RLE, ZIPS, ZIP, PIZ and PXR24 are read)"))),
    };
    if channels.is_empty() {
        return exr_bad("no channels");
    }
    let find = |want: &str| {
        channels.iter().position(|c| c.name == want).or_else(|| {
            let suffix = format!(".{want}");
            channels.iter().position(|c| c.name.ends_with(&suffix))
        })
    };
    let (r, g, bl, y) = (find("R"), find("G"), find("B"), find("Y"));
    let colour = [r, g, bl].into_iter().flatten().next().or(y).map(|i| channels[i].name.as_str());
    let layer = colour.and_then(|n| n.rsplit_once('.')).map(|(l, _)| format!("{l}.A"));
    let a = channels.iter().position(|c| c.name == "A").or_else(|| layer.and_then(|l| channels.iter().position(|c| c.name == l)));
    let source: [Option<usize>; 4] = match (r, g, bl, y) {
        (Some(_), _, _, _) | (_, Some(_), _, _) | (_, _, Some(_), _) => [r, g, bl, a],
        (None, None, None, Some(y)) => [Some(y), Some(y), Some(y), a],
        _ => [Some(0), Some(0), Some(0), a],
    };
    let file_channels = if y.is_some() && r.is_none() { 1 } else { 3 } + u8::from(a.is_some());
    let sizes: Vec<usize> = channels.iter().map(|c| if c.kind == 1 { 2 } else { 4 }).collect();
    let line_bytes: usize = sizes.iter().sum::<usize>() * w;
    let chunks = h.div_ceil(lines);
    let table = at;
    let mut out = vec![0.0f32; w * h * 4];
    for px in out.as_chunks_mut::<4>().0 {
        px[3] = 1.0;
    }
    for k in 0..chunks {
        let Some(off) = b.get(table + k * 8..table + k * 8 + 8) else { return exr_bad("offset table cut short") };
        let off = u64::from_le_bytes([off[0], off[1], off[2], off[3], off[4], off[5], off[6], off[7]]) as usize;
        let (Some(cy), Some(size)) = (le_i32(b, off), le_i32(b, off + 4)) else { return exr_bad("chunk past the end") };
        let Some(data) = b.get(off + 8..off + 8 + size.max(0) as usize) else { return exr_bad("chunk past the end") };
        let first = cy as i64 - y0 as i64;
        if first < 0 || first as usize >= h {
            return exr_bad(format!("chunk at line {cy}"));
        }
        let first = first as usize;
        let n = lines.min(h - first);
        let want = line_bytes * n;
        let block = if data.len() == want {
            data.to_vec()
        } else {
            match compression {
                1 => exr_unpredict(exr_rle(data, want)?),
                2 | 3 => exr_unpredict(crate::deflate::zlib_decompress(data, want)?),
                4 => piz::decode(data, w, n, &sizes.iter().map(|s| s / 2).collect::<Vec<_>>())?,
                5 => exr_pxr24(data, w, n, &channels)?,
                _ => return exr_bad("uncompressed chunk of the wrong size"),
            }
        };
        if block.len() != want {
            return exr_bad("chunk decodes to the wrong size");
        }
        let mut p = 0;
        for line in 0..n {
            let row = first + line;
            for (ci, c) in channels.iter().enumerate() {
                let targets: Vec<usize> = (0..4).filter(|&t| source[t] == Some(ci)).collect();
                for x in 0..w {
                    let v = match c.kind {
                        0 => u32::from_le_bytes([block[p], block[p + 1], block[p + 2], block[p + 3]]) as f32,
                        1 => half_to_f32(u16::from_le_bytes([block[p], block[p + 1]])),
                        _ => f32::from_le_bytes([block[p], block[p + 1], block[p + 2], block[p + 3]]),
                    };
                    p += sizes[ci];
                    for &t in &targets {
                        out[(row * w + x) * 4 + t] = v;
                    }
                }
            }
        }
    }
    Ok((w as u32, h as u32, file_channels, ImagePixels::RgbaF32(out)))
}

mod piz {
    use super::exr_bad;
    use crate::error::Result;

    const ENCSIZE: usize = (1 << 16) + 1;
    const DECBITS: i32 = 14;
    const DECSIZE: usize = 1 << DECBITS;
    const DECMASK: u64 = DECSIZE as u64 - 1;
    const SHORT_ZEROCODE_RUN: u64 = 59;
    const LONG_ZEROCODE_RUN: u64 = 63;
    const SHORTEST_LONG_RUN: u64 = 2 + LONG_ZEROCODE_RUN - SHORT_ZEROCODE_RUN;

    struct Reader<'a> {
        b: &'a [u8],
        at: usize,
        c: u64,
        lc: i32,
    }

    impl Reader<'_> {
        fn byte(&mut self) -> Result<()> {
            let Some(&v) = self.b.get(self.at) else { return exr_bad("PIZ data cut short") };
            self.at += 1;
            self.c = (self.c << 8) | v as u64;
            self.lc += 8;
            Ok(())
        }

        fn bits(&mut self, n: i32) -> Result<u64> {
            while self.lc < n {
                self.byte()?;
            }
            self.lc -= n;
            Ok((self.c >> self.lc) & ((1u64 << n) - 1))
        }
    }

    fn le32(b: &[u8], at: usize) -> Result<u32> {
        match b.get(at..at + 4) {
            Some(s) => Ok(u32::from_le_bytes([s[0], s[1], s[2], s[3]])),
            None => exr_bad("PIZ header cut short"),
        }
    }

    fn canonical(code: &mut [u64]) {
        let mut n = [0u64; 59];
        for &l in code.iter() {
            n[l as usize] += 1;
        }
        let mut c = 0u64;
        for i in (1..=58).rev() {
            let nc = (c + n[i]) >> 1;
            n[i] = c;
            c = nc;
        }
        for l in code.iter_mut() {
            let len = *l as usize;
            if len > 0 {
                *l = len as u64 | (n[len] << 6);
                n[len] += 1;
            }
        }
    }

    #[derive(Clone, Default)]
    struct Dec {
        len: i32,
        lit: u32,
        long: Vec<u32>,
    }

    fn emit(sym: u32, rlc: u32, r: &mut Reader, out: &mut Vec<u16>, no: usize) -> Result<()> {
        if sym == rlc {
            if r.lc < 8 {
                r.byte()?;
            }
            r.lc -= 8;
            let run = ((r.c >> r.lc) & 0xff) as usize;
            let Some(&last) = out.last() else { return exr_bad("PIZ run before any value") };
            if out.len() + run > no {
                return exr_bad("PIZ run past the end");
            }
            out.extend(std::iter::repeat_n(last, run));
        } else {
            if out.len() >= no {
                return exr_bad("PIZ data longer than declared");
            }
            out.push(sym as u16);
        }
        Ok(())
    }

    /// Huffman stage (OpenEXR `hufUncompress`): `no` 16-bit values.
    fn huffman(b: &[u8], no: usize) -> Result<Vec<u16>> {
        if b.is_empty() {
            return if no == 0 { Ok(Vec::new()) } else { exr_bad("empty PIZ data") };
        }
        let (im, imax, nbits) = (le32(b, 0)? as usize, le32(b, 4)? as usize, le32(b, 12)? as usize);
        if im >= ENCSIZE || imax >= ENCSIZE || im > imax {
            return exr_bad("PIZ code range");
        }
        let mut code = vec![0u64; ENCSIZE];
        let mut r = Reader { b, at: 20, c: 0, lc: 0 };
        let mut i = im;
        while i <= imax {
            let l = r.bits(6)?;
            code[i] = l;
            if l == LONG_ZEROCODE_RUN || l >= SHORT_ZEROCODE_RUN {
                let run = if l == LONG_ZEROCODE_RUN { (r.bits(8)? + SHORTEST_LONG_RUN) as usize } else { (l - SHORT_ZEROCODE_RUN + 2) as usize };
                if i + run > imax + 1 {
                    return exr_bad("PIZ code table run");
                }
                code[i..i + run].fill(0);
                i += run;
            } else {
                i += 1;
            }
        }
        canonical(&mut code);
        let mut dec = vec![Dec::default(); DECSIZE];
        for (sym, &e) in code.iter().enumerate().take(imax + 1).skip(im) {
            let (c, l) = (e >> 6, (e & 63) as i32);
            if l > 0 && c >> l != 0 {
                return exr_bad("PIZ code table entry");
            }
            if l > DECBITS {
                let d = &mut dec[(c >> (l - DECBITS)) as usize];
                if d.len != 0 {
                    return exr_bad("PIZ code table clash");
                }
                d.lit += 1;
                d.long.push(sym as u32);
            } else if l > 0 {
                let first = (c << (DECBITS - l)) as usize;
                for d in &mut dec[first..first + (1usize << (DECBITS - l))] {
                    if d.len != 0 || !d.long.is_empty() {
                        return exr_bad("PIZ code table clash");
                    }
                    d.len = l;
                    d.lit = sym as u32;
                }
            }
        }
        let start = r.at;
        let end = start + nbits.div_ceil(8);
        if end > b.len() {
            return exr_bad("PIZ bit count past the end");
        }
        let rlc = imax as u32;
        let mut r = Reader { b: &b[..end], at: start, c: 0, lc: 0 };
        let mut out = Vec::with_capacity(no);
        while r.at < end {
            r.byte()?;
            while r.lc >= DECBITS {
                let d = &dec[((r.c >> (r.lc - DECBITS)) & DECMASK) as usize];
                if d.len != 0 {
                    r.lc -= d.len;
                    emit(d.lit, rlc, &mut r, &mut out, no)?;
                } else {
                    if d.long.is_empty() {
                        return exr_bad("PIZ unknown code");
                    }
                    let mut found = false;
                    for &sym in &d.long {
                        let l = (code[sym as usize] & 63) as i32;
                        while r.lc < l && r.at < end {
                            r.byte()?;
                        }
                        if r.lc >= l && code[sym as usize] >> 6 == ((r.c >> (r.lc - l)) & ((1u64 << l) - 1)) {
                            r.lc -= l;
                            emit(sym, rlc, &mut r, &mut out, no)?;
                            found = true;
                            break;
                        }
                    }
                    if !found {
                        return exr_bad("PIZ unknown long code");
                    }
                }
            }
        }
        let skip = ((8 - nbits as i64).rem_euclid(8)) as i32;
        r.c >>= skip;
        r.lc -= skip;
        while r.lc > 0 {
            let d = &dec[((r.c << (DECBITS - r.lc)) & DECMASK) as usize];
            if d.len == 0 || d.len > r.lc {
                return exr_bad("PIZ trailing code");
            }
            r.lc -= d.len;
            emit(d.lit, rlc, &mut r, &mut out, no)?;
        }
        if out.len() != no {
            return exr_bad("PIZ data shorter than declared");
        }
        Ok(out)
    }

    fn wdec14(l: u16, h: u16) -> (u16, u16) {
        let (ls, hi) = (l as i16 as i32, h as i16 as i32);
        let ai = ls + (hi & 1) + (hi >> 1);
        (ai as i16 as u16, (ai - hi) as i16 as u16)
    }

    fn wdec16(l: u16, h: u16) -> (u16, u16) {
        let (m, d) = (l as i32, h as i32);
        let b = (m - (d >> 1)) & 0xffff;
        let a = (d + b - 0x8000) & 0xffff;
        (a as u16, b as u16)
    }

    /// Inverse Haar wavelet of one component (OpenEXR `wav2Decode`), in place.
    fn wavelet(v: &mut [u16], base: usize, nx: usize, ox: usize, ny: usize, oy: usize, max: u16) {
        let dec = if max < (1 << 14) { wdec14 } else { wdec16 };
        let n = nx.min(ny);
        let mut p = 1usize;
        while p <= n {
            p <<= 1;
        }
        p >>= 1;
        let mut p2 = p;
        p >>= 1;
        while p >= 1 {
            let (oy1, oy2, ox1, ox2) = (oy * p, oy * p2, ox * p, ox * p2);
            let ey = base + oy * (ny - p2);
            let mut py = base;
            while py <= ey {
                let ex = py + ox * (nx - p2);
                let mut px = py;
                while px <= ex {
                    let (p01, p10) = (px + ox1, px + oy1);
                    let p11 = p10 + ox1;
                    let (i00, i10) = dec(v[px], v[p10]);
                    let (i01, i11) = dec(v[p01], v[p11]);
                    (v[px], v[p01]) = dec(i00, i01);
                    (v[p10], v[p11]) = dec(i10, i11);
                    px += ox2;
                }
                if nx & p != 0 {
                    let p10 = px + oy1;
                    let (i00, b) = dec(v[px], v[p10]);
                    v[p10] = b;
                    v[px] = i00;
                }
                py += oy2;
            }
            if ny & p != 0 {
                let ex = py + ox * (nx - p2);
                let mut px = py;
                while px <= ex {
                    let p01 = px + ox1;
                    let (i00, b) = dec(v[px], v[p01]);
                    v[p01] = b;
                    v[px] = i00;
                    px += ox2;
                }
            }
            p2 = p;
            p >>= 1;
        }
    }

    /// Decodes one PIZ chunk of `lines` scanlines `width` wide whose channels hold `halves[c]` 16-bit words per
    /// sample (1 half, 2 float or uint), into the uncompressed line layout.
    pub(super) fn decode(data: &[u8], width: usize, lines: usize, halves: &[usize]) -> Result<Vec<u8>> {
        if data.len() < 4 {
            return exr_bad("PIZ chunk cut short");
        }
        let (min_nz, max_nz) = (u16::from_le_bytes([data[0], data[1]]) as usize, u16::from_le_bytes([data[2], data[3]]) as usize);
        if max_nz >= 8192 {
            return exr_bad("PIZ bitmap range");
        }
        let mut bitmap = [0u8; 8192];
        let mut at = 4;
        if min_nz <= max_nz {
            let len = max_nz - min_nz + 1;
            let Some(s) = data.get(at..at + len) else { return exr_bad("PIZ bitmap cut short") };
            bitmap[min_nz..=max_nz].copy_from_slice(s);
            at += len;
        }
        let mut lut = vec![0u16; 1 << 16];
        let mut k = 0usize;
        for i in 0..(1usize << 16) {
            if i == 0 || bitmap[i >> 3] & (1 << (i & 7)) != 0 {
                lut[k] = i as u16;
                k += 1;
            }
        }
        let max_value = (k - 1) as u16;
        let length = le32(data, at)? as usize;
        at += 4;
        let Some(huf) = data.get(at..at + length) else { return exr_bad("PIZ Huffman data cut short") };
        let total: usize = halves.iter().map(|h| width * lines * h).sum();
        let mut v = huffman(huf, total)?;
        let mut starts = Vec::with_capacity(halves.len());
        let mut s = 0;
        for &h in halves {
            starts.push(s);
            for j in 0..h {
                wavelet(&mut v, s + j, width, h, lines, width * h, max_value);
            }
            s += width * lines * h;
        }
        for x in v.iter_mut() {
            *x = lut[*x as usize];
        }
        let mut out = Vec::with_capacity(total * 2);
        for y in 0..lines {
            for (c, &h) in halves.iter().enumerate() {
                let row = &v[starts[c] + y * width * h..starts[c] + (y + 1) * width * h];
                for w in row {
                    out.extend_from_slice(&w.to_le_bytes());
                }
            }
        }
        Ok(out)
    }
}
