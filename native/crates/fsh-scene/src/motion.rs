//! Motion blur: how long the shutter stays open while parts and the camera move.

use std::collections::BTreeMap;
use std::sync::Arc;

use fsh_core::motion::quat_from_rotation;
use fsh_core::{Aabb, MotionPath, NodeId, Pose, Quat, Transform, Vec3};
use serde::{Deserialize, Serialize};

use crate::document::Document;
use crate::error::{range, Result};
use crate::node::NodeKind;
use crate::snapshot::{camera, flatten, RenderSnapshot};

/// Motion keys per frame when the caller has no reason to pick another count: odd, so the middle key falls on the
/// shutter's middle, and enough that a part turning a quarter turn while the shutter is open still blurs along an arc.
pub const DEFAULT_MOTION_STEPS: u32 = 9;

/// `steps` value that lets `flatten_motion` choose the key count from how far things turn.
pub const MOTION_STEPS_AUTO: u32 = 0;

/// Most turn, in radians, between neighbouring keys that `MOTION_STEPS_AUTO` aims for.
const AUTO_TURN_PER_KEY: f32 = 10.0 * std::f32::consts::PI / 180.0;

fn turn(a: &Transform, b: &Transform) -> f32 {
    let (qa, qb) = (Pose::from_transform(a).rotation, Pose::from_transform(b).rotation);
    2.0 * qa.dot(qb).abs().min(1.0).acos()
}

/// A key count from probes at the shutter's opening, middle and closing: the largest turn of any part or of the
/// camera over the two halves, one key per `AUTO_TURN_PER_KEY` of it, odd, at least 3 and at most 15 (the largest
/// odd count within `MAX_MOTION_KEYS`); 0 when nothing moves at the probes. A part spinning a whole turn within
/// the shutter looks still at three probes: give such shots a fixed count.
fn auto_steps(at: &dyn Fn(f32) -> Document, open: f32, close: f32) -> u32 {
    let docs = [at(open), at(0.5 * (open + close)), at(close)];
    let worlds: Vec<BTreeMap<NodeId, Transform>> = docs.iter().map(part_worlds).collect();
    let cams: Vec<Transform> = docs.iter().map(|d| camera(d).to_world).collect();
    let mut moved = cams[0] != cams[1] || cams[1] != cams[2];
    let mut most = turn(&cams[0], &cams[1]) + turn(&cams[1], &cams[2]);
    for (node, mid) in &worlds[1] {
        let (Some(a), Some(b)) = (worlds[0].get(node), worlds[2].get(node)) else { continue };
        if a != mid || b != mid {
            moved = true;
            most = most.max(turn(a, mid) + turn(mid, b));
        }
    }
    if !moved {
        return 0;
    }
    let n = (1 + (most / AUTO_TURN_PER_KEY).ceil() as u32).clamp(3, MAX_MOTION_KEYS as u32 - 1);
    n | 1
}

/// The snapshot of the frame at `time` (seconds) of an animation played at `fps`, as `at` evaluates the document:
/// with `blur` on and its shutter open, `flatten_motion` over `blur.interval(time, fps)` with `DEFAULT_MOTION_STEPS`
/// keys; otherwise `flatten(&at(time))`, one evaluation as without motion blur.
pub fn flatten_frame(at: &dyn Fn(f32) -> Document, time: f32, fps: f32, blur: &MotionBlur) -> Arc<RenderSnapshot> {
    match blur.interval(time, fps) {
        Some((open, close)) => flatten_motion(at, open, close, DEFAULT_MOTION_STEPS),
        None => flatten(&at(time)),
    }
}

/// World transforms of the visible parts of `doc`, by node, composed exactly as `flatten` composes them.
fn part_worlds(doc: &Document) -> BTreeMap<NodeId, Transform> {
    let mut out = BTreeMap::new();
    let mut stack: Vec<(NodeId, Transform)> = doc.roots().iter().rev().map(|r| (*r, Transform::IDENTITY)).collect();
    let mut guard = 0usize;
    while let Some((id, parent)) = stack.pop() {
        guard += 1;
        if guard > doc.nodes().len() * 2 + 16 {
            break;
        }
        let Some(node) = doc.node(id) else { continue };
        if !node.visible {
            continue;
        }
        let local = node.transform.to_transform().unwrap_or(Transform::IDENTITY);
        let world = parent.compose(&local);
        if matches!(node.kind, NodeKind::Part { .. }) {
            out.insert(id, world);
        }
        stack.extend(node.children.iter().rev().map(|c| (*c, world)));
    }
    out
}

