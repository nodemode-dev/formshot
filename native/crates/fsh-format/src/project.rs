use crate::error::{FormatError, Result};
use crate::json::{parse_member, to_canonical, to_value};
use crate::meshbin;
use crate::version::{admit, MigrationInput, Version, FORMAT_VERSION};
use crate::zip::{ZipArchive, ZipWriter, MAX_BYTES};
use fsh_core::sampler::hash_bytes;
use fsh_core::{MaterialKey, MeshKey};
use fsh_scene::{Document, DocumentData, Material, NodeKind};
use serde_json::{Map, Value};
use std::collections::{BTreeMap, BTreeSet};
use std::io::Write;
use std::path::Path;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;

/// Value of the manifest's `format` field.
pub const FORMAT_NAME: &str = "formshot.project";
/// File extension of a project.
pub const EXTENSION: &str = "fshot";
/// Name the service stores each project under.
pub const PROJECT_FILE_NAME: &str = "project.fshot";
/// Manifest member.
pub const MANIFEST_MEMBER: &str = "manifest.json";
/// Scene member.
pub const SCENE_MEMBER: &str = "scene.json";
/// Preview member.
pub const PREVIEW_MEMBER: &str = "preview.png";
/// Prefix of a `TextureRef.path` that names an embedded texture member (`fshot:textures/...`).
pub const EMBED_SCHEME: &str = "fshot:";

const PNG_SIGNATURE: [u8; 8] = [0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A];
const MANIFEST_LIMIT: usize = 16 << 20;
const SCENE_LIMIT: usize = 512 << 20;
const MATERIAL_LIMIT: usize = 4 << 20;
const PREVIEW_LIMIT: usize = 32 << 20;

/// Member path of a mesh.
pub fn mesh_member(k: MeshKey) -> String {
    format!("meshes/{}.fshmesh", k.raw())
}

/// Member path of a material.
pub fn material_member(k: MaterialKey) -> String {
    format!("materials/{}.json", k.raw())
}

/// Largest original CAD file kept inside a project; larger sources are referenced by path.
pub const MAX_SOURCE_BYTES: usize = 64 << 20;
/// Folder of kept source files inside a project.
pub const SOURCES_PREFIX: &str = "sources/";

/// Member path a source file is kept under: `sources/<fnv64 hex>.<ext>`.
pub fn source_member(bytes: &[u8], ext: &str) -> Option<String> {
    let ext = sanitize_ext(ext)?;
    Some(format!("{SOURCES_PREFIX}{:016x}.{ext}", hash_bytes(bytes)))
}

pub(crate) fn check_source_member(name: &str, data: &[u8]) -> core::result::Result<(), String> {
    let rest = name.strip_prefix(SOURCES_PREFIX).ok_or("is not under sources/")?;
    let (hash, ext) = rest.split_once('.').ok_or("has no extension")?;
    if sanitize_ext(ext).as_deref() != Some(ext) {
        return Err("has an invalid extension".into());
    }
    if hash.len() != 16 || !hash.bytes().all(|b| b.is_ascii_hexdigit() && !b.is_ascii_uppercase()) {
        return Err("is not named by a 16-digit lowercase hex hash".into());
    }
    if data.len() > MAX_SOURCE_BYTES {
        return Err(format!("holds {} bytes, more than the 64 MiB a kept source may have", data.len()));
    }
    if format!("{:016x}", hash_bytes(data)) != hash {
        return Err("content does not match the hash in its name (the source file is damaged)".into());
    }
    Ok(())
}

/// Content kept for the next save: what a newer writer put in the file and this build does not understand
/// (written back unchanged), and the original CAD files the document was imported from.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Preserved {
    /// Kept source files by member path (`sources/<fnv64 hex>.<ext>`), at most 64 MiB each.
    pub sources: BTreeMap<String, Vec<u8>>,
    /// Unknown top-level fields of `manifest.json`.
    pub manifest_fields: Map<String, Value>,
    /// Unknown top-level fields of `scene.json`.
    pub scene_fields: Map<String, Value>,
    /// Unknown top-level fields of each material member, by material key.
    pub material_fields: BTreeMap<u64, Map<String, Value>>,
    /// Unknown members, by path.
    pub members: BTreeMap<String, Vec<u8>>,
}

