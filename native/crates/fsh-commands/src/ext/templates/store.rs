//! Where templates live: FormShot's own in `<library>/templates/<id>.json` beside the studio presets (the library
//! found by the material library's locator), the user's in `<user data>/formshot/library/templates/<slug>.json`
//! with ids `user/<slug>`. Every file is read fresh, so the command line and the service agree.

use super::model::{Template, MAX_NAME};
use crate::ext::library::locate;
use std::path::{Path, PathBuf};

/// The templates folder's name, in the library and in the user library.
pub(crate) const DIR: &str = "templates";
/// Id prefix of the user's own templates.
pub(crate) const USER_PREFIX: &str = "user/";
const MAX_BYTES: u64 = 4 << 20;

/// One template file: its id and place, and the template or what is wrong with it.
pub(crate) struct Entry {
    pub id: String,
    pub file: PathBuf,
    pub user: bool,
    pub template: Result<Template, String>,
}

/// `<library>/templates`.
pub(crate) fn builtin_dir() -> Result<PathBuf, String> {
    locate::root().map(|(root, _)| root.join(DIR))
}

/// `<user data>/formshot/library/templates`.
pub(crate) fn user_dir() -> Option<PathBuf> {
    locate::user_library().map(|d| d.join(DIR))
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

fn read(file: &Path, id: &str, user: bool) -> Result<Template, String> {
    let meta = std::fs::metadata(file).map_err(|e| e.to_string())?;
    if meta.len() > MAX_BYTES {
        return Err(format!("the file is larger than {} MiB", MAX_BYTES >> 20));
    }
    let bytes = std::fs::read(file).map_err(|e| e.to_string())?;
    let v: serde_json::Value = serde_json::from_slice(&bytes).map_err(|e| format!("not JSON: {e}"))?;
    let t = Template::from_json(&v, id)?;
    if !user && v.get("id").and_then(serde_json::Value::as_str) != Some(id) {
        return Err(format!("its id differs from the file name {id}.json"));
    }
    Ok(t)
}

fn entry(file: PathBuf, user: bool) -> Entry {
    let stem = file.file_stem().and_then(|s| s.to_str()).unwrap_or("").to_string();
    let id = if user { format!("{USER_PREFIX}{stem}") } else { stem };
    let template = read(&file, &id, user);
    Entry { id, file, user, template }
}

/// Every template file, FormShot's first, then the user's, each by file name; plus where nothing could be read.
pub(crate) fn all() -> (Vec<Entry>, Vec<String>) {
    let mut warnings = Vec::new();
    let mut out: Vec<Entry> = match builtin_dir() {
        Ok(dir) => {
            if !dir.is_dir() {
                warnings.push(format!("the library at {} holds no {DIR} folder", dir.parent().unwrap_or(&dir).display()));
            }
            files(&dir).into_iter().map(|f| entry(f, false)).collect()
        }
        Err(e) => {
            warnings.push(e);
            Vec::new()
        }
    };
    if let Some(dir) = user_dir() {
        out.extend(files(&dir).into_iter().map(|f| entry(f, true)));
    }
    (out, warnings)
}

/// A user template's slug is lower-case ASCII letters, digits and single hyphens, at most 40 characters.
pub(crate) fn valid_slug(s: &str) -> bool {
    !s.is_empty()
        && s.len() <= 40
        && s.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
        && !s.starts_with('-')
        && !s.ends_with('-')
        && !s.contains("--")
}

/// The file an id names (it need not exist).
pub(crate) fn file_of(id: &str) -> Result<(PathBuf, bool), String> {
    let id = id.trim();
    if let Some(slug) = id.strip_prefix(USER_PREFIX) {
        if !valid_slug(slug) {
            return Err(format!("no user template \"{slug}\""));
        }
        let dir = user_dir().ok_or("no user data folder (set FORMSHOT_USER_DATA)")?;
        return Ok((dir.join(format!("{slug}.json")), true));
    }
    if !valid_slug(id) {
        return Err(format!("no template \"{id}\""));
    }
    Ok((builtin_dir()?.join(format!("{id}.json")), false))
}

/// One template by id, read fresh from its file.
pub(crate) fn find(id: &str) -> Result<Entry, String> {
    let (file, user) = file_of(id)?;
    if !file.is_file() {
        return Err(if user { format!("no user template \"{}\"", &id.trim()[USER_PREFIX.len()..]) } else { format!("no template \"{}\"", id.trim()) });
    }
    Ok(entry(file, user))
}

/// A slug from a display name: ASCII letters and digits in words joined by `-`, at most 40 characters.
pub(crate) fn slugify(name: &str) -> String {
    let mut s = String::new();
    for w in name.split(|c: char| !c.is_ascii_alphanumeric()) {
        let w = w.to_ascii_lowercase();
        if w.is_empty() {
            continue;
        }
        if !s.is_empty() && s.len() + 1 + w.len() > 40 {
            break;
        }
        if !s.is_empty() {
            s.push('-');
        }
        s.push_str(&w[..w.len().min(40)]);
    }
    if s.is_empty() {
        "template".into()
    } else {
        s
    }
}

/// A free user slug for a name: its slug, else with `-2`, `-3` and on.
pub(crate) fn free_slug(name: &str) -> Result<String, String> {
    let dir = user_dir().ok_or("no user data folder (set FORMSHOT_USER_DATA)")?;
    let base = slugify(name);
    let mut slug = base.clone();
    let mut n = 2;
    while dir.join(format!("{slug}.json")).exists() {
        let tail = format!("-{n}");
        slug = format!("{}{tail}", &base[..base.len().min(40 - tail.len())]);
        n += 1;
    }
    Ok(slug)
}

/// Writes a user template (its id `user/<slug>`), atomically, two-space indented with a newline at the end.
pub(crate) fn write(t: &Template) -> Result<PathBuf, String> {
    let (file, user) = file_of(&t.id)?;
    if !user {
        return Err(format!("{} is one of FormShot's templates; save under a new name", t.id));
    }
    if t.name.chars().count() > MAX_NAME {
        return Err(format!("name is longer than {MAX_NAME} characters"));
    }
    let mut text = serde_json::to_string_pretty(&t.json()).map_err(|e| e.to_string())?;
    text.push('\n');
    locate::write_atomic(&file, text.as_bytes()).map_err(|e| format!("the template {} could not be written: {e}", file.display()))?;
    Ok(file)
}

/// Deletes a user template; FormShot's own are refused.
pub(crate) fn remove(id: &str) -> Result<PathBuf, String> {
    let id = id.trim();
    if !id.starts_with(USER_PREFIX) {
        return Err(format!("{id} is one of FormShot's templates; only the user's own (user/...) can be removed"));
    }
    let e = find(id)?;
    std::fs::remove_file(&e.file).map_err(|err| format!("the template {} could not be removed: {err}", e.file.display()))?;
    Ok(e.file)
}
