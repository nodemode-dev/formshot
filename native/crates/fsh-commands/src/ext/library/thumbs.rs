//! Preset thumbnails: the material ball under the built-in studio, rendered by the CPU tracer on a background
//! worker (never the live render), cached as `<user cache>/formshot/library/thumbs/<preset sha256>-<size>.png`.

use super::ball;
use super::locate;
use super::preset::{procedurals_live, GraphMode, Preset};
use fsh_core::{Transform, Vec3};
use fsh_render_cpu::Renderer;
use fsh_scene::{flatten, Command, Document, Editor, Material, MeshAdd, SurfaceParams, Trs};
use serde_json::{json, Value};
use std::collections::{HashMap, VecDeque};
use std::path::PathBuf;
use std::sync::atomic::AtomicBool;
use std::sync::{Arc, Condvar, Mutex, OnceLock};
use std::time::{Duration, Instant};

/// Smallest and largest thumbnail side in pixels, and the default.
pub(crate) const MIN_SIZE: u32 = 64;
pub(crate) const MAX_SIZE: u32 = 512;
pub(crate) const DEFAULT_SIZE: u32 = 128;
/// Samples per pixel of every thumbnail (then the denoiser).
pub(crate) const SAMPLES: u32 = 48;
const BOUNCES: u32 = 10;
const MARKER: &str = ".look";
const EMITTER_LEVEL: f32 = 1.5;

/// Where a thumbnail is, or is being made.
#[derive(Clone, Debug, PartialEq)]
pub(crate) enum Status {
    Ready,
    Queued,
    Rendering,
    Failed(String),
}

impl Status {
    pub(crate) fn as_str(&self) -> &'static str {
        match self {
            Status::Ready => "ready",
            Status::Queued => "queued",
            Status::Rendering => "rendering",
            Status::Failed(_) => "failed",
        }
    }
}

type Key = (String, u32);

struct Job {
    key: Key,
    preset: Preset,
}

#[derive(Default)]
struct Queue {
    jobs: VecDeque<Job>,
    states: HashMap<Key, Status>,
    worker: bool,
}

fn queue() -> &'static (Mutex<Queue>, Condvar) {
    static Q: OnceLock<(Mutex<Queue>, Condvar)> = OnceLock::new();
    Q.get_or_init(|| (Mutex::new(Queue::default()), Condvar::new()))
}

/// What the cached pictures were made with; when it changes (the procedurals arrive) the old pictures are dropped.
fn look() -> &'static str {
    if procedurals_live() {
        "ball-4 graph"
    } else {
        "ball-4 flat"
    }
}

/// The cache folder, emptied of pictures made with another look the first time it is asked for.
pub(crate) fn dir() -> Result<PathBuf, String> {
    static CHECKED: OnceLock<()> = OnceLock::new();
    let d = locate::thumbs_dir().ok_or("no user cache folder (set FORMSHOT_CACHE)")?;
    CHECKED.get_or_init(|| {
        let marker = d.join(MARKER);
        if std::fs::read_to_string(&marker).ok().as_deref() != Some(look()) {
            if let Ok(entries) = std::fs::read_dir(&d) {
                for e in entries.flatten() {
                    if e.path().extension().is_some_and(|x| x == "png") {
                        let _ = std::fs::remove_file(e.path());
                    }
                }
            }
            let _ = locate::write_atomic(&marker, look().as_bytes());
        }
    });
    Ok(d)
}

/// `<cache>/<sha256>-<size>.png`.
pub(crate) fn path(sha256: &str, size: u32) -> Result<PathBuf, String> {
    Ok(dir()?.join(format!("{sha256}-{size}.png")))
}

fn run(ed: &mut Editor, name: &str, args: Value) -> Result<Vec<u64>, String> {
    ed.dispatch(name, args).map(|o| o.created).map_err(|e| e.to_string())
}

fn first(created: Vec<u64>, what: &str) -> Result<u64, String> {
    created.first().copied().ok_or_else(|| format!("{what} made nothing"))
}

/// The thumbnail scene: the ball wearing `material`, a dark pedestal, the built-in studio, one soft key light.
pub(crate) fn scene(material: Material, size: u32) -> Result<Document, String> {
    let mut ed = Editor::new(Document::new());
    run(&mut ed, "environment.set", json!({"values": {"source": {"kind": "studio"}, "background": "environment", "brightness": 1.0}}))?;
    run(&mut ed, "ground.set", json!({"values": {"shadow_catcher": true, "reflection": 0.0}}))?;
    run(&mut ed, "render.set_settings", json!({"values": {"width": size, "height": size, "samples": SAMPLES, "max_bounces": BOUNCES, "seed": 7, "denoise": true}}))?;
    let glow = material.params.emission_luminance * fsh_scene::SCENE_UNITS_PER_NIT;
    if glow > EMITTER_LEVEL {
        let stops = -(glow / EMITTER_LEVEL).log2();
        run(&mut ed, "image.set_style", json!({"values": {"exposure": stops.max(-20.0)}}))?;
    }
    let pedestal = Material::new(
        "Pedestal",
        "plastic",
        SurfaceParams { base_color: fsh_core::Rgb::splat(0.035), specular_roughness: 0.45, ..SurfaceParams::default() },
    );
    let wear = first(run(&mut ed, "material.create", json!({"material": material}))?, "material.create")?;
    let stand = first(run(&mut ed, "material.create", json!({"material": pedestal}))?, "material.create")?;
    let (ball_mesh, pedestal_mesh) = ball::meshes();
    for (mesh, mat, name) in [(ball_mesh, wear, "Ball"), (pedestal_mesh, stand, "Pedestal")] {
        let out = ed.execute(Command::MeshAdd(MeshAdd { key: None, mesh: Arc::new(mesh) })).map_err(|e| e.to_string())?;
        let key = first(out.created, "mesh.add")?;
        run(&mut ed, "scene.add_part", json!({"name": name, "mesh": key, "material": mat}))?;
    }
    let key = Transform::look_at(Vec3::new(-1.6, 2.2, 1.9), Vec3::new(0.0, 0.6, 0.0), Vec3::Y).map_err(|e| e.to_string())?;
    let trs = serde_json::to_value(Trs::from_matrix(&key.m).map_err(|e| e.to_string())?).map_err(|e| e.to_string())?;
    run(
        &mut ed,
        "scene.add_light",
        json!({"name": "Key", "transform": trs, "light": {
            "shape": {"kind": "area_rect", "width": 1.4, "height": 1.0},
            "power": 1500.0, "unit": "lumen", "colour": {"mode": "kelvin", "kelvin": 5600.0}
        }}),
    )?;
    run(
        &mut ed,
        "camera.set",
        json!({"index": 0, "values": {"position": [0.0, 1.0, 2.55], "target": [0.0, 0.57, 0.0], "up": [0.0, 1.0, 0.0], "focal_length_mm": 64.0, "sensor_width_mm": 36.0}}),
    )?;
    Ok(ed.into_document())
}

