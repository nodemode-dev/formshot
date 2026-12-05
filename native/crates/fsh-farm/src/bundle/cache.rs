use super::archive::{self, bad, io_at, Reader, FILES_PREFIX, MAX_BYTES, PROJECT_MEMBER};
use super::refs;
use crate::Result;
use fsh_format::zip::{ZipArchive, ZipWriter};
use serde_json::Value;
use std::collections::BTreeSet;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Mutex;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

const STAMP: &str = ".used";
const UNPACKING: &str = ".unpack-";
const STALE: Duration = Duration::from_secs(3600);
static TMP: AtomicU64 = AtomicU64::new(0);
static LAST_USE: Mutex<u128> = Mutex::new(0);

pub(super) fn default_root() -> PathBuf {
    let env = |k: &str| std::env::var_os(k).filter(|v| !v.is_empty()).map(PathBuf::from);
    let home = env("HOME").or_else(|| env("USERPROFILE"));
    let cache = env("FORMSHOT_CACHE").or_else(|| {
        if cfg!(windows) {
            env("LOCALAPPDATA").or_else(|| home.map(|h| h.join("AppData").join("Local")))
        } else if cfg!(target_os = "macos") {
            home.map(|h| h.join("Library").join("Caches"))
        } else {
            env("XDG_CACHE_HOME").filter(|p| p.is_absolute()).or_else(|| home.map(|h| h.join(".cache")))
        }
    });
    cache.unwrap_or_else(std::env::temp_dir).join("formshot").join("farm")
}

pub(super) fn limit_from_env() -> u64 {
    let mb = std::env::var("FORMSHOT_FARM_CACHE_MB").ok().and_then(|v| v.trim().parse::<u64>().ok()).filter(|v| *v > 0);
    mb.unwrap_or(super::CACHE_MB).saturating_mul(1 << 20)
}

pub(super) fn check_hash(hash: &str) -> Result<()> {
    if archive::is_lower_hex(hash, 64) {
        Ok(())
    } else {
        Err(bad(format!("{hash:?} is not a bundle hash (64 lowercase hexadecimal digits)")))
    }
}

fn is_real_dir(p: &Path) -> bool {
    std::fs::symlink_metadata(p).is_ok_and(|m| m.is_dir())
}

fn is_real_file(p: &Path) -> bool {
    std::fs::symlink_metadata(p).is_ok_and(|m| m.is_file())
}

pub(super) fn touch(dir: &Path) {
    let now = SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |d| d.as_nanos());
    let stamp = {
        let mut last = LAST_USE.lock().unwrap_or_else(|e| e.into_inner());
        *last = (*last + 1).max(now);
        *last
    };
    let tmp = dir.join(format!("{STAMP}.{}-{}", std::process::id(), TMP.fetch_add(1, Ordering::Relaxed)));
    if std::fs::write(&tmp, format!("{stamp}\n")).is_ok() && std::fs::rename(&tmp, dir.join(STAMP)).is_err() {
        let _ = std::fs::remove_file(&tmp);
    }
}

fn last_use(dir: &Path) -> u128 {
    std::fs::read_to_string(dir.join(STAMP)).ok().and_then(|s| s.trim().parse().ok()).unwrap_or(0)
}

pub(super) fn project(root: &Path, hash: &str) -> Option<PathBuf> {
    check_hash(hash).ok()?;
    let dir = root.join(hash);
    let project = dir.join(PROJECT_MEMBER);
    if !is_real_dir(&dir) || !is_real_file(&project) {
        return None;
    }
    touch(&dir);
    Some(project)
}

fn absolute(p: &Path) -> PathBuf {
    std::path::absolute(p).unwrap_or_else(|_| p.to_path_buf())
}

/// Points the project's `files/...` references at the unpacked files by absolute path, since the engine opens
/// environment pictures, OpenColorIO configs and CAD sources as written rather than from the project's folder.
fn localise(bytes: Vec<u8>, dir: &Path, members: &BTreeSet<String>) -> Result<Vec<u8>> {
    let zip = ZipArchive::parse(&bytes).map_err(|e| bad(format!("the bundled project is damaged: {e}")))?;
    let scene_bytes = zip.read(fsh_format::SCENE_MEMBER).ok_or_else(|| bad("the bundled project has no scene.json"))?;
    let mut scene: Value = serde_json::from_slice(scene_bytes).map_err(|e| bad(format!("the bundled scene.json is not JSON ({e})")))?;
    let mut changed = false;
    refs::visit(&mut scene, &mut |_, s| {
        if members.contains(s.as_str()) {
            if let Some(name) = s.strip_prefix(FILES_PREFIX) {
                *s = dir.join("files").join(name).to_string_lossy().into_owned();
                changed = true;
            }
        }
    });
    if !changed {
        drop(zip);
        return Ok(bytes);
    }
    let scene = fsh_format::json::to_canonical(&scene, true);
    let mut z = ZipWriter::new();
    for e in zip.entries() {
        let data = if e.name == fsh_format::SCENE_MEMBER { scene.as_bytes() } else { zip.data(e) };
        z.add(&e.name, data).map_err(|x| bad(format!("the bundled project cannot be written again: {x}")))?;
    }
    z.finish().map_err(|x| bad(format!("the bundled project cannot be written again: {x}")))
}

