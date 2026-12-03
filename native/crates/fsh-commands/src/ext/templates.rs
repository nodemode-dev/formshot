//! Material templates: rules that put library materials on imported parts by name (0.9.0).

mod model;
mod plan;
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

fn rule_schema() -> Value {
    json!({"type": "object", "properties": {
        "field": {"type": "string", "enum": model::FIELDS, "default": "material", "description": "What the pattern is matched against: material (the name of the material the part came in with), part (the part's name) or metadata (the value of key)"},
        "key": {"type": "string", "description": "Metadata key, for field metadata (source.node, cad.mesh, ...)"},
        "pattern": {"type": "string", "minLength": 1, "maxLength": 256, "description": "Case-insensitive glob: * any run of characters, ? one character, \\ makes the next one literal"},
        "preset": {"type": "string", "description": "Library preset id to apply (metal/aluminium-brushed)"},
        "material": {"type": "object", "description": "A document material (material JSON, without textures) to apply instead of a preset"}
    }, "required": ["pattern"], "additionalProperties": false})
}

fn save_args() -> Value {
    json!({"type": "object", "properties": {
        "name": {"type": "string", "minLength": 1, "maxLength": model::MAX_NAME, "description": "Template name"},
        "description": {"type": "string", "maxLength": 500, "description": "What the template is for"},
        "rules": {"type": "array", "items": rule_schema(), "maxItems": 1000, "description": "Rules in order; the first rule matching a part decides its material"},
        "id": id_arg("Replace this user template (user/...) instead of saving a new one")
    }, "required": ["name", "rules"], "additionalProperties": false})
}

fn parts_args(what: &str) -> Value {
    json!({"type": "object", "properties": {
        "id": id_arg("Template id"),
        "parts": {"type": "array", "items": {"type": ["integer", "string"]}, "description": what}
    }, "required": ["id"], "additionalProperties": false})
}

fn preview_args() -> Value {
    parts_args("Parts or groups whose parts to look at (every part when absent)")
}

fn apply_args() -> Value {
    parts_args("Parts or groups whose parts the template dresses (every part when absent)")
}

fn capture_args() -> Value {
    json!({"type": "object", "properties": {
        "name": {"type": "string", "minLength": 1, "maxLength": model::MAX_NAME, "description": "Name of the captured template"},
        "description": {"type": "string", "maxLength": 500, "description": "What the template is for"},
        "save": {"type": "boolean", "default": false, "description": "Also save it as one of the user's templates (otherwise only answered, ready for template.save)"}
    }, "required": ["name"], "additionalProperties": false})
}

