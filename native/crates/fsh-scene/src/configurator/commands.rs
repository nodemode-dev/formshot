//! Arguments, resolve and apply of the `config.*` document commands; the command table in command.rs names them.

use super::bridge;
use super::solve::{Space, SEARCH_BUDGET};
use super::{Action, Choice, ConfigOption, Configurator, Rule, RuleKind};
use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::node::NodeKind;
use crate::tx::Tx;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

const MAX_ID: usize = 64;

pub(crate) mod lenient_id {
    use serde::{Deserialize, Deserializer, Serialize, Serializer};

    #[derive(Deserialize)]
    #[serde(untagged)]
    enum Raw {
        Num(u64),
        Text(String),
    }

    pub fn serialize<S: Serializer>(v: &Option<String>, s: S) -> Result<S::Ok, S::Error> {
        v.serialize(s)
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Option<String>, D::Error> {
        Ok(Option::<Raw>::deserialize(d)?.map(|r| match r {
            Raw::Num(n) => n.to_string(),
            Raw::Text(t) => t,
        }))
    }
}

mod double_option {
    use serde::{Deserialize, Deserializer, Serialize, Serializer};

    pub fn serialize<S: Serializer>(v: &Option<Option<String>>, s: S) -> Result<S::Ok, S::Error> {
        v.as_ref().and_then(|o| o.as_ref()).serialize(s)
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Option<Option<String>>, D::Error> {
        Ok(Some(Option::<String>::deserialize(d)?))
    }
}

/// `config.add_option` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigAddOption {
    /// Id; `option<n>` with the lowest free number when absent.
    #[serde(default, with = "lenient_id", skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name; "Option <n>" when empty.
    #[serde(default)]
    pub name: String,
    /// Position in the list; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
    /// Choices to start with (ids made when absent).
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub choices: Vec<Choice>,
    /// Default choice id.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub default: Option<String>,
}

/// `config.set_option` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigSetOption {
    /// Option id.
    pub option: String,
    /// New name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// New default choice id, or null to clear it.
    #[serde(default, with = "double_option", skip_serializing_if = "Option::is_none")]
    pub default: Option<Option<String>>,
}

/// Arguments naming one option.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigOptionRef {
    /// Option id.
    pub option: String,
}

/// `config.move_option` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigMoveOption {
    /// Option id.
    pub option: String,
    /// New position (clamped).
    pub index: usize,
}

/// `config.add_choice` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigAddChoice {
    /// Option id.
    pub option: String,
    /// Id; `choice<n>` with the lowest free number in the option when absent.
    #[serde(default, with = "lenient_id", skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name; "Choice <n>" when empty.
    #[serde(default)]
    pub name: String,
    /// Position in the option; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
    /// What choosing it does.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub actions: Vec<Action>,
}

/// `config.set_choice` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigSetChoice {
    /// Option id.
    pub option: String,
    /// Choice id.
    pub choice: String,
    /// New name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// New action list (replaces the old one).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub actions: Option<Vec<Action>>,
}

/// Arguments naming one choice.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigChoiceRef {
    /// Option id.
    pub option: String,
    /// Choice id.
    pub choice: String,
}

/// `config.move_choice` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigMoveChoice {
    /// Option id.
    pub option: String,
    /// Choice id.
    pub choice: String,
    /// New position in the option (clamped).
    pub index: usize,
}

/// `config.add_rule` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigAddRule {
    /// Id; `rule<n>` with the lowest free number when absent.
    #[serde(default, with = "lenient_id", skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Requires or excludes.
    #[serde(default)]
    pub kind: RuleKind,
    /// Option whose choice triggers the rule.
    pub option: String,
    /// The triggering choice.
    pub choice: String,
    /// Option the rule restricts.
    pub target: String,
    /// Choices of the target the rule names.
    pub choices: Vec<String>,
}

/// Arguments naming one rule.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigRuleRef {
    /// Rule id.
    pub rule: String,
}

/// `config.select` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigSelect {
    /// Option id.
    pub option: String,
    /// Choice id.
    pub choice: String,
}

