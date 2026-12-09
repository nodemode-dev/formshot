//! FormShot CPU path tracer, the specification engine: tiles on rayon, next-event estimation with MIS, environment importance sampling, procedural sky and studio, analytic lamps, shadow-catcher ground, thin lens, motion blur of moving parts and a moving camera (one shutter time per path), progressive framebuffer, develop and an a-trous denoiser.

mod camera;
mod caustics;
mod clock;
mod cutaway;
mod denoise;
mod develop;
pub mod edges;
mod emissive;
mod env;
mod env_extras;
mod error;
mod fibres;
mod film;
mod geometry;
mod hosek;
mod hosek_data;
mod integrator;
pub mod lamp_extras;
mod lights;
mod media;
mod motion;
mod renderer;
mod sky;
pub mod spec;
pub mod spectral;

pub use camera::PixelFilter;
pub use clock::{default_clock, Clock};
pub use cutaway::{cutaway_removes, cutaway_spans, is_closed};
pub use denoise::{denoise, denoise_alpha, denoise_options, denoise_with, quality_of, FilmGuides, DEFAULT_QUALITY, NOISY_GUIDE_SAMPLES};
pub use fsh_denoise::DenoiseOptions;
pub use develop::*;
pub use emissive::EmissiveTriangle;
pub use env::EnvImage;
pub use env_extras::{equirect_picture, paint_pins, pin_reach, PaintedTable, PIN_PAINT_FLOOR, PIN_PAINT_GRID};
pub use error::{RenderError, Result};
pub use film::{
    instance_rect, relative_error, AdaptiveSettings, Framebuffer, PixelMean, PixelRect, PixelSums, ADAPTIVE_LUM_FLOOR, NO_INSTANCE, TILE,
};
pub use film::{
    crypto_hash, crypto_id, crypto_meta, develop_pass, murmur3_32, resolve_passes, CryptoMeta, PassBuffer, PassLayout, AO_DIM,
    CRYPTO_RANKS, CRYPTO_SLOTS, PASS_CRYPTO_FLOATS, PASS_DATA_FLOATS, PASS_GROUP_CRYPTO_MATERIAL, PASS_GROUP_CRYPTO_OBJECT,
    PASS_GROUP_DATA, PASS_GROUP_LIGHT, PASS_LIGHT_FLOATS, PD_AO, PD_BARY, PD_DEPTH, PD_INSTANCE, PD_POSITION, PD_ROUGHNESS,
    PD_SHADOW, PD_VERTS,
};
pub use geometry::{surface_inputs, surface_optics};
pub use hosek::{sun_limb, PhysicalSky, SUN_LIMB};
pub use integrator::IntegratorSettings;
pub use renderer::{scaled_size, Execution, PassReport, Renderer, Stats, MIN_RESOLUTION_SCALE, STUDIO_PATH};
pub use sky::studio_radiance;
