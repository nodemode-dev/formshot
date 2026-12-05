use crate::msg::JobSpec;
use crate::{FarmError, Result};
use serde_json::Value;

const TOKENS: [&str; 4] = ["name", "shot", "config", "frame"];

/// A shot or configuration a batch renders: its name for file names, and the selector the worker resolves the way
/// `formshot-engine render --shot` or `--config` does (the name, or the id when two share the name).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Choice {
    pub name: String,
    pub selector: String,
}

/// What a batch renders.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Jobs {
    Shots,
    Configs,
    /// Frames `first` to `last` (from 1), every `step`th.
    Frames { first: u32, last: u32, step: u32 },
    Current,
}

/// The inputs of `plan`.
#[derive(Clone, Debug)]
pub struct Plan<'a> {
    pub jobs: Jobs,
    /// The name template; tokens `{name}`, `{shot}`, `{config}`, `{frame}`.
    pub template: Option<&'a str>,
    /// The document's title, the `{name}` of a frame range or the current view and the start of default names.
    pub title: &'a str,
    pub shots: &'a [Choice],
    pub configs: &'a [Choice],
    /// The frame shown now, the `{frame}` of jobs that are not a frame range.
    pub current_frame: u32,
    /// Size, samples, format and the other settings every job takes.
    pub base: &'a JobSpec,
}

/// A token value made safe for a file name, by the render queue's rule (the command line's setups use it too).
pub fn safe_name(v: &str) -> String {
    let s: String = v.chars().map(|c| if c.is_alphanumeric() || matches!(c, ' ' | '-' | '_' | '.' | '(' | ')') { c } else { '_' }).collect();
    let s = s.trim().trim_matches('.').to_string();
    if s.is_empty() {
        "_".into()
    } else {
        s
    }
}

fn invalid(m: impl Into<String>) -> FarmError {
    FarmError::Invalid(m.into())
}

/// Refuses a template with a folder, an unknown token or an unpaired brace, as the command line's `--name` does.
pub fn check_template(t: &str) -> Result<()> {
    if t.contains(['/', '\\']) {
        return Err(invalid(format!("the name template is a file name without a folder (the batch's folder is used), got \"{t}\"")));
    }
    let mut rest = t;
    while let Some(open) = rest.find('{') {
        let after = &rest[open + 1..];
        let close = after.find('}').ok_or_else(|| invalid(format!("the name template \"{t}\" has a {{ without }}")))?;
        let token = &after[..close];
        if !TOKENS.contains(&token) {
            return Err(invalid(format!("the name template takes the tokens {{name}}, {{shot}}, {{config}} and {{frame}}, not {{{token}}}")));
        }
        rest = &after[close + 1..];
    }
    if rest.contains('}') {
        return Err(invalid(format!("the name template \"{t}\" has a }} without {{")));
    }
    if t.trim().is_empty() {
        return Err(invalid("the name template needs a file name"));
    }
    Ok(())
}

/// `A-B` or `A`, frame numbers from 1.
pub fn parse_frames(v: &str) -> Result<(u32, u32)> {
    let bad = || invalid(format!("frames takes A-B or A (frame numbers from 1), got \"{v}\""));
    let (a, b) = v.split_once('-').unwrap_or((v, v));
    let a: u32 = a.trim().parse().map_err(|_| bad())?;
    let b: u32 = b.trim().parse().map_err(|_| bad())?;
    if a == 0 || b < a {
        return Err(bad());
    }
    Ok((a, b))
}

fn fill(template: &str, values: &[(&str, String)]) -> String {
    values.iter().fold(template.to_string(), |s, (k, v)| s.replace(&format!("{{{k}}}"), v))
}

fn choices(items: &[(String, String)]) -> Vec<Choice> {
    items
        .iter()
        .map(|(id, name)| {
            let shared = items.iter().filter(|(_, n)| n == name).count() > 1;
            Choice { name: name.clone(), selector: if shared || name.is_empty() { id.clone() } else { name.clone() } }
        })
        .collect()
}

