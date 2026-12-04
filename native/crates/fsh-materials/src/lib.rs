//! FormShot surface shading: one layered physically based surface (fuzz over coat over a base mixing metal, dielectric specular, transmission and diffuse), with GGX, energy compensation and lobe selection.

mod bsdf;
mod fibre;
mod fibre_lobes;
mod scatter;
mod film;
mod fresnel;
mod ggx;
mod inputs;
mod interp;
mod lobes;
mod optics;
pub mod medium;
pub mod phase;
mod procedural;
pub mod program;
mod sample;
mod tables;
mod texture;

pub use bsdf::{Bsdf, BsdfSample, LobeFlags, ShadingFrame};
pub use fibre::{FibreBsdf, FibreInputs, FIBRE_IOR, FIBRE_SCALE_TILT};
pub use scatter::Scatter;
pub use inputs::SurfaceInputs;
pub use optics::{
    dispersion_channel, thin_film_conductor, thin_film_dielectric, Optics, ABBE_SPAN, CHANNEL_DISPERSION,
    CHANNEL_WAVELENGTHS,
};
pub use interp::{fold, HitContext, Shaded};
pub use procedural::{procedural, ProcKind, ProcOutput};
pub use sample::wrap_index;
pub use texture::{srgb8_table, ColourSpace, NoTextures, TextureImage, TextureLevel, TextureSampler, TextureSet, Texels};
pub use program::{DecodeError, Field, Filter, Instr, Op, Output, Program, Wrap, MAX_UV_SETS, REGISTERS};
pub use tables::{energy_tables, warm_up, EnergyTables};
