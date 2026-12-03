//! Applying a preset to parts (one undo step), and the user's own presets: save and remove.

use super::preset::{self, GraphMode, Preset};
use super::search::fold;
use super::store::{self, USER_PREFIX};
use super::{lib_err, locate, state};
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_str, key_of};
use fsh_core::{DocKey, MaterialKey, NodeId};
use fsh_scene::{material_type, ChangeLevel, Command, Document, MaterialAssign, MaterialCreate, Outcome};
use serde_json::{json, Map, Value};
use std::collections::BTreeSet;

/// The scopes `library.apply` takes.
pub(crate) const SCOPES: [&str; 3] = ["part", "group", "same_material"];

fn parts_under(doc: &Document, id: NodeId) -> Vec<NodeId> {
    doc.subtree(id).into_iter().filter(|n| doc.node(*n).is_some_and(|n| n.mesh().is_some())).collect()
}

/// The parts a scope reaches from the given nodes, in document order.
fn reach(doc: &Document, nodes: &[NodeId], scope: &str) -> Result<Vec<NodeId>> {
    let mut found: BTreeSet<NodeId> = BTreeSet::new();
    for &n in nodes {
        let node = doc.node(n).ok_or_else(|| EngineError::args(format!("no node with id {}", n.raw())))?;
        match scope {
            "group" => match node.parent {
                Some(g) => found.extend(parts_under(doc, g)),
                None => found.extend(parts_under(doc, n)),
            },
            _ => found.extend(parts_under(doc, n)),
        }
    }
    if scope == "same_material" {
        let worn: BTreeSet<Option<MaterialKey>> = found.iter().filter_map(|p| doc.node(*p)).map(|n| n.material()).collect();
        found = doc.nodes().iter().filter(|(_, n)| n.mesh().is_some() && worn.contains(&n.material())).map(|(id, _)| *id).collect();
    }
    if found.is_empty() {
        return Err(EngineError::args("the given nodes contain no parts"));
    }
    Ok(found.into_iter().collect())
}

fn node_ids(args: &Value) -> Result<Vec<NodeId>> {
    let raw = args.get("nodes").or_else(|| args.get("ids"));
    let list: Vec<u64> = match raw {
        Some(Value::Array(a)) => a.iter().map(|v| key_of(v).ok_or_else(|| EngineError::args("nodes must be node ids"))).collect::<Result<_>>()?,
        Some(v) => vec![key_of(v).ok_or_else(|| EngineError::args("nodes must be node ids"))?],
        None => return Err(EngineError::args("needs nodes (the node ids to apply the preset to)")),
    };
    if list.is_empty() {
        return Err(EngineError::args("nodes is empty"));
    }
    Ok(list.into_iter().map(NodeId::from_raw).collect())
}

