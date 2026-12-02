//! The built-in library (index plus preset files, checked against each other) and the user's own presets.

use super::locate::{self, Origin};
use super::preset::{self, Preset, CATEGORIES};
use super::sha256;
use serde_json::Value;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};
use std::time::SystemTime;

const INDEX_FORMAT: &str = "formshot-material-index";
/// Id prefix of the user's own presets.
pub(crate) const USER_PREFIX: &str = "user/";

/// The built-in presets in index order, with what was wrong with the library.
#[derive(Debug)]
pub(crate) struct Library {
    pub root: PathBuf,
    pub origin: Origin,
    pub presets: Vec<Preset>,
    pub warnings: Vec<String>,
    stamp: Option<SystemTime>,
}

fn index_stamp(root: &Path) -> Option<SystemTime> {
    std::fs::metadata(root.join("materials").join("index.json")).and_then(|m| m.modified()).ok()
}

fn load(root: PathBuf, origin: Origin) -> Library {
    let stamp = index_stamp(&root);
    let mut lib = Library { root, origin, presets: Vec::new(), warnings: Vec::new(), stamp };
    let materials = lib.root.join("materials");
    let index: Value = match std::fs::read(materials.join("index.json")).map_err(|e| e.to_string()).and_then(|b| serde_json::from_slice(&b).map_err(|e| e.to_string())) {
        Ok(v) => v,
        Err(e) => {
            lib.warnings.push(format!("the library index {} could not be read: {e}", materials.join("index.json").display()));
            return lib;
        }
    };
    if index.get("format").and_then(Value::as_str) != Some(INDEX_FORMAT) || index.get("version").and_then(Value::as_u64) != Some(1) {
        lib.warnings.push(format!("the library index is not a {INDEX_FORMAT} of version 1"));
        return lib;
    }
    let listed = index.get("presets").and_then(Value::as_array).cloned().unwrap_or_default();
    for e in &listed {
        let id = e.get("id").and_then(Value::as_str).unwrap_or("");
        let file = e.get("file").and_then(Value::as_str).unwrap_or("");
        let want = e.get("sha256").and_then(Value::as_str).unwrap_or("");
        let folder = file.split('/').next().unwrap_or("");
        if id.is_empty() || file.is_empty() || file.contains("..") || format!("{id}.json") != file {
            lib.warnings.push(format!("index entry {id:?}: its file {file:?} does not match its id"));
            continue;
        }
        let path = materials.join(file);
        let bytes = match std::fs::read(&path) {
            Ok(b) => b,
            Err(_) => {
                lib.warnings.push(format!("preset {id}: its file {file} is missing"));
                continue;
            }
        };
        let got = sha256::hex(&bytes);
        if !want.eq_ignore_ascii_case(&got) {
            lib.warnings.push(format!("preset {id}: the file's SHA-256 {got} differs from the index ({want})"));
        }
        match preset::parse(&bytes, id, folder, path, false) {
            Ok(p) => {
                let indexed = [("name", p.name.as_str()), ("category", p.category), ("type", p.type_id.as_str())];
                for (k, v) in indexed {
                    if e.get(k).and_then(Value::as_str) != Some(v) {
                        lib.warnings.push(format!("preset {id}: the index gives a different {k}"));
                    }
                }
                lib.presets.push(p);
            }
            Err(msg) => lib.warnings.push(msg),
        }
    }
    for (_, folder) in CATEGORIES {
        let Ok(entries) = std::fs::read_dir(materials.join(folder)) else { continue };
        let mut unlisted: Vec<String> = entries
            .flatten()
            .filter_map(|e| e.file_name().to_str().and_then(|n| n.strip_suffix(".json")).map(|s| format!("{folder}/{s}")))
            .filter(|id| !listed.iter().any(|e| e.get("id").and_then(Value::as_str) == Some(id.as_str())))
            .collect();
        unlisted.sort();
        for id in unlisted {
            lib.warnings.push(format!("preset {id}: its file is not in the index, so it is not offered"));
        }
    }
    if let Some(n) = index.get("count").and_then(Value::as_u64) {
        if n as usize != listed.len() {
            lib.warnings.push(format!("the index says {n} presets but lists {}", listed.len()));
        }
    }
    lib
}

