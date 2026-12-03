//! The animation's frame rate and range as the rig commands read and set them, and the loop arithmetic of the
//! one-step helpers.

use serde::{Deserialize, Serialize};

use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::tx::Tx;

/// Frames per second when the animation gives none.
pub const DEFAULT_FPS: f32 = 30.0;
/// Range start in seconds when the animation gives none.
pub const DEFAULT_START: f32 = 0.0;
/// Range end in seconds when the animation gives none.
pub const DEFAULT_END: f32 = 4.0;

/// Frame rate and range in seconds; frames run from `start` to `end` at `fps`, both ends included.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Range {
    /// Frames per second.
    pub fps: f32,
    /// First frame's time.
    pub start: f32,
    /// Last frame's time.
    pub end: f32,
}

impl Default for Range {
    fn default() -> Self {
        Self { fps: DEFAULT_FPS, start: DEFAULT_START, end: DEFAULT_END }
    }
}

impl Range {
    /// Duration of one frame.
    pub fn frame(&self) -> f32 {
        1.0 / self.fps
    }

    /// A range of `frames` frames from `start` at `fps`, with the span a cyclic rig needs so that the frame after the
    /// last would repeat the first: the rig runs from `start` to `start + frames / fps`.
    pub fn looping(fps: f32, start: f32, frames: u32) -> Result<(Self, f32)> {
        check_fps(fps)?;
        if frames < 2 {
            return Err(SceneError::value("frames", "must be at least 2"));
        }
        let end = start as f64 + (frames - 1) as f64 / fps as f64;
        let rig_end = start as f64 + frames as f64 / fps as f64;
        Ok((Self { fps, start, end: end as f32 }, rig_end as f32))
    }
}

pub(crate) fn check_fps(fps: f32) -> Result<()> {
    if fps.is_finite() && (1.0..=1000.0).contains(&fps) {
        Ok(())
    } else {
        Err(SceneError::value("fps", "must be between 1 and 1000"))
    }
}

/// The document's frame rate and range. The animation does not store them yet, so this answers the defaults.
pub(crate) fn current(doc: &Document) -> Range {
    let _ = doc;
    Range::default()
}

/// Sets the document's frame rate and range in the step. The animation does not store them yet, so nothing is kept
/// beyond the resolved command in history and the journal.
pub(crate) fn set(tx: &mut Tx, r: Range) {
    let _ = (tx, r);
}