/// A document plus what travels with it in the file.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Project {
    /// The document.
    pub document: Document,
    /// Embedded texture files by member path (`textures/<sha256 prefix>.<ext>`, or the older
    /// `textures/<fnv64 hex>-<length>.<ext>`).
    pub textures: BTreeMap<String, Vec<u8>>,
    /// Optional preview image (PNG bytes).
    pub preview_png: Option<Vec<u8>>,
    /// Unknown content kept for the next save.
    pub preserved: Preserved,
}

/// What a load found besides the project.
#[derive(Clone, Debug, PartialEq)]
pub struct LoadReport {
    /// Container version the file declares.
    pub version: Version,
    /// Writer app version the file declares.
    pub writer: String,
    /// Migrations that ran, oldest first.
    pub migrations: Vec<String>,
    /// Readable notes (newer minor, preserved fields and members).
    pub warnings: Vec<String>,
}

/// Save settings.
#[derive(Clone, Debug, PartialEq)]
pub struct SaveOptions {
    /// Writer app version recorded in the manifest.
    pub app_version: String,
}

impl Default for SaveOptions {
    fn default() -> Self {
        Self { app_version: fsh_core::ENGINE_VERSION.to_string() }
    }
}

fn sanitize_ext(ext: &str) -> Option<String> {
    let e = ext.trim_start_matches('.').to_ascii_lowercase();
    (!e.is_empty() && e.len() <= 8 && e.bytes().all(|b| b.is_ascii_alphanumeric())).then_some(e)
}

/// Folder of embedded textures inside a project.
pub const TEXTURES_PREFIX: &str = "textures/";
/// Largest texture embedded in a project; larger images are referenced by path.
pub const MAX_EMBED_TEXTURE_BYTES: usize = 256 << 20;
const SHA_DIGITS: usize = 32;

/// Member path of an embedded texture: `textures/<first 32 hex digits of its SHA-256>.<ext>`; None for a bad
/// extension.
pub fn texture_member(bytes: &[u8], ext: &str) -> Option<String> {
    let ext = sanitize_ext(ext)?;
    Some(format!("{TEXTURES_PREFIX}{}.{ext}", crate::sha256::sha256_hex(bytes, SHA_DIGITS)))
}

fn is_lower_hex(s: &str, digits: usize) -> bool {
    s.len() == digits && s.bytes().all(|b| b.is_ascii_hexdigit() && !b.is_ascii_uppercase())
}

fn check_texture_member(name: &str, data: &[u8]) -> core::result::Result<(), String> {
    let rest = name.strip_prefix(TEXTURES_PREFIX).ok_or("is not under textures/")?;
    let (stem, ext) = rest.rsplit_once('.').ok_or("has no extension")?;
    if sanitize_ext(ext).as_deref() != Some(ext) {
        return Err("has an invalid extension".into());
    }
    if is_lower_hex(stem, SHA_DIGITS) {
        if crate::sha256::sha256_hex(data, SHA_DIGITS) != stem {
            return Err("content does not match the SHA-256 in its name (the texture is damaged)".into());
        }
        return Ok(());
    }
    let (hash, len) = stem.split_once('-').ok_or("is not named <sha256> or <hash>-<length>")?;
    if hash.len() != 16 || !hash.bytes().all(|b| b.is_ascii_hexdigit() && !b.is_ascii_uppercase()) {
        return Err("is not named by a 16-digit lowercase hex hash".into());
    }
    if len.parse::<usize>().ok() != Some(data.len()) {
        return Err(format!("names length {len} but holds {} bytes", data.len()));
    }
    if format!("{:016x}", hash_bytes(data)) != hash {
        return Err("content does not match the hash in its name (the texture is damaged)".into());
    }
    Ok(())
}

impl Project {
    /// A project holding only a document.
    pub fn new(document: Document) -> Self {
        Self { document, ..Default::default() }
    }

