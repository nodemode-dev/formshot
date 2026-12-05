//! A USD stage read into a raw scene: prims to groups and parts, primvars, preview surface and MaterialX materials
//! (0.12.0).

use super::Stage;
use crate::error::{IoError, Result};
use crate::{RawScene, Siblings, Watch};

/// Where texture files named by the stage are found.
pub enum Assets<'a> {
    /// Nowhere: textures are left out with a warning.
    None,
    /// Inside a USDZ package, as (path, bytes).
    Package(&'a [(String, Vec<u8>)]),
    /// In the layer's own folder.
    Folder(&'a Siblings),
}

/// Reads a stage into a raw scene.
pub fn raw_from_stage(_stage: &Stage, _name: &str, _assets: &Assets<'_>, _watch: &Watch) -> Result<RawScene> {
    Err(IoError::Unsupported("the USD reader arrives in 0.12.0".into()))
}
