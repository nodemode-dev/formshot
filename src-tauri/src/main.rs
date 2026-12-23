#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;

use tauri::{Emitter, Manager, RunEvent, WebviewUrl, WebviewWindowBuilder, WindowEvent};
use tauri_plugin_dialog::{DialogExt, MessageDialogButtons, MessageDialogKind};
use tauri_plugin_shell::process::{CommandChild, CommandEvent};
use tauri_plugin_shell::ShellExt;
use tauri_plugin_updater::UpdaterExt;

#[cfg(target_os = "linux")]
mod desktop_entry;
mod engine_start;
mod reveal;
#[cfg(target_os = "linux")]
mod system_wayland;
mod text_edit;
mod titlebar;
mod traffic_lights;
mod ui_scale;
#[cfg(windows)]
mod win_job;
mod window_store;

const OPENABLE_EXTS: &[&str] = &["fshot", "glb", "gltf", "obj", "stl", "ply", "3mf", "fbx", "usd", "usda", "usdc", "usdz", "3dm", "ifc", "step", "stp", "iges", "igs"];
const EXIT_EVENT: &str = "formshot://exit-requested";
const OPEN_EVENT: &str = "formshot://open-paths";
const ENGINE_GONE: &str = "The FormShot engine stopped while the app was running, so the window can no longer save, render or export. FormShot will close now; start it again to continue from the last saved project.";
const FALLBACK_LOGICAL: (f64, f64) = (1440.0, 900.0);
const MIN_LOGICAL: (f64, f64) = (1080.0, 680.0);
const SCREEN_FRACTION: f64 = 0.9;
#[cfg(target_os = "linux")]
const DESKTOP: desktop_entry::Spec = desktop_entry::Spec {
    id: "ai.nodemode.formshot",
    name: "FormShot",
    comment: "3D product rendering: open a model, dress its parts in materials, light it and watch a physically based picture converge.",
    categories: "Graphics;3DGraphics;",
};

struct Backend(Mutex<Option<CommandChild>>);
struct PageListening(AtomicBool);
struct ExitGate(AtomicBool);
struct EngineDone(AtomicBool);
struct FoundUpdate(Mutex<Option<tauri_plugin_updater::Update>>);
#[cfg(windows)]
struct Service(Mutex<Option<(u16, String)>>);

#[derive(Default)]
struct Opens {
    ready: bool,
    paths: Vec<String>,
}

struct OpenQueue(Mutex<Opens>);

#[derive(serde::Serialize)]
struct UpdateReport {
    status: &'static str,
    version: Option<String>,
    message: String,
    notes: Option<String>,
}

fn kill_backend(handle: &tauri::AppHandle) {
    handle.state::<EngineDone>().0.store(true, Ordering::SeqCst);
    let child = handle.state::<Backend>().0.lock().ok().and_then(|mut slot| slot.take());
    if let Some(child) = child {
        #[cfg(unix)]
        {
            let pid = child.pid().to_string();
            let signal = |sig: &str| {
                std::process::Command::new("kill")
                    .args([sig, pid.as_str()])
                    .stdout(std::process::Stdio::null())
                    .stderr(std::process::Stdio::null())
                    .status()
                    .is_ok_and(|s| s.success())
            };
            if signal("-TERM") {
                for _ in 0..30 {
                    std::thread::sleep(std::time::Duration::from_millis(50));
                    if !signal("-0") {
                        return;
                    }
                }
            }
        }
        let _ = child.kill();
    }
    #[cfg(windows)]
    win_job::end();
}