    /// Stores texture bytes by content hash (`textures/<sha256 prefix>.<ext>`) and returns the `TextureRef.path`
    /// that refers to them; refuses images above [`MAX_EMBED_TEXTURE_BYTES`].
    pub fn embed_texture(&mut self, bytes: Vec<u8>, ext: &str) -> Result<String> {
        if bytes.len() > MAX_EMBED_TEXTURE_BYTES {
            return Err(FormatError::Document(format!("an embedded texture may hold at most 256 MiB; this one has {} bytes", bytes.len())));
        }
        let name = texture_member(&bytes, ext)
            .ok_or_else(|| FormatError::Document(format!("texture extension {ext:?} is not 1 to 8 letters or digits")))?;
        self.textures.entry(name.clone()).or_insert(bytes);
        Ok(format!("{EMBED_SCHEME}{name}"))
    }

    /// Bytes of an embedded texture by its `TextureRef.path`; None for external paths or unknown members.
    pub fn texture_bytes(&self, path: &str) -> Option<&[u8]> {
        path.strip_prefix(EMBED_SCHEME).and_then(|m| self.textures.get(m)).map(|v| v.as_slice())
    }

    /// Keeps an original source file (a CAD model) by content hash and returns its reference
    /// (`fshot:sources/<hash>.<ext>`); refuses files above [`MAX_SOURCE_BYTES`].
    pub fn keep_source(&mut self, bytes: Vec<u8>, ext: &str) -> Result<String> {
        if bytes.len() > MAX_SOURCE_BYTES {
            return Err(FormatError::Document(format!("a kept source may hold at most 64 MiB; this one has {} bytes", bytes.len())));
        }
        let name = source_member(&bytes, ext)
            .ok_or_else(|| FormatError::Document(format!("source extension {ext:?} is not 1 to 8 letters or digits")))?;
        self.preserved.sources.entry(name.clone()).or_insert(bytes);
        Ok(format!("{EMBED_SCHEME}{name}"))
    }

    /// Bytes of a kept source by its reference (`fshot:sources/...`) or member path.
    pub fn source_bytes(&self, reference: &str) -> Option<&[u8]> {
        let member = reference.strip_prefix(EMBED_SCHEME).unwrap_or(reference);
        self.preserved.sources.get(member).map(|v| v.as_slice())
    }

    /// Drops kept sources that no node of `doc` names in its metadata; returns how many were dropped.
    pub fn prune_sources(&mut self, doc: &Document) -> usize {
        let used = referenced_sources(doc);
        let before = self.preserved.sources.len();
        self.preserved.sources.retain(|k, _| used.contains(k));
        before - self.preserved.sources.len()
    }
}

fn keys_of<T: serde::Serialize>(v: &T) -> BTreeSet<String> {
    match to_value(v) {
        Ok(Value::Object(m)) => m.keys().cloned().collect(),
        _ => BTreeSet::new(),
    }
}

fn scene_known() -> BTreeSet<String> {
    let mut k = keys_of(&DocumentData::default());
    k.extend(["shots", "variants", "configurator", "measurements", "animation"].map(String::from));
    k.remove("meshes");
    k.remove("materials");
    k
}

fn bytes_of(v: &Value) -> Vec<u8> {
    to_canonical(v, true).into_bytes()
}

/// Encodes a project as `.fshot` bytes; the same project always gives the same bytes.
/// Member paths of the kept sources that some node of `doc` names in its metadata (`fshot:sources/...`).
pub fn referenced_sources(doc: &Document) -> BTreeSet<String> {
    doc.nodes()
        .values()
        .flat_map(|n| n.metadata.values())
        .filter_map(|v| v.strip_prefix(EMBED_SCHEME))
        .filter(|m| m.starts_with(SOURCES_PREFIX))
        .map(str::to_string)
        .collect()
}

pub fn save_bytes(project: &Project, opts: &SaveOptions) -> Result<Vec<u8>> {
    encode(project, opts, true)
}

