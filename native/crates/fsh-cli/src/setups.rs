use crate::{apply_overrides, is_movie, is_queued, is_sequence, render_one, run, Failure, Outcome, Parsed};
use fsh_commands::Engine;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

const TOKENS: [&str; 4] = ["name", "shot", "config", "frame"];

/// Something of the document chosen by name on the command line: a camera, shot, configuration or studio.
struct Named {
    id: String,
    name: String,
    also: Option<String>,
    value: Value,
}

struct Setup<'a> {
    config: Option<&'a Named>,
    shot: Option<&'a Named>,
    label: String,
    path: PathBuf,
}

/// A token value made safe for a file name, by the render queue's rule.
fn safe(v: &str) -> String {
    let s: String = v.chars().map(|c| if c.is_alphanumeric() || matches!(c, ' ' | '-' | '_' | '.' | '(' | ')') { c } else { '_' }).collect();
    let s = s.trim().trim_matches('.').to_string();
    if s.is_empty() {
        "_".into()
    } else {
        s
    }
}

fn check_template(t: &str) -> Result<(), Failure> {
    if t.contains(['/', '\\']) {
        return Err(Failure::Usage(format!("--name is a file name without a folder (the output's folder is used), got \"{t}\"")));
    }
    let mut rest = t;
    while let Some(open) = rest.find('{') {
        let after = &rest[open + 1..];
        let close = after.find('}').ok_or_else(|| Failure::Usage(format!("--name \"{t}\" has a {{ without }}")))?;
        let token = &after[..close];
        if !TOKENS.contains(&token) {
            return Err(Failure::Usage(format!("--name takes the tokens {{name}}, {{shot}}, {{config}} and {{frame}}, not {{{token}}}")));
        }
        rest = &after[close + 1..];
    }
    if rest.contains('}') {
        return Err(Failure::Usage(format!("--name \"{t}\" has a }} without {{")));
    }
    if t.trim().is_empty() {
        return Err(Failure::Usage("--name needs a file name".into()));
    }
    Ok(())
}

fn fill(template: &str, values: &[(&str, String)]) -> String {
    values.iter().fold(template.to_string(), |s, (k, v)| s.replace(&format!("{{{k}}}"), v))
}

fn listing(what: &str, items: &[Named]) -> String {
    if items.is_empty() {
        return format!("the document has no {what}s");
    }
    let names: Vec<String> = items.iter().map(|n| format!("\"{}\"", n.name)).collect();
    format!("the {what}s are {}", names.join(", "))
}

/// The item `given` names: its exact name, else its id, else a name that matches ignoring case; never a guess
/// between two.
fn pick<'a>(what: &str, given: &str, items: &'a [Named]) -> Result<&'a Named, Failure> {
    let exact: Vec<&Named> = items.iter().filter(|n| n.name == given).collect();
    if exact.len() > 1 {
        let ids: Vec<&str> = exact.iter().map(|n| n.id.as_str()).collect();
        return Err(Failure::Run(format!("{} {what}s are named \"{given}\": give the id instead ({})", exact.len(), ids.join(", "))));
    }
    if let Some(n) = exact.first().copied().or_else(|| items.iter().find(|n| n.id == given)) {
        return Ok(n);
    }
    let lower = given.to_lowercase();
    let folded: Vec<&Named> = items.iter().filter(|n| n.name.to_lowercase() == lower || n.also.as_deref().is_some_and(|a| a.to_lowercase() == lower)).collect();
    match folded.as_slice() {
        [one] => Ok(one),
        [] => Err(Failure::Run(format!("no {what} named \"{given}\": {}", listing(what, items)))),
        many => {
            let names: Vec<String> = many.iter().map(|n| format!("\"{}\"", n.name)).collect();
            Err(Failure::Run(format!("\"{given}\" could be the {what}s {}: give the full name", names.join(", "))))
        }
    }
}

fn cameras(engine: &Engine) -> Result<Vec<Named>, Failure> {
    let s = run(engine, "scene.summary", json!({}))?;
    Ok(s["cameras"]
        .as_array()
        .into_iter()
        .flatten()
        .enumerate()
        .map(|(i, c)| Named { id: i.to_string(), name: c["name"].as_str().unwrap_or("").to_string(), also: None, value: json!(c["index"].as_u64().unwrap_or(i as u64)) })
        .collect())
}

fn shots(engine: &Engine) -> Result<Vec<Named>, Failure> {
    let s = run(engine, "shot.list", json!({}))?;
    Ok(s["shots"]
        .as_array()
        .into_iter()
        .flatten()
        .map(|v| {
            let id = v["id"].as_str().unwrap_or("").to_string();
            Named { name: v["name"].as_str().unwrap_or("").to_string(), also: None, value: json!(id), id }
        })
        .collect())
}

