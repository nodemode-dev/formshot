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
        c => return Err(IoError::Unsupported(format!("OpenEXR compression {c} (none, RLE, ZIPS and ZIP are read)"))),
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
    let (r, g, bl, a, y) = (find("R"), find("G"), find("B"), find("A"), find("Y"));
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
