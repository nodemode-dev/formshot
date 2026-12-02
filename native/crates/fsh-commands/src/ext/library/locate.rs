//! Where the library lives: the built-in presets, the user's own presets and state, the thumbnail cache.

use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

/// Environment variable naming the library root (the folder holding `materials/index.json`).
pub(crate) const LIBRARY_ENV: &str = "FORMSHOT_LIBRARY";
/// Environment variable replacing the platform's user data folder.
pub(crate) const USER_DATA_ENV: &str = "FORMSHOT_USER_DATA";
/// Environment variable replacing the platform's user cache folder (shared with the CAD worker cache).
pub(crate) const CACHE_ENV: &str = "FORMSHOT_CACHE";
const PRODUCT: &str = "FormShot";
const INDEX: &str = "index.json";

/// How the root was found.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Origin {
    Env,
    Bundle,
    Development,
}

impl Origin {
    pub(crate) fn as_str(self) -> &'static str {
        match self {
            Origin::Env => "env",
            Origin::Bundle => "bundle",
            Origin::Development => "development",
        }
    }
}

fn var(k: &str) -> Option<PathBuf> {
    std::env::var_os(k).filter(|v| !v.is_empty()).map(PathBuf::from)
}

fn home() -> Option<PathBuf> {
    var("HOME").or_else(|| var("USERPROFILE"))
}

fn has_index(root: &Path) -> bool {
    root.join("materials").join(INDEX).is_file()
}

/// Places the desktop bundle puts resources, relative to the running program (Tauri's resource folder on each
/// platform: `Contents/Resources` on macOS, beside the program on Windows, `lib/<product>` on Linux and AppImage).
fn bundle_places(exe_dir: &Path) -> Vec<PathBuf> {
    let mut places = vec![
        exe_dir.join("..").join("Resources").join("library"),
        exe_dir.join("library"),
        exe_dir.join("resources").join("library"),
        exe_dir.join("..").join("lib").join(PRODUCT).join("library"),
        exe_dir.join("..").join("lib").join(PRODUCT.to_lowercase()).join("library"),
    ];
    if let Some(appdir) = var("APPDIR") {
        places.push(appdir.join("usr").join("lib").join(PRODUCT).join("library"));
    }
    places.push(PathBuf::from("/usr/lib").join(PRODUCT).join("library"));
    places
}

/// The library root: `FORMSHOT_LIBRARY`, then the app's bundled resources, then `assets/library` in a folder above
/// the running program (development builds). The error names every place looked at.
pub(crate) fn root() -> Result<(PathBuf, Origin), String> {
    if let Some(p) = var(LIBRARY_ENV) {
        if has_index(&p) {
            return Ok((p, Origin::Env));
        }
        return Err(format!("{LIBRARY_ENV} names {}, which holds no materials/{INDEX}", p.display()));
    }
    let exe = std::env::current_exe().ok().map(|e| e.canonicalize().unwrap_or(e));
    let Some(dir) = exe.as_deref().and_then(Path::parent) else {
        return Err(format!("no material library: {LIBRARY_ENV} is not set and the running program's folder is unknown"));
    };
    if let Some(p) = bundle_places(dir).into_iter().find(|p| has_index(p)) {
        return Ok((p.canonicalize().unwrap_or(p), Origin::Bundle));
    }
    for up in dir.ancestors() {
        let p = up.join("assets").join("library");
        if has_index(&p) {
            return Ok((p, Origin::Development));
        }
    }
    Err(format!(
        "no material library: {LIBRARY_ENV} is not set, the app bundle holds none beside {} and no assets/library was found above it",
        dir.display()
    ))
}

/// The platform's user data folder (`FORMSHOT_USER_DATA` replaces it): `%APPDATA%` on Windows,
/// `~/Library/Application Support` on macOS, `$XDG_DATA_HOME` or `~/.local/share` elsewhere.
pub(crate) fn user_data_dir() -> Option<PathBuf> {
    if let Some(p) = var(USER_DATA_ENV) {
        return Some(p);
    }
    if cfg!(windows) {
        return var("APPDATA").or_else(|| home().map(|h| h.join("AppData").join("Roaming")));
    }
    if cfg!(target_os = "macos") {
        return home().map(|h| h.join("Library").join("Application Support"));
    }
    var("XDG_DATA_HOME").filter(|p| p.is_absolute()).or_else(|| home().map(|h| h.join(".local").join("share")))
}

/// The platform's user cache folder, by the same rules as the CAD worker cache (`FORMSHOT_CACHE` replaces it).
pub(crate) fn cache_dir() -> Option<PathBuf> {
    if let Some(p) = var(CACHE_ENV) {
        return Some(p);
    }
    if cfg!(windows) {
        return var("LOCALAPPDATA").or_else(|| home().map(|h| h.join("AppData").join("Local")));
    }
    if cfg!(target_os = "macos") {
        return home().map(|h| h.join("Library").join("Caches"));
    }
    var("XDG_CACHE_HOME").filter(|p| p.is_absolute()).or_else(|| home().map(|h| h.join(".cache")))
}

/// `<user data>/formshot/library`: the user's presets (`materials/<folder>/`) and `state.json`.
pub(crate) fn user_library() -> Option<PathBuf> {
    user_data_dir().map(|d| d.join("formshot").join("library"))
}

/// `<user cache>/formshot/library/thumbs`.
pub(crate) fn thumbs_dir() -> Option<PathBuf> {
    cache_dir().map(|d| d.join("formshot").join("library").join("thumbs"))
}

/// Writes a file through a temporary sibling and a rename, so readers never see half a file.
pub(crate) fn write_atomic(path: &Path, bytes: &[u8]) -> std::io::Result<()> {
    if let Some(dir) = path.parent() {
        std::fs::create_dir_all(dir)?;
    }
    let name = path.file_name().and_then(|n| n.to_str()).unwrap_or("file");
    static SERIAL: AtomicU64 = AtomicU64::new(0);
    let n = SERIAL.fetch_add(1, Ordering::Relaxed);
    let tmp = path.with_file_name(format!(".{name}.{}.{n}.tmp", std::process::id()));
    std::fs::write(&tmp, bytes)?;
    match std::fs::rename(&tmp, path) {
        Ok(()) => Ok(()),
        Err(e) => {
            let _ = std::fs::remove_file(&tmp);
            Err(e)
        }
    }
}
