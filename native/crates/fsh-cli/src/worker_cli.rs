use crate::{load, parse, select_device, setups, yes_no, Failure, Outcome, Parsed};
use fsh_commands::{Engine, EngineOptions};
use fsh_farm::bundle::Cache;
use fsh_farm::token::{self, Token};
use fsh_farm::worker::{serve, Job, JobRunner, Rendered, WorkerOptions};
use fsh_farm::{FarmError, DEFAULT_PORT};
use serde_json::{json, Value};
use std::cell::RefCell;
use std::net::IpAddr;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::{Arc, OnceLock};
use std::time::{Duration, Instant};

const USAGE: &str = "formshot-engine worker, renders jobs for dispatchers on other machines (the render farm)

Usage:
  formshot-engine worker [options]
      --bind ADDR      address to listen on (default 127.0.0.1, this machine only); give the machine's network
                       address, or 0.0.0.0, to take jobs from other machines
      --port N         port (default 7740)
      --name NAME      name shown to dispatchers (default: the host name)
      --slots N        jobs rendered at once, each in its own engine session (default 1)
      --threads N      CPU threads per job, 0 for every core (default 0)
      --device D       cpu (default), gpu or auto; a job that names its device uses that one
      --cache DIR      bundle cache (default: the system cache folder); FORMSHOT_FARM_CACHE_MB limits its size
      --once           exit after the first dispatcher leaves
  The worker needs the farm token of its farm: formshot-engine farm token create on one machine, export it there
  and formshot-engine farm token import FILE on the others.
";

const NO_TOKEN: &str = "this machine has no farm token: run `formshot-engine farm token create` to start a farm, or \
`formshot-engine farm token import FILE` with the token exported on a machine of the farm, then start the worker again";

/// `formshot-engine worker [--bind ADDR] [--port N] [--name NAME] [--slots N] [--threads N] [--device cpu|gpu|auto] [--cache DIR] [--once]`.
pub(crate) fn run(args: &[String]) -> Outcome {
    if args.iter().any(|a| matches!(a.as_str(), "--help" | "-h" | "help")) {
        print!("{USAGE}");
        return Ok(());
    }
    let mut once = false;
    let mut rest = Vec::new();
    for a in args {
        match a.strip_prefix("--once") {
            Some("") => once = true,
            Some(v) if v.starts_with('=') => once = yes_no("once", &v[1..])?,
            _ => rest.push(a.clone()),
        }
    }
    let p = parse(&rest, &["bind", "port", "name", "slots", "threads", "device", "cache"])?;
    if let Some(extra) = p.positional.first() {
        return Err(Failure::Usage(format!("worker takes no argument \"{extra}\"")));
    }
    let bind = p.value("bind").unwrap_or("127.0.0.1").trim().to_string();
    let ip: IpAddr = bind
        .parse()
        .map_err(|_| Failure::Usage(format!("--bind takes an IP address of this machine, such as 127.0.0.1 or 192.168.1.20, got \"{bind}\"")))?;
    let port: u16 = p.number("port")?.unwrap_or(DEFAULT_PORT);
    if port == 0 {
        return Err(Failure::Usage("--port takes 1 to 65535".into()));
    }
    let slots: u32 = p.number("slots")?.unwrap_or(1);
    if !(1..=64).contains(&slots) {
        return Err(Failure::Usage(format!("--slots takes 1 to 64, got {slots}")));
    }
    let threads: u32 = p.number("threads")?.unwrap_or(0);
    let device = p.value("device").unwrap_or("cpu").to_string();
    if !matches!(device.as_str(), "cpu" | "gpu" | "auto") {
        return Err(Failure::Usage(format!("--device takes cpu, gpu or auto, got \"{device}\"")));
    }
    let name = p.value("name").unwrap_or("").to_string();
    let token = match Token::load(&token::home()) {
        Ok(Some(t)) => t,
        Ok(None) => return Err(Failure::Run(NO_TOKEN.into())),
        Err(e) => return Err(Failure::Run(format!("the farm token cannot be used: {e}"))),
    };
    if !ip.is_loopback() {
        eprintln!(
            "formshot-engine: note: the worker listens on {bind}, a network address: any machine that reaches it and holds the farm token can send it jobs"
        );
    }
    let cache = Cache::new(p.value("cache").map(PathBuf::from));
    let spool = std::env::temp_dir().join(format!("formshot-farm-worker-{}-{port}", bind.replace(['.', ':'], "_")));
    if std::net::TcpListener::bind((ip, port)).is_ok() {
        let _ = std::fs::remove_dir_all(&spool);
    }
    let options = WorkerOptions { bind, port, name, slots, threads, device, cache, spool: spool.clone(), once };
    let runner = Arc::new(EngineRunner { described: OnceLock::new() });
    let result = serve(&options, &token, runner, &AtomicBool::new(false));
    let _ = std::fs::remove_dir_all(&spool);
    result.map_err(|e| Failure::Run(e.to_string()))
}

