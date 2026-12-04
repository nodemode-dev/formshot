//! Problems with a configurator: rules naming missing items, options without a valid choice, choices that no valid
//! configuration uses, actions naming missing nodes, materials, variants, model sets or shots.

use super::bridge;
use super::solve::{Space, SEARCH_BUDGET};
use super::{Action, Configurator, RuleKind};
use crate::document::Document;
use serde::Serialize;

/// One problem `config.check` reports.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Problem {
    /// Stable code.
    pub code: &'static str,
    /// One plain sentence.
    pub message: String,
    /// Option concerned.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub option: Option<String>,
    /// Choice concerned.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub choice: Option<String>,
    /// Rule concerned.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub rule: Option<String>,
}

fn problem(code: &'static str, message: String) -> Problem {
    Problem { code, message, option: None, choice: None, rule: None }
}

fn duplicate_ids(c: &Configurator, out: &mut Vec<Problem>) {
    let twice = |ids: Vec<&str>| -> std::collections::BTreeSet<String> {
        let mut seen = std::collections::BTreeSet::new();
        ids.into_iter().filter(|id| !seen.insert(*id)).map(str::to_string).collect()
    };
    for id in twice(c.options.iter().map(|o| o.id.as_str()).collect()) {
        out.push(Problem { option: Some(id.clone()), ..problem("duplicate_id", format!("two options have the id \"{id}\"; commands reach only the first")) });
    }
    for o in &c.options {
        for id in twice(o.choices.iter().map(|ch| ch.id.as_str()).collect()) {
            let message = format!("two choices of option {} have the id \"{id}\"; commands reach only the first", o.id);
            out.push(Problem { option: Some(o.id.clone()), choice: Some(id), ..problem("duplicate_id", message) });
        }
    }
    for id in twice(c.rules.iter().map(|r| r.id.as_str()).collect()) {
        out.push(Problem { rule: Some(id.clone()), ..problem("duplicate_id", format!("two rules have the id \"{id}\"; config.remove_rule reaches only the first")) });
    }
}

fn rule_problems(c: &Configurator, out: &mut Vec<Problem>) {
    for r in &c.rules {
        let mut p = |code, message| out.push(Problem { rule: Some(r.id.clone()), ..problem(code, message) });
        let o = c.option(&r.option);
        let t = c.option(&r.target);
        match o {
            None => p("rule_missing_option", format!("rule {} names option \"{}\", which does not exist", r.id, r.option)),
            Some(o) if o.choice(&r.choice).is_none() => {
                p("rule_missing_choice", format!("rule {} names choice \"{}\" of option {}, which does not exist", r.id, r.choice, o.id))
            }
            _ => {}
        }
        match t {
            None => p("rule_missing_option", format!("rule {} restricts option \"{}\", which does not exist", r.id, r.target)),
            Some(t) => {
                for ch in r.choices.iter().filter(|ch| t.choice(ch).is_none()) {
                    p("rule_missing_choice", format!("rule {} names choice \"{ch}\" of option {}, which does not exist", r.id, t.id));
                }
            }
        }
        if r.option == r.target {
            p("rule_same_option", format!("rule {} links option {} with itself", r.id, r.option));
        }
        if r.choices.is_empty() {
            let what = if r.kind == RuleKind::Requires { "requires nothing" } else { "excludes nothing" };
            p("rule_empty", format!("rule {} {what}: it names no choice of option {}", r.id, r.target));
        }
    }
}

fn action_problems(doc: &Document, c: &Configurator, out: &mut Vec<Problem>) {
    for o in &c.options {
        for ch in &o.choices {
            let mut p = |code, message: String| {
                out.push(Problem { option: Some(o.id.clone()), choice: Some(ch.id.clone()), ..problem(code, message) })
            };
            let at = format!("choice {} of option {}", ch.id, o.id);
            for a in &ch.actions {
                let found = |what: &str, id: &str, known: Option<bool>| match known {
                    Some(true) => None,
                    Some(false) => Some(("action_missing", format!("{at} uses {what} \"{id}\", which does not exist"))),
                    None => Some(("action_unavailable", format!("{at} uses {what} \"{id}\"; {what}s are not connected in this build, so choosing it fails"))),
                };
                let issue = match a {
                    Action::Variant { set, variant } => found("variant", &format!("{set}/{variant}"), bridge::has_variant(doc, set, variant)),
                    Action::ModelSet { model_set } => found("model set", model_set, bridge::has_model_set(doc, model_set)),
                    Action::Shot { shot } => found("shot", shot, bridge::has_shot(doc, shot)),
                    Action::Show { nodes } | Action::Hide { nodes } => nodes
                        .iter()
                        .find(|n| doc.node(**n).is_none())
                        .map(|n| ("action_missing", format!("{at} names node {n}, which does not exist"))),
                    Action::Material { material, nodes } => match material.filter(|m| doc.material(*m).is_none()) {
                        Some(m) => Some(("action_missing", format!("{at} uses material {m}, which does not exist"))),
                        None => nodes
                            .iter()
                            .find(|n| doc.node(**n).is_none())
                            .map(|n| ("action_missing", format!("{at} names node {n}, which does not exist"))),
                    },
                };
                if let Some((code, message)) = issue {
                    p(code, message);
                }
            }
        }
    }
}

/// Every problem of the document's configurator, most basic first.
pub fn problems(doc: &Document) -> Vec<Problem> {
    let c = &doc.d.configurator;
    let mut out = Vec::new();
    duplicate_ids(c, &mut out);
    for o in &c.options {
        let mut p = |code, message| out.push(Problem { option: Some(o.id.clone()), ..problem(code, message) });
        if o.choices.is_empty() {
            p("option_empty", format!("option {} has no choices, so it is left out of every configuration", o.id));
        }
        for (what, v) in [("selected", &o.selected), ("default", &o.default)] {
            if let Some(id) = v.as_deref().filter(|id| o.choice(id).is_none()) {
                p("missing_choice", format!("option {} has {what} choice \"{id}\", which does not exist", o.id));
            }
        }
    }
    rule_problems(c, &mut out);
    let space = Space::new(c);
    let reach = space.reachable(SEARCH_BUDGET);
    if !space.sizes.is_empty() && reach.iter().all(|r| r.iter().all(|x| *x == Some(false))) {
        out.push(problem("no_configuration", "the rules leave no valid configuration at all".into()));
    }
    for (p, r) in reach.iter().enumerate() {
        let o = &c.options[space.options[p]];
        if r.iter().all(|x| *x == Some(false)) {
            out.push(Problem { option: Some(o.id.clone()), ..problem("option_impossible", format!("option {} has no choice that keeps every rule", o.id)) });
            continue;
        }
        for (k, x) in r.iter().enumerate() {
            let ch = &o.choices[k];
            let (code, message) = match x {
                Some(false) => ("never_chosen", format!("choice {} of option {} can never be chosen: every configuration with it breaks a rule", ch.id, o.id)),
                None => ("not_checked", format!("choice {} of option {} could not be checked: too many combinations", ch.id, o.id)),
                Some(true) => continue,
            };
            out.push(Problem { option: Some(o.id.clone()), choice: Some(ch.id.clone()), ..problem(code, message) });
        }
    }
    let current = space.current(c);
    if !space.sizes.is_empty() && !space.is_valid(&current) {
        out.push(problem("selection_invalid", format!("the current configuration ({}) breaks a rule", space.name(c, &current))));
    }
    action_problems(doc, c, &mut out);
    out
}
