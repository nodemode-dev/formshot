use serde_json::Value;
use std::path::{Path, PathBuf};

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub(super) enum Kind {
    Texture,
    Environment,
    Ocio,
    Cad,
}

/// True for a path on disk: not empty, not a project member (`fshot:`), a built-in (`builtin:`) or another URI.
pub(super) fn is_outside(s: &str) -> bool {
    if s.trim().is_empty() {
        return false;
    }
    match s.split_once(':') {
        Some((scheme, _)) if scheme.len() >= 2 => {
            let mut b = scheme.bytes();
            !(b.next().is_some_and(|c| c.is_ascii_alphabetic()) && b.all(|c| c.is_ascii_alphanumeric() || b"+.-".contains(&c)))
        }
        _ => true,
    }
}

/// Calls `f` on every outside reference of a `scene.json` tree: texture paths (material maps, labels, IES profiles,
/// backplates and background pictures are all document textures), HDRI paths of every environment (the document's and
/// the shots'), OpenColorIO configs of every image style, and CAD sources kept by path in node metadata.
pub(super) fn visit(scene: &mut Value, f: &mut dyn FnMut(Kind, &mut String)) {
    if let Some(Value::Object(textures)) = scene.get_mut("textures") {
        for t in textures.values_mut() {
            if let Some(Value::String(p)) = t.get_mut("path") {
                f(Kind::Texture, p);
            }
        }
    }
    if let Some(Value::Object(nodes)) = scene.get_mut("nodes") {
        for n in nodes.values_mut() {
            if let Some(Value::String(p)) = n.get_mut("metadata").and_then(|m| m.get_mut("source.cad")) {
                f(Kind::Cad, p);
            }
        }
    }
    walk(scene, f);
}

fn walk(v: &mut Value, f: &mut dyn FnMut(Kind, &mut String)) {
    match v {
        Value::Array(a) => a.iter_mut().for_each(|x| walk(x, f)),
        Value::Object(m) => {
            if m.get("kind").and_then(Value::as_str) == Some("hdri") {
                if let Some(Value::String(p)) = m.get_mut("path") {
                    f(Kind::Environment, p);
                }
            }
            if let Some(Value::String(p)) = m.get_mut("ocio").and_then(|o| o.get_mut("config")) {
                f(Kind::Ocio, p);
            }
            m.values_mut().for_each(|x| walk(x, f));
        }
        _ => {}
    }
}

/// The file a reference names on the packing machine. Texture paths start at the document's folder, as the engine
/// reads them; environment pictures, OpenColorIO configs and CAD sources are opened by the engine as written, so a
/// relative one starts at the working folder, then at the document's folder.
pub(super) fn locate(kind: Kind, s: &str, base: &Path, cwd: Option<&Path>) -> Option<PathBuf> {
    let p = Path::new(s);
    let candidates: Vec<PathBuf> = if p.is_absolute() {
        vec![p.to_path_buf()]
    } else if kind == Kind::Texture {
        vec![base.join(p)]
    } else {
        cwd.map(|c| c.join(p)).into_iter().chain([base.join(p)]).collect()
    };
    candidates.into_iter().find(|c| std::fs::metadata(c).is_ok_and(|m| m.is_file()))
}

/// The extension of a path as written, for the bundle member's name.
pub(super) fn extension(s: &str) -> String {
    Path::new(s).extension().and_then(|e| e.to_str()).unwrap_or("").to_string()
}
