//! Keyed animation: the timeline, tracks of keys on transforms, cameras, materials and lights, and rigs such as
//! turntables and camera paths, evaluated into the document at a time.

pub mod commands;
mod curve;
pub mod rigs;
pub mod schema;
mod target;

pub use target::{material_params, CameraField, LightField, Target, TransformField, ValueKind};

use crate::document::{Document, DocumentData};
use crate::mesh::Mesh;
use fsh_core::MeshKey;
use serde::{Deserialize, Deserializer, Serialize, Serializer};
use std::borrow::Cow;
use std::sync::{Arc, OnceLock};

/// The meshes of a document that change shape by themselves, at a time in seconds: characters playing a clip.
pub type Deformer = fn(&Document, f32) -> Vec<(MeshKey, Arc<Mesh>)>;

static DEFORMER: OnceLock<Deformer> = OnceLock::new();

/// Sets what moves the points of playing characters; the first call wins. This crate knows no characters.
pub fn install_deformer(f: Deformer) {
    let _ = DEFORMER.set(f);
}

/// The document at `time` seconds: every track's value written in, then the rigs applied, then the meshes of playing
/// characters. Equals `doc` when there is no animation. Meshes are shared, so this costs a copy of the node, material
/// and camera tables only.
pub fn evaluate(doc: &Document, time: f32) -> Document {
    let a = &doc.d.animation;
    if !a.moves() {
        return doc.clone();
    }
    let mut d: DocumentData = doc.d.clone();
    apply_tracks(&a.tracks, &mut d, time);
    rigs::apply(&a.rigs, &mut d, time);
    deform(doc, &mut d, time);
    Document { d }
}

fn deform(doc: &Document, d: &mut DocumentData, time: f32) {
    for (key, mesh) in DEFORMER.get().map(|f| f(doc, time)).unwrap_or_default() {
        if let Some(m) = d.meshes.get_mut(&key) {
            *m = mesh;
        }
    }
}

/// The document with playing characters as they stand at `time`, everything else as it is stored: what a model export
/// writes.
pub fn posed(doc: &Document, time: f32) -> Document {
    let mut d = doc.d.clone();
    deform(doc, &mut d, time);
    Document { d }
}

/// One time per frame from start to end at the frame rate, both ends included.
pub fn frame_times(doc: &Document) -> Vec<f32> {
    let a = &doc.d.animation;
    (0..a.frame_count()).map(|f| a.frame_time(f as f32)).collect()
}

/// The value of one track at `time` (keys sorted on the fly when a file stored them out of order).
pub fn track_value(track: &Track, time: f32) -> Option<KeyValue> {
    let kind = track.target.kind().ok()?;
    curve::sample(&sorted_keys(&track.keys), kind, time)
}

/// The value of `target` at `time`: its track's value when only tracks move it, else read from the evaluated
/// document (rigs may move it too).
pub fn sample_target(doc: &Document, target: &Target, time: f32) -> crate::Result<KeyValue> {
    let a = &doc.d.animation;
    if a.rigs.is_empty() {
        if let Some(v) = a.track_for(target).and_then(|t| track_value(t, time)) {
            target.check(&doc.d)?;
            return Ok(v);
        }
        return target.read(&doc.d);
    }
    target.read(&evaluate(doc, time).d)
}

fn sorted_keys(keys: &[Key]) -> Cow<'_, [Key]> {
    if keys.is_sorted_by(|a, b| a.time <= b.time) {
        Cow::Borrowed(keys)
    } else {
        let mut v = keys.to_vec();
        v.sort_by(|a, b| a.time.total_cmp(&b.time));
        Cow::Owned(v)
    }
}

fn apply_tracks(tracks: &[Track], d: &mut DocumentData, time: f32) {
    for t in tracks {
        if let Some(v) = track_value(t, time) {
            t.target.write(d, &v);
        }
    }
}

/// Frames per second of a new timeline.
pub const DEFAULT_FPS: f32 = 30.0;
/// End of a new timeline, seconds.
pub const DEFAULT_END: f32 = 5.0;
/// Highest frame rate the timeline accepts.
pub const MAX_FPS: f32 = 240.0;
/// Most frames one timeline may hold.
pub const MAX_FRAMES: usize = 100_000;

/// The document's animation.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Animation {
    /// Frames per second. Default 30.
    pub fps: f32,
    /// Start of the timeline, seconds. Default 0.
    pub start: f32,
    /// End of the timeline, seconds (its last frame). Default 5.
    pub end: f32,
    /// Keyed tracks, one per target, applied in order.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub tracks: Vec<Track>,
    /// Generated motion (turntables, camera paths), applied after the keyed tracks.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub rigs: Vec<rigs::Rig>,
}

impl Default for Animation {
    fn default() -> Self {
        Self { fps: DEFAULT_FPS, start: 0.0, end: DEFAULT_END, tracks: Vec::new(), rigs: Vec::new() }
    }
}

