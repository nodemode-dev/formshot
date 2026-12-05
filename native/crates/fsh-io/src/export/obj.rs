//! Wavefront OBJ with its MTL library and the pictures the MTL names (0.12.0).

use super::ExportScene;
use crate::error::{IoError, Result};

/// OBJ writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ObjOptions {
    /// File name of the MTL library the OBJ names (`mtllib`); empty leaves the library out.
    pub mtl_name: String,
}

/// The files an OBJ export writes side by side.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ObjFiles {
    /// The OBJ text.
    pub obj: Vec<u8>,
    /// The MTL text; empty when no library is written.
    pub mtl: Vec<u8>,
    /// Pictures the MTL names, as (file name, bytes).
    pub images: Vec<(String, Vec<u8>)>,
}

/// Writes the scene as OBJ and MTL.
pub fn write_obj(_scene: &ExportScene, _opts: &ObjOptions) -> Result<ObjFiles> {
    Err(IoError::Unsupported("the OBJ writer arrives in 0.12.0".into()))
}
