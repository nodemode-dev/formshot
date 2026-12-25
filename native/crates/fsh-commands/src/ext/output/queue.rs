//! The render queue: jobs in order, rendered one at a time on a thread of its own beside the viewport's.
#![cfg_attr(target_arch = "wasm32", allow(dead_code))]

use super::spec::{Output, Overrides, Pick, Source};
use crate::device::Failed;
use serde_json::{json, Value};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Condvar, Mutex, MutexGuard};
use std::thread::JoinHandle;

/// Where a job stands.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum JobState {
    Queued,
    Running,
    Writing,
    Done,
    Failed,
    Cancelled,
}

impl JobState {
    pub(crate) fn as_str(self) -> &'static str {
        match self {
            JobState::Queued => "queued",
            JobState::Running => "running",
            JobState::Writing => "writing",
            JobState::Done => "done",
            JobState::Failed => "failed",
            JobState::Cancelled => "cancelled",
        }
    }

    pub(crate) fn finished(self) -> bool {
        matches!(self, JobState::Done | JobState::Failed | JobState::Cancelled)
    }

    fn active(self) -> bool {
        matches!(self, JobState::Running | JobState::Writing)
    }
}

/// What a job renders and where its files go; fixed when it is queued.
pub(crate) struct Spec {
    pub source: Source,
    pub pick: Pick,
    pub overrides: Overrides,
    pub device: String,
    pub threads: usize,
    pub failed: Failed,
    pub output: Output,
}

/// One job of the queue.
pub(crate) struct Job {
    pub id: u64,
    pub label: String,
    pub spec: Arc<Spec>,
    pub state: JobState,
    pub cancel: Arc<AtomicBool>,
    pub remove_when_stopped: bool,
    pub progress: f32,
    pub samples_done: u32,
    pub samples: u32,
    pub width: u32,
    pub height: u32,
    pub title: String,
    pub source_path: Option<String>,
    pub camera_index: usize,
    pub camera_name: String,
    pub passes: Vec<String>,
    pub denoise: bool,
    pub transparent: bool,
    pub drew: Option<String>,
    pub backend: Option<String>,
    pub note: Option<String>,
    pub denoiser: Option<Value>,
    pub files: Vec<(String, String, u64)>,
    pub error: Option<(String, String)>,
    pub created_ms: u64,
    pub started_ms: Option<u64>,
    pub finished_ms: Option<u64>,
    pub seconds: f64,
    pub warnings: Vec<String>,
}

impl Job {
    fn json(&self, position: usize) -> Value {
        let o = &self.spec.output;
        let eta = (self.state == JobState::Running && self.samples_done > 0 && self.samples > self.samples_done)
            .then(|| self.seconds / self.samples_done as f64 * (self.samples - self.samples_done) as f64);
        json!({
            "id": self.id,
            "label": self.label,
            "position": position,
            "state": self.state.as_str(),
            "cancelling": self.cancel.load(Ordering::SeqCst) && !self.state.finished(),
            "progress": (self.progress.clamp(0.0, 1.0) * 1000.0).round() / 1000.0,
            "samples_done": self.samples_done,
            "samples": self.samples,
            "width": self.width,
            "height": self.height,
            "source": {"kind": if self.source_path.is_some() { "project" } else { "document" }, "path": self.source_path, "title": self.title},
            "camera": {"index": self.camera_index, "name": self.camera_name},
            "device": self.spec.device,
            "drew": self.drew,
            "backend": self.backend,
            "note": self.note,
            "format": super::spec::format_name(&o.options),
            "folder": o.folder.to_string_lossy(),
            "name": o.name,
            "frame": o.frame,
            "passes": self.passes,
            "denoise": self.denoise,
            "alpha": o.alpha.unwrap_or(self.transparent),
            "transparent": self.transparent,
            "denoiser": self.denoiser,
            "files": self.files.iter().map(|(pass, path, bytes)| json!({"pass": pass, "path": path, "bytes": bytes})).collect::<Vec<_>>(),
            "error": self.error.as_ref().map(|(message, code)| json!({"message": message, "code": code})),
            "created_ms": self.created_ms,
            "started_ms": self.started_ms,
            "finished_ms": self.finished_ms,
            "seconds": (self.seconds * 1000.0).round() / 1000.0,
            "eta_seconds": eta.map(|s| s.round()),
            "warnings": self.warnings,
        })
    }
}

