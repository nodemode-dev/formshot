//! What a template does to a document: which material each part would get (the plan), applying the plan as one undo
//! step, and a template captured from the materials the parts wear now.

use super::model::{literal, portable, Facts, Field, Rule, Target, Template};
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::key_of;
use fsh_core::{DocKey, MaterialKey, NodeId};
use fsh_scene::{ChangeLevel, Command, Document, Material, MaterialAssign, MaterialCreate, Outcome};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet};

/// Node metadata key keeping the name of the material a part came in with, once a template has changed it.
pub(crate) const SOURCE_MATERIAL: &str = "source.material";

/// The name of the material a part came in with: `source.material` when a template already changed it, else the
/// name of the material it wears (empty for a part without one).
pub(crate) fn source_material(doc: &Document, id: NodeId) -> String {
    let Some(n) = doc.node(id) else { return String::new() };
    if let Some(s) = n.metadata.get(SOURCE_MATERIAL) {
        return s.clone();
    }
    n.material().and_then(|k| doc.material(k)).map(|m| m.name.clone()).unwrap_or_default()
}

/// The parts in the given nodes' subtrees (every part of the document when `None`), in id order.
pub(crate) fn parts_of(doc: &Document, nodes: Option<&[NodeId]>) -> Vec<NodeId> {
    let is_part = |id: &NodeId| doc.node(*id).is_some_and(|n| n.mesh().is_some());
    match nodes {
        None => doc.nodes().keys().copied().filter(is_part).collect(),
        Some(ns) => {
            let set: BTreeSet<NodeId> = ns.iter().flat_map(|n| doc.subtree(*n)).filter(is_part).collect();
            set.into_iter().collect()
        }
    }
}

/// The `parts` argument: node ids (parts or groups); `None` when absent.
pub(crate) fn parts_arg(doc: &Document, args: &Value) -> Result<Option<Vec<NodeId>>> {
    let items: Vec<&Value> = match args.get("parts") {
        None | Some(Value::Null) => return Ok(None),
        Some(Value::Array(a)) => a.iter().collect(),
        Some(v) => vec![v],
    };
    let mut out = Vec::with_capacity(items.len());
    for v in items {
        let k = key_of(v).ok_or_else(|| EngineError::args("parts must hold node ids"))?;
        let id = NodeId::from_raw(k);
        if doc.node(id).is_none() {
            return Err(EngineError::Scene { code: "unknown_node", message: format!("no node {k}") });
        }
        out.push(id);
    }
    Ok(Some(out))
}

/// The material a rule applies, built.
pub(crate) struct Resolved {
    pub preset: Option<String>,
    pub label: String,
    pub material: Material,
}

/// One part's fate.
pub(crate) struct Pick {
    pub part: NodeId,
    pub source: String,
    pub rule: Option<usize>,
    pub changes: bool,
}

/// Which material each part would get.
pub(crate) struct Plan {
    pub picks: Vec<Pick>,
    pub targets: BTreeMap<usize, Resolved>,
}

fn target_key(r: &Rule, i: usize) -> String {
    match &r.target {
        Target::Preset(id) => format!("preset:{id}"),
        Target::Inline(_) => format!("rule:{i}"),
    }
}

/// The plan of a template over some parts; a preset the template names that cannot be built is an error.
pub(crate) fn plan(doc: &Document, t: &Template, parts: &[NodeId]) -> Result<Plan> {
    let mut picks = Vec::with_capacity(parts.len());
    for &id in parts {
        let Some(n) = doc.node(id) else { continue };
        let source = source_material(doc, id);
        let rule = t.first_match(&Facts { name: &n.name, material: &source, metadata: &n.metadata });
        picks.push(Pick { part: id, source, rule, changes: false });
    }
    let mut built: BTreeMap<String, Resolved> = BTreeMap::new();
    let mut targets = BTreeMap::new();
    let mut errors = Vec::new();
    for i in picks.iter().filter_map(|p| p.rule).collect::<BTreeSet<_>>() {
        let r = &t.rules[i];
        let key = target_key(r, i);
        if !built.contains_key(&key) {
            let made = match &r.target {
                Target::Preset(id) => super::preset_material(id).map(|(name, material)| Resolved { preset: Some(id.clone()), label: name, material }),
                Target::Inline(m) => Ok(Resolved { preset: None, label: m.name.clone(), material: (**m).clone() }),
            };
            match made {
                Ok(res) => {
                    built.insert(key.clone(), res);
                }
                Err(e) => {
                    errors.push(format!("rule {}: {e}", i + 1));
                    continue;
                }
            }
        }
        if let Some(res) = built.get(&key) {
            targets.insert(i, Resolved { preset: res.preset.clone(), label: res.label.clone(), material: res.material.clone() });
        }
    }
    if !errors.is_empty() {
        return Err(EngineError::state(format!("template {} cannot be applied: {}", t.id, errors.join("; "))));
    }
    for p in picks.iter_mut() {
        if let Some(res) = p.rule.and_then(|i| targets.get(&i)) {
            let worn = doc.node(p.part).and_then(|n| n.material()).and_then(|k| doc.material(k));
            p.changes = worn != Some(&res.material);
        }
    }
    Ok(Plan { picks, targets })
}