/// `config.apply` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ConfigApply {
    /// Choice id per option id; options left out keep their choice where the rules allow.
    pub selection: BTreeMap<String, String>,
}

fn cfg(doc: &Document) -> &Configurator {
    &doc.d.configurator
}

fn unknown_option(id: &str) -> SceneError {
    SceneError::value("option", format!("the configurator has no option \"{id}\""))
}

fn unknown_choice(option: &str, id: &str) -> SceneError {
    SceneError::value("choice", format!("option \"{option}\" has no choice \"{id}\""))
}

fn option_at(c: &Configurator, id: &str) -> Result<usize> {
    c.option_index(id).ok_or_else(|| unknown_option(id))
}

fn choice_at(c: &Configurator, option: &str, choice: &str) -> Result<(usize, usize)> {
    let oi = option_at(c, option)?;
    let ci = c.options[oi].choice_index(choice).ok_or_else(|| unknown_choice(option, choice))?;
    Ok((oi, ci))
}

fn check_id(field: &str, id: &str) -> Result<()> {
    if id.is_empty() || id.len() > MAX_ID {
        return Err(SceneError::value(field, format!("an id has 1 to {MAX_ID} characters, got {}", id.len())));
    }
    if !id.chars().all(|c| c.is_alphanumeric() || matches!(c, '_' | '-' | '.')) {
        return Err(SceneError::value(field, format!("\"{id}\" may hold only letters, digits, _, - and .")));
    }
    Ok(())
}

fn next_id<'a>(prefix: &str, taken: impl Iterator<Item = &'a str> + Clone) -> String {
    (1u32..)
        .map(|n| format!("{prefix}{n}"))
        .find(|id| !taken.clone().any(|t| t == id))
        .unwrap_or_else(|| prefix.to_string())
}

fn fresh_id<'a>(field: &str, given: &Option<String>, prefix: &str, taken: impl Iterator<Item = &'a str> + Clone) -> Result<String> {
    match given {
        Some(id) => {
            let id = id.trim().to_string();
            check_id(field, &id)?;
            if taken.clone().any(|t| t == id) {
                return Err(SceneError::value(field, format!("\"{id}\" is already used")));
            }
            Ok(id)
        }
        None => Ok(next_id(prefix, taken)),
    }
}

fn named(name: &str, fallback: String) -> String {
    match name.trim() {
        "" => fallback,
        n => n.to_string(),
    }
}

fn check_actions(doc: &Document, actions: &[Action]) -> Result<()> {
    let missing = |what: &str, id: &str| SceneError::value("actions", format!("no {what} \"{id}\""));
    for a in actions {
        match a {
            Action::Variant { set, variant } => {
                if bridge::has_variant(doc, set, variant) == Some(false) {
                    return Err(missing("variant", &format!("{set}/{variant}")));
                }
            }
            Action::ModelSet { model_set } => {
                if bridge::has_model_set(doc, model_set) == Some(false) {
                    return Err(missing("model set", model_set));
                }
            }
            Action::Shot { shot } => {
                if bridge::has_shot(doc, shot) == Some(false) {
                    return Err(missing("shot", shot));
                }
            }
            Action::Show { nodes } | Action::Hide { nodes } => {
                if nodes.is_empty() {
                    return Err(SceneError::value("actions", "show and hide name at least one node"));
                }
                for n in nodes {
                    doc.get_node(*n)?;
                }
            }
            Action::Material { material, nodes } => {
                if let Some(m) = material {
                    if doc.material(*m).is_none() {
                        return Err(SceneError::UnknownMaterial(*m));
                    }
                }
                if nodes.is_empty() {
                    return Err(SceneError::value("actions", "a material action names at least one node"));
                }
                for n in nodes {
                    doc.get_node(*n)?;
                }
            }
        }
    }
    Ok(())
}

fn resolve_choices(doc: &Document, choices: &mut [Choice]) -> Result<()> {
    for i in 0..choices.len() {
        let taken: Vec<String> = choices.iter().enumerate().filter(|(j, c)| *j != i && !c.id.is_empty()).map(|(_, c)| c.id.clone()).collect();
        let given = (!choices[i].id.trim().is_empty()).then(|| choices[i].id.clone());
        choices[i].id = fresh_id("choices.id", &given, "choice", taken.iter().map(String::as_str))?;
        choices[i].name = named(&choices[i].name, format!("Choice {}", i + 1));
        check_actions(doc, &choices[i].actions)?;
    }
    Ok(())
}

