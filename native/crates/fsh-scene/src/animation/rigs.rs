//! Rigs: motion made from a few settings instead of keys (turntables, camera paths).

mod scene;
mod timing;
mod turntable;

pub use timing::{progress, Direction};
pub use turntable::Turntable;

use serde::{Deserialize, Serialize};

use crate::document::{Document, DocumentData};
use crate::error::Result;

/// One rig.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Rig {
    /// A node, or the whole product, turning about the up axis through its centre.
    Turntable(Turntable),
}

impl Rig {
    /// The rig's id.
    pub fn id(&self) -> &str {
        match self {
            Rig::Turntable(r) => &r.id,
        }
    }

    /// Stable kind name (the serde tag).
    pub fn kind(&self) -> &'static str {
        match self {
            Rig::Turntable(_) => "turntable",
        }
    }

    /// Checks the settings against the document (nodes and cameras named must exist).
    pub fn validate(&self, doc: &Document) -> Result<()> {
        match self {
            Rig::Turntable(r) => r.validate(doc),
        }
    }
}

enum Prepared {
    Turn(Vec<turntable::Target>),
}

/// Applies every rig at `time` seconds to the document data, after the keyed tracks. Centres are read from the data
/// as given, before any rig moves it; turntables apply first in list order, then the camera rigs. A rig naming a
/// node or camera that no longer exists does nothing.
pub fn apply(rigs: &[Rig], d: &mut DocumentData, time: f32) {
    if rigs.is_empty() {
        return;
    }
    let prepared: Vec<Prepared> = scene::view(d, |doc| {
        rigs.iter()
            .map(|r| match r {
                Rig::Turntable(t) => Prepared::Turn(t.prepare(doc)),
            })
            .collect()
    });
    for (r, p) in rigs.iter().zip(&prepared) {
        match (r, p) {
            (Rig::Turntable(t), Prepared::Turn(targets)) => t.apply(targets, d, time),
        }
    }
}
