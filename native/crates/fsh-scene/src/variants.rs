//! Material variants and model sets: alternative looks and alternative parts of one product, kept in the document.
//!
//! A variant set covers a list of parts (a group stands for its descendant parts) and holds variants, each the
//! material every covered part wears in that look; one variant per set is active. A model set lists nodes it shows;
//! choosing one shows its nodes and hides the nodes of the other model sets, leaving nodes in no model set alone.

pub mod commands;
pub(crate) mod schema;

use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::lighting::lenient_keys;
use crate::node::NodeKind;
use crate::ser;
use crate::tx::Tx;
use fsh_core::{MaterialKey, NodeId};
use serde::{Deserialize, Deserializer, Serialize};
use std::collections::{BTreeMap, BTreeSet};

/// The document's material variants and model sets.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Variants {
    /// Variant sets in display order.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub sets: Vec<VariantSet>,
    /// Model sets in display order.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub model_sets: Vec<ModelSet>,
    /// The model set chosen last, if any.
    #[serde(skip_serializing_if = "Option::is_none", deserialize_with = "lenient_id_opt")]
    pub active_model_set: Option<String>,
}

/// A named group of looks for some parts ("Colourway").
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct VariantSet {
    /// Short id, unique among the sets.
    #[serde(deserialize_with = "lenient_id")]
    pub id: String,
    /// Display name.
    pub name: String,
    /// Covered nodes; a group stands for its descendant parts.
    #[serde(with = "lenient_keys")]
    pub parts: Vec<NodeId>,
    /// The looks, in display order.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub variants: Vec<Variant>,
    /// Id of the variant chosen last, if any.
    #[serde(skip_serializing_if = "Option::is_none", deserialize_with = "lenient_id_opt")]
    pub active: Option<String>,
}

/// One look of a set ("Graphite"): the material each covered part wears.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Variant {
    /// Short id, unique within its set.
    #[serde(deserialize_with = "lenient_id")]
    pub id: String,
    /// Display name.
    pub name: String,
    /// Part and material pairs, one per part, ordered by part id.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub materials: Vec<PartMaterial>,
}

/// The material one part wears in a variant (`None`: the default material).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PartMaterial {
    /// Part node.
    #[serde(with = "ser::key")]
    pub part: NodeId,
    /// Material, or null for the default material.
    #[serde(with = "ser::key_opt")]
    pub material: Option<MaterialKey>,
}

/// A named arrangement of the product ("Open lid"): the nodes it shows.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct ModelSet {
    /// Short id, unique among the model sets.
    #[serde(deserialize_with = "lenient_id")]
    pub id: String,
    /// Display name.
    pub name: String,
    /// Nodes shown when this model set is chosen.
    #[serde(with = "lenient_keys")]
    pub nodes: Vec<NodeId>,
}

/// What is chosen: the active variant per set and the active model set. Shots store one.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct VariantChoice {
    /// Variant id by set id.
    #[serde(skip_serializing_if = "BTreeMap::is_empty")]
    pub variants: BTreeMap<String, String>,
    /// Model set id.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub model_set: Option<String>,
}

impl VariantChoice {
    /// True when nothing is chosen.
    pub fn is_empty(&self) -> bool {
        self.variants.is_empty() && self.model_set.is_none()
    }
}

impl Variants {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }

    /// The active variant of every set that has one, and the active model set.
    pub fn choice(&self) -> VariantChoice {
        VariantChoice {
            variants: self.sets.iter().filter_map(|s| s.active.clone().map(|a| (s.id.clone(), a))).collect(),
            model_set: self.active_model_set.clone(),
        }
    }

    /// A set by id.
    pub fn set(&self, id: &str) -> Option<&VariantSet> {
        self.sets.iter().find(|s| s.id == id)
    }

    /// A model set by id.
    pub fn model_set(&self, id: &str) -> Option<&ModelSet> {
        self.model_sets.iter().find(|m| m.id == id)
    }

    /// True when some variant puts this material on a part.
    pub fn uses_material(&self, key: MaterialKey) -> bool {
        self.sets.iter().flat_map(|s| &s.variants).flat_map(|v| &v.materials).any(|pm| pm.material == Some(key))
    }

    /// Every material some variant puts on a part, without repeats.
    pub fn materials(&self) -> Vec<MaterialKey> {
        let mut out: Vec<MaterialKey> =
            self.sets.iter().flat_map(|s| &s.variants).flat_map(|v| &v.materials).filter_map(|pm| pm.material).collect();
        out.sort();
        out.dedup();
        out
    }
}

impl VariantSet {
    /// A variant by id.
    pub fn variant(&self, id: &str) -> Option<&Variant> {
        self.variants.iter().find(|v| v.id == id)
    }
}

