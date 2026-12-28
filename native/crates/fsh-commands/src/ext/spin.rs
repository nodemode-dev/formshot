//! The spin viewer export: renders from a ring of generated cameras, a sprite sheet and a page that turns the
//! product (0.12.0).

use super::output::{queue_documents, Queued};
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_f32, get_str, get_u32, key_of};
use fsh_core::Vec3;
use fsh_scene::{ChangeLevel, Document, Editor};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Mutex, MutexGuard};

mod assemble;

const DEFAULT_COLUMNS: u32 = 36;
const MAX_COLUMNS: u32 = 360;
const MAX_ROWS: u32 = 36;
const MAX_FRAMES: u32 = 1296;
const DEFAULT_QUALITY: u32 = 85;
const DEFAULT_TILT: f64 = 20.0;
const MAX_ELEVATION: f64 = 89.0;
const MAX_SPRITE: u32 = 16384;
const DEFAULT_FPS: f32 = 12.0;
const DEFAULT_GIF_WIDTH: u32 = 1280;
const KEPT: usize = 64;
const NO_SPIN: &str = "the spin viewer export runs in the desktop app and the service's engine (this build has no threads or file system)";

fn export_schema() -> Value {
    let i = |min: u32, max: u32, d: &str| json!({"type": "integer", "minimum": min, "maximum": max, "description": d});
    let b = |d: &str| json!({"type": "boolean", "description": d});
    json!({"type": "object", "properties": {
        "folder": {"type": "string", "description": "Absolute folder the viewer is written to (index.html, spin.js, spin.css, manifest.json, manifest.js, the sprite sheet, frames/, and spin.mp4 and spin.gif unless turned off). It appears only when everything is written; an existing folder that is not empty is refused unless overwrite is true."},
        "columns": i(1, MAX_COLUMNS, "Views around the product per row (default 36: one every 10 degrees)"),
        "rows": i(1, MAX_ROWS, "Rows of views at different heights (default 1: the camera's own height)"),
        "elevation": {"type": "array", "items": {"type": "number", "minimum": -MAX_ELEVATION, "maximum": MAX_ELEVATION}, "minItems": 2, "maxItems": 2, "description": "[lowest, highest] camera elevation in degrees above the target, for rows above 1; the camera's own elevation plus and minus 20 when absent"},
        "start": {"type": "number", "minimum": -360, "maximum": 360, "default": 0, "description": "Degrees added to the camera's direction for the first column"},
        "width": i(1, 16384, "Frame width; the document's when absent"),
        "height": i(1, 16384, "Frame height; the document's when absent"),
        "samples": i(1, 1 << 20, "Samples per pixel of each frame; the document's when absent"),
        "seed": {"type": "integer", "minimum": 0, "description": "Sampler seed; the document's when absent"},
        "denoise": b("Denoise each frame with the document's denoiser settings; the document's render.denoise when absent"),
        "device": {"type": "string", "description": "cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent"},
        "format": {"type": "string", "enum": ["jpg", "jpeg", "png"], "default": "jpg", "description": "Frame and sprite sheet format"},
        "quality": i(1, 100, "jpg quality (default 85)"),
        "background": {"type": "string", "description": "document (the default: as the document renders it), transparent (png only) or a colour #rrggbb the product is rendered over; the page uses the colour too"},
        "sprite_max": i(256, MAX_SPRITE, "Longest side of the sprite sheet (default 16384); frames are scaled down evenly to fit, and the scale is written to the manifest"),
        "title": {"type": "string", "description": "Page title; the project's title when absent"},
        "inertia": b("The page keeps turning briefly after a drag is let go (default true)"),
        "video": b("Also write spin.mp4: one turn of the camera's own row as a movie, every view once in order (default true; needs ffmpeg, and without it the spin still finishes and movies says why)"),
        "gif": b("Also write spin.gif: the same turn as a looping GIF (default true; needs ffmpeg)"),
        "fps": {"type": "number", "exclusiveMinimum": 0, "maximum": 60, "description": "Frames per second of spin.mp4 and spin.gif (default 12: 36 views turn once in 3 seconds)"},
        "gif_width": i(64, 16384, "Widest spin.gif is (default 1280); frames are scaled down to it, never up"),
        "overwrite": b("Replace an existing folder"),
        "label": {"type": "string", "description": "Label of the frame jobs in the render queue (Spin when absent)"}
    }, "required": ["folder"], "additionalProperties": false})
}

