//! The dispatcher (contract E): one connection per worker, each bundle sent once, one job per worker slot,
//! dropped jobs requeued, results written through part files into the batch's folder.

use crate::bundle::Bundle;
use crate::msg::JobSpec;
use crate::{FarmError, Result};
use serde_json::{json, Value};
use std::path::PathBuf;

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
    _private: (),
}

impl Farm {
    /// The farm of `<home>/.formshot/farm`: the kept workers (`workers.json`) when `keep` is true, none otherwise
    /// (the command line passes its workers each time).
    pub fn new(home: PathBuf, keep: bool) -> Farm {
        let _ = (home, keep);
        Farm { _private: () }
    }

    pub fn workers(&self) -> Vec<WorkerInfo> {
        Vec::new()
    }

    /// Adds a worker by `host[:port]` and starts connecting to it.
    pub fn add_worker(&self, address: &str) -> Result<WorkerInfo> {
        let _ = address;
        Err(FarmError::Unsupported("dispatch::Farm::add_worker"))
    }

    /// Answers whether it was there. Its running jobs are requeued.
    pub fn remove_worker(&self, address: &str) -> Result<bool> {
        let _ = address;
        Err(FarmError::Unsupported("dispatch::Farm::remove_worker"))
    }

    /// Queues a batch and answers its id.
    pub fn submit(&self, submit: Submit) -> Result<u64> {
        let _ = submit;
        Err(FarmError::Unsupported("dispatch::Farm::submit"))
    }

    /// Every batch of this run, newest last.
    pub fn batches(&self) -> Vec<BatchStatus> {
        Vec::new()
    }

    pub fn batch(&self, id: u64) -> Option<BatchStatus> {
        let _ = id;
        None
    }

    /// Cancels a batch's queued and running jobs; answers whether it was running.
    pub fn cancel(&self, id: u64) -> Result<bool> {
        let _ = id;
        Err(FarmError::Unsupported("dispatch::Farm::cancel"))
    }

    /// Says bye to every worker and stops the threads.
    pub fn shutdown(&self) {}
}

/// `host[:port]` made canonical (port 7740 when absent); refuses anything else.
pub fn parse_address(address: &str) -> Result<String> {
    let _ = address;
    Err(FarmError::Unsupported("dispatch::parse_address"))
}

/// Connects, shakes hands and reads the worker's hello, for `formshot-engine farm workers`.
pub fn probe(address: &str, token: &crate::token::Token, timeout: std::time::Duration) -> Result<WorkerInfo> {
    let _ = (address, token, timeout);
    Err(FarmError::Unsupported("dispatch::probe"))
}
