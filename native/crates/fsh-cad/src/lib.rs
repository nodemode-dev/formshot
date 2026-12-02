//! FormShot's client for FormCAD's kernel worker: finds the worker, starts it as a child process, speaks its
//! JSON-lines protocol, opens STEP and IGES files, tessellates them and returns an `fsh_io::RawScene`.
//! Native only: the engine never downloads the worker, the service or `setup/cad_worker` does.

mod client;
mod error;
mod locate;
pub mod mesh;
mod quality;
mod probe;
mod read;
pub mod scan;

pub use client::{Hello, Worker, MAX_LINE, PROTOCOL};
pub use error::{CadError, Result};
pub use probe::probe;
pub use quality::{Quality, MIN_LINEAR_MM};
pub use read::{
    hello_timeout, is_cad_path, read, CadFormat, CadRead, MeshTag, ReadOptions, HELLO_TIMEOUT_ENV, HELLO_TIMEOUT_SECS,
    TIMEOUT_ENV,
};
pub use locate::{cache_dir, installed, locate, workers_dir, Located, Origin, CACHE_ENV, PROGRAM, WORKER_ENV};