/// The shots of a `shot.list` reply.
pub fn shot_choices(shot_list: &Value) -> Vec<Choice> {
    let items: Vec<(String, String)> = shot_list["shots"]
        .as_array()
        .into_iter()
        .flatten()
        .map(|v| (v["id"].as_str().unwrap_or("").to_string(), v["name"].as_str().unwrap_or("").to_string()))
        .collect();
    choices(&items)
}

/// The valid configurations of a `config.list` reply (ids count from 1, as the command line's `--config` takes them).
pub fn config_choices(config_list: &Value) -> Vec<Choice> {
    let items: Vec<(String, String)> = config_list["configurations"]
        .as_array()
        .into_iter()
        .flatten()
        .enumerate()
        .map(|(i, v)| ((i + 1).to_string(), v["name"].as_str().unwrap_or("").to_string()))
        .collect();
    choices(&items)
}

/// The jobs of a batch, each named from the template with the command line's tokens and rules: values made safe,
/// `{shot}` or `{config}` only when shots or configurations are rendered, a frame range's names given `_{frame}`
/// when the template has no `{frame}`, and equal names told apart with `_2`, `_3`.
pub fn plan(p: &Plan<'_>) -> Result<Vec<JobSpec>> {
    if let Some(t) = p.template {
        check_template(t)?;
        if t.contains("{shot}") && p.jobs != Jobs::Shots {
            return Err(invalid("the name template uses {shot}, but the batch renders no shots"));
        }
        if t.contains("{config}") && p.jobs != Jobs::Configs {
            return Err(invalid("the name template uses {config}, but the batch renders no configurations"));
        }
    }
    let title = safe_name(p.title);
    let current = format!("{:04}", p.current_frame);
    let mut out: Vec<JobSpec> = Vec::new();
    let mut push = |base: String, mut spec: JobSpec| {
        let mut name = base.clone();
        let mut k = 2;
        while out.iter().any(|j| j.name == name) {
            name = format!("{base}_{k}");
            k += 1;
        }
        spec.name = name;
        out.push(spec);
    };
    match p.jobs {
        Jobs::Shots | Jobs::Configs => {
            let (list, what) = if p.jobs == Jobs::Shots { (p.shots, "shots") } else { (p.configs, "configurations") };
            if list.is_empty() {
                return Err(invalid(format!("the document has no {what}")));
            }
            for c in list {
                let label = safe_name(&c.name);
                let (shot, config) = if p.jobs == Jobs::Shots { (label.clone(), String::new()) } else { (String::new(), label.clone()) };
                let values = [("name", label.clone()), ("shot", shot), ("config", config), ("frame", current.clone())];
                let base = match p.template {
                    Some(t) => fill(t, &values),
                    None => format!("{title}_{label}"),
                };
                let mut spec = p.base.clone();
                if p.jobs == Jobs::Shots {
                    spec.shot = Some(c.selector.clone());
                } else {
                    spec.config = Some(c.selector.clone());
                }
                push(base, spec);
            }
        }
        Jobs::Frames { first, last, step } => {
            if first == 0 || last < first || step == 0 {
                return Err(invalid(format!("a frame range runs from 1 up with a step of 1 or more, got {first}-{last} step {step}")));
            }
            let stem = match p.template {
                Some(t) => fill(t, &[("name", title.clone()), ("shot", String::new()), ("config", String::new())]),
                None => title.clone(),
            };
            let stem = if stem.contains("{frame}") { stem } else { format!("{stem}_{{frame}}") };
            for f in (first..=last).step_by(step as usize) {
                let mut spec = p.base.clone();
                spec.frame = Some(f);
                push(stem.replace("{frame}", &format!("{f:04}")), spec);
            }
        }
        Jobs::Current => {
            let base = match p.template {
                Some(t) => fill(t, &[("name", title.clone()), ("shot", String::new()), ("config", String::new()), ("frame", current)]),
                None => title.clone(),
            };
            push(base, p.base.clone());
        }
    }
    Ok(out)
}