pub(crate) fn encode(project: &Project, opts: &SaveOptions, strict: bool) -> Result<Vec<u8>> {
    let doc = &project.document;
    let data = doc.data();
    let mut embedded = BTreeSet::new();
    for (k, t) in &data.textures {
        if let Some(m) = t.path.strip_prefix(EMBED_SCHEME) {
            if !project.textures.contains_key(m) {
                if !strict {
                    continue;
                }
                return Err(FormatError::Document(format!(
                    "texture {k} refers to embedded file {m} which the project does not hold"
                )));
            }
            embedded.insert(m.to_string());
        }
    }
    for env in std::iter::once(&data.environment).chain(data.shots.list.iter().map(|s| &s.environment)) {
        if let fsh_scene::EnvironmentSource::Hdri { path } = &env.source {
            if let Some(m) = path.strip_prefix(EMBED_SCHEME).filter(|m| project.textures.contains_key(*m)) {
                embedded.insert(m.to_string());
            }
        }
    }
    if let Some(p) = &project.preview_png {
        if !p.starts_with(&PNG_SIGNATURE) || p.len() > PREVIEW_LIMIT {
            return Err(FormatError::member(PREVIEW_MEMBER, "is not a PNG of at most 32 MiB"));
        }
    }
    let mut scene = match to_value(data)? {
        Value::Object(m) => m,
        _ => return Err(FormatError::Document("document did not serialise to an object".into())),
    };
    scene.remove("meshes");
    scene.remove("materials");
    scene.insert("format_version".into(), Value::from(fsh_scene::FORMAT_VERSION));
    for (k, v) in &project.preserved.scene_fields {
        scene.entry(k.clone()).or_insert_with(|| v.clone());
    }
    let mut manifest = Map::new();
    manifest.insert("format".into(), Value::from(FORMAT_NAME));
    manifest.insert("format_version".into(), Value::from(FORMAT_VERSION.to_string()));
    let mut writer = Map::new();
    writer.insert("app".into(), Value::from("FormShot"));
    writer.insert("version".into(), Value::from(opts.app_version.clone()));
    manifest.insert("writer".into(), Value::Object(writer));
    manifest.insert("scene".into(), Value::from(SCENE_MEMBER));
    manifest.insert("meshes".into(), Value::Array(data.meshes.keys().map(|k| Value::from(k.raw().to_string())).collect()));
    manifest.insert(
        "materials".into(),
        Value::Array(data.materials.keys().map(|k| Value::from(k.raw().to_string())).collect()),
    );
    manifest.insert("textures".into(), Value::Array(embedded.iter().map(|m| Value::from(m.as_str())).collect()));
    let used = referenced_sources(doc);
    let sources: Vec<(&String, &Vec<u8>)> = project.preserved.sources.iter().filter(|(k, _)| used.contains(*k)).collect();
    for (name, bytes) in &sources {
        check_source_member(name, bytes).map_err(|r| FormatError::member(name, r))?;
    }
    if !sources.is_empty() {
        manifest.insert("sources".into(), Value::Array(sources.iter().map(|(m, _)| Value::from(m.as_str())).collect()));
    }
    manifest.insert(
        "preview".into(),
        if project.preview_png.is_some() { Value::from(PREVIEW_MEMBER) } else { Value::Null },
    );
    for (k, v) in &project.preserved.manifest_fields {
        manifest.entry(k.clone()).or_insert_with(|| v.clone());
    }
    let mut z = ZipWriter::new();
    let add = |z: &mut ZipWriter, name: &str, bytes: &[u8]| -> Result<()> { z.add(name, bytes) };
    add(&mut z, MANIFEST_MEMBER, &bytes_of(&Value::Object(manifest)))?;
    add(&mut z, SCENE_MEMBER, &bytes_of(&Value::Object(scene)))?;
    for (k, m) in &data.materials {
        let mut v = match to_value(m)? {
            Value::Object(o) => o,
            _ => return Err(FormatError::Document(format!("material {k} did not serialise to an object"))),
        };
        if let Some(extra) = project.preserved.material_fields.get(&k.raw()) {
            for (f, x) in extra {
                v.entry(f.clone()).or_insert_with(|| x.clone());
            }
        }
        add(&mut z, &material_member(*k), &bytes_of(&Value::Object(v)))?;
    }
    for (k, m) in &data.meshes {
        add(&mut z, &mesh_member(*k), &meshbin::encode(m)?)?;
    }
    for m in &embedded {
        add(&mut z, m, &project.textures[m])?;
    }
    for (name, bytes) in &sources {
        add(&mut z, name, bytes)?;
    }
    if let Some(p) = &project.preview_png {
        add(&mut z, PREVIEW_MEMBER, p)?;
    }
    for (name, bytes) in &project.preserved.members {
        if !z.contains(name) {
            add(&mut z, name, bytes)?;
        }
    }
    z.finish()
}

