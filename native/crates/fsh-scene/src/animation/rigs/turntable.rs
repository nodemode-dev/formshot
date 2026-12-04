//! Turntable: a node, or the whole product, turned about the world up axis through the centre of its bounds.

use fsh_core::{NodeId, Quat, Vec3};
use serde::{Deserialize, Serialize};

use super::scene::{det3, node_centre, parent_world, product_centre, product_roots};
use super::timing::{self, progress, Direction};
use crate::document::{Document, DocumentData};
use crate::error::{finite, Result, SceneError};
use crate::ser;

/// A turntable rig. Before `start` the node holds `start_angle` (so with the default 0 it is exactly where it was);
/// after `end` it holds the final angle.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Turntable {
    /// Short id, unique among the rigs.
    pub id: String,
    /// Display name.
    #[serde(skip_serializing_if = "String::is_empty")]
    pub name: String,
    /// The node turned (with everything under it); the whole product when absent.
    #[serde(with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub node: Option<NodeId>,
    /// Full turns from start to end; fractions allowed.
    pub turns: f32,
    /// Start time in seconds.
    pub start: f32,
    /// End time in seconds.
    pub end: f32,
    /// Turning direction seen from above.
    pub direction: Direction,
    /// Fraction 0..1 of the run spent speeding up.
    pub ease_in: f32,
    /// Fraction 0..1 of the run spent slowing down.
    pub ease_out: f32,
    /// Angle in degrees already turned at the start, in the turning direction.
    pub start_angle: f32,
}

impl Default for Turntable {
    fn default() -> Self {
        Self {
            id: String::new(),
            name: String::new(),
            node: None,
            turns: 1.0,
            start: 0.0,
            end: 4.0,
            direction: Direction::Ccw,
            ease_in: 0.0,
            ease_out: 0.0,
            start_angle: 0.0,
        }
    }
}

/// A node to turn and the turning centre in its parent's frame, read before any rig moves the scene.
pub(super) type Target = (NodeId, Vec3);

impl Turntable {
    /// Checks the settings and that the node exists.
    pub fn validate(&self, doc: &Document) -> Result<()> {
        finite("turntable.turns", self.turns)?;
        finite("turntable.start_angle", self.start_angle)?;
        timing::validate("turntable", self.start, self.end, self.ease_in, self.ease_out)?;
        if let Some(n) = self.node {
            if doc.node(n).is_none() {
                return Err(SceneError::UnknownNode(n));
            }
        }
        Ok(())
    }

    /// Turn in radians at `time`, signed by the direction (positive is counterclockwise from above).
    pub fn angle(&self, time: f32) -> f32 {
        let p = progress(self.start, self.end, self.ease_in, self.ease_out, time) as f64;
        let a = self.start_angle.to_radians() as f64 + std::f64::consts::TAU * self.turns as f64 * p;
        (a * self.direction.sign() as f64) as f32
    }

    pub(super) fn prepare(&self, doc: &Document) -> Vec<Target> {
        match self.node {
            Some(id) => match node_centre(doc, id) {
                Some(c) => vec![(id, parent_world(&doc.d, id).inverse().point(c))],
                None => Vec::new(),
            },
            None => match product_centre(doc) {
                Some(c) => product_roots(doc).into_iter().map(|r| (r, c)).collect(),
                None => Vec::new(),
            },
        }
    }

    pub(super) fn apply(&self, targets: &[Target], d: &mut DocumentData, time: f32) {
        let theta = self.angle(time);
        if theta == 0.0 || !theta.is_finite() {
            return;
        }
        for (id, c) in targets {
            let p = parent_world(d, *id);
            let axis = p.inverse().vector(Vec3::Y);
            let q = Quat::from_axis_angle(axis, if det3(&p.m) < 0.0 { -theta } else { theta });
            if let Some(n) = d.nodes.get_mut(id) {
                let t = n.transform.translation;
                n.transform.translation = *c + q.rotate(t - *c);
                n.transform.rotation = (q * n.transform.rotation).normalize();
            }
        }
    }
}
