use fsh_core::{Rgb, Vec3};
use fsh_scene::{ImageStyle, PassClass, PassKind, Passes, RenderSnapshot};

use crate::develop::{develop, Image};

/// Tile edge in pixels.
pub const TILE: usize = 16;

/// Running sums of one pixel.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct PixelSums {
    /// Sum of radiance (ACEScg, premultiplied by coverage when the background is transparent).
    pub radiance: Rgb,
    /// Sum of coverage (product and catcher shadow or reflection).
    pub alpha: f32,
    /// Sum of squared radiance luminance, for variance.
    pub lum_sq: f32,
    /// Sum of first-hit albedo.
    pub albedo: Rgb,
    /// Sum of first-hit shading normal.
    pub normal: Vec3,
    /// Sum of first-hit camera distance (0 where nothing was hit).
    pub depth: f32,
    /// Samples that hit a surface or the catcher.
    pub hits: u32,
    /// Samples taken.
    pub count: u32,
    /// Adaptive sampling has stopped this pixel (always false with adaptive sampling off).
    pub retired: bool,
    /// Snapshot instance index first hit by the pixel-centre pinhole ray, `NO_INSTANCE` for none; valid once `count > 0`.
    pub instance: u32,
}

/// Instance id of a pixel whose centre ray hits nothing (or the shadow catcher), or that has no samples yet.
pub const NO_INSTANCE: u32 = u32::MAX;

/// A half-open pixel rectangle `[x0, x1) x [y0, y1)`, row 0 at the top.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct PixelRect {
    /// Left column.
    pub x0: u32,
    /// Top row.
    pub y0: u32,
    /// One past the right column.
    pub x1: u32,
    /// One past the bottom row.
    pub y1: u32,
}

impl PixelRect {
    /// True when it covers no pixel.
    pub fn is_empty(&self) -> bool {
        self.x1 <= self.x0 || self.y1 <= self.y0
    }

    /// Grown by `margin` pixels on every side and clipped to `width` x `height`.
    pub fn padded(&self, margin: u32, width: u32, height: u32) -> Self {
        Self {
            x0: self.x0.saturating_sub(margin),
            y0: self.y0.saturating_sub(margin),
            x1: self.x1.saturating_add(margin).min(width),
            y1: self.y1.saturating_add(margin).min(height),
        }
    }
}

/// Bounding rectangle of the pixels in a row-major first-hit id buffer of `width` columns whose id is in `instances`.
pub fn instance_rect(ids: &[u32], width: u32, instances: &[u32]) -> Option<PixelRect> {
    let w = width as usize;
    if w == 0 {
        return None;
    }
    let mut r: Option<PixelRect> = None;
    for (i, id) in ids.iter().enumerate() {
        if *id == NO_INSTANCE || !instances.contains(id) {
            continue;
        }
        let (x, y) = ((i % w) as u32, (i / w) as u32);
        r = Some(match r {
            None => PixelRect { x0: x, y0: y, x1: x + 1, y1: y + 1 },
            Some(q) => PixelRect { x0: q.x0.min(x), y0: q.y0.min(y), x1: q.x1.max(x + 1), y1: q.y1.max(y + 1) },
        });
    }
    r
}

/// Adaptive sampling controls; off by default so parity renders sample every pixel equally.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct AdaptiveSettings {
    /// Turns adaptive sampling on.
    pub enabled: bool,
    /// Relative error under which a pixel retires.
    pub threshold: f32,
    /// Samples every pixel takes before it may retire.
    pub warmup: u32,
    /// A retired pixel revives when an 8-neighbour's error exceeds `revive * threshold`.
    pub revive: f32,
    /// Luminance floor in the error's denominator (scene-linear), so near-black pixels are not chased.
    pub lum_floor: f32,
}

impl Default for AdaptiveSettings {
    fn default() -> Self {
        Self { enabled: false, threshold: 0.02, warmup: 16, revive: 4.0, lum_floor: ADAPTIVE_LUM_FLOOR }
    }
}

/// Default luminance floor of the relative error.
pub const ADAPTIVE_LUM_FLOOR: f32 = 1.0e-3;

