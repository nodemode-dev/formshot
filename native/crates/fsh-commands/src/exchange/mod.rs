//! The document as an export scene for every model writer, and the baking of materials writers cannot carry as
//! mapped (0.12.0).

pub(crate) mod bake;
mod build;

#[allow(unused_imports)]
pub(crate) use build::{build_scene, BuildOptions};