#[cfg(windows)]
fn ask_to_close(port: u16, key: &str) -> bool {
    use std::io::{Read, Write};
    let wait = std::time::Duration::from_secs(2);
    let address = std::net::SocketAddr::from(([127, 0, 0, 1], port));
    let Ok(mut stream) = std::net::TcpStream::connect_timeout(&address, wait) else {
        return false;
    };
    let _ = stream.set_read_timeout(Some(wait));
    let _ = stream.set_write_timeout(Some(wait));
    let request = format!(
        "POST /api/shutdown HTTP/1.1\r\nHost: 127.0.0.1:{port}\r\n{}: {key}\r\nContent-Length: 0\r\nConnection: close\r\n\r\n",
        engine_start::KEY_HEADER
    );
    if stream.write_all(request.as_bytes()).is_err() {
        return false;
    }
    let mut reply = [0u8; 12];
    stream.read_exact(&mut reply).is_ok() && reply.starts_with(b"HTTP/1.") && reply.ends_with(b" 200")
}

#[cfg(windows)]
fn wait_exit(pid: u32, millis: u32) {
    #[link(name = "kernel32")]
    extern "system" {
        fn OpenProcess(access: u32, inherit: i32, pid: u32) -> *mut std::ffi::c_void;
        fn WaitForSingleObject(handle: *mut std::ffi::c_void, millis: u32) -> u32;
        fn CloseHandle(handle: *mut std::ffi::c_void) -> i32;
    }
    let handle = unsafe { OpenProcess(0x0010_0000, 0, pid) };
    if !handle.is_null() {
        unsafe {
            WaitForSingleObject(handle, millis);
            CloseHandle(handle);
        }
    }
}

fn close_backend(handle: &tauri::AppHandle) {
    handle.state::<EngineDone>().0.store(true, Ordering::SeqCst);
    #[cfg(windows)]
    {
        let service = handle.state::<Service>().0.lock().ok().and_then(|slot| slot.clone());
        let pid = handle.state::<Backend>().0.lock().ok().and_then(|slot| slot.as_ref().map(|child| child.pid()));
        if let (Some((port, key)), Some(pid)) = (service, pid) {
            if ask_to_close(port, &key) {
                wait_exit(pid, 4000);
            }
        }
    }
    kill_backend(handle);
}

fn close_splash(handle: &tauri::AppHandle) {
    if let Some(splash) = handle.get_webview_window("splash") {
        let _ = splash.close();
    }
}

fn open_exit_gate(handle: &tauri::AppHandle) {
    handle.state::<ExitGate>().0.store(true, Ordering::SeqCst);
}

fn limit(wait: std::time::Duration) -> tauri::async_runtime::Receiver<()> {
    let (tick, timer) = tauri::async_runtime::channel::<()>(1);
    std::thread::spawn(move || {
        std::thread::sleep(wait);
        let _ = tick.blocking_send(());
    });
    timer
}

async fn read_port(
    rx: &mut tauri::async_runtime::Receiver<CommandEvent>,
    key: &mut Option<String>,
    tail: &mut engine_start::Tail,
) -> Result<u16, engine_start::Failure> {
    let pattern = regex::Regex::new(r"http://127\.0\.0\.1:(\d+)").unwrap();
    let key_pattern = regex::Regex::new(r"formshot-window-key: ([A-Za-z0-9_-]{32,})").unwrap();
    let mut timer = limit(engine_start::ADDRESS_WAIT);
    let mut ended: Option<Option<i32>> = None;
    loop {
        let event = std::future::poll_fn(|cx| match timer.poll_recv(cx) {
            std::task::Poll::Ready(_) => std::task::Poll::Ready(Err(())),
            std::task::Poll::Pending => rx.poll_recv(cx).map(Ok),
        })
        .await;
        let text = match event {
            Err(()) => {
                return Err(match ended {
                    Some(code) => engine_start::Failure::Stopped(code),
                    None => engine_start::Failure::TimedOut,
                })
            }
            Ok(None) => return Err(engine_start::Failure::Stopped(ended.flatten())),
            Ok(Some(CommandEvent::Terminated(end))) => {
                ended = Some(end.code);
                timer = limit(engine_start::EXIT_WAIT);
                continue;
            }
            Ok(Some(CommandEvent::Stdout(bytes) | CommandEvent::Stderr(bytes))) => String::from_utf8_lossy(&bytes).into_owned(),
            Ok(Some(_)) => continue,
        };
        for line in text.lines() {
            tail.push(line);
        }
        if key.is_none() {
            *key = key_pattern.captures(&text).map(|found| found[1].to_string());
            if key.is_some() {
                continue;
            }
        }
        if ended.is_none() {
            if let Some(port) = pattern.captures(&text).and_then(|found| found[1].parse::<u16>().ok()) {
                return Ok(port);
            }
        }
    }
}