fn material_json(doc: &Document, id: NodeId) -> Value {
    match doc.node(id).and_then(|n| n.material()) {
        Some(k) => json!({"key": k.raw(), "name": doc.material(k).map(|m| m.name.as_str())}),
        None => Value::Null,
    }
}

fn target_json(t: &Template, i: usize, res: &Resolved) -> Value {
    let mut v = json!({"rule": i, "pattern": t.rules[i].pattern, "name": res.label});
    match &res.preset {
        Some(id) => v["preset"] = json!(id),
        None => v["stored"] = json!(true),
    }
    v
}

/// The `template.preview` answer: every part, the rule that matched it and what it would wear; nothing changes.
pub(crate) fn preview_json(doc: &Document, t: &Template, p: &Plan) -> Value {
    let parts: Vec<Value> = p
        .picks
        .iter()
        .map(|k| {
            let name = doc.node(k.part).map(|n| n.name.as_str()).unwrap_or("");
            let mut v = json!({"id": k.part.raw(), "name": name, "source_material": k.source, "material": material_json(doc, k.part), "rule": k.rule, "changes": k.changes});
            if let Some(res) = k.rule.and_then(|i| p.targets.get(&i).map(|r| (i, r))) {
                v["target"] = target_json(t, res.0, res.1);
            }
            v
        })
        .collect();
    let mut groups: BTreeMap<usize, Vec<u64>> = BTreeMap::new();
    for k in &p.picks {
        if let Some(i) = k.rule {
            groups.entry(i).or_default().push(k.part.raw());
        }
    }
    let by_rule: Vec<Value> = groups
        .iter()
        .filter_map(|(i, ids)| {
            let mut v = target_json(t, *i, p.targets.get(i)?);
            v["parts"] = json!(ids);
            Some(v)
        })
        .collect();
    let matched = p.picks.iter().filter(|k| k.rule.is_some()).count();
    json!({
        "id": t.id,
        "name": t.name,
        "total": p.picks.len(),
        "matched": matched,
        "unmatched": p.picks.len() - matched,
        "changes": p.picks.iter().filter(|k| k.changes).count(),
        "by_rule": by_rule,
        "parts": parts,
    })
}

/// The last assignment, then the assigned groups, the materials made and the materials reused.
type Applied = (Outcome, Vec<Value>, Vec<u64>, Vec<u64>);

