//! FormShot's own edge-aware denoiser, guided by albedo and normal: the specification the graphics card's port matches.

mod alpha;
mod atrous;
mod exec;
mod params;
mod prepare;
mod refine;
mod variance;

use params::Params;
pub use prepare::FilmStats;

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

/// Denoises `input.colour`; returns a new picture of `width * height` pixels (the input is never touched).
pub fn denoise(input: &DenoiseInput, options: &DenoiseOptions) -> Vec<[f32; 3]> {
    denoise_with(input, &FilmStats::default(), options, true)
}

/// `denoise` with the film's own variance and depth when the caller has them, on rayon rows when `parallel`
/// (ignored on wasm32) or on the calling thread alone; the bytes are the same either way.
pub fn denoise_with(input: &DenoiseInput, film: &FilmStats, options: &DenoiseOptions, parallel: bool) -> Vec<[f32; 3]> {
    let n = input.width as usize * input.height as usize;
    let mut raw: Vec<[f32; 3]> = input.colour.iter().take(n).copied().collect();
    raw.resize(n, [0.0; 3]);
    let s = if options.strength.is_finite() { options.strength.clamp(0.0, 1.0) } else { 0.0 };
    if n == 0 || s <= 0.0 {
        return raw;
    }
    let params = Params::of(options.quality, input.width, input.height);
    let shaped = DenoiseInput { colour: &raw, ..*input };
    let p = prepare::planes(&shaped, film, input.guides_noisy, parallel);
    let mut light = prepare::demodulate(&raw, &p);
    prepare::clamp_fireflies(&mut light, &p, &params, parallel);
    let var = variance::initial(&light, film.variance, &p, &params, parallel);
    let mut buf: Vec<[f32; 4]> = light.iter().zip(&var).map(|(c, v)| [c[0], c[1], c[2], *v]).collect();
    for k in 0..params.levels {
        let v: Vec<f32> = buf.iter().map(|q| q[3]).collect();
        let g = variance::blur(&v, &p, parallel);
        buf = atrous::level(&p, &buf, &g, k, &params, parallel);
    }
    refine::residual(&p, &light, &var, &mut buf, &params, parallel);
    raw.iter()
        .enumerate()
        .map(|(i, r)| {
            if !p.surface[i] {
                return *r;
            }
            let d = p.demod[i];
            let b = buf[i];
            let c = [prepare::clean(r[0]), prepare::clean(r[1]), prepare::clean(r[2])];
            let f = [b[0] * d[0], b[1] * d[1], b[2] * d[2]];
            let o = [c[0] * (1.0 - s) + f[0] * s, c[1] * (1.0 - s) + f[1] * s, c[2] * (1.0 - s) + f[2] * s];
            if o[0].is_finite() && o[1].is_finite() && o[2].is_finite() {
                o
            } else {
                c
            }
        })
        .collect()
}

/// Denoises a coverage channel on its own, without guides; pixels at exactly 0 or 1 keep their value.
pub fn denoise_alpha(alpha: &[f32], width: u32, height: u32, options: &DenoiseOptions) -> Vec<f32> {
    alpha::filter(alpha, width, height, options, true)
}

/// `denoise_alpha` on rayon rows when `parallel` (ignored on wasm32) or on the calling thread; same bytes either way.
pub fn denoise_alpha_with(alpha: &[f32], width: u32, height: u32, options: &DenoiseOptions, parallel: bool) -> Vec<f32> {
    alpha::filter(alpha, width, height, options, parallel)
}
