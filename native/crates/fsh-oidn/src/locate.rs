use crate::error::{OidnError, Result};
use std::path::{Path, PathBuf};

/// Environment variable naming the library file, or a folder holding it.
pub const ENV_LIBRARY: &str = "FORMSHOT_OIDN";

/// File name of the main library on this platform.
pub const LIBRARY: &str = if cfg!(target_os = "windows") {
    "OpenImageDenoise.dll"
} else if cfg!(target_os = "macos") {
    "libOpenImageDenoise.2.dylib"
} else {
    "libOpenImageDenoise.so.2"
};

/// Where a library was found.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Origin {
    Env,
    App,
    Cache,
}

impl Origin {
    /// Wire name.
    pub fn as_str(self) -> &'static str {
        match self {
            Origin::Env => "env",
            Origin::App => "app",
            Origin::Cache => "cache",
        }
    }
}

/// A library file and how it was found; `tag` is the cache folder's name for a cached install.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Located {
    pub path: PathBuf,
    pub origin: Origin,
    pub tag: Option<String>,
}

/// The user cache root: `FORMSHOT_CACHE`, else the platform's cache folder (the CAD worker's rules).
pub fn cache_dir() -> PathBuf {
    if let Some(v) = env_path("FORMSHOT_CACHE") {
        return v;
    }
    let home = env_path("HOME").or_else(|| env_path("USERPROFILE")).unwrap_or_else(|| PathBuf::from("."));
    if cfg!(target_os = "macos") {
        return home.join("Library").join("Caches");
    }
    if cfg!(target_os = "windows") {
        return env_path("LOCALAPPDATA").unwrap_or_else(|| home.join("AppData").join("Local"));
    }
    match env_path("XDG_CACHE_HOME") {
        Some(x) if x.is_absolute() => x,
        _ => home.join(".cache"),
    }
}

/// `<cache>/formshot/oidn`, where the service and `./formshot oidn` install a release in one folder per tag.
pub fn oidn_dir() -> PathBuf {
    cache_dir().join("formshot").join("oidn")
}

fn env_path(key: &str) -> Option<PathBuf> {
    std::env::var_os(key).filter(|v| !v.is_empty()).map(PathBuf::from)
}

fn in_folder(dir: &Path) -> Vec<PathBuf> {
    [dir.join(LIBRARY), dir.join("lib").join(LIBRARY), dir.join("bin").join(LIBRARY)].into()
}

fn version_key(tag: &str) -> Vec<u64> {
    tag.split(|c: char| !c.is_ascii_digit()).filter(|s| !s.is_empty()).filter_map(|s| s.parse().ok()).collect()
}

/// Installed releases in the cache, newest first: `(tag, library path)`.
pub fn installed() -> Vec<(String, PathBuf)> {
    let Ok(entries) = std::fs::read_dir(oidn_dir()) else { return Vec::new() };
    let mut out: Vec<(String, PathBuf)> = entries
        .flatten()
        .filter_map(|e| {
            let name = e.file_name().to_string_lossy().into_owned();
            if name.starts_with('.') || !e.path().is_dir() {
                return None;
            }
            in_folder(&e.path()).into_iter().find(|p| p.is_file()).map(|p| (name, p))
        })
        .collect();
    out.sort_by(|a, b| version_key(&b.0).cmp(&version_key(&a.0)).then_with(|| b.0.cmp(&a.0)));
    out
}

fn beside_app() -> Vec<PathBuf> {
    let Some(dir) = std::env::current_exe().ok().and_then(|p| p.parent().map(Path::to_path_buf)) else { return Vec::new() };
    let mut out = vec![dir.join(LIBRARY), dir.join("lib").join(LIBRARY)];
    if let Some(up) = dir.parent() {
        out.push(up.join("lib").join(LIBRARY));
        out.push(up.join("Frameworks").join(LIBRARY));
    }
    out
}

/// Finds the library without loading it: `FORMSHOT_OIDN` alone when it is set, else beside the program, else the
/// newest release in the cache.
pub fn locate() -> Result<Located> {
    if let Some(v) = env_path(ENV_LIBRARY) {
        let candidates = if v.is_dir() { in_folder(&v) } else { vec![v] };
        return match candidates.iter().find(|p| p.is_file()) {
            Some(p) => Ok(Located { path: p.clone(), origin: Origin::Env, tag: None }),
            None => Err(OidnError::Missing { searched: candidates }),
        };
    }
    let mut searched = beside_app();
    if let Some(p) = searched.iter().find(|p| p.is_file()) {
        return Ok(Located { path: p.clone(), origin: Origin::App, tag: None });
    }
    if let Some((tag, path)) = installed().into_iter().next() {
        return Ok(Located { path, origin: Origin::Cache, tag: Some(tag) });
    }
    searched.push(oidn_dir().join("<tag>").join(LIBRARY));
    Err(OidnError::Missing { searched })
}