fn start_failed(handle: &tauri::AppHandle, failure: engine_start::Failure, tail: &engine_start::Tail) {
    let text = engine_start::message(&failure, &tail.lines(), engine_start::engine_log().as_deref());
    eprintln!("formshot: {text}");
    engine_failed(handle, &text);
}

fn engine_failed(handle: &tauri::AppHandle, message: &str) {
    if handle.state::<EngineDone>().0.swap(true, Ordering::SeqCst) {
        return;
    }
    handle.dialog().message(message).title(engine_start::APP).kind(MessageDialogKind::Error).blocking_show();
    close_splash(handle);
    open_exit_gate(handle);
    kill_backend(handle);
    handle.exit(1);
}

fn ask_page_to_quit(handle: &tauri::AppHandle) -> bool {
    if handle.state::<ExitGate>().0.load(Ordering::SeqCst) {
        return false;
    }
    let ready = handle.state::<PageListening>().0.load(Ordering::SeqCst);
    if !ready || handle.get_webview_window("main").is_none() {
        return false;
    }
    handle.emit(EXIT_EVENT, ()).is_ok()
}

fn show_main_window(handle: &tauri::AppHandle) {
    if let Some(window) = handle.get_webview_window("main") {
        let _ = window.unminimize();
        let _ = window.show();
        let _ = window.set_focus();
    }
}

fn openable(path: &std::path::Path) -> bool {
    path.is_file()
        && path
            .extension()
            .and_then(|ext| ext.to_str())
            .is_some_and(|ext| OPENABLE_EXTS.iter().any(|known| ext.eq_ignore_ascii_case(known)))
}

fn open_paths(handle: &tauri::AppHandle, paths: Vec<String>) {
    if paths.is_empty() {
        return;
    }
    let send = match handle.state::<OpenQueue>().0.lock() {
        Ok(mut opens) => {
            if opens.ready {
                Some(paths)
            } else {
                opens.paths.extend(paths);
                None
            }
        }
        Err(_) => None,
    };
    if let Some(paths) = send {
        let _ = handle.emit(OPEN_EVENT, paths);
        show_main_window(handle);
    }
}

fn paths_from_args(args: &[String], cwd: Option<&str>) -> Vec<String> {
    args.iter()
        .skip(1)
        .filter(|arg| !arg.starts_with('-'))
        .filter_map(|arg| {
            let path = std::path::PathBuf::from(arg);
            let full = match cwd {
                Some(dir) if path.is_relative() => std::path::Path::new(dir).join(path),
                _ => path,
            };
            openable(&full).then(|| full.to_string_lossy().into_owned())
        })
        .collect()
}

#[cfg(target_os = "linux")]
#[tauri::command]
fn desktop_entry_status(app: tauri::AppHandle, state: tauri::State<'_, desktop_entry::DesktopEntry>) -> desktop_entry::Status {
    desktop_entry::status(&app, &state, &DESKTOP)
}

#[cfg(target_os = "linux")]
#[tauri::command]
fn desktop_entry_set(app: tauri::AppHandle, state: tauri::State<'_, desktop_entry::DesktopEntry>, on: bool) -> Result<desktop_entry::Status, String> {
    desktop_entry::set_enabled(&app, &DESKTOP, on)?;
    Ok(desktop_entry::status(&app, &state, &DESKTOP))
}