fn object(member: &str, v: Value) -> Result<Map<String, Value>> {
    match v {
        Value::Object(m) => Ok(m),
        _ => Err(FormatError::member(member, "is not a JSON object")),
    }
}

fn key_list(manifest: &Map<String, Value>, field: &str) -> Result<Vec<u64>> {
    let bad = |r: String| FormatError::member(MANIFEST_MEMBER, r);
    let list = match manifest.get(field) {
        None | Some(Value::Null) => return Ok(Vec::new()),
        Some(Value::Array(a)) => a,
        Some(_) => return Err(bad(format!("{field} is not a list"))),
    };
    let mut out = Vec::with_capacity(list.len().min(1 << 20));
    let mut seen = BTreeSet::new();
    for v in list {
        let k = match v {
            Value::String(s) => s.parse::<u64>().ok(),
            Value::Number(n) => n.as_u64(),
            _ => None,
        }
        .filter(|k| *k != 0)
        .ok_or_else(|| bad(format!("{field} holds {v}, which is not a non-zero key")))?;
        if !seen.insert(k) {
            return Err(bad(format!("{field} lists key {k} twice")));
        }
        out.push(k);
    }
    Ok(out)
}

fn check_tree(data: &DocumentData) -> Result<()> {
    let nodes = &data.nodes;
    for (id, n) in nodes {
        if let Some(p) = n.parent {
            let parent = nodes
                .get(&p)
                .ok_or_else(|| FormatError::Document(format!("node {id} names parent {p}, which does not exist")))?;
            if !parent.children.contains(id) {
                return Err(FormatError::Document(format!("node {id} names parent {p}, but {p} does not list it as a child")));
            }
        } else if !data.roots.contains(id) {
            return Err(FormatError::Document(format!("node {id} has no parent but is not a root")));
        }
        for c in &n.children {
            match nodes.get(c) {
                None => return Err(FormatError::Document(format!("node {id} lists child {c}, which does not exist"))),
                Some(cn) if cn.parent != Some(*id) => {
                    return Err(FormatError::Document(format!("node {id} lists child {c}, but {c} names a different parent")))
                }
                _ => {}
            }
        }
        let mut cur = n.parent;
        let mut steps = 0usize;
        while let Some(p) = cur {
            steps += 1;
            if p == *id || steps > nodes.len() {
                return Err(FormatError::Document(format!("node {id} is part of a parent cycle")));
            }
            cur = nodes.get(&p).and_then(|x| x.parent);
        }
        n.transform
            .validate()
            .map_err(|e| FormatError::Document(format!("node {id} has a bad transform: {e}")))?;
    }
    for r in &data.roots {
        match nodes.get(r) {
            None => return Err(FormatError::Document(format!("root {r} does not exist"))),
            Some(n) if n.parent.is_some() => return Err(FormatError::Document(format!("root {r} names a parent"))),
            _ => {}
        }
    }
    Ok(())
}

/// Decodes `.fshot` bytes: everything is validated before the project is built, so it loads completely or not at all.
pub fn load_bytes(bytes: &[u8]) -> Result<(Project, LoadReport)> {
    decode(bytes, true)
}