fn id_schema() -> Value {
    json!({"type": "object", "properties": {"id": {"type": "integer", "minimum": 1, "description": "Spin export id from export.spin"}}, "required": ["id"], "additionalProperties": false})
}

fn status_schema() -> Value {
    json!({"type": "object", "properties": {"id": {"type": "integer", "minimum": 1, "description": "Spin export id from export.spin; every export of this session when absent"}}, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "export.spin",
        description: "Export a spin viewer: one final render per view of cameras generated around the active camera's target (at its distance, turning about world up; columns views per row, default 36, and rows at elevations over a range), each queued as a normal render job with its own camera, so the document never changes and no undo step is added. With a time shown (anim.seek) the turn starts from the pose shown. When every frame is written the engine makes the folder: frames/<row>_<column>.jpg (or png), a sprite sheet of every frame (scaled so no side passes sprite_max, its scale in the manifest), manifest.json and manifest.js, and index.html with spin.js and spin.css, a page that turns the product by dragging, touch or arrow keys and opens from the file system without a server, plus spin.mp4 and spin.gif, one turn of the camera's own row encoded by ffmpeg (12 frames a second by default). The folder appears only when complete. Poll export.spin_status for progress; export.spin_cancel stops it.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: export_schema,
    },
    ExtCommand {
        name: "export.spin_status",
        description: "Spin viewer exports of this session (or one by id): state (rendering, assembling, done, failed, stopping, cancelled), progress 0 to 1, frames rendered and assembled, the frame job ids in the render queue, the folder and, when done, the files written and the sprite sheet's size and scale.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: status_schema,
    },
    ExtCommand {
        name: "export.spin_cancel",
        description: "Cancel a spin viewer export: its queued frames are cancelled, a running frame stops between passes, and no folder is left behind (neither the folder asked for nor the hidden staging folder). Answers the export's status.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: id_schema,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "export.spin" => export(engine, st, args),
        "export.spin_status" => status(engine, args),
        "export.spin_cancel" => cancel(engine, args),
        _ => return None,
    })
}

/// What the product is rendered over.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(super) enum Background {
    Document,
    Transparent,
    Colour([f32; 3]),
}

impl Background {
    fn parse(s: Option<&str>) -> Result<Background> {
        let s = match s.map(str::trim) {
            None | Some("") | Some("document") => return Ok(Background::Document),
            Some("transparent") => return Ok(Background::Transparent),
            Some(s) => s,
        };
        let hex = s.strip_prefix('#').unwrap_or(s);
        let digit = |c: char| c.to_digit(16).map(|d| d as f32);
        let bad = || EngineError::args(format!("background \"{s}\" must be document, transparent or a colour #rrggbb"));
        let c: Vec<f32> = hex.chars().map(digit).collect::<Option<Vec<_>>>().ok_or_else(bad)?;
        match c.as_slice() {
            [r, g, b] => Ok(Background::Colour([r * 17.0 / 255.0, g * 17.0 / 255.0, b * 17.0 / 255.0])),
            [r1, r2, g1, g2, b1, b2] => Ok(Background::Colour([(r1 * 16.0 + r2) / 255.0, (g1 * 16.0 + g2) / 255.0, (b1 * 16.0 + b2) / 255.0])),
            _ => Err(bad()),
        }
    }

    pub(super) fn json(self) -> Value {
        match self {
            Background::Document => json!({"mode": "document", "colour": Value::Null}),
            Background::Transparent => json!({"mode": "transparent", "colour": Value::Null}),
            Background::Colour(c) => {
                let h = |v: f32| (v.clamp(0.0, 1.0) * 255.0).round() as u8;
                json!({"mode": "colour", "colour": format!("#{:02x}{:02x}{:02x}", h(c[0]), h(c[1]), h(c[2]))})
            }
        }
    }
}

/// One view of the spin: where it sits in the grid and its camera.
#[derive(Clone, Debug)]
pub(super) struct View {
    pub row: usize,
    pub column: usize,
    pub azimuth: f64,
    pub elevation: f64,
    pub position: Vec3,
    pub target: Vec3,
}

/// Everything the assembly needs, fixed when the export is queued.
pub(super) struct Plan {
    pub columns: usize,
    pub rows: usize,
    pub width: u32,
    pub height: u32,
    pub png: bool,
    pub quality: u8,
    pub background: Background,
    pub sprite_max: u32,
    pub title: String,
    pub inertia: bool,
    pub start_row: usize,
    pub distance: f64,
    pub views: Vec<View>,
    pub mp4: bool,
    pub gif: bool,
    pub fps: f32,
    pub gif_width: u32,
}

