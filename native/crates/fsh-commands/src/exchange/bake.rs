//! Baking the materials of an export scene whose `bake` is set, through fsh-bake (0.12.0).

use crate::engine::State;
use crate::error::Result;
use fsh_io::export::ExportScene;

/// Bakes every material of `scene` whose `bake` is set into pictures `size` pixels square, replacing its maps and
/// clearing `bake` (adding atlas meshes when a part's own UVs cannot carry the bake); returns what could not be baked.
/// The document is read as the snapshot shows it (at the editor's time) and textures come from the session's cache.
#[allow(dead_code)]
pub(crate) fn apply(st: &mut State, scene: &mut ExportScene, size: u32) -> Result<Vec<String>> {
    if !scene.materials.iter().any(|m| m.bake.is_some()) {
        return Ok(Vec::new());
    }
    let doc = st.editor.evaluated().into_owned();
    let threads = st.threads;
    Ok(fsh_bake::bake_export(&doc, scene, size, threads, &mut |list| crate::textures::lookup(st, list)))
}
