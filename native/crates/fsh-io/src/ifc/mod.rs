//! IFC building models in the ISO 10303-21 text form (0.12.0): storeys as groups, tessellated and extruded
//! geometry, mapped items as instances, surface styles as materials, property sets as metadata.

use crate::error::{IoError, Result};
use crate::{RawScene, Watch};

/// True when the bytes are an ISO 10303-21 file whose header names an IFC schema.
pub fn is_ifc(bytes: &[u8]) -> bool {
    let head = &bytes[..bytes.len().min(8192)];
    let start = head.iter().position(|b| !b.is_ascii_whitespace()).map(|i| &head[i..]).unwrap_or(&[]);
    start.starts_with(b"ISO-10303-21;") && head.windows(13).any(|w| w.eq_ignore_ascii_case(b"FILE_SCHEMA(("))
        && head.windows(4).any(|w| w.eq_ignore_ascii_case(b"'IFC"))
}

/// Reads an IFC file.
pub fn read_ifc(_bytes: &[u8], _name: &str, _watch: &Watch) -> Result<RawScene> {
    Err(IoError::Unsupported("the IFC reader arrives in 0.12.0".into()))
}
