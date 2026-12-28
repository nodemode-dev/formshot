use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::ext::matimport::check_keys;
use crate::util::{get_bool, get_str, get_u32};
use fsh_farm::dispatch::{self, BatchState, Farm, Jobs, Plan, Submit};
use fsh_farm::msg::{Format, JobSpec};
use fsh_farm::{bundle, token, FarmError};
use serde_json::{json, Value};
use std::path::PathBuf;
use std::sync::{Mutex, OnceLock};

static FARM: OnceLock<Farm> = OnceLock::new();
/// Temporary folders of packed bundles, by batch, removed once their batch stops running.
static PACKED: Mutex<Vec<(u64, PathBuf)>> = Mutex::new(Vec::new());

fn farm() -> &'static Farm {
    FARM.get_or_init(|| Farm::new(token::home(), true))
}

fn engine_error(e: FarmError) -> EngineError {
    let message = e.to_string();
    match e {
        FarmError::Invalid(m) => EngineError::InvalidArguments(m),
        FarmError::Io(_) => EngineError::File(message),
        FarmError::Token(_) => EngineError::Render { code: "farm_token", message },
        FarmError::Bundle(_) => EngineError::Render { code: "farm_bundle", message },
        FarmError::Handshake(_) => EngineError::Render { code: "farm_handshake", message },
        FarmError::Protocol(_) => EngineError::Render { code: "farm_protocol", message },
        FarmError::Render { .. } => EngineError::Render { code: "farm_render", message },
        FarmError::Cancelled => EngineError::Render { code: "cancelled", message },
        FarmError::Unsupported(_) => EngineError::Render { code: "unsupported", message },
    }
}

fn keys(args: &Value, name: &str, allowed: &[&str]) -> Result<()> {
    check_keys(args, allowed).map_err(|e| EngineError::args(format!("{name}: {e}")))
}

fn workers_json() -> Value {
    json!(farm().workers().iter().map(|w| w.to_json()).collect::<Vec<_>>())
}

pub(super) fn workers(args: &Value) -> Result<Value> {
    keys(args, "farm.workers", &[])?;
    Ok(json!({"ok": true, "name": "farm.workers", "change": "none", "workers": workers_json()}))
}

fn address_of<'a>(args: &'a Value, name: &str) -> Result<&'a str> {
    keys(args, name, &["address"])?;
    get_str(args, "address").filter(|a| !a.trim().is_empty()).ok_or_else(|| EngineError::args(format!("{name} needs address (host or host:port)")))
}

pub(super) fn add_worker(args: &Value) -> Result<Value> {
    let address = address_of(args, "farm.add_worker")?;
    let worker = farm().add_worker(address).map_err(engine_error)?;
    Ok(json!({"ok": true, "name": "farm.add_worker", "change": "none", "worker": worker.to_json(), "workers": workers_json()}))
}

pub(super) fn remove_worker(args: &Value) -> Result<Value> {
    let address = address_of(args, "farm.remove_worker")?;
    let removed = farm().remove_worker(address).map_err(engine_error)?;
    Ok(json!({"ok": true, "name": "farm.remove_worker", "change": "none", "removed": removed, "workers": workers_json()}))
}

fn absolute(args: &Value, key: &str, name: &str) -> Result<PathBuf> {
    let p = get_str(args, key).filter(|p| !p.trim().is_empty()).ok_or_else(|| EngineError::args(format!("{name} needs {key} (an absolute path)")))?;
    let p = PathBuf::from(p);
    if !p.is_absolute() {
        return Err(EngineError::args(format!("{name}: {key} must be an absolute path")));
    }
    Ok(p)
}

pub(super) fn token(args: &Value) -> Result<Value> {
    keys(args, "farm.token", &["action", "path", "replace"])?;
    let home = token::home();
    let action = get_str(args, "action").ok_or_else(|| EngineError::args("farm.token needs action (status, create, import or export)"))?;
    if action != "create" && args.get("replace").is_some_and(|v| !v.is_null()) {
        return Err(EngineError::args("farm.token: replace goes with create only"));
    }
    if matches!(action, "status" | "create") && args.get("path").is_some_and(|v| !v.is_null()) {
        return Err(EngineError::args(format!("farm.token: {action} takes no path")));
    }
    let mut exported = None;
    match action {
        "status" => {}
        "create" => {
            token::Token::create(&home, get_bool(args, "replace").unwrap_or(false)).map_err(engine_error)?;
        }
        "import" => {
            token::Token::import(&home, &absolute(args, "path", "farm.token import")?).map_err(engine_error)?;
        }
        "export" => {
            let to = absolute(args, "path", "farm.token export")?;
            token::Token::export(&home, &to).map_err(engine_error)?;
            exported = Some(to.to_string_lossy().into_owned());
        }
        other => return Err(EngineError::args(format!("farm.token: action is status, create, import or export, not \"{other}\""))),
    }
    let s = token::status(&home);
    Ok(json!({
        "ok": true, "name": "farm.token", "change": "none", "action": action,
        "exists": s.exists, "path": s.path.to_string_lossy(), "fingerprint": s.fingerprint, "problem": s.problem, "exported": exported,
    }))
}

