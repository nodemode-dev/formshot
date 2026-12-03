//! Arguments, resolve and apply of the variant and model set commands (`variant.*`, `model_set.*`); the command
//! table in command.rs names them.

use super::{covered_parts, free_id, lenient_id, lenient_id_opt, ModelSet, PartMaterial, Variant, VariantSet};
use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::lighting::lenient_keys;
use crate::node::NodeKind;
use crate::tx::Tx;
use fsh_core::{MaterialKey, NodeId};
use serde::{Deserialize, Deserializer, Serialize, Serializer};
use serde_json::Value;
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

/// `variant.add` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantAdd {
    /// Set id.
    #[serde(deserialize_with = "lenient_id")]
    pub set: String,
    /// Id of the new variant; `variant1`, `variant2`, ... within the set when absent.
    #[serde(default, deserialize_with = "lenient_id_opt", skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name.
    pub name: String,
    /// One material key for every covered part, an object from part (or group) id to material key (null for the
    /// default material), or a list of `{part, material}`; stored as the list. Absent: an empty variant.
    #[serde(default, skip_serializing_if = "Value::is_null")]
    pub materials: Value,
    /// Position in the set; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

/// `variant.set` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantChange {
    /// Set id.
    #[serde(deserialize_with = "lenient_id")]
    pub set: String,
    /// Variant id.
    #[serde(deserialize_with = "lenient_id")]
    pub id: String,
    /// New name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// New materials, replacing the old ones (the forms of `variant.add`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub materials: Option<Value>,
}

/// `variant.remove` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantRef {
    /// Set id.
    #[serde(deserialize_with = "lenient_id")]
    pub set: String,
    /// Variant id.
    #[serde(deserialize_with = "lenient_id")]
    pub id: String,
}

/// `variant.move` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantMove {
    /// Set id.
    #[serde(deserialize_with = "lenient_id")]
    pub set: String,
    /// Variant to move within the set; without it the set itself moves among the sets.
    #[serde(default, deserialize_with = "lenient_id_opt", skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// New position.
    pub index: usize,
}

/// `variant.capture` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantCapture {
    /// Set id.
    #[serde(deserialize_with = "lenient_id")]
    pub set: String,
    /// Id of the new variant; `variant1`, `variant2`, ... within the set when absent.
    #[serde(default, deserialize_with = "lenient_id_opt", skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name; `Variant <n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// Position in the set; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

impl VariantCapture {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let Some(set) = doc.d.variants.set(&self.set) else { return Ok(()) };
        if self.id.is_none() {
            self.id = Some(free_id("variant", set.variants.iter().map(|v| v.id.as_str())));
        }
        if self.name.is_none() {
            self.name = Some(format!("Variant {}", set.variants.len() + 1));
        }
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let si = set_index(tx.doc, &self.set)?;
        let id = self.id.clone().ok_or_else(crate::command::unresolved)?;
        clean_id(&id)?;
        let set = &tx.doc.d.variants.sets[si];
        if set.variant(&id).is_some() {
            return Err(SceneError::value("id", format!("set {:?} already has a variant {id:?}", set.id)));
        }
        let parts = covered_parts(tx.doc, set);
        if parts.is_empty() {
            return Err(SceneError::value("set", format!("set {:?} covers no parts to capture", set.id)));
        }
        let mut materials: Vec<PartMaterial> =
            parts.iter().map(|p| PartMaterial { part: *p, material: tx.doc.node(*p).and_then(|n| n.material()) }).collect();
        materials.sort_by_key(|pm| pm.part);
        let name = clean_name(self.name.as_deref().unwrap_or(""), "name")?;
        let set = &mut tx.variants_mut().sets[si];
        let at = self.index.unwrap_or(set.variants.len()).min(set.variants.len());
        set.variants.insert(at, Variant { id: id.clone(), name, materials });
        set.active = Some(id);
        Ok(ChangeLevel::None)
    }
}

/// `variant.select` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct VariantSelect {
    /// Set id.
    #[serde(deserialize_with = "lenient_id")]
    pub set: String,
    /// Variant id.
    #[serde(deserialize_with = "lenient_id")]
    pub variant: String,
}

impl VariantSelect {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        super::apply_variant(tx, &self.set, &self.variant)
    }
}

/// `model_set.add` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ModelSetAdd {
    /// Id of the new model set; `model1`, `model2`, ... when absent.
    #[serde(default, deserialize_with = "lenient_id_opt", skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name.
    pub name: String,
    /// Nodes it shows; when absent, the visible product nodes now (see [`default_model_nodes`]).
    #[serde(default, with = "keys_opt", skip_serializing_if = "Option::is_none")]
    pub nodes: Option<Vec<NodeId>>,
    /// Position among the model sets; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

/// `model_set.set` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ModelSetChange {
    /// Model set id.
    #[serde(deserialize_with = "lenient_id")]
    pub id: String,
    /// New name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// New list of nodes it shows.
    #[serde(default, with = "keys_opt", skip_serializing_if = "Option::is_none")]
    pub nodes: Option<Vec<NodeId>>,
}

