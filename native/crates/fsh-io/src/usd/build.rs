//! An export scene as a USD stage: Xforms, Meshes, Materials with a preview surface and an OpenPBR MaterialX shader,
//! cameras and lights, and the AR conventions for USDZ (0.12.0).

use super::{Files, Stage};
use crate::error::{IoError, Result};
use crate::export::ExportScene;

/// USD writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct UsdOptions {
    /// AR conventions for USDZ: metres, Y up, the product standing on the ground centred at the origin, shared meshes
    /// as instanced prototypes, preview surface materials only.
    pub ar: bool,
}

/// Builds the stage; returns it and the texture files it names by relative path.
pub fn stage_from_export(_scene: &ExportScene, _opts: &UsdOptions) -> Result<(Stage, Files)> {
    Err(IoError::Unsupported("the USD writer arrives in 0.12.0".into()))
}