/// Relative error of a pixel's mean: standard error of the mean luminance over max(mean luminance, `floor`).
pub fn relative_error(p: &PixelSums, floor: f32) -> f32 {
    if p.count < 2 {
        return f32::INFINITY;
    }
    let n = p.count as f32;
    let l = (p.radiance / n).luminance();
    let var = ((p.lum_sq / n - l * l).max(0.0)) / n;
    let e = var.sqrt() / l.max(floor.max(1.0e-6));
    if e.is_finite() {
        e
    } else {
        f32::INFINITY
    }
}

/// Per-pixel running sums stored tile by tile, so each tile owns one contiguous slice.
#[derive(Clone, Debug)]
pub struct Framebuffer {
    width: usize,
    height: usize,
    tiles_x: usize,
    tiles_y: usize,
    pixels: Vec<PixelSums>,
    layout: PassLayout,
    extra: Vec<f32>,
}

/// Means of one pixel.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct PixelMean {
    /// Mean radiance.
    pub radiance: Rgb,
    /// Mean coverage.
    pub alpha: f32,
    /// Variance of the mean luminance (sample variance over the count).
    pub variance: f32,
    /// Mean albedo over hit samples.
    pub albedo: Rgb,
    /// Mean normal over hit samples, normalised.
    pub normal: Vec3,
    /// Mean depth over hit samples (0 for none).
    pub depth: f32,
    /// Fraction of samples that hit something.
    pub hit_fraction: f32,
    /// Samples taken.
    pub count: u32,
}

impl Framebuffer {
    /// Zeroed buffer.
    pub fn new(width: u32, height: u32) -> Self {
        let (w, h) = (width as usize, height as usize);
        let tiles_x = w.div_ceil(TILE);
        let tiles_y = h.div_ceil(TILE);
        Self {
            width: w,
            height: h,
            tiles_x,
            tiles_y,
            pixels: vec![PixelSums::default(); tiles_x * tiles_y * TILE * TILE],
            layout: PassLayout::default(),
            extra: Vec::new(),
        }
    }

    /// Zeroed buffer holding the pass sums of `layout` beside the beauty.
    pub fn with_passes(width: u32, height: u32, layout: PassLayout) -> Self {
        let mut f = Self::new(width, height);
        f.set_layout(layout);
        f
    }

    /// Replaces the pass layout; the pass sums are cleared (the beauty sums are kept).
    pub fn set_layout(&mut self, layout: PassLayout) {
        self.layout = layout;
        self.extra = vec![0.0; self.pixels.len() * layout.stride];
    }

    /// Pass layout in force (empty for the beauty alone).
    pub fn layout(&self) -> &PassLayout {
        &self.layout
    }

    pub(crate) fn split_mut(&mut self) -> (&mut [PixelSums], &mut [f32], usize) {
        (&mut self.pixels, &mut self.extra, self.layout.stride)
    }

    /// Row-major copy of the pass sums, `layout().stride` floats per pixel.
    pub fn pass_sums(&self) -> Vec<f32> {
        let s = self.layout.stride;
        let mut out = Vec::with_capacity(self.width * self.height * s);
        for y in 0..self.height {
            for x in 0..self.width {
                let i = self.index(x, y) * s;
                out.extend_from_slice(&self.extra[i..i + s]);
            }
        }
        out
    }

    /// Row-major copy of the beauty sums.
    pub fn row_sums(&self) -> Vec<PixelSums> {
        let mut out = Vec::with_capacity(self.width * self.height);
        for y in 0..self.height {
            for x in 0..self.width {
                out.push(self.pixels[self.index(x, y)]);
            }
        }
        out
    }

    /// Every asked pass, resolved against the snapshot that was rendered.
    pub fn pass_buffers(&self, snapshot: &RenderSnapshot) -> Vec<PassBuffer> {
        if self.layout.is_empty() {
            return Vec::new();
        }
        self.resolve(&self.layout, snapshot)
    }

    /// The passes of `layout` (the film's stride) resolved straight from the tiled sums, without row-major copies.
    pub(crate) fn resolve(&self, layout: &PassLayout, snapshot: &RenderSnapshot) -> Vec<PassBuffer> {
        let w = self.width.max(1);
        let at = |i: usize| self.index(i % w, i / w);
        resolve_passes_mapped(layout, self.width as u32, self.height as u32, &self.pixels, &self.extra, snapshot, &at)
    }

    /// Width in pixels.
    pub fn width(&self) -> u32 {
        self.width as u32
    }

    /// Height in pixels.
    pub fn height(&self) -> u32 {
        self.height as u32
    }

