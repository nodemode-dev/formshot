//! Motion blur: how long the shutter stays open while parts and the camera move.

use serde::{Deserialize, Serialize};

use crate::error::{range, Result};

/// Default shutter, as a fraction of a frame (a 180 degree shutter).
pub const DEFAULT_SHUTTER: f32 = 0.5;

/// Where the open shutter sits around the frame's time.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ShutterPosition {
    /// Open from half the shutter before the frame to half after it.
    #[default]
    Centred,
    /// Opens at the frame's time.
    Opening,
    /// Closes at the frame's time.
    Closing,
}

impl ShutterPosition {
    fn is_default(&self) -> bool {
        *self == Self::Centred
    }
}

fn is_default_shutter(v: &f32) -> bool {
    *v == DEFAULT_SHUTTER
}

fn is_false(v: &bool) -> bool {
    !*v
}

/// Motion blur settings of a render. Every field is defaulted, and the block is left out of the document when it
/// equals the default.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct MotionBlur {
    /// Blur what moves while the shutter is open.
    #[serde(skip_serializing_if = "is_false")]
    pub enabled: bool,
    /// How long the shutter stays open, as a fraction of a frame, 0..1 (0.5 is a 180 degree shutter).
    #[serde(skip_serializing_if = "is_default_shutter")]
    pub shutter: f32,
    /// Where the open shutter sits around the frame's time.
    #[serde(skip_serializing_if = "ShutterPosition::is_default")]
    pub position: ShutterPosition,
}

impl Default for MotionBlur {
    fn default() -> Self {
        Self { enabled: false, shutter: DEFAULT_SHUTTER, position: ShutterPosition::Centred }
    }
}

impl MotionBlur {
    /// True when every field has its default value.
    pub fn is_default(&self) -> bool {
        *self == Self::default()
    }

    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        range("render.motion_blur.shutter", self.shutter, 0.0, 1.0)
    }

    /// The times in seconds the shutter opens and closes for the frame at `time` played at `fps`, or `None` when
    /// motion blur is off, the shutter is closed (0) or `fps` is not a positive number.
    pub fn interval(&self, time: f32, fps: f32) -> Option<(f32, f32)> {
        let usable = self.enabled && self.shutter > 0.0 && fps > 0.0 && fps.is_finite() && time.is_finite();
        if !usable {
            return None;
        }
        let open = self.shutter.min(1.0) / fps;
        let (a, b) = match self.position {
            ShutterPosition::Centred => (time - 0.5 * open, time + 0.5 * open),
            ShutterPosition::Opening => (time, time + open),
            ShutterPosition::Closing => (time - open, time),
        };
        (b > a).then_some((a, b))
    }
}
