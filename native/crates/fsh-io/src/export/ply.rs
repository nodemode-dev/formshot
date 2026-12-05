//! PLY, binary little endian or ASCII, in world space (0.12.0).

use super::ExportScene;
use crate::error::{IoError, Result};

/// PLY writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct PlyOptions {
    /// Write ASCII instead of binary.
    pub ascii: bool,
}

/// Writes the scene as one PLY file.
pub fn write_ply(_scene: &ExportScene, _opts: &PlyOptions) -> Result<Vec<u8>> {
    Err(IoError::Unsupported("the PLY writer arrives in 0.12.0".into()))
}
