//! Binary glTF 2.0 from an export scene, with the material extensions, texture transforms, variants, cameras and
//! lights (0.12.0).

use super::ExportScene;
use crate::error::{IoError, Result};

/// GLB writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct GlbOptions {
    /// Write each material's FormShot JSON into its extras, so FormShot can reopen it exactly.
    pub native: bool,
}

/// Writes the scene as a GLB file.
pub fn write_glb_scene(_scene: &ExportScene, _opts: &GlbOptions) -> Result<Vec<u8>> {
    Err(IoError::Unsupported("the GLB writer arrives in 0.12.0".into()))
}
