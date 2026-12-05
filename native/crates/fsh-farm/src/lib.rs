//! The render farm (0.14.0): workers that render a project's jobs for a dispatcher on another machine,
//! over connections bound to a shared farm token. No engine here: the worker renders through a `JobRunner`.

pub mod bundle;
pub mod dispatch;
mod error;
pub mod msg;
pub mod token;
pub mod wire;
pub mod worker;

pub use error::{FarmError, Result};

/// Port a worker listens on unless told otherwise.
pub const DEFAULT_PORT: u16 = 7740;
/// The farm protocol spoken by this build (`hello.protocol`).
pub const PROTOCOL: u32 = 1;
