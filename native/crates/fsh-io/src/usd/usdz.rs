//! USDZ packages: a stored ZIP whose first file is the layer, every file's data aligned to 64 bytes (0.12.0).

use crate::error::{IoError, Result};

/// The files of a USDZ package.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Package {
    /// File name of the layer (the package's first file).
    pub layer_name: String,
    /// The layer's bytes (usda text or usdc crate).
    pub layer: Vec<u8>,
    /// Every other file as (path inside the package, bytes).
    pub assets: Vec<(String, Vec<u8>)>,
}

/// Writes a package with the layer first and the assets after it.
pub fn write(_layer_name: &str, _layer: &[u8], _assets: &[(String, Vec<u8>)]) -> Result<Vec<u8>> {
    Err(IoError::Unsupported("the USDZ writer arrives in 0.12.0".into()))
}

/// Reads a package.
pub fn read(_bytes: &[u8]) -> Result<Package> {
    Err(IoError::Unsupported("the USDZ reader arrives in 0.12.0".into()))
}
