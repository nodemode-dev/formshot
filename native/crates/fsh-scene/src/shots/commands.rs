//! Shot commands of the document's command table: arguments, resolve (fills ids and captures state, so redo and
//! journal replay repeat exactly) and apply.

use super::{apply_shot, Include, Shot, Shots};
use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::ser;
use crate::tx::Tx;
use fsh_core::NodeId;
use serde::{Deserialize, Serialize};
use serde_json::Value;

const MAX_ID: usize = 64;

/// `shot.add` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ShotAdd {
    /// Id for the new shot; the lowest free `shot<n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name; `Shot <n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// Include flags: an object of the flags to change from all on, or a list of the parts to include.
    #[serde(default, skip_serializing_if = "Value::is_null")]
    pub include: Value,
    /// Position in the list; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
    /// The captured shot, filled when the command is resolved.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub shot: Option<Box<Shot>>,
}

/// `shot.update` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ShotUpdate {
    /// Shot.
    pub id: String,
    /// Include flags to change at the same time (an object of flags or a list of the parts to include).
    #[serde(default, skip_serializing_if = "Value::is_null")]
    pub include: Value,
    /// The recaptured shot, filled when the command is resolved.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub shot: Option<Box<Shot>>,
}

/// `shot.set` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ShotSet {
    /// Shot.
    pub id: String,
    /// New name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// Include flags to change (stored in history as the full set).
    #[serde(default, skip_serializing_if = "Value::is_null")]
    pub include: Value,
}

/// Arguments naming one shot.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ShotRef {
    /// Shot.
    pub id: String,
}

/// `shot.move` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ShotMove {
    /// Shot.
    pub id: String,
    /// New position in the list (clamped to the end).
    pub index: usize,
}

/// `shot.duplicate` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ShotDuplicate {
    /// Shot to copy.
    pub id: String,
    /// Id of the copy; the lowest free `shot<n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub new_id: Option<String>,
    /// Name of the copy; the original's name with " copy" when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
}

/// `shot.apply` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ShotApply {
    /// Shot.
    pub id: String,
    /// Nodes the shot names that the document no longer has (skipped), filled when the command is resolved.
    #[serde(default, with = "ser::key_vec", skip_serializing_if = "Vec::is_empty")]
    pub skipped: Vec<NodeId>,
}

fn shots(doc: &Document) -> &Shots {
    &doc.data().shots
}

fn existing<'a>(doc: &'a Document, id: &str) -> Result<&'a Shot> {
    shots(doc).get(id).ok_or_else(|| super::unknown(id))
}

fn check_new_id(doc: &Document, id: &str) -> Result<()> {
    if id.trim().is_empty() || id.len() > MAX_ID || id.chars().any(char::is_control) {
        return Err(SceneError::value("id", format!("a shot id is 1 to {MAX_ID} characters without control characters")));
    }
    if shots(doc).get(id).is_some() {
        return Err(SceneError::value("id", format!("a shot already has the id \"{id}\"")));
    }
    Ok(())
}

fn clean_name(name: &str) -> Result<String> {
    let n = name.trim();
    if n.is_empty() {
        return Err(SceneError::value("name", "must not be empty"));
    }
    Ok(n.to_string())
}

/// Include flags from an object of changes over `base`, or from a list naming the parts that are on.
fn include_from(base: Include, v: &Value) -> Result<Include> {
    match v {
        Value::Null => Ok(base),
        Value::Array(names) => {
            let mut inc = serde_json::Map::new();
            for f in Include::FIELDS {
                inc.insert(f.into(), Value::Bool(false));
            }
            for n in names {
                let name = n.as_str().filter(|s| Include::FIELDS.contains(s)).ok_or_else(|| {
                    SceneError::value("include", format!("{n} is not one of {}", Include::FIELDS.join(", ")))
                })?;
                inc.insert(name.into(), Value::Bool(true));
            }
            serde_json::from_value(Value::Object(inc)).map_err(|e| SceneError::value("include", e.to_string()))
        }
        Value::Object(_) => crate::command::patched(&base, v).map_err(|e| SceneError::value("include", e.to_string())),
        _ => Err(SceneError::value("include", "must be an object of flags or a list of part names")),
    }
}

fn full_include(inc: Include) -> Value {
    serde_json::to_value(inc).unwrap_or(Value::Null)
}

