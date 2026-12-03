//! Camera path: a camera follows a smooth curve through control points at constant speed, looking at a fixed point
//! or at a node's centre.

use fsh_core::{NodeId, Vec3};
use serde::{Deserialize, Serialize};

use super::scene::{node_centre, world};
use super::spline::ArcSpline;
use super::timing::{self, progress};
use crate::document::{Document, DocumentData};
use crate::error::{finite, Result, SceneError};
use crate::ser;

/// What a camera on a path looks at.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LookAt {
    /// A fixed world point, `{"point": [x, y, z]}`.
    Point([f32; 3]),
    /// The centre of a node's visible parts (its origin without parts), following the node as rigs move it,
    /// `{"node": id}`.
    Node(#[serde(with = "ser::key")] NodeId),
}

/// A camera path rig. The camera travels the whole curve from `start` to `end` at constant speed along its length
/// (between the ease ramps), from the first point to the last, or back to the first when closed.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct CameraPath {
    /// Short id, unique among the rigs.
    pub id: String,
    /// Display name.
    #[serde(skip_serializing_if = "String::is_empty")]
    pub name: String,
    /// Index of the camera that moves.
    pub camera: usize,
    /// Control points in metres; the curve passes through each.
    pub points: Vec<[f32; 3]>,
    /// The curve returns smoothly to its first point.
    pub closed: bool,
    /// What the camera looks at; the product's centre when absent (the camera's own target without a product).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub look_at: Option<LookAt>,
    /// Roll in degrees about the viewing direction; positive banks the camera to its right.
    pub roll: f32,
    /// Start time in seconds.
    pub start: f32,
    /// End time in seconds.
    pub end: f32,
    /// Fraction 0..1 of the run spent speeding up.
    pub ease_in: f32,
    /// Fraction 0..1 of the run spent slowing down.
    pub ease_out: f32,
}

impl Default for CameraPath {
    fn default() -> Self {
        Self {
            id: String::new(),
            name: String::new(),
            camera: 0,
            points: Vec::new(),
            closed: false,
            look_at: None,
            roll: 0.0,
            start: 0.0,
            end: 4.0,
            ease_in: 0.0,
            ease_out: 0.0,
        }
    }
}

/// Where a path's camera looks, read before any rig moves the scene.
#[derive(Clone, Copy, Debug)]
pub(super) enum Look {
    Fixed(Vec3),
    Follow(NodeId, Vec3),
    Own,
}

impl CameraPath {
    /// Checks the settings, that the camera and node exist and that there are enough distinct points.
    pub fn validate(&self, doc: &Document) -> Result<()> {
        timing::validate("camera_path", self.start, self.end, self.ease_in, self.ease_out)?;
        finite("camera_path.roll", self.roll)?;
        if self.camera >= doc.cameras().len() {
            return Err(SceneError::value("camera_path.camera", format!("there is no camera {}", self.camera)));
        }
        if self.points.iter().flatten().any(|v| !v.is_finite()) {
            return Err(SceneError::value("camera_path.points", "must be finite"));
        }
        let need = if self.closed { 3 } else { 2 };
        let mut distinct = 0;
        for (i, p) in self.points.iter().enumerate() {
            if i == 0 || *p != self.points[i - 1] {
                distinct += 1;
            }
        }
        if distinct < need {
            return Err(SceneError::value(
                "camera_path.points",
                format!("needs at least {need} points, each different from the one before"),
            ));
        }
        match self.look_at {
            Some(LookAt::Point(p)) if p.iter().any(|v| !v.is_finite()) => {
                Err(SceneError::value("camera_path.look_at", "must be finite"))
            }
            Some(LookAt::Node(n)) if doc.node(n).is_none() => Err(SceneError::UnknownNode(n)),
            _ => Ok(()),
        }
    }

    /// The curve through the control points.
    pub fn spline(&self) -> Option<ArcSpline> {
        let pts: Vec<Vec3> = self.points.iter().map(|p| Vec3::from_array(*p)).collect();
        ArcSpline::new(&pts, self.closed)
    }

    pub(super) fn prepare(&self, doc: &Document, product: Option<Vec3>) -> Look {
        match self.look_at {
            Some(LookAt::Point(p)) => Look::Fixed(Vec3::from_array(p)),
            Some(LookAt::Node(id)) => match node_centre(doc, id) {
                Some(c) => Look::Follow(id, world(&doc.d, id).inverse().point(c)),
                None => Look::Own,
            },
            None => product.map(Look::Fixed).unwrap_or(Look::Own),
        }
    }

    pub(super) fn apply(&self, look: Look, d: &mut DocumentData, time: f32) {
        let Some(spline) = self.spline() else { return };
        let target = match look {
            Look::Fixed(p) => Some(p),
            Look::Follow(id, local) => d.nodes.contains_key(&id).then(|| world(d, id).point(local)),
            Look::Own => None,
        };
        let Some(cam) = d.cameras.get_mut(self.camera) else { return };
        let before = cam.clone();
        let p = progress(self.start, self.end, self.ease_in, self.ease_out, time);
        cam.position = spline.at_fraction(p as f64);
        if let Some(t) = target {
            cam.target = t;
        }
        cam.focus_distance = cam.kept_focus(&before);
        let Some(f) = (cam.target - cam.position).try_normalize() else { return };
        let up0 = Vec3::Y - f * f.dot(Vec3::Y);
        let Some(up0) = up0.try_normalize() else { return };
        let (s, c) = self.roll.to_radians().sin_cos();
        cam.up = (up0 * c + f.cross(up0) * s).normalize();
    }
}
