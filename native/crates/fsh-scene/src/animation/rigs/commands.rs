//! Document commands that add, change and remove rigs, and the one-step helpers.

use serde::{Deserialize, Serialize};
use serde_json::{Map, Value};

use super::range::{self, Range};
use super::Rig;
use crate::command::{full_value, ChangeLevel};
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::tx::Tx;

/// `anim.add_rig` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimAddRig {
    /// The rig with its `kind`; fields left out take their defaults, the times the animation's range (one frame past
    /// its end for turntables, orbits and closed paths, so they loop), the camera the active one and the id the
    /// kind's prefix with the lowest free number. Stored as the full rig.
    pub rig: Value,
    /// Position in the rig list; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

/// `anim.set_rig` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimSetRig {
    /// Rig id.
    pub id: String,
    /// Fields to change, each replacing the current value (null clears an optional field); stored as the full rig.
    pub values: Value,
}

/// `anim.remove_rig` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnimRigRef {
    /// Rig id.
    pub id: String,
}

fn invalid(msg: impl Into<String>) -> SceneError {
    SceneError::InvalidArguments(msg.into())
}

fn parse(v: &Value) -> Result<Rig> {
    serde_json::from_value(v.clone()).map_err(|e| invalid(format!("rig: {e}")))
}

fn prefix(kind: &str) -> &'static str {
    match kind {
        "turntable" => "turntable",
        "orbit" => "orbit",
        _ => "path",
    }
}

fn default_name(kind: &str) -> &'static str {
    match kind {
        "turntable" => "Turntable",
        "orbit" => "Orbit",
        _ => "Camera path",
    }
}

/// The kind's prefix with the lowest free number.
pub(crate) fn fresh_id(doc: &Document, kind: &str) -> String {
    let p = prefix(kind);
    let rigs = &doc.d.animation.rigs;
    (1..).map(|n| format!("{p}{n}")).find(|id| rigs.iter().all(|r| r.id() != id)).unwrap_or_default()
}

fn check_id(id: &str) -> Result<()> {
    let ok = !id.is_empty() && id.len() <= 64 && id.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-');
    if ok {
        Ok(())
    } else {
        Err(SceneError::value("id", "must be 1 to 64 letters, digits, '_' or '-'"))
    }
}

fn index_of(doc: &Document, id: &str) -> Result<usize> {
    doc.d.animation.rigs.iter().position(|r| r.id() == id).ok_or_else(|| SceneError::value("id", format!("there is no rig \"{id}\"")))
}

/// Times a rig takes when none are given: the animation's range, one frame longer when the motion cycles, so the frame
/// after the last would repeat the first.
pub(crate) fn default_times(r: &Range, cyclic: bool) -> (f32, f32) {
    let end = if cyclic { (r.end as f64 + 1.0 / r.fps as f64) as f32 } else { r.end };
    (r.start, end)
}

fn fill(obj: &mut Map<String, Value>, key: &str, v: Value) {
    if !obj.contains_key(key) || obj[key].is_null() {
        obj.insert(key.to_string(), v);
    }
}

/// Completes a partial rig object: times, camera, id and name.
fn complete(doc: &Document, rig: &Value) -> Result<Rig> {
    let mut obj = rig.as_object().cloned().ok_or_else(|| invalid("rig must be an object with a kind"))?;
    let kind = obj.get("kind").and_then(Value::as_str).ok_or_else(|| invalid("rig needs a kind: turntable, orbit or camera_path"))?.to_string();
    let cyclic = kind != "camera_path" || obj.get("closed").and_then(Value::as_bool).unwrap_or(false);
    let (start, end) = default_times(&range::current(doc), cyclic);
    fill(&mut obj, "start", start.into());
    fill(&mut obj, "end", end.into());
    if kind != "turntable" {
        fill(&mut obj, "camera", doc.active_camera_index().into());
    }
    fill(&mut obj, "id", fresh_id(doc, &kind).into());
    if obj.get("id").and_then(Value::as_str) == Some("") {
        obj.insert("id".into(), fresh_id(doc, &kind).into());
    }
    if obj.get("name").and_then(Value::as_str).is_none_or(str::is_empty) {
        obj.insert("name".into(), default_name(&kind).into());
    }
    parse(&Value::Object(obj))
}

/// Checks a rig and inserts it into the list in the step.
pub(crate) fn insert(tx: &mut Tx, rig: Rig, index: Option<usize>) -> Result<()> {
    check_id(rig.id())?;
    rig.validate(tx.doc)?;
    if tx.doc.d.animation.rigs.iter().any(|r| r.id() == rig.id()) {
        return Err(SceneError::value("id", format!("\"{}\" is already used by another rig", rig.id())));
    }
    let list = tx.rigs_mut();
    let at = index.unwrap_or(list.len()).min(list.len());
    list.insert(at, rig);
    Ok(())
}

impl AnimAddRig {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        self.rig = full_value(&complete(doc, &self.rig)?)?;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        insert(tx, parse(&self.rig)?, self.index)?;
        Ok(ChangeLevel::Full)
    }
}

impl AnimSetRig {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let patch = self.values.as_object().ok_or_else(|| invalid("values must be an object"))?;
        let cur = &doc.d.animation.rigs[index_of(doc, &self.id)?];
        let mut base = full_value(cur)?;
        let obj = base.as_object_mut().ok_or_else(|| invalid("rig did not serialise to an object"))?;
        for (k, v) in patch {
            if k == "kind" && v.as_str() != Some(cur.kind()) {
                return Err(SceneError::value("kind", "cannot change a rig's kind; remove it and add another"));
            }
            if k == "id" && v.as_str() != Some(self.id.as_str()) {
                return Err(SceneError::value("id", "cannot change a rig's id"));
            }
            if v.is_null() {
                obj.remove(k);
            } else {
                obj.insert(k.clone(), v.clone());
            }
        }
        self.values = full_value(&parse(&base)?)?;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let rig = parse(&self.values)?;
        if rig.id() != self.id {
            return Err(SceneError::value("id", "cannot change a rig's id"));
        }
        let i = index_of(tx.doc, &self.id)?;
        rig.validate(tx.doc)?;
        tx.rigs_mut()[i] = rig;
        Ok(ChangeLevel::Full)
    }
}

impl AnimRigRef {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let i = index_of(tx.doc, &self.id)?;
        tx.rigs_mut().remove(i);
        Ok(ChangeLevel::Full)
    }
}

/// History merge target of a rig id (FNV-1a), so continuous edits of one rig merge into one step.
pub(crate) fn merge_target(id: &str) -> u64 {
    id.bytes().fold(0xcbf2_9ce4_8422_2325u64, |h, b| (h ^ b as u64).wrapping_mul(0x0100_0000_01b3))
}