/// The built-in library, read once and again whenever its root or its index changes.
pub(crate) fn library() -> Result<Arc<Library>, String> {
    static CACHE: Mutex<Option<Arc<Library>>> = Mutex::new(None);
    let (root, origin) = locate::root()?;
    let mut cache = CACHE.lock().unwrap_or_else(|p| p.into_inner());
    if let Some(lib) = cache.as_ref() {
        if lib.root == root && lib.stamp == index_stamp(&root) {
            return Ok(Arc::clone(lib));
        }
    }
    let lib = Arc::new(load(root, origin));
    *cache = Some(Arc::clone(&lib));
    Ok(lib)
}

/// `<user data>/formshot/library/materials`.
pub(crate) fn user_materials() -> Option<PathBuf> {
    locate::user_library().map(|d| d.join("materials"))
}

/// The user's own presets (`user/<slug>`), category order then name, with problems found while reading them.
pub(crate) fn user_presets() -> (Vec<Preset>, Vec<String>) {
    let mut out = Vec::new();
    let mut warnings = Vec::new();
    let Some(root) = user_materials() else { return (out, warnings) };
    for (_, folder) in CATEGORIES {
        let Ok(entries) = std::fs::read_dir(root.join(folder)) else { continue };
        for e in entries.flatten() {
            let path = e.path();
            let Some(slug) = path.file_name().and_then(|n| n.to_str()).and_then(|n| n.strip_suffix(".json")) else { continue };
            if slug.starts_with('.') {
                continue;
            }
            let id = format!("{USER_PREFIX}{slug}");
            match std::fs::read(&path).map_err(|e| format!("preset {id}: {e}")).and_then(|b| preset::parse(&b, &id, folder, path.clone(), true)) {
                Ok(p) => out.push(p),
                Err(m) => warnings.push(m),
            }
        }
    }
    out.sort_by(|a, b| a.order.cmp(&b.order).then_with(|| a.name.cmp(&b.name)).then_with(|| a.id.cmp(&b.id)));
    (out, warnings)
}

/// The built-in library, every preset and every warning, as `all` answers them.
pub(crate) type Everything = (Arc<Library>, Vec<Preset>, Vec<String>);

/// Every preset (built-ins in index order, the user's after the built-ins of their category) and all warnings.
pub(crate) fn all() -> Result<Everything, String> {
    let lib = library()?;
    let (user, user_warnings) = user_presets();
    let mut presets: Vec<Preset> = Vec::with_capacity(lib.presets.len() + user.len());
    for (i, _) in CATEGORIES.iter().enumerate() {
        presets.extend(lib.presets.iter().filter(|p| p.order == i).cloned());
        presets.extend(user.iter().filter(|p| p.order == i).cloned());
    }
    let mut warnings = lib.warnings.clone();
    warnings.extend(user_warnings);
    Ok((lib, presets, warnings))
}

/// One preset by id, read fresh from its file (so a corrupted file is reported, not served from memory).
pub(crate) fn find(id: &str) -> Result<Preset, String> {
    let id = id.trim();
    if let Some(slug) = id.strip_prefix(USER_PREFIX) {
        let (user, warnings) = user_presets();
        if let Some(p) = user.into_iter().find(|p| p.id == id) {
            return Ok(p);
        }
        if let Some(w) = warnings.into_iter().find(|w| w.starts_with(&format!("preset {id}:"))) {
            return Err(w);
        }
        return Err(format!("no user preset \"{slug}\""));
    }
    let lib = library()?;
    let Some(p) = lib.presets.iter().find(|p| p.id == id) else {
        let said: Vec<&str> = lib.warnings.iter().filter(|w| w.starts_with(&format!("preset {id}:"))).map(String::as_str).collect();
        if !said.is_empty() {
            return Err(said.join("; "));
        }
        return Err(format!("no preset \"{id}\" in the library"));
    };
    let bytes = std::fs::read(&p.file).map_err(|_| format!("preset {id}: its file {} is missing", p.file.display()))?;
    preset::parse(&bytes, id, p.folder, p.file.clone(), false)
}