pub(crate) fn decode(bytes: &[u8], strict: bool) -> Result<(Project, LoadReport)> {
    let zip = ZipArchive::parse(bytes)?;
    let mut warnings = Vec::new();
    let man_bytes = zip
        .read(MANIFEST_MEMBER)
        .ok_or_else(|| FormatError::member(MANIFEST_MEMBER, "is missing (this ZIP is not a FormShot project)"))?;
    let mut manifest_v = parse_member(MANIFEST_MEMBER, man_bytes, MANIFEST_LIMIT)?;
    {
        let m = manifest_v.as_object().ok_or_else(|| FormatError::member(MANIFEST_MEMBER, "is not a JSON object"))?;
        if m.get("format").and_then(Value::as_str) != Some(FORMAT_NAME) {
            return Err(FormatError::member(MANIFEST_MEMBER, format!("does not declare format \"{FORMAT_NAME}\"")));
        }
    }
    let found = manifest_v
        .get("format_version")
        .and_then(Value::as_str)
        .and_then(Version::parse)
        .ok_or_else(|| FormatError::member(MANIFEST_MEMBER, "has no valid format_version (major.minor.patch)"))?;
    if found.major != FORMAT_VERSION.major {
        return Err(FormatError::UnsupportedVersion { found: found.to_string(), supported: FORMAT_VERSION.to_string() });
    }
    let scene_name = manifest_v.get("scene").and_then(Value::as_str).unwrap_or(SCENE_MEMBER).to_string();
    if scene_name != SCENE_MEMBER {
        return Err(FormatError::member(MANIFEST_MEMBER, format!("names scene member {scene_name:?}, expected {SCENE_MEMBER}")));
    }
    let scene_bytes = zip.read(SCENE_MEMBER).ok_or_else(|| FormatError::member(SCENE_MEMBER, "is missing"))?;
    let mut scene_v = parse_member(SCENE_MEMBER, scene_bytes, SCENE_LIMIT)?;
    let manifest_obj = manifest_v.as_object().cloned().unwrap_or_default();
    let mesh_keys = key_list(&manifest_obj, "meshes")?;
    let material_keys = key_list(&manifest_obj, "materials")?;
    let mut expected: BTreeSet<String> = [MANIFEST_MEMBER, SCENE_MEMBER].iter().map(|s| s.to_string()).collect();
    let mut materials_v = BTreeMap::new();
    for k in &material_keys {
        let name = material_member(MaterialKey(*k));
        let b = zip.read(&name).ok_or_else(|| FormatError::member(&name, "is listed in the manifest but missing"))?;
        materials_v.insert(*k, parse_member(&name, b, MATERIAL_LIMIT)?);
        expected.insert(name);
    }
    for k in &mesh_keys {
        let name = mesh_member(MeshKey(*k));
        if zip.entry(&name).is_none() {
            return Err(FormatError::member(&name, "is listed in the manifest but missing"));
        }
        expected.insert(name);
    }
    let mut textures = BTreeMap::new();
    match manifest_obj.get("textures") {
        None | Some(Value::Null) => {}
        Some(Value::Array(a)) => {
            for t in a {
                let name = t
                    .as_str()
                    .ok_or_else(|| FormatError::member(MANIFEST_MEMBER, "textures holds a value that is not a member path"))?;
                let b = zip.read(name).ok_or_else(|| FormatError::member(name, "is listed in the manifest but missing"))?;
                check_texture_member(name, b).map_err(|r| FormatError::member(name, r))?;
                if textures.insert(name.to_string(), b.to_vec()).is_some() {
                    return Err(FormatError::member(MANIFEST_MEMBER, format!("textures lists {name} twice")));
                }
                expected.insert(name.to_string());
            }
        }
        Some(_) => return Err(FormatError::member(MANIFEST_MEMBER, "textures is not a list")),
    }
    let mut sources = BTreeMap::new();
    match manifest_obj.get("sources") {
        None | Some(Value::Null) => {}
        Some(Value::Array(a)) => {
            for s in a {
                let name = s
                    .as_str()
                    .ok_or_else(|| FormatError::member(MANIFEST_MEMBER, "sources holds a value that is not a member path"))?;
                let b = zip.read(name).ok_or_else(|| FormatError::member(name, "is listed in the manifest but missing"))?;
                check_source_member(name, b).map_err(|r| FormatError::member(name, r))?;
                if sources.insert(name.to_string(), b.to_vec()).is_some() {
                    return Err(FormatError::member(MANIFEST_MEMBER, format!("sources lists {name} twice")));
                }
                expected.insert(name.to_string());
            }
        }
        Some(_) => return Err(FormatError::member(MANIFEST_MEMBER, "sources is not a list")),
    }
    let preview_png = match manifest_obj.get("preview") {
        None | Some(Value::Null) => None,
        Some(Value::String(p)) if p == PREVIEW_MEMBER => {
            let b = zip.read(PREVIEW_MEMBER).ok_or_else(|| FormatError::member(PREVIEW_MEMBER, "is declared but missing"))?;
            if !b.starts_with(&PNG_SIGNATURE) || b.len() > PREVIEW_LIMIT {
                return Err(FormatError::member(PREVIEW_MEMBER, "is not a PNG of at most 32 MiB"));
            }
            expected.insert(PREVIEW_MEMBER.to_string());
            Some(b.to_vec())
        }
        Some(_) => return Err(FormatError::member(MANIFEST_MEMBER, format!("preview must be null or \"{PREVIEW_MEMBER}\""))),
    };
    let mut preserved = Preserved { sources, ..Preserved::default() };
    for e in zip.entries() {
        if e.is_dir || expected.contains(&e.name) {
            continue;
        }
        warnings.push(format!("kept unknown member {}", e.name));
        preserved.members.insert(e.name.clone(), zip.data(e).to_vec());
    }
    let migrations = admit(
        found,
        &mut MigrationInput { manifest: &mut manifest_v, scene: &mut scene_v, materials: &mut materials_v },
    )?;
    if found.minor > FORMAT_VERSION.minor {
        warnings.push(format!(
            "written by format {found}, newer than {FORMAT_VERSION}; unknown fields and members are kept unchanged"
        ));
    }
    let writer = manifest_v
        .get("writer")
        .and_then(|w| w.get("version"))
        .and_then(Value::as_str)
        .unwrap_or("unknown")
        .to_string();
    let manifest_known: BTreeSet<&str> =
        ["format", "format_version", "writer", "scene", "meshes", "materials", "textures", "sources", "preview"].into();
    for (k, v) in object(MANIFEST_MEMBER, manifest_v)? {
        if !manifest_known.contains(k.as_str()) {
            warnings.push(format!("kept unknown manifest field {k}"));
            preserved.manifest_fields.insert(k, v);
        }
    }
    let known = scene_known();
    let mut scene_known_obj = Map::new();
    for (k, v) in object(SCENE_MEMBER, scene_v)? {
        if k == "meshes" || k == "materials" {
            return Err(FormatError::member(SCENE_MEMBER, format!("must not hold {k}; they are separate members")));
        }
        if known.contains(&k) {
            scene_known_obj.insert(k, v);
        } else {
            warnings.push(format!("kept unknown scene field {k}"));
            preserved.scene_fields.insert(k, v);
        }
    }
    scene_known_obj.insert("format_version".into(), Value::from(fsh_scene::FORMAT_VERSION));
    let mut data: DocumentData = serde_json::from_value(Value::Object(scene_known_obj))
        .map_err(|e| FormatError::member(SCENE_MEMBER, format!("does not match the document layout ({e})")))?;
    let mat_known: BTreeSet<String> = fsh_scene::MATERIAL_FIELDS.iter().map(|f| f.to_string()).collect();
    for (k, v) in materials_v {
        let name = material_member(MaterialKey(k));
        let mut known_obj = Map::new();
        for (f, x) in object(&name, v)? {
            if mat_known.contains(&f) {
                known_obj.insert(f, x);
            } else {
                preserved.material_fields.entry(k).or_default().insert(f, x);
            }
        }
        let m: Material = serde_json::from_value(Value::Object(known_obj))
            .map_err(|e| FormatError::member(&name, format!("does not match the material layout ({e})")))?;
        m.validate().map_err(|e| FormatError::member(&name, e.to_string()))?;
        data.materials.insert(MaterialKey(k), m);
    }
    check_tree(&data)?;
    for (id, n) in &data.nodes {
        if let NodeKind::Part { mesh, material } = &n.kind {
            if !mesh_keys.contains(&mesh.raw()) {
                return Err(FormatError::Document(format!("part {id} uses mesh {mesh}, which the file does not hold")));
            }
            if let Some(m) = material {
                if !data.materials.contains_key(m) {
                    return Err(FormatError::Document(format!("part {id} uses material {m}, which the file does not hold")));
                }
            }
        }
    }
    for (k, t) in &data.textures {
        if let Some(m) = t.path.strip_prefix(EMBED_SCHEME) {
            if strict && !textures.contains_key(m) {
                return Err(FormatError::Document(format!(
                    "texture {k} refers to embedded file {m}, which the file does not hold"
                )));
            }
        }
    }
    for k in &mesh_keys {
        let name = mesh_member(MeshKey(*k));
        let b = zip.read(&name).unwrap_or_default();
        data.meshes.insert(MeshKey(*k), Arc::new(meshbin::decode(&name, b)?));
    }
    let document = Document::from_data(data)?;
    Ok((
        Project { document, textures, preview_png, preserved },
        LoadReport { version: found, writer, migrations, warnings },
    ))
}

