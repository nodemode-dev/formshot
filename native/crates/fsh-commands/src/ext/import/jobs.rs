use super::options::ImportArgs;
use super::run::{self, Prepared};
use crate::clock::Moment;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use fsh_io::{Stage, Watch};
use fsh_scene::Document;
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{mpsc, Arc, Mutex, MutexGuard};

const KEEP_FINISHED: usize = 64;

enum JobState {
    Running(mpsc::Receiver<Result<Prepared>>),
    Done(Value),
    Failed(EngineError),
    Cancelled,
}

struct Job {
    owner: usize,
    path: PathBuf,
    args: ImportArgs,
    watch: Arc<Watch>,
    state: JobState,
    started: Moment,
    seconds: Option<f64>,
}

static JOBS: Mutex<BTreeMap<u64, Job>> = Mutex::new(BTreeMap::new());
static NEXT: AtomicU64 = AtomicU64::new(1);

fn jobs() -> MutexGuard<'static, BTreeMap<u64, Job>> {
    JOBS.lock().unwrap_or_else(|p| p.into_inner())
}

fn owner(engine: &Engine) -> usize {
    engine as *const Engine as usize
}

fn weight(stage: Stage) -> (f32, f32) {
    match stage {
        Stage::Idle => (0.0, 0.0),
        Stage::Reading => (0.0, 0.40),
        Stage::Validating => (0.40, 0.45),
        Stage::Welding => (0.45, 0.60),
        Stage::Normals => (0.60, 0.70),
        Stage::Tangents => (0.70, 0.75),
        Stage::Instancing => (0.75, 0.80),
        Stage::Placing => (0.80, 0.82),
        Stage::Converting => (0.82, 0.97),
        Stage::Done => (0.97, 0.97),
    }
}

fn overall(watch: &Watch) -> f32 {
    let (a, b) = weight(watch.stage());
    a + (b - a) * watch.fraction()
}

/// Starts reading, cleaning and converting `path` on a worker thread (inline on wasm32) and returns the job id.
pub(crate) fn start(engine: &Engine, path: PathBuf, args: ImportArgs) -> Result<u64> {
    if !path.is_file() {
        return Err(EngineError::File(format!("{}: no such file", path.display())));
    }
    let id = NEXT.fetch_add(1, Ordering::Relaxed);
    let watch = Arc::new(Watch::new());
    let (tx, rx) = mpsc::channel();
    let work = {
        let (path, args, watch) = (path.clone(), args.clone(), Arc::clone(&watch));
        move || {
            let r = run::prepare(&path, &args, &Document::default(), &watch);
            if r.is_ok() {
                watch.set(Stage::Done, 1.0);
            }
            let _ = tx.send(r);
        }
    };
    jobs().insert(id, Job { owner: owner(engine), path, args, watch, state: JobState::Running(rx), started: Moment::now(), seconds: None });
    if cfg!(target_arch = "wasm32") {
        work();
    } else {
        std::thread::Builder::new()
            .name(format!("formshot-import-{id}"))
            .spawn(work)
            .map_err(|e| EngineError::state(format!("the import thread could not start: {e}")))?;
    }
    Ok(id)
}

/// Applies every finished job of this engine, oldest first, each as one history step. Nothing is applied while a
/// history group is open, so an import never lands inside someone else's group.
pub(crate) fn pump(engine: &Engine, st: &mut State) {
    if st.editor.history().group_depth() > 0 {
        return;
    }
    let me = owner(engine);
    let ready: Vec<(u64, Result<Prepared>)> = {
        let mut all = jobs();
        let mut out = Vec::new();
        for (id, job) in all.iter_mut().filter(|(_, j)| j.owner == me) {
            let JobState::Running(rx) = &job.state else { continue };
            match rx.try_recv() {
                Ok(r) => out.push((*id, r)),
                Err(mpsc::TryRecvError::Empty) => {}
                Err(mpsc::TryRecvError::Disconnected) => {
                    out.push((*id, Err(EngineError::state("the import thread stopped without a result"))));
                }
            }
        }
        out
    };
    for (id, r) in ready {
        let args = match jobs().get(&id) {
            Some(j) => j.args.clone(),
            None => continue,
        };
        let state = match r.and_then(|p| run::apply(engine, st, p, &args)) {
            Ok(mut reply) => {
                reply["job"] = json!(id);
                JobState::Done(reply)
            }
            Err(e) if e.code() == "cancelled" => JobState::Cancelled,
            Err(e) => JobState::Failed(e),
        };
        if let Some(j) = jobs().get_mut(&id) {
            j.seconds = Some(j.started.elapsed().as_secs_f64());
            j.state = state;
        }
    }
    prune();
}

fn prune() {
    let mut all = jobs();
    let finished: Vec<u64> = all.iter().filter(|(_, j)| !matches!(j.state, JobState::Running(_))).map(|(id, _)| *id).collect();
    if finished.len() > KEEP_FINISHED {
        for id in &finished[..finished.len() - KEEP_FINISHED] {
            all.remove(id);
        }
    }
}

fn status_json(id: u64, j: &Job) -> Value {
    let (state, stage, fraction) = match &j.state {
        JobState::Running(_) if j.watch.stage() == Stage::Done => ("running", "waiting", overall(&j.watch)),
        JobState::Running(_) => ("running", j.watch.stage().as_str(), overall(&j.watch)),
        JobState::Done(_) => ("done", "done", 1.0),
        JobState::Failed(_) => ("failed", j.watch.stage().as_str(), overall(&j.watch)),
        JobState::Cancelled => ("cancelled", j.watch.stage().as_str(), overall(&j.watch)),
    };
    let mut v = json!({
        "job": id,
        "state": state,
        "stage": stage,
        "fraction": crate::util::num(fraction),
        "path": j.path.to_string_lossy(),
        "seconds": j.seconds.unwrap_or_else(|| j.started.elapsed().as_secs_f64()),
    });
    match &j.state {
        JobState::Done(r) => v["result"] = r.clone(),
        JobState::Failed(e) => v["error"] = json!({"message": e.to_string(), "code": e.code()}),
        _ => {}
    }
    v
}

fn unknown(id: u64) -> EngineError {
    EngineError::args(format!("no import job {id} in this session"))
}

/// One job's status, or every job of this engine when `id` is absent.
pub(crate) fn status(engine: &Engine, id: Option<u64>) -> Result<Value> {
    let me = owner(engine);
    let all = jobs();
    match id {
        Some(id) => all.get(&id).filter(|j| j.owner == me).map(|j| status_json(id, j)).ok_or_else(|| unknown(id)),
        None => Ok(json!({"jobs": all.iter().filter(|(_, j)| j.owner == me).map(|(id, j)| status_json(*id, j)).collect::<Vec<_>>()})),
    }
}

/// Stops a running job; its result, if it arrives, is dropped and the document stays as it was.
pub(crate) fn cancel(engine: &Engine, id: u64) -> Result<Value> {
    let me = owner(engine);
    let mut all = jobs();
    let j = all.get_mut(&id).filter(|j| j.owner == me).ok_or_else(|| unknown(id))?;
    let was_running = matches!(j.state, JobState::Running(_));
    if was_running {
        j.watch.cancel();
        j.state = JobState::Cancelled;
        j.seconds = Some(j.started.elapsed().as_secs_f64());
    }
    let mut v = status_json(id, j);
    v["ok"] = json!(true);
    v["change"] = json!("none");
    v["cancelled"] = json!(was_running);
    Ok(v)
}