fn configs(engine: &Engine) -> Result<Vec<Named>, Failure> {
    let s = run(engine, "config.list", json!({"limit": 10000}))?;
    if s["more"].as_u64().unwrap_or(0) > 0 {
        eprintln!("formshot-engine: warning: the configurator has {} valid configurations; the first {} are used", s["total"], s["listed"]);
    }
    Ok(s["configurations"]
        .as_array()
        .into_iter()
        .flatten()
        .enumerate()
        .map(|(i, v)| {
            let choices: Vec<&str> = v["choices"].as_array().into_iter().flatten().filter_map(|c| c["choice_name"].as_str()).collect();
            Named { id: (i + 1).to_string(), name: v["name"].as_str().unwrap_or("").to_string(), also: Some(choices.join(" ")), value: v["selection"].clone() }
        })
        .collect())
}

/// The studio preset `given` names: a built-in or user preset by id or name, or a preset file.
fn studio(engine: &Engine, given: &str) -> Result<Named, Failure> {
    let path = Path::new(given);
    if given.to_ascii_lowercase().ends_with(".json") && path.is_file() {
        let full = std::path::absolute(path).map_err(|e| Failure::Run(format!("{given}: {e}")))?;
        return Ok(Named { id: given.into(), name: given.into(), also: None, value: json!(full) });
    }
    let s = run(engine, "studio.list", json!({}))?;
    let presets: Vec<Named> = s["presets"]
        .as_array()
        .into_iter()
        .flatten()
        .map(|v| Named {
            id: v["id"].as_str().unwrap_or("").to_string(),
            name: v["name"].as_str().unwrap_or("").to_string(),
            also: None,
            value: v.clone(),
        })
        .collect();
    if presets.is_empty() {
        let why = s["warnings"].as_array().and_then(|w| w.first()).and_then(Value::as_str).unwrap_or("no studio presets were found");
        return Err(Failure::Run(format!("--studio \"{given}\": {why}")));
    }
    let p = pick("studio preset", given, &presets)?;
    if p.value["valid"] == false {
        return Err(Failure::Run(format!("studio preset \"{}\" does not validate: {}", p.name, p.value["error"].as_str().unwrap_or("unknown error"))));
    }
    let preset = p.value["path"].as_str().map(|s| json!(s)).ok_or_else(|| Failure::Run(format!("studio preset \"{}\" has no file", p.name)))?;
    Ok(Named { id: p.id.clone(), name: p.name.clone(), also: None, value: preset })
}

fn chosen(flag: &str, what: &str, given: Option<&str>, all: bool, items: Vec<Named>) -> Result<Vec<Named>, Failure> {
    if all {
        if items.is_empty() {
            return Err(Failure::Run(format!("--all-{flag}s: the document has no {what}s")));
        }
        return Ok(items);
    }
    match given {
        Some(g) => {
            let id = pick(what, g, &items)?.id.clone();
            Ok(items.into_iter().filter(|n| n.id == id).collect())
        }
        None => Ok(Vec::new()),
    }
}

fn current_frame(engine: &Engine) -> String {
    let frame = engine.dispatch_value("anim.status", json!({})).ok().and_then(|s| s["frame"].as_u64()).unwrap_or(1);
    format!("{frame:04}")
}

/// The file a render to `path` writes first (the beauty): the queue names it by its format's extension.
fn written(p: &Parsed, path: &Path, ext: &str) -> PathBuf {
    if is_movie(ext) || !is_queued(p, ext) {
        return path.to_path_buf();
    }
    let format = p.value("format").unwrap_or(ext);
    match fsh_io::write::Format::from_extension(format) {
        Some(f) => path.with_extension(f.extension()),
        None => path.to_path_buf(),
    }
}

