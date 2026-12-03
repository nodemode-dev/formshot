use crate::engine::State;
use fsh_format::{texture_member, EMBED_SCHEME, MAX_EMBED_TEXTURE_BYTES};
use fsh_io::{RawScene, Watch, EMBEDDED_PREFIX};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::path::Path;

/// Image bytes an import brings into the project, and what happened to each texture the file names.
#[derive(Default)]
pub(crate) struct Embeds {
    pub members: BTreeMap<String, Vec<u8>>,
    pub embedded: Vec<Value>,
    pub referenced: Vec<Value>,
    pub missing: Vec<Value>,
    pub skipped: Vec<Value>,
    pub warnings: Vec<String>,
}

impl Embeds {
    pub(crate) fn json(&self) -> Value {
        json!({
            "embedded": self.embedded,
            "referenced": self.referenced,
            "missing": self.missing,
            "skipped": self.skipped,
            "members": self.members.len(),
            "bytes": self.members.values().map(Vec::len).sum::<usize>(),
        })
    }
}

/// Adds the members to the project kept beside the document; true when any was new.
pub(crate) fn keep(st: &mut State, members: &mut BTreeMap<String, Vec<u8>>) -> bool {
    let mut added = false;
    for (name, bytes) in std::mem::take(members) {
        if let std::collections::btree_map::Entry::Vacant(v) = st.kept.textures.entry(name) {
            v.insert(bytes);
            added = true;
        }
    }
    added
}

/// Hands newly kept textures to the crash journal and writes a snapshot that carries them, so a recovered session
/// holds every member its replayed commands name (recovery gathers textures from origins and snapshots).
pub(crate) fn journal_textures(st: &mut State) {
    if st.editor.history().group_depth() > 0 {
        return;
    }
    if let Some(s) = st.journal.as_mut().and_then(|j| j.session.as_mut()) {
        s.set_textures(&st.kept.textures);
        let _ = s.snapshot(st.editor.document());
    }
}

/// Picture formats the engine decodes, by content: the member extension.
fn sniff(b: &[u8]) -> Option<&'static str> {
    if b.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]) {
        Some("png")
    } else if b.starts_with(&[0xFF, 0xD8, 0xFF]) {
        Some("jpg")
    } else if b.starts_with(b"#?RADIANCE") || b.starts_with(b"#?RGBE") {
        Some("hdr")
    } else if b.starts_with(&[0x76, 0x2F, 0x31, 0x01]) {
        Some("exr")
    } else {
        None
    }
}

fn kind_of(b: &[u8]) -> &'static str {
    if b.len() >= 12 && &b[..4] == b"RIFF" && &b[8..12] == b"WEBP" {
        "WebP"
    } else if b.starts_with(&[0xAB, b'K', b'T', b'X', b' ', b'2', b'0']) {
        "KTX2"
    } else if b.starts_with(b"DDS ") {
        "DDS"
    } else if b.starts_with(b"GIF8") {
        "GIF"
    } else if b.starts_with(b"BM") {
        "BMP"
    } else if b.starts_with(b"II*\0") || b.starts_with(b"MM\0*") {
        "TIFF"
    } else {
        "an unknown format"
    }
}

fn file_name(uri: &str) -> String {
    uri.rsplit(['/', '\\']).next().filter(|s| !s.is_empty()).unwrap_or(uri).to_string()
}

enum Outcome {
    Embed(String),
    Keep,
    Missing(String),
    Drop,
}

/// Where a relative reference that could not be found was expected: inside `folder`, never above it.
fn expected_at(folder: Option<&Path>, uri: &str) -> Option<String> {
    let rel = uri.replace('\\', "/");
    let p = Path::new(&rel);
    let plain = p.is_relative() && !rel.contains(':') && p.components().all(|c| matches!(c, std::path::Component::Normal(_) | std::path::Component::CurDir));
    plain.then(|| folder.map(|f| f.join(p).to_string_lossy().into_owned())).flatten()
}

