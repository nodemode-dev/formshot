//! MaterialX documents (.mtlx) read into materials (0.12.0).

mod draft;
mod graph;
mod models;

pub use draft::{clamp_params, colour_space_name, role_name, type_for, MapBinding, MapSource, MaterialDraft};

use crate::error::{IoError, Result};
use graph::{describe, Bound, Doc, Val};
use roxmltree::{Document, ParsingOptions};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

/// Largest MaterialX document read.
pub const MAX_MTLX_BYTES: u64 = 64 << 20;

/// What a MaterialX document holds, read into material drafts.
#[derive(Clone, Debug, PartialEq)]
pub struct MtlxRead {
    /// The document file.
    pub path: PathBuf,
    /// The `version` the document declares.
    pub version: String,
    /// The document's working colour space (`lin_rec709` when it names none).
    pub colorspace: String,
    /// One draft per surface material of a model FormShot reads, in document order.
    pub materials: Vec<MaterialDraft>,
    /// Materials whose surface model FormShot does not read: (material, model).
    pub skipped: Vec<(String, String)>,
    /// Document-wide notes.
    pub warnings: Vec<String>,
    /// Documents named by XInclude elements, as written (read by `read_mtlx`, not by `read_mtlx_bytes`).
    pub includes: Vec<String>,
}

impl MtlxRead {
    /// The read as JSON for probes.
    pub fn to_json(&self) -> Value {
        json!({
            "kind": "materialx",
            "path": self.path.to_string_lossy(),
            "version": self.version,
            "colorspace": self.colorspace,
            "materials": self.materials.iter().map(MaterialDraft::to_json).collect::<Vec<_>>(),
            "skipped": self.skipped.iter().map(|(m, s)| json!({"name": m, "model": s})).collect::<Vec<_>>(),
            "warnings": self.warnings,
        })
    }
}

/// True when the bytes look like a MaterialX document.
pub fn is_mtlx(bytes: &[u8]) -> bool {
    let head = String::from_utf8_lossy(&bytes[..bytes.len().min(4096)]);
    head.contains("<materialx")
}

/// Reads a `.mtlx` file and the documents it includes (XInclude, up to 8 deep); images are resolved against each
/// document's folder (after any `fileprefix`).
pub fn read_mtlx(path: &Path) -> Result<MtlxRead> {
    let mut seen = Vec::new();
    read_with_includes(path, 0, &mut seen)
}

fn read_with_includes(path: &Path, depth: usize, seen: &mut Vec<PathBuf>) -> Result<MtlxRead> {
    let mut read = read_one(path)?;
    seen.push(read.path.clone());
    let folder = read.path.parent().map(Path::to_path_buf).unwrap_or_default();
    for href in std::mem::take(&mut read.includes) {
        let target = folder.join(href.replace('\\', "/"));
        let target = target.canonicalize().unwrap_or(target);
        if seen.contains(&target) {
            continue;
        }
        if depth >= 8 {
            read.warnings.push(format!("{href}: included too deeply; not read"));
            continue;
        }
        match read_with_includes(&target, depth + 1, seen) {
            Ok(inner) => {
                for m in inner.materials {
                    if !read.materials.iter().any(|x| x.name == m.name) {
                        read.materials.push(m);
                    }
                }
                read.skipped.extend(inner.skipped);
                read.warnings.extend(inner.warnings.into_iter().map(|w| format!("{href}: {w}")));
            }
            Err(e) => read.warnings.push(format!("{href}: the included document could not be read ({e})")),
        }
    }
    Ok(read)
}

fn read_one(path: &Path) -> Result<MtlxRead> {
    let meta = std::fs::metadata(path)?;
    if meta.len() > MAX_MTLX_BYTES {
        return Err(IoError::Unsupported(format!("{} is larger than 64 MiB", path.display())));
    }
    let bytes = std::fs::read(path)?;
    let full = path.canonicalize().unwrap_or_else(|_| path.to_path_buf());
    let folder = full.parent().map(Path::to_path_buf).unwrap_or_default();
    let mut read = read_mtlx_bytes(&bytes, &folder)?;
    read.path = full;
    Ok(read)
}

fn opts<'a>() -> ParsingOptions<'a> {
    ParsingOptions { allow_dtd: false, ..ParsingOptions::default() }
}

