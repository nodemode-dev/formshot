//! The configurator: options a customer chooses between, each choice naming variants, model sets or shots, and the
//! rules that keep combinations valid.

use crate::lighting::lenient_keys;
use fsh_core::{MaterialKey, NodeId};
use serde::{Deserialize, Serialize};

mod bridge;
mod check;
pub mod commands;
pub mod schema;
pub mod solve;

pub use bridge::active_variant_names;
pub use check::{problems, Problem};
pub use solve::{Listing, Space, SEARCH_BUDGET};

/// The document's configurator: options in display order and the rules between their choices.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Configurator {
    /// Options in display order.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub options: Vec<ConfigOption>,
    /// Rules between choices of different options.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub rules: Vec<Rule>,
}

/// One option the customer chooses (`Option` in the plan; renamed so it never hides `std::option::Option`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct ConfigOption {
    /// Short id, unique among the options.
    pub id: String,
    /// Name shown to the customer.
    pub name: String,
    /// Choices in display order.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub choices: Vec<Choice>,
    /// The choice made with `config.select` or `config.apply`.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub selected: Option<String>,
    /// The choice in force while nothing is selected; the first choice when absent.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub default: Option<String>,
}

/// One choice of an option: what choosing it does to the scene.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Choice {
    /// Short id, unique within its option.
    pub id: String,
    /// Name shown to the customer.
    pub name: String,
    /// Applied in order when the choice is made.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub actions: Vec<Action>,
}

/// One thing a choice does.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Action {
    /// Make a variant the active one of its variant set.
    Variant {
        /// Variant set id.
        set: String,
        /// Variant id within the set.
        variant: String,
    },
    /// Make a model set the shown one.
    ModelSet {
        /// Model set id.
        model_set: String,
    },
    /// Apply a shot.
    Shot {
        /// Shot id.
        shot: String,
    },
    /// Show nodes.
    Show {
        /// Nodes.
        #[serde(with = "lenient_keys")]
        nodes: Vec<NodeId>,
    },
    /// Hide nodes.
    Hide {
        /// Nodes.
        #[serde(with = "lenient_keys")]
        nodes: Vec<NodeId>,
    },
    /// Put a material on every part in the nodes' subtrees.
    Material {
        /// Material; null for the default material.
        #[serde(default, with = "lenient_key_opt")]
        material: Option<MaterialKey>,
        /// Nodes (groups stand for the parts beneath them).
        #[serde(with = "lenient_keys")]
        nodes: Vec<NodeId>,
    },
}

/// What a rule says about the target option.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum RuleKind {
    /// The target option must be on one of the listed choices.
    #[default]
    Requires,
    /// The target option must be on none of the listed choices.
    Excludes,
}

/// "When `option` is on `choice`, `target` requires (or excludes) one of `choices`."
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Rule {
    /// Short id, unique among the rules.
    pub id: String,
    /// Requires or excludes.
    pub kind: RuleKind,
    /// Option whose choice triggers the rule.
    pub option: String,
    /// The triggering choice.
    pub choice: String,
    /// Option the rule restricts.
    pub target: String,
    /// Choices of the target option the rule names.
    pub choices: Vec<String>,
}

impl Rule {
    /// True when the target's choice `t` is allowed while the rule's option is on its choice.
    pub fn allows(&self, t: &str) -> bool {
        let listed = self.choices.iter().any(|c| c == t);
        match self.kind {
            RuleKind::Requires => listed,
            RuleKind::Excludes => !listed,
        }
    }
}

impl ConfigOption {
    /// Position of a choice.
    pub fn choice_index(&self, id: &str) -> Option<usize> {
        self.choices.iter().position(|c| c.id == id)
    }

    /// A choice by id.
    pub fn choice(&self, id: &str) -> Option<&Choice> {
        self.choices.iter().find(|c| c.id == id)
    }

    /// The choice in force: the selected one, else the default, else the first.
    pub fn current(&self) -> Option<usize> {
        self.selected
            .as_deref()
            .and_then(|s| self.choice_index(s))
            .or_else(|| self.default.as_deref().and_then(|d| self.choice_index(d)))
            .or(if self.choices.is_empty() { None } else { Some(0) })
    }
}

pub(crate) mod lenient_key_opt {
    use fsh_core::DocKey;
    use serde::{Deserialize, Deserializer, Serialize, Serializer};

    #[derive(Deserialize)]
    #[serde(untagged)]
    enum Raw {
        Num(u64),
        Text(String),
    }

    pub fn serialize<K: DocKey, S: Serializer>(k: &Option<K>, s: S) -> Result<S::Ok, S::Error> {
        k.map(|k| k.raw()).serialize(s)
    }

    pub fn deserialize<'de, K: DocKey, D: Deserializer<'de>>(d: D) -> Result<Option<K>, D::Error> {
        match Option::<Raw>::deserialize(d)? {
            None => Ok(None),
            Some(Raw::Num(n)) => Ok(Some(K::from_raw(n))),
            Some(Raw::Text(t)) => t.trim().parse::<u64>().map(|n| Some(K::from_raw(n))).map_err(serde::de::Error::custom),
        }
    }
}

impl Configurator {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }

    /// Position of an option.
    pub fn option_index(&self, id: &str) -> Option<usize> {
        self.options.iter().position(|o| o.id == id)
    }

    /// An option by id.
    pub fn option(&self, id: &str) -> Option<&ConfigOption> {
        self.options.iter().find(|o| o.id == id)
    }
}
