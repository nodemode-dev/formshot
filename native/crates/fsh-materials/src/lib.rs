//! FormShot surface shading: one layered physically based surface (fuzz over coat over a base mixing metal, dielectric specular, transmission and diffuse), with GGX, energy compensation and lobe selection.

mod bsdf;
mod fresnel;
mod ggx;
mod inputs;
mod lobes;
pub mod program;
mod tables;

pub use bsdf::{Bsdf, BsdfSample, LobeFlags, ShadingFrame};
pub use inputs::SurfaceInputs;
pub use program::{DecodeError, Field, Filter, Instr, Op, Output, Program, Wrap, MAX_UV_SETS, REGISTERS};
pub use tables::{energy_tables, warm_up, EnergyTables};