/// Reads MaterialX text whose relative image paths start at `folder`.
pub fn read_mtlx_bytes(bytes: &[u8], folder: &Path) -> Result<MtlxRead> {
    let text = std::str::from_utf8(bytes).map_err(|_| IoError::Malformed("the MaterialX document is not UTF-8 text".into()))?;
    let doc = Document::parse_with_options(text, opts()).map_err(|e| IoError::Malformed(format!("MaterialX: {e}")))?;
    let root = doc.root_element();
    if root.tag_name().name() != "materialx" {
        return Err(IoError::UnknownFormat(format!("the root element is <{}>, not <materialx>", root.tag_name().name())));
    }
    let version = root.attribute("version").unwrap_or("").to_string();
    let colorspace = root.attribute("colorspace").unwrap_or("lin_rec709").to_string();
    let mut warnings = Vec::new();
    let numbers: Vec<u32> = version.split('.').filter_map(|v| v.trim().parse().ok()).collect();
    if numbers.len() >= 2 && (numbers[0], numbers[1]) < (1, 38) {
        warnings.push(format!("MaterialX {version}: documents before 1.38 describe materials differently and may read incompletely"));
    }
    let d = Doc::new(&doc, folder);
    let mut materials = Vec::new();
    let mut skipped = Vec::new();
    let mut outside = std::collections::BTreeSet::new();
    let mut shaders: Vec<(String, roxmltree::Node, Option<roxmltree::Node>)> = Vec::new();
    for m in d.elements().filter(|e| e.tag_name().name() == "surfacematerial") {
        let name = m.attribute("name").unwrap_or("Material").to_string();
        let Some(si) = m.children().find(|c| c.is_element() && c.attribute("name") == Some("surfaceshader")) else {
            warnings.push(format!("{name}: no surface shader is connected"));
            continue;
        };
        let Some(shader) = si.attribute("nodename").and_then(|n| d.top(n)) else {
            warnings.push(format!("{name}: its surface shader is not a node at the top of the document"));
            continue;
        };
        let disp = m
            .children()
            .find(|c| c.is_element() && c.attribute("name") == Some("displacementshader"))
            .and_then(|c| c.attribute("nodename"))
            .and_then(|n| d.top(n));
        shaders.push((name, shader, disp));
    }
    if shaders.is_empty() {
        for n in d.elements().filter(|e| models::MODELS.contains(&e.tag_name().name())) {
            shaders.push((n.attribute("name").unwrap_or("Material").to_string(), n, None));
        }
    }
    if d.elements().any(|e| e.tag_name().name() == "material") {
        warnings.push("<material> elements with shader references (MaterialX 1.37 and older) are not read".into());
    }
    for (name, shader, disp) in shaders {
        let model = shader.tag_name().name();
        if !models::MODELS.contains(&model) {
            skipped.push((name.clone(), model.to_string()));
            warnings.push(format!("{name}: its surface model {model} is not one FormShot reads (open_pbr_surface, standard_surface, UsdPreviewSurface, gltf_pbr)"));
            continue;
        }
        let mut inputs = models::Inputs::new();
        for i in shader.children().filter(|c| c.is_element() && c.tag_name().name() == "input") {
            let Some(k) = i.attribute("name") else { continue };
            if let Some(b) = d.bound(i) {
                inputs.insert(k.to_string(), b);
            }
        }
        let Some(mut draft) = models::draft(model, &name, &inputs) else { continue };
        if let Some(node) = disp {
            displace(&d, node, &mut draft);
        }
        for b in inputs.values() {
            if let Bound::Image(img) = b {
                if img.outside && draft.maps.iter().any(|m| m.file == img.file) {
                    outside.insert(img.source.clone());
                }
            }
        }
        materials.push(draft);
    }
    let outside = outside.len();
    if outside > 0 {
        warnings.push(format!("{outside} image references lie outside the document's folder; they were read because the document names them"));
    }
    warnings.extend(d.warnings.borrow().iter().cloned());
    let includes = d.elements().filter(|e| e.tag_name().name() == "include").filter_map(|e| e.attribute("href")).map(str::to_string).collect();
    Ok(MtlxRead { path: PathBuf::new(), version, colorspace, materials, skipped, warnings, includes })
}

fn displace(d: &Doc, node: roxmltree::Node, draft: &mut MaterialDraft) {
    if node.tag_name().name() != "displacement" {
        draft.warnings.push(format!("the displacement shader is a {}, which FormShot does not read", describe(node)));
        return;
    }
    let input = |name: &str| node.children().find(|c| c.is_element() && c.tag_name().name() == "input" && c.attribute("name") == Some(name));
    let scale = match input("scale").and_then(|i| d.bound(i)) {
        Some(Bound::Value(Val::Num(v))) => v[0],
        _ => 1.0,
    };
    match input("displacement").and_then(|i| d.bound(i)) {
        Some(Bound::Image(img)) => {
            if input("displacement").and_then(|i| i.attribute("type")) == Some("vector3") {
                draft.warnings.push("vector displacement was read as height along the normal".into());
            }
            models::displacement(draft, &img, scale);
        }
        Some(Bound::Broken(why)) => draft.warnings.push(format!("displacement is driven by {why}, which FormShot does not follow")),
        _ => {}
    }
}