    /// Clears every sum.
    pub fn clear(&mut self) {
        for p in self.pixels.iter_mut() {
            *p = PixelSums::default();
        }
        self.extra.fill(0.0);
    }

    /// Clears the sums inside `rect` (clipped to the image); every other pixel keeps its bits.
    pub fn clear_region(&mut self, rect: PixelRect) {
        let x1 = (rect.x1 as usize).min(self.width);
        let y1 = (rect.y1 as usize).min(self.height);
        for y in rect.y0 as usize..y1 {
            for x in rect.x0 as usize..x1 {
                let i = self.index(x, y);
                self.pixels[i] = PixelSums::default();
                let s = self.layout.stride;
                self.extra[i * s..(i + 1) * s].fill(0.0);
            }
        }
    }

    /// Row-major first-hit instance ids (`NO_INSTANCE` where nothing was hit or no sample was taken).
    pub fn instance_ids(&self) -> Vec<u32> {
        let mut out = Vec::with_capacity(self.width * self.height);
        for y in 0..self.height {
            for x in 0..self.width {
                let p = &self.pixels[self.index(x, y)];
                out.push(if p.count > 0 { p.instance } else { NO_INSTANCE });
            }
        }
        out
    }

    pub(crate) fn tiles_x(&self) -> usize {
        self.tiles_x
    }

    /// Number of 16 x 16 tiles.
    pub fn tile_count(&self) -> usize {
        self.tiles_x * self.tiles_y
    }

    pub(crate) fn pixels_mut(&mut self) -> &mut [PixelSums] {
        &mut self.pixels
    }

    fn index(&self, x: usize, y: usize) -> usize {
        ((y / TILE) * self.tiles_x + x / TILE) * TILE * TILE + (y % TILE) * TILE + x % TILE
    }

    /// Raw sums at (x, y), row 0 at the top.
    pub fn sums(&self, x: u32, y: u32) -> Option<&PixelSums> {
        if (x as usize) < self.width && (y as usize) < self.height {
            self.pixels.get(self.index(x as usize, y as usize))
        } else {
            None
        }
    }

    /// Means at (x, y).
    pub fn mean(&self, x: u32, y: u32) -> PixelMean {
        self.sums(x, y).map(mean_of).unwrap_or_default()
    }

    /// Smallest per-pixel sample count.
    pub fn min_samples(&self) -> u32 {
        let mut m = u32::MAX;
        for y in 0..self.height {
            for x in 0..self.width {
                m = m.min(self.pixels[self.index(x, y)].count);
            }
        }
        if m == u32::MAX {
            0
        } else {
            m
        }
    }

    /// Re-decides which pixels retire, from the sums alone, so the result depends on nothing but the buffer:
    /// a pixel past the warm-up retires when its relative error is under the threshold and no 8-neighbour past the
    /// warm-up has an error above `revive * threshold`; every other pixel is active. Returns the retired count.
    pub fn update_adaptive(&mut self, a: &AdaptiveSettings) -> usize {
        let (w, h) = (self.width, self.height);
        if !a.enabled {
            for p in self.pixels.iter_mut() {
                p.retired = false;
            }
            return 0;
        }
        let warm = a.warmup.max(2);
        let mut err = vec![0.0f32; w * h];
        for y in 0..h {
            for x in 0..w {
                let p = &self.pixels[self.index(x, y)];
                err[y * w + x] = if p.count >= warm { relative_error(p, a.lum_floor) } else { f32::NAN };
            }
        }
        let revive = a.threshold * a.revive;
        let mut retired = 0;
        for y in 0..h {
            for x in 0..w {
                let e = err[y * w + x];
                let mut keep = e.is_nan() || e >= a.threshold;
                if !keep {
                    'n: for dy in -1i64..=1 {
                        for dx in -1i64..=1 {
                            let (nx, ny) = (x as i64 + dx, y as i64 + dy);
                            let inside = (dx != 0 || dy != 0) && nx >= 0 && ny >= 0 && (nx as usize) < w && (ny as usize) < h;
                            if inside && err[ny as usize * w + nx as usize] > revive {
                                keep = true;
                                break 'n;
                            }
                        }
                    }
                }
                let i = self.index(x, y);
                self.pixels[i].retired = !keep;
                if !keep {
                    retired += 1;
                }
            }
        }
        retired
    }

    /// Smallest sample count among active pixels, or `None` when every pixel has retired.
    pub fn active_min_samples(&self) -> Option<u32> {
        let mut m: Option<u32> = None;
        for y in 0..self.height {
            for x in 0..self.width {
                let p = &self.pixels[self.index(x, y)];
                if !p.retired {
                    m = Some(m.map_or(p.count, |v| v.min(p.count)));
                }
            }
        }
        m
    }

    /// Largest per-pixel sample count.
    pub fn max_samples(&self) -> u32 {
        let mut m = 0;
        for y in 0..self.height {
            for x in 0..self.width {
                m = m.max(self.pixels[self.index(x, y)].count);
            }
        }
        m
    }

    /// Row-major means of every pixel.
    pub fn means(&self) -> Vec<PixelMean> {
        let mut out = Vec::with_capacity(self.width * self.height);
        for y in 0..self.height {
            for x in 0..self.width {
                out.push(mean_of(&self.pixels[self.index(x, y)]));
            }
        }
        out
    }
}

