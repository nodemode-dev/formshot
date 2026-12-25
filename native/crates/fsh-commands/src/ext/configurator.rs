//! The configurator: listing every valid configuration and rendering them all (0.9.0).

use super::output::{queue_documents, Queued};
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_str, get_u32};
use fsh_scene::configurator::{active_variant_names, problems, Configurator, Space, SEARCH_BUDGET};
use fsh_scene::{ChangeLevel, Command, Document, Editor};
use serde_json::{json, Map, Value};
use std::collections::BTreeMap;

const DEFAULT_LIMIT: u32 = 100;
const MAX_LIMIT: u32 = 10_000;
const DEFAULT_NAME: &str = "{project}_{config}_{pass}";

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn limit_prop(what: &str) -> Value {
    json!({"type": "integer", "minimum": 1, "maximum": MAX_LIMIT, "default": DEFAULT_LIMIT, "description": what})
}

fn list_schema() -> Value {
    json!({"type": "object", "properties": {"limit": limit_prop("Most configurations listed; the count covers them all")}, "additionalProperties": false})
}

fn render_all_schema() -> Value {
    let mut s = super::output::add_schema();
    if let Some(p) = s.get_mut("properties").and_then(Value::as_object_mut) {
        p.remove("project");
        p.insert("limit".into(), limit_prop("Most configurations queued, in list order"));
        p.insert("name".into(), json!({"type": "string", "default": DEFAULT_NAME, "description": "File name template without extension; render.queue_add's tokens plus {config} (the configuration's name) and {variant} (the active variants)"}));
    }
    s
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "config.get",
        description: "The configurator: options with their choices and actions, the choice in force for each, whether each choice keeps every rule with the other options as they are (allowed; config.select on a choice that is not moves other options), the rules, and the current configuration's name and whether it keeps every rule.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "config.check",
        description: "Problems with the configurator: rules naming missing options or choices, options with no valid choice, choices that no valid configuration can use, a current configuration that breaks a rule, and actions naming missing nodes, materials, variants, model sets or shots. ok is true when there are none.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "config.list",
        description: "Every valid configuration (one choice per option that keeps every rule), in option and choice order, up to limit, with the total count. Each has a name made from option and choice names and its selection for config.apply.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: list_schema,
    },
    ExtCommand {
        name: "config.render_all",
        description: "Queue one final render per valid configuration (up to limit): each renders a copy of the document with that configuration applied, at the time shown (anim.seek), so the open document never changes. Takes render.queue_add's arguments; file names may use {config} and {variant}, and default to {project}_{config}_{pass}. Answers the new jobs.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: render_all_schema,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "config.get" => Ok(get(st.editor.document())),
        "config.check" => Ok(check(st.editor.document())),
        "config.list" => list(st.editor.document(), args),
        "config.render_all" => render_all(engine, st, args),
        _ => return None,
    })
}

fn limit(args: &Value) -> Result<usize> {
    match get_u32(args, "limit")? {
        Some(0) => Err(EngineError::args("limit must be at least 1")),
        Some(n) => Ok(n.min(MAX_LIMIT) as usize),
        None => Ok(DEFAULT_LIMIT as usize),
    }
}

fn selection_json(sel: &[(String, String)]) -> Value {
    Value::Object(sel.iter().map(|(o, c)| (o.clone(), Value::String(c.clone()))).collect::<Map<_, _>>())
}

fn configuration_json(c: &Configurator, space: &Space, assign: &[usize], current: &[usize]) -> Value {
    let choices: Vec<Value> = space
        .options
        .iter()
        .zip(assign)
        .map(|(&i, &k)| {
            let o = &c.options[i];
            json!({"option": o.id, "option_name": o.name, "choice": o.choices[k].id, "choice_name": o.choices[k].name})
        })
        .collect();
    json!({
        "name": space.name(c, assign),
        "selection": selection_json(&space.selection(c, assign)),
        "choices": choices,
        "current": assign == current,
    })
}

