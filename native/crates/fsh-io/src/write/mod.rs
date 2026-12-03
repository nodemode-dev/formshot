//! Image writers for finished renders: PNG, JPEG, TIFF, OpenEXR and PSD from one layered image (a beauty plus named
//! passes) with per-image metadata. Integer formats take display-referred values (0..1, already developed); OpenEXR
//! and 32-bit float TIFF take scene-linear values. Nothing here colour-manages: values are written as given.

mod exr;
mod jpeg;
mod piz;
mod png;
mod psd;
mod tiff;
mod zlib;

use crate::error::{IoError, Result};
use std::path::Path;

#[cfg(not(target_arch = "wasm32"))]
pub(crate) fn par_map<T: Sync, R: Send>(items: &[T], f: impl Fn(&T) -> R + Sync) -> Vec<R> {
    use std::sync::atomic::{AtomicUsize, Ordering};
    let threads = std::thread::available_parallelism().map_or(1, |n| n.get()).min(items.len());
    if threads <= 1 {
        return items.iter().map(&f).collect();
    }
    let next = AtomicUsize::new(0);
    let mut done: Vec<(usize, R)> = std::thread::scope(|s| {
        let workers: Vec<_> = (0..threads)
            .map(|_| {
                s.spawn(|| {
                    let mut mine = Vec::new();
                    loop {
                        let i = next.fetch_add(1, Ordering::Relaxed);
                        let Some(item) = items.get(i) else { break };
                        mine.push((i, f(item)));
                    }
                    mine
                })
            })
            .collect();
        workers.into_iter().flat_map(|w| w.join().unwrap_or_else(|e| std::panic::resume_unwind(e))).collect()
    });
    done.sort_unstable_by_key(|d| d.0);
    done.into_iter().map(|d| d.1).collect()
}

#[cfg(target_arch = "wasm32")]
pub(crate) fn par_map<T: Sync, R: Send>(items: &[T], f: impl Fn(&T) -> R + Sync) -> Vec<R> {
    items.iter().map(f).collect()
}

pub(crate) fn with_alpha(layer: &Layer, given: Alpha, want: Alpha) -> std::borrow::Cow<'_, [f32]> {
    let Some(a) = layer.channel("A") else { return std::borrow::Cow::Borrowed(&layer.data) };
    if given == want {
        return std::borrow::Cow::Borrowed(&layer.data);
    }
    let n = layer.channels.len();
    let mut out = layer.data.clone();
    for px in out.chunks_exact_mut(n) {
        let alpha = px[a];
        for (c, v) in px.iter_mut().enumerate() {
            if c != a {
                *v = match want {
                    Alpha::Premultiplied => *v * alpha,
                    Alpha::Straight if alpha > 0.0 => *v / alpha,
                    Alpha::Straight => 0.0,
                };
            }
        }
    }
    std::borrow::Cow::Owned(out)
}

pub(crate) struct ChannelMap {
    pub(crate) colour: Vec<Option<usize>>,
    pub(crate) alpha: Option<usize>,
}

impl ChannelMap {
    pub(crate) fn of(layer: &Layer, keep_alpha: bool) -> ChannelMap {
        let mut alpha = layer.channel("A");
        let mut colour: Vec<Option<usize>> = (0..layer.channels.len()).filter(|&i| Some(i) != alpha).take(3).map(Some).collect();
        if colour.is_empty() {
            colour.push(alpha.take());
        }
        if colour.len() == 2 {
            colour.push(None);
        }
        ChannelMap { colour, alpha: alpha.filter(|_| keep_alpha) }
    }

    pub(crate) fn all(&self) -> Vec<Option<usize>> {
        let mut v = self.colour.clone();
        if let Some(a) = self.alpha {
            v.push(Some(a));
        }
        v
    }

    pub(crate) fn grey(&self) -> bool {
        self.colour.len() == 1
    }
}

#[inline]
pub(crate) fn to_u8(v: f32) -> u8 {
    (v.clamp(0.0, 1.0) * 255.0 + 0.5) as u8
}