impl Plan {
    pub(super) fn extension(&self) -> &'static str {
        if self.png {
            "png"
        } else {
            "jpg"
        }
    }

    pub(super) fn frame_name(&self, v: &View) -> String {
        let digits = |n: usize| n.saturating_sub(1).to_string().len();
        format!("{:0rw$}_{:0cw$}", v.row, v.column, rw = digits(self.rows), cw = digits(self.columns))
    }
}

/// Where an export stands.
#[derive(Clone, Debug, PartialEq)]
pub(super) enum Phase {
    Rendering,
    Assembling,
    Done,
    Failed(String),
    Stopping(Option<String>),
    Cancelled,
}

impl Phase {
    fn name(&self) -> &'static str {
        match self {
            Phase::Rendering => "rendering",
            Phase::Assembling => "assembling",
            Phase::Done => "done",
            Phase::Failed(_) => "failed",
            Phase::Stopping(_) => "stopping",
            Phase::Cancelled => "cancelled",
        }
    }

    fn finished(&self) -> bool {
        matches!(self, Phase::Done | Phase::Failed(_) | Phase::Cancelled)
    }
}

pub(super) struct Progress {
    pub phase: Phase,
    pub rendered: usize,
    pub render_progress: f64,
    pub assembled: usize,
    pub files: Vec<String>,
    pub sprite: Value,
    pub movies: Value,
    pub finished_ms: Option<u64>,
}

/// One export of this session.
pub(super) struct Spin {
    pub id: u64,
    owner: usize,
    pub folder: PathBuf,
    pub staging: PathBuf,
    pub overwrite: bool,
    pub plan: Plan,
    jobs: Vec<u64>,
    pub stop: AtomicBool,
    pub progress: Mutex<Progress>,
    created_ms: u64,
}

impl Spin {
    pub(super) fn lock(&self) -> MutexGuard<'_, Progress> {
        self.progress.lock().unwrap_or_else(|p| p.into_inner())
    }

    pub(super) fn render_dir(&self) -> PathBuf {
        self.staging.join("render")
    }
}

static SPINS: Mutex<Vec<Arc<Spin>>> = Mutex::new(Vec::new());
static NEXT: AtomicU64 = AtomicU64::new(1);

fn spins() -> MutexGuard<'static, Vec<Arc<Spin>>> {
    SPINS.lock().unwrap_or_else(|p| p.into_inner())
}

fn owner(engine: &Engine) -> usize {
    engine.queue() as *const _ as usize
}

pub(super) fn now_ms() -> u64 {
    std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_millis() as u64).unwrap_or(0)
}

fn bad(m: impl Into<String>) -> EngineError {
    EngineError::args(m.into())
}

fn count(args: &Value, k: &str, default: u32, max: u32) -> Result<u32> {
    match get_u32(args, k)? {
        None => Ok(default),
        Some(n) if (1..=max).contains(&n) => Ok(n),
        Some(n) => Err(bad(format!("{k} must be 1 to {max}, got {n}"))),
    }
}

fn elevations(args: &Value, rows: usize, base: f64) -> Result<Vec<f64>> {
    if rows == 1 {
        if args.get("elevation").is_some_and(|v| !v.is_null()) {
            return Err(bad("elevation needs rows above 1 (one row keeps the camera's own elevation)"));
        }
        return Ok(vec![base]);
    }
    let (lo, hi) = match args.get("elevation") {
        None | Some(Value::Null) => ((base - DEFAULT_TILT).max(-80.0), (base + DEFAULT_TILT).min(80.0)),
        Some(Value::Array(a)) if a.len() == 2 => {
            let n = |v: &Value| v.as_f64().filter(|f| f.is_finite() && f.abs() <= MAX_ELEVATION).ok_or_else(|| bad(format!("elevation holds two angles from -{MAX_ELEVATION} to {MAX_ELEVATION} degrees")));
            (n(&a[0])?, n(&a[1])?)
        }
        Some(_) => return Err(bad("elevation must be [lowest, highest] in degrees")),
    };
    if lo >= hi {
        return Err(bad(format!("elevation [{lo}, {hi}] must rise: give the lowest angle first")));
    }
    Ok((0..rows).map(|r| lo + (hi - lo) * r as f64 / (rows - 1) as f64).collect())
}

