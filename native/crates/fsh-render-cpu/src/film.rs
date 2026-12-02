use fsh_core::{Rgb, Vec3};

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
}

/// Per-pixel running sums stored tile by tile, so each tile owns one contiguous slice.
#[derive(Clone, Debug)]
pub struct Framebuffer {
    width: usize,
    height: usize,
    tiles_x: usize,
    tiles_y: usize,
    pixels: Vec<PixelSums>,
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
        Self { width: w, height: h, tiles_x, tiles_y, pixels: vec![PixelSums::default(); tiles_x * tiles_y * TILE * TILE] }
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
