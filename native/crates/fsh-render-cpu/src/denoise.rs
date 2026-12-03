use fsh_core::Rgb;
use fsh_denoise::{DenoiseInput, DenoiseOptions, FilmStats, Quality};

use crate::film::PixelMean;

/// Below this many samples per pixel the albedo and normal guides are prefiltered before use.
pub const NOISY_GUIDE_SAMPLES: u32 = 4;

/// The quality `denoise` and `denoise_with` use (callers that know viewport from final pass their own).
pub const DEFAULT_QUALITY: Quality = Quality::Balanced;

/// The film's means as the denoiser's planes: colour, albedo and normal scaled by the hit fraction (so background
/// samples count as no surface), variance and depth, and whether the guides are noisy.
pub struct FilmGuides {
    /// Mean radiance.
    pub colour: Vec<[f32; 3]>,
    /// Mean first-hit albedo times the hit fraction.
    pub albedo: Vec<[f32; 3]>,
    /// Mean first-hit normal times the hit fraction.
    pub normal: Vec<[f32; 3]>,
    /// Variance of the mean luminance.
    pub variance: Vec<f32>,
    /// Mean first-hit camera distance.
    pub depth: Vec<f32>,
    /// Coverage.
    pub alpha: Vec<f32>,
    /// Some sampled pixel has fewer than `NOISY_GUIDE_SAMPLES` samples.
    pub noisy: bool,
}

impl FilmGuides {
    /// Splits row-major means into planes.
    pub fn new(means: &[PixelMean]) -> Self {
        let n = means.len();
        let mut g = FilmGuides {
            colour: Vec::with_capacity(n),
            albedo: Vec::with_capacity(n),
            normal: Vec::with_capacity(n),
            variance: Vec::with_capacity(n),
            depth: Vec::with_capacity(n),
            alpha: Vec::with_capacity(n),
            noisy: false,
        };
        let mut least = u32::MAX;
        for m in means {
            let f = m.hit_fraction;
            g.colour.push([m.radiance.r, m.radiance.g, m.radiance.b]);
            g.albedo.push([m.albedo.r * f, m.albedo.g * f, m.albedo.b * f]);
            g.normal.push([m.normal.x * f, m.normal.y * f, m.normal.z * f]);
            g.variance.push(m.variance);
            g.depth.push(m.depth);
            g.alpha.push(m.alpha);
            if m.count > 0 {
                least = least.min(m.count);
            }
        }
        g.noisy = least < NOISY_GUIDE_SAMPLES;
        g
    }

    /// The shared denoiser input over these planes.
    pub fn input(&self, width: u32, height: u32) -> DenoiseInput<'_> {
        DenoiseInput {
            width,
            height,
            colour: &self.colour,
            albedo: Some(&self.albedo),
            normal: Some(&self.normal),
            alpha: Some(&self.alpha),
            guides_noisy: self.noisy,
        }
    }

    /// The film statistics fsh-denoise can use beyond the shared input.
    pub fn stats(&self) -> FilmStats<'_> {
        FilmStats { variance: Some(&self.variance), depth: Some(&self.depth) }
    }
}

/// Edge-aware denoise of the mean radiance at `DEFAULT_QUALITY`, guided by the film's albedo, normal, variance and
/// depth (fsh-denoise); returns a filtered copy blended by `strength`.
pub fn denoise(means: &[PixelMean], width: u32, height: u32, strength: f32) -> Vec<Rgb> {
    denoise_with(means, width, height, strength, true)
}

/// `denoise` on rayon rows when `parallel`, or on the calling thread alone; the result is the same.
pub fn denoise_with(means: &[PixelMean], width: u32, height: u32, strength: f32, parallel: bool) -> Vec<Rgb> {
    denoise_options(means, width, height, &DenoiseOptions { quality: DEFAULT_QUALITY, strength }, parallel)
}

/// `denoise_with` at a chosen quality: viewport develops pass the document's `quality_viewport`, stills its
/// `quality_final`.
pub fn denoise_options(means: &[PixelMean], width: u32, height: u32, options: &DenoiseOptions, parallel: bool) -> Vec<Rgb> {
    let n = width as usize * height as usize;
    if n == 0 || means.len() != n {
        return means.iter().map(|m| m.radiance).collect();
    }
    let g = FilmGuides::new(means);
    let out = fsh_denoise::denoise_with(&g.input(width, height), &g.stats(), options, parallel);
    out.iter().map(|c| Rgb::new(c[0], c[1], c[2])).collect()
}

/// The film's coverage denoised on its own (exact 0 and 1 kept), for transparent backgrounds.
pub fn denoise_alpha(means: &[PixelMean], width: u32, height: u32, options: &DenoiseOptions, parallel: bool) -> Vec<f32> {
    let alpha: Vec<f32> = means.iter().map(|m| m.alpha).collect();
    if means.len() != width as usize * height as usize {
        return alpha;
    }
    fsh_denoise::denoise_alpha_with(&alpha, width, height, options, parallel)
}

/// Converts the document's denoise quality to the filter's.
pub fn quality_of(q: fsh_scene::Quality) -> Quality {
    match q {
        fsh_scene::Quality::Fast => Quality::Fast,
        fsh_scene::Quality::Balanced => Quality::Balanced,
        fsh_scene::Quality::High => Quality::High,
    }
}