fn views(doc: &Document, args: &Value, columns: usize, rows: usize) -> Result<(Vec<View>, usize, f64)> {
    let cam = doc.active_camera();
    let (p, t) = (cam.position, cam.target);
    let o = [(p.x - t.x) as f64, (p.y - t.y) as f64, (p.z - t.z) as f64];
    let distance = (o[0] * o[0] + o[1] * o[1] + o[2] * o[2]).sqrt();
    if !(distance.is_finite() && distance > 1.0e-6) {
        return Err(bad("the active camera sits on its target, so there is no distance to turn around"));
    }
    let base_el = (o[1] / distance).clamp(-1.0, 1.0).asin().to_degrees().clamp(-MAX_ELEVATION, MAX_ELEVATION);
    let base_az = if o[0].abs() + o[2].abs() > 1.0e-9 { o[0].atan2(o[2]).to_degrees() } else { 0.0 };
    let start = get_f32(args, "start")?.map_or(0.0, f64::from);
    if !start.is_finite() || start.abs() > 360.0 {
        return Err(bad("start must be -360 to 360 degrees"));
    }
    let els = elevations(args, rows, base_el)?;
    let start_row = els.iter().enumerate().min_by(|a, b| (a.1 - base_el).abs().total_cmp(&(b.1 - base_el).abs())).map_or(0, |(i, _)| i);
    let mut out = Vec::with_capacity(rows * columns);
    for (row, el) in els.iter().enumerate() {
        for column in 0..columns {
            let azimuth = start + 360.0 * column as f64 / columns as f64;
            let (a, e) = ((base_az + azimuth).to_radians(), el.to_radians());
            let d = [e.cos() * a.sin(), e.sin(), e.cos() * a.cos()];
            let position = Vec3::new((t.x as f64 + distance * d[0]) as f32, (t.y as f64 + distance * d[1]) as f32, (t.z as f64 + distance * d[2]) as f32);
            out.push(View { row, column, azimuth, elevation: *el, position, target: t });
        }
    }
    Ok((out, start_row, distance))
}

fn with_camera(doc: &Document, v: &View) -> Result<Document> {
    let mut ed = Editor::new(doc.clone());
    let p = v.position;
    let t = v.target;
    ed.dispatch("camera.set", json!({"index": doc.active_camera_index(), "values": {"position": [p.x, p.y, p.z], "target": [t.x, t.y, t.z], "up": [0.0, 1.0, 0.0]}}))?;
    Ok(ed.into_document())
}

fn staging_of(folder: &Path, id: u64) -> Result<PathBuf> {
    let parent = folder.parent().filter(|p| !p.as_os_str().is_empty()).ok_or_else(|| bad(format!("folder \"{}\" needs a parent folder", folder.display())))?;
    let name = folder.file_name().and_then(|n| n.to_str()).filter(|n| !n.is_empty() && *n != "..").ok_or_else(|| bad(format!("folder \"{}\" needs a name", folder.display())))?;
    Ok(parent.join(format!(".{name}.spin-{id}.part")))
}

pub(super) fn occupied(folder: &Path) -> bool {
    match std::fs::read_dir(folder) {
        Ok(mut d) => d.next().is_some(),
        Err(_) => folder.exists(),
    }
}

