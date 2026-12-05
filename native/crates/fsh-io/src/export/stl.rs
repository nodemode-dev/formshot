//! STL, binary or ASCII, in world space (0.12.0).

use super::ExportScene;
use crate::error::{IoError, Result};

/// STL writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct StlOptions {
    /// Write ASCII instead of binary.
    pub ascii: bool,
}

/// Writes the scene as one STL file.
pub fn write_stl(_scene: &ExportScene, _opts: &StlOptions) -> Result<Vec<u8>> {
    Err(IoError::Unsupported("the STL writer arrives in 0.12.0".into()))
}
