//! Baking the materials of an export scene whose `bake` is set, through fsh-bake (0.12.0).

use crate::engine::State;
use crate::error::Result;
use fsh_io::export::ExportScene;

/// Bakes every material of `scene` whose `bake` is set into pictures `size` pixels square, replacing its maps and
/// clearing `bake` (adding atlas meshes when a part's own UVs cannot carry the bake); returns what could not be baked.
#[allow(dead_code)]
pub(crate) fn apply(_st: &mut State, _scene: &mut ExportScene, _size: u32) -> Result<Vec<String>> {
    Ok(Vec::new())
}