impl Variant {
    /// The material this variant gives a part, if it names the part.
    pub fn material_for(&self, part: NodeId) -> Option<Option<MaterialKey>> {
        self.materials.iter().find(|pm| pm.part == part).map(|pm| pm.material)
    }
}

/// Why applying a variant leaves a part alone: `missing_part`, `not_a_part`, `locked` or `missing_material`.
pub fn part_skip(doc: &Document, pm: &PartMaterial) -> Option<&'static str> {
    let Some(n) = doc.node(pm.part) else { return Some("missing_part") };
    if n.mesh().is_none() {
        return Some("not_a_part");
    }
    if doc.is_locked(pm.part) {
        return Some("locked");
    }
    match pm.material {
        Some(m) if doc.material(m).is_none() => Some("missing_material"),
        _ => None,
    }
}

/// The parts a set covers now: every part listed or under a listed group, in order, without repeats; nodes that
/// no longer exist are left out.
pub fn covered_parts(doc: &Document, set: &VariantSet) -> Vec<NodeId> {
    let mut seen = BTreeSet::new();
    let mut out = Vec::new();
    for id in &set.parts {
        for n in doc.subtree(*id) {
            if doc.node(n).is_some_and(|x| x.mesh().is_some()) && seen.insert(n) {
                out.push(n);
            }
        }
    }
    out
}

/// One part a variant would change: the part, what it wears now and what the variant gives it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct PartChange {
    /// Part node.
    pub part: NodeId,
    /// Material it wears now.
    pub from: Option<MaterialKey>,
    /// Material the variant gives it.
    pub to: Option<MaterialKey>,
}

/// What choosing a variant would do: the parts whose material changes, the parts already wearing theirs, and the
/// entries skipped with the reason (see [`part_skip`]).
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct VariantDiff {
    /// Parts that would change material.
    pub changes: Vec<PartChange>,
    /// Parts already wearing the variant's material.
    pub unchanged: Vec<NodeId>,
    /// Entries left alone and why.
    pub skipped: Vec<(PartMaterial, &'static str)>,
}

/// Compares a variant with what the parts wear now; fails only when the set or variant does not exist.
pub fn variant_diff(doc: &Document, set: &str, variant: &str) -> Result<VariantDiff> {
    let v = find_variant(doc, set, variant)?;
    let mut d = VariantDiff::default();
    for pm in &v.materials {
        if let Some(why) = part_skip(doc, pm) {
            d.skipped.push((*pm, why));
            continue;
        }
        let from = doc.node(pm.part).and_then(|n| n.material());
        if from == pm.material {
            d.unchanged.push(pm.part);
        } else {
            d.changes.push(PartChange { part: pm.part, from, to: pm.material });
        }
    }
    Ok(d)
}

/// True when every part the variant names (and can change) wears its material now.
pub fn variant_matches(doc: &Document, v: &Variant) -> bool {
    v.materials.iter().all(|pm| part_skip(doc, pm).is_some() || doc.node(pm.part).and_then(|n| n.material()) == pm.material)
}

/// True when every node of the model set is shown and every node only other model sets list is hidden.
pub fn model_set_matches(doc: &Document, id: &str) -> bool {
    let Some((show, hide)) = model_set_split(&doc.d.variants, id) else { return false };
    show.iter().all(|n| doc.node(*n).is_none_or(|x| x.visible)) && hide.iter().all(|n| doc.node(*n).is_none_or(|x| !x.visible))
}

/// The parts of a choice that cannot be applied, as sentences: sets, variants or model sets that no longer exist and
/// variant entries that are skipped.
pub fn choice_problems(doc: &Document, c: &VariantChoice) -> Vec<String> {
    let vs = &doc.d.variants;
    let mut out = Vec::new();
    for (set, variant) in &c.variants {
        match vs.set(set) {
            None => out.push(format!("variant set {set:?} no longer exists")),
            Some(s) => match s.variant(variant) {
                None => out.push(format!("variant {variant:?} of set {set:?} no longer exists")),
                Some(v) => {
                    for pm in &v.materials {
                        if let Some(why) = part_skip(doc, pm) {
                            out.push(format!("{}: part {} skipped ({})", s.name, pm.part, why.replace('_', " ")));
                        }
                    }
                }
            },
        }
    }
    if let Some(m) = &c.model_set {
        if vs.model_set(m).is_none() {
            out.push(format!("model set {m:?} no longer exists"));
        }
    }
    out
}

fn no_set(set: &str) -> SceneError {
    SceneError::value("set", format!("no variant set {set:?}"))
}

fn no_model_set(id: &str) -> SceneError {
    SceneError::value("id", format!("no model set {id:?}"))
}

fn find_variant<'a>(doc: &'a Document, set: &str, variant: &str) -> Result<&'a Variant> {
    let s = doc.d.variants.set(set).ok_or_else(|| no_set(set))?;
    s.variant(variant).ok_or_else(|| SceneError::value("variant", format!("set {set:?} has no variant {variant:?}")))
}

