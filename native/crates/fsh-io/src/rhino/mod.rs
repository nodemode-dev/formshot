//! Rhino 3DM files, versions 5 to 8 (0.12.0): the layer tree, materials, mesh objects, the render meshes saved with
//! surfaces, and block instances, read by FormShot's own reader of the open archive format.

mod archive;
mod geometry;
mod scene;
mod tables;

use crate::error::{IoError, Result};
use crate::{RawScene, Watch};

/// True when the bytes start like a 3DM archive.
pub fn is_3dm(bytes: &[u8]) -> bool {
    bytes.starts_with(b"3D Geometry File Format ")
}

/// Reads a 3DM file.
pub fn read_3dm(bytes: &[u8], name: &str, watch: &Watch) -> Result<RawScene> {
    if !is_3dm(bytes) || bytes.len() < 32 {
        return Err(IoError::Malformed("not a 3DM file (the start section is missing)".into()));
    }
    scene::read(bytes, name, watch)
}
