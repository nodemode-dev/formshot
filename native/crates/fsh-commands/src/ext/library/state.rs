//! Favourites and recently applied presets, kept in `<user data>/formshot/library/state.json`.

use super::locate;
use serde_json::{json, Value};
use std::path::PathBuf;
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

const FORMAT: &str = "formshot-library-state";
/// Most entries the recent list keeps.
pub(crate) const RECENT_MAX: usize = 24;
const FAVORITES_MAX: usize = 4096;

static LOCK: Mutex<()> = Mutex::new(());

/// The stored state.
#[derive(Clone, Debug, Default, PartialEq)]
pub(crate) struct Shelves {
    pub favorites: Vec<String>,
    pub recent: Vec<(String, u64)>,
}

fn path() -> Option<PathBuf> {
    locate::user_library().map(|d| d.join("state.json"))
}

fn now() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}

fn read_unlocked() -> Shelves {
    let Some(p) = path() else { return Shelves::default() };
    let Ok(v) = std::fs::read(&p).map_err(|_| ()).and_then(|b| serde_json::from_slice::<Value>(&b).map_err(|_| ())) else {
        return Shelves::default();
    };
    let favorites = v
        .get("favorites")
        .and_then(Value::as_array)
        .map(|a| a.iter().filter_map(Value::as_str).map(str::to_string).collect())
        .unwrap_or_default();
    let recent = v
        .get("recent")
        .and_then(Value::as_array)
        .map(|a| {
            a.iter()
                .filter_map(|e| Some((e.get("id")?.as_str()?.to_string(), e.get("at").and_then(Value::as_u64).unwrap_or(0))))
                .take(RECENT_MAX)
                .collect()
        })
        .unwrap_or_default();
    Shelves { favorites, recent }
}

fn write_unlocked(s: &Shelves) -> Result<(), String> {
    let p = path().ok_or("no user data folder (set FORMSHOT_USER_DATA)")?;
    let v = json!({
        "format": FORMAT,
        "version": 1,
        "favorites": s.favorites,
        "recent": s.recent.iter().map(|(id, at)| json!({"id": id, "at": at})).collect::<Vec<_>>(),
    });
    let mut text = serde_json::to_string_pretty(&v).map_err(|e| e.to_string())?;
    text.push('\n');
    locate::write_atomic(&p, text.as_bytes()).map_err(|e| format!("the library state {} could not be written: {e}", p.display()))
}

/// The current state (read from disk each time, so several engine processes agree).
pub(crate) fn read() -> Shelves {
    let _g = LOCK.lock().unwrap_or_else(|p| p.into_inner());
    read_unlocked()
}

fn update(f: impl FnOnce(&mut Shelves)) -> Result<Shelves, String> {
    let _g = LOCK.lock().unwrap_or_else(|p| p.into_inner());
    let mut s = read_unlocked();
    let before = s.clone();
    f(&mut s);
    if s != before {
        write_unlocked(&s)?;
    }
    Ok(s)
}

/// Marks or unmarks a favourite.
pub(crate) fn set_favorite(id: &str, on: bool) -> Result<Shelves, String> {
    update(|s| {
        s.favorites.retain(|f| f != id);
        if on {
            s.favorites.push(id.to_string());
            if s.favorites.len() > FAVORITES_MAX {
                s.favorites.remove(0);
            }
        }
    })
}

/// Puts an id at the front of the recent list.
pub(crate) fn touch_recent(id: &str) -> Result<Shelves, String> {
    let at = now();
    update(|s| {
        s.recent.retain(|(r, _)| r != id);
        s.recent.insert(0, (id.to_string(), at));
        s.recent.truncate(RECENT_MAX);
    })
}

/// Forgets an id everywhere (after a user preset is removed).
pub(crate) fn forget(id: &str) -> Result<Shelves, String> {
    update(|s| {
        s.favorites.retain(|f| f != id);
        s.recent.retain(|(r, _)| r != id);
    })
}
