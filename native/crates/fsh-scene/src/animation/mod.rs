//! Keyed animation: the timeline, tracks of keys on transforms, cameras, materials and lights, and rigs such as
//! turntables and camera paths, evaluated into the document at a time.

pub mod rigs;

use serde::{Deserialize, Serialize};

/// The document's animation.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Animation {
    /// Generated motion (turntables, camera paths), applied after the keyed tracks.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub rigs: Vec<rigs::Rig>,
}

impl Animation {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }
}