fn unpack_into(tmp: &Path, file: &Path, file_len: u64, hash: &str, limit: u64, final_dir: &Path) -> Result<()> {
    let mut r = Reader::open(file)?;
    let entries = r.index(file_len, limit.min(MAX_BYTES))?;
    let files = tmp.join("files");
    std::fs::create_dir(&files).map_err(|e| io_at(&files, e))?;
    for e in &entries {
        r.member(e, &tmp.join(&e.name))?;
    }
    let sha = r.finish()?;
    if archive::hex(&sha) != hash {
        return Err(bad(format!("the bundle's SHA-256 is {}, not {hash}", archive::hex(&sha))));
    }
    let members: BTreeSet<String> = entries.iter().map(|e| e.name.clone()).filter(|n| n != PROJECT_MEMBER).collect();
    let project = tmp.join(PROJECT_MEMBER);
    let bytes = std::fs::read(&project).map_err(|e| io_at(&project, e))?;
    let bytes = localise(bytes, final_dir, &members)?;
    fsh_format::load_bytes(&bytes).map_err(|e| bad(format!("the bundled project does not load: {e}")))?;
    std::fs::remove_file(&project).map_err(|e| io_at(&project, e))?;
    std::fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&project)
        .and_then(|mut f| std::io::Write::write_all(&mut f, &bytes).and_then(|_| f.sync_all()))
        .map_err(|e| io_at(&project, e))
}

fn make_root(root: &Path) -> Result<()> {
    let mut b = std::fs::DirBuilder::new();
    b.recursive(true);
    #[cfg(unix)]
    std::os::unix::fs::DirBuilderExt::mode(&mut b, 0o700);
    b.create(root).map_err(|e| io_at(root, e))
}

pub(super) fn unpack(root: &Path, limit: u64, hash: &str, file: &Path) -> Result<PathBuf> {
    check_hash(hash)?;
    if let Some(p) = project(root, hash) {
        return Ok(p);
    }
    let meta = std::fs::symlink_metadata(file).map_err(|e| io_at(file, e))?;
    if !meta.is_file() {
        return Err(bad(format!("{} is a link or not a plain file", file.display())));
    }
    if meta.len() > MAX_BYTES {
        return Err(bad(format!("the bundle is {} bytes, more than the 4 GiB a bundle may hold", meta.len())));
    }
    make_root(root)?;
    let final_dir = absolute(&root.join(hash));
    if std::fs::symlink_metadata(&final_dir).is_ok() {
        return project(root, hash)
            .ok_or_else(|| bad(format!("{} is in the way: a link, a file or a folder without a project", final_dir.display())));
    }
    let tmp = root.join(format!("{UNPACKING}{}-{}-{}", &hash[..16], std::process::id(), TMP.fetch_add(1, Ordering::Relaxed)));
    std::fs::create_dir(&tmp).map_err(|e| io_at(&tmp, e))?;
    if let Err(e) = unpack_into(&tmp, file, meta.len(), hash, limit, &final_dir) {
        let _ = std::fs::remove_dir_all(&tmp);
        return Err(e);
    }
    touch(&tmp);
    if std::fs::rename(&tmp, &final_dir).is_err() {
        let _ = std::fs::remove_dir_all(&tmp);
    }
    project(root, hash).ok_or_else(|| bad(format!("the bundle {hash} could not be put into the cache at {}", root.display())))
}

fn dir_size(dir: &Path) -> u64 {
    let mut total = 0;
    let mut stack = vec![dir.to_path_buf()];
    while let Some(d) = stack.pop() {
        let Ok(rd) = std::fs::read_dir(&d) else { continue };
        for e in rd.flatten() {
            let Ok(m) = std::fs::symlink_metadata(e.path()) else { continue };
            if m.is_dir() {
                stack.push(e.path());
            } else if m.is_file() {
                total += m.len();
            }
        }
    }
    total
}

pub(super) fn trim(root: &Path, limit: u64, keep: &[&str]) -> Result<()> {
    let rd = match std::fs::read_dir(root) {
        Ok(rd) => rd,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(()),
        Err(e) => return Err(io_at(root, e)),
    };
    let mut held = Vec::new();
    let mut total = 0u64;
    for e in rd.flatten() {
        let path = e.path();
        let name = e.file_name().to_string_lossy().into_owned();
        let Ok(m) = std::fs::symlink_metadata(&path) else { continue };
        if !m.is_dir() {
            continue;
        }
        if name.starts_with(UNPACKING) {
            if m.modified().ok().and_then(|t| t.elapsed().ok()).is_some_and(|age| age > STALE) {
                let _ = std::fs::remove_dir_all(&path);
            }
            continue;
        }
        if !archive::is_lower_hex(&name, 64) {
            continue;
        }
        let size = dir_size(&path);
        total += size;
        held.push((last_use(&path), name, path, size));
    }
    held.sort();
    for (_, name, path, size) in held {
        if total <= limit {
            break;
        }
        if keep.contains(&name.as_str()) {
            continue;
        }
        std::fs::remove_dir_all(&path).map_err(|e| io_at(&path, e))?;
        total -= size;
    }
    Ok(())
}
