//! Material variants and model sets: alternative looks and alternative parts of one product, kept in the document.
//!
//! A variant set covers a list of parts (a group stands for its descendant parts) and holds variants, each the
//! material every covered part wears in that look; one variant per set is active. A model set lists nodes it shows;
//! choosing one shows its nodes and hides the nodes of the other model sets, leaving nodes in no model set alone.

use crate::lighting::lenient_keys;
use crate::ser;
use fsh_core::{MaterialKey, NodeId};
use serde::{Deserialize, Deserializer, Serialize};
use std::collections::BTreeMap;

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

pub(crate) fn lenient_id<'de, D: Deserializer<'de>>(d: D) -> Result<String, D::Error> {
    RawId::deserialize(d).map(String::from)
}

pub(crate) fn lenient_id_opt<'de, D: Deserializer<'de>>(d: D) -> Result<Option<String>, D::Error> {
    Ok(Option::<RawId>::deserialize(d)?.map(String::from))
}
