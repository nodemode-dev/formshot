const APP_COMMANDS: &[&str] = &[
    "set_window_title",
    "app_ready",
    "text_edit",
    "listen_for_exit",
    "confirm_exit",
    "take_pending_opens",
    "check_for_update",
    "install_update",
    "desktop_entry_status",
    "desktop_entry_set",
    "ui_scale_get",
    "ui_scale_set",
    "titlebar_get",
    "titlebar_set",
    "window_store_set",
];

fn main() {
    tauri_build::try_build(
        tauri_build::Attributes::new().app_manifest(tauri_build::AppManifest::new().commands(APP_COMMANDS)),
    )
    .expect("failed to run the Tauri build step");
}