fn mean_of(p: &PixelSums) -> PixelMean {
    if p.count == 0 {
        return PixelMean::default();
    }
    let n = p.count as f32;
    let radiance = p.radiance / n;
    let l = radiance.luminance();
    let variance = ((p.lum_sq / n - l * l).max(0.0)) / n;
    let (albedo, normal, depth) = if p.hits > 0 {
        let k = p.hits as f32;
        (p.albedo / k, p.normal.normalize_or(Vec3::ZERO), p.depth / k)
    } else {
        (Rgb::BLACK, Vec3::ZERO, 0.0)
    };
    PixelMean { radiance, alpha: p.alpha / n, variance, albedo, normal, depth, hit_fraction: p.hits as f32 / n, count: p.count }
}

/// Floats of the light group: nine RGB sums in `PassKind::LIGHT` order, padded to a whole 4-float row.
pub const PASS_LIGHT_FLOATS: usize = 28;
/// Floats of the data group (offsets `PD_*`).
pub const PASS_DATA_FLOATS: usize = 16;
/// Floats of one Cryptomatte group: `CRYPTO_SLOTS` pairs of (index + 1, sample count).
pub const PASS_CRYPTO_FLOATS: usize = 16;
/// Accumulation slots per pixel of one Cryptomatte pass; a sample whose id finds no free slot is not counted.
pub const CRYPTO_SLOTS: usize = 8;
/// Ranks written per Cryptomatte pass (three RGBA layers of two id and coverage pairs).
pub const CRYPTO_RANKS: usize = 6;
/// Group bit of the light passes in `PassLayout::mask`.
pub const PASS_GROUP_LIGHT: u32 = 1;
/// Group bit of the data passes.
pub const PASS_GROUP_DATA: u32 = 2;
/// Group bit of the Cryptomatte object pass.
pub const PASS_GROUP_CRYPTO_OBJECT: u32 = 4;
/// Group bit of the Cryptomatte material pass.
pub const PASS_GROUP_CRYPTO_MATERIAL: u32 = 8;
/// Data group: sum of ambient occlusion.
pub const PD_AO: usize = 0;
/// Data group: sum of the shadow share.
pub const PD_SHADOW: usize = 1;
/// Data group: first-sample camera distance.
pub const PD_DEPTH: usize = 2;
/// Data group: first-sample specular roughness.
pub const PD_ROUGHNESS: usize = 3;
/// Data group: first-sample world position (3 floats).
pub const PD_POSITION: usize = 4;
/// Data group: first-sample snapshot instance index + 1 (0 for none).
pub const PD_INSTANCE: usize = 7;
/// Data group: first-sample vertex indices of the triangle hit (3 floats).
pub const PD_VERTS: usize = 8;
/// Data group: first-sample barycentrics of corners 1 and 2 (2 floats).
pub const PD_BARY: usize = 11;
/// First sampler dimension of the ambient occlusion direction (two dimensions, past every path dimension).
pub const AO_DIM: u32 = 65536;

const DATA_PASSES: [PassKind; 8] = [
    PassKind::Depth,
    PassKind::Position,
    PassKind::Roughness,
    PassKind::Uv,
    PassKind::ObjectId,
    PassKind::MaterialId,
    PassKind::Shadow,
    PassKind::AmbientOcclusion,
];