/// `render` with its setups: a studio preset applied once, then for each configuration and shot chosen (one when
/// none is), the shot, the configuration and the camera applied inside a history group, the render, and the group
/// abandoned, so every setup starts from the same document. Every name is checked before anything renders.
pub(crate) fn render(engine: &Engine, p: &Parsed, output: &str, selected: Option<String>) -> Outcome {
    let all_shots = p.flag("all-shots");
    let all_configs = p.flag("all-configs");
    if all_shots && p.value("shot").is_some() {
        return Err(Failure::Usage("--shot and --all-shots cannot be given together".into()));
    }
    if all_configs && p.value("config").is_some() {
        return Err(Failure::Usage("--config and --all-configs cannot be given together".into()));
    }
    let template = p.value("name");
    if let Some(t) = template {
        check_template(t)?;
    }
    let studio = p.value("studio").map(|s| studio(engine, s)).transpose()?;
    let shot_list = chosen("shot", "shot", p.value("shot"), all_shots, shots(engine)?)?;
    let config_list = chosen("config", "configuration", p.value("config"), all_configs, configs(engine)?)?;
    if let Some(t) = template {
        if t.contains("{shot}") && shot_list.is_empty() {
            return Err(Failure::Usage("--name uses {shot}, but no shot is rendered: add --shot NAME or --all-shots".into()));
        }
        if t.contains("{config}") && config_list.is_empty() {
            return Err(Failure::Usage("--name uses {config}, but no configuration is rendered: add --config NAME or --all-configs".into()));
        }
    }
    if let Some(s) = &studio {
        let r = run(engine, "studio.apply", json!({"preset": s.value, "keep_cameras": p.value("camera").is_some()}))?;
        println!("studio: {}", s.name);
        for w in r["warnings"].as_array().into_iter().flatten() {
            eprintln!("formshot-engine: warning: {}", w.as_str().unwrap_or_default());
        }
    }
    let camera = match p.value("camera") {
        Some(c) => Some(pick("camera", c, &cameras(engine)?)?.value.clone()),
        None => None,
    };
    let out = Path::new(output);
    let ext = out.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default();
    let suffix = out.extension().and_then(|e| e.to_str()).map(|e| format!(".{e}")).unwrap_or_default();
    let stem = out.file_stem().and_then(|s| s.to_str()).ok_or_else(|| Failure::Usage(format!("{output} has no file name")))?.to_string();
    let folder = out.parent().map(Path::to_path_buf).unwrap_or_default();
    let sequence = is_sequence(p, &ext);
    let multi = all_shots || all_configs;
    let frame = if sequence { None } else { Some(current_frame(engine)) };
    let configs: Vec<Option<&Named>> = if config_list.is_empty() { vec![None] } else { config_list.iter().map(Some).collect() };
    let shots: Vec<Option<&Named>> = if shot_list.is_empty() { vec![None] } else { shot_list.iter().map(Some).collect() };
    let mut plan: Vec<Setup> = Vec::new();
    for c in &configs {
        for s in &shots {
            let label = match (c, s) {
                (Some(c), Some(s)) => format!("{} {}", c.name, s.name),
                (Some(c), None) => c.name.clone(),
                (None, Some(s)) => s.name.clone(),
                (None, None) => stem.clone(),
            };
            let mut values = vec![("name", safe(&label)), ("shot", s.map(|s| safe(&s.name)).unwrap_or_default()), ("config", c.map(|c| safe(&c.name)).unwrap_or_default())];
            if let Some(f) = &frame {
                values.push(("frame", f.clone()));
            }
            let base = match template {
                Some(t) => fill(t, &values),
                None if multi => format!("{stem}_{}", safe(&label)),
                None => stem.clone(),
            };
            let mut name = base.clone();
            let mut k = 2;
            while plan.iter().any(|q| q.path == folder.join(format!("{name}{suffix}"))) {
                name = format!("{base}_{k}");
                k += 1;
            }
            plan.push(Setup { config: *c, shot: *s, label, path: folder.join(format!("{name}{suffix}")) });
        }
    }
    let skip = p.flag("skip-existing");
    let (mut rendered, mut skipped) = (0usize, 0usize);
    for (i, s) in plan.iter().enumerate() {
        if multi {
            println!("setup {}/{}: {}", i + 1, plan.len(), s.label);
        }
        let target = written(p, &s.path, &ext);
        if skip && !(sequence && !is_movie(&ext)) && target.exists() {
            println!("skipped {} (the file exists)", target.display());
            skipped += 1;
            continue;
        }
        run(engine, "history.begin_group", json!({"label": "formshot-engine render"}))?;
        let result = render_setup(engine, p, s, camera.as_ref(), selected.clone(), skip);
        let undone = run(engine, "history.abandon_group", json!({}));
        result?;
        undone?;
        rendered += 1;
    }
    if multi {
        println!("{} setups: {rendered} rendered, {skipped} skipped", plan.len());
    }
    Ok(())
}

fn render_setup(engine: &Engine, p: &Parsed, s: &Setup, camera: Option<&Value>, selected: Option<String>, skip: bool) -> Outcome {
    if let Some(shot) = s.shot {
        let r = run(engine, "shot.apply", json!({"id": shot.value}))?;
        if let Some(gone) = r["skipped"].as_array().filter(|a| !a.is_empty()) {
            eprintln!("formshot-engine: note: shot \"{}\" names {} lights or nodes that are gone; they were skipped", shot.name, gone.len());
        }
    }
    if let Some(c) = s.config {
        run(engine, "config.apply", json!({"selection": c.value}))?;
    }
    if let Some(index) = camera {
        run(engine, "camera.set_active", json!({"index": index}))?;
    }
    apply_overrides(engine, p)?;
    render_one(engine, p, &s.path.to_string_lossy(), selected, skip)
}