/// `library.apply`: builds the preset's material (or reuses an identical one) and assigns it, as one undo step.
pub(crate) fn apply(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let id = super::id_of(args)?;
    let scope = get_str(args, "scope").unwrap_or("part");
    if !SCOPES.contains(&scope) {
        return Err(EngineError::args(format!("scope must be one of {}", SCOPES.join(", "))));
    }
    let nodes = node_ids(args)?;
    let p = store::find(id).map_err(lib_err)?;
    let material = p.material(GraphMode::Type).map_err(lib_err)?;
    let parts = reach(st.editor.document(), &nodes, scope)?;
    let existing = st.editor.document().materials().iter().find(|(_, m)| **m == material).map(|(k, _)| *k);
    let label = format!("Apply {}", p.name);
    st.editor.begin_group(&label);
    st.note_begin(&label);
    let result = (|| -> Result<(MaterialKey, Outcome)> {
        let key = match existing {
            Some(k) => k,
            None => {
                let out = st.editor.execute(Command::MaterialCreate(MaterialCreate { key: None, material: Box::new(material), type_id: None, name: None }))?;
                st.note(&out);
                MaterialKey(*out.created.first().ok_or_else(|| EngineError::state("material.create made no material"))?)
            }
        };
        let out = st.editor.execute(Command::MaterialAssign(MaterialAssign { ids: parts.clone(), material: Some(key) }))?;
        st.note(&out);
        Ok((key, out))
    })();
    let (key, out) = match result {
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
    let mut reply = engine.changed(st, &Outcome { name: "library.apply".into(), level: ChangeLevel::Region, ..out }, false);
    reply["id"] = json!(p.id);
    reply["material"] = json!(key.raw());
    reply["reused"] = json!(existing.is_some());
    reply["parts"] = json!(parts.iter().map(|n| n.raw()).collect::<Vec<_>>());
    reply["scope"] = json!(scope);
    if let Err(e) = state::touch_recent(&p.id) {
        reply["warnings"] = json!([e]);
    }
    Ok(reply)
}

fn round4(x: f64) -> f64 {
    (x * 1e4).round() / 1e4
}

fn rounded(v: &Value) -> Value {
    match v {
        Value::Number(n) => n.as_f64().map(|x| json!(round4(x))).unwrap_or_else(|| v.clone()),
        Value::Array(a) => Value::Array(a.iter().map(rounded).collect()),
        _ => v.clone(),
    }
}

/// A slug from a display name: folded to ASCII words joined by `-`, at most 40 characters.
fn slugify(name: &str) -> String {
    let mut s = String::new();
    for w in fold(name).split_whitespace() {
        let w: String = w.chars().filter(|c| c.is_ascii_lowercase() || c.is_ascii_digit()).collect();
        if w.is_empty() {
            continue;
        }
        if !s.is_empty() && s.len() + 1 + w.len() > 40 {
            break;
        }
        if !s.is_empty() {
            s.push('-');
        }
        s.push_str(&w[..w.len().min(40)]);
    }
    if s.is_empty() {
        "preset".into()
    } else {
        s
    }
}

fn taken(slug: &str) -> bool {
    let Some(root) = store::user_materials() else { return false };
    preset::CATEGORIES.iter().any(|(_, f)| root.join(f).join(format!("{slug}.json")).exists())
}

fn text(v: &Value) -> String {
    match v {
        Value::Array(a) => format!("[{}]", a.iter().map(text).collect::<Vec<_>>().join(", ")),
        _ => serde_json::to_string(v).unwrap_or_else(|_| "null".into()),
    }
}

const SOURCE_KEYS: [&str; 5] = ["kind", "reference", "urls", "notes", "authored"];

/// The preset file text, keys in the format's order, two-space indent, newline at the end.
fn preset_text(fields: &[(&str, Value)], params: &Map<String, Value>) -> String {
    let mut out = String::from("{\n");
    for (i, (k, v)) in fields.iter().enumerate() {
        out.push_str(&format!("  \"{k}\": "));
        if *k == "params" {
            if params.is_empty() {
                out.push_str("{}");
            } else {
                out.push_str("{\n");
                let lines: Vec<String> = params.iter().map(|(pk, pv)| format!("    \"{pk}\": {}", text(pv))).collect();
                out.push_str(&lines.join(",\n"));
                out.push_str("\n  }");
            }
        } else if *k == "source" {
            let lines: Vec<String> = SOURCE_KEYS.iter().filter_map(|sk| v.get(*sk).map(|sv| format!("    \"{sk}\": {}", text(sv)))).collect();
            out.push_str("{\n");
            out.push_str(&lines.join(",\n"));
            out.push_str("\n  }");
        } else {
            out.push_str(&text(v));
        }
        out.push_str(if i + 1 < fields.len() { ",\n" } else { "\n" });
    }
    out.push_str("}\n");
    out
}

/// `library.save`: writes a document material as one of the user's presets.
pub(crate) fn save(st: &State, args: &Value) -> Result<Value> {
    let raw = args.get("material").or_else(|| args.get("key")).and_then(key_of).ok_or_else(|| EngineError::args("needs material (a material key)"))?;
    let m = st.editor.document().material(MaterialKey(raw)).ok_or_else(|| EngineError::args(format!("no material with key {raw}")))?;
    let name = get_str(args, "name").map(str::trim).filter(|s| !s.is_empty()).unwrap_or(m.name.as_str()).to_string();
    if name.chars().count() > 48 {
        return Err(EngineError::args("name is longer than 48 characters"));
    }
    let cat = get_str(args, "category").ok_or_else(|| EngineError::args("needs category (Metal, Plastic, ...)"))?;
    let (category, folder, _) = preset::category(cat).ok_or_else(|| EngineError::args(format!("unknown category \"{cat}\"")))?;
    let t = material_type(&m.type_id).or_else(|| material_type("generic")).ok_or_else(|| EngineError::state("no generic material type"))?;
    let now = serde_json::to_value(m.params).map_err(|e| EngineError::state(e.to_string()))?;
    let defaults = serde_json::to_value(t.params).map_err(|e| EngineError::state(e.to_string()))?;
    let mut params = Map::new();
    for (k, v) in now.as_object().into_iter().flatten() {
        if defaults.get(k) != Some(v) {
            params.insert(k.clone(), rounded(v));
        }
    }
    let base = slugify(&name);
    let mut slug = base.clone();
    let mut n = 2;
    while taken(&slug) {
        slug = format!("{base}-{n}");
        n += 1;
    }
    let id = format!("{USER_PREFIX}{slug}");
    let mut notes = Vec::new();
    if !m.slots.is_empty() || !m.textures.is_empty() {
        notes.push("texture slots and textures are not part of a preset file and were left out".to_string());
    }
    if m.graph.is_some() {
        notes.push("the material's node graph is not stored; applying the preset starts from its type's graph".to_string());
    }
    let mut tags: Vec<String> = Vec::new();
    if t.graph.is_some() {
        tags.push("needs-graph".into());
    }
    let authored: Vec<String> = params.keys().cloned().collect();
    let fields = [
        ("format", json!(preset::FORMAT)),
        ("version", json!(preset::VERSION)),
        ("id", json!(id)),
        ("name", json!(name)),
        ("category", json!(category)),
        ("type", json!(t.id)),
        ("params", Value::Null),
        ("tags", json!(tags)),
        ("source", json!({"kind": "authored", "reference": "", "urls": [], "notes": format!("Saved from the material \"{}\" of a FormShot document.", m.name), "authored": authored})),
        ("licence", json!("NOASSERTION")),
    ];
    let body = preset_text(&fields, &params);
    let dir = store::user_materials().ok_or_else(|| EngineError::state("no user data folder (set FORMSHOT_USER_DATA)"))?.join(folder);
    let file = dir.join(format!("{slug}.json"));
    preset::parse(body.as_bytes(), &id, folder, file.clone(), true).map_err(lib_err)?;
    locate::write_atomic(&file, body.as_bytes()).map_err(|e| EngineError::File(format!("the preset {} could not be written: {e}", file.display())))?;
    let p: Preset = store::find(&id).map_err(lib_err)?;
    Ok(json!({"id": id, "entry": p.entry(false), "file": file.to_string_lossy(), "notes": notes}))
}

/// `library.remove`: deletes one of the user's presets (built-ins are refused).
pub(crate) fn remove(args: &Value) -> Result<Value> {
    let id = super::id_of(args)?;
    if !id.starts_with(USER_PREFIX) {
        return Err(EngineError::args(format!("{id} is a built-in preset; only the user's own presets (user/...) can be removed")));
    }
    let slug = &id[USER_PREFIX.len()..];
    let root = store::user_materials().ok_or_else(|| EngineError::state("no user data folder (set FORMSHOT_USER_DATA)"))?;
    let file = preset::CATEGORIES
        .iter()
        .map(|(_, f)| root.join(f).join(format!("{slug}.json")))
        .find(|p| preset::valid_slug(slug) && p.is_file())
        .ok_or_else(|| EngineError::args(format!("no user preset \"{slug}\"")))?;
    std::fs::remove_file(&file).map_err(|e| EngineError::File(format!("the preset {} could not be removed: {e}", file.display())))?;
    let mut reply = json!({"id": id, "removed": true});
    if let Err(e) = state::forget(id) {
        reply["warnings"] = json!([e]);
    }
    Ok(reply)
}
