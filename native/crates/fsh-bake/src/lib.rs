//! Material baking for export (0.12.0): a material's program evaluated at every texel of a part's UVs, or of an
//! atlas made for it, into base colour, opacity, roughness and metalness, emission, coat and normal pictures, with
//! uniform pictures collapsed to constants.

mod bake;
mod export;
mod layout;
mod raster;
mod surface;
mod world;

pub use bake::{bake, default_padding, BakeJob, BakeOptions, Baked, Group, MAX_SIZE, MIN_SIZE};
pub use export::bake_export;
pub use layout::{atlas, layout_tangents, own_layout, Layout, UvIssue};
pub use surface::{Placement, Surface};
pub use world::reads_world;