/// Where each group of pass sums sits among a pixel's floats; the GPU film uses the same layout in 4-float rows.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct PassLayout {
    /// Passes asked for.
    pub passes: Passes,
    /// `PASS_GROUP_*` bits of the groups present.
    pub mask: u32,
    /// Offset of the light group.
    pub light: usize,
    /// Offset of the data group.
    pub data: usize,
    /// Offset of the Cryptomatte object group.
    pub crypto_object: usize,
    /// Offset of the Cryptomatte material group.
    pub crypto_material: usize,
    /// Floats per pixel (a multiple of 4; 0 when every asked pass reads the beauty sums alone).
    pub stride: usize,
}

impl PassLayout {
    /// Layout for `passes`; groups in the order light, data, Cryptomatte object, Cryptomatte material.
    pub fn new(passes: Passes) -> Self {
        let mut l = Self { passes, ..Self::default() };
        let mut off = 0;
        if passes.any_of(PassClass::Light) {
            l.mask |= PASS_GROUP_LIGHT;
            l.light = off;
            off += PASS_LIGHT_FLOATS;
        }
        if DATA_PASSES.iter().any(|k| passes.contains(*k)) {
            l.mask |= PASS_GROUP_DATA;
            l.data = off;
            off += PASS_DATA_FLOATS;
        }
        if passes.contains(PassKind::CryptoObject) {
            l.mask |= PASS_GROUP_CRYPTO_OBJECT;
            l.crypto_object = off;
            off += PASS_CRYPTO_FLOATS;
        }
        if passes.contains(PassKind::CryptoMaterial) {
            l.mask |= PASS_GROUP_CRYPTO_MATERIAL;
            l.crypto_material = off;
            off += PASS_CRYPTO_FLOATS;
        }
        l.stride = off;
        l
    }

    /// True when no pass is asked for.
    pub fn is_empty(&self) -> bool {
        self.passes.is_empty()
    }

    /// True when the group bit is present.
    pub fn has(&self, group: u32) -> bool {
        self.mask & group != 0
    }
}

/// Cryptomatte metadata of one pass, for the `cryptomatte/<key>/` attributes of a file.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct CryptoMeta {
    /// Layer name ("CryptoObject" or "CryptoMaterial"); file layers are this plus 00, 01, 02.
    pub layer: String,
    /// First 7 hex digits of MurmurHash3_32 of the layer name.
    pub key: String,
    /// "MurmurHash3_32".
    pub hash: String,
    /// "uint32_to_float32".
    pub conversion: String,
    /// JSON object of names to the 8-hex-digit uint32 hash.
    pub manifest: String,
}

/// One resolved pass at film size.
#[derive(Clone, Debug, PartialEq)]
pub struct PassBuffer {
    /// Which pass.
    pub kind: PassKind,
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Channel names, `kind.channels()`.
    pub channels: &'static [&'static str],
    /// Row-major values, row 0 at the top, channels interleaved.
    pub data: Vec<f32>,
    /// Cryptomatte metadata (Cryptomatte passes only).
    pub crypto: Option<CryptoMeta>,
}

impl PassBuffer {
    /// The channel values of pixel (x, y); empty outside the buffer.
    pub fn at(&self, x: u32, y: u32) -> &[f32] {
        let c = self.channels.len();
        if x >= self.width || y >= self.height {
            return &[];
        }
        let i = (y as usize * self.width as usize + x as usize) * c;
        self.data.get(i..i + c).unwrap_or(&[])
    }
}

/// MurmurHash3 x86_32 (Austin Appleby's public-domain algorithm).
pub fn murmur3_32(bytes: &[u8], seed: u32) -> u32 {
    const C1: u32 = 0xcc9e_2d51;
    const C2: u32 = 0x1b87_3593;
    let mut h = seed;
    let (blocks, tail) = bytes.as_chunks::<4>();
    for c in blocks {
        let mut k = u32::from_le_bytes(*c);
        k = k.wrapping_mul(C1).rotate_left(15).wrapping_mul(C2);
        h ^= k;
        h = h.rotate_left(13).wrapping_mul(5).wrapping_add(0xe654_6b64);
    }
    if !tail.is_empty() {
        let mut k = 0u32;
        for (i, b) in tail.iter().enumerate() {
            k |= (*b as u32) << (8 * i);
        }
        h ^= k.wrapping_mul(C1).rotate_left(15).wrapping_mul(C2);
    }
    h ^= bytes.len() as u32;
    h ^= h >> 16;
    h = h.wrapping_mul(0x85eb_ca6b);
    h ^= h >> 13;
    h = h.wrapping_mul(0xc2b2_ae35);
    h ^ (h >> 16)
}