impl ShotAdd {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        if let Some(s) = &self.shot {
            s.validate()?;
            check_new_id(doc, &s.id)?;
            return Ok(());
        }
        let id = match self.id.take() {
            Some(id) => {
                check_new_id(doc, &id)?;
                id
            }
            None => shots(doc).free_id(),
        };
        let name = match self.name.take() {
            Some(n) => clean_name(&n)?,
            None => format!("Shot {}", shots(doc).list.len() + 1),
        };
        let include = include_from(Include::default(), &self.include)?;
        self.include = Value::Null;
        self.shot = Some(Box::new(Shot::capture(doc, id, name, include)));
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let shot = self.shot.as_deref().ok_or_else(crate::command::unresolved)?;
        shot.validate()?;
        check_new_id(tx.doc, &shot.id)?;
        let list = &mut tx.shots_mut().list;
        let at = self.index.unwrap_or(list.len()).min(list.len());
        list.insert(at, shot.clone());
        Ok(ChangeLevel::None)
    }
}

impl ShotUpdate {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let cur = existing(doc, &self.id)?;
        let include = include_from(cur.include, &self.include)?;
        let (id, name) = (cur.id.clone(), cur.name.clone());
        self.include = Value::Null;
        self.shot = Some(Box::new(Shot::capture(doc, id, name, include)));
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let shot = self.shot.as_deref().ok_or_else(crate::command::unresolved)?;
        shot.validate()?;
        let at = shots(tx.doc).index_of(&self.id).ok_or_else(|| super::unknown(&self.id))?;
        if shot.id != self.id {
            return Err(SceneError::value("shot.id", "the recaptured shot must keep its id"));
        }
        tx.shots_mut().list[at] = shot.clone();
        Ok(ChangeLevel::None)
    }
}

impl ShotSet {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let cur = existing(doc, &self.id)?;
        if self.name.is_none() && self.include.is_null() {
            return Err(SceneError::InvalidArguments("shot.set needs name or include (shot.update recaptures the state)".into()));
        }
        let name = match &self.name {
            Some(n) => clean_name(n)?,
            None => cur.name.clone(),
        };
        let include = include_from(cur.include, &self.include)?;
        self.name = Some(name);
        self.include = full_include(include);
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let at = shots(tx.doc).index_of(&self.id).ok_or_else(|| super::unknown(&self.id))?;
        let name = self.name.as_deref().map(clean_name).transpose()?;
        let include = include_from(shots(tx.doc).list[at].include, &self.include)?;
        let shot = &mut tx.shots_mut().list[at];
        if let Some(n) = name {
            shot.name = n;
        }
        shot.include = include;
        Ok(ChangeLevel::None)
    }
}

/// `shot.remove`.
pub(crate) fn apply_remove(tx: &mut Tx, a: &ShotRef) -> Result<ChangeLevel> {
    let at = shots(tx.doc).index_of(&a.id).ok_or_else(|| super::unknown(&a.id))?;
    tx.shots_mut().list.remove(at);
    Ok(ChangeLevel::None)
}

impl ShotMove {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let from = shots(tx.doc).index_of(&self.id).ok_or_else(|| super::unknown(&self.id))?;
        let list = &mut tx.shots_mut().list;
        let shot = list.remove(from);
        let to = self.index.min(list.len());
        list.insert(to, shot);
        Ok(ChangeLevel::None)
    }
}

impl ShotDuplicate {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let cur = existing(doc, &self.id)?;
        let name = match &self.name {
            Some(n) => clean_name(n)?,
            None => format!("{} copy", cur.name),
        };
        let new_id = match self.new_id.take() {
            Some(id) => {
                check_new_id(doc, &id)?;
                id
            }
            None => shots(doc).free_id(),
        };
        self.name = Some(name);
        self.new_id = Some(new_id);
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let new_id = self.new_id.clone().ok_or_else(crate::command::unresolved)?;
        check_new_id(tx.doc, &new_id)?;
        let at = shots(tx.doc).index_of(&self.id).ok_or_else(|| super::unknown(&self.id))?;
        let mut copy = shots(tx.doc).list[at].clone();
        copy.id = new_id;
        if let Some(n) = &self.name {
            copy.name = clean_name(n)?;
        }
        tx.shots_mut().list.insert(at + 1, copy);
        Ok(ChangeLevel::None)
    }
}

impl ShotApply {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        self.skipped = existing(doc, &self.id)?.missing(doc);
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        apply_shot(tx, &self.id)
    }
}

/// What a resolved shot command answers beyond the engine's usual reply: the shot id it made (`shot.add`,
/// `shot.duplicate`) and the nodes `shot.apply` skipped because they are gone.
pub fn answer(cmd: &crate::command::Command) -> Option<Value> {
    use crate::command::Command;
    match cmd {
        Command::ShotAdd(a) => a.shot.as_ref().map(|s| serde_json::json!({"shot": s.id})),
        Command::ShotDuplicate(a) => a.new_id.as_ref().map(|id| serde_json::json!({"shot": id})),
        Command::ShotApply(a) => Some(serde_json::json!({
            "shot": a.id,
            "skipped": a.skipped.iter().map(|n| n.raw().to_string()).collect::<Vec<_>>(),
        })),
        _ => None,
    }
}
