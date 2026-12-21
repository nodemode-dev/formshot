//! Arguments, resolve and apply of the keyed animation commands (`anim.set`, `anim.key`, `anim.set_key`,
//! `anim.remove_key`, `anim.move_key`, `anim.remove_track`, `anim.set_track`, `anim.clear`); the command table in
//! command.rs names them.

use super::{sample_target, Animation, Interpolation, Key, KeyValue, Target, Track};
use crate::command::{ChangeLevel, MergeKey};
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::tx::Tx;
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// Two keys closer than this (seconds) are at the same time.
pub const SAME_TIME: f32 = 1.0e-4;

/// `anim.set` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimSet {
    /// Frames per second.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub fps: Option<f32>,
    /// Start of the timeline, seconds.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub start: Option<f32>,
    /// End of the timeline, seconds.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub end: Option<f32>,
}

/// `anim.key` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimKey {
    /// What to key.
    pub target: Target,
    /// Seconds.
    pub time: f32,
    /// The value; the target's value in the document as evaluated at `time` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub value: Option<Value>,
    /// Interpolation to the next key; smooth for a new key, unchanged for a key replaced at the same time.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub interpolation: Option<Interpolation>,
    /// Track id; the target's track, or a new id, when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub track: Option<String>,
    /// Key id; the key already at `time`, or a new id, when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
}

/// `anim.set_key` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimSetKey {
    /// Track id (or give `target`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub track: Option<String>,
    /// The track's target (instead of `track`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub target: Option<Target>,
    /// Key id (or give `at`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub key: Option<String>,
    /// Time of the key, within half a frame (instead of `key`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub at: Option<f32>,
    /// New time, seconds.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub time: Option<f32>,
    /// New value.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub value: Option<Value>,
    /// New interpolation.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub interpolation: Option<Interpolation>,
}

/// `anim.remove_key` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimKeyRef {
    /// Track id (or give `target`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub track: Option<String>,
    /// The track's target (instead of `track`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub target: Option<Target>,
    /// Key id (or give `at`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub key: Option<String>,
    /// Time of the key, within half a frame (instead of `key`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub at: Option<f32>,
}

/// `anim.move_key` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimMoveKey {
    /// Track id (or give `target`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub track: Option<String>,
    /// The track's target (instead of `track`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub target: Option<Target>,
    /// Key id (or give `at`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub key: Option<String>,
    /// Time of the key, within half a frame (instead of `key`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub at: Option<f32>,
    /// New time, seconds.
    pub time: f32,
}

/// `anim.remove_track` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimTrackRef {
    /// Track id (or give `target`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub track: Option<String>,
    /// The track's target (instead of `track`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub target: Option<Target>,
}

/// One key of `anim.set_track`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TrackKey {
    /// Seconds.
    pub time: f32,
    /// The value, as for `anim.key`.
    pub value: Value,
    /// Interpolation to the next key; smooth when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub interpolation: Option<Interpolation>,
}

/// Most keys one `anim.set_track` may carry.
pub const MAX_TRACK_KEYS: usize = 100_000;

/// `anim.set_track` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimSetTrack {
    /// What the keys drive.
    pub target: Target,
    /// Every key of the track, replacing the keys it had; times must differ.
    pub keys: Vec<TrackKey>,
    /// Track id; the target's track, or a new id, when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub track: Option<String>,
}

/// `anim.clear` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimClear {
    /// Also remove the rigs and reset the timeline, leaving no animation at all.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub all: bool,
}

/// The lowest free id `<prefix><n>` (n from 1) among `taken`.
pub(crate) fn next_id<'a>(prefix: &str, taken: impl Iterator<Item = &'a str> + Clone) -> String {
    (1..).map(|n| format!("{prefix}{n}")).find(|c| !taken.clone().any(|t| t == c)).unwrap_or_default()
}

fn no_track(what: &str) -> SceneError {
    SceneError::InvalidArguments(format!("no animation track {what}"))
}

fn no_key(what: &str) -> SceneError {
    SceneError::InvalidArguments(format!("no key {what}"))
}

fn check_time(field: &str, t: f32) -> Result<()> {
    if t.is_finite() { Ok(()) } else { Err(SceneError::value(field, "must be a finite number of seconds")) }
}