fn remove_args() -> Value {
    json!({"type": "object", "properties": {"id": id_arg("Id of one of the user's own templates (user/...)")}, "required": ["id"], "additionalProperties": false})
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
    ExtCommand {
        name: "template.save",
        description: "Save a material template as one of the user's own (user/<slug>), or replace one given id; every pattern is checked and every preset id must be in the library.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: save_args,
    },
    ExtCommand {
        name: "template.remove",
        description: "Delete one of the user's own material templates; FormShot's own cannot be removed.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: remove_args,
    },
    ExtCommand {
        name: "template.preview",
        description: "Which material a template would put on each part without changing anything: per part its source material name, current material, the first rule matching it and the target, with counts of matched, unmatched and changing parts and the parts per rule.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: preview_args,
    },
    ExtCommand {
        name: "template.apply",
        description: "Apply a material template as one undo step: each part takes the material of the first rule matching it (a library preset built as library.apply builds it, or the template's stored material; an identical document material is reused), parts no rule matches keep theirs, and each changed part keeps its original material name in source.material.",
        level: ChangeLevel::Region,
        mutates: true,
        read_only: false,
        schema: apply_args,
    },
    ExtCommand {
        name: "template.capture",
        description: "A material template from the current document: one rule per distinct source material name on parts, applying the material those parts wear now, stored in the template (textures left out); answered with notes, and saved as a user template when save is true.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: capture_args,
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

/// Checks a template before it is written: its words, and that every preset it names builds a material.
fn check(t: &Template) -> Result<()> {
    model::check_words(&t.name, &t.description).map_err(EngineError::args)?;
    let mut errors = Vec::new();
    for id in t.presets() {
        if let Err(e) = preset_material(id) {
            errors.push(e);
        }
    }
    if errors.is_empty() {
        Ok(())
    } else {
        Err(EngineError::args(errors.join("; ")))
    }
}

/// Writes a template the user named: a new `user/<slug>`, or `replace` when given.
pub(crate) fn save_template(name: &str, description: &str, rules: Vec<model::Rule>, replace: Option<&str>) -> Result<Value> {
    let name = name.trim();
    let id = match replace {
        Some(id) => {
            let id = id.trim();
            if !id.starts_with(store::USER_PREFIX) {
                return Err(EngineError::args(format!("{id} is one of FormShot's templates; only the user's own (user/...) can be replaced")));
            }
            store::find(id).map_err(tpl_err)?;
            id.to_string()
        }
        None => format!("{}{}", store::USER_PREFIX, store::free_slug(name).map_err(EngineError::state)?),
    };
    let t = Template { id, name: name.to_string(), description: description.to_string(), rules };
    check(&t)?;
    let file = store::write(&t).map_err(|e| EngineError::File(e))?;
    Ok(json!({"id": t.id, "name": t.name, "rules": t.rules.len(), "file": file.to_string_lossy(), "replaced": replace.is_some()}))
}

fn save(args: &Value) -> Result<Value> {
    let name = get_str(args, "name").ok_or_else(|| EngineError::args("needs name"))?;
    let description = match args.get("description") {
        None | Some(Value::Null) => "",
        Some(Value::String(s)) => s.as_str(),
        Some(_) => return Err(EngineError::args("description must be text")),
    };
    let rules = model::rules_from(args.get("rules")).map_err(EngineError::args)?;
    let replace = match args.get("id") {
        None | Some(Value::Null) => None,
        Some(Value::String(s)) => Some(s.as_str()),
        Some(_) => return Err(EngineError::args("id must be a user template id (user/...)")),
    };
    save_template(name, description, rules, replace)
}

fn remove(args: &Value) -> Result<Value> {
    let id = id_of(args)?;
    let file = store::remove(id).map_err(|e| if e.starts_with("no ") || e.contains("FormShot's") { EngineError::args(e) } else { EngineError::File(e) })?;
    Ok(json!({"id": id, "removed": true, "file": file.to_string_lossy()}))
}

fn preview(st: &State, args: &Value) -> Result<Value> {
    let (t, _) = load(id_of(args)?)?;
    let doc = st.editor.document();
    let nodes = plan::parts_arg(doc, args)?;
    let parts = plan::parts_of(doc, nodes.as_deref());
    let p = plan::plan(doc, &t, &parts)?;
    Ok(plan::preview_json(doc, &t, &p))
}

/// Dresses parts with a template as one undo step (the import's `template` argument lands here too).
pub(crate) fn dress(engine: &Engine, st: &mut State, t: &Template, nodes: Option<&[fsh_core::NodeId]>) -> Result<Value> {
    let parts = plan::parts_of(st.editor.document(), nodes);
    let p = plan::plan(st.editor.document(), t, &parts)?;
    plan::apply(engine, st, t, &p)
}

fn apply(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let (t, _) = load(id_of(args)?)?;
    let nodes = plan::parts_arg(st.editor.document(), args)?;
    dress(engine, st, &t, nodes.as_deref())
}

fn capture(st: &State, args: &Value) -> Result<Value> {
    let name = get_str(args, "name").map(str::trim).filter(|s| !s.is_empty()).ok_or_else(|| EngineError::args("needs name"))?;
    let description = get_str(args, "description").unwrap_or("");
    model::check_words(name, description).map_err(EngineError::args)?;
    let (rules, notes) = plan::capture(st.editor.document());
    if rules.is_empty() {
        return Err(EngineError::state("no part wears a named material, so there is nothing to capture"));
    }
    let mut reply = json!({
        "name": name,
        "description": description,
        "rules": rules.iter().map(model::Rule::json).collect::<Vec<_>>(),
        "notes": notes,
    });
    if crate::util::get_bool(args, "save").unwrap_or(false) {
        reply["saved"] = save_template(name, description, rules, None)?;
    }
    Ok(reply)
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "template.capture" => capture(st, args),
        "template.preview" => preview(st, args),
        "template.apply" => apply(engine, st, args),
        "template.list" => list(),
        "template.get" => get(args),
        "template.save" => save(args),
        "template.remove" => remove(args),
        _ => return None,
    })
}
