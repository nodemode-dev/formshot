//! Camera orbit: a camera circles the product at its current distance and height, looking at the product's centre.

use fsh_core::Vec3;
use serde::{Deserialize, Serialize};

use super::timing::{self, progress, Direction};
use crate::document::{Document, DocumentData};
use crate::error::{finite, Result, SceneError};

/// A camera orbit rig. The camera keeps its horizontal distance and its height relative to the product's centre (read
/// before any rig moves the scene), always looks at that centre and keeps the world up axis upright.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Orbit {
    /// Short id, unique among the rigs.
    pub id: String,
    /// Display name.
    #[serde(skip_serializing_if = "String::is_empty")]
    pub name: String,
    /// Index of the camera that moves.
    pub camera: usize,
    /// Full turns from start to end; fractions allowed.
    pub turns: f32,
    /// Start time in seconds.
    pub start: f32,
    /// End time in seconds.
    pub end: f32,
    /// Direction the camera travels, seen from above.
    pub direction: Direction,
    /// Fraction 0..1 of the run spent speeding up.
    pub ease_in: f32,
    /// Fraction 0..1 of the run spent slowing down.
    pub ease_out: f32,
}

impl Default for Orbit {
    fn default() -> Self {
        Self {
            id: String::new(),
            name: String::new(),
            camera: 0,
            turns: 1.0,
            start: 0.0,
            end: 4.0,
            direction: Direction::Ccw,
            ease_in: 0.0,
            ease_out: 0.0,
        }
    }
}

impl Orbit {
    /// Checks the settings and that the camera exists.
    pub fn validate(&self, doc: &Document) -> Result<()> {
        finite("orbit.turns", self.turns)?;
        timing::validate("orbit", self.start, self.end, self.ease_in, self.ease_out)?;
        if self.camera >= doc.cameras().len() {
            return Err(SceneError::value("orbit.camera", format!("there is no camera {}", self.camera)));
        }
        Ok(())
    }

    /// Angle in radians travelled at `time`, positive counterclockwise from above.
    pub fn angle(&self, time: f32) -> f32 {
        let p = progress(self.start, self.end, self.ease_in, self.ease_out, time) as f64;
        (std::f64::consts::TAU * self.turns as f64 * p * self.direction.sign() as f64) as f32
    }

    pub(super) fn apply(&self, centre: Option<Vec3>, d: &mut DocumentData, time: f32) {
        let Some(cam) = d.cameras.get_mut(self.camera) else { return };
        let before = cam.clone();
        let c = centre.unwrap_or(cam.target);
        let o = cam.position - c;
        let r = (o.x * o.x + o.z * o.z).sqrt();
        let phi = o.x.atan2(o.z) + self.angle(time);
        let (s, k) = phi.sin_cos();
        cam.position = c + Vec3::new(r * s, o.y, r * k);
        cam.target = c;
        cam.up = Vec3::Y;
        cam.focus_distance = cam.kept_focus(&before);
    }
}