fn resolve_track(doc: &Document, track: &mut Option<String>, target: &mut Option<Target>) -> Result<()> {
    let a = &doc.d.animation;
    let id = match (track.as_deref(), target.as_ref()) {
        (Some(id), _) => a.track(id).map(|t| t.id.clone()).ok_or_else(|| no_track(&format!("{id:?}")))?,
        (None, Some(t)) => a.track_for(t).map(|t| t.id.clone()).ok_or_else(|| no_track(&format!("keys {}", t.label())))?,
        (None, None) => return Err(SceneError::InvalidArguments("give track or target".into())),
    };
    *track = Some(id);
    *target = None;
    Ok(())
}

fn resolve_key(doc: &Document, track: &str, key: &mut Option<String>, at: &mut Option<f32>) -> Result<()> {
    let a = &doc.d.animation;
    let t = a.track(track).ok_or_else(|| no_track(&format!("{track:?}")))?;
    let id = match (key.as_deref(), *at) {
        (Some(id), _) => t.keys.iter().find(|k| k.id == id).map(|k| k.id.clone()).ok_or_else(|| no_key(&format!("{id:?} in {track}")))?,
        (None, Some(time)) => {
            let half = 0.5 / a.rate();
            t.keys
                .iter()
                .filter(|k| (k.time - time).abs() <= half)
                .min_by(|x, y| (x.time - time).abs().total_cmp(&(y.time - time).abs()))
                .map(|k| k.id.clone())
                .ok_or_else(|| no_key(&format!("at {time} s in {track}")))?
        }
        (None, None) => return Err(SceneError::InvalidArguments("give key or at".into())),
    };
    *key = Some(id);
    *at = None;
    Ok(())
}

fn hash_target(parts: &[&str]) -> u64 {
    let mut h: u64 = 0xcbf2_9ce4_8422_2325;
    for p in parts {
        for b in p.bytes().chain(std::iter::once(0)) {
            h ^= b as u64;
            h = h.wrapping_mul(0x0100_0000_01b3);
        }
    }
    h
}

fn key_merge(command: &'static str, track: &Option<String>, key: &Option<String>) -> Option<MergeKey> {
    Some(MergeKey { command, target: hash_target(&[track.as_deref().unwrap_or(""), key.as_deref().unwrap_or("")]) })
}

fn track_mut<'a>(a: &'a mut Animation, id: &str) -> Result<&'a mut Track> {
    a.tracks.iter_mut().find(|t| t.id == id).ok_or_else(|| no_track(&format!("{id:?}")))
}

fn sort_keys(t: &mut Track) {
    t.keys.sort_by(|a, b| a.time.total_cmp(&b.time));
}

fn clash(t: &Track, id: &str, time: f32) -> Result<()> {
    match t.keys.iter().find(|k| k.id != id && (k.time - time).abs() < SAME_TIME) {
        Some(k) => Err(SceneError::value("time", format!("key {} of {} already sits at {time} s", k.id, t.id))),
        None => Ok(()),
    }
}

impl AnimSet {
    pub(crate) fn resolve(&mut self, doc: &Document) {
        let a = &doc.d.animation;
        self.fps = Some(self.fps.unwrap_or(a.fps));
        self.start = Some(self.start.unwrap_or(a.start));
        self.end = Some(self.end.unwrap_or(a.end));
    }

    pub(crate) fn merge_key(&self) -> Option<MergeKey> {
        Some(MergeKey { command: "anim.set", target: 0 })
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let cur = &tx.doc.d.animation;
        let (fps, start, end) = (self.fps.unwrap_or(cur.fps), self.start.unwrap_or(cur.start), self.end.unwrap_or(cur.end));
        Animation::validate_timeline(fps, start, end)?;
        let a = tx.animation_mut();
        a.fps = fps;
        a.start = start;
        a.end = end;
        Ok(ChangeLevel::Full)
    }
}

