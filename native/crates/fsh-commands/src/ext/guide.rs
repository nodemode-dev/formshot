//! The agent guide: paged help for agents and scripts, embedded in the engine (0.13.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};

/// The pages in reading order: id and markdown. A page's examples are the lines of its fenced `json` blocks.
const PAGES: &[(&str, &str)] = &[
    ("index", include_str!("guide/index.md")),
    ("rules", include_str!("guide/rules.md")),
    ("practice", include_str!("guide/practice.md")),
    ("open-and-frame", include_str!("guide/open-and-frame.md")),
    ("dress-parts", include_str!("guide/dress-parts.md")),
    ("studio-and-lights", include_str!("guide/studio-and-lights.md")),
    ("camera-and-lens", include_str!("guide/camera-and-lens.md")),
    ("render-and-output", include_str!("guide/render-and-output.md")),
    ("shots-and-configurator", include_str!("guide/shots-and-configurator.md")),
    ("export", include_str!("guide/export.md")),
    ("live-links-and-scripting", include_str!("guide/live-links-and-scripting.md")),
    ("plugins", include_str!("guide/plugins.md")),
];

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "help.guide",
    description: "The agent guide: how to drive FormShot well, in short pages with runnable examples. Without page, lists the pages (id, title, summary, example count) and the page to start with; with page, answers that page's markdown and its examples as {name, args} commands. Read index and rules before the first change.",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema,
}];

fn schema() -> Value {
    let ids: Vec<&str> = PAGES.iter().map(|p| p.0).collect();
    json!({"type": "object", "properties": {
        "page": {"type": "string", "enum": ids, "description": "Page id; the list of pages when absent"}
    }, "required": [], "additionalProperties": false})
}

/// The page's title (its first `# ` line) and summary (the first paragraph after it).
fn heading(text: &str) -> (&str, String) {
    let mut lines = text.lines();
    let title = lines.by_ref().find_map(|l| l.strip_prefix("# ")).unwrap_or("").trim();
    let summary: Vec<&str> = lines.skip_while(|l| l.trim().is_empty()).take_while(|l| !l.trim().is_empty()).map(str::trim).collect();
    (title, summary.join(" "))
}

/// Every line of the page's fenced `json` blocks that is a command object with a name.
fn examples(text: &str) -> Vec<Value> {
    let mut out = Vec::new();
    let mut fence: Option<bool> = None;
    for line in text.lines() {
        let t = line.trim();
        if let Some(info) = t.strip_prefix("```") {
            fence = match fence {
                Some(_) => None,
                None => Some(info.trim() == "json"),
            };
            continue;
        }
        if fence != Some(true) || t.is_empty() {
            continue;
        }
        if let Ok(v) = serde_json::from_str::<Value>(t) {
            if v.get("name").and_then(Value::as_str).is_some() {
                out.push(json!({"name": v["name"], "args": v.get("args").cloned().unwrap_or_else(|| json!({}))}));
            }
        }
    }
    out
}

fn list() -> Value {
    let pages: Vec<Value> = PAGES
        .iter()
        .map(|(id, text)| {
            let (title, summary) = heading(text);
            json!({"page": id, "title": title, "summary": summary, "examples": examples(text).len()})
        })
        .collect();
    json!({"start": "index", "count": pages.len(), "pages": pages, "next": "help.guide {page} answers one page"})
}

fn page(id: &str) -> Result<Value> {
    let Some(at) = PAGES.iter().position(|p| p.0 == id) else {
        let ids: Vec<&str> = PAGES.iter().map(|p| p.0).collect();
        return Err(EngineError::args(format!("no guide page \"{id}\"; the pages are {}", ids.join(", "))));
    };
    let text = PAGES[at].1;
    let (title, summary) = heading(text);
    Ok(json!({
        "page": id,
        "title": title,
        "summary": summary,
        "markdown": text,
        "examples": examples(text),
        "next": PAGES.get(at + 1).map(|p| p.0),
    }))
}

fn guide(args: &Value) -> Result<Value> {
    if let Some(o) = args.as_object() {
        if let Some(k) = o.keys().find(|k| k.as_str() != "page") {
            return Err(EngineError::args(format!("help.guide: unknown field `{k}`, expected `page`")));
        }
    }
    match args.get("page") {
        None | Some(Value::Null) => Ok(list()),
        Some(Value::String(id)) => page(id.trim()),
        Some(_) => Err(EngineError::args("help.guide: page must be a page id string")),
    }
}

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "help.guide" => Some(guide(args)),
        _ => None,
    }
}
