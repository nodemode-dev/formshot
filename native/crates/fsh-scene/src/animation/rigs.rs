//! Rigs: motion made from a few settings instead of keys (turntables, camera orbits, camera paths).

pub mod commands;
mod orbit;
mod path;
mod range;
pub(crate) mod scene;
pub(crate) mod schema;
mod spline;
mod timing;
mod turntable;

pub use orbit::Orbit;
pub use path::{CameraPath, LookAt};
pub use range::{Range, DEFAULT_END, DEFAULT_FPS, DEFAULT_START};
pub use spline::ArcSpline;
pub use timing::{progress, Direction};
pub use turntable::Turntable;

use fsh_core::Vec3;
use serde::{Deserialize, Serialize};

use crate::document::{Document, DocumentData};
use crate::error::Result;

/// One rig.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Rig {
    /// A node, or the whole product, turning about the up axis through its centre.
    Turntable(Turntable),
    /// A camera circling the product.
    Orbit(Orbit),
    /// A camera following a curve through control points.
    CameraPath(CameraPath),
}

impl Rig {
    /// The rig's id.
    pub fn id(&self) -> &str {
        match self {
            Rig::Turntable(r) => &r.id,
            Rig::Orbit(r) => &r.id,
            Rig::CameraPath(r) => &r.id,
        }
    }

    /// Stable kind name (the serde tag).
    pub fn kind(&self) -> &'static str {
        match self {
            Rig::Turntable(_) => "turntable",
            Rig::Orbit(_) => "orbit",
            Rig::CameraPath(_) => "camera_path",
        }
    }

    /// Checks the settings against the document (nodes and cameras named must exist).
    pub fn validate(&self, doc: &Document) -> Result<()> {
        match self {
            Rig::Turntable(r) => r.validate(doc),
            Rig::Orbit(r) => r.validate(doc),
            Rig::CameraPath(r) => r.validate(doc),
        }
    }
}

enum Prepared {
    Turn(Vec<turntable::Target>),
    Centre(Option<Vec3>),
    Look(path::Look),
}

/// Applies every rig at `time` seconds to the document data, after the keyed tracks. Centres are read from the data
/// as given, before any rig moves it; turntables apply first in list order, then the camera rigs. A rig naming a
/// node or camera that no longer exists does nothing.
pub fn apply(rigs: &[Rig], d: &mut DocumentData, time: f32) {
    if rigs.is_empty() {
        return;
    }
    let prepared: Vec<Prepared> = scene::view(d, |doc| {
        let product = rigs.iter().any(|r| !matches!(r, Rig::Turntable(_))).then(|| scene::product_centre(doc)).flatten();
        rigs.iter()
            .map(|r| match r {
                Rig::Turntable(t) => Prepared::Turn(t.prepare(doc)),
                Rig::Orbit(_) => Prepared::Centre(product),
                Rig::CameraPath(c) => Prepared::Look(c.prepare(doc, product)),
            })
            .collect()
    });
    for (r, p) in rigs.iter().zip(&prepared) {
        if let (Rig::Turntable(t), Prepared::Turn(targets)) = (r, p) {
            t.apply(targets, d, time);
        }
    }
    for (r, p) in rigs.iter().zip(&prepared) {
        match (r, p) {
            (Rig::Orbit(o), Prepared::Centre(c)) => o.apply(*c, d, time),
            (Rig::CameraPath(c), Prepared::Look(l)) => c.apply(*l, d, time),
            _ => {}
        }
    }
}