#[inline]
pub(crate) fn to_u8_dithered(v: f32, x: usize, y: usize, c: usize) -> u8 {
    let mut h = (x as u32).wrapping_mul(0x9E37_79B1) ^ (y as u32).wrapping_mul(0x85EB_CA77) ^ (c as u32).wrapping_mul(0xC2B2_AE3D);
    h ^= h >> 16;
    h = h.wrapping_mul(0x7FEB_352D);
    h ^= h >> 15;
    h = h.wrapping_mul(0x846C_A68B);
    h ^= h >> 16;
    let n = ((h & 0xffff) as f32 + (h >> 16) as f32) / 65536.0 - 1.0;
    let v = if v.is_nan() { 0.0 } else { v };
    (v.clamp(0.0, 1.0) * 255.0 + 0.5 + n).floor().clamp(0.0, 255.0) as u8
}

#[inline]
pub(crate) fn to_u16(v: f32) -> u16 {
    (v.clamp(0.0, 1.0) * 65535.0 + 0.5) as u16
}

/// One layer: named channels with f32 samples interleaved, row-major, top row first.
#[derive(Clone, Debug, PartialEq)]
pub struct Layer {
    /// Layer name; the EXR channel prefix, the PSD layer name and the TIFF page name. Unique within an image.
    pub name: String,
    /// Channel names in sample order, for example `["R", "G", "B", "A"]`, `["X", "Y", "Z"]` or `["Z"]`.
    pub channels: Vec<String>,
    /// `width * height * channels.len()` samples.
    pub data: Vec<f32>,
    /// Kept as 32-bit float in OpenEXR even when half is chosen (depth, position, ids).
    pub full_float: bool,
}

impl Layer {
    /// A layer from a name, channel names and interleaved samples.
    pub fn new(name: &str, channels: &[&str], data: Vec<f32>) -> Layer {
        Layer { name: name.to_string(), channels: channels.iter().map(|c| c.to_string()).collect(), data, full_float: false }
    }

    /// The same layer marked to stay 32-bit float in OpenEXR.
    pub fn full_float(mut self) -> Layer {
        self.full_float = true;
        self
    }

    /// Index of the channel named `name`.
    pub fn channel(&self, name: &str) -> Option<usize> {
        self.channels.iter().position(|c| c == name)
    }

    /// Splits interleaved samples whose channels are named `<group>.<channel>` into one layer per group, named
    /// `<prefix><group>`, in first-seen order; channels without a dot go to a layer named `prefix`. The Cryptomatte
    /// buffer (`00.R` .. `02.A`) with prefix `CryptoObject` gives `CryptoObject00` .. `CryptoObject02`, each R G B A.
    pub fn split_groups(prefix: &str, channels: &[&str], data: &[f32], full_float: bool) -> Vec<Layer> {
        let n = channels.len().max(1);
        let mut groups: Vec<(String, Vec<(String, usize)>)> = Vec::new();
        for (i, c) in channels.iter().enumerate() {
            let (g, ch) = c.rsplit_once('.').map_or(("", *c), |(g, ch)| (g, ch));
            let name = format!("{prefix}{g}");
            match groups.iter_mut().find(|e| e.0 == name) {
                Some(e) => e.1.push((ch.to_string(), i)),
                None => groups.push((name, vec![(ch.to_string(), i)])),
            }
        }
        groups
            .into_iter()
            .map(|(name, chans)| {
                let mut out = Vec::with_capacity(data.len() / n * chans.len());
                for px in data.chunks_exact(n) {
                    out.extend(chans.iter().map(|&(_, i)| px[i]));
                }
                Layer { name, channels: chans.into_iter().map(|c| c.0).collect(), data: out, full_float }
            })
            .collect()
    }
}

/// How alpha relates to colour in the samples.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Alpha {
    /// Colour not multiplied by alpha (unassociated).
    #[default]
    Straight,
    /// Colour multiplied by alpha (associated).
    Premultiplied,
}

