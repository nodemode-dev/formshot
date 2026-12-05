//! The usda text form: writing a stage and parsing one (0.12.0).

use super::Stage;
use crate::error::{IoError, Result};

/// Writes a stage as usda text.
pub fn write(_stage: &Stage) -> String {
    String::from("#usda 1.0\n")
}

/// Parses usda text into a stage.
pub fn read(_text: &str) -> Result<Stage> {
    Err(IoError::Unsupported("the usda reader arrives in 0.12.0".into()))
}