#[cfg(not(target_os = "linux"))]
#[tauri::command]
fn desktop_entry_status() -> serde_json::Value {
    serde_json::json!({ "outcome": "none", "appimage": false, "enabled": false, "path": "" })
}

#[cfg(not(target_os = "linux"))]
#[tauri::command]
fn desktop_entry_set(on: bool) -> serde_json::Value {
    let _ = on;
    desktop_entry_status()
}

#[tauri::command]
fn listen_for_exit(listening: tauri::State<PageListening>) {
    listening.0.store(true, Ordering::SeqCst);
}

#[tauri::command]
fn confirm_exit(app: tauri::AppHandle, cancel: Option<bool>) {
    if cancel == Some(true) {
        return;
    }
    open_exit_gate(&app);
    app.exit(0);
}

#[tauri::command]
fn take_pending_opens(queue: tauri::State<OpenQueue>) -> Vec<String> {
    match queue.0.lock() {
        Ok(mut opens) => {
            opens.ready = true;
            std::mem::take(&mut opens.paths)
        }
        Err(_) => Vec::new(),
    }
}

fn updater_configured(handle: &tauri::AppHandle) -> bool {
    handle
        .config()
        .plugins
        .0
        .get("updater")
        .and_then(|updater| updater.get("pubkey"))
        .and_then(|key| key.as_str())
        .is_some_and(|key| !key.is_empty())
}

fn update_report(status: &'static str, version: Option<String>, message: String) -> UpdateReport {
    UpdateReport { status, version, message, notes: None }
}

#[tauri::command]
async fn check_for_update(app: tauri::AppHandle) -> UpdateReport {
    if !updater_configured(&app) {
        return update_report("unconfigured", None, "This build has no update key configured, so it cannot check for updates.".into());
    }
    let updater = match app.updater() {
        Ok(updater) => updater,
        Err(err) => return update_report("failed", None, format!("Could not start the update check: {err}")),
    };
    match updater.check().await {
        Ok(Some(update)) => {
            let version = update.version.clone();
            let notes = update.body.clone().filter(|text| !text.trim().is_empty());
            if let Ok(mut slot) = app.state::<FoundUpdate>().0.lock() {
                *slot = Some(update);
            }
            let mut report = update_report("available", Some(version.clone()), format!("Version {version} is available."));
            report.notes = notes;
            report
        }
        Ok(None) => update_report("current", None, "FormShot is up to date.".into()),
        Err(err) => update_report("failed", None, format!("Could not check for updates: {err}")),
    }
}

#[tauri::command]
async fn install_update(app: tauri::AppHandle) -> Result<(), String> {
    let update = app
        .state::<FoundUpdate>()
        .0
        .lock()
        .ok()
        .and_then(|mut slot| slot.take())
        .ok_or_else(|| "No update is waiting; check for updates again.".to_string())?;
    update.download_and_install(|_, _| {}, || {}).await.map_err(|err| format!("Could not install the update: {err}"))?;
    open_exit_gate(&app);
    close_backend(&app);
    app.restart()
}

fn check_for_updates(handle: tauri::AppHandle) {
    if !updater_configured(&handle) {
        return;
    }
    tauri::async_runtime::spawn(async move {
        let Ok(updater) = handle.updater() else { return };
        let Ok(Some(update)) = updater.check().await else { return };
        let install = handle
            .dialog()
            .message(format!("FormShot {} is available. Install it and restart?", update.version))
            .title("Update available")
            .buttons(MessageDialogButtons::OkCancel)
            .blocking_show();
        if install && update.download_and_install(|_, _| {}, || {}).await.is_ok() {
            open_exit_gate(&handle);
            close_backend(&handle);
            handle.restart();
        }
    });
}

