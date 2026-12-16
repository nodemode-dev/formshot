//! The main window's titlebar (CONTRACTS.md C4). On Linux and Windows the window has no decorations and the page draws
//! FormShot's own titlebar with the menu bar inside it; on Linux a setting, kept in the app's config folder, asks for
//! the desktop's own titlebar instead. It is read before the window is built, so the window never changes after it
//! shows; a change takes effect at the next start. macOS keeps its traffic lights over the page's title row and the
//! global menu bar.

use std::path::PathBuf;

use tauri::{AppHandle, Manager, Runtime};

const FILE: &str = "titlebar.json";

fn file<R: Runtime>(app: &AppHandle<R>) -> Option<PathBuf> {
    app.path().app_config_dir().ok().map(|dir| dir.join(FILE))
}

pub fn desktop_titlebar<R: Runtime>(app: &AppHandle<R>) -> bool {
    cfg!(target_os = "linux")
        && file(app)
            .and_then(|path| std::fs::read_to_string(path).ok())
            .and_then(|text| serde_json::from_str::<serde_json::Value>(&text).ok())
            .and_then(|value| value.get("desktop").and_then(|on| on.as_bool()))
            .unwrap_or(false)
}

pub fn decorated<R: Runtime>(app: &AppHandle<R>) -> bool {
    cfg!(target_os = "macos") || desktop_titlebar(app)
}

pub fn mode<R: Runtime>(app: &AppHandle<R>) -> &'static str {
    if cfg!(target_os = "macos") {
        "mac"
    } else if desktop_titlebar(app) {
        "desktop"
    } else {
        "own"
    }
}

#[tauri::command]
pub fn titlebar_get<R: Runtime>(app: AppHandle<R>) -> serde_json::Value {
    serde_json::json!({ "mode": mode(&app), "desktop": desktop_titlebar(&app), "setting": cfg!(target_os = "linux") })
}

#[tauri::command]
pub fn titlebar_set<R: Runtime>(app: AppHandle<R>, desktop: bool) -> Result<serde_json::Value, String> {
    if !cfg!(target_os = "linux") {
        return Ok(titlebar_get(app));
    }
    let path = file(&app).ok_or_else(|| "FormShot cannot tell where its config folder is.".to_string())?;
    if let Some(dir) = path.parent() {
        std::fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    }
    std::fs::write(&path, format!("{{\"desktop\":{desktop}}}\n")).map_err(|e| e.to_string())?;
    Ok(titlebar_get(app))
}