fn get(doc: &Document) -> Value {
    let c = &doc.data().configurator;
    let space = Space::new(c);
    let current = space.current(c);
    let options: Vec<Value> = c
        .options
        .iter()
        .enumerate()
        .map(|(i, o)| {
            let mut v = serde_json::to_value(o).unwrap_or(Value::Null);
            v["current"] = o.current().map_or(Value::Null, |k| Value::String(o.choices[k].id.clone()));
            if let (Some(p), Some(list)) = (space.position(i), v.get_mut("choices").and_then(Value::as_array_mut)) {
                for (k, ch) in list.iter_mut().enumerate() {
                    let mut with = current.clone();
                    with[p] = k;
                    ch["allowed"] = Value::Bool(space.is_valid(&with));
                }
            }
            v
        })
        .collect();
    json!({
        "options": options,
        "rules": serde_json::to_value(&c.rules).unwrap_or(Value::Null),
        "configuration": if space.sizes.is_empty() { Value::Null } else { configuration_json(c, &space, &current, &current) },
        "valid": space.is_valid(&current),
    })
}

fn check(doc: &Document) -> Value {
    let list = problems(doc);
    json!({"ok": list.is_empty(), "count": list.len(), "problems": serde_json::to_value(&list).unwrap_or(Value::Null)})
}

fn list(doc: &Document, args: &Value) -> Result<Value> {
    let limit = limit(args)?;
    let c = &doc.data().configurator;
    let space = Space::new(c);
    if space.sizes.is_empty() {
        return Ok(json!({"total": 0, "complete": true, "limit": limit, "configurations": []}));
    }
    let current = space.current(c);
    let l = space.enumerate(limit, SEARCH_BUDGET);
    let configurations: Vec<Value> = l.configurations.iter().map(|a| configuration_json(c, &space, a, &current)).collect();
    Ok(json!({
        "total": l.total,
        "complete": l.complete,
        "limit": limit,
        "listed": configurations.len(),
        "more": l.total.saturating_sub(configurations.len() as u64),
        "configurations": configurations,
    }))
}

fn configured(doc: &Document, sel: &[(String, String)]) -> Result<Document> {
    let selection: BTreeMap<&str, &str> = sel.iter().map(|(o, c)| (o.as_str(), c.as_str())).collect();
    let mut ed = Editor::new(doc.clone());
    ed.execute(Command::from_name_args("config.apply", json!({"selection": selection}))?)?;
    Ok(ed.into_document())
}

fn render_all(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let limit = limit(args)?;
    if get_str(args, "project").is_some() {
        return Err(EngineError::args("config.render_all renders the open document; open the project first"));
    }
    let doc = st.editor.document().clone();
    let c = &doc.data().configurator;
    let space = Space::new(c);
    if space.sizes.is_empty() {
        return Err(EngineError::args("the configurator has no option with choices, so there is nothing to render"));
    }
    let l = space.enumerate(limit, SEARCH_BUDGET);
    if l.configurations.is_empty() {
        return Err(EngineError::args("no configuration keeps every rule; see config.check"));
    }
    let label = get_str(args, "label").unwrap_or("").trim().to_string();
    let mut items = Vec::with_capacity(l.configurations.len());
    let mut names = Vec::with_capacity(l.configurations.len());
    for a in &l.configurations {
        let name = space.name(c, a);
        let copy = configured(&doc, &space.selection(c, a)).map_err(|e| EngineError::args(format!("configuration \"{name}\" could not be applied: {e}")))?;
        let mut tokens = BTreeMap::new();
        tokens.insert("config", name.clone());
        let variants = active_variant_names(&copy);
        if !variants.is_empty() {
            tokens.insert("variant", variants.join(" - "));
        }
        let label = if label.is_empty() { name.clone() } else { format!("{label}: {name}") };
        items.push(Queued { doc: copy, label, tokens, time: st.editor.time(), measure: None });
        names.push(name);
    }
    let mut args = args.clone();
    if get_str(&args, "name").is_none() {
        args["name"] = json!(DEFAULT_NAME);
    }
    if let Some(o) = args.as_object_mut() {
        o.remove("limit");
    }
    let mut out = queue_documents(engine, st, &args, items)?;
    out["configurations"] = json!(names);
    out["total"] = json!(l.total);
    out["complete"] = json!(l.complete);
    out["more"] = json!(l.total.saturating_sub(names.len() as u64));
    Ok(out)
}