/// Renders a job in its own engine session through `setups::render`, the code of `formshot-engine render`.
struct EngineRunner {
    described: OnceLock<(u32, Vec<String>)>,
}

impl JobRunner for EngineRunner {
    fn describe(&self) -> (u32, Vec<String>) {
        self.described
            .get_or_init(|| {
                let cores = std::thread::available_parallelism().map(|n| n.get() as u32).unwrap_or(1);
                let engine = Engine::with_options(EngineOptions { threaded: false, threads: 0 });
                let listed = engine.dispatch_value("render.devices", json!({})).unwrap_or(Value::Null);
                let mut devices: Vec<String> = listed["devices"]
                    .as_array()
                    .into_iter()
                    .flatten()
                    .filter(|d| d["available"] == true)
                    .filter_map(|d| d["id"].as_str().map(str::to_string))
                    .collect();
                if devices.is_empty() {
                    devices.push("cpu".into());
                }
                (cores, devices)
            })
            .clone()
    }

    fn run(&self, job: &Job<'_>, progress: &mut dyn FnMut(f32), cancel: &AtomicBool) -> fsh_farm::Result<Rendered> {
        let hook = Arc::new(Hook { cancel: AtomicBool::new(false), progress: AtomicU32::new(0) });
        std::thread::scope(|s| {
            let inner = Arc::clone(&hook);
            let worker = s.spawn(move || {
                HOOK.with(|h| *h.borrow_mut() = Some(Arc::clone(&inner)));
                let r = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| render_job(job)));
                HOOK.with(|h| h.borrow_mut().take());
                r
            });
            while !worker.is_finished() {
                if cancel.load(Ordering::SeqCst) {
                    hook.cancel.store(true, Ordering::SeqCst);
                }
                progress(hook.fraction());
                std::thread::sleep(Duration::from_millis(50));
            }
            let cancelled = hook.cancel.load(Ordering::SeqCst) || cancel.load(Ordering::SeqCst);
            match worker.join() {
                Ok(Ok(Ok(done))) => {
                    progress(1.0);
                    Ok(done)
                }
                Ok(Ok(Err(_))) | Ok(Err(_)) | Err(_) if cancelled => Err(FarmError::Cancelled),
                Ok(Ok(Err(e))) => Err(e),
                Ok(Err(_)) | Err(_) => Err(FarmError::Render { code: "worker_panic".into(), message: "the render stopped unexpectedly on this worker".into() }),
            }
        })
    }
}