/// Cryptomatte hash of a name: MurmurHash3_32 of its UTF-8 bytes with seed 0.
pub fn crypto_hash(name: &str) -> u32 {
    murmur3_32(name.as_bytes(), 0)
}

/// Cryptomatte id of a hash: the exponent bits clamped to 1..254 so the value is a finite normal float.
pub fn crypto_id(hash: u32) -> f32 {
    let exp = ((hash >> 23) & 0xff).clamp(1, 254);
    f32::from_bits((hash & 0x807f_ffff) | (exp << 23))
}

fn json_string(s: &str, out: &mut String) {
    out.push('"');
    for ch in s.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
}

/// Cryptomatte metadata of `layer` over `names` (manifest sorted by name, each name once).
pub fn crypto_meta(layer: &str, names: &[String]) -> CryptoMeta {
    let mut sorted: Vec<&String> = names.iter().collect();
    sorted.sort();
    sorted.dedup();
    let mut manifest = String::from("{");
    for (i, n) in sorted.iter().enumerate() {
        if i > 0 {
            manifest.push(',');
        }
        json_string(n, &mut manifest);
        manifest.push_str(&format!(":\"{:08x}\"", crypto_hash(n)));
    }
    manifest.push('}');
    let key = format!("{:08x}", crypto_hash(layer));
    CryptoMeta {
        layer: layer.to_string(),
        key: key[..7].to_string(),
        hash: "MurmurHash3_32".into(),
        conversion: "uint32_to_float32".into(),
        manifest,
    }
}

fn crypto_names(kind: PassKind, snapshot: &RenderSnapshot) -> Vec<String> {
    if kind == PassKind::CryptoMaterial {
        return snapshot.materials.iter().map(|m| m.name.clone()).collect();
    }
    snapshot
        .instances
        .iter()
        .enumerate()
        .map(|(i, inst)| snapshot.part_names.get(i).cloned().unwrap_or_else(|| format!("part {}", inst.node.raw())))
        .collect()
}

fn lerp_uv(snapshot: &RenderSnapshot, inst: usize, verts: [usize; 3], b1: f32, b2: f32) -> [f32; 2] {
    let Some(mesh) = snapshot.instances.get(inst).and_then(|i| snapshot.meshes.get(i.mesh.index())) else { return [0.0; 2] };
    let Some(set) = mesh.uvs.first() else { return [0.0; 2] };
    let (Some(a), Some(b), Some(c)) = (set.get(verts[0]), set.get(verts[1]), set.get(verts[2])) else { return [0.0; 2] };
    let b0 = 1.0 - b1 - b2;
    [a.x * b0 + b.x * b1 + c.x * b2, a.y * b0 + b.y * b1 + c.y * b2]
}

/// Resolves row-major beauty sums and pass sums (`layout.stride` floats per pixel; instance indices already snapshot
/// indices) into one buffer per asked pass, in `PassKind::ALL` order. Both renderers read their passes through this.
pub fn resolve_passes(
    layout: &PassLayout,
    width: u32,
    height: u32,
    sums: &[PixelSums],
    extra: &[f32],
    snapshot: &RenderSnapshot,
) -> Vec<PassBuffer> {
    resolve_passes_mapped(layout, width, height, sums, extra, snapshot, &|i| i)
}