fn single_instance() -> tauri::plugin::TauriPlugin<tauri::Wry> {
    let plugin = tauri_plugin_single_instance::Builder::<tauri::Wry>::new().callback(|app, args, cwd| {
        open_paths(app, paths_from_args(&args, Some(&cwd)));
        show_main_window(app);
    });
    #[cfg(target_os = "linux")]
    let plugin = {
        let folder = engine_start::engine_data().unwrap_or_default();
        let absolute = if folder.is_absolute() { folder } else { std::env::current_dir().unwrap_or_default().join(folder) };
        let canonical = std::fs::canonicalize(&absolute).unwrap_or(absolute);
        let hash = canonical.to_string_lossy().bytes().fold(0xcbf29ce484222325u64, |h, b| (h ^ u64::from(b)).wrapping_mul(0x100000001b3));
        plugin.dbus_id(format!("ai.nodemode.formshot.d{hash:016x}"))
    };
    plugin.build()
}

fn open_main(handle: &tauri::AppHandle, port: u16, key: Option<&str>) -> bool {
    let origin = format!("http://127.0.0.1:{port}");
    let url: tauri::Url = origin.parse().expect("loopback url");
    let (width, height) = handle
        .primary_monitor()
        .ok()
        .flatten()
        .map(|monitor| {
            let size = monitor.size();
            let scale = monitor.scale_factor();
            ((size.width as f64 / scale) * SCREEN_FRACTION, (size.height as f64 / scale) * SCREEN_FRACTION)
        })
        .unwrap_or(FALLBACK_LOGICAL);
    let builder = WebviewWindowBuilder::new(handle, "main", WebviewUrl::External(url))
        .title("FormShot")
        .visible(reveal::BUILD_VISIBLE)
        .background_color(reveal::BACKGROUND)
        .inner_size(width, height)
        .min_inner_size(MIN_LOGICAL.0, MIN_LOGICAL.1)
        .decorations(titlebar::decorated(handle))
        .initialization_script(window_store::script(handle, &origin))
        .initialization_script(format!("window.__FORMSHOT_TITLEBAR = {:?};", titlebar::mode(handle)))
        .center();
    let builder = match key {
        Some(value) => builder.initialization_script(format!(
            "if (window.location.origin === {origin:?}) {{ window.__FORMSHOT_WINDOW_KEY = {value:?}; }}"
        )),
        None => builder,
    };
    #[cfg(target_os = "macos")]
    let builder = builder.title_bar_style(tauri::TitleBarStyle::Overlay).hidden_title(true);
    let builder = builder.on_page_load(|window, payload| {
        ui_scale::apply(window.as_ref());
        if matches!(payload.event(), tauri::webview::PageLoadEvent::Finished) {
            traffic_lights::place(&window.as_ref().window());
        }
    });
    match builder.build() {
        Ok(window) => {
            reveal::conceal(&window);
            traffic_lights::place(&window.as_ref().window());
            true
        }
        Err(_) => false,
    }
}