fn export(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::Render { code: "unsupported", message: NO_SPIN.into() });
    }
    sync_all(engine);
    let folder = get_str(args, "folder").filter(|f| !f.trim().is_empty()).ok_or_else(|| bad("export.spin needs folder (an absolute folder path)"))?;
    let folder = PathBuf::from(folder);
    if !folder.is_absolute() {
        return Err(bad(format!("folder \"{}\" must be an absolute path", folder.display())));
    }
    let overwrite = get_bool(args, "overwrite").unwrap_or(false);
    if folder.is_file() {
        return Err(bad(format!("{} is a file, not a folder", folder.display())));
    }
    if !overwrite && occupied(&folder) {
        return Err(bad(format!("{} exists and is not empty; pick another folder or pass overwrite true", folder.display())));
    }
    if spins().iter().any(|s| s.folder == folder && !s.lock().phase.finished()) {
        return Err(EngineError::state(format!("a spin export into {} is already running", folder.display())));
    }
    let columns = count(args, "columns", DEFAULT_COLUMNS, MAX_COLUMNS)? as usize;
    let rows = count(args, "rows", 1, MAX_ROWS)? as usize;
    if (columns * rows) as u32 > MAX_FRAMES {
        return Err(bad(format!("{columns} columns by {rows} rows is {} frames; the most is {MAX_FRAMES}", columns * rows)));
    }
    let png = match get_str(args, "format").map(str::to_ascii_lowercase).as_deref() {
        None | Some("jpg") | Some("jpeg") => false,
        Some("png") => true,
        Some(f) => return Err(bad(format!("format \"{f}\" is not one of jpg, png"))),
    };
    let quality = count(args, "quality", DEFAULT_QUALITY, 100)? as u8;
    let background = Background::parse(get_str(args, "background"))?;
    if background == Background::Transparent && !png {
        return Err(bad("a transparent background needs format png (jpg has no alpha)"));
    }
    let sprite_max = match get_u32(args, "sprite_max")? {
        None => MAX_SPRITE,
        Some(n) if (256..=MAX_SPRITE).contains(&n) => n,
        Some(n) => return Err(bad(format!("sprite_max must be 256 to {MAX_SPRITE}, got {n}"))),
    };
    let fps = get_f32(args, "fps")?.unwrap_or(DEFAULT_FPS);
    if !(fps > 0.0 && fps <= 60.0) {
        return Err(bad(format!("fps must be above 0 and at most 60, got {fps}")));
    }
    let gif_width = match get_u32(args, "gif_width")? {
        None => DEFAULT_GIF_WIDTH,
        Some(n) if (64..=16384).contains(&n) => n,
        Some(n) => return Err(bad(format!("gif_width must be 64 to 16384, got {n}"))),
    };
    let mut doc = st.editor.evaluated().into_owned();
    if st.editor.time().is_some() && doc.data().animation.moves() {
        let mut ed = Editor::new(doc);
        ed.dispatch("anim.clear", json!({"all": true}))?;
        doc = ed.into_document();
    }
    let (list, start_row, distance) = views(&doc, args, columns, rows)?;
    let title = match get_str(args, "title").map(str::trim).filter(|t| !t.is_empty()) {
        Some(t) => t.to_string(),
        None => match doc.info().name.trim() {
            "" => st.path.as_deref().map(crate::engine::title_from).unwrap_or_else(|| "Untitled".into()),
            t => t.to_string(),
        },
    };
    let id = NEXT.fetch_add(1, Ordering::SeqCst);
    let staging = staging_of(&folder, id)?;
    if staging.exists() {
        std::fs::remove_dir_all(&staging).map_err(|e| EngineError::File(format!("cannot clear {}: {e}", staging.display())))?;
    }
    let plan_stub = Plan { columns, rows, width: 0, height: 0, png, quality, background, sprite_max, title, inertia: get_bool(args, "inertia").unwrap_or(true),
        start_row,
        distance,
        views: list,
        mp4: get_bool(args, "video").unwrap_or(true),
        gif: get_bool(args, "gif").unwrap_or(true),
        fps,
        gif_width,
    };
    let label = get_str(args, "label").map(str::trim).filter(|l| !l.is_empty()).unwrap_or("Spin").to_string();
    let mut items = Vec::with_capacity(plan_stub.views.len());
    for v in &plan_stub.views {
        items.push(Queued { doc: with_camera(&doc, v)?, label: format!("{label} {}", plan_stub.frame_name(v)), tokens: BTreeMap::new(), time: None, measure: None });
    }
    let mut q = json!({
        "folder": staging.join("render").to_string_lossy(),
        "format": "png",
        "depth": 8,
        "name": "{frame}",
        "frame": 1,
        "overwrite": true,
        "passes": [],
        "transparent": background != Background::Document,
    });
    for k in ["width", "height", "samples", "seed", "denoise", "device"] {
        if let Some(v) = args.get(k).filter(|v| !v.is_null()) {
            q[k] = v.clone();
        }
    }
    let answer = queue_documents(engine, st, &q, items)?;
    let jobs: Vec<u64> = answer["ids"].as_array().into_iter().flatten().filter_map(Value::as_u64).collect();
    let first = answer["jobs"].as_array().and_then(|a| a.first()).cloned().unwrap_or(Value::Null);
    let plan = Plan { width: first["width"].as_u64().unwrap_or(0) as u32, height: first["height"].as_u64().unwrap_or(0) as u32, ..plan_stub };
    let spin = Arc::new(Spin {
        id,
        owner: owner(engine),
        folder,
        staging,
        overwrite,
        plan,
        jobs,
        stop: AtomicBool::new(false),
        progress: Mutex::new(Progress { phase: Phase::Rendering, rendered: 0, render_progress: 0.0, assembled: 0, files: Vec::new(), sprite: Value::Null, movies: Value::Null, finished_ms: None }),
        created_ms: now_ms(),
    });
    let worker = Arc::clone(&spin);
    let started = std::thread::Builder::new().name("fsh-spin".into()).spawn(move || assemble::watch(&worker));
    if let Err(e) = started {
        for id in &spin.jobs {
            let _ = engine.queue().cancel(*id);
        }
        return Err(EngineError::state(format!("the spin export could not start: {e}")));
    }
    {
        let mut all = spins();
        all.push(Arc::clone(&spin));
        while all.len() > KEPT {
            match all.iter().position(|s| s.lock().phase.finished()) {
                Some(i) => {
                    all.remove(i);
                }
                None => break,
            }
        }
    }
    let mut out = spin_json(&spin);
    out["ok"] = json!(true);
    out["change"] = json!("none");
    out["queue"] = answer["queue"].clone();
    Ok(out)
}