/// Renders a preset's thumbnail to PNG bytes.
pub(crate) fn render(preset: &Preset, size: u32) -> Result<Vec<u8>, String> {
    let mode = if procedurals_live() { GraphMode::Type } else { GraphMode::Flat };
    let material = preset.material(mode)?;
    let doc = scene(material, size)?;
    let snapshot = flatten(&doc);
    let threads = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(1);
    let mut r = Renderer::with_threads(snapshot, threads).map_err(|e| e.to_string())?;
    let never = AtomicBool::new(false);
    while r.stats().samples < SAMPLES {
        let n = (SAMPLES - r.stats().samples).min(8);
        r.render_pass(n, &never);
    }
    let image = r.develop(Some(fsh_denoise::DenoiseOptions { quality: fsh_render_cpu::DEFAULT_QUALITY, strength: 1.0 }));
    fsh_io::write_png_rgba8(image.width, image.height, &image.rgba8).map_err(|e| e.to_string())
}

fn work() {
    let (lock, cv) = queue();
    loop {
        let job = {
            let mut q = lock.lock().unwrap_or_else(|p| p.into_inner());
            loop {
                if let Some(j) = q.jobs.pop_front() {
                    q.states.insert(j.key.clone(), Status::Rendering);
                    break j;
                }
                q = cv.wait(q).unwrap_or_else(|p| p.into_inner());
            }
        };
        let outcome = path(&job.key.0, job.key.1).and_then(|p| {
            let png = render(&job.preset, job.key.1)?;
            locate::write_atomic(&p, &png).map_err(|e| format!("the thumbnail {} could not be written: {e}", p.display()))
        });
        let mut q = lock.lock().unwrap_or_else(|p| p.into_inner());
        match outcome {
            Ok(()) => {
                q.states.remove(&job.key);
            }
            Err(e) => {
                q.states.insert(job.key, Status::Failed(e));
            }
        }
        cv.notify_all();
    }
}

fn start_worker(q: &mut Queue) -> Result<(), String> {
    if q.worker {
        return Ok(());
    }
    if cfg!(target_arch = "wasm32") {
        return Err("thumbnails are rendered by the desktop engine".into());
    }
    std::thread::Builder::new()
        .name("formshot-thumbnails".into())
        .spawn(work)
        .map_err(|e| format!("the thumbnail worker could not start: {e}"))?;
    q.worker = true;
    Ok(())
}

/// The thumbnail's status, queueing a render when it is missing (and, with `retry`, when it failed before).
pub(crate) fn request(preset: &Preset, size: u32, retry: bool) -> Result<Status, String> {
    let file = path(&preset.sha256, size)?;
    let key: Key = (preset.sha256.clone(), size);
    let (lock, cv) = queue();
    let mut q = lock.lock().unwrap_or_else(|p| p.into_inner());
    match q.states.get(&key) {
        Some(Status::Failed(_)) if !retry => return Ok(q.states[&key].clone()),
        Some(s @ (Status::Queued | Status::Rendering)) => return Ok(s.clone()),
        _ => {}
    }
    if file.is_file() {
        return Ok(Status::Ready);
    }
    start_worker(&mut q)?;
    q.jobs.push_back(Job { key: key.clone(), preset: preset.clone() });
    q.states.insert(key, Status::Queued);
    cv.notify_all();
    Ok(Status::Queued)
}

/// Waits up to `limit` for a queued thumbnail; answers its status then.
pub(crate) fn wait(preset: &Preset, size: u32, limit: Duration) -> Result<Status, String> {
    let file = path(&preset.sha256, size)?;
    let key: Key = (preset.sha256.clone(), size);
    let end = Instant::now() + limit;
    let (lock, cv) = queue();
    let mut q = lock.lock().unwrap_or_else(|p| p.into_inner());
    loop {
        match q.states.get(&key) {
            Some(s @ Status::Failed(_)) => return Ok(s.clone()),
            Some(s @ (Status::Queued | Status::Rendering)) => {
                let left = end.saturating_duration_since(Instant::now());
                if left.is_zero() {
                    return Ok(s.clone());
                }
                q = cv.wait_timeout(q, left).unwrap_or_else(|p| p.into_inner()).0;
            }
            _ => return Ok(if file.is_file() { Status::Ready } else { Status::Failed("the thumbnail was not written".into()) }),
        }
    }
}
