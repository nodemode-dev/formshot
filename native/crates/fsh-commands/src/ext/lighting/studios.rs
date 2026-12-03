//! `studio.list`: the built-in studio presets (`<library>/studios/<id>.json`, the library found by the material
//! library's locator) and the user's own (`<user data>/formshot/library/studios/*.json`), each read and validated.
//! A file that does not validate stays in the list with its error.

use super::MAX_PRESET_BYTES;
use crate::ext::library::locate;
use fsh_scene::lighting::studio::{StudioPreset, BUILTIN_STUDIOS_DIR};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

#[derive(Clone, Copy, PartialEq, Eq)]
enum Source {
    Builtin,
    User,
}

impl Source {
    fn as_str(self) -> &'static str {
        match self {
            Source::Builtin => "builtin",
            Source::User => "user",
        }
    }
}

fn files(dir: &Path) -> Vec<PathBuf> {
    let Ok(entries) = std::fs::read_dir(dir) else { return Vec::new() };
    let mut out: Vec<PathBuf> = entries
        .filter_map(|e| e.ok().map(|e| e.path()))
        .filter(|p| {
            let name = p.file_name().and_then(|n| n.to_str()).unwrap_or("");
            !name.starts_with('.') && name.ends_with(".json") && p.is_file()
        })
        .collect();
    out.sort();
    out
}

fn read(path: &Path) -> Result<Value, String> {
    let meta = std::fs::metadata(path).map_err(|e| e.to_string())?;
    if meta.len() > MAX_PRESET_BYTES {
        return Err(format!("the file is larger than {} MiB", MAX_PRESET_BYTES >> 20));
    }
    let bytes = std::fs::read(path).map_err(|e| e.to_string())?;
    serde_json::from_slice(&bytes).map_err(|e| format!("not JSON: {e}"))
}

fn summary(p: &StudioPreset) -> Value {
    let lights: Vec<Value> = p
        .lights
        .iter()
        .map(|l| {
            let shape = serde_json::to_value(l.light.shape).unwrap_or(Value::Null);
            json!({"name": l.name, "kind": shape["kind"], "power": l.light.power, "unit": l.light.unit})
        })
        .collect();
    let environment = p.environment.as_ref().map(|e| {
        let v = serde_json::to_value(e).unwrap_or(Value::Null);
        json!({
            "source": v["source"]["kind"],
            "brightness": e.brightness,
            "background": v["background"],
            "background_colour": v["background_colour"],
            "pins": e.pins.len(),
            "dome": e.dome.is_some(),
        })
    });
    let views: Vec<Value> = p
        .views
        .iter()
        .map(|v| {
            let camera = p.cameras.get(v.camera);
            json!({
                "name": v.name,
                "camera": v.camera,
                "camera_name": camera.map(|c| c.name.as_str()),
                "projection": camera.map(|c| c.projection),
                "width": v.width,
                "height": v.height,
            })
        })
        .collect();
    json!({
        "light_count": p.lights.len(),
        "lights": lights,
        "environment": environment,
        "ground": p.ground,
        "camera_count": p.cameras.len(),
        "views": views,
        "image_style": p.image_style,
        "render": p.render,
        "framing": p.framing,
        "product": p.product,
    })
}

fn entry(path: &Path, source: Source) -> Value {
    let stem = path.file_stem().and_then(|s| s.to_str()).unwrap_or("").to_string();
    let raw = read(path);
    let checked = raw.as_ref().map_err(Clone::clone).and_then(|v| StudioPreset::from_json(v).map_err(|e| e.to_string())).and_then(|p| {
        if source == Source::Builtin && p.id != stem {
            Err(format!("the id {:?} differs from the file name {stem}.json", p.id))
        } else {
            Ok(p)
        }
    });
    let mut e = json!({"source": source.as_str(), "path": path.to_string_lossy(), "file": format!("{stem}.json")});
    match checked {
        Ok(p) => {
            e["id"] = json!(if p.id.is_empty() { stem } else { p.id.clone() });
            e["name"] = json!(p.name);
            e["description"] = json!(p.description);
            e["valid"] = json!(true);
            e["error"] = Value::Null;
            if let (Value::Object(m), Value::Object(s)) = (&mut e, summary(&p)) {
                m.extend(s);
            }
        }
        Err(err) => {
            let field = |k: &str| raw.as_ref().ok().and_then(|v| v.get(k)).and_then(Value::as_str).filter(|s| !s.is_empty()).map(str::to_string);
            e["id"] = json!(field("id").unwrap_or_else(|| stem.clone()));
            e["name"] = json!(field("name").unwrap_or(stem));
            e["description"] = json!(field("description").unwrap_or_default());
            e["valid"] = json!(false);
            e["error"] = json!(err);
        }
    }
    e
}

fn sorted(mut v: Vec<Value>) -> Vec<Value> {
    let key = |e: &Value| e["name"].as_str().unwrap_or("").to_lowercase();
    v.sort_by(|a, b| key(a).cmp(&key(b)).then_with(|| a["path"].as_str().cmp(&b["path"].as_str())));
    v
}

/// The `studio.list` answer: built-in presets by name, then the user's by name, each with `valid` and `error`, the
/// summary a picker shows, and the `path` that `studio.apply` takes.
pub(super) fn list() -> Value {
    let mut warnings = Vec::new();
    let (library, origin, builtin) = match locate::root() {
        Ok((root, origin)) => {
            let dir = root.join(BUILTIN_STUDIOS_DIR);
            if !dir.is_dir() {
                warnings.push(format!("the library at {} holds no {BUILTIN_STUDIOS_DIR} folder", root.display()));
            }
            let found: Vec<Value> = files(&dir).iter().map(|p| entry(p, Source::Builtin)).collect();
            (Some(root), Some(origin.as_str()), found)
        }
        Err(e) => {
            warnings.push(e);
            (None, None, Vec::new())
        }
    };
    let user_dir = locate::user_library().map(|d| d.join(BUILTIN_STUDIOS_DIR));
    let user: Vec<Value> = user_dir.as_deref().map(files).unwrap_or_default().iter().map(|p| entry(p, Source::User)).collect();
    let mut presets = sorted(builtin);
    presets.extend(sorted(user));
    for p in presets.iter().filter(|p| p["valid"] == json!(false)) {
        warnings.push(format!("studio preset {}: {}", p["path"].as_str().unwrap_or(""), p["error"].as_str().unwrap_or("")));
    }
    json!({
        "presets": presets,
        "folder": BUILTIN_STUDIOS_DIR,
        "library": library.map(|p| p.to_string_lossy().into_owned()),
        "origin": origin,
        "user_folder": user_dir.map(|p| p.to_string_lossy().into_owned()),
        "warnings": warnings,
    })
}
