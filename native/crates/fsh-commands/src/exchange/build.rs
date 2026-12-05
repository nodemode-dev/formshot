//! The open document as an `fsh_io::export::ExportScene` (0.12.0).

use crate::engine::State;
use crate::error::{EngineError, Result};
use fsh_io::export::ExportScene;

/// What the export scene holds.
#[allow(dead_code)]
#[derive(Clone, Debug, Default)]
pub(crate) struct BuildOptions {
    /// Only the selected parts and their ancestors.
    pub selection_only: bool,
    /// Keep hidden nodes, marked hidden.
    pub hidden: bool,
    /// Carry material variants.
    pub variants: bool,
    /// Bake the materials that need it (`fsh_io::export::BakeReason`).
    pub bake: bool,
    /// Square size of baked pictures in pixels.
    pub bake_size: u32,
    /// Write each material's FormShot JSON into `ExportMaterial::native`.
    pub native: bool,
}

/// Builds the export scene of the open document.
#[allow(dead_code)]
pub(crate) fn build_scene(_st: &mut State, _opts: &BuildOptions) -> Result<ExportScene> {
    Err(EngineError::state("the export scene arrives in 0.12.0"))
}
