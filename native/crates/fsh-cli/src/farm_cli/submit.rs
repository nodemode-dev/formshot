use super::{addresses, describe, failed, load_token, Args};
use crate::{Failure, Outcome};
use fsh_commands::{Engine, EngineOptions};
use fsh_farm::dispatch::{self, BatchState, Farm, JobState, Jobs, Plan, Submit};
use fsh_farm::msg::{Format, JobSpec};
use fsh_farm::{bundle, token};
use serde_json::json;
use std::collections::HashMap;
use std::path::Path;
use std::time::{Duration, Instant};

fn ask(engine: &Engine, name: &str, args: serde_json::Value) -> Result<serde_json::Value, Failure> {
    engine.dispatch_value(name, args).map_err(|e| Failure::Run(format!("{name}: {e}")))
}

/// `farm submit PROJECT --workers ... --out DIR (--all-shots | --all-configs | --frames A-B | --current)`: plans the jobs
/// as `render` names its setups, packs the project, sends the batch and prints each job's progress until it ends.
pub(super) fn run(args: &[String]) -> Outcome {
    let p = Args::parse(
        args,
        &["workers", "out", "name", "frames", "step", "width", "height", "samples", "seed", "format", "device", "camera", "studio"],
        &["all-shots", "all-configs", "current", "transparent", "skip-existing", "json"],
    )?;
    let [project] = p.positional.as_slice() else {
        return Err(Failure::Usage("farm submit needs one PROJECT.fshot".into()));
    };
    let path = Path::new(project);
    if !path.extension().and_then(|e| e.to_str()).is_some_and(|e| e.eq_ignore_ascii_case("fshot")) {
        return Err(Failure::Usage(format!("farm submit renders a saved .fshot project, not {project}")));
    }
    if !path.is_file() {
        return Err(Failure::Run(format!("{project}: no such file")));
    }
    let workers = addresses(p.value("workers").ok_or_else(|| Failure::Usage("farm submit needs --workers HOST[:PORT],...".into()))?)?;
    let out = std::path::absolute(p.value("out").ok_or_else(|| Failure::Usage("farm submit needs --out DIR".into()))?).map_err(|e| Failure::Run(e.to_string()))?;
    let picked: Vec<&str> = ["all-shots", "all-configs", "current"].into_iter().filter(|f| p.flag(f)).chain(p.value("frames").map(|_| "frames")).collect();
    if picked.len() != 1 {
        return Err(Failure::Usage("farm submit needs exactly one of --all-shots, --all-configs, --frames A-B and --current".into()));
    }
    if p.value("step").is_some() && p.value("frames").is_none() {
        return Err(Failure::Usage("--step goes with --frames".into()));
    }
    let format = match p.value("format") {
        None => Format::Png,
        Some(f) => Format::parse(f).ok_or_else(|| Failure::Usage(format!("--format is png, jpeg or exr, not \"{f}\"")))?,
    };
    let mut base = JobSpec::new("job", format);
    base.width = p.number("width")?;
    base.height = p.number("height")?;
    base.samples = p.number("samples")?;
    base.seed = p.number("seed")?;
    base.camera = p.value("camera").map(str::to_string);
    base.studio = p.value("studio").map(str::to_string);
    base.transparent = p.flag("transparent").then_some(true);
    base.device = match p.value("device") {
        None => None,
        Some(d @ ("cpu" | "gpu" | "auto")) => Some(d.to_string()),
        Some(d) => return Err(Failure::Usage(format!("--device is cpu, gpu or auto, not \"{d}\""))),
    };
    load_token()?;

    let engine = Engine::with_options(EngineOptions { threaded: false, threads: 0 });
    ask(&engine, "file.open", json!({"path": project}))?;
    let anim = ask(&engine, "anim.status", json!({}))?;
    let frame_count = anim["frames"].as_u64().unwrap_or(1).max(1) as u32;
    let jobs = match picked[0] {
        "all-shots" => Jobs::Shots,
        "all-configs" => Jobs::Configs,
        "current" => Jobs::Current,
        _ => {
            let (first, last) = dispatch::parse_frames(p.value("frames").unwrap_or("1")).map_err(failed)?;
            if last > frame_count {
                return Err(Failure::Usage(format!("--frames {first}-{last}: the animation has {frame_count} frames")));
            }
            let step = p.number::<u32>("step")?.unwrap_or(1);
            if step == 0 {
                return Err(Failure::Usage("--step is 1 or more".into()));
            }
            Jobs::Frames { first, last, step }
        }
    };
    let shots = if jobs == Jobs::Shots { dispatch::shot_choices(&ask(&engine, "shot.list", json!({}))?) } else { Vec::new() };
    let configs = if jobs == Jobs::Configs { dispatch::config_choices(&ask(&engine, "config.list", json!({"limit": 10000}))?) } else { Vec::new() };
    let title = path.file_stem().and_then(|s| s.to_str()).unwrap_or("project").to_string();
    let current_frame = anim["frame"].as_u64().unwrap_or(1) as u32;
    let specs = dispatch::plan(&Plan { jobs, template: p.value("name"), title: &title, shots: &shots, configs: &configs, current_frame, base: &base }).map_err(failed)?;
    drop(engine);

    let scratch = std::env::temp_dir().join(format!("formshot-farm-cli-{}", std::process::id()));
    std::fs::create_dir_all(&scratch).map_err(|e| Failure::Run(format!("{}: {e}", scratch.display())))?;
    let result = send(&p, &workers, &title, path, &scratch, specs, &out);
    let _ = std::fs::remove_dir_all(&scratch);
    result
}