impl AnimKey {
    pub(crate) fn resolve(&mut self, doc: &Document) -> Result<()> {
        check_time("time", self.time)?;
        self.target.check(&doc.d)?;
        let value = match &self.value {
            Some(v) => self.target.parse_value(v)?,
            None => sample_target(doc, &self.target, self.time)?,
        };
        self.target.check_value(&doc.d, &value)?;
        self.value = Some(value.to_json());
        let a = &doc.d.animation;
        let existing = match &self.track {
            Some(id) => match a.track(id) {
                Some(t) if t.target != self.target => {
                    return Err(SceneError::InvalidArguments(format!("track {id} keys {}, not {}", t.target.label(), self.target.label())))
                }
                Some(t) => Some(t),
                None if a.track_for(&self.target).is_some() => {
                    return Err(SceneError::InvalidArguments(format!("{} already has a track", self.target.label())))
                }
                None => None,
            },
            None => a.track_for(&self.target),
        };
        self.track = Some(match existing {
            Some(t) => t.id.clone(),
            None => self.track.clone().unwrap_or_else(|| next_id("track", a.tracks.iter().map(|t| t.id.as_str()))),
        });
        let keys: &[Key] = existing.map(|t| t.keys.as_slice()).unwrap_or(&[]);
        let same = keys.iter().find(|k| (k.time - self.time).abs() < SAME_TIME);
        if self.id.is_none() {
            self.id = Some(match same {
                Some(k) => k.id.clone(),
                None => next_id("key", keys.iter().map(|k| k.id.as_str())),
            });
        }
        if self.interpolation.is_none() {
            self.interpolation = Some(same.filter(|k| Some(&k.id) == self.id.as_ref()).map(|k| k.interpolation).unwrap_or_default());
        }
        Ok(())
    }

    pub(crate) fn merge_key(&self) -> Option<MergeKey> {
        key_merge("anim.key", &self.track, &self.id)
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let (Some(track), Some(id), Some(raw)) = (&self.track, &self.id, &self.value) else {
            return Err(crate::command::unresolved());
        };
        check_time("time", self.time)?;
        let value = self.target.parse_value(raw)?;
        self.target.check_value(&tx.doc.d, &value)?;
        let interpolation = self.interpolation.unwrap_or_default();
        let a = tx.animation_mut();
        if !a.tracks.iter().any(|t| t.id == *track) {
            a.tracks.push(Track { id: track.clone(), target: self.target.clone(), keys: Vec::new() });
        }
        let t = track_mut(a, track)?;
        clash(t, id, self.time)?;
        match t.keys.iter_mut().find(|k| k.id == *id) {
            Some(k) => {
                k.time = self.time;
                k.value = value;
                k.interpolation = interpolation;
            }
            None => t.keys.push(Key { id: id.clone(), time: self.time, value, interpolation }),
        }
        sort_keys(t);
        Ok(ChangeLevel::Full)
    }
}

impl AnimSetKey {
    pub(crate) fn resolve(&mut self, doc: &Document) -> Result<()> {
        resolve_track(doc, &mut self.track, &mut self.target)?;
        let track = self.track.clone().unwrap_or_default();
        resolve_key(doc, &track, &mut self.key, &mut self.at)?;
        if let Some(v) = &self.value {
            let t = doc.d.animation.track(&track).ok_or_else(|| no_track(&format!("{track:?}")))?;
            self.value = Some(t.target.parse_value(v)?.to_json());
        }
        Ok(())
    }

    pub(crate) fn merge_key(&self) -> Option<MergeKey> {
        key_merge("anim.set_key", &self.track, &self.key)
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let (Some(track), Some(id)) = (&self.track, &self.key) else { return Err(crate::command::unresolved()) };
        let t = tx.doc.d.animation.track(track).ok_or_else(|| no_track(&format!("{track:?}")))?;
        let value = match &self.value {
            Some(v) => {
                let kv: KeyValue = t.target.parse_value(v)?;
                t.target.check_value(&tx.doc.d, &kv)?;
                Some(kv)
            }
            None => None,
        };
        if let Some(time) = self.time {
            check_time("time", time)?;
        }
        let t = track_mut(tx.animation_mut(), track)?;
        if let Some(time) = self.time {
            clash(t, id, time)?;
        }
        let k = t.keys.iter_mut().find(|k| k.id == *id).ok_or_else(|| no_key(&format!("{id:?} in {track}")))?;
        if let Some(time) = self.time {
            k.time = time;
        }
        if let Some(v) = value {
            k.value = v;
        }
        if let Some(i) = self.interpolation {
            k.interpolation = i;
        }
        sort_keys(t);
        Ok(ChangeLevel::Full)
    }
}

impl AnimKeyRef {
    pub(crate) fn resolve(&mut self, doc: &Document) -> Result<()> {
        resolve_track(doc, &mut self.track, &mut self.target)?;
        let track = self.track.clone().unwrap_or_default();
        resolve_key(doc, &track, &mut self.key, &mut self.at)
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let (Some(track), Some(id)) = (&self.track, &self.key) else { return Err(crate::command::unresolved()) };
        let a = tx.animation_mut();
        let t = track_mut(a, track)?;
        let before = t.keys.len();
        t.keys.retain(|k| k.id != *id);
        if t.keys.len() == before {
            return Err(no_key(&format!("{id:?} in {track}")));
        }
        if t.keys.is_empty() {
            a.tracks.retain(|t| t.id != *track);
        }
        Ok(ChangeLevel::Full)
    }
}

