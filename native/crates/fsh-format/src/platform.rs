//! Process id, wall clock and file system presence, with WebAssembly stand-ins that never panic.

use crate::error::{FormatError, Result};
use std::path::Path;
use std::sync::OnceLock;

static WALL_CLOCK: OnceLock<fn() -> u64> = OnceLock::new();

/// Installs the wall clock (milliseconds since the Unix epoch) used where the platform has none, such as
/// `Date.now` in a browser. The first call wins; returns whether this one did.
pub fn set_wall_clock(clock: fn() -> u64) -> bool {
    WALL_CLOCK.set(clock).is_ok()
}

/// Milliseconds since the Unix epoch: the installed wall clock, else the system time (0 on WebAssembly).
pub fn now_ms() -> u64 {
    if let Some(f) = WALL_CLOCK.get() {
        return f();
    }
    system_ms()
}

#[cfg(not(target_arch = "wasm32"))]
fn system_ms() -> u64 {
    use std::time::{SystemTime, UNIX_EPOCH};
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_millis() as u64).unwrap_or(0)
}

#[cfg(target_arch = "wasm32")]
fn system_ms() -> u64 {
    0
}

/// The process id (0 on WebAssembly).
pub fn process_id() -> u32 {
    #[cfg(not(target_arch = "wasm32"))]
    {
        std::process::id()
    }
    #[cfg(target_arch = "wasm32")]
    {
        0
    }
}

/// True when this build can read and write files.
pub const HAS_FILE_SYSTEM: bool = !cfg!(target_arch = "wasm32");

/// `Ok` when files can be written, otherwise the error naming `path`.
pub(crate) fn need_file_system(path: &Path) -> Result<()> {
    if HAS_FILE_SYSTEM {
        return Ok(());
    }
    Err(FormatError::Io { path: path.display().to_string(), message: "this build has no file system".into() })
}
