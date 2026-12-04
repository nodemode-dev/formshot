//! When a rig moves: its start and end time, the ramps that ease it in and out, and its turning direction.

use serde::{Deserialize, Serialize};

use crate::error::{finite, range, Result, SceneError};

/// Turning direction as seen from above (looking down the world up axis).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Direction {
    /// Counterclockwise from above: a positive turn about +Y.
    #[default]
    Ccw,
    /// Clockwise from above.
    Cw,
}

impl Direction {
    /// +1 for counterclockwise, -1 for clockwise.
    pub fn sign(self) -> f32 {
        match self {
            Direction::Ccw => 1.0,
            Direction::Cw => -1.0,
        }
    }
}

/// Share 0..1 of a rig's run, eased: before `start` it is 0, after `end` it is 1. `ease_in` and `ease_out` are the
/// fractions of the run spent speeding up from rest and slowing down to rest (constant acceleration); in between the
/// speed is constant, so with both 0 the motion is linear in time.
pub fn progress(start: f32, end: f32, ease_in: f32, ease_out: f32, time: f32) -> f32 {
    let span = end as f64 - start as f64;
    if span <= 0.0 || !span.is_finite() {
        return if time >= end { 1.0 } else { 0.0 };
    }
    let u = ((time as f64 - start as f64) / span).clamp(0.0, 1.0);
    let a = (ease_in as f64).clamp(0.0, 1.0);
    let b = (ease_out as f64).clamp(0.0, 1.0 - a);
    let v = 1.0 / (1.0 - 0.5 * a - 0.5 * b);
    let p = if u < a {
        v * u * u / (2.0 * a)
    } else if u > 1.0 - b {
        1.0 - v * (1.0 - u) * (1.0 - u) / (2.0 * b)
    } else {
        v * (u - 0.5 * a)
    };
    p.clamp(0.0, 1.0) as f32
}

/// Checks a rig's times and ramps.
pub(crate) fn validate(field: &str, start: f32, end: f32, ease_in: f32, ease_out: f32) -> Result<()> {
    finite(&format!("{field}.start"), start)?;
    finite(&format!("{field}.end"), end)?;
    if end <= start {
        return Err(SceneError::value(format!("{field}.end"), "must be after start"));
    }
    range(&format!("{field}.ease_in"), ease_in, 0.0, 1.0)?;
    range(&format!("{field}.ease_out"), ease_out, 0.0, 1.0)?;
    if ease_in + ease_out > 1.0 + 1.0e-6 {
        return Err(SceneError::value(format!("{field}.ease_in"), "ease_in and ease_out together must not exceed 1"));
    }
    Ok(())
}