/// CIE xy chromaticities of the red, green and blue primaries and the white point.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Chromaticities {
    /// Red, green, blue and white, each `[x, y]`.
    pub xy: [[f32; 2]; 4],
}

impl Chromaticities {
    /// ACEScg (AP1 primaries, ACES white), FormShot's scene-linear space.
    pub const ACES_CG: Chromaticities = Chromaticities { xy: [[0.713, 0.293], [0.165, 0.830], [0.128, 0.044], [0.32168, 0.33767]] };
    /// ITU-R BT.709 / sRGB primaries with D65 white.
    pub const REC709: Chromaticities = Chromaticities { xy: [[0.64, 0.33], [0.30, 0.60], [0.15, 0.06], [0.3127, 0.3290]] };
}

/// How the integer formats' values are encoded for display.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum DisplayEncoding {
    /// sRGB transfer and primaries (PNG writes an sRGB chunk).
    #[default]
    Srgb,
    /// A pure power law: `encoded = linear ^ (1 / gamma)` (PNG writes gAMA and cHRM).
    Gamma {
        /// Display gamma, for example 2.2.
        gamma: f32,
        /// Primaries and white.
        primaries: Chromaticities,
    },
    /// Not stated: no colour chunk is written.
    Unspecified,
}

/// Per-image metadata, written in each format's own place (PNG text chunks, JPEG COM, TIFF ImageDescription and
/// Software, OpenEXR string attributes, PSD XMP).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Metadata {
    /// Writing program and version, for example `FormShot 0.8.0`.
    pub software: Option<String>,
    /// Free text description.
    pub description: Option<String>,
    /// The display transform applied to the integer outputs (named; OpenEXR data is before it).
    pub display_transform: Option<String>,
    /// Camera name or summary.
    pub camera: Option<String>,
    /// Samples per pixel rendered.
    pub samples: Option<u32>,
    /// Further key and value pairs, in order.
    pub entries: Vec<(String, String)>,
    /// Encoding of the integer formats' values.
    pub display: DisplayEncoding,
    /// Primaries of the scene-linear formats (OpenEXR `chromaticities`, float TIFF tags); None writes none.
    pub scene_primaries: Option<Chromaticities>,
}

impl Metadata {
    /// Every item as `(key, value)` lines in a fixed order: Software, Description, Display transform, Camera,
    /// Samples, then `entries`.
    pub fn lines(&self) -> Vec<(String, String)> {
        let mut out = Vec::new();
        let mut put = |k: &str, v: &Option<String>| {
            if let Some(v) = v {
                out.push((k.to_string(), v.clone()));
            }
        };
        put("Software", &self.software);
        put("Description", &self.description);
        put("Display transform", &self.display_transform);
        put("Camera", &self.camera);
        if let Some(s) = self.samples {
            out.push(("Samples".to_string(), s.to_string()));
        }
        out.extend(self.entries.iter().cloned());
        out
    }

    /// `key: value` lines joined by newlines.
    pub fn text(&self) -> String {
        self.lines().iter().map(|(k, v)| format!("{k}: {v}")).collect::<Vec<_>>().join("\n")
    }
}

/// A finished render: a beauty layer, named passes and metadata, all the same size.
#[derive(Clone, Debug, PartialEq)]
pub struct LayeredImage {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// The beauty: normally `R`, `G`, `B` and optionally `A`; any 1 to 3 colour channels plus an optional `A` (a lone
    /// `A` is written as grey).
    pub beauty: Layer,
    /// Further layers, written as EXR layers, PSD layers or TIFF pages; ignored by PNG and JPEG.
    pub passes: Vec<Layer>,
    /// How alpha relates to colour in the beauty; passes are data and are written as given, `A` included.
    pub alpha: Alpha,
    /// Metadata.
    pub metadata: Metadata,
}

impl LayeredImage {
    /// An image with only a beauty layer (named `beauty`), straight alpha and empty metadata.
    pub fn new(width: u32, height: u32, channels: &[&str], data: Vec<f32>) -> LayeredImage {
        LayeredImage { width, height, beauty: Layer::new("beauty", channels, data), passes: Vec::new(), alpha: Alpha::Straight, metadata: Metadata::default() }
    }