/// `model_set.remove` and `model_set.select` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ModelSetRef {
    /// Model set id.
    #[serde(deserialize_with = "lenient_id")]
    pub id: String,
}

/// `model_set.move` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ModelSetMove {
    /// Model set id.
    #[serde(deserialize_with = "lenient_id")]
    pub id: String,
    /// New position.
    pub index: usize,
}

/// The nodes a new model set shows by default: for each visible root, a part root itself, or a group root's
/// visible part and group children; lights, cutaways and hidden nodes are left out, so a studio's lights group adds
/// nothing.
pub fn default_model_nodes(doc: &Document) -> Vec<NodeId> {
    let product = |id: &NodeId| doc.node(*id).is_some_and(|n| n.visible && matches!(n.kind, NodeKind::Group | NodeKind::Part { .. }));
    let mut out = Vec::new();
    for r in doc.roots().iter().filter(|r| product(r)) {
        match doc.node(*r).map(|n| &n.kind) {
            Some(NodeKind::Part { .. }) => out.push(*r),
            _ => out.extend(doc.children_of(Some(*r)).iter().filter(|c| product(c))),
        }
    }
    out
}

fn model_index(doc: &Document, id: &str) -> Result<usize> {
    doc.d.variants.model_sets.iter().position(|m| m.id == id).ok_or_else(|| SceneError::value("id", format!("no model set {id:?}")))
}

impl ModelSetAdd {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        if self.id.is_none() {
            self.id = Some(free_id("model", doc.d.variants.model_sets.iter().map(|m| m.id.as_str())));
        }
        if self.nodes.is_none() {
            self.nodes = Some(default_model_nodes(doc));
        }
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let id = self.id.clone().ok_or_else(crate::command::unresolved)?;
        clean_id(&id)?;
        if tx.doc.d.variants.model_set(&id).is_some() {
            return Err(SceneError::value("id", format!("a model set {id:?} already exists")));
        }
        let nodes = existing_nodes(tx.doc, self.nodes.as_deref().ok_or_else(crate::command::unresolved)?)?;
        let ms = ModelSet { id, name: clean_name(&self.name, "name")?, nodes };
        let list = &mut tx.variants_mut().model_sets;
        let at = self.index.unwrap_or(list.len()).min(list.len());
        list.insert(at, ms);
        Ok(ChangeLevel::None)
    }
}

impl ModelSetChange {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let i = model_index(tx.doc, &self.id)?;
        let mut ms = tx.doc.d.variants.model_sets[i].clone();
        if let Some(n) = &self.name {
            ms.name = clean_name(n, "name")?;
        }
        if let Some(n) = &self.nodes {
            ms.nodes = existing_nodes(tx.doc, n)?;
        }
        tx.variants_mut().model_sets[i] = ms;
        Ok(ChangeLevel::None)
    }
}

impl ModelSetRef {
    pub(crate) fn apply_remove(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let i = model_index(tx.doc, &self.id)?;
        let vs = tx.variants_mut();
        vs.model_sets.remove(i);
        if vs.active_model_set.as_deref() == Some(self.id.as_str()) {
            vs.active_model_set = None;
        }
        Ok(ChangeLevel::None)
    }

    pub(crate) fn apply_select(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        super::apply_model_set(tx, &self.id)
    }
}

impl ModelSetMove {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let i = model_index(tx.doc, &self.id)?;
        let list = &mut tx.variants_mut().model_sets;
        let ms = list.remove(i);
        let at = self.index.min(list.len());
        list.insert(at, ms);
        Ok(ChangeLevel::None)
    }
}

fn key_value(v: &Value, what: &str) -> Result<Option<MaterialKey>> {
    let raw = match v {
        Value::Null => return Ok(None),
        Value::Number(n) => n.as_u64(),
        Value::String(s) => s.trim().parse::<u64>().ok(),
        _ => None,
    };
    match raw {
        Some(k) if k > 0 => Ok(Some(MaterialKey(k))),
        _ => Err(SceneError::value(what, format!("{v} is not a material key"))),
    }
}

fn part_key(s: &str) -> Result<NodeId> {
    s.trim().parse::<u64>().map(NodeId).map_err(|_| SceneError::value("materials", format!("{s:?} is not a node id")))
}

