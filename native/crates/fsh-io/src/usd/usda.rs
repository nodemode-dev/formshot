//! The usda text form: writing a stage and parsing one (0.12.0).

#[path = "usda_parse.rs"]
mod parse;
#[path = "usda_write.rs"]
mod emit;

use super::Stage;
use crate::error::Result;

/// Layer metadata key under which [`read`] leaves its warnings (a `string[]`); the writer never writes it and the
/// importer moves it into the raw scene's warnings.
pub const READ_NOTES: &str = "formshot:readNotes";

/// Writes a stage as usda text: deterministic, shortest round-trip numbers, escaped strings, four-space indents.
pub fn write(stage: &Stage) -> String {
    emit::write(stage)
}

/// Parses usda text into a stage; what FormShot does not use is skipped, with one note per kind of thing under the
/// [`READ_NOTES`] layer metadata key.
pub fn read(text: &str) -> Result<Stage> {
    parse::read(text)
}

/// True for a valid USD identifier (`[A-Za-z_][A-Za-z0-9_]*`).
pub fn is_identifier(s: &str) -> bool {
    let mut chars = s.chars();
    matches!(chars.next(), Some(c) if c.is_ascii_alphabetic() || c == '_') && chars.all(|c| c.is_ascii_alphanumeric() || c == '_')
}
