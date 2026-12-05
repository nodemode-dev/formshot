//! Bundles (contract C): a project and every file it references from outside, packed into one archive with
//! deterministic bytes, named by its SHA-256, and unpacked into a size-limited cache on a worker.

use crate::{FarmError, Result};
use std::path::{Path, PathBuf};

/// Default cache limit in MiB (`FORMSHOT_FARM_CACHE_MB` overrides it).
pub const CACHE_MB: u64 = 4096;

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
    let _ = (project, out_dir);
    Err(FarmError::Unsupported("bundle::pack"))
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
        let _ = root;
        Cache { root: PathBuf::new(), limit_bytes: CACHE_MB << 20 }
    }

    /// The unpacked project of a bundle already in the cache (and marks it used).
    pub fn project(&self, hash: &str) -> Option<PathBuf> {
        let _ = hash;
        None
    }

    /// Checks a received bundle file against its hash and unpacks it; answers the project's path.
    /// Refuses members outside the bundle's flat layout, absolute or `..` paths, links, and sizes past the limits.
    pub fn unpack(&self, hash: &str, file: &Path) -> Result<PathBuf> {
        let _ = (hash, file);
        Err(FarmError::Unsupported("bundle::Cache::unpack"))
    }

    /// Drops least recently used bundles until the cache fits its limit, keeping `keep`.
    pub fn trim(&self, keep: &[&str]) -> Result<()> {
        let _ = keep;
        Err(FarmError::Unsupported("bundle::Cache::trim"))
    }
}