fn find(engine: &Engine, id: u64) -> Result<Arc<Spin>> {
    let me = owner(engine);
    spins().iter().find(|s| s.id == id && s.owner == me).cloned().ok_or_else(|| bad(format!("there is no spin export {id} in this session")))
}

fn spin_id(args: &Value) -> Result<u64> {
    args.get("id").and_then(key_of).ok_or_else(|| bad("needs id (a spin export id from export.spin)"))
}

/// Frame jobs: how many are done, their mean progress, whether all have stopped, and the first that failed or was
/// cancelled or removed.
fn frames(engine: &Engine, spin: &Spin) -> (usize, f64, bool, Option<(bool, String)>) {
    let (mut done, mut sum, mut all_stopped, mut trouble) = (0usize, 0.0f64, true, None);
    for (id, v) in spin.jobs.iter().zip(&spin.plan.views) {
        let j = match engine.queue().job(*id) {
            Ok(j) => j,
            Err(_) => {
                sum += 1.0;
                trouble.get_or_insert((false, format!("frame {} (job {id}) was removed from the render queue", spin.plan.frame_name(v))));
                continue;
            }
        };
        match j["state"].as_str().unwrap_or("") {
            "done" => {
                done += 1;
                sum += 1.0;
            }
            "failed" => {
                sum += 1.0;
                let why = j["error"]["message"].as_str().unwrap_or("it failed");
                trouble.get_or_insert((true, format!("frame {} (job {id}) failed: {why}", spin.plan.frame_name(v))));
            }
            "cancelled" => {
                sum += 1.0;
                trouble.get_or_insert((false, format!("frame {} (job {id}) was cancelled", spin.plan.frame_name(v))));
            }
            _ => {
                all_stopped = false;
                sum += j["progress"].as_f64().unwrap_or(0.0);
            }
        }
    }
    (done, sum / spin.jobs.len().max(1) as f64, all_stopped, trouble)
}

fn cancel_jobs(engine: &Engine, spin: &Spin) {
    for id in &spin.jobs {
        if engine.queue().job(*id).is_ok_and(|j| !matches!(j["state"].as_str(), Some("done" | "failed" | "cancelled"))) {
            let _ = engine.queue().cancel(*id);
        }
    }
}

/// Brings an export up to date with its frame jobs: progress while rendering, a failed or cancelled frame stops
/// the export, and a stopping export is cleaned away once every frame job has stopped.
fn sync(engine: &Engine, spin: &Spin) {
    let (done, mean, all_stopped, trouble) = frames(engine, spin);
    let mut stop_now = false;
    {
        let mut p = spin.lock();
        match p.phase.clone() {
            Phase::Rendering => {
                p.rendered = done;
                p.render_progress = mean;
                if let Some((failed, why)) = trouble {
                    spin.stop.store(true, Ordering::SeqCst);
                    p.phase = Phase::Stopping(failed.then_some(why));
                    stop_now = true;
                }
            }
            Phase::Stopping(_) => stop_now = true,
            _ => {}
        }
    }
    if !stop_now {
        return;
    }
    cancel_jobs(engine, spin);
    let all_stopped = all_stopped || frames(engine, spin).2;
    if all_stopped {
        let _ = std::fs::remove_dir_all(&spin.staging);
        let mut p = spin.lock();
        if let Phase::Stopping(why) = p.phase.clone() {
            p.phase = match why {
                Some(m) => Phase::Failed(m),
                None => Phase::Cancelled,
            };
            p.finished_ms = Some(now_ms());
        }
    }
}