impl Animation {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }

    /// True when evaluating at any time can change the document (a track or a rig exists).
    pub fn moves(&self) -> bool {
        !self.tracks.is_empty() || !self.rigs.is_empty()
    }

    /// The track with this id.
    pub fn track(&self, id: &str) -> Option<&Track> {
        self.tracks.iter().find(|t| t.id == id)
    }

    /// The track keying this target.
    pub fn track_for(&self, target: &Target) -> Option<&Track> {
        self.tracks.iter().find(|t| t.target == *target)
    }

    /// Frame rate in use (the stored one when it is a usable number, else the default).
    pub fn rate(&self) -> f32 {
        if self.fps.is_finite() && self.fps > 0.0 { self.fps.min(MAX_FPS) } else { DEFAULT_FPS }
    }

    /// Number of frames from start to end, both ends included.
    pub fn frame_count(&self) -> usize {
        let span = self.end - self.start;
        if !span.is_finite() || span < 0.0 {
            return 1;
        }
        ((span * self.rate() + 1.0e-3).floor() as usize + 1).min(MAX_FRAMES)
    }

    /// Time of a frame number counted from the start.
    pub fn frame_time(&self, frame: f32) -> f32 {
        self.start + frame / self.rate()
    }

    /// Checks the timeline settings.
    pub fn validate_timeline(fps: f32, start: f32, end: f32) -> crate::Result<()> {
        if !(fps.is_finite() && fps > 0.0 && fps <= MAX_FPS) {
            return Err(crate::SceneError::value("animation.fps", format!("{fps} is outside 0..{MAX_FPS} (and must be above 0)")));
        }
        if !start.is_finite() || !end.is_finite() {
            return Err(crate::SceneError::value("animation.start", "start and end must be finite"));
        }
        if end < start {
            return Err(crate::SceneError::value("animation.end", format!("{end} is before the start {start}")));
        }
        if (end - start) * fps >= MAX_FRAMES as f32 {
            return Err(crate::SceneError::value("animation.end", format!("the timeline would hold more than {MAX_FRAMES} frames")));
        }
        Ok(())
    }
}

/// Keys on one target.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Track {
    /// Short id, unique among the tracks (`track1`, `track2`, ...).
    pub id: String,
    /// What the keys drive.
    pub target: Target,
    /// Keys in time order.
    pub keys: Vec<Key>,
}

/// One key: a value at a time and how the motion leaves it for the next key.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Key {
    /// Short id, unique within the track (`key1`, `key2`, ...).
    pub id: String,
    /// Seconds.
    pub time: f32,
    /// The value (a number, three numbers, or a quaternion x, y, z, w for rotations).
    pub value: KeyValue,
    /// Interpolation from this key to the next. Default smooth.
    #[serde(default, skip_serializing_if = "Interpolation::is_smooth")]
    pub interpolation: Interpolation,
}

/// How a key moves on to the next one.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Interpolation {
    /// Hold the value until the next key.
    Step,
    /// Straight line (slerp for rotations).
    Linear,
    /// Monotone cubic through the keys: passes interior keys without stopping and never overshoots them.
    #[default]
    Smooth,
    /// Eases out of this key and into the next, stopping at both.
    Ease,
}

impl Interpolation {
    fn is_smooth(&self) -> bool {
        *self == Interpolation::Smooth
    }

    /// Every interpolation name.
    pub const NAMES: [&'static str; 4] = ["step", "linear", "smooth", "ease"];
}

/// A key's value: one number (scalars and switches), three (vectors and colours) or four (rotations). Stored as a
/// plain number when there is one, else as an array.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct KeyValue(pub Vec<f32>);

impl KeyValue {
    /// One number.
    pub fn scalar(v: f32) -> Self {
        Self(vec![v])
    }

    /// The first number (0 when empty).
    pub fn first(&self) -> f32 {
        self.0.first().copied().unwrap_or(0.0)
    }

    /// As JSON: a number or an array.
    pub fn to_json(&self) -> serde_json::Value {
        serde_json::to_value(self).unwrap_or(serde_json::Value::Null)
    }
}

impl Serialize for KeyValue {
    fn serialize<S: Serializer>(&self, s: S) -> Result<S::Ok, S::Error> {
        if self.0.len() == 1 { self.0[0].serialize(s) } else { self.0.serialize(s) }
    }
}

impl<'de> Deserialize<'de> for KeyValue {
    fn deserialize<D: Deserializer<'de>>(d: D) -> Result<Self, D::Error> {
        #[derive(Deserialize)]
        #[serde(untagged)]
        enum Raw {
            One(f32),
            Switch(bool),
            Many(Vec<f32>),
        }
        Ok(match Raw::deserialize(d)? {
            Raw::One(v) => KeyValue(vec![v]),
            Raw::Switch(b) => KeyValue(vec![if b { 1.0 } else { 0.0 }]),
            Raw::Many(v) => KeyValue(v),
        })
    }
}
