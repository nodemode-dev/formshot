//! Pixar USD (0.12.0): a neutral layer model ([`Stage`]), its text form (usda) and binary crate form (usdc), USDZ
//! packages, an export scene built into a stage, and a stage read into a raw scene for import.

mod build;
mod import;
mod stage;
pub mod usda;
pub mod usdc;
pub mod usdz;

pub use build::{stage_from_export, UsdOptions};
pub use import::{raw_from_stage, Assets};
pub use stage::*;

use crate::error::{IoError, Result};
use crate::export::ExportScene;
use crate::{RawScene, Siblings, Watch};

/// Files beside or inside a layer, as (relative path, bytes).
pub type Files = Vec<(String, Vec<u8>)>;

/// The three USD file forms.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum UsdForm {
    /// usda text.
    Text,
    /// usdc binary crate.
    Crate,
    /// USDZ package (a stored ZIP whose first file is the layer).
    Package,
}

fn first_zip_name(bytes: &[u8]) -> Option<&[u8]> {
    if bytes.len() < 30 || !bytes.starts_with(b"PK\x03\x04") {
        return None;
    }
    let name_len = u16::from_le_bytes([bytes[26], bytes[27]]) as usize;
    bytes.get(30..30 + name_len)
}

/// The USD form of a file by its content.
pub fn usd_form(bytes: &[u8]) -> Option<UsdForm> {
    if bytes.starts_with(b"PXR-USDC") {
        return Some(UsdForm::Crate);
    }
    if bytes.starts_with(b"#usda ") {
        return Some(UsdForm::Text);
    }
    let name = first_zip_name(bytes)?.to_ascii_lowercase();
    [&b".usda"[..], b".usdc", b".usd"].iter().any(|e| name.ends_with(e)).then_some(UsdForm::Package)
}

/// True for usda, usdc and USDZ content.
pub fn is_usd(bytes: &[u8]) -> bool {
    usd_form(bytes).is_some()
}

fn layer_stage(layer: &[u8]) -> Result<Stage> {
    if layer.starts_with(b"PXR-USDC") {
        return usdc::read(layer);
    }
    let text = std::str::from_utf8(layer).map_err(|_| IoError::Malformed("the USD layer is neither usdc nor UTF-8 usda text".into()))?;
    usda::read(text)
}

/// Reads a usda, usdc or USDZ file into a raw scene; textures come from the package or the file's own folder.
pub fn read_usd(bytes: &[u8], name: &str, siblings: &Siblings, watch: &Watch) -> Result<RawScene> {
    match usd_form(bytes) {
        Some(UsdForm::Package) => {
            let package = usdz::read(bytes)?;
            let stage = layer_stage(&package.layer)?;
            raw_from_stage(&stage, name, &Assets::Package(&package.assets), watch)
        }
        Some(_) => raw_from_stage(&layer_stage(bytes)?, name, &Assets::Folder(siblings), watch),
        None => Err(IoError::Malformed(format!("{name} is not a USD file: it is neither a usdc crate, usda text starting with #usda, nor a USDZ package holding a USD layer"))),
    }
}

/// Writes an export scene as one usda (text) or usdc (crate) layer; returns the layer and the texture files it names
/// by relative path, which the caller writes beside it.
pub fn write_usd(scene: &ExportScene, opts: &UsdOptions, form: UsdForm) -> Result<(Vec<u8>, Files)> {
    let (stage, assets) = stage_from_export(scene, opts)?;
    let layer = match form {
        UsdForm::Text => usda::write(&stage).into_bytes(),
        UsdForm::Crate => usdc::write(&stage)?,
        UsdForm::Package => return Err(IoError::Unsupported("write a USDZ package with write_usdz".into())),
    };
    Ok((layer, assets))
}

/// Writes an export scene as a USDZ package (a usdc layer and its textures).
pub fn write_usdz(scene: &ExportScene, opts: &UsdOptions) -> Result<Vec<u8>> {
    let (stage, assets) = stage_from_export(scene, opts)?;
    let layer = usdc::write(&stage)?;
    usdz::write("scene.usdc", &layer, &assets)
}