    /// The image with one more pass.
    pub fn with_pass(mut self, pass: Layer) -> LayeredImage {
        self.passes.push(pass);
        self
    }

    /// Layer `index` (0 the beauty, 1.. the passes) as an image of its own, metadata kept, for one file per pass.
    pub fn layer_image(&self, index: usize) -> Option<LayeredImage> {
        let layer = if index == 0 { self.beauty.clone() } else { self.passes.get(index - 1)?.clone() };
        Some(LayeredImage { width: self.width, height: self.height, beauty: layer, passes: Vec::new(), alpha: self.alpha, metadata: self.metadata.clone() })
    }

    /// Every layer, the beauty first.
    pub fn layers(&self) -> impl Iterator<Item = &Layer> {
        std::iter::once(&self.beauty).chain(self.passes.iter())
    }

    /// Checks sizes, channel counts and names.
    pub fn check(&self) -> Result<()> {
        if self.width == 0 || self.height == 0 || self.width > i32::MAX as u32 || self.height > i32::MAX as u32 {
            return bad(format!("image size {}x{} is not allowed", self.width, self.height));
        }
        let px = self.width as u64 * self.height as u64;
        let mut names: Vec<&str> = Vec::new();
        for l in self.layers() {
            if l.name.is_empty() || l.name.len() > 200 || l.name.contains('\0') {
                return bad(format!("layer name \"{}\" is empty, too long or holds a NUL", l.name));
            }
            if names.contains(&l.name.as_str()) {
                return bad(format!("two layers are named \"{}\"", l.name));
            }
            names.push(&l.name);
            if l.channels.is_empty() || l.channels.len() > 64 {
                return bad(format!("layer \"{}\" has {} channels (1 to 64)", l.name, l.channels.len()));
            }
            for (i, c) in l.channels.iter().enumerate() {
                if c.is_empty() || c.len() > 50 || c.contains('\0') || c.contains('.') || l.channels[..i].contains(c) {
                    return bad(format!("layer \"{}\": channel \"{c}\" is empty, too long, repeated or holds a dot or NUL", l.name));
                }
            }
            if l.data.len() as u64 != px * l.channels.len() as u64 {
                return bad(format!("layer \"{}\" needs {} samples, has {}", l.name, px * l.channels.len() as u64, l.data.len()));
            }
        }
        let b = &self.beauty;
        if b.channels.len() > 4 {
            return bad(format!("the beauty \"{}\" has channels {:?}; 1 to 3 colour channels and an optional A are written", b.name, b.channels));
        }
        Ok(())
    }
}

fn bad<T>(msg: String) -> Result<T> {
    Err(IoError::InvalidData(msg))
}

/// Image file formats `fsh_io::write` writes.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Format {
    /// PNG, 8 or 16 bit.
    Png,
    /// JPEG baseline.
    Jpeg,
    /// TIFF, 8 or 16 bit unsigned or 32-bit float.
    Tiff,
    /// OpenEXR scanline, half or float.
    Exr,
    /// Photoshop document, 8 or 16 bit.
    Psd,
}

impl Format {
    /// Every format.
    pub const ALL: [Format; 5] = [Format::Png, Format::Jpeg, Format::Tiff, Format::Exr, Format::Psd];

    /// Lower-case extension.
    pub fn extension(self) -> &'static str {
        match self {
            Format::Png => "png",
            Format::Jpeg => "jpg",
            Format::Tiff => "tif",
            Format::Exr => "exr",
            Format::Psd => "psd",
        }
    }

    /// Format named by a file extension (png, jpg, jpeg, tif, tiff, exr, psd).
    pub fn from_extension(ext: &str) -> Option<Format> {
        Some(match ext.trim_start_matches('.').to_ascii_lowercase().as_str() {
            "png" => Format::Png,
            "jpg" | "jpeg" => Format::Jpeg,
            "tif" | "tiff" => Format::Tiff,
            "exr" => Format::Exr,
            "psd" => Format::Psd,
            _ => return None,
        })
    }

    /// Format named by a path's extension.
    pub fn from_path(path: &Path) -> Option<Format> {
        path.extension().and_then(|e| e.to_str()).and_then(Format::from_extension)
    }

    /// True when the format takes scene-linear values with these options (OpenEXR, float TIFF).
    pub fn scene_linear(options: &WriteOptions) -> bool {
        matches!(options, WriteOptions::Exr(_) | WriteOptions::Tiff(TiffOptions { sample: TiffSample::F32, .. }))
    }
}