/// `resolve_passes` over sums stored in another order: `at(i)` is the storage index of row-major pixel `i`, so a
/// tiled film resolves without row-major copies of its sums.
pub(crate) fn resolve_passes_mapped(
    layout: &PassLayout,
    width: u32,
    height: u32,
    sums: &[PixelSums],
    extra: &[f32],
    snapshot: &RenderSnapshot,
    at: &dyn Fn(usize) -> usize,
) -> Vec<PassBuffer> {
    let n = width as usize * height as usize;
    let s = layout.stride;
    let ex = |i: usize, k: usize| extra.get(at(i) * s + k).copied().unwrap_or(0.0);
    let empty = PixelSums::default();
    let sum = |i: usize| sums.get(at(i)).unwrap_or(&empty);
    let first_instance = |i: usize| {
        let v = ex(i, layout.data + PD_INSTANCE);
        (v >= 1.0).then(|| v as usize - 1).filter(|k| *k < snapshot.instances.len())
    };
    let mut out = Vec::new();
    for kind in layout.passes.iter() {
        let channels = kind.channels();
        let c = channels.len();
        let mut data = vec![0.0f32; n * c];
        let mut crypto = None;
        if kind.class() == PassClass::Cryptomatte {
            let names = crypto_names(kind, snapshot);
            let hashes: Vec<u32> = names.iter().map(|nm| crypto_hash(nm)).collect();
            let base = if kind == PassKind::CryptoObject { layout.crypto_object } else { layout.crypto_material };
            let mut ranks: Vec<(u32, f32)> = Vec::with_capacity(CRYPTO_SLOTS);
            for i in 0..n {
                let p = sum(i);
                if p.count == 0 {
                    continue;
                }
                ranks.clear();
                for slot in 0..CRYPTO_SLOTS {
                    let id = ex(i, base + 2 * slot);
                    let w = ex(i, base + 2 * slot + 1);
                    if id < 1.0 || w <= 0.0 {
                        continue;
                    }
                    let Some(h) = hashes.get(id as usize - 1).copied() else { continue };
                    let cov = w / p.count as f32;
                    match ranks.iter_mut().find(|r| r.0 == h) {
                        Some(r) => r.1 += cov,
                        None => ranks.push((h, cov)),
                    }
                }
                ranks.sort_by(|a, b| b.1.total_cmp(&a.1).then(a.0.cmp(&b.0)));
                for (r, (h, cov)) in ranks.iter().take(CRYPTO_RANKS).enumerate() {
                    data[i * c + 2 * r] = crypto_id(*h);
                    data[i * c + 2 * r + 1] = *cov;
                }
            }
            let layer = if kind == PassKind::CryptoObject { "CryptoObject" } else { "CryptoMaterial" };
            crypto = Some(crypto_meta(layer, &names));
        } else {
            for i in 0..n {
                let p = sum(i);
                let o = &mut data[i * c..(i + 1) * c];
                let cnt = p.count as f32;
                let mean = |v: f32| if p.count > 0 { v / cnt } else { 0.0 };
                match kind {
                    k if k.class() == PassClass::Light => {
                        let b = layout.light + 3 * k.index();
                        for (j, v) in o.iter_mut().enumerate() {
                            *v = mean(ex(i, b + j));
                        }
                    }
                    PassKind::Depth => o[0] = ex(i, layout.data + PD_DEPTH),
                    PassKind::Normal => {
                        let nv = if p.hits > 0 { p.normal.normalize_or(Vec3::ZERO) } else { Vec3::ZERO };
                        o.copy_from_slice(&[nv.x, nv.y, nv.z]);
                    }
                    PassKind::Position => {
                        for (j, v) in o.iter_mut().enumerate() {
                            *v = ex(i, layout.data + PD_POSITION + j);
                        }
                    }
                    PassKind::Albedo => {
                        let a = if p.hits > 0 { p.albedo / p.hits as f32 } else { Rgb::BLACK };
                        o.copy_from_slice(&[a.r, a.g, a.b]);
                    }
                    PassKind::Roughness => o[0] = ex(i, layout.data + PD_ROUGHNESS),
                    PassKind::Uv => {
                        if let Some(k) = first_instance(i) {
                            let d = layout.data;
                            let verts = [ex(i, d + PD_VERTS) as usize, ex(i, d + PD_VERTS + 1) as usize, ex(i, d + PD_VERTS + 2) as usize];
                            o.copy_from_slice(&lerp_uv(snapshot, k, verts, ex(i, d + PD_BARY), ex(i, d + PD_BARY + 1)));
                        }
                    }
                    PassKind::ObjectId => o[0] = first_instance(i).map_or(0.0, |k| snapshot.instances[k].node.raw() as f32),
                    PassKind::MaterialId => {
                        o[0] = first_instance(i)
                            .and_then(|k| snapshot.materials.get(snapshot.instances[k].material.index()))
                            .map_or(0.0, |m| m.key.raw() as f32)
                    }
                    PassKind::Alpha => o[0] = mean(p.alpha),
                    PassKind::SampleCount => o[0] = cnt,
                    PassKind::Shadow => o[0] = mean(ex(i, layout.data + PD_SHADOW)),
                    PassKind::AmbientOcclusion => o[0] = mean(ex(i, layout.data + PD_AO)),
                    _ => {}
                }
            }
        }
        out.push(PassBuffer { kind, width, height, channels, data, crypto });
    }
    out
}

