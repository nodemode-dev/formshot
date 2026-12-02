//! FormShot CPU path tracer, the specification engine: tiles on rayon, next-event estimation with MIS, environment importance sampling, procedural sky and studio, analytic lamps, shadow-catcher ground, thin lens, progressive framebuffer, develop and an a-trous denoiser.

mod camera;
mod clock;
mod denoise;
mod develop;
mod emissive;
mod env;
mod error;
mod film;
mod geometry;
mod integrator;
mod lights;
mod renderer;
mod sky;
pub mod spec;

pub use camera::PixelFilter;
pub use clock::{default_clock, Clock};
pub use denoise::{denoise, denoise_with};
pub use develop::{aces_fitted, agx, develop, display, pbr_neutral, upscale, Image, Upscale};
pub use emissive::EmissiveTriangle;
pub use env::EnvImage;
pub use error::{RenderError, Result};
pub use film::{
    instance_rect, relative_error, AdaptiveSettings, Framebuffer, PixelMean, PixelRect, PixelSums, ADAPTIVE_LUM_FLOOR, NO_INSTANCE, TILE,
};
pub use geometry::{surface_inputs, surface_optics};
pub use integrator::IntegratorSettings;
pub use renderer::{scaled_size, Execution, PassReport, Renderer, Stats, MIN_RESOLUTION_SCALE, STUDIO_PATH};