/// Turns every texture of `raw` into an embedded project member (`fshot:textures/<sha256>.<ext>`) where it can:
/// images inside the file and image files beside it that the engine decodes and that hold at most 256 MiB. Larger
/// files keep their path, files that cannot be found keep their reference (made absolute in `folder`, the model's
/// folder, so the slot can be pointed at the file later; the slot shows its fallback meanwhile), and images in
/// formats the engine does not read are dropped with their slots.
pub(crate) fn embed(raw: &mut RawScene, folder: Option<&Path>, watch: &Watch) -> Embeds {
    let mut out = Embeds::default();
    let mut done: BTreeMap<String, Outcome> = BTreeMap::new();
    for i in 0..raw.textures.len() {
        if watch.is_cancelled() {
            break;
        }
        let uri = raw.textures[i].uri.clone();
        if uri.is_empty() || uri.starts_with(EMBED_SCHEME) {
            continue;
        }
        if !done.contains_key(&uri) {
            let outcome = resolve(raw, &uri, folder, &mut out);
            done.insert(uri.clone(), outcome);
        }
        match &done[&uri] {
            Outcome::Embed(path) | Outcome::Missing(path) => raw.textures[i].uri = path.clone(),
            Outcome::Keep => {}
            Outcome::Drop => raw.textures[i].uri = String::new(),
        }
    }
    raw.images.clear();
    out
}

fn resolve(raw: &RawScene, uri: &str, folder: Option<&Path>, out: &mut Embeds) -> Outcome {
    let (name, bytes) = if uri.starts_with(EMBEDDED_PREFIX) {
        let Some(img) = raw.image_of(uri) else {
            out.skipped.push(json!({"name": uri, "reason": "the image is not in the file"}));
            return Outcome::Drop;
        };
        if img.bytes.len() > MAX_EMBED_TEXTURE_BYTES {
            out.warnings.push(format!("{}: an image inside the file holds more than 256 MiB and was not kept", img.name));
            out.skipped.push(json!({"name": img.name, "reason": "larger than 256 MiB", "bytes": img.bytes.len()}));
            return Outcome::Drop;
        }
        (img.name.clone(), std::borrow::Cow::Borrowed(img.bytes.as_slice()))
    } else {
        let path = Path::new(uri);
        let len = match std::fs::metadata(path) {
            Ok(m) if path.is_absolute() && m.is_file() => m.len(),
            _ => {
                return match expected_at(folder, uri) {
                    Some(abs) => {
                        out.missing.push(json!({"name": file_name(uri), "path": abs}));
                        Outcome::Missing(abs)
                    }
                    None => {
                        out.missing.push(json!({"name": file_name(uri), "path": uri}));
                        Outcome::Keep
                    }
                };
            }
        };
        if len > MAX_EMBED_TEXTURE_BYTES as u64 {
            out.warnings.push(format!("{}: larger than 256 MiB, so it is referenced by its path and not kept in the project", file_name(uri)));
            out.referenced.push(json!({"name": file_name(uri), "path": uri, "bytes": len}));
            return Outcome::Keep;
        }
        match std::fs::read(path) {
            Ok(b) => (file_name(uri), std::borrow::Cow::Owned(b)),
            Err(e) => {
                out.missing.push(json!({"name": file_name(uri), "path": uri, "reason": e.to_string()}));
                return Outcome::Keep;
            }
        }
    };
    let Some(ext) = sniff(&bytes) else {
        let kind = kind_of(&bytes);
        out.warnings.push(format!("{name}: {kind} images are not read by the engine; the texture was skipped"));
        out.skipped.push(json!({"name": name, "reason": format!("{kind} is not a format the engine reads")}));
        return Outcome::Drop;
    };
    let Some(member) = texture_member(&bytes, ext) else { return Outcome::Drop };
    out.embedded.push(json!({"name": name, "member": member, "bytes": bytes.len(), "format": ext}));
    out.members.entry(member.clone()).or_insert_with(|| bytes.into_owned());
    Outcome::Embed(format!("{EMBED_SCHEME}{member}"))
}
