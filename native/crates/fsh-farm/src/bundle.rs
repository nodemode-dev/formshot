//! Bundles (contract C): a project and every file it references from outside, packed into one archive with
//! deterministic bytes, named by its SHA-256, and unpacked into a size-limited cache on a worker.

mod archive;
mod cache;
mod ocio;
mod pack;
mod refs;

use crate::Result;
use std::path::{Path, PathBuf};

/// Default cache limit in MiB (`FORMSHOT_FARM_CACHE_MB` overrides it).
pub const CACHE_MB: u64 = 4096;
/// File extension of a packed bundle (`<hash>.fshbundle`).
pub const EXTENSION: &str = "fshbundle";
/// The project's member in a bundle and its file name in an unpacked one.
pub const PROJECT_MEMBER: &str = archive::PROJECT_MEMBER;
/// Largest bundle file in bytes.
pub const MAX_BUNDLE_BYTES: u64 = archive::MAX_BYTES;

/// A packed bundle on disk.
#[derive(Clone, Debug, PartialEq)]
pub struct Bundle {
    /// Lowercase hex SHA-256 of the file's bytes.
    pub hash: String,
    pub path: PathBuf,
    pub size: u64,
    /// Outside files that were referenced but missing, as the project named them (the jobs still render, with the fallback).
    pub missing: Vec<String>,
}

/// Packs a saved project (`.fshot`) with the outside files it references into `<out_dir>/<hash>.fshbundle`.
/// The same inputs give the same bytes.
pub fn pack(project: &Path, out_dir: &Path) -> Result<Bundle> {
    let base = project.parent().filter(|p| !p.as_os_str().is_empty()).unwrap_or(Path::new("."));
    pack::pack(project, base, out_dir)
}

/// `pack` for a project saved away from its document's folder (a temporary copy of the open document): relative
/// texture paths start at `base`, the folder the document was opened from, instead of the project file's own folder.
pub fn pack_from(project: &Path, base: &Path, out_dir: &Path) -> Result<Bundle> {
    pack::pack(project, base, out_dir)
}

/// The worker's bundle cache: `<root>/<hash>/` per bundle, least recently used dropped past the limit.
#[derive(Clone, Debug)]
pub struct Cache {
    pub root: PathBuf,
    pub limit_bytes: u64,
}

impl Cache {
    /// `--cache DIR`, else the system cache folder's `formshot/farm`; the limit from `FORMSHOT_FARM_CACHE_MB`.
    pub fn new(root: Option<PathBuf>) -> Cache {
        Cache { root: root.unwrap_or_else(cache::default_root), limit_bytes: cache::limit_from_env() }
    }

    /// The unpacked project of a bundle already in the cache (and marks it used).
    pub fn project(&self, hash: &str) -> Option<PathBuf> {
        cache::project(&self.root, hash)
    }

    /// Checks a received bundle file against its hash and unpacks it; answers the project's path.
    /// Refuses members outside the bundle's flat layout, absolute or `..` paths, links, and sizes past the limits.
    pub fn unpack(&self, hash: &str, file: &Path) -> Result<PathBuf> {
        cache::unpack(&self.root, self.limit_bytes, hash, file)
    }

    /// Drops least recently used bundles until the cache fits its limit, keeping `keep`.
    pub fn trim(&self, keep: &[&str]) -> Result<()> {
        cache::trim(&self.root, self.limit_bytes, keep)
    }
}