fn sync_all(engine: &Engine) {
    let me = owner(engine);
    let mine: Vec<Arc<Spin>> = spins().iter().filter(|s| s.owner == me).cloned().collect();
    for s in mine {
        sync(engine, &s);
    }
}

/// Frame jobs of the exports still rendering, which the queue must keep.
pub(super) fn needed_jobs(engine: &Engine) -> Vec<u64> {
    sync_all(engine);
    let me = owner(engine);
    spins().iter().filter(|s| s.owner == me && matches!(s.lock().phase, Phase::Rendering)).flat_map(|s| s.jobs.iter().copied()).collect()
}

fn spin_json(spin: &Spin) -> Value {
    let p = spin.lock();
    let n = spin.plan.views.len().max(1);
    let progress = match p.phase {
        Phase::Rendering => 0.9 * p.render_progress,
        Phase::Assembling => 0.9 + 0.1 * p.assembled as f64 / n as f64,
        Phase::Done => 1.0,
        _ => 0.9 * p.render_progress,
    };
    json!({
        "id": spin.id,
        "state": p.phase.name(),
        "progress": (progress.clamp(0.0, 1.0) * 1000.0).round() / 1000.0,
        "error": match &p.phase { Phase::Failed(m) => Value::String(m.clone()), _ => Value::Null },
        "folder": spin.folder.to_string_lossy(),
        "staging": spin.staging.to_string_lossy(),
        "columns": spin.plan.columns,
        "rows": spin.plan.rows,
        "frames": spin.plan.views.len(),
        "rendered": p.rendered,
        "assembled": p.assembled,
        "width": spin.plan.width,
        "height": spin.plan.height,
        "format": spin.plan.extension(),
        "background": spin.plan.background.json(),
        "title": spin.plan.title,
        "jobs": spin.jobs,
        "files": p.files,
        "sprite": p.sprite,
        "movies": p.movies,
        "index": (p.phase == Phase::Done).then(|| spin.folder.join("index.html").to_string_lossy().into_owned()),
        "created_ms": spin.created_ms,
        "finished_ms": p.finished_ms,
    })
}

fn status(engine: &Engine, args: &Value) -> Result<Value> {
    super::matimport::check_keys(args, &["id"])?;
    sync_all(engine);
    if args.get("id").is_some_and(|v| !v.is_null()) {
        let spin = find(engine, spin_id(args)?)?;
        return Ok(spin_json(&spin));
    }
    let me = owner(engine);
    let mine: Vec<Arc<Spin>> = spins().iter().filter(|s| s.owner == me).cloned().collect();
    let list: Vec<Value> = mine.iter().map(|s| spin_json(s)).collect();
    Ok(json!({"exports": list}))
}

fn wait(mut until: impl FnMut() -> bool) {
    let t0 = std::time::Instant::now();
    while !until() && t0.elapsed() < std::time::Duration::from_secs(10) {
        std::thread::sleep(std::time::Duration::from_millis(40));
    }
}

fn cancel(engine: &Engine, args: &Value) -> Result<Value> {
    super::matimport::check_keys(args, &["id"])?;
    let spin = find(engine, spin_id(args)?)?;
    sync(engine, &spin);
    let assembling = {
        let mut p = spin.lock();
        match p.phase {
            Phase::Rendering => {
                spin.stop.store(true, Ordering::SeqCst);
                p.phase = Phase::Stopping(None);
                false
            }
            Phase::Assembling => {
                spin.stop.store(true, Ordering::SeqCst);
                true
            }
            Phase::Stopping(_) => false,
            Phase::Done => return Err(EngineError::state(format!("spin export {} is done; its folder is {}", spin.id, spin.folder.display()))),
            Phase::Failed(_) | Phase::Cancelled => return Ok(spin_json(&spin)),
        }
    };
    if assembling {
        wait(|| spin.lock().phase.finished());
    } else {
        cancel_jobs(engine, &spin);
        wait(|| frames(engine, &spin).2);
        sync(engine, &spin);
    }
    Ok(spin_json(&spin))
}
