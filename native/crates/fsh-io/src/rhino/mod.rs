//! Rhino 3DM files, versions 5 to 8 (0.12.0): the layer tree, materials, mesh objects, the render meshes saved with
//! surfaces, and block instances, read by FormShot's own reader of the open archive format.

use crate::error::{IoError, Result};
use crate::{RawScene, Watch};

/// True when the bytes start like a 3DM archive.
pub fn is_3dm(bytes: &[u8]) -> bool {
    bytes.starts_with(b"3D Geometry File Format ")
}

/// Reads a 3DM file.
pub fn read_3dm(_bytes: &[u8], _name: &str, _watch: &Watch) -> Result<RawScene> {
    Err(IoError::Unsupported("the 3DM reader arrives in 0.12.0".into()))
}
