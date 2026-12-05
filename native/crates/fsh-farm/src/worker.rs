//! The worker (contract D): accepts dispatchers, fetches bundles it lacks, and renders jobs through a
//! `JobRunner` the caller supplies (fsh-cli supplies one over the engine, so this crate needs no engine).

use crate::bundle::Cache;
use crate::msg::JobSpec;
use crate::token::Token;
use crate::{FarmError, Result};
use std::path::{Path, PathBuf};
use std::sync::atomic::AtomicBool;
use std::sync::Arc;

#[derive(Clone, Debug)]
pub struct WorkerOptions {
    /// Address to listen on; 127.0.0.1 unless the person gave another.
    pub bind: String,
    pub port: u16,
    /// Shown to dispatchers; the host name when empty.
    pub name: String,
    /// Jobs rendered at once (each with its own engine session).
    pub slots: u32,
    /// CPU threads per job, 0 for every core.
    pub threads: u32,
    /// "cpu", "gpu" or "auto"; a job's own device wins.
    pub device: String,
    pub cache: Cache,
    /// Folder for payloads as they arrive and pictures as they are written.
    pub spool: PathBuf,
    /// Exit after the first dispatcher leaves.
    pub once: bool,
}

/// What a finished job made.
#[derive(Clone, Debug, PartialEq)]
pub struct Rendered {
    pub width: u32,
    pub height: u32,
    pub seconds: f64,
}

/// One job as the worker hands it to its runner.
#[derive(Clone, Copy, Debug)]
pub struct Job<'a> {
    /// The project unpacked in the cache.
    pub project: &'a Path,
    pub spec: &'a JobSpec,
    /// The spec's device, else the worker's.
    pub device: &'a str,
    /// CPU threads, 0 for every core.
    pub threads: u32,
    /// Where the picture goes; its extension is the spec's format.
    pub out: &'a Path,
}

/// Renders one job. Implemented by fsh-cli over an engine session per call.
pub trait JobRunner: Send + Sync {
    /// CPU cores and device names, for `hello`.
    fn describe(&self) -> (u32, Vec<String>);

    /// Opens the project, applies the spec's selectors and settings as the local command line does, and writes the
    /// picture. Calls `progress` with 0 to 1 and stops early, answering `FarmError::Cancelled`, once `cancel` is set.
    fn run(&self, job: &Job<'_>, progress: &mut dyn FnMut(f32), cancel: &AtomicBool) -> Result<Rendered>;
}

/// Listens and serves dispatchers until `stop` is set (or the first dispatcher leaves with `once`).
pub fn serve(options: &WorkerOptions, token: &Token, runner: Arc<dyn JobRunner>, stop: &AtomicBool) -> Result<()> {
    let _ = (options, token, runner, stop);
    Err(FarmError::Unsupported("worker::serve"))
}
