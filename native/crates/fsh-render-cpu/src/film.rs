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
    /// Adaptive sampling has stopped this pixel (always false with adaptive sampling off).
    pub retired: bool,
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
                            if (dx != 0 || dy != 0) && nx >= 0 && ny >= 0 && (nx as usize) < w && (ny as usize) < h {
                                if err[ny as usize * w + nx as usize] > revive {
                                    keep = true;
                                    break 'n;
                                }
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
