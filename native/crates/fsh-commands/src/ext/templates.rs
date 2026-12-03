//! Material templates: rules that put library materials on imported parts by name (0.9.0).

mod model;
mod store;

use super::library::preset::GraphMode;
use super::library::store as presets;
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::get_str;
use fsh_scene::{ChangeLevel, Material};
use model::{Target, Template};
use serde_json::{json, Value};
use std::collections::BTreeSet;

fn id_arg(what: &str) -> Value {
    json!({"type": "string", "minLength": 1, "description": what})
}

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn get_args() -> Value {
    json!({"type": "object", "properties": {"id": id_arg("Template id (cad-materials, user/my-rules)")}, "required": ["id"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "template.list",
        description: "The material templates: FormShot's own from the library's templates folder, then the user's own (user/...), each with its name, description, rule count, file, valid plus error, and the library presets it names that are missing.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "template.get",
        description: "One material template with its rules in order (field, key, pattern, and the preset or stored material each applies, with the preset's name).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: get_args,
    },
];

pub(crate) fn tpl_err(e: String) -> EngineError {
    if e.starts_with("no template") || e.starts_with("no user template") {
        return EngineError::args(e);
    }
    EngineError::state(e)
}

fn id_of(args: &Value) -> Result<&str> {
    get_str(args, "id").map(str::trim).filter(|s| !s.is_empty()).ok_or_else(|| EngineError::args("needs id (a template id such as cad-materials)"))
}

fn source_of(user: bool) -> &'static str {
    if user {
        "user"
    } else {
        "builtin"
    }
}

/// The ids of every preset the library offers now (built-in and the user's).
fn preset_ids() -> std::result::Result<BTreeSet<String>, String> {
    presets::all().map(|(_, all, _)| all.into_iter().map(|p| p.id).collect())
}

fn missing(t: &Template, known: &BTreeSet<String>) -> Vec<String> {
    t.presets().into_iter().filter(|id| !known.contains(*id)).map(str::to_string).collect()
}

/// The material a preset id builds, the same way `library.apply` builds it.
pub(crate) fn preset_material(id: &str) -> std::result::Result<(String, Material), String> {
    let p = presets::find(id)?;
    let m = p.material(GraphMode::Type)?;
    Ok((p.name, m))
}

fn list() -> Result<Value> {
    let (entries, mut warnings) = store::all();
    let known = preset_ids();
    if let Err(e) = &known {
        warnings.push(e.clone());
    }
    let mut out = Vec::with_capacity(entries.len());
    for e in &entries {
        let mut v = json!({"id": e.id, "source": source_of(e.user), "file": e.file.to_string_lossy()});
        match &e.template {
            Ok(t) => {
                let gone = known.as_ref().map(|k| missing(t, k)).unwrap_or_default();
                v["name"] = json!(t.name);
                v["description"] = json!(t.description);
                v["rules"] = json!(t.rules.len());
                v["presets"] = json!(t.presets().len());
                v["missing_presets"] = json!(gone);
                v["valid"] = json!(gone.is_empty());
                v["error"] = if gone.is_empty() { Value::Null } else { json!(format!("missing library presets: {}", gone.join(", "))) };
            }
            Err(err) => {
                v["name"] = json!(e.id);
                v["description"] = json!("");
                v["rules"] = json!(0);
                v["valid"] = json!(false);
                v["error"] = json!(err);
                warnings.push(format!("template {}: {err}", e.file.display()));
            }
        }
        out.push(v);
    }
    Ok(json!({
        "templates": out,
        "count": out.len(),
        "builtin_folder": store::builtin_dir().ok().map(|p| p.to_string_lossy().into_owned()),
        "user_folder": store::user_dir().map(|p| p.to_string_lossy().into_owned()),
        "warnings": warnings,
    }))
}

/// A template by id, ready to use; a broken file is an error naming its problem.
pub(crate) fn load(id: &str) -> Result<(Template, store::Entry)> {
    let mut e = store::find(id).map_err(tpl_err)?;
    let t = std::mem::replace(&mut e.template, Err(String::new())).map_err(|err| EngineError::state(format!("template {id}: {err}")))?;
    Ok((t, e))
}

fn rules_json(t: &Template) -> Vec<Value> {
    t.rules
        .iter()
        .enumerate()
        .map(|(i, r)| {
            let mut v = r.json();
            v["index"] = json!(i);
            match &r.target {
                Target::Preset(id) => match presets::find(id) {
                    Ok(p) => v["preset_name"] = json!(p.name),
                    Err(e) => v["error"] = json!(e),
                },
                Target::Inline(m) => v["material_name"] = json!(m.name),
            }
            v
        })
        .collect()
}

fn get(args: &Value) -> Result<Value> {
    let (t, e) = load(id_of(args)?)?;
    let rules = rules_json(&t);
    let gone: Vec<&Value> = rules.iter().filter(|r| r.get("error").is_some()).collect();
    Ok(json!({
        "id": t.id,
        "name": t.name,
        "description": t.description,
        "source": source_of(e.user),
        "file": e.file.to_string_lossy(),
        "valid": gone.is_empty(),
        "rules": rules,
    }))
}

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "template.list" => list(),
        "template.get" => get(args),
        _ => return None,
    })
}