fn sub(engine: &Engine, st: &mut State, name: &str, args: Value) -> Result<Value> {
    crate::ext::dispatch(engine, st, name, &args).unwrap_or_else(|| Err(EngineError::state(format!("{name} is not registered"))))
}

fn in_range(args: &Value, k: &str, max: u32) -> Result<Option<u32>> {
    match get_u32(args, k)? {
        Some(v) if v == 0 || v > max => Err(EngineError::args(format!("farm.submit: {k} must be from 1 to {max}, got {v}"))),
        v => Ok(v),
    }
}

fn tidy() {
    let mut packed = PACKED.lock().unwrap_or_else(|e| e.into_inner());
    packed.retain(|(id, dir)| {
        let running = farm().batch(*id).is_some_and(|b| b.state == BatchState::Running);
        if !running {
            let _ = std::fs::remove_dir_all(dir);
        }
        running
    });
}

fn scratch_dir() -> Result<PathBuf> {
    static N: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
    let n = N.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    let dir = std::env::temp_dir().join(format!("formshot-farm-pack-{}-{n}", std::process::id()));
    std::fs::create_dir_all(&dir).map_err(|e| EngineError::File(format!("{}: {e}", dir.display())))?;
    Ok(dir)
}

/// farm.submit: the jobs are planned and checked before anything is saved or packed.
pub(super) fn submit(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    keys(
        args,
        "farm.submit",
        &["jobs", "frames", "step", "folder", "name", "width", "height", "samples", "format", "device", "transparent", "seed", "skip_existing", "label"],
    )?;
    let kind = get_str(args, "jobs").ok_or_else(|| EngineError::args("farm.submit needs jobs (shots, configs, frames or current)"))?;
    if kind != "frames" && (args.get("frames").is_some_and(|v| !v.is_null()) || args.get("step").is_some_and(|v| !v.is_null())) {
        return Err(EngineError::args("farm.submit: frames and step go with jobs frames only"));
    }
    let folder = absolute(args, "folder", "farm.submit")?;
    let format = match get_str(args, "format") {
        None => Format::Png,
        Some(f) => Format::parse(f).ok_or_else(|| EngineError::args(format!("farm.submit: format is png, jpeg or exr, not \"{f}\"")))?,
    };
    let mut base = JobSpec::new("job", format);
    base.width = in_range(args, "width", 16384)?;
    base.height = in_range(args, "height", 16384)?;
    base.samples = in_range(args, "samples", 1 << 20)?;
    base.device = match get_str(args, "device") {
        None => None,
        Some(d @ ("cpu" | "gpu" | "auto")) => Some(d.to_string()),
        Some(d) => return Err(EngineError::args(format!("farm.submit: device is cpu, gpu or auto, not \"{d}\""))),
    };
    base.transparent = get_bool(args, "transparent");
    base.seed = match args.get("seed") {
        None | Some(Value::Null) => None,
        Some(v) => Some(v.as_u64().ok_or_else(|| EngineError::args("farm.submit: seed must be a whole number"))?),
    };
    let template = get_str(args, "name");
    let anim = sub(engine, st, "anim.status", json!({}))?;
    let frame_count = anim["frames"].as_u64().unwrap_or(1).max(1) as u32;
    let jobs = match kind {
        "shots" => Jobs::Shots,
        "configs" => Jobs::Configs,
        "current" => Jobs::Current,
        "frames" => {
            let (first, last) = match get_str(args, "frames") {
                Some(f) => dispatch::parse_frames(f).map_err(engine_error)?,
                None => (1, frame_count),
            };
            if last > frame_count {
                return Err(EngineError::args(format!("farm.submit: the animation has {frame_count} frames, so frames {first}-{last} do not fit")));
            }
            Jobs::Frames { first, last, step: get_u32(args, "step")?.unwrap_or(1) }
        }
        other => return Err(EngineError::args(format!("farm.submit: jobs is shots, configs, frames or current, not \"{other}\""))),
    };
    let shots = if jobs == Jobs::Shots { dispatch::shot_choices(&sub(engine, st, "shot.list", json!({}))?) } else { Vec::new() };
    let configs = if jobs == Jobs::Configs { dispatch::config_choices(&sub(engine, st, "config.list", json!({"limit": 10000}))?) } else { Vec::new() };
    let title = match st.editor.document().info().name.trim() {
        "" => st.path.as_deref().map(crate::engine::title_from).unwrap_or_else(|| "Untitled".into()),
        t => t.to_string(),
    };
    let current_frame = anim["frame"].as_u64().unwrap_or(1) as u32;
    if !matches!(jobs, Jobs::Frames { .. }) && anim["moves"] == true {
        base.frame = anim["frame"].as_i64().map(|f| (f.max(0) as u32 + 1).min(frame_count));
    }
    let specs = dispatch::plan(&Plan { jobs, template, title: &title, shots: &shots, configs: &configs, current_frame, base: &base }).map_err(engine_error)?;
    if farm().workers().is_empty() {
        return Err(EngineError::state("the farm has no workers: add one with farm.add_worker"));
    }
    tidy();
    let dir = scratch_dir()?;
    let packed = (|| -> Result<bundle::Bundle> {
        let project = fsh_format::Project {
            document: st.editor.document().clone(),
            textures: st.kept.textures.clone(),
            preview_png: None,
            preserved: st.kept.preserved.clone(),
        };
        let bytes = fsh_format::save_bytes(&project, &fsh_format::SaveOptions::default())?;
        let path = dir.join(format!("{}.fshot", dispatch::safe_name(&title)));
        std::fs::write(&path, &bytes).map_err(|e| EngineError::File(format!("{}: {e}", path.display())))?;
        let base = st.path.as_deref().and_then(|p| p.parent()).filter(|p| p.is_dir()).map(PathBuf::from).unwrap_or_else(|| dir.clone());
        let b = bundle::pack_from(&path, &base, &dir).map_err(engine_error);
        let _ = std::fs::remove_file(&path);
        b
    })();
    let bundle = match packed {
        Ok(b) => b,
        Err(e) => {
            let _ = std::fs::remove_dir_all(&dir);
            return Err(e);
        }
    };
    let what = match jobs {
        Jobs::Shots => format!("{} shots", specs.len()),
        Jobs::Configs => format!("{} configurations", specs.len()),
        Jobs::Frames { first, last, .. } => format!("frames {first}-{last}"),
        Jobs::Current => "the current view".into(),
    };
    let label = get_str(args, "label").filter(|l| !l.trim().is_empty()).map(str::to_string).unwrap_or_else(|| format!("{title}: {what}"));
    let planned = specs.len();
    let missing = bundle.missing.clone();
    let summary = json!({"hash": bundle.hash, "size": bundle.size, "missing": missing});
    let submitted = farm().submit(Submit { label, bundle, jobs: specs, folder, skip_existing: get_bool(args, "skip_existing").unwrap_or(false) });
    let id = match submitted {
        Ok(id) => id,
        Err(e) => {
            let _ = std::fs::remove_dir_all(&dir);
            return Err(engine_error(e));
        }
    };
    PACKED.lock().unwrap_or_else(|e| e.into_inner()).push((id, dir));
    let status = farm().batch(id).map(|b| b.to_json()).unwrap_or(Value::Null);
    let queued = status["total"].as_u64().unwrap_or(0) as usize;
    let warnings: Vec<String> = missing.iter().map(|m| format!("{m} is referenced but missing; the workers render without it")).collect();
    Ok(json!({
        "ok": true, "name": "farm.submit", "change": "none", "batch": id, "jobs": queued, "skipped": planned - queued,
        "bundle": summary, "status": status, "warnings": warnings,
    }))
}

