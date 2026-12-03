//! Rigs: motion made from a few settings instead of keys (turntables, camera paths).

mod timing;

pub use timing::{progress, Direction};

use serde::{Deserialize, Serialize};

use crate::document::DocumentData;

/// One rig.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Rig {}

/// Applies every rig at `time` seconds to the document data, after the keyed tracks.
pub fn apply(rigs: &[Rig], d: &mut DocumentData, time: f32) {
    let _ = (rigs, d, time);
}