fn send(p: &Args, workers: &[String], title: &str, project: &Path, scratch: &Path, specs: Vec<JobSpec>, out: &Path) -> Outcome {
    let started = Instant::now();
    let bundle = bundle::pack(project, scratch).map_err(|e| Failure::Run(format!("packing {}: {e}", project.display())))?;
    for m in &bundle.missing {
        eprintln!("formshot-engine: warning: {m} is referenced but missing; the workers render without it");
    }
    if !p.flag("json") {
        println!("bundle {} ({} bytes), {} jobs, {} workers", &bundle.hash[..12], bundle.size, specs.len(), workers.len());
    }
    let farm = Farm::new(token::home(), false);
    for w in workers {
        farm.add_worker(w).map_err(failed)?;
    }
    let planned = specs.len();
    let id = farm.submit(Submit { label: title.to_string(), bundle, jobs: specs, folder: out.to_path_buf(), skip_existing: p.flag("skip-existing") });
    let id = match id {
        Ok(id) => id,
        Err(e) => {
            farm.shutdown();
            return Err(failed(e));
        }
    };
    let mut shown_jobs: HashMap<u64, (JobState, Option<String>, u32)> = HashMap::new();
    let mut shown_workers: HashMap<String, String> = HashMap::new();
    let status = loop {
        let Some(b) = farm.batch(id) else {
            farm.shutdown();
            return Err(Failure::Run("the batch is gone".into()));
        };
        if !p.flag("json") {
            if shown_jobs.is_empty() && b.jobs.len() < planned {
                println!("skipped {} jobs (the pictures exist)", planned - b.jobs.len());
            }
            for w in farm.workers() {
                let line = describe(&w);
                let key = format!("{} {}", w.state.as_str(), w.error.as_deref().unwrap_or("").split("; trying again").next().unwrap_or(""));
                if shown_workers.get(&w.address) != Some(&key) {
                    println!("worker {line}");
                    shown_workers.insert(w.address.clone(), key);
                }
            }
            for j in &b.jobs {
                let now = (j.state, j.worker.clone(), j.attempts);
                if shown_jobs.get(&j.id) != Some(&now) {
                    let at = j.worker.as_deref().map(|w| format!(" on {w}")).unwrap_or_default();
                    let tries = if j.attempts > 1 { format!(", try {}", j.attempts) } else { String::new() };
                    let extra = match (j.state, &j.file, &j.error) {
                        (JobState::Done, Some(f), _) => format!(": {} in {:.2} s", f.display(), j.seconds.unwrap_or(0.0)),
                        (_, _, Some(e)) => format!(": {e}"),
                        _ => String::new(),
                    };
                    println!("{} {}{at}{tries}{extra}", j.name, j.state.as_str());
                    shown_jobs.insert(j.id, now);
                }
            }
        }
        if b.state != BatchState::Running {
            break b;
        }
        std::thread::sleep(Duration::from_millis(200));
    };
    farm.shutdown();
    let done = status.jobs.iter().filter(|j| j.state == JobState::Done).count();
    let bad = status.jobs.iter().filter(|j| j.state == JobState::Failed).count();
    if p.flag("json") {
        println!("{}", status.to_json());
    } else {
        println!("{} jobs: {done} done, {bad} failed, in {:.1} s", status.jobs.len(), started.elapsed().as_secs_f64());
    }
    if bad > 0 {
        return Err(Failure::Run(format!("{bad} of {} jobs failed", status.jobs.len())));
    }
    Ok(())
}