impl ConfigAddOption {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let c = cfg(doc);
        self.id = Some(fresh_id("id", &self.id, "option", c.options.iter().map(|o| o.id.as_str()))?);
        self.name = named(&self.name, format!("Option {}", c.options.len() + 1));
        resolve_choices(doc, &mut self.choices)?;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let id = self.id.clone().ok_or_else(crate::command::unresolved)?;
        check_id("id", &id)?;
        if cfg(tx.doc).option(&id).is_some() {
            return Err(SceneError::value("id", format!("\"{id}\" is already used")));
        }
        for (i, ch) in self.choices.iter().enumerate() {
            check_id("choices.id", &ch.id)?;
            if self.choices[..i].iter().any(|o| o.id == ch.id) {
                return Err(SceneError::value("choices.id", format!("\"{}\" appears twice", ch.id)));
            }
            check_actions(tx.doc, &ch.actions)?;
        }
        if let Some(d) = &self.default {
            if !self.choices.iter().any(|c| &c.id == d) {
                return Err(unknown_choice(&id, d));
            }
        }
        let option = ConfigOption { id, name: self.name.clone(), choices: self.choices.clone(), selected: None, default: self.default.clone() };
        let list = &mut tx.configurator_mut().options;
        let at = self.index.unwrap_or(list.len()).min(list.len());
        list.insert(at, option);
        Ok(ChangeLevel::None)
    }
}

impl ConfigSetOption {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let o = cfg(doc).option(&self.option).ok_or_else(|| unknown_option(&self.option))?;
        self.name = Some(named(self.name.as_deref().unwrap_or(""), o.name.clone()));
        self.default = Some(self.default.clone().unwrap_or_else(|| o.default.clone()));
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let oi = option_at(cfg(tx.doc), &self.option)?;
        if let Some(Some(d)) = &self.default {
            if cfg(tx.doc).options[oi].choice(d).is_none() {
                return Err(unknown_choice(&self.option, d));
            }
        }
        let o = &mut tx.configurator_mut().options[oi];
        if let Some(n) = &self.name {
            o.name = n.clone();
        }
        if let Some(d) = &self.default {
            o.default = d.clone();
        }
        Ok(ChangeLevel::None)
    }
}

impl ConfigOptionRef {
    pub(crate) fn apply_remove(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let oi = option_at(cfg(tx.doc), &self.option)?;
        let c = tx.configurator_mut();
        c.options.remove(oi);
        c.rules.retain(|r| r.option != self.option && r.target != self.option);
        Ok(ChangeLevel::None)
    }
}

impl ConfigMoveOption {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let oi = option_at(cfg(tx.doc), &self.option)?;
        let list = &mut tx.configurator_mut().options;
        let o = list.remove(oi);
        let at = self.index.min(list.len());
        list.insert(at, o);
        Ok(ChangeLevel::None)
    }
}

impl ConfigAddChoice {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let o = cfg(doc).option(&self.option).ok_or_else(|| unknown_option(&self.option))?;
        self.id = Some(fresh_id("id", &self.id, "choice", o.choices.iter().map(|c| c.id.as_str()))?);
        self.name = named(&self.name, format!("Choice {}", o.choices.len() + 1));
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let id = self.id.clone().ok_or_else(crate::command::unresolved)?;
        check_id("id", &id)?;
        let oi = option_at(cfg(tx.doc), &self.option)?;
        if cfg(tx.doc).options[oi].choice(&id).is_some() {
            return Err(SceneError::value("id", format!("\"{id}\" is already used in option \"{}\"", self.option)));
        }
        check_actions(tx.doc, &self.actions)?;
        let list = &mut tx.configurator_mut().options[oi].choices;
        let at = self.index.unwrap_or(list.len()).min(list.len());
        list.insert(at, Choice { id, name: self.name.clone(), actions: self.actions.clone() });
        Ok(ChangeLevel::None)
    }
}