fn hash_colour(h: u32) -> [f32; 3] {
    let h = fsh_core::sampler::hash_u32(h);
    let f = |s: u32| 0.2 + 0.8 * ((h >> s) & 0xff) as f32 / 255.0;
    [f(0), f(8), f(16)]
}

/// Develops a pass for viewing at its own size: light passes through the beauty's develop step with `style` (opaque);
/// data, id and Cryptomatte passes through a fixed preview mapping.
pub fn develop_pass(buf: &PassBuffer, style: &ImageStyle) -> Image {
    let (w, h) = (buf.width, buf.height);
    let n = w as usize * h as usize;
    let c = buf.channels.len();
    if buf.kind.class() == PassClass::Light {
        let rad: Vec<Rgb> = (0..n).map(|i| Rgb::new(buf.data[i * 3], buf.data[i * 3 + 1], buf.data[i * 3 + 2])).collect();
        return develop(&rad, &vec![1.0; n], w, h, style, false);
    }
    let px = |i: usize| &buf.data[i * c..(i + 1) * c];
    let near_max = |ks: &[usize]| {
        let mut v: Vec<f32> = (0..n).flat_map(|i| ks.iter().map(move |k| px(i)[*k].abs())).filter(|x| *x > 0.0 && x.is_finite()).collect();
        v.sort_by(f32::total_cmp);
        v.get(v.len().saturating_sub(1) * 9 / 10).copied().unwrap_or(1.0).max(1.0e-6)
    };
    let scale = match buf.kind {
        PassKind::Depth => near_max(&[0]),
        PassKind::Position => near_max(&[0, 1, 2]),
        PassKind::SampleCount => (0..n).map(|i| px(i)[0]).fold(0.0f32, f32::max).max(1.0e-6),
        _ => 1.0,
    };
    let mut linear = Vec::with_capacity(n * 4);
    let mut rgba8 = Vec::with_capacity(n * 4);
    for i in 0..n {
        let v = px(i);
        let rgb = match buf.kind {
            PassKind::Normal => [0.5 * v[0] + 0.5, 0.5 * v[1] + 0.5, 0.5 * v[2] + 0.5],
            PassKind::Position => [0.5 + 0.5 * v[0] / scale, 0.5 + 0.5 * v[1] / scale, 0.5 + 0.5 * v[2] / scale],
            PassKind::Albedo => [fsh_core::srgb_encode(v[0].clamp(0.0, 1.0)), fsh_core::srgb_encode(v[1].clamp(0.0, 1.0)), fsh_core::srgb_encode(v[2].clamp(0.0, 1.0))],
            PassKind::Depth => {
                let g = if v[0] > 0.0 { 1.0 - 0.9 * v[0] / scale } else { 0.0 };
                [g; 3]
            }
            PassKind::SampleCount => [v[0] / scale; 3],
            PassKind::Uv => [v[0].rem_euclid(1.0), v[1].rem_euclid(1.0), 0.0],
            PassKind::ObjectId | PassKind::MaterialId => {
                if v[0] > 0.0 {
                    hash_colour(v[0] as u32)
                } else {
                    [0.0; 3]
                }
            }
            PassKind::CryptoObject | PassKind::CryptoMaterial => {
                let mut acc = [0.0f32; 3];
                for r in 0..CRYPTO_RANKS {
                    let cov = v[2 * r + 1];
                    if cov > 0.0 {
                        let col = hash_colour(v[2 * r].to_bits());
                        for k in 0..3 {
                            acc[k] += col[k] * cov;
                        }
                    }
                }
                acc
            }
            _ => [v[0]; 3],
        };
        let rgb = [rgb[0].clamp(0.0, 1.0), rgb[1].clamp(0.0, 1.0), rgb[2].clamp(0.0, 1.0)];
        linear.extend_from_slice(&[rgb[0], rgb[1], rgb[2], 1.0]);
        rgba8.extend_from_slice(&[(rgb[0] * 255.0 + 0.5) as u8, (rgb[1] * 255.0 + 0.5) as u8, (rgb[2] * 255.0 + 0.5) as u8, 255]);
    }
    Image { width: w, height: h, rgba8, linear }
}
