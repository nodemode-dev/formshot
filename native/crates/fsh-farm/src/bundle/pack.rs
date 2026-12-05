use super::archive::{self, bad, io_at, Member, Source, FILES_PREFIX, MAX_BYTES, PROJECT_MEMBER};
use super::ocio;
use super::refs::{self, Kind};
use super::Bundle;
use crate::Result;
use fsh_format::zip::{ZipArchive, ZipWriter};
use serde_json::Value;
use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

const MAX_OCIO_BYTES: u64 = 16 << 20;
static PART: AtomicU64 = AtomicU64::new(0);

struct Packer<'a> {
    base: &'a Path,
    cwd: Option<PathBuf>,
    files: BTreeMap<String, Member>,
    by_path: HashMap<PathBuf, String>,
    missing: BTreeSet<String>,
}

impl Packer<'_> {
    fn add_file(&mut self, path: &Path, ext: &str) -> Result<String> {
        if let Some(name) = self.by_path.get(path) {
            return Ok(name.clone());
        }
        let (sha, size) = archive::sha_file(path)?;
        let name = archive::file_name(&sha, ext);
        self.files
            .entry(format!("{FILES_PREFIX}{name}"))
            .or_insert_with(|| Member { name: format!("{FILES_PREFIX}{name}"), size, sha, source: Source::File(path.to_path_buf()) });
        self.by_path.insert(path.to_path_buf(), name.clone());
        Ok(name)
    }

    fn add_bytes(&mut self, bytes: Vec<u8>, ext: &str) -> String {
        let sha = archive::sha_bytes(&bytes);
        let name = archive::file_name(&sha, ext);
        let member = format!("{FILES_PREFIX}{name}");
        self.files.entry(member.clone()).or_insert(Member { name: member, size: bytes.len() as u64, sha, source: Source::Bytes(bytes) });
        name
    }

    fn carry(&mut self, kind: Kind, reference: &str) -> Result<Option<String>> {
        let Some(path) = refs::locate(kind, reference, self.base, self.cwd.as_deref()) else { return Ok(None) };
        if kind != Kind::Ocio {
            return self.add_file(&path, &refs::extension(reference)).map(Some);
        }
        let meta = std::fs::metadata(&path).map_err(|e| io_at(&path, e))?;
        if meta.len() > MAX_OCIO_BYTES {
            return Err(bad(format!("the OpenColorIO config {} is larger than 16 MiB", path.display())));
        }
        let text = std::fs::read_to_string(&path).map_err(|e| io_at(&path, e))?;
        let dir = path.parent().map(Path::to_path_buf).unwrap_or_default();
        let carried = ocio::carry(&text, &dir, &mut |lut| self.add_file(lut, &refs::extension(&lut.to_string_lossy())))?;
        for src in carried.missing {
            self.missing.insert(format!("{reference}: {src}"));
        }
        Ok(Some(self.add_bytes(carried.text.into_bytes(), "ocio")))
    }
}

fn rebuild(zip: &ZipArchive<'_>, scene: &[u8]) -> Result<Vec<u8>> {
    let mut z = ZipWriter::new();
    for e in zip.entries() {
        let data = if e.name == fsh_format::SCENE_MEMBER { scene } else { zip.data(e) };
        z.add(&e.name, data).map_err(|x| bad(format!("the project cannot be written again: {x}")))?;
    }
    z.finish().map_err(|x| bad(format!("the project cannot be written again: {x}")))
}

pub(super) fn pack(project: &Path, base: &Path, out_dir: &Path) -> Result<Bundle> {
    let meta = std::fs::metadata(project).map_err(|e| io_at(project, e))?;
    if !meta.is_file() || meta.len() > fsh_format::zip::MAX_BYTES {
        return Err(bad(format!("{} is not a project file of at most 4 GiB", project.display())));
    }
    let bytes = std::fs::read(project).map_err(|e| io_at(project, e))?;
    let zip = ZipArchive::parse(&bytes).map_err(|e| bad(format!("{}: {e}", project.display())))?;
    let scene_bytes = zip
        .read(fsh_format::SCENE_MEMBER)
        .ok_or_else(|| bad(format!("{} has no {}", project.display(), fsh_format::SCENE_MEMBER)))?;
    let mut scene: Value =
        serde_json::from_slice(scene_bytes).map_err(|e| bad(format!("{}: scene.json is not JSON ({e})", project.display())))?;
    let mut p = Packer { base, cwd: std::env::current_dir().ok(), files: BTreeMap::new(), by_path: HashMap::new(), missing: BTreeSet::new() };
    let mut seen: HashMap<(Kind, String), Option<String>> = HashMap::new();
    let mut failure = None;
    let mut changed = false;
    refs::visit(&mut scene, &mut |kind, s| {
        if failure.is_some() || !refs::is_outside(s) {
            return;
        }
        let key = (kind, s.clone());
        let name = match seen.get(&key) {
            Some(n) => n.clone(),
            None => match p.carry(kind, s) {
                Ok(n) => {
                    seen.insert(key, n.clone());
                    n
                }
                Err(e) => {
                    failure = Some(e);
                    return;
                }
            },
        };
        match name {
            Some(n) => {
                *s = format!("{FILES_PREFIX}{n}");
                changed = true;
            }
            None => {
                p.missing.insert(s.clone());
            }
        }
    });
    if let Some(e) = failure {
        return Err(e);
    }
    let project_bytes = if changed { rebuild(&zip, fsh_format::json::to_canonical(&scene, true).as_bytes())? } else { bytes.clone() };
    drop(zip);
    drop(bytes);
    fsh_format::load_bytes(&project_bytes).map_err(|e| bad(format!("the bundled project does not load: {e}")))?;
    let mut members = vec![Member {
        name: PROJECT_MEMBER.to_string(),
        size: project_bytes.len() as u64,
        sha: archive::sha_bytes(&project_bytes),
        source: Source::Bytes(project_bytes),
    }];
    members.extend(p.files.into_values());
    let index: Vec<(&str, u64)> = members.iter().map(|m| (m.name.as_str(), m.size)).collect();
    let total = archive::header_len(&index) + index.iter().map(|(_, s)| s).sum::<u64>();
    if total > MAX_BYTES || members.len() > archive::MAX_MEMBERS {
        return Err(bad(format!("the bundle would hold {total} bytes in {} members, more than 4 GiB or 65535 members", members.len())));
    }
    std::fs::create_dir_all(out_dir).map_err(|e| io_at(out_dir, e))?;
    let part = out_dir.join(format!(".{}-{}.fshbundle.part", std::process::id(), PART.fetch_add(1, Ordering::Relaxed)));
    let written = archive::write(&part, &members);
    let (sha, size) = match written {
        Ok(v) => v,
        Err(e) => {
            let _ = std::fs::remove_file(&part);
            return Err(e);
        }
    };
    let hash = archive::hex(&sha);
    let path = out_dir.join(format!("{hash}.{}", super::EXTENSION));
    if let Err(e) = std::fs::rename(&part, &path) {
        let _ = std::fs::remove_file(&part);
        return Err(io_at(&path, e));
    }
    Ok(Bundle { hash, path, size, missing: p.missing.into_iter().collect() })
}
