//! The usdc binary crate form: writing a stage (crate version 0.8.0) and reading one (0.4.0 to 0.10.0) (0.12.0).

mod ints;
mod lz4;
mod read;
mod types;
mod write;

use super::Stage;
use crate::error::Result;

/// Writes a stage as a usdc crate file.
pub fn write(stage: &Stage) -> Result<Vec<u8>> {
    write::write(stage)
}

/// Reads a usdc crate file into a stage.
pub fn read(bytes: &[u8]) -> Result<Stage> {
    read::read(bytes)
}