fn batch_of(args: &Value, name: &str, required: bool) -> Result<Option<u64>> {
    match args.get("batch") {
        None | Some(Value::Null) if !required => Ok(None),
        Some(v) => v.as_u64().filter(|b| *b >= 1).map(Some).ok_or_else(|| EngineError::args(format!("{name}: batch must be a batch id from farm.submit"))),
        None => Err(EngineError::args(format!("{name} needs batch (a batch id from farm.submit)"))),
    }
}

pub(super) fn status(args: &Value) -> Result<Value> {
    keys(args, "farm.status", &["batch"])?;
    tidy();
    match batch_of(args, "farm.status", false)? {
        Some(id) => {
            let b = farm().batch(id).ok_or_else(|| EngineError::args(format!("farm.status: there is no batch {id}")))?;
            Ok(json!({"ok": true, "name": "farm.status", "change": "none", "batch": b.to_json()}))
        }
        None => {
            let all: Vec<Value> = farm().batches().iter().map(|b| b.to_json()).collect();
            Ok(json!({"ok": true, "name": "farm.status", "change": "none", "batches": all}))
        }
    }
}

pub(super) fn cancel(args: &Value) -> Result<Value> {
    keys(args, "farm.cancel", &["batch"])?;
    let id = batch_of(args, "farm.cancel", true)?.unwrap_or(0);
    let was = farm().cancel(id).map_err(engine_error)?;
    tidy();
    let b = farm().batch(id).map(|b| b.to_json()).unwrap_or(Value::Null);
    Ok(json!({"ok": true, "name": "farm.cancel", "change": "none", "cancelled": was, "batch": b}))
}