/// Integer bit depth of PNG and PSD.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Depth {
    /// 8 bits per sample.
    #[default]
    Eight,
    /// 16 bits per sample.
    Sixteen,
}

/// Deflate effort for PNG and TIFF.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Effort {
    /// Fastest: greedy matching, one probe.
    #[default]
    Fast,
    /// Smaller files, slower: several probes per position.
    Small,
}

/// PNG options. The beauty only; passes are not written (write `layer_image` per pass).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct PngOptions {
    /// 8 or 16 bits per sample.
    pub depth: Depth,
    /// Drop the beauty's alpha channel.
    pub drop_alpha: bool,
    /// Compression effort.
    pub effort: Effort,
    /// At 8 bits, add deterministic triangular noise of one code value to colour before rounding (no banding).
    pub dither: bool,
}

/// JPEG chroma subsampling.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Subsampling {
    /// Chroma at half width and half height.
    #[default]
    S420,
    /// Full-resolution chroma.
    S444,
}

/// JPEG options. Alpha is composited over `matte` (display-referred) since JPEG has none.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct JpegOptions {
    /// Quality 1..100 (IJG scaling of the T.81 Annex K tables).
    pub quality: u8,
    /// Chroma subsampling.
    pub subsampling: Subsampling,
    /// Background under transparent pixels, display-referred RGB 0..1.
    pub matte: [f32; 3],
}

impl Default for JpegOptions {
    fn default() -> Self {
        JpegOptions { quality: 90, subsampling: Subsampling::S420, matte: [1.0, 1.0, 1.0] }
    }
}

/// TIFF sample type.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum TiffSample {
    /// 8-bit unsigned, display-referred.
    #[default]
    U8,
    /// 16-bit unsigned, display-referred.
    U16,
    /// 32-bit IEEE float, scene-linear.
    F32,
}

/// TIFF compression.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum TiffCompression {
    /// Uncompressed strips.
    None,
    /// Adobe Deflate (compression 8) with a predictor (horizontal for integers, floating point for float).
    #[default]
    Deflate,
}

/// TIFF options: little-endian, strips, chunky RGB or RGBA (or grey).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct TiffOptions {
    /// Sample type.
    pub sample: TiffSample,
    /// Compression.
    pub compression: TiffCompression,
    /// Alpha stored associated (ExtraSamples 1) or unassociated (ExtraSamples 2).
    pub alpha: Alpha,
    /// Write each pass as a further page (with PageName); otherwise only the beauty is written.
    pub pages: bool,
    /// Effort of the Deflate compression.
    pub effort: Effort,
    /// For `U8`, dither colour as `PngOptions::dither` does.
    pub dither: bool,
}

/// OpenEXR sample precision.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Precision {
    /// 16-bit half float.
    #[default]
    Half,
    /// 32-bit float.
    Float,
}

/// OpenEXR compression.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum ExrCompression {
    /// No compression.
    None,
    /// Zip, one scanline per block.
    Zips,
    /// Zip, 16 scanlines per block.
    #[default]
    Zip,
    /// PIZ wavelet, 32 scanlines per block.
    Piz,
}

/// OpenEXR options: scanline images, increasing Y.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ExrOptions {
    /// Precision of every layer not marked `full_float`.
    pub precision: Precision,
    /// Compression.
    pub compression: ExrCompression,
    /// One part per layer (named after it) instead of one part with `layer.channel` names.
    pub multipart: bool,
    /// Alpha of the written colour (OpenEXR convention: premultiplied).
    pub alpha: Alpha,
}

