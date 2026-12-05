use crate::{Failure, Outcome};
use fsh_farm::dispatch::{self, WorkerInfo, WorkerState};
use fsh_farm::token::{self, Token};
use fsh_farm::FarmError;
use serde_json::json;
use std::time::Duration;

mod submit;

const USAGE: &str = "formshot-engine farm, the render farm's dispatcher side

Usage:
  formshot-engine farm token status [--json]      whether this machine has the farm token, its fingerprint and path
  formshot-engine farm token create [--replace]   make the farm token (every machine of the farm imports it)
  formshot-engine farm token import FILE          store the token another machine exported
  formshot-engine farm token export FILE          write this machine's token to a new file (0600)
  formshot-engine farm workers HOST[:PORT],... [--timeout S] [--json]
                                                  connect to each worker, shake hands and show its hello
  formshot-engine farm submit PROJECT.fshot --workers HOST[:PORT],... --out DIR
                  (--all-shots | --all-configs | --frames A-B [--step N] | --current) [options]
                                                  render a project's jobs on the workers and wait for every picture
      --name T         file name without extension; tokens {name}, {shot}, {config}, {frame}; default
                       <project>_{name} for shots and configurations, <project>_{frame} for frames, <project>
      --width W  --height H  --samples N  --seed S  --transparent
      --format F       png (default), jpeg or exr
      --device D       cpu, gpu or auto on the workers (default: each worker's own)
      --camera C  --studio S   render setups applied on the workers as render --camera and --studio do
      --skip-existing  leave out jobs whose picture is already in DIR
      --json           print the final batch status as JSON
  Workers listen on port 7740 unless given another; the token lives in <home>/.formshot/farm/token.
";

/// A tiny parser: `flags` take no value, every other `--option` takes one.
pub(super) struct Args {
    pub positional: Vec<String>,
    pub options: Vec<(String, Option<String>)>,
}

impl Args {
    pub(super) fn parse(args: &[String], valued: &[&str], flags: &[&str]) -> Result<Args, Failure> {
        let mut out = Args { positional: Vec::new(), options: Vec::new() };
        let mut i = 0;
        while i < args.len() {
            let a = &args[i];
            if let Some(name) = a.strip_prefix("--") {
                let (name, inline) = match name.split_once('=') {
                    Some((n, v)) => (n.to_string(), Some(v.to_string())),
                    None => (name.to_string(), None),
                };
                if flags.contains(&name.as_str()) {
                    if let Some(v) = &inline {
                        if !matches!(v.as_str(), "yes" | "true" | "on" | "1") {
                            if matches!(v.as_str(), "no" | "false" | "off" | "0") {
                                i += 1;
                                continue;
                            }
                            return Err(Failure::Usage(format!("--{name} takes yes or no, got \"{v}\"")));
                        }
                    }
                    out.options.push((name, None));
                } else if valued.contains(&name.as_str()) {
                    let v = match inline {
                        Some(v) => v,
                        None => {
                            i += 1;
                            args.get(i).cloned().ok_or_else(|| Failure::Usage(format!("--{name} needs a value")))?
                        }
                    };
                    out.options.push((name, Some(v)));
                } else {
                    return Err(Failure::Usage(format!("unknown option --{name}")));
                }
            } else {
                out.positional.push(a.clone());
            }
            i += 1;
        }
        Ok(out)
    }

    pub(super) fn value(&self, name: &str) -> Option<&str> {
        self.options.iter().rev().find(|(n, _)| n == name).and_then(|(_, v)| v.as_deref())
    }

    pub(super) fn flag(&self, name: &str) -> bool {
        self.options.iter().any(|(n, v)| n == name && v.is_none())
    }

    pub(super) fn number<T: std::str::FromStr>(&self, name: &str) -> Result<Option<T>, Failure> {
        match self.value(name) {
            None => Ok(None),
            Some(v) => v.parse::<T>().map(Some).map_err(|_| Failure::Usage(format!("--{name} needs a number, got \"{v}\""))),
        }
    }
}

pub(super) fn failed(e: FarmError) -> Failure {
    match e {
        FarmError::Invalid(m) => Failure::Usage(m),
        e => Failure::Run(e.to_string()),
    }
}

/// `formshot-engine farm token|workers|submit ...`.
pub(crate) fn run(args: &[String]) -> Outcome {
    match args.first().map(String::as_str) {
        None | Some("help" | "--help" | "-h") => {
            print!("{USAGE}");
            Ok(())
        }
        Some("token") => token_cmd(&args[1..]),
        Some("workers") => workers(&args[1..]),
        Some("submit") => submit::run(&args[1..]),
        Some(other) => Err(Failure::Usage(format!("farm has no command \"{other}\" (token, workers or submit)\n\n{USAGE}"))),
    }
}

fn token_cmd(args: &[String]) -> Outcome {
    let p = Args::parse(args, &[], &["replace", "json"])?;
    let home = token::home();
    let action = p.positional.first().map(String::as_str).unwrap_or("status");
    let file = p.positional.get(1);
    let extra = |n: usize| -> Outcome {
        if p.positional.len() > n {
            return Err(Failure::Usage(format!("farm token {action} takes {} argument{}", n - 1, if n == 2 { "" } else { "s" })));
        }
        Ok(())
    };
    if p.flag("replace") && action != "create" {
        return Err(Failure::Usage("--replace goes with farm token create".into()));
    }
    match action {
        "status" => extra(1)?,
        "create" => {
            extra(1)?;
            Token::create(&home, p.flag("replace")).map_err(failed)?;
            println!("made a new farm token; export it (farm token export FILE) and import it on every machine of the farm");
        }
        "import" | "export" => {
            extra(2)?;
            let file = std::path::absolute(file.ok_or_else(|| Failure::Usage(format!("farm token {action} needs FILE")))?)
                .map_err(|e| Failure::Run(e.to_string()))?;
            if action == "import" {
                Token::import(&home, &file).map_err(failed)?;
                println!("imported the farm token from {}", file.display());
            } else {
                Token::export(&home, &file).map_err(failed)?;
                println!("wrote the farm token to {} (readable by you only); move it to the other machine and delete it there after importing", file.display());
            }
        }
        other => return Err(Failure::Usage(format!("farm token takes status, create, import or export, not \"{other}\""))),
    }
    let s = token::status(&home);
    if p.flag("json") {
        println!("{}", json!({"exists": s.exists, "path": s.path.to_string_lossy(), "fingerprint": s.fingerprint, "problem": s.problem}));
    } else {
        println!("token: {}", if s.exists { "present" } else { "none" });
        println!("path: {}", s.path.display());
        if let Some(f) = &s.fingerprint {
            println!("fingerprint: {f}");
        }
        if let Some(pr) = &s.problem {
            println!("problem: {pr}");
        }
    }
    Ok(())
}

pub(super) fn addresses(list: &str) -> Result<Vec<String>, Failure> {
    let mut out: Vec<String> = Vec::new();
    for a in list.split(',').map(str::trim).filter(|a| !a.is_empty()) {
        let a = dispatch::parse_address(a).map_err(failed)?;
        if !out.contains(&a) {
            out.push(a);
        }
    }
    if out.is_empty() {
        return Err(Failure::Usage("give at least one worker as HOST[:PORT]".into()));
    }
    Ok(out)
}

pub(super) fn load_token() -> Result<Token, Failure> {
    Token::load(&token::home())
        .map_err(|e| Failure::Run(e.to_string()))?
        .ok_or_else(|| Failure::Run("there is no farm token on this machine: run formshot-engine farm token create, or import the farm's token with farm token import FILE".into()))
}

pub(super) fn describe(w: &WorkerInfo) -> String {
    let mut s = format!("{}  {}", w.address, w.state.as_str());
    if !w.name.is_empty() {
        s += &format!("  {} {}  cores {}  slots {}", w.name, w.version, w.cores, w.slots);
        if !w.devices.is_empty() {
            s += &format!("  devices {}", w.devices.join(", "));
        }
    }
    if let Some(e) = &w.error {
        s += &format!("  ({e})");
    }
    s
}

fn workers(args: &[String]) -> Outcome {
    let p = Args::parse(args, &["timeout"], &["json"])?;
    let [list] = p.positional.as_slice() else {
        return Err(Failure::Usage("farm workers needs HOST[:PORT],...".into()));
    };
    let list = addresses(list)?;
    let timeout = Duration::from_secs_f64(p.number::<f64>("timeout")?.unwrap_or(5.0).clamp(0.5, 120.0));
    let token = load_token()?;
    let mut all = Vec::new();
    for a in &list {
        let info = dispatch::probe(a, &token, timeout).unwrap_or_else(|e| WorkerInfo {
            address: a.clone(),
            name: String::new(),
            version: String::new(),
            state: if matches!(e, FarmError::Io(_)) { WorkerState::Unreachable } else { WorkerState::Refused },
            cores: 0,
            slots: 0,
            devices: Vec::new(),
            jobs: Vec::new(),
            error: Some(e.to_string()),
        });
        if !p.flag("json") {
            println!("{}", describe(&info));
        }
        all.push(info);
    }
    if p.flag("json") {
        println!("{}", json!({"workers": all.iter().map(WorkerInfo::to_json).collect::<Vec<_>>()}));
    }
    let bad = all.iter().filter(|w| matches!(w.state, WorkerState::Unreachable | WorkerState::Refused)).count();
    if bad > 0 {
        return Err(Failure::Run(format!("{bad} of {} workers did not answer the handshake", all.len())));
    }
    Ok(())
}
