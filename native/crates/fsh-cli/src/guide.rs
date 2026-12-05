use crate::{parse, Failure, Outcome};
use fsh_commands::{Engine, EngineOptions};
use serde_json::{json, Value};

const COMMAND: &str = "help.guide";

fn text<'a>(v: &'a Value, keys: &[&str]) -> Option<&'a str> {
    keys.iter().find_map(|k| v[*k].as_str()).filter(|s| !s.is_empty())
}

fn print_examples(r: &Value) {
    let Some(examples) = r["examples"].as_array().filter(|a| !a.is_empty()) else { return };
    println!("\nExamples:");
    for e in examples {
        match (e.as_str(), e["name"].as_str()) {
            (Some(s), _) => println!("{s}"),
            (None, Some(name)) => println!("{{\"name\": {}, \"args\": {}}}", json!(name), e.get("args").cloned().unwrap_or_else(|| json!({}))),
            (None, None) => println!("{e}"),
        }
    }
}

fn print_pages(pages: &[Value]) {
    let ids: Vec<String> = pages.iter().map(|p| p.as_str().or_else(|| text(p, &["page", "id", "name"])).unwrap_or("").to_string()).collect();
    let width = ids.iter().map(|s| s.chars().count()).max().unwrap_or(0).min(28);
    for (page, id) in pages.iter().zip(&ids) {
        let title = text(page, &["title"]).or_else(|| text(page, &["name"]).filter(|n| n != id));
        let about = text(page, &["summary", "description"]);
        match (title, about) {
            (Some(t), Some(a)) => println!("  {id:<width$}  {t}: {a}"),
            (Some(t), None) | (None, Some(t)) => println!("  {id:<width$}  {t}"),
            (None, None) => println!("  {id}"),
        }
    }
    println!("\nformshot-engine guide <page> prints a page with its examples.");
}

/// `guide [PAGE]`: help.guide through the engine's dispatch, its pages listed or one page printed as markdown with
/// its example command lines; an engine whose catalogue has no help.guide says so.
pub(crate) fn run(args: &[String]) -> Outcome {
    let p = parse(args, &["json"])?;
    let page = match p.positional.as_slice() {
        [] => None,
        [one] => Some(one.clone()),
        [_, extra, ..] => return Err(Failure::Usage(format!("guide takes one page, not also \"{extra}\""))),
    };
    let catalogue = fsh_commands::catalogue_value();
    if !catalogue["commands"].as_array().is_some_and(|a| a.iter().any(|c| c["name"] == COMMAND)) {
        return Err(Failure::Run(format!(
            "this engine has no guide: its catalogue has no {COMMAND} command (formshot-engine {}). `formshot-engine catalogue` lists every command with its arguments.",
            fsh_commands::VERSION
        )));
    }
    let engine = Engine::with_options(EngineOptions { threaded: false, threads: 0 });
    let request = page.as_ref().map_or_else(|| json!({}), |pg| json!({"page": pg}));
    let r = crate::run(&engine, COMMAND, request)?;
    if p.flag("json") {
        println!("{}", serde_json::to_string_pretty(&r).unwrap_or_default());
        return Ok(());
    }
    let r = if r["page"].is_object() { r["page"].clone() } else { r };
    if let Some(md) = text(&r, &["markdown", "text", "content", "body"]) {
        println!("{}", md.trim_end());
        if !md.contains("```json") {
            print_examples(&r);
        }
        if let Some(next) = text(&r, &["next"]) {
            println!("\nNext: formshot-engine guide {next}");
        }
        return Ok(());
    }
    if let Some(pages) = r["pages"].as_array() {
        if let Some(t) = text(&r, &["title"]) {
            println!("{t}\n");
        }
        print_pages(pages);
        if let Some(start) = text(&r, &["start"]) {
            println!("Start with: formshot-engine guide {start}");
        }
        return Ok(());
    }
    println!("{}", serde_json::to_string_pretty(&r).unwrap_or_default());
    Ok(())
}
