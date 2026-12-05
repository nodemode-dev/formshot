//! `mesh.replace`: a mesh's data replaced in place under the same key, so every part showing it changes in one
//! undo step (the UV editor's writes, 0.11.0).

use crate::command::ChangeLevel;
use crate::error::{Result, SceneError};
use crate::mesh::Mesh;
use crate::ser;
use crate::tx::Tx;
use fsh_core::MeshKey;
use serde::{Deserialize, Serialize};
use std::sync::Arc;

/// `mesh.replace` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeshReplace {
    /// Mesh to replace.
    #[serde(with = "ser::key")]
    pub key: MeshKey,
    /// The new data.
    pub mesh: Arc<Mesh>,
    /// Merge with the previous replace of the same mesh until a barrier (continuous edits such as drags).
    #[serde(default)]
    pub merge: bool,
}

impl MeshReplace {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        if tx.doc.mesh(self.key).is_none() {
            return Err(SceneError::UnknownMesh(self.key));
        }
        let mut m = self.mesh.clone();
        if m.bounds().is_empty() && !m.positions.is_empty() {
            Arc::make_mut(&mut m).validate()?;
        } else {
            let n = m.positions.len();
            let bad = [m.normals.len(), m.colours.len(), m.tangents.len()].iter().any(|&l| l != 0 && l != n)
                || m.uvs.iter().any(|s| s.len() != n)
                || !m.indices.len().is_multiple_of(3)
                || m.indices.iter().any(|&i| i as usize >= n);
            if bad {
                return Err(SceneError::InvalidMesh(format!("{:?} is inconsistent", m.name)));
            }
        }
        tx.set_mesh(self.key, Some(m));
        Ok(ChangeLevel::Full)
    }
}