impl ConfigSetChoice {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let c = cfg(doc);
        let (oi, ci) = choice_at(c, &self.option, &self.choice)?;
        let cur = &c.options[oi].choices[ci];
        self.name = Some(named(self.name.as_deref().unwrap_or(""), cur.name.clone()));
        if self.actions.is_none() {
            self.actions = Some(cur.actions.clone());
        }
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let (oi, ci) = choice_at(cfg(tx.doc), &self.option, &self.choice)?;
        if let Some(a) = &self.actions {
            check_actions(tx.doc, a)?;
        }
        let ch = &mut tx.configurator_mut().options[oi].choices[ci];
        if let Some(n) = &self.name {
            ch.name = n.clone();
        }
        if let Some(a) = &self.actions {
            ch.actions = a.clone();
        }
        Ok(ChangeLevel::None)
    }
}

impl ConfigChoiceRef {
    pub(crate) fn apply_remove(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let (oi, ci) = choice_at(cfg(tx.doc), &self.option, &self.choice)?;
        let c = tx.configurator_mut();
        let o = &mut c.options[oi];
        o.choices.remove(ci);
        if o.selected.as_deref() == Some(self.choice.as_str()) {
            o.selected = None;
        }
        if o.default.as_deref() == Some(self.choice.as_str()) {
            o.default = None;
        }
        c.rules.retain(|r| !(r.option == self.option && r.choice == self.choice));
        for r in c.rules.iter_mut().filter(|r| r.target == self.option) {
            r.choices.retain(|x| *x != self.choice);
        }
        c.rules.retain(|r| r.target != self.option || !r.choices.is_empty());
        Ok(ChangeLevel::None)
    }
}

impl ConfigMoveChoice {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let (oi, ci) = choice_at(cfg(tx.doc), &self.option, &self.choice)?;
        let list = &mut tx.configurator_mut().options[oi].choices;
        let ch = list.remove(ci);
        let at = self.index.min(list.len());
        list.insert(at, ch);
        Ok(ChangeLevel::None)
    }
}

impl ConfigAddRule {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        self.id = Some(fresh_id("id", &self.id, "rule", cfg(doc).rules.iter().map(|r| r.id.as_str()))?);
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let id = self.id.clone().ok_or_else(crate::command::unresolved)?;
        check_id("id", &id)?;
        let c = cfg(tx.doc);
        if c.rules.iter().any(|r| r.id == id) {
            return Err(SceneError::value("id", format!("\"{id}\" is already used")));
        }
        choice_at(c, &self.option, &self.choice)?;
        let ti = option_at(c, &self.target)?;
        if self.target == self.option {
            return Err(SceneError::value("target", "a rule links two different options"));
        }
        if self.choices.is_empty() {
            return Err(SceneError::value("choices", "a rule names at least one choice of the target option"));
        }
        for ch in &self.choices {
            if c.options[ti].choice(ch).is_none() {
                return Err(unknown_choice(&self.target, ch));
            }
        }
        let rule = Rule { id, kind: self.kind, option: self.option.clone(), choice: self.choice.clone(), target: self.target.clone(), choices: self.choices.clone() };
        tx.configurator_mut().rules.push(rule);
        Ok(ChangeLevel::None)
    }
}

impl ConfigRuleRef {
    pub(crate) fn apply_remove(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let i = cfg(tx.doc)
            .rules
            .iter()
            .position(|r| r.id == self.rule)
            .ok_or_else(|| SceneError::value("rule", format!("the configurator has no rule \"{}\"", self.rule)))?;
        tx.configurator_mut().rules.remove(i);
        Ok(ChangeLevel::None)
    }
}