impl AnimMoveKey {
    pub(crate) fn resolve(&mut self, doc: &Document) -> Result<()> {
        resolve_track(doc, &mut self.track, &mut self.target)?;
        let track = self.track.clone().unwrap_or_default();
        resolve_key(doc, &track, &mut self.key, &mut self.at)
    }

    pub(crate) fn merge_key(&self) -> Option<MergeKey> {
        key_merge("anim.move_key", &self.track, &self.key)
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let (Some(track), Some(id)) = (&self.track, &self.key) else { return Err(crate::command::unresolved()) };
        check_time("time", self.time)?;
        let t = track_mut(tx.animation_mut(), track)?;
        clash(t, id, self.time)?;
        let k = t.keys.iter_mut().find(|k| k.id == *id).ok_or_else(|| no_key(&format!("{id:?} in {track}")))?;
        k.time = self.time;
        sort_keys(t);
        Ok(ChangeLevel::Full)
    }
}

impl AnimTrackRef {
    pub(crate) fn resolve(&mut self, doc: &Document) -> Result<()> {
        resolve_track(doc, &mut self.track, &mut self.target)
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let Some(track) = &self.track else { return Err(crate::command::unresolved()) };
        if tx.doc.d.animation.track(track).is_none() {
            return Err(no_track(&format!("{track:?}")));
        }
        tx.animation_mut().tracks.retain(|t| t.id != *track);
        Ok(ChangeLevel::Full)
    }
}

impl AnimSetTrack {
    fn keys(&self, doc: &Document) -> Result<Vec<Key>> {
        if self.keys.is_empty() {
            return Err(SceneError::value("keys", "give at least one key (anim.remove_track removes a track)"));
        }
        if self.keys.len() > MAX_TRACK_KEYS {
            return Err(SceneError::value("keys", format!("{} keys; at most {MAX_TRACK_KEYS}", self.keys.len())));
        }
        let mut keys = Vec::with_capacity(self.keys.len());
        for (i, k) in self.keys.iter().enumerate() {
            check_time("keys.time", k.time)?;
            let value = self.target.parse_value(&k.value)?;
            self.target.check_value(&doc.d, &value)?;
            keys.push(Key { id: format!("key{}", i + 1), time: k.time, value, interpolation: k.interpolation.unwrap_or_default() });
        }
        keys.sort_by(|a, b| a.time.total_cmp(&b.time));
        if let Some(w) = keys.windows(2).find(|w| (w[1].time - w[0].time).abs() < SAME_TIME) {
            return Err(SceneError::value("keys", format!("two keys sit at {} s", w[0].time)));
        }
        Ok(keys)
    }

    pub(crate) fn resolve(&mut self, doc: &Document) -> Result<()> {
        self.target.check(&doc.d)?;
        self.keys(doc)?;
        let a = &doc.d.animation;
        let existing = a.track_for(&self.target);
        self.track = Some(match (existing, &self.track) {
            (Some(t), Some(id)) if t.id != *id => {
                return Err(SceneError::InvalidArguments(format!("{} already has track {}", self.target.label(), t.id)))
            }
            (Some(t), _) => t.id.clone(),
            (None, Some(id)) if a.track(id).is_some() => {
                return Err(SceneError::InvalidArguments(format!("track {id} keys another target")))
            }
            (None, Some(id)) => id.clone(),
            (None, None) => next_id("track", a.tracks.iter().map(|t| t.id.as_str())),
        });
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let Some(track) = &self.track else { return Err(crate::command::unresolved()) };
        let keys = self.keys(&*tx.doc)?;
        let a = tx.animation_mut();
        match a.tracks.iter_mut().find(|t| t.id == *track) {
            Some(t) if t.target != self.target => return Err(SceneError::InvalidArguments(format!("track {track} keys another target"))),
            Some(t) => t.keys = keys,
            None => a.tracks.push(Track { id: track.clone(), target: self.target.clone(), keys }),
        }
        Ok(ChangeLevel::Full)
    }
}

impl AnimClear {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let a = tx.animation_mut();
        if self.all {
            *a = Animation::default();
        } else {
            a.tracks.clear();
        }
        Ok(ChangeLevel::Full)
    }
}
