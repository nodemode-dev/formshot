//! FormShot CPU path tracer, the specification engine: tiles on rayon, next-event estimation with MIS, environment importance sampling, procedural sky and studio, analytic lamps, shadow-catcher ground, thin lens, progressive framebuffer, develop and an a-trous denoiser.

mod camera;
mod clock;
mod denoise;
mod develop;
mod emissive;
mod env;
mod env_extras;
mod error;
mod film;
mod geometry;
mod hosek;
mod hosek_data;
mod integrator;
pub mod lamp_extras;
mod lights;
mod renderer;
mod sky;
pub mod spec;

pub use camera::PixelFilter;
pub use clock::{default_clock, Clock};
pub use denoise::{denoise, denoise_alpha, denoise_options, denoise_with, quality_of, FilmGuides, DEFAULT_QUALITY, NOISY_GUIDE_SAMPLES};
pub use develop::*;
pub use emissive::EmissiveTriangle;
pub use env::EnvImage;
pub use env_extras::{equirect_picture, paint_pins, pin_reach, PaintedTable, PIN_PAINT_FLOOR, PIN_PAINT_GRID};
pub use error::{RenderError, Result};
pub use film::{
    instance_rect, relative_error, AdaptiveSettings, Framebuffer, PixelMean, PixelRect, PixelSums, ADAPTIVE_LUM_FLOOR, NO_INSTANCE, TILE,
};
pub use geometry::{surface_inputs, surface_optics};
pub use hosek::{sun_limb, PhysicalSky, SUN_LIMB};
pub use integrator::IntegratorSettings;
pub use renderer::{scaled_size, Execution, PassReport, Renderer, Stats, MIN_RESOLUTION_SCALE, STUDIO_PATH};