/// Turns the `materials` argument into the stored list for a set, checking every part is covered and every
/// material exists.
pub(crate) fn parse_materials(doc: &Document, set: &VariantSet, v: &Value) -> Result<Vec<PartMaterial>> {
    let covered = covered_parts(doc, set);
    let mut pairs: Vec<PartMaterial> = Vec::new();
    match v {
        Value::Null => {}
        Value::Number(_) | Value::String(_) => {
            let m = key_value(v, "materials")?;
            pairs.extend(covered.iter().map(|p| PartMaterial { part: *p, material: m }));
        }
        Value::Object(o) => {
            for (k, mv) in o {
                let node = part_key(k)?;
                doc.get_node(node)?;
                let m = key_value(mv, "materials")?;
                let parts: Vec<NodeId> = doc.subtree(node).into_iter().filter(|n| doc.node(*n).is_some_and(|x| x.mesh().is_some())).collect();
                if parts.is_empty() {
                    return Err(SceneError::value("materials", format!("node {node} holds no parts")));
                }
                pairs.extend(parts.into_iter().map(|p| PartMaterial { part: p, material: m }));
            }
        }
        Value::Array(a) => {
            for item in a {
                let part = item.get("part").and_then(|p| p.as_u64().or_else(|| p.as_str().and_then(|s| s.trim().parse().ok())));
                let part = part.ok_or_else(|| SceneError::value("materials", "each item needs a part"))?;
                let m = key_value(item.get("material").unwrap_or(&Value::Null), "materials")?;
                pairs.push(PartMaterial { part: NodeId(part), material: m });
            }
        }
        Value::Bool(_) => return Err(SceneError::value("materials", "must be a material key, an object or a list")),
    }
    let mut out: Vec<PartMaterial> = Vec::new();
    for pm in pairs {
        if !covered.contains(&pm.part) {
            return Err(SceneError::value("materials", format!("part {} is not covered by set {:?}", pm.part, set.id)));
        }
        if let Some(m) = pm.material {
            if doc.material(m).is_none() {
                return Err(SceneError::UnknownMaterial(m));
            }
        }
        match out.iter_mut().find(|x| x.part == pm.part) {
            Some(x) => x.material = pm.material,
            None => out.push(pm),
        }
    }
    out.sort_by_key(|pm| pm.part);
    Ok(out)
}

fn stored(list: &[PartMaterial]) -> Value {
    serde_json::to_value(list).unwrap_or(Value::Null)
}

pub(crate) fn variant_index(doc: &Document, set: usize, id: &str) -> Result<usize> {
    let s = &doc.d.variants.sets[set];
    s.variants.iter().position(|v| v.id == id).ok_or_else(|| SceneError::value("id", format!("set {:?} has no variant {id:?}", s.id)))
}

impl VariantAdd {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let Some(set) = doc.d.variants.set(&self.set) else { return Ok(()) };
        if self.id.is_none() {
            self.id = Some(free_id("variant", set.variants.iter().map(|v| v.id.as_str())));
        }
        if !self.materials.is_null() {
            self.materials = stored(&parse_materials(doc, set, &self.materials)?);
        }
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let si = set_index(tx.doc, &self.set)?;
        let id = self.id.clone().ok_or_else(crate::command::unresolved)?;
        clean_id(&id)?;
        let set = &tx.doc.d.variants.sets[si];
        if set.variant(&id).is_some() {
            return Err(SceneError::value("id", format!("set {:?} already has a variant {id:?}", set.id)));
        }
        let v = Variant { id, name: clean_name(&self.name, "name")?, materials: parse_materials(tx.doc, set, &self.materials)? };
        let list = &mut tx.variants_mut().sets[si].variants;
        let at = self.index.unwrap_or(list.len()).min(list.len());
        list.insert(at, v);
        Ok(ChangeLevel::None)
    }
}

impl VariantChange {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let Some(set) = doc.d.variants.set(&self.set) else { return Ok(()) };
        if let Some(m) = self.materials.as_mut() {
            *m = stored(&parse_materials(doc, set, m)?);
        }
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let si = set_index(tx.doc, &self.set)?;
        let vi = variant_index(tx.doc, si, &self.id)?;
        let mut v = tx.doc.d.variants.sets[si].variants[vi].clone();
        if let Some(n) = &self.name {
            v.name = clean_name(n, "name")?;
        }
        if let Some(m) = &self.materials {
            v.materials = parse_materials(tx.doc, &tx.doc.d.variants.sets[si], m)?;
        }
        tx.variants_mut().sets[si].variants[vi] = v;
        Ok(ChangeLevel::None)
    }
}

impl VariantRef {
    pub(crate) fn apply_remove(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let si = set_index(tx.doc, &self.set)?;
        let vi = variant_index(tx.doc, si, &self.id)?;
        let set = &mut tx.variants_mut().sets[si];
        set.variants.remove(vi);
        if set.active.as_deref() == Some(self.id.as_str()) {
            set.active = None;
        }
        Ok(ChangeLevel::None)
    }
}

impl VariantMove {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let si = set_index(tx.doc, &self.set)?;
        match &self.id {
            Some(id) => {
                let vi = variant_index(tx.doc, si, id)?;
                let list = &mut tx.variants_mut().sets[si].variants;
                let v = list.remove(vi);
                let at = self.index.min(list.len());
                list.insert(at, v);
            }
            None => {
                let sets = &mut tx.variants_mut().sets;
                let s = sets.remove(si);
                let at = self.index.min(sets.len());
                sets.insert(at, s);
            }
        }
        Ok(ChangeLevel::None)
    }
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
