//! Motion blur: how long the shutter stays open while parts and the camera move.

use fsh_core::motion::quat_from_rotation;
use fsh_core::{Quat, Transform, Vec3};
use serde::{Deserialize, Serialize};

use crate::error::{range, Result};
use crate::snapshot::RenderSnapshot;

impl RenderSnapshot {
    /// True when any instance or the camera carries motion keys.
    pub fn has_motion(&self) -> bool {
        !self.camera.motion.is_still() || self.instances.iter().any(|i| !i.motion.is_empty())
    }
}

/// Most motion keys an instance or the camera carries over one shutter.
pub const MAX_MOTION_KEYS: usize = 16;

/// The camera's place at one motion key: eye position and the rotation of its camera-to-world transform (local
/// -Z is the view direction, +Y the image's up).
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CameraKey {
    /// Eye position.
    pub position: Vec3,
    /// Camera-to-world rotation.
    pub rotation: Quat,
}

impl CameraKey {
    /// The key of a camera-to-world transform (its rotation part; a camera carries no scale).
    pub fn of(to_world: &Transform) -> Self {
        let m = &to_world.m.m;
        let r = [[m[0][0], m[0][1], m[0][2]], [m[1][0], m[1][1], m[1][2]], [m[2][0], m[2][1], m[2][2]]];
        Self { position: Vec3::new(m[0][3], m[1][3], m[2][3]), rotation: quat_from_rotation(&r) }
    }

    /// Unit right, up and view direction of this key.
    pub fn basis(&self) -> (Vec3, Vec3, Vec3) {
        let q = self.rotation;
        (q.rotate(Vec3::X).normalize_or(Vec3::X), q.rotate(Vec3::Y).normalize_or(Vec3::Y), q.rotate(Vec3::new(0.0, 0.0, -1.0)).normalize_or(Vec3::new(0.0, 0.0, -1.0)))
    }
}

/// Camera keys evenly spaced over the open shutter (first key at time 0, last at time 1); empty for a still camera.
/// Fixed size, so `RenderCamera` stays `Copy`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct CameraMotion {
    len: u8,
    keys: [CameraKey; MAX_MOTION_KEYS],
}

impl Default for CameraMotion {
    fn default() -> Self {
        Self { len: 0, keys: [CameraKey::default(); MAX_MOTION_KEYS] }
    }
}

impl CameraMotion {
    /// Motion through `keys` (at most `MAX_MOTION_KEYS` are kept); fewer than two keys is a still camera.
    pub fn new(keys: &[CameraKey]) -> Self {
        let mut m = Self::default();
        if keys.len() >= 2 {
            let n = keys.len().min(MAX_MOTION_KEYS);
            m.keys[..n].copy_from_slice(&keys[..n]);
            m.len = n as u8;
        }
        m
    }

    /// The keys; empty when still.
    pub fn keys(&self) -> &[CameraKey] {
        &self.keys[..self.len as usize]
    }

    /// True for a still camera.
    pub fn is_still(&self) -> bool {
        self.len < 2
    }

    /// The camera at shutter time `time` in 0..1: position interpolated linearly, rotation by slerp; `None` when
    /// still.
    pub fn at(&self, time: f32) -> Option<CameraKey> {
        if self.is_still() {
            return None;
        }
        let n = self.len as usize - 1;
        let x = if time.is_finite() { time.clamp(0.0, 1.0) * n as f32 } else { 0.0 };
        let i = (x.floor() as usize).min(n - 1);
        let f = x - i as f32;
        let (a, b) = (self.keys[i], self.keys[i + 1]);
        Some(CameraKey { position: a.position + (b.position - a.position) * f, rotation: a.rotation.slerp(b.rotation, f) })
    }
}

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
