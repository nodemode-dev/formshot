//! Where ffmpeg is: `FORMSHOT_FFMPEG`, the Form family's shared install folder, then the PATH.

use std::path::{Path, PathBuf};

/// The family build FormShot pins (formai-binaries release `ffmpeg-<RELEASE>`); the service downloads it.
pub(crate) const RELEASE: &str = "7.1.5-2";

/// The variable that names an ffmpeg program to use before any other.
pub(crate) const ENV: &str = "FORMSHOT_FFMPEG";

/// An ffmpeg program and how it was found.
#[derive(Clone, Debug)]
pub(crate) struct Found {
    pub path: PathBuf,
    pub source: &'static str,
    pub release: Option<String>,
}

/// The target triple the family names its builds by.
pub(crate) fn triple() -> &'static str {
    match (cfg!(target_arch = "aarch64"), cfg!(target_os = "macos"), cfg!(windows)) {
        (true, true, _) => "aarch64-apple-darwin",
        (false, true, _) => "x86_64-apple-darwin",
        (_, _, true) => "x86_64-pc-windows-msvc",
        _ => "x86_64-unknown-linux-gnu",
    }
}

fn exe(stem: &str) -> String {
    if cfg!(windows) {
        format!("{stem}.exe")
    } else {
        stem.to_string()
    }
}

fn env_dir(name: &str) -> Option<PathBuf> {
    std::env::var_os(name).filter(|v| !v.is_empty()).map(PathBuf::from)
}

/// The user data folder the Form apps share (`~/Library/Application Support`, `%LOCALAPPDATA%`, or
/// `$XDG_DATA_HOME`, else `~/.local/share`).
fn data_dir() -> Option<PathBuf> {
    let home = env_dir("HOME").or_else(|| env_dir("USERPROFILE"));
    if cfg!(target_os = "macos") {
        home.map(|h| h.join("Library").join("Application Support"))
    } else if cfg!(windows) {
        env_dir("LOCALAPPDATA").or_else(|| home.map(|h| h.join("AppData").join("Local")))
    } else {
        env_dir("XDG_DATA_HOME").or_else(|| home.map(|h| h.join(".local").join("share")))
    }
}

/// The family's install root, `<data>/formcut-binaries`, where every Form app puts the ffmpeg it downloads.
pub(crate) fn family_root() -> Option<PathBuf> {
    data_dir().map(|d| d.join("formcut-binaries"))
}

/// The folder the pinned release installs into.
pub(crate) fn family_folder() -> Option<PathBuf> {
    family_root().map(|r| r.join(format!("ffmpeg-{RELEASE}")))
}

fn family_program(folder: &Path) -> PathBuf {
    folder.join(exe(&format!("ffmpeg-{}", triple())))
}

/// Installed family builds, the pinned release first, then the others newest name first.
fn family() -> Vec<(String, PathBuf)> {
    let Some(root) = family_root() else { return Vec::new() };
    let mut others: Vec<(String, PathBuf)> = std::fs::read_dir(&root)
        .into_iter()
        .flatten()
        .flatten()
        .filter_map(|e| {
            let name = e.file_name().to_str()?.to_string();
            let release = name.strip_prefix("ffmpeg-")?.to_string();
            let program = family_program(&e.path());
            (release != RELEASE && program.is_file()).then_some((release, program))
        })
        .collect();
    others.sort_by(|a, b| b.0.cmp(&a.0));
    let pinned = family_folder().map(|f| family_program(&f)).filter(|p| p.is_file()).map(|p| (RELEASE.to_string(), p));
    pinned.into_iter().chain(others).collect()
}

fn on_path() -> Option<PathBuf> {
    let paths = std::env::var_os("PATH")?;
    std::env::split_paths(&paths).map(|d| d.join(exe("ffmpeg"))).find(|p| p.is_file())
}

/// The ffmpeg to run, and notes on places that were looked at and passed over.
pub(crate) fn find() -> (Option<Found>, Vec<String>) {
    let mut notes = Vec::new();
    if let Some(p) = env_dir(ENV) {
        if p.is_file() {
            return (Some(Found { path: p, source: "FORMSHOT_FFMPEG", release: None }), notes);
        }
        notes.push(format!("{ENV} names {}, which is not a file; looking further", p.display()));
    }
    if let Some((release, path)) = family().into_iter().next() {
        return (Some(Found { path, source: "family", release: Some(release) }), notes);
    }
    (on_path().map(|path| Found { path, source: "PATH", release: None }), notes)
}