/// Flattens the scene with motion over a shutter open from time `open` to `close` (seconds, the times `at` takes).
///
/// The snapshot is the document at the shutter's middle, `at((open + close) / 2)`. The document is then flattened
/// at `steps` times evenly spaced from `open` to `close` (at most `MAX_MOTION_KEYS`), and instances are matched
/// across them by their part node: an instance whose world transform differs at any of those times gets them all
/// as motion keys, and its bounds (and the scene's) cover its whole motion. Parts that appear or vanish within the
/// shutter keep the middle snapshot's place, still. The camera's eye and orientation are keyed the same way when
/// they move; its lens, projection and every other field come from the middle. Lights, the environment, materials
/// and visibility do not change within a shutter. With `steps` below 2 or a shutter that is not open, this is
/// `flatten(&at(middle))`. `MOTION_STEPS_AUTO` picks the count from how far things turn (see `auto_steps`).
///
/// To render frame time `t` of an animation played at `fps` (the editor's snapshot does this), call
/// `flatten_frame(&|s| evaluate(doc, s), t, fps, &doc.render_settings().motion_blur)`.
pub fn flatten_motion(at: &dyn Fn(f32) -> Document, open: f32, close: f32, steps: u32) -> Arc<RenderSnapshot> {
    let middle = 0.5 * (open + close);
    let base = flatten(&at(middle));
    let open_shutter = open.is_finite() && close.is_finite() && close > open;
    let steps = if steps == MOTION_STEPS_AUTO && open_shutter { auto_steps(at, open, close) } else { steps };
    let steps = (steps as usize).min(MAX_MOTION_KEYS);
    if steps < 2 || !open_shutter {
        return base;
    }
    let mut worlds = Vec::with_capacity(steps);
    let mut cams = Vec::with_capacity(steps);
    for i in 0..steps {
        let doc = at(open + (close - open) * i as f32 / (steps - 1) as f32);
        worlds.push(part_worlds(&doc));
        cams.push(CameraKey::of(&camera(&doc).to_world));
    }
    let mut snap = (*base).clone();
    let mut moved = false;
    for inst in &mut snap.instances {
        let Some(keys) = worlds.iter().map(|w| w.get(&inst.node).copied()).collect::<Option<Vec<Transform>>>() else { continue };
        if keys.iter().all(|k| *k == inst.transform) {
            continue;
        }
        let Some(path) = MotionPath::new(&keys) else { continue };
        if let Some(mesh) = snap.meshes.get(inst.mesh.index()) {
            inst.bounds = inst.bounds.union(&path.bounds(&mesh.bounds()));
        }
        inst.motion = keys;
        moved = true;
    }
    if moved {
        snap.bounds = snap.instances.iter().fold(Aabb::EMPTY, |b, i| b.union(&i.bounds));
    }
    let still = CameraKey::of(&snap.camera.to_world);
    if cams.iter().any(|c| *c != still) {
        snap.camera.motion = CameraMotion::new(&cams);
        moved = true;
    }
    if moved {
        Arc::new(snap)
    } else {
        base
    }
}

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
    /// Motion through `keys`, evenly spaced over the shutter; more than `MAX_MOTION_KEYS` are resampled to that many
    /// over the same shutter. Fewer than two keys is a still camera.
    pub fn new(keys: &[CameraKey]) -> Self {
        let mut m = Self::default();
        if keys.len() < 2 {
            return m;
        }
        if keys.len() <= MAX_MOTION_KEYS {
            m.keys[..keys.len()].copy_from_slice(keys);
        } else {
            for (i, k) in m.keys.iter_mut().enumerate() {
                *k = blend_keys(keys, i as f32 / (MAX_MOTION_KEYS - 1) as f32);
            }
        }
        m.len = keys.len().min(MAX_MOTION_KEYS) as u8;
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
        Some(blend_keys(self.keys(), time))
    }
}

/// The camera at `time` in 0..1 along at least two keys evenly spaced over it: position linear, rotation slerp.
fn blend_keys(keys: &[CameraKey], time: f32) -> CameraKey {
    let n = keys.len() - 1;
    let x = if time.is_finite() { time.clamp(0.0, 1.0) * n as f32 } else { 0.0 };
    let i = (x.floor() as usize).min(n - 1);
    let f = x - i as f32;
    let (a, b) = (keys[i], keys[i + 1]);
    CameraKey { position: a.position + (b.position - a.position) * f, rotation: a.rotation.slerp(b.rotation, f) }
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
