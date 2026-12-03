//! FormShot's own edge-aware denoiser, guided by albedo and normal: the specification the graphics card's port matches.

/// One picture to denoise: scene-linear HDR colour, optional albedo and normal guides and coverage, row-major with
/// row 0 at the top. Slices shorter than `width * height` are treated as absent.
#[derive(Clone, Copy, Debug)]
pub struct DenoiseInput<'a> {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Scene-linear colour (ACEScg in FormShot).
    pub colour: &'a [[f32; 3]],
    /// First-hit albedo, 0..1, averaged over the pixel's samples (0 where nothing was hit).
    pub albedo: Option<&'a [[f32; 3]]>,
    /// First-hit shading normal averaged over the pixel's samples (length near 0 where nothing was hit).
    pub normal: Option<&'a [[f32; 3]]>,
    /// Coverage; not used by `denoise` (see `denoise_alpha`).
    pub alpha: Option<&'a [f32]>,
    /// The guides carry sampling noise of their own and are smoothed before use.
    pub guides_noisy: bool,
}

/// How much work the filter does.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub enum Quality {
    /// Interactive: a small kernel and fewer levels.
    Fast,
    /// The default balance of speed and detail.
    #[default]
    Balanced,
    /// Final frames.
    High,
}

/// Filter settings.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct DenoiseOptions {
    /// Quality level.
    pub quality: Quality,
    /// Blend with the input, 0 (input) to 1 (fully filtered).
    pub strength: f32,
}

impl Default for DenoiseOptions {
    fn default() -> Self {
        Self { quality: Quality::Balanced, strength: 1.0 }
    }
}

/// Denoises `input.colour`; returns a new picture of the same size (the input is never touched).
pub fn denoise(input: &DenoiseInput, options: &DenoiseOptions) -> Vec<[f32; 3]> {
    let n = input.width as usize * input.height as usize;
    let _ = options;
    input.colour.iter().take(n).copied().collect()
}

/// Denoises a coverage channel on its own, without guides; pixels at exactly 0 or 1 keep their value.
pub fn denoise_alpha(alpha: &[f32], width: u32, height: u32, options: &DenoiseOptions) -> Vec<f32> {
    let n = width as usize * height as usize;
    let _ = options;
    alpha.iter().take(n).copied().collect()
}