#[derive(Default)]
pub(crate) struct QState {
    pub jobs: Vec<Job>,
    next: u64,
    paused: bool,
    revision: u64,
    quit: bool,
    pub movies: std::collections::BTreeMap<u64, Arc<crate::ext::video::Movie>>,
}

impl QState {
    pub(crate) fn touch(&mut self) {
        self.revision += 1;
    }

    pub(crate) fn job_mut(&mut self, id: u64) -> Option<&mut Job> {
        self.jobs.iter_mut().find(|j| j.id == id)
    }

    fn movie_frames_needed(&self) -> std::collections::BTreeSet<u64> {
        self.movies
            .iter()
            .filter(|(id, _)| self.jobs.iter().any(|j| j.id == **id && !j.state.finished()))
            .filter_map(|(_, m)| match &m.frames {
                crate::ext::video::MovieFrames::Jobs(ids) => Some(ids),
                crate::ext::video::MovieFrames::Files(_) => None,
            })
            .flatten()
            .copied()
            .collect()
    }
}

pub(crate) struct Shared {
    pub state: Mutex<QState>,
    pub wake: Condvar,
}

pub(crate) fn lock(s: &Shared) -> MutexGuard<'_, QState> {
    s.state.lock().unwrap_or_else(|p| p.into_inner())
}

/// The engine session's render queue.
pub(crate) struct Queue {
    shared: Arc<Shared>,
    worker: Mutex<Option<JoinHandle<()>>>,
}

impl Default for Queue {
    fn default() -> Self {
        Self::new()
    }
}

fn unknown(id: u64) -> crate::error::EngineError {
    crate::error::EngineError::args(format!("there is no job {id} in the queue"))
}

impl Queue {
    pub(crate) fn new() -> Self {
        Queue { shared: Arc::new(Shared { state: Mutex::new(QState { next: 1, ..Default::default() }), wake: Condvar::new() }), worker: Mutex::new(None) }
    }

