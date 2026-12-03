//! The input and option types shared with fsh-denoise. They are defined here until fsh-denoise publishes them; then
//! this whole module becomes `pub use fsh_denoise::{DenoiseInput, DenoiseOptions, Quality};`.

/// A scene-linear picture to denoise, with optional guides and alpha, all row-major at `width` x `height`.
#[derive(Clone, Copy, Debug)]
pub struct DenoiseInput<'a> {
    pub width: u32,
    pub height: u32,
    pub colour: &'a [[f32; 3]],
    pub albedo: Option<&'a [[f32; 3]]>,
    pub normal: Option<&'a [[f32; 3]]>,
    pub alpha: Option<&'a [f32]>,
    pub guides_noisy: bool,
}

/// How much time the denoiser may spend.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Quality {
    Fast,
    Balanced,
    High,
}

/// Quality and the blend with the input (0 keeps the input, 1 is fully denoised).
#[derive(Clone, Copy, Debug)]
pub struct DenoiseOptions {
    pub quality: Quality,
    pub strength: f32,
}
