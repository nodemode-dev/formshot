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
use std::sync::{mpsc, Arc};

const KEEP_FINISHED: usize = 64;
const STALE: &str = "the document changed (file.new, file.open, file.close or file.recover) while the job ran; nothing was applied";

enum Work {
    Mesh(Box<Prepared>),
    Cad(Box<crate::ext::cad::Prepared>),
}

enum JobState {
    Running(mpsc::Receiver<Result<Work>>),
    Done(Value),
    Failed(EngineError),
    Cancelled,
    Stale,
}

struct Job {
    generation: u64,
    cad: bool,
    path: PathBuf,
    args: ImportArgs,
    watch: Arc<Watch>,
    state: JobState,
    started: Moment,
    seconds: Option<f64>,
}

/// One engine's import jobs, kept in its session state so they end with it, and the generation of the document
/// they apply to.
#[derive(Default)]
pub(crate) struct Jobs {
    list: BTreeMap<u64, Job>,
    generation: u64,
}

impl Jobs {
    /// The engine installed another document: running jobs stop and report stale, finished ones keep their record.
    pub(crate) fn document_changed(&mut self) {
        self.generation += 1;
        for j in self.list.values_mut() {
            if matches!(j.state, JobState::Running(_)) {
                j.watch.cancel();
                j.state = JobState::Stale;
                j.seconds = Some(j.started.elapsed().as_secs_f64());
            }
        }
    }
}

impl Drop for Jobs {
    fn drop(&mut self) {
        for j in self.list.values().filter(|j| matches!(j.state, JobState::Running(_))) {
            j.watch.cancel();
        }
    }
}

static NEXT: AtomicU64 = AtomicU64::new(1);

fn cad_args(a: &ImportArgs) -> Value {
    let mut v = Value::Object(a.geometry.clone());
    if let Some(n) = &a.name {
        v["name"] = json!(n);
    }
    v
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

fn overall_of(j: &Job) -> f32 {
    let f = overall(&j.watch);
    if !j.cad {
        return f;
    }
    let (_, read_end) = weight(Stage::Reading);
    let (_, done) = weight(Stage::Done);
    if f <= read_end {
        0.9 * f / read_end
    } else {
        0.9 + 0.07 * (f - read_end) / (done - read_end)
    }
}

/// Starts reading, cleaning and converting `path` on a worker thread (inline on wasm32) and returns the job id.
pub(crate) fn start(st: &mut State, path: PathBuf, args: ImportArgs) -> Result<u64> {
    if !path.is_file() {
        return Err(EngineError::File(format!("{}: no such file", path.display())));
    }
    let id = NEXT.fetch_add(1, Ordering::Relaxed);
    let watch = Arc::new(Watch::new());
    let (tx, rx) = mpsc::channel();
    let work = {
        let (path, args, watch) = (path.clone(), args.clone(), Arc::clone(&watch));
        move || {
            let r = if crate::ext::cad::is_cad(&path) {
                crate::ext::cad::prepare(&path, &cad_args(&args), &watch).map(|p| Work::Cad(Box::new(p)))
            } else {
                run::prepare(&path, &args, &Document::default(), &watch).map(|p| Work::Mesh(Box::new(p)))
            };
            if r.is_ok() {
                watch.set(Stage::Done, 1.0);
            }
            let _ = tx.send(r);
        }
    };
    let generation = st.jobs.generation;
    let cad = crate::ext::cad::is_cad(&path);
    st.jobs.list.insert(id, Job { generation, cad, path, args, watch, state: JobState::Running(rx), started: Moment::now(), seconds: None });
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
    let mut ready: Vec<(u64, Result<Work>)> = Vec::new();
    for (id, job) in st.jobs.list.iter_mut() {
        let JobState::Running(rx) = &job.state else { continue };
        match rx.try_recv() {
            Ok(r) => ready.push((*id, r)),
            Err(mpsc::TryRecvError::Empty) => {}
            Err(mpsc::TryRecvError::Disconnected) => {
                ready.push((*id, Err(EngineError::state("the import thread stopped without a result"))));
            }
        }
    }
    for (id, r) in ready {
        let Some((args, generation, path)) = st.jobs.list.get(&id).map(|j| (j.args.clone(), j.generation, j.path.clone())) else { continue };
        let state = if generation != st.jobs.generation {
            JobState::Stale
        } else {
            let applied = r.and_then(|w| {
                super::dressed(engine, st, &path, &args, |engine, st| match w {
                    Work::Mesh(p) => run::apply(engine, st, *p, &args),
                    Work::Cad(p) => crate::ext::cad::apply(engine, st, *p, &cad_args(&args), args.frame),
                })
            });
            match applied {
                Ok(mut reply) => {
                    reply["job"] = json!(id);
                    JobState::Done(reply)
                }
                Err(e) if e.code() == "cancelled" => JobState::Cancelled,
                Err(e) => JobState::Failed(e),
            }
        };
        if let Some(j) = st.jobs.list.get_mut(&id) {
            j.seconds = Some(j.started.elapsed().as_secs_f64());
            j.state = state;
        }
    }
    prune(&mut st.jobs);
}

fn prune(jobs: &mut Jobs) {
    let finished: Vec<u64> = jobs.list.iter().filter(|(_, j)| !matches!(j.state, JobState::Running(_))).map(|(id, _)| *id).collect();
    if finished.len() > KEEP_FINISHED {
        for id in &finished[..finished.len() - KEEP_FINISHED] {
            jobs.list.remove(id);
        }
    }
}

fn status_json(id: u64, j: &Job) -> Value {
    let (state, stage, fraction) = match &j.state {
        JobState::Running(_) if j.watch.stage() == Stage::Done => ("running", "waiting", overall_of(j)),
        JobState::Running(_) => ("running", j.watch.stage().as_str(), overall_of(j)),
        JobState::Done(_) => ("done", "done", 1.0),
        JobState::Failed(_) => ("failed", j.watch.stage().as_str(), overall_of(j)),
        JobState::Cancelled => ("cancelled", j.watch.stage().as_str(), overall_of(j)),
        JobState::Stale => ("stale", j.watch.stage().as_str(), overall_of(j)),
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
        JobState::Stale => v["error"] = json!({"message": STALE, "code": "stale"}),
        _ => {}
    }
    v
}

fn unknown(id: u64) -> EngineError {
    EngineError::args(format!("no import job {id} in this session"))
}

/// One job's status, or every job of this engine when `id` is absent.
pub(crate) fn status(st: &State, id: Option<u64>) -> Result<Value> {
    let all = &st.jobs.list;
    match id {
        Some(id) => all.get(&id).map(|j| status_json(id, j)).ok_or_else(|| unknown(id)),
        None => Ok(json!({"jobs": all.iter().map(|(id, j)| status_json(*id, j)).collect::<Vec<_>>()})),
    }
}

/// Stops a running job; its result, if it arrives, is dropped and the document stays as it was.
pub(crate) fn cancel(st: &mut State, id: u64) -> Result<Value> {
    let j = st.jobs.list.get_mut(&id).ok_or_else(|| unknown(id))?;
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