/// Runs one choice's actions through the transaction.
pub(crate) fn run_actions(tx: &mut Tx, actions: &[Action]) -> Result<ChangeLevel> {
    let mut level = ChangeLevel::None;
    for a in actions {
        let l = match a {
            Action::Variant { set, variant } => bridge::apply_variant(tx, set, variant)?,
            Action::ModelSet { model_set } => bridge::apply_model_set(tx, model_set)?,
            Action::Shot { shot } => bridge::apply_shot(tx, shot)?,
            Action::Show { nodes } | Action::Hide { nodes } => {
                let visible = matches!(a, Action::Show { .. });
                for n in nodes {
                    tx.node_mut(*n)?.visible = visible;
                }
                ChangeLevel::Full
            }
            Action::Material { material, nodes } => {
                if let Some(m) = material {
                    if tx.doc.material(*m).is_none() {
                        return Err(SceneError::UnknownMaterial(*m));
                    }
                }
                let mut parts = Vec::new();
                for n in nodes {
                    tx.doc.get_node(*n)?;
                    parts.extend(tx.doc.subtree(*n).into_iter().filter(|p| tx.doc.node(*p).is_some_and(|x| x.mesh().is_some())));
                }
                for p in parts {
                    if let NodeKind::Part { material: m, .. } = &mut tx.node_mut(p)?.kind {
                        *m = *material;
                    }
                }
                ChangeLevel::Region
            }
        };
        level = level.max(l);
    }
    Ok(level)
}

fn conflict(c: &Configurator, fixed: &[(usize, usize)], out_of_budget: bool) -> SceneError {
    if out_of_budget {
        return SceneError::InvalidArguments("the configurator has too many combinations to find a valid one in time".into());
    }
    let chosen: Vec<String> = fixed.iter().map(|&(o, ch)| format!("{} on {}", c.options[o].id, c.options[o].choices[ch].id)).collect();
    let broken: Vec<&str> = c
        .rules
        .iter()
        .filter(|r| {
            let on = |id: &str| fixed.iter().find(|f| c.options[f.0].id == id).map(|f| c.options[f.0].choices[f.1].id.as_str());
            on(&r.option) == Some(r.choice.as_str()) && on(&r.target).is_some_and(|t| !r.allows(t))
        })
        .map(|r| r.id.as_str())
        .collect();
    let why = if broken.is_empty() {
        "no choice of the other options keeps every rule".to_string()
    } else {
        format!("it breaks rule {}", broken.join(", "))
    };
    SceneError::value("choice", format!("{} cannot be chosen: {why}", chosen.join(", ")))
}

fn choose(tx: &mut Tx, fixed: &[(usize, usize)], all: bool) -> Result<ChangeLevel> {
    let c = cfg(tx.doc).clone();
    let space = Space::new(&c);
    let prefer = space.current(&c);
    let fixed_pos: Vec<(usize, usize)> = fixed.iter().filter_map(|&(o, ch)| space.position(o).map(|p| (p, ch))).collect();
    let found = space.first(&fixed_pos, &prefer, SEARCH_BUDGET).map_err(|b| conflict(&c, fixed, b))?;
    let mut order: Vec<(usize, usize)> = Vec::new();
    if all {
        order = space.options.iter().copied().zip(found.iter().copied()).collect();
    } else {
        order.extend_from_slice(fixed);
        for (p, &ch) in found.iter().enumerate() {
            let o = space.options[p];
            if ch != prefer[p] && !fixed.iter().any(|f| f.0 == o) {
                order.push((o, ch));
            }
        }
    }
    {
        let m = tx.configurator_mut();
        for &(o, ch) in &order {
            m.options[o].selected = Some(c.options[o].choices[ch].id.clone());
        }
    }
    let mut level = ChangeLevel::None;
    for &(o, ch) in &order {
        let choice = &c.options[o].choices[ch];
        let l = run_actions(tx, &choice.actions).map_err(|e| {
            SceneError::InvalidArguments(format!("choice {} of option {} could not be applied: {e}", choice.id, c.options[o].id))
        })?;
        level = level.max(l);
    }
    Ok(level)
}

impl ConfigSelect {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let at = choice_at(cfg(tx.doc), &self.option, &self.choice)?;
        choose(tx, &[at], false)
    }
}

impl ConfigApply {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let c = cfg(tx.doc);
        let mut fixed = Vec::new();
        for (o, ch) in &self.selection {
            fixed.push(choice_at(c, o, ch)?);
        }
        choose(tx, &fixed, true)
    }
}