fn main() {
    #[cfg(target_os = "linux")]
    system_wayland::use_system_wayland();
    reveal::mark_launch();
    let app = tauri::Builder::default()
        .plugin(single_instance())
        .manage(PageListening(AtomicBool::new(false)))
        .manage(ExitGate(AtomicBool::new(false)))
        .manage(EngineDone(AtomicBool::new(false)))
        .manage(FoundUpdate(Mutex::new(None)))
        .manage(OpenQueue(Mutex::new(Opens::default())))
        .on_window_event(|window, event| {
            if window.label() == "main"
                && matches!(event, WindowEvent::Resized(_) | WindowEvent::Focused(_) | WindowEvent::ThemeChanged(_) | WindowEvent::ScaleFactorChanged { .. })
            {
                traffic_lights::place(window);
            }
            if let WindowEvent::CloseRequested { api, .. } = event {
                if window.label() == "main" && ask_page_to_quit(window.app_handle()) {
                    api.prevent_close();
                }
            }
        })
        .plugin(tauri_plugin_shell::init())
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_updater::Builder::new().build())
        .manage(Backend(Mutex::new(None)))
        .invoke_handler(tauri::generate_handler![
            listen_for_exit,
            confirm_exit,
            take_pending_opens,
            check_for_update,
            install_update,
            traffic_lights::set_window_title,
            reveal::app_ready,
            text_edit::text_edit,
            desktop_entry_status,
            desktop_entry_set,
            ui_scale::ui_scale_get,
            ui_scale::ui_scale_set,
            titlebar::titlebar_get,
            titlebar::titlebar_set,
            window_store::window_store_set
        ])
        .setup(|app| {
            let handle = app.handle().clone();
            #[cfg(target_os = "linux")]
            {
                app.manage(desktop_entry::DesktopEntry::default());
                desktop_entry::sync(&handle, &DESKTOP);
            }
            reveal::round_splash(&handle);
            #[cfg(windows)]
            app.manage(Service(Mutex::new(None)));
            let launch_args: Vec<String> = std::env::args().collect();
            open_paths(&handle, paths_from_args(&launch_args, None));
            let library = std::env::var_os("FORMSHOT_LIBRARY")
                .filter(|v| !v.is_empty())
                .is_none()
                .then(|| app.path().resource_dir().ok())
                .flatten()
                .map(|dir| dir.join("library"))
                .filter(|dir| dir.join("materials").join("index.json").is_file());
            let started = app.shell().sidecar(engine_start::SIDECAR).map_err(|_| engine_start::Failure::Missing).and_then(|engine| {
                let engine = match library {
                    Some(dir) => engine.env("FORMSHOT_LIBRARY", dir),
                    None => engine,
                };
                engine
                    .env(engine_start::PORT_ENV, engine_start::PORT)
                    .env(engine_start::SHELL_ENV, std::process::id().to_string())
                    .env(engine_start::KEY_STDOUT_ENV, "1")
                    .spawn()
                    .map_err(|err| engine_start::Failure::NotStarted(err.to_string()))
            });
            let (mut rx, child) = match started {
                Ok(pair) => pair,
                Err(failure) => {
                    std::thread::spawn(move || start_failed(&handle, failure, &engine_start::Tail::default()));
                    return Ok(());
                }
            };
            #[cfg(windows)]
            win_job::hold_pid(child.pid());
            if let Ok(mut slot) = app.state::<Backend>().0.lock() {
                slot.replace(child);
            }

            tauri::async_runtime::spawn(async move {
                let mut key: Option<String> = None;
                let mut tail = engine_start::Tail::default();
                let port = match read_port(&mut rx, &mut key, &mut tail).await {
                    Ok(found) => found,
                    Err(failure) => return start_failed(&handle, failure, &tail),
                };
                if handle.state::<EngineDone>().0.load(Ordering::SeqCst) {
                    return;
                }
                #[cfg(windows)]
                {
                    if let Ok(mut slot) = handle.state::<Service>().0.lock() {
                        *slot = Some((port, key.clone().unwrap_or_default()));
                    }
                }
                if !open_main(&handle, port, key.as_deref()) {
                    return start_failed(&handle, engine_start::Failure::Window, &engine_start::Tail::default());
                }
                check_for_updates(handle.clone());
                while let Some(event) = rx.recv().await {
                    if matches!(event, CommandEvent::Terminated(_)) {
                        engine_failed(&handle, ENGINE_GONE);
                        break;
                    }
                }
            });
            Ok(())
        })
        .build(tauri::generate_context!())
        .expect("tauri app should build");

    app.run(|handle, event| match event {
        RunEvent::Exit => close_backend(handle),
        RunEvent::ExitRequested { api, .. } if ask_page_to_quit(handle) => {
            api.prevent_exit();
        }
        #[cfg(target_os = "macos")]
        RunEvent::Opened { urls } => {
            let paths = urls
                .iter()
                .filter_map(|url| url.to_file_path().ok())
                .filter(|path| openable(path))
                .map(|path| path.to_string_lossy().into_owned())
                .collect();
            open_paths(handle, paths);
            show_main_window(handle);
        }
        _ => {}
    });
}
