//! The dispatcher (contract E): one connection per worker, each bundle sent once, one job per worker slot,
//! dropped jobs requeued, results written through part files into the batch's folder.

use crate::bundle::Bundle;
use crate::msg::JobSpec;
use crate::{FarmError, Result};
use serde_json::{json, Value};
use std::path::PathBuf;
use std::sync::Arc;

mod names;
mod output;
mod run;

pub use names::{check_template, config_choices, parse_frames, plan, safe_name, shot_choices, Choice, Jobs, Plan};
pub use run::MAX_ATTEMPTS;

/// Port a worker listens on when an address names none.
pub use crate::DEFAULT_PORT;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum WorkerState {
    Connecting,
    Ready,
    Busy,
    /// Not answering; retried with backoff (1, 2, 4 ... 30 s).
    Unreachable,
    /// Answered but the handshake failed (most often a different token) or the protocol does not match.
    Refused,
}

impl WorkerState {
    pub fn as_str(self) -> &'static str {
        match self {
            WorkerState::Connecting => "connecting",
            WorkerState::Ready => "ready",
            WorkerState::Busy => "busy",
            WorkerState::Unreachable => "unreachable",
            WorkerState::Refused => "refused",
        }
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct WorkerInfo {
    /// `host:port` as kept.
    pub address: String,
    pub name: String,
    pub version: String,
    pub state: WorkerState,
    pub cores: u32,
    pub slots: u32,
    pub devices: Vec<String>,
    /// Ids of the jobs it renders now.
    pub jobs: Vec<u64>,
    /// Why it is unreachable or refused.
    pub error: Option<String>,
}

impl WorkerInfo {
    /// `{address, name, version, state, cores, slots, devices, jobs, error}`.
    pub fn to_json(&self) -> Value {
        json!({"address": self.address, "name": self.name, "version": self.version, "state": self.state.as_str(), "cores": self.cores,
               "slots": self.slots, "devices": self.devices, "jobs": self.jobs, "error": self.error})
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum JobState {
    Queued,
    Sending,
    Rendering,
    Done,
    Failed,
    Cancelled,
}

impl JobState {
    pub fn as_str(self) -> &'static str {
        match self {
            JobState::Queued => "queued",
            JobState::Sending => "sending",
            JobState::Rendering => "rendering",
            JobState::Done => "done",
            JobState::Failed => "failed",
            JobState::Cancelled => "cancelled",
        }
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct JobStatus {
    pub id: u64,
    pub name: String,
    pub state: JobState,
    pub worker: Option<String>,
    pub progress: f32,
    /// Tries so far; a job whose worker drops is requeued up to 3 tries.
    pub attempts: u32,
    pub file: Option<PathBuf>,
    pub error: Option<String>,
    pub seconds: Option<f64>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum BatchState {
    Running,
    /// Every job done.
    Done,
    /// Finished with at least one failed job.
    Failed,
    Cancelled,
}

impl BatchState {
    pub fn as_str(self) -> &'static str {
        match self {
            BatchState::Running => "running",
            BatchState::Done => "done",
            BatchState::Failed => "failed",
            BatchState::Cancelled => "cancelled",
        }
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct BatchStatus {
    pub id: u64,
    pub label: String,
    pub state: BatchState,
    pub folder: PathBuf,
    pub jobs: Vec<JobStatus>,
}

impl BatchStatus {
    /// `{id, label, state, folder, total, done, failed, cancelled, jobs: [{id, name, state, worker, progress, attempts, file, error, seconds}]}`.
    pub fn to_json(&self) -> Value {
        let count = |s: JobState| self.jobs.iter().filter(|j| j.state == s).count();
        let jobs: Vec<Value> = self
            .jobs
            .iter()
            .map(|j| {
                json!({"id": j.id, "name": j.name, "state": j.state.as_str(), "worker": j.worker, "progress": j.progress, "attempts": j.attempts,
                       "file": j.file.as_ref().map(|p| p.to_string_lossy().into_owned()), "error": j.error, "seconds": j.seconds})
            })
            .collect();
        json!({"id": self.id, "label": self.label, "state": self.state.as_str(), "folder": self.folder.to_string_lossy(), "total": self.jobs.len(),
               "done": count(JobState::Done), "failed": count(JobState::Failed), "cancelled": count(JobState::Cancelled), "jobs": jobs})
    }
}

/// A batch to render.
#[derive(Clone, Debug)]
pub struct Submit {
    pub label: String,
    pub bundle: Bundle,
    /// Each job's `name` is its file name without extension, unique within the batch.
    pub jobs: Vec<JobSpec>,
    /// Where the pictures go; made when missing.
    pub folder: PathBuf,
    /// Leave out jobs whose file is already there.
    pub skip_existing: bool,
}

/// The farm as one machine sees it: its workers and its batches. Cheap to clone; threads run behind it.
#[derive(Clone)]
pub struct Farm {
    inner: Arc<run::Shared>,
}

impl Farm {
    /// The farm of `<home>/.formshot/farm`: the kept workers (`workers.json`) when `keep` is true, none otherwise
    /// (the command line passes its workers each time).
    pub fn new(home: PathBuf, keep: bool) -> Farm {
        Farm { inner: run::Shared::new(home, keep) }
    }

    pub fn workers(&self) -> Vec<WorkerInfo> {
        self.inner.workers()
    }

    /// Adds a worker by `host[:port]` and starts connecting to it.
    pub fn add_worker(&self, address: &str) -> Result<WorkerInfo> {
        self.inner.add_worker(address, true)
    }

    /// Answers whether it was there. Its running jobs are requeued.
    pub fn remove_worker(&self, address: &str) -> Result<bool> {
        self.inner.remove_worker(address)
    }

    /// Queues a batch and answers its id.
    pub fn submit(&self, submit: Submit) -> Result<u64> {
        self.inner.submit(submit)
    }

    /// Every batch of this run, newest last.
    pub fn batches(&self) -> Vec<BatchStatus> {
        self.inner.batches()
    }

    pub fn batch(&self, id: u64) -> Option<BatchStatus> {
        self.inner.batch(id)
    }

    /// Cancels a batch's queued and running jobs; answers whether it was running.
    pub fn cancel(&self, id: u64) -> Result<bool> {
        self.inner.cancel(id)
    }

    /// Says bye to every worker and stops the threads.
    pub fn shutdown(&self) {
        self.inner.shutdown()
    }
}

/// `host[:port]` made canonical (port 7740 when absent); refuses anything else.
pub fn parse_address(address: &str) -> Result<String> {
    let a = address.trim();
    let bad = |why: &str| FarmError::Invalid(format!("\"{address}\" is not a worker address: {why}"));
    if a.is_empty() {
        return Err(bad("give host or host:port"));
    }
    if a.len() > 300 || a.chars().any(|c| c.is_whitespace() || c.is_control() || matches!(c, '/' | '\\' | '@' | '?' | '#')) {
        return Err(bad("give host or host:port, without a scheme, a path or spaces"));
    }
    let port_of = |p: &str| -> Result<u16> { p.parse::<u16>().ok().filter(|p| *p > 0).ok_or_else(|| bad("the port is a number from 1 to 65535")) };
    if let Some(rest) = a.strip_prefix('[') {
        let (host, after) = rest.split_once(']').ok_or_else(|| bad("an IPv6 address needs its closing ]"))?;
        let ip: std::net::Ipv6Addr = host.parse().map_err(|_| bad("the part in brackets is not an IPv6 address"))?;
        let port = match after {
            "" => DEFAULT_PORT,
            p => port_of(p.strip_prefix(':').ok_or_else(|| bad("put :port after the brackets"))?)?,
        };
        return Ok(format!("[{ip}]:{port}"));
    }
    let (host, port) = match a.split_once(':') {
        None => (a, DEFAULT_PORT),
        Some((_, p)) if p.contains(':') => return Err(bad("write an IPv6 address in brackets, as [::1]:7740")),
        Some((h, p)) => (h, port_of(p)?),
    };
    let host = host.to_ascii_lowercase();
    let label_ok = |l: &str| !l.is_empty() && l.len() <= 63 && !l.starts_with('-') && !l.ends_with('-') && l.chars().all(|c| c.is_ascii_alphanumeric() || c == '-');
    if host.is_empty() || host.len() > 253 || !host.trim_end_matches('.').split('.').all(label_ok) {
        return Err(bad("the host is a name or an IPv4 address"));
    }
    Ok(format!("{host}:{port}"))
}

/// Connects, shakes hands and reads the worker's hello, for `formshot-engine farm workers`.
pub fn probe(address: &str, token: &crate::token::Token, timeout: std::time::Duration) -> Result<WorkerInfo> {
    let address = parse_address(address)?;
    let spool = std::env::temp_dir().join(format!("formshot-farm-probe-{}", std::process::id()));
    let connected = run::connect(&address, token, &spool, timeout);
    let _ = std::fs::remove_dir_all(&spool);
    let (mut tx, _rx, hello) = connected?;
    let _ = tx.send(&crate::msg::Message::Bye { reason: Some("checked".into()) }, crate::wire::Outgoing::None);
    tx.shutdown();
    Ok(WorkerInfo {
        address,
        name: hello.name,
        version: hello.version,
        state: if hello.busy > 0 { WorkerState::Busy } else { WorkerState::Ready },
        cores: hello.cores,
        slots: hello.slots,
        devices: hello.devices,
        jobs: Vec::new(),
        error: (hello.busy > 0).then(|| format!("rendering {} jobs for another dispatcher", hello.busy)),
    })
}
