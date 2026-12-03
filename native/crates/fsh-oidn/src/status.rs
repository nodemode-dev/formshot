use crate::locate::{installed, locate, oidn_dir, Origin};
use crate::run::{snapshot, DevicePreference, PhysicalDevice};
use std::path::PathBuf;

/// Whether Open Image Denoise is here and what it offers.
#[derive(Clone, Debug)]
pub struct Status {
    /// A library file was found.
    pub found: bool,
    /// The library file (the loaded one once loaded).
    pub path: Option<PathBuf>,
    pub origin: Option<Origin>,
    /// Cache folder name of a cached install.
    pub tag: Option<String>,
    /// The library is loaded in this process.
    pub loaded: bool,
    /// The library's version, known once a device was made.
    pub version: Option<String>,
    /// The device in use, once made.
    pub device: Option<String>,
    /// Physical devices the library reports, once loaded.
    pub devices: Vec<PhysicalDevice>,
    pub preference: DevicePreference,
    /// Why a GPU was asked for and not used.
    pub note: Option<String>,
    /// Filter sets kept for reuse.
    pub filters: usize,
    /// `<cache>/formshot/oidn`.
    pub cache: PathBuf,
    /// Releases in the cache, newest first.
    pub installed: Vec<(String, PathBuf)>,
    /// Why it cannot be used, when it cannot.
    pub reason: Option<String>,
    pub code: Option<&'static str>,
}

/// Reports where the library is without loading it, or with `probe` loads it, makes the device and reports the
/// version and devices too.
pub fn status(probe: bool) -> Status {
    let snap = snapshot(probe);
    let located = snap.located.clone().map(Ok).unwrap_or_else(locate);
    let (found, path, origin, tag) = match &located {
        Ok(l) => (true, Some(l.path.clone()), Some(l.origin), l.tag.clone()),
        Err(_) => (false, None, None, None),
    };
    let failure = snap.error.clone().or_else(|| located.err());
    Status {
        found,
        path,
        origin,
        tag,
        loaded: snap.loaded,
        version: snap.version.map(|v| format!("{}.{}.{}", v / 10000, (v / 100) % 100, v % 100)),
        device: snap.device,
        devices: snap.physical,
        preference: snap.preference,
        note: snap.note,
        filters: snap.filters,
        cache: oidn_dir(),
        installed: installed(),
        reason: failure.as_ref().map(|e| e.to_string()),
        code: failure.as_ref().map(|e| e.code()),
    }
}
