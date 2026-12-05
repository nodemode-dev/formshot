//! The usdc binary crate form: writing a stage and reading one (0.12.0).

use super::Stage;
use crate::error::{IoError, Result};

/// Writes a stage as a usdc crate file.
pub fn write(_stage: &Stage) -> Result<Vec<u8>> {
    Err(IoError::Unsupported("the usdc writer arrives in 0.12.0".into()))
}

/// Reads a usdc crate file into a stage.
pub fn read(_bytes: &[u8]) -> Result<Stage> {
    Err(IoError::Unsupported("the usdc reader arrives in 0.12.0".into()))
}
