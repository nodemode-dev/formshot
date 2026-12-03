//! Arguments, resolve and apply of the variant and model set commands (`variant.*`, `model_set.*`); the command
//! table in command.rs names them.

use super::{covered_parts, free_id, lenient_id, lenient_id_opt, VariantSet};
use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::lighting::lenient_keys;
use crate::tx::Tx;
use fsh_core::NodeId;
use serde::{Deserialize, Deserializer, Serialize, Serializer};
use std::collections::BTreeSet;

/// An optional list of node ids given as numbers or decimal strings.
mod keys_opt {
    use super::*;

    pub fn serialize<S: Serializer>(k: &Option<Vec<NodeId>>, s: S) -> core::result::Result<S::Ok, S::Error> {
        k.as_ref().map(|v| v.iter().map(|k| k.raw()).collect::<Vec<_>>()).serialize(s)
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> core::result::Result<Option<Vec<NodeId>>, D::Error> {
        #[derive(Deserialize)]
        struct Wrap(#[serde(with = "lenient_keys")] Vec<NodeId>);
        Ok(Option::<Wrap>::deserialize(d)?.map(|w| w.0))
    }
}

/// `variant.add_set` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantAddSet {
    /// Id of the new set; `set1`, `set2`, ... when absent.
    #[serde(default, deserialize_with = "lenient_id_opt", skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name.
    pub name: String,
    /// Covered parts; a group stands for its descendant parts.
    #[serde(default, with = "lenient_keys")]
    pub parts: Vec<NodeId>,
    /// Position among the sets; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

/// `variant.set_set` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantSetSet {
    /// Set id.
    #[serde(deserialize_with = "lenient_id")]
    pub set: String,
    /// New name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// New covered parts; variant entries for parts no longer covered are dropped.
    #[serde(default, with = "keys_opt", skip_serializing_if = "Option::is_none")]
    pub parts: Option<Vec<NodeId>>,
}

/// `variant.remove_set` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantSetRef {
    /// Set id.
    #[serde(deserialize_with = "lenient_id")]
    pub set: String,
}

pub(crate) fn clean_name(name: &str, field: &str) -> Result<String> {
    let n = name.trim();
    if n.is_empty() {
        return Err(SceneError::value(field, "must not be empty"));
    }
    Ok(n.to_string())
}

fn clean_id(id: &str) -> Result<()> {
    if id.trim().is_empty() || id.len() > 64 || id.chars().any(char::is_whitespace) {
        return Err(SceneError::value("id", format!("{id:?} must be 1 to 64 characters without spaces")));
    }
    Ok(())
}

fn existing_nodes(doc: &Document, ids: &[NodeId]) -> Result<Vec<NodeId>> {
    let mut out = Vec::new();
    for id in ids {
        doc.get_node(*id)?;
        if !out.contains(id) {
            out.push(*id);
        }
    }
    Ok(out)
}

pub(crate) fn set_index(doc: &Document, set: &str) -> Result<usize> {
    doc.d.variants.sets.iter().position(|s| s.id == set).ok_or_else(|| SceneError::value("set", format!("no variant set {set:?}")))
}

impl VariantAddSet {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        if self.id.is_none() {
            self.id = Some(free_id("set", doc.d.variants.sets.iter().map(|s| s.id.as_str())));
        }
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let id = self.id.clone().ok_or_else(crate::command::unresolved)?;
        clean_id(&id)?;
        if tx.doc.d.variants.set(&id).is_some() {
            return Err(SceneError::value("id", format!("a variant set {id:?} already exists")));
        }
        let set = VariantSet {
            id,
            name: clean_name(&self.name, "name")?,
            parts: existing_nodes(tx.doc, &self.parts)?,
            variants: Vec::new(),
            active: None,
        };
        let sets = &mut tx.variants_mut().sets;
        let at = self.index.unwrap_or(sets.len()).min(sets.len());
        sets.insert(at, set);
        Ok(ChangeLevel::None)
    }
}

impl VariantSetSet {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let i = set_index(tx.doc, &self.set)?;
        let mut set = tx.doc.d.variants.sets[i].clone();
        if let Some(n) = &self.name {
            set.name = clean_name(n, "name")?;
        }
        if let Some(p) = &self.parts {
            set.parts = existing_nodes(tx.doc, p)?;
            let covered: BTreeSet<NodeId> = covered_parts(tx.doc, &set).into_iter().collect();
            for v in &mut set.variants {
                v.materials.retain(|pm| covered.contains(&pm.part));
            }
        }
        tx.variants_mut().sets[i] = set;
        Ok(ChangeLevel::None)
    }
}

impl VariantSetRef {
    pub(crate) fn apply_remove(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let i = set_index(tx.doc, &self.set)?;
        tx.variants_mut().sets.remove(i);
        Ok(ChangeLevel::None)
    }
}