impl Default for ExrOptions {
    fn default() -> Self {
        ExrOptions { precision: Precision::Half, compression: ExrCompression::Zip, multipart: false, alpha: Alpha::Premultiplied }
    }
}

/// PSD compression of layer and composite channels.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum PsdCompression {
    /// Raw samples.
    Raw,
    /// PackBits run-length rows (FormVis's reader decodes these at 8 bits only).
    Rle,
    /// Layers as ZIP with prediction (what Photoshop writes at 16 bits); the composite stays PackBits.
    #[default]
    Zip,
}

/// PSD options: RGB, the beauty as a visible layer, each pass as a hidden layer above it, the beauty as the composite.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct PsdOptions {
    /// 8 or 16 bits per sample.
    pub depth: Depth,
    /// Compression.
    pub compression: PsdCompression,
    /// At 8 bits, dither colour (layers and composite) as `PngOptions::dither` does.
    pub dither: bool,
}

/// Options for one format; the variant chooses the format.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum WriteOptions {
    /// PNG.
    Png(PngOptions),
    /// JPEG.
    Jpeg(JpegOptions),
    /// TIFF.
    Tiff(TiffOptions),
    /// OpenEXR.
    Exr(ExrOptions),
    /// PSD.
    Psd(PsdOptions),
}

impl WriteOptions {
    /// The format these options write.
    pub fn format(&self) -> Format {
        match self {
            WriteOptions::Png(_) => Format::Png,
            WriteOptions::Jpeg(_) => Format::Jpeg,
            WriteOptions::Tiff(_) => Format::Tiff,
            WriteOptions::Exr(_) => Format::Exr,
            WriteOptions::Psd(_) => Format::Psd,
        }
    }

    /// True when one file of these options holds every pass (OpenEXR, PSD, TIFF with `pages`); otherwise only the
    /// beauty is written and each pass needs a file of its own (`LayeredImage::layer_image`).
    pub fn holds_passes(&self) -> bool {
        match self {
            WriteOptions::Exr(_) | WriteOptions::Psd(_) => true,
            WriteOptions::Tiff(t) => t.pages,
            WriteOptions::Png(_) | WriteOptions::Jpeg(_) => false,
        }
    }

    /// Default options of a format.
    pub fn default_for(format: Format) -> WriteOptions {
        match format {
            Format::Png => WriteOptions::Png(PngOptions::default()),
            Format::Jpeg => WriteOptions::Jpeg(JpegOptions::default()),
            Format::Tiff => WriteOptions::Tiff(TiffOptions::default()),
            Format::Exr => WriteOptions::Exr(ExrOptions::default()),
            Format::Psd => WriteOptions::Psd(PsdOptions::default()),
        }
    }
}

/// Encodes the image in the format of `options` and returns the file's bytes.
pub fn encode(image: &LayeredImage, options: &WriteOptions) -> Result<Vec<u8>> {
    image.check()?;
    match options {
        WriteOptions::Png(o) => png::encode(image, o),
        WriteOptions::Exr(o) => exr::encode(image, o),
        WriteOptions::Jpeg(o) => jpeg::encode(image, o),
        WriteOptions::Tiff(o) => tiff::encode(image, o),
        WriteOptions::Psd(o) => psd::encode(image, o),
    }
}

/// Encodes the image and writes it to `path` (the folder must exist). The bytes go to `<path>.part` first and are
/// renamed into place, so a reader never sees a half-written file under the final name.
pub fn write_file(path: &Path, image: &LayeredImage, options: &WriteOptions) -> Result<()> {
    let bytes = encode(image, options)?;
    let mut part = path.as_os_str().to_owned();
    part.push(".part");
    let part = std::path::PathBuf::from(part);
    if let Err(e) = std::fs::write(&part, &bytes).and_then(|_| std::fs::rename(&part, path)) {
        let _ = std::fs::remove_file(&part);
        return Err(e.into());
    }
    Ok(())
}