/// Reads and decodes a project file.
pub fn load_file(path: &Path) -> Result<(Project, LoadReport)> {
    crate::platform::need_file_system(path)?;
    let meta = std::fs::metadata(path).map_err(|e| FormatError::io(path, e))?;
    if meta.len() > MAX_BYTES {
        return Err(FormatError::container(format!("{} is larger than 4 GiB", path.display())));
    }
    let bytes = std::fs::read(path).map_err(|e| FormatError::io(path, e))?;
    load_bytes(&bytes)
}

/// Saves a project atomically (sibling temporary file, flush, sync, rename).
pub fn save_file(path: &Path, project: &Project, opts: &SaveOptions) -> Result<()> {
    let bytes = save_bytes(project, opts)?;
    atomic_write(path, &bytes)
}

static TMP_COUNTER: AtomicU64 = AtomicU64::new(0);

/// Writes bytes to a sibling temporary file, syncs it, then renames it over `path`.
pub fn atomic_write(path: &Path, bytes: &[u8]) -> Result<()> {
    crate::platform::need_file_system(path)?;
    let dir = path.parent().filter(|p| !p.as_os_str().is_empty()).unwrap_or(Path::new("."));
    let file_name = path
        .file_name()
        .ok_or_else(|| FormatError::Io { path: path.display().to_string(), message: "has no file name".into() })?;
    let tmp = dir.join(format!(
        ".{}.tmp-{}-{}",
        file_name.to_string_lossy(),
        crate::platform::process_id(),
        TMP_COUNTER.fetch_add(1, Ordering::Relaxed)
    ));
    let result = (|| -> std::io::Result<()> {
        let mut f = std::fs::OpenOptions::new().write(true).create_new(true).open(&tmp)?;
        f.write_all(bytes)?;
        f.flush()?;
        f.sync_all()?;
        drop(f);
        std::fs::rename(&tmp, path)?;
        Ok(())
    })();
    if let Err(e) = result {
        let _ = std::fs::remove_file(&tmp);
        return Err(FormatError::io(path, e));
    }
    if let Ok(d) = std::fs::File::open(dir) {
        let _ = d.sync_all();
    }
    Ok(())
}

/// Content fingerprint of a document alone (embedded texture bytes excluded): FNV-1a 64 of its deterministic bytes.
pub fn fingerprint(doc: &Document) -> Result<u64> {
    let bytes = encode(&Project::new(doc.clone()), &SaveOptions { app_version: "session".into() }, false)?;
    Ok(hash_bytes(&bytes))
}