fn render_job(job: &Job<'_>) -> fsh_farm::Result<Rendered> {
    let start = Instant::now();
    let spec = job.spec;
    let failed = |f: Failure| match f {
        Failure::Usage(m) => FarmError::Render { code: "invalid_arguments".into(), message: m },
        Failure::Run(m) => FarmError::Render { code: "render_failed".into(), message: m },
    };
    let folder = job.out.parent().ok_or_else(|| FarmError::Invalid("the picture has no folder".into()))?;
    let stage = folder.join(".render");
    let _ = std::fs::remove_dir_all(&stage);
    std::fs::create_dir_all(&stage)?;
    let output = stage.join(format!("picture.{}", spec.format.extension()));
    let mut options: Vec<(String, Option<String>)> = Vec::new();
    let mut put = |k: &str, v: Option<String>| {
        if let Some(v) = v {
            options.push((k.to_string(), Some(v)));
        }
    };
    put("threads", Some(job.threads.to_string()));
    put("samples", spec.samples.map(|v| v.to_string()));
    put("width", spec.width.map(|v| v.to_string()));
    put("height", spec.height.map(|v| v.to_string()));
    put("seed", spec.seed.map(|v| v.to_string()));
    put("studio", spec.studio.clone());
    put("shot", spec.shot.clone());
    put("config", spec.config.clone());
    put("camera", spec.camera.clone());
    put("frames", spec.frame.map(|f| format!("{f}-{f}")));
    if spec.transparent == Some(true) {
        options.push(("transparent".into(), None));
    }
    let p = Parsed { positional: Vec::new(), options };
    let engine = Engine::with_options(EngineOptions { threaded: false, threads: job.threads as usize });
    load(&engine, &job.project.to_string_lossy(), &json!({})).map_err(failed)?;
    let device = if job.device == "auto" { "gpu" } else { job.device };
    let selected = select_device(&engine, device).map_err(failed)?;
    setups::render(&engine, &p, &output.to_string_lossy(), selected).map_err(failed)?;
    drop(engine);
    let written = only_file(&stage)?;
    std::fs::rename(&written, job.out)?;
    let _ = std::fs::remove_dir_all(&stage);
    let bytes = std::fs::read(job.out)?;
    let name = job.out.file_name().and_then(|n| n.to_str()).unwrap_or("picture");
    let (width, height) = fsh_io::decode_image(name, &bytes).map(|d| (d.width, d.height)).unwrap_or((spec.width.unwrap_or(0), spec.height.unwrap_or(0)));
    Ok(Rendered { width, height, seconds: start.elapsed().as_secs_f64() })
}

/// The picture a render wrote into its own folder: the still, or the one frame of a sequence.
fn only_file(folder: &Path) -> fsh_farm::Result<PathBuf> {
    let mut files: Vec<PathBuf> = std::fs::read_dir(folder)?.filter_map(|e| e.ok()).map(|e| e.path()).filter(|p| p.is_file()).collect();
    files.sort();
    match files.len() {
        1 => Ok(files.remove(0)),
        0 => Err(FarmError::Render { code: "no_output".into(), message: "the render wrote no picture".into() }),
        n => Err(FarmError::Render { code: "no_output".into(), message: format!("the render wrote {n} files where one picture was expected") }),
    }
}

struct Hook {
    cancel: AtomicBool,
    progress: AtomicU32,
}

impl Hook {
    fn set(&self, f: f32) {
        self.progress.store(f.clamp(0.0, 1.0).to_bits(), Ordering::SeqCst);
    }

    fn fraction(&self) -> f32 {
        f32::from_bits(self.progress.load(Ordering::SeqCst))
    }
}

struct Cancelled;

thread_local! {
    static HOOK: RefCell<Option<Arc<Hook>>> = const { RefCell::new(None) };
}

/// Called before every engine command of `render`: on a worker's render thread whose job was cancelled, stops it.
pub(crate) fn checkpoint() -> Outcome {
    HOOK.with(|h| match h.borrow().as_ref() {
        Some(k) if k.cancel.load(Ordering::SeqCst) => Err(Failure::Run("cancelled".into())),
        _ => Ok(()),
    })
}

/// Called after every engine command of `render`: the render queue's samples become the job's progress.
pub(crate) fn observe(name: &str, reply: &Value) {
    if name != "render.queue_list" {
        return;
    }
    HOOK.with(|h| {
        if let Some(k) = h.borrow().as_ref() {
            let jobs = reply["jobs"].as_array().into_iter().flatten();
            let (done, all) = jobs.fold((0.0f64, 0.0f64), |(d, a), j| (d + j["samples_done"].as_f64().unwrap_or(0.0), a + j["samples"].as_f64().unwrap_or(0.0)));
            if all > 0.0 {
                k.set((done / all) as f32);
            }
        }
    });
}

/// Called after every pass of a still render: progress, and on a cancelled job an unwind out of the render that
/// the runner catches (the job's engine session is dropped with it).
pub(crate) fn still_pass(done: u32, target: u32) {
    let cancelled = HOOK.with(|h| {
        h.borrow().as_ref().is_some_and(|k| {
            k.set(done as f32 / target.max(1) as f32);
            k.cancel.load(Ordering::SeqCst)
        })
    });
    if cancelled {
        std::panic::resume_unwind(Box::new(Cancelled));
    }
}