/// Applies a plan as one undo step: each distinct material is made once (or an identical document material reused)
/// and assigned to the parts that do not wear it yet; each changed part keeps the name of the material it came in
/// with in `source.material`, so the template (or another) matches it again later.
pub(crate) fn apply(engine: &Engine, st: &mut State, t: &Template, p: &Plan) -> Result<Value> {
    let changing: Vec<&Pick> = p.picks.iter().filter(|k| k.changes).collect();
    let matched = p.picks.iter().filter(|k| k.rule.is_some()).count();
    let summary = |assigned: Vec<Value>, made: Vec<u64>, reused: Vec<u64>| {
        json!({"id": t.id, "name": t.name, "total": p.picks.len(), "matched": matched, "unmatched": p.picks.len() - matched, "changed": changing.len(), "assigned": assigned, "materials_created": made, "materials_reused": reused})
    };
    if changing.is_empty() {
        let mut reply = summary(Vec::new(), Vec::new(), Vec::new());
        reply["ok"] = json!(true);
        reply["change"] = json!("none");
        return Ok(reply);
    }
    let mut groups: Vec<(String, Vec<NodeId>, &Resolved)> = Vec::new();
    for k in &changing {
        let Some(i) = k.rule else { continue };
        let Some(res) = p.targets.get(&i) else { continue };
        let key = target_key(&t.rules[i], i);
        match groups.iter_mut().find(|g| g.0 == key) {
            Some(g) => g.1.push(k.part),
            None => groups.push((key, vec![k.part], res)),
        }
    }
    let label = format!("Apply template {}", t.name);
    st.editor.begin_group(&label);
    st.note_begin(&label);
    let result = (|| -> Result<Applied> {
        let mut last = None;
        for k in &changing {
            let has = st.editor.document().node(k.part).is_some_and(|n| n.metadata.contains_key(SOURCE_MATERIAL));
            if !has && !k.source.is_empty() {
                let out = st.editor.dispatch("scene.set_metadata", json!({"id": k.part.raw(), "key": SOURCE_MATERIAL, "value": k.source}))?;
                st.note(&out);
            }
        }
        let (mut assigned, mut made, mut reused) = (Vec::new(), Vec::new(), Vec::new());
        for (_, parts, res) in &groups {
            let existing = st.editor.document().materials().iter().find(|(_, m)| **m == res.material).map(|(k, _)| *k);
            let key = match existing {
                Some(k) => {
                    reused.push(k.raw());
                    k
                }
                None => {
                    let out = st.editor.execute(Command::MaterialCreate(MaterialCreate { key: None, material: Box::new(res.material.clone()), type_id: None, name: None }))?;
                    st.note(&out);
                    let k = MaterialKey(*out.created.first().ok_or_else(|| EngineError::state("material.create made no material"))?);
                    made.push(k.raw());
                    k
                }
            };
            let out = st.editor.execute(Command::MaterialAssign(MaterialAssign { ids: parts.clone(), material: Some(key) }))?;
            st.note(&out);
            last = Some(out);
            let mut v = json!({"material": key.raw(), "name": res.label, "parts": parts.iter().map(|n| n.raw()).collect::<Vec<_>>()});
            if let Some(id) = &res.preset {
                v["preset"] = json!(id);
            }
            assigned.push(v);
        }
        let out = last.ok_or_else(|| EngineError::state("nothing was assigned"))?;
        Ok((out, assigned, made, reused))
    })();
    let (out, assigned, made, reused) = match result {
        Ok(done) => {
            st.editor.end_group()?;
            st.note_end();
            done
        }
        Err(e) => {
            if let Ok(back) = st.editor.abandon_group() {
                st.note(&back);
            }
            return Err(e);
        }
    };
    let mut reply = engine.changed(st, &Outcome { name: "template.apply".into(), level: ChangeLevel::Region, ..out }, false);
    if let (Value::Object(r), Value::Object(s)) = (&mut reply, summary(assigned, made, reused)) {
        r.extend(s);
    }
    Ok(reply)
}

/// Rules from the current document: one per distinct source material name on parts (case folded, as the glob
/// matches), applying the material those parts wear now, stored in the template. Notes say what was left out.
pub(crate) fn capture(doc: &Document) -> (Vec<Rule>, Vec<String>) {
    let mut order: Vec<String> = Vec::new();
    let mut seen: BTreeMap<String, (String, Vec<(MaterialKey, usize)>)> = BTreeMap::new();
    let mut nameless = 0usize;
    for id in parts_of(doc, None) {
        let Some(key) = doc.node(id).and_then(|n| n.material()) else { continue };
        let source = source_material(doc, id);
        if source.is_empty() {
            nameless += 1;
            continue;
        }
        let fold = source.to_lowercase();
        let entry = seen.entry(fold.clone()).or_insert_with(|| {
            order.push(fold);
            (source, Vec::new())
        });
        match entry.1.iter_mut().find(|(k, _)| *k == key) {
            Some((_, n)) => *n += 1,
            None => entry.1.push((key, 1)),
        }
    }
    let mut rules = Vec::new();
    let mut notes = Vec::new();
    let mut stripped = BTreeSet::new();
    for fold in &order {
        let (source, worn) = &seen[fold];
        let Some(&(key, _)) = worn.iter().fold(None::<&(MaterialKey, usize)>, |best, w| if best.is_none_or(|b| w.1 > b.1) { Some(w) } else { best }) else { continue };
        let Some(m) = doc.material(key) else { continue };
        if worn.len() > 1 {
            notes.push(format!("parts that came in with \"{source}\" wear {} materials; the template keeps the one most of them wear, {}", worn.len(), m.name));
        }
        if !m.texture_keys().is_empty() || !m.labels.is_empty() {
            stripped.insert(m.name.clone());
        }
        rules.push(Rule { field: Field::Material, pattern: literal(source), target: Target::Inline(Box::new(portable(m.clone()))) });
    }
    if nameless > 0 {
        notes.push(format!("{nameless} parts wear a material without a name and have no rule"));
    }
    if !stripped.is_empty() {
        notes.push(format!("textures and labels belong to this document and were left out of: {}", stripped.into_iter().collect::<Vec<_>>().join(", ")));
    }
    (rules, notes)
}