    /// Adds jobs at the end and starts the queue's thread on first use; answers their ids.
    pub(crate) fn push(&self, jobs: Vec<Job>) -> crate::error::Result<Vec<u64>> {
        self.start()?;
        let mut q = lock(&self.shared);
        let mut ids = Vec::with_capacity(jobs.len());
        for mut j in jobs {
            j.id = q.next;
            q.next += 1;
            ids.push(j.id);
            q.jobs.push(j);
        }
        q.touch();
        self.shared.wake.notify_all();
        Ok(ids)
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn start(&self) -> crate::error::Result<()> {
        let mut w = self.worker.lock().unwrap_or_else(|p| p.into_inner());
        if w.is_none() {
            let s = Arc::clone(&self.shared);
            let h = std::thread::Builder::new()
                .name("fsh-queue".into())
                .spawn(move || super::run::worker(s))
                .map_err(|e| crate::error::EngineError::state(format!("the render queue could not start: {e}")))?;
            *w = Some(h);
        }
        Ok(())
    }

    #[cfg(target_arch = "wasm32")]
    fn start(&self) -> crate::error::Result<()> {
        Err(crate::error::EngineError::Render { code: "unsupported", message: super::NO_QUEUE.into() })
    }

    /// The whole queue as render.queue_list answers it.
    pub(crate) fn list(&self) -> Value {
        let q = lock(&self.shared);
        let count = |s: JobState| q.jobs.iter().filter(|j| j.state == s).count();
        json!({
            "jobs": q.jobs.iter().enumerate().map(|(i, j)| j.json(i)).collect::<Vec<_>>(),
            "running": q.jobs.iter().find(|j| j.state.active()).map(|j| j.id),
            "paused": q.paused,
            "revision": q.revision,
            "counts": {
                "queued": count(JobState::Queued),
                "running": q.jobs.iter().filter(|j| j.state.active()).count(),
                "done": count(JobState::Done),
                "failed": count(JobState::Failed),
                "cancelled": count(JobState::Cancelled),
            },
        })
    }

    /// One job's entry.
    pub(crate) fn job(&self, id: u64) -> crate::error::Result<Value> {
        let q = lock(&self.shared);
        q.jobs.iter().position(|j| j.id == id).map(|i| q.jobs[i].json(i)).ok_or_else(|| unknown(id))
    }

    /// Cancels a queued job at once, or asks a running one to stop between tiles.
    pub(crate) fn cancel(&self, id: u64) -> crate::error::Result<Value> {
        {
            let mut q = lock(&self.shared);
            let j = q.job_mut(id).ok_or_else(|| unknown(id))?;
            match j.state {
                JobState::Queued => {
                    j.state = JobState::Cancelled;
                    j.finished_ms = Some(super::naming::now_ms());
                }
                s if s.active() => j.cancel.store(true, Ordering::SeqCst),
                _ => {}
            }
            q.touch();
        }
        self.job(id)
    }

    /// Removes a queued or finished job; a running one is cancelled and removed when it stops.
    pub(crate) fn remove(&self, id: u64, held: &[u64]) -> crate::error::Result<Value> {
        {
            let mut q = lock(&self.shared);
            let i = q.jobs.iter().position(|j| j.id == id).ok_or_else(|| unknown(id))?;
            if q.jobs[i].state == JobState::Done && (held.contains(&id) || q.movie_frames_needed().contains(&id)) {
                return Err(crate::error::EngineError::state(format!("job {id} is a frame of a movie or spin export that is still being made; remove it when that is finished")));
            }
            if q.jobs[i].state.active() {
                q.jobs[i].cancel.store(true, Ordering::SeqCst);
                q.jobs[i].remove_when_stopped = true;
            } else {
                q.jobs.remove(i);
            }
            q.touch();
        }
        Ok(self.list())
    }

    /// Moves a queued job to `index` in the list.
    pub(crate) fn move_to(&self, id: u64, index: usize) -> crate::error::Result<Value> {
        {
            let mut q = lock(&self.shared);
            let i = q.jobs.iter().position(|j| j.id == id).ok_or_else(|| unknown(id))?;
            if q.jobs[i].state != JobState::Queued {
                return Err(crate::error::EngineError::state(format!("job {id} is {}; only queued jobs move", q.jobs[i].state.as_str())));
            }
            let j = q.jobs.remove(i);
            let at = index.min(q.jobs.len());
            q.jobs.insert(at, j);
            q.touch();
        }
        Ok(self.list())
    }

    /// Removes every finished job but the frames a movie or spin export still needs.
    pub(crate) fn clear(&self, held: &[u64]) -> Value {
        {
            let mut q = lock(&self.shared);
            let needed = q.movie_frames_needed();
            q.jobs.retain(|j| !j.state.finished() || needed.contains(&j.id) || held.contains(&j.id));
            q.touch();
        }
        self.list()
    }

    /// Holds new jobs back (the running one finishes) or lets them start again.
    pub(crate) fn pause(&self, paused: bool) -> Value {
        {
            let mut q = lock(&self.shared);
            q.paused = paused;
            q.touch();
            self.shared.wake.notify_all();
        }
        self.list()
    }

    /// Jobs queued, running and finished, for summaries.
    pub(crate) fn counts(&self) -> (usize, usize, usize) {
        let q = lock(&self.shared);
        let queued = q.jobs.iter().filter(|j| j.state == JobState::Queued).count();
        let running = q.jobs.iter().filter(|j| j.state.active()).count();
        (queued, running, q.jobs.len() - queued - running)
    }
}

/// The next queued job, waiting while there is none or the queue is paused; `None` when the engine closes.
pub(crate) fn next(shared: &Shared) -> Option<(u64, Arc<Spec>, Arc<AtomicBool>)> {
    let mut q = lock(shared);
    loop {
        if q.quit {
            return None;
        }
        if !q.paused {
            if let Some(j) = q.jobs.iter_mut().find(|j| j.state == JobState::Queued) {
                j.state = JobState::Running;
                j.started_ms = Some(super::naming::now_ms());
                let out = (j.id, Arc::clone(&j.spec), Arc::clone(&j.cancel));
                q.touch();
                return Some(out);
            }
        }
        q = shared.wake.wait(q).unwrap_or_else(|p| p.into_inner());
    }
}

impl Drop for Queue {
    fn drop(&mut self) {
        {
            let mut q = lock(&self.shared);
            q.quit = true;
            for j in q.jobs.iter().filter(|j| j.state.active()) {
                j.cancel.store(true, Ordering::SeqCst);
            }
            self.shared.wake.notify_all();
        }
        if let Some(h) = self.worker.lock().unwrap_or_else(|p| p.into_inner()).take() {
            let _ = h.join();
        }
    }
}

fn movie_spec(movie: &crate::ext::video::Movie) -> Spec {
    let folder = movie.path.parent().map(std::path::Path::to_path_buf).unwrap_or_default();
    let name = movie.path.file_stem().and_then(|s| s.to_str()).unwrap_or("movie").to_string();
    Spec {
        source: Source::Project(movie.path.clone()),
        pick: Pick::Active,
        overrides: Overrides::default(),
        device: "cpu".into(),
        threads: 1,
        failed: Failed::default(),
        output: Output {
            options: fsh_io::write::WriteOptions::Png(Default::default()),
            alpha: Some(movie.settings.alpha),
            overwrite: movie.overwrite,
            folder,
            name,
            frame: 1,
            tokens: Default::default(),
            measure: None,
        },
    }
}

impl Queue {
    /// Queues a movie job: ffmpeg encodes its frames (the beauty files of earlier jobs, or files on disk) when the
    /// worker reaches it. The run thread answers it instead of rendering (run.rs `movie_job`); answers its id.
    pub(crate) fn push_movie(&self, movie: crate::ext::video::Movie, label: &str) -> crate::error::Result<u64> {
        use crate::ext::video::MovieFrames;
        self.start()?;
        let mut q = lock(&self.shared);
        let last = match &movie.frames {
            MovieFrames::Jobs(ids) => ids.last().and_then(|id| q.jobs.iter().find(|j| j.id == *id)),
            MovieFrames::Files(_) => None,
        };
        let count = match &movie.frames {
            MovieFrames::Jobs(ids) => ids.len(),
            MovieFrames::Files(f) => f.len(),
        };
        let file = movie.path.file_name().and_then(|s| s.to_str()).unwrap_or("movie").to_string();
        let job = Job {
            id: q.next,
            label: if label.is_empty() { format!("Movie of {count} frames") } else { label.to_string() },
            spec: last.map_or_else(|| Arc::new(movie_spec(&movie)), |j| Arc::clone(&j.spec)),
            state: JobState::Queued,
            cancel: Arc::new(AtomicBool::new(false)),
            remove_when_stopped: false,
            progress: 0.0,
            samples_done: 0,
            samples: 0,
            width: last.map_or(0, |j| j.width),
            height: last.map_or(0, |j| j.height),
            title: file,
            source_path: None,
            camera_index: last.map_or(0, |j| j.camera_index),
            camera_name: last.map_or_else(String::new, |j| j.camera_name.clone()),
            passes: vec!["movie".into()],
            denoise: false,
            transparent: movie.settings.alpha,
            drew: Some("ffmpeg".into()),
            backend: None,
            note: Some(format!("{} movie of {count} frames at {} fps", movie.settings.format.name(), movie.settings.fps)),
            denoiser: None,
            files: Vec::new(),
            error: None,
            created_ms: super::naming::now_ms(),
            started_ms: None,
            finished_ms: None,
            seconds: 0.0,
            warnings: Vec::new(),
        };
        let id = job.id;
        q.next += 1;
        let ids: Vec<u64> = q.jobs.iter().map(|j| j.id).collect();
        q.movies.retain(|k, _| ids.contains(k));
        q.movies.insert(id, Arc::new(movie));
        q.jobs.push(job);
        q.touch();
        self.shared.wake.notify_all();
        Ok(id)
    }
}

/// The movie a job encodes, when it is a movie job.
pub(crate) fn movie_of(shared: &Shared, id: u64) -> Option<Arc<crate::ext::video::Movie>> {
    lock(shared).movies.get(&id).cloned()
}
