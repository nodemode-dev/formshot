//! FormShot surface shading: one layered physically based surface (fuzz over coat over a base mixing metal, dielectric specular, transmission and diffuse), with GGX, energy compensation and lobe selection.

mod bsdf;
mod fresnel;
mod ggx;
mod inputs;
mod interp;
mod lobes;
mod procedural;
pub mod program;
mod sample;
mod tables;
mod texture;

pub use bsdf::{Bsdf, BsdfSample, LobeFlags, ShadingFrame};
pub use inputs::SurfaceInputs;
pub use interp::{fold, HitContext, Shaded};
pub use procedural::{procedural, ProcKind, ProcOutput};
pub use sample::wrap_index;
pub use texture::{srgb8_table, ColourSpace, NoTextures, TextureImage, TextureLevel, TextureSampler, TextureSet, Texels};
pub use program::{DecodeError, Field, Filter, Instr, Op, Output, Program, Wrap, MAX_UV_SETS, REGISTERS};
pub use tables::{energy_tables, warm_up, EnergyTables};
