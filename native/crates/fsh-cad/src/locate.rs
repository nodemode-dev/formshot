use crate::error::{CadError, Result};
use std::ffi::OsString;
use std::path::{Path, PathBuf};

/// Environment variable naming a worker program (or a `.py` worker script) to use before any other.
pub const WORKER_ENV: &str = "FORMSHOT_CAD_WORKER";
/// Environment variable replacing the platform's user cache folder.
pub const CACHE_ENV: &str = "FORMSHOT_CACHE";
/// File name of the worker program on this platform.
pub const PROGRAM: &str = if cfg!(windows) { "formcad-kernel.exe" } else { "formcad-kernel" };

/// Where the worker was found.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Origin {
    /// From `FORMSHOT_CAD_WORKER`.
    Env,
    /// Beside the running program.
    App,
    /// In the user cache folder, installed by the service or `setup/cad_worker`.
    Cache,
}

impl Origin {
    /// Short name: env, app or cache.
    pub fn as_str(self) -> &'static str {
        match self {
            Origin::Env => "env",
            Origin::App => "app",
            Origin::Cache => "cache",
        }
    }
}

/// A worker that can be started.
#[derive(Clone, Debug, PartialEq)]
pub struct Located {
    /// The program, or the script for a `.py` worker.
    pub path: PathBuf,
    /// Release tag, from the cache folder name (`occt-8.0.1`); none for the other origins.
    pub tag: Option<String>,
    /// Where it was found.
    pub origin: Origin,
    /// Program and arguments that start it.
    pub command: Vec<OsString>,
}

/// The platform's user cache folder (`FORMSHOT_CACHE` replaces it).
pub fn cache_dir() -> Option<PathBuf> {
    let env = |k: &str| std::env::var_os(k).filter(|v| !v.is_empty()).map(PathBuf::from);
    if let Some(p) = env(CACHE_ENV) {
        return Some(p);
    }
    let home = env("HOME").or_else(|| env("USERPROFILE"));
    if cfg!(windows) {
        return env("LOCALAPPDATA").or_else(|| home.map(|h| h.join("AppData").join("Local")));
    }
    if cfg!(target_os = "macos") {
        return home.map(|h| h.join("Library").join("Caches"));
    }
    env("XDG_CACHE_HOME").filter(|p| p.is_absolute()).or_else(|| home.map(|h| h.join(".cache")))
}

/// `<cache>/formshot/workers`, where installed workers live, one folder per release tag.
pub fn workers_dir() -> Option<PathBuf> {
    cache_dir().map(|c| c.join("formshot").join("workers"))
}

fn tag_key(tag: &str) -> Vec<u64> {
    tag.split(|c: char| !c.is_ascii_digit()).filter(|s| !s.is_empty()).map(|s| s.parse().unwrap_or(0)).collect()
}

fn script_command(script: &Path) -> Vec<OsString> {
    let folder = script.parent().unwrap_or(Path::new("."));
    let venv = [folder.join("venv").join("bin").join("python"), folder.join("venv").join("Scripts").join("python.exe")];
    let python = venv.into_iter().find(|p| p.is_file()).map(PathBuf::into_os_string).unwrap_or_else(|| {
        OsString::from(if cfg!(windows) { "python" } else { "python3" })
    });
    vec![python, script.as_os_str().to_owned()]
}

fn from_file(path: PathBuf, origin: Origin, tag: Option<String>) -> Located {
    let is_script = path.extension().and_then(|e| e.to_str()).is_some_and(|e| e.eq_ignore_ascii_case("py"));
    let command = if is_script { script_command(&path) } else { vec![path.clone().into_os_string()] };
    Located { path, tag, origin, command }
}

/// Installed tags in the cache folder, newest first.
pub fn installed() -> Vec<(String, PathBuf)> {
    let Some(root) = workers_dir() else { return Vec::new() };
    let Ok(entries) = std::fs::read_dir(&root) else { return Vec::new() };
    let mut found: Vec<(String, PathBuf)> = entries
        .filter_map(|e| e.ok())
        .filter_map(|e| {
            let name = e.file_name().to_str()?.to_string();
            let program = e.path().join(PROGRAM);
            (!name.starts_with('.') && program.is_file()).then_some((name, program))
        })
        .collect();
    found.sort_by(|a, b| tag_key(&b.0).cmp(&tag_key(&a.0)).then_with(|| b.0.cmp(&a.0)));
    found
}

/// Finds the worker: `FORMSHOT_CAD_WORKER`, then beside the running program, then the newest tag in the cache.
pub fn locate() -> Result<Located> {
    if let Some(raw) = std::env::var_os(WORKER_ENV).filter(|v| !v.is_empty()) {
        let path = PathBuf::from(&raw);
        if path.is_file() {
            return Ok(from_file(path, Origin::Env, None));
        }
        return Err(CadError::Missing(format!("{WORKER_ENV} names {}, which is not a file", path.display())));
    }
    let beside = std::env::current_exe().ok().and_then(|e| e.parent().map(|d| d.join(PROGRAM)));
    if let Some(p) = beside.as_ref().filter(|p| p.is_file()) {
        return Ok(from_file(p.clone(), Origin::App, None));
    }
    if let Some((tag, program)) = installed().into_iter().next() {
        return Ok(from_file(program, Origin::Cache, Some(tag)));
    }
    let cache = workers_dir().map(|d| d.display().to_string()).unwrap_or_else(|| "no user cache folder".into());
    Err(CadError::Missing(format!(
        "no {PROGRAM} in {WORKER_ENV}, beside the app or in {cache}; fetch it with ./formshot cad fetch or from the window"
    )))
}
