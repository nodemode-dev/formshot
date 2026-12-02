//! FormShot surface shading: one layered physically based surface (fuzz over coat over a base mixing metal, dielectric specular, transmission and diffuse), with GGX, energy compensation and lobe selection.

mod bsdf;
mod fresnel;
mod ggx;
mod inputs;
mod lobes;
mod tables;

pub use bsdf::{Bsdf, BsdfSample, LobeFlags, ShadingFrame};
pub use inputs::SurfaceInputs;
pub use tables::{energy_tables, warm_up, EnergyTables};