fn model_set_split(vs: &Variants, id: &str) -> Option<(Vec<NodeId>, Vec<NodeId>)> {
    let ms = vs.model_set(id)?;
    let shown: BTreeSet<NodeId> = ms.nodes.iter().copied().collect();
    let mut hide = Vec::new();
    for other in vs.model_sets.iter().filter(|m| m.id != id) {
        for n in &other.nodes {
            if !shown.contains(n) && !hide.contains(n) {
                hide.push(*n);
            }
        }
    }
    Some((ms.nodes.clone(), hide))
}

/// Puts a variant's materials on its parts and makes it the set's active variant. Parts that no longer exist, are
/// locked or are no longer parts, and materials that no longer exist, are skipped ([`variant_diff`] reports them).
pub(crate) fn apply_variant(tx: &mut Tx, set: &str, variant: &str) -> Result<ChangeLevel> {
    let v = find_variant(tx.doc, set, variant)?.clone();
    let mut level = ChangeLevel::None;
    for pm in &v.materials {
        if part_skip(tx.doc, pm).is_some() || tx.doc.node(pm.part).and_then(|n| n.material()) == pm.material {
            continue;
        }
        if let NodeKind::Part { material, .. } = &mut tx.node_mut(pm.part)?.kind {
            *material = pm.material;
            level = ChangeLevel::Region;
        }
    }
    if tx.doc.d.variants.set(set).is_some_and(|s| s.active.as_deref() != Some(variant)) {
        if let Some(s) = tx.variants_mut().sets.iter_mut().find(|s| s.id == set) {
            s.active = Some(variant.to_string());
        }
    }
    Ok(level)
}

/// Shows a model set's nodes, hides the nodes only other model sets list and makes it the active model set; nodes in
/// no model set, and listed nodes that no longer exist, are left alone.
pub(crate) fn apply_model_set(tx: &mut Tx, id: &str) -> Result<ChangeLevel> {
    let (show, hide) = model_set_split(&tx.doc.d.variants, id).ok_or_else(|| no_model_set(id))?;
    let mut level = ChangeLevel::None;
    for (nodes, visible) in [(show, true), (hide, false)] {
        for n in nodes {
            if tx.doc.node(n).is_some_and(|x| x.visible != visible) {
                tx.node_mut(n)?.visible = visible;
                level = ChangeLevel::Full;
            }
        }
    }
    if tx.doc.d.variants.active_model_set.as_deref() != Some(id) {
        tx.variants_mut().active_model_set = Some(id.to_string());
    }
    Ok(level)
}

/// Applies a stored choice: each chosen variant in the document's set order, then the model set. Sets, variants
/// and model sets that no longer exist are skipped ([`choice_problems`] reports them).
pub(crate) fn apply_choice(tx: &mut Tx, c: &VariantChoice) -> Result<ChangeLevel> {
    let picks: Vec<(String, String)> = tx
        .doc
        .d
        .variants
        .sets
        .iter()
        .filter_map(|s| c.variants.get(&s.id).filter(|v| s.variant(v).is_some()).map(|v| (s.id.clone(), v.clone())))
        .collect();
    let mut level = ChangeLevel::None;
    for (set, variant) in picks {
        level = level.max(apply_variant(tx, &set, &variant)?);
    }
    if let Some(m) = c.model_set.as_deref().filter(|m| tx.doc.d.variants.model_set(m).is_some()) {
        level = level.max(apply_model_set(tx, m)?);
    }
    Ok(level)
}

/// The lowest free id `prefix1`, `prefix2`, ... among `taken`.
pub fn free_id<'a>(prefix: &str, taken: impl Iterator<Item = &'a str> + Clone) -> String {
    (1u32..)
        .map(|n| format!("{prefix}{n}"))
        .find(|c| !taken.clone().any(|t| t == c))
        .unwrap_or_else(|| prefix.to_string())
}

#[derive(Deserialize)]
#[serde(untagged)]
enum RawId {
    Num(u64),
    Text(String),
}

impl From<RawId> for String {
    fn from(r: RawId) -> Self {
        match r {
            RawId::Num(n) => n.to_string(),
            RawId::Text(t) => t,
        }
    }
}

pub(crate) fn lenient_id<'de, D: Deserializer<'de>>(d: D) -> core::result::Result<String, D::Error> {
    RawId::deserialize(d).map(String::from)
}

pub(crate) fn lenient_id_opt<'de, D: Deserializer<'de>>(d: D) -> core::result::Result<Option<String>, D::Error> {
    Ok(Option::<RawId>::deserialize(d)?.map(String::from))
}
