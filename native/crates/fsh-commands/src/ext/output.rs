//! Final renders: the queue, passes and image files (0.8.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_str, get_u32, key_of};
use fsh_scene::{BackgroundMode, ChangeLevel, Document, PassClass, PassKind, Passes};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::sync::atomic::AtomicBool;
use std::sync::Arc;

pub(crate) mod denoise;
mod files;
mod naming;
mod queue;
#[cfg(not(target_arch = "wasm32"))]
mod renderer;
#[cfg(not(target_arch = "wasm32"))]
mod run;
mod spec;
mod thumb;

pub(crate) use queue::Queue;

const NO_QUEUE: &str = "the render queue runs in the desktop app and the service's engine (this build has no threads or file system)";

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn id_schema() -> Value {
    json!({"type": "object", "properties": {"id": {"type": "integer", "minimum": 1, "description": "Job id from render.queue_list"}}, "required": ["id"], "additionalProperties": false})
}

fn move_schema() -> Value {
    json!({"type": "object", "properties": {
        "id": {"type": "integer", "minimum": 1, "description": "Job id from render.queue_list"},
        "index": {"type": "integer", "minimum": 0, "description": "New position in the list (clamped)"}
    }, "required": ["id", "index"], "additionalProperties": false})
}

fn pause_schema() -> Value {
    json!({"type": "object", "properties": {"paused": {"type": "boolean", "description": "True holds new jobs back; the running job finishes"}}, "required": ["paused"], "additionalProperties": false})
}

pub(crate) fn add_schema() -> Value {
    let mut passes: Vec<&str> = PassKind::ALL.iter().map(|k| k.name()).collect();
    passes.extend(Passes::GROUPS);
    let s = |d: &str| json!({"type": "string", "description": d});
    let i = |min: u32, max: u32, d: &str| json!({"type": "integer", "minimum": min, "maximum": max, "description": d});
    let b = |d: &str| json!({"type": "boolean", "description": d});
    json!({"type": "object", "properties": {
        "folder": s("Absolute output folder; created when missing. The engine writes nowhere else."),
        "project": s("Path of a saved .fshot project to render instead of the current document (read when the job starts)"),
        "camera": {"anyOf": [{"type": "integer", "minimum": 0}, {"type": "string"}], "description": "Camera index, camera name, active (the default: the document's camera as it is now) or all (one job per camera)"},
        "width": i(1, 16384, "Output width; the document's when absent"),
        "height": i(1, 16384, "Output height; the document's when absent"),
        "samples": i(1, 1 << 20, "Samples per pixel; the document's when absent"),
        "seed": {"type": "integer", "minimum": 0, "description": "Sampler seed; the document's when absent"},
        "passes": {"type": "array", "items": {"type": "string", "enum": passes}, "description": "Passes written beside the beauty (names or groups); the document's render.passes when absent"},
        "ao_distance": {"type": "number", "exclusiveMinimum": 0, "maximum": 1000, "description": "Reach of the ambient_occlusion pass in metres"},
        "denoise": b("Denoise the beauty with the document's render.denoising (denoiser, quality_final, strength); the document's render.denoise when absent"),
        "transparent": b("Transparent background; the document's background when absent"),
        "alpha": b("Write an alpha channel with the beauty; on for a transparent background when absent (never in jpeg)"),
        "device": s("cpu, gpu (the best adapter) or gpu:<n>; the session's render device when absent. A GPU that cannot render the scene falls back to the CPU with a note."),
        "format": {"type": "string", "enum": ["exr", "psd", "png", "jpeg", "tiff"], "default": "png", "description": "exr: one multi-layer OpenEXR (scene-linear ACEScg); psd: one layered Photoshop file; png, jpeg, tiff: one file per pass"},
        "name": s("File name template without extension; tokens {project} {camera} {pass} {date} {time} {frame} {job} {width} {height} {samples}; default {project}_{camera}_{pass}"),
        "depth": {"type": "integer", "enum": [8, 16], "default": 8, "description": "Bits per channel of png, psd and integer tiff"},
        "float": b("tiff only: 32-bit float scene-linear instead of display-referred integers"),
        "quality": i(1, 100, "jpeg quality (default 90)"),
        "compression": s("exr: none, zips, zip (default), piz; tiff: none, deflate (default); psd: raw, rle, zip (default)"),
        "precision": {"type": "string", "enum": ["half", "float"], "default": "half", "description": "exr colour precision (depth, position, ids and Cryptomatte are always float)"},
        "overwrite": b("Replace existing files; otherwise _2, _3, ... is added"),
        "frame": {"type": "integer", "minimum": 0, "default": 1, "description": "Value of the {frame} token (4 digits)"},
        "measurements": {"type": "boolean", "default": false, "description": "Draw the document's visible measurements into the beauty (lines, end ticks and labels, as measure.render does; pinhole and orthographic cameras)"},
        "label": s("Free text shown in the list")
    }, "required": ["folder"], "additionalProperties": false})
}

fn thumbnail_schema() -> Value {
    json!({"type": "object", "properties": {
        "path": {"type": "string", "description": "Absolute path of a finished output file (png, jpeg, exr, psd, tiff)"},
        "size": {"type": "integer", "minimum": 16, "maximum": 1024, "default": 256, "description": "Longest side of the thumbnail"}
    }, "required": ["path"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "render.passes",
        description: "The render passes the engine can write beside the beauty (name, class, channels, whether it is scene-linear, how it is sampled, description), which of them the document asks for, and the occlusion distance. Ask for passes with render.set_settings values.passes (a list of pass names or the group names all, light, data, id and cryptomatte).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "render.queue_add",
        description: "Queue a final render of the current document (as it is now) or of a saved project: camera (index, name, active or all), size, samples, passes, denoise, device, output folder, file name template and format (one multi-layer exr, one layered psd, or one png, jpeg or tiff per pass); measurements true draws the visible measurements into the beauty. Jobs render one at a time in the background while the viewport keeps working; files appear only when complete. Answers the new jobs and the queue.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: add_schema,
    },
    ExtCommand {
        name: "render.queue_list",
        description: "The render queue in run order: each job's state (queued, running, writing, done, failed, cancelled), progress, samples, device, files written and error, whether the queue is paused, and a revision that moves on every change (poll this for progress).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "render.queue_cancel",
        description: "Cancel a queued job, or stop a running one between tiles; nothing is left under a final file name. Answers the job.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: id_schema,
    },
    ExtCommand {
        name: "render.queue_remove",
        description: "Remove a job from the queue (a running job is cancelled first). A finished job whose frame a movie or spin export still being made needs is kept, and the call is refused. Answers the queue.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: id_schema,
    },
    ExtCommand {
        name: "render.queue_move",
        description: "Move a queued job to another position in the run order. Answers the queue.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: move_schema,
    },
    ExtCommand {
        name: "render.queue_clear",
        description: "Remove every done, failed and cancelled job from the queue, keeping the finished frames that a movie or spin export still being made needs. Answers the queue.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: no_args,
    },
    ExtCommand {
        name: "render.queue_pause",
        description: "Hold new jobs back (paused true; the running job finishes) or let the queue run again. Answers the queue.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: pause_schema,
    },
    ExtCommand {
        name: "render.output_formats",
        description: "The output formats of render.queue_add with their options and defaults, the file name tokens, the default name template and the pass names.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "render.output_thumbnail",
        description: "A small PNG (png_base64) of a finished output file (png, jpeg, single-part exr, psd composite, tiff first page), scene-linear files shown with the sRGB curve.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: thumbnail_schema,
    },
];

fn class_name(c: PassClass) -> &'static str {
    match c {
        PassClass::Light => "light",
        PassClass::Data => "data",
        PassClass::Id => "id",
        PassClass::Cryptomatte => "cryptomatte",
    }
}

fn sampling(k: PassKind) -> &'static str {
    match k {
        PassKind::Depth | PassKind::Position | PassKind::Roughness | PassKind::Uv | PassKind::ObjectId | PassKind::MaterialId => "first sample",
        PassKind::Normal | PassKind::Albedo => "mean over samples that hit",
        PassKind::SampleCount => "count",
        PassKind::CryptoObject | PassKind::CryptoMaterial => "coverage over every sample",
        _ => "mean over samples",
    }
}

fn passes_json(st: &State) -> Value {
    let rs = st.editor.document().render_settings();
    let list: Vec<Value> = PassKind::ALL
        .iter()
        .map(|k| {
            json!({
                "name": k.name(),
                "class": class_name(k.class()),
                "channels": k.channels(),
                "scene_linear": matches!(k.class(), PassClass::Light | PassClass::Data),
                "sampling": sampling(*k),
                "description": k.description(),
                "asked": rs.passes.contains(*k),
            })
        })
        .collect();
    json!({
        "passes": list,
        "asked": rs.passes.iter().map(|k| k.name()).collect::<Vec<_>>(),
        "ao_distance": rs.ao_distance,
        "light_sum": PassKind::LIGHT.iter().map(|k| k.name()).collect::<Vec<_>>(),
        "groups": Passes::GROUPS.iter().map(|g| (g.to_string(), json!(Passes::group(g).map(|p| p.iter().map(|k| k.name()).collect::<Vec<_>>())))).collect::<serde_json::Map<_, _>>(),
        "cryptomatte": {"version": "1.2", "hash": "MurmurHash3_32", "conversion": "uint32_to_float32", "ranks": 6, "layers": ["CryptoObject", "CryptoMaterial"]},
    })
}

fn job_id(args: &Value) -> Result<u64> {
    args.get("id").and_then(key_of).ok_or_else(|| EngineError::args("needs id (a job id from render.queue_list)"))
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    let q = engine.queue();
    Some(match name {
        "render.passes" => Ok(passes_json(st)),
        "render.queue_add" => add(engine, st, args),
        "render.queue_list" => Ok(q.list()),
        "render.queue_cancel" => job_id(args).and_then(|id| q.cancel(id)),
        "render.queue_remove" => job_id(args).and_then(|id| q.remove(id, &super::spin::needed_jobs(engine))),
        "render.queue_move" => job_id(args).and_then(|id| {
            let index = get_u32(args, "index")?.ok_or_else(|| EngineError::args("render.queue_move needs index"))?;
            q.move_to(id, index as usize)
        }),
        "render.queue_clear" => Ok(q.clear(&super::spin::needed_jobs(engine))),
        "render.queue_pause" => match get_bool(args, "paused") {
            Some(p) => Ok(q.pause(p)),
            None => Err(EngineError::args("render.queue_pause needs paused (true or false)")),
        },
        "render.output_formats" => Ok(formats_json()),
        "render.output_thumbnail" => thumbnail(args),
        _ => return None,
    })
}

fn thumbnail(args: &Value) -> Result<Value> {
    let path = get_str(args, "path").filter(|p| !p.is_empty()).ok_or_else(|| EngineError::args("render.output_thumbnail needs path"))?;
    let size = get_u32(args, "size")?.unwrap_or(256).clamp(16, 1024);
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::File(format!("{path} cannot be read: this build has no file system")));
    }
    let t = thumb::thumbnail(std::path::Path::new(path), size).map_err(EngineError::File)?;
    Ok(json!({
        "png_base64": crate::util::base64(&t.png), "width": t.width, "height": t.height,
        "source_width": t.source_width, "source_height": t.source_height, "format": t.format,
    }))
}

fn formats_json() -> Value {
    let f = |name: &str, ext: &str, layered: bool, linear: bool, options: Value| {
        json!({"name": name, "extension": ext, "layered": layered, "scene_linear": linear, "options": options})
    };
    json!({
        "formats": [
            f("exr", "exr", true, true, json!({"compression": ["zip", ["none", "zips", "zip", "piz"]], "precision": ["half", ["half", "float"]]})),
            f("psd", "psd", true, false, json!({"depth": [8, [8, 16]], "compression": ["zip", ["raw", "rle", "zip"]]})),
            f("png", "png", false, false, json!({"depth": [8, [8, 16]]})),
            f("jpeg", "jpg", false, false, json!({"quality": [90, [1, 100]]})),
            f("tiff", "tif", false, false, json!({"depth": [8, [8, 16]], "float": [false, [false, true]], "compression": ["deflate", ["none", "deflate"]]})),
        ],
        "tokens": naming::TOKENS,
        "default_name": naming::DEFAULT_NAME,
        "passes": PassKind::ALL.iter().map(|k| k.name()).collect::<Vec<_>>(),
        "groups": Passes::GROUPS,
    })
}

fn device_arg(args: &Value, st: &State) -> Result<String> {
    match get_str(args, "device") {
        None => Ok(st.device.clone()),
        Some(d) if d == "cpu" || d == "gpu" || d.strip_prefix("gpu:").is_some_and(|n| n.parse::<usize>().is_ok()) => Ok(d.to_string()),
        Some(d) => Err(EngineError::args(format!("device must be cpu, gpu or gpu:<n>, got \"{d}\""))),
    }
}

fn new_job(spec: queue::Spec, label: &str, p: Option<&spec::Prepared>, title: &str, path: Option<String>, camera: (usize, String)) -> queue::Job {
    let snap = p.map(|p| &p.snapshot);
    queue::Job {
        id: 0,
        label: label.to_string(),
        state: queue::JobState::Queued,
        cancel: Arc::new(AtomicBool::new(false)),
        remove_when_stopped: false,
        progress: 0.0,
        samples_done: 0,
        samples: p.map_or(0, |p| p.samples),
        width: snap.map_or(0, |s| s.render.width),
        height: snap.map_or(0, |s| s.render.height),
        title: title.to_string(),
        source_path: path,
        camera_index: camera.0,
        camera_name: camera.1,
        passes: snap.map_or_else(Vec::new, |s| s.render.passes.iter().map(|k| k.name().to_string()).collect()),
        denoise: p.is_some_and(|p| p.denoise),
        transparent: snap.is_some_and(|s| s.environment.background == BackgroundMode::Transparent),
        drew: None,
        backend: None,
        note: None,
        denoiser: None,
        files: Vec::new(),
        error: None,
        created_ms: naming::now_ms(),
        started_ms: None,
        finished_ms: None,
        seconds: 0.0,
        warnings: p.map_or_else(Vec::new, |p| p.warnings.clone()),
        spec: Arc::new(spec),
    }
}

/// render.queue_add: one job per camera asked; the current document is captured now, a project is read now to check
/// the arguments and again when its job starts.
fn add(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::Render { code: "unsupported", message: NO_QUEUE.into() });
    }
    {
        let output = spec::output(args)?;
        let overrides = spec::overrides(args)?;
        let pick = spec::pick(args)?;
        let device = device_arg(args, st)?;
        let label = get_str(args, "label").unwrap_or("");
        let failed = engine.failed_devices();
        let threads = st.threads;
        let mut jobs = Vec::new();
        let spec_for = |k: usize, source: spec::Source, pick: spec::Pick| {
            let mut out = output.clone();
            out.frame = output.frame + k as u32;
            queue::Spec { source, pick, overrides: overrides.clone(), device: device.clone(), threads, failed: failed.clone(), output: out }
        };
        if let Some(path) = get_str(args, "project").filter(|p| !p.trim().is_empty()) {
            let path = std::path::PathBuf::from(path);
            let (project, _) = fsh_format::load_file(&path)?;
            let doc = &project.document;
            let title = if doc.info().name.trim().is_empty() { crate::engine::title_from(&path) } else { doc.info().name.clone() };
            let measure = get_bool(args, "measurements").unwrap_or(false).then(|| crate::ext::measure::drawing(doc)).flatten();
            for (k, i) in spec::cameras(doc, &pick)?.into_iter().enumerate() {
                let (snapshot, samples, denoise, name) = spec::scene(doc, i, &overrides)?;
                let shown = spec::Prepared { snapshot, env: None, textures: None, ies: Vec::new(), samples, denoise, camera_index: i, camera_name: name.clone(), title: title.clone(), warnings: Vec::new() };
                let mut s = spec_for(k, spec::Source::Project(path.clone()), spec::Pick::Index(i));
                s.output.measure = measure.clone();
                jobs.push(new_job(s, label, Some(&shown), &title, Some(path.to_string_lossy().into_owned()), (i, name)));
            }
        } else {
            let doc = st.editor.document().clone();
            let time = st.editor.time();
            return queue_documents(engine, st, args, vec![Queued { doc, label: label.to_string(), tokens: BTreeMap::new(), time, measure: None }]);
        }
        pushed(engine, jobs)
    }
}

/// One document for `queue_documents`: rendered once per camera the arguments pick, under its own label, filling
/// the file name tokens it carries (`shot`, `config`, `variant`), at an animation time when one is given (the
/// document evaluated there, with motion blur when its render settings turn it on). `measure` is a measurement
/// drawing (`ext::measure::drawing`) put into the beauty; when absent, the arguments' `measurements: true` draws the
/// document's visible measurements (at the item's time).
pub(crate) struct Queued {
    pub doc: Document,
    pub label: String,
    pub tokens: BTreeMap<&'static str, String>,
    pub time: Option<f32>,
    pub measure: Option<String>,
}

/// Queues jobs for documents prepared by a command (the current document as it is, or a copy with a shot, a
/// configuration or a frame applied), with render.queue_add's output, settings, camera and device arguments. Frame
/// numbers count on from `frame` across every job. Answers like render.queue_add.
pub(crate) fn queue_documents(engine: &Engine, st: &mut State, args: &Value, items: Vec<Queued>) -> Result<Value> {
    queue_items(engine, st, args, items, false)
}

/// `queue_documents` for one animation frame: every camera's job keeps `frame` as its number.
pub(super) fn queue_frame(engine: &Engine, st: &mut State, args: &Value, item: Queued) -> Result<Value> {
    queue_items(engine, st, args, vec![item], true)
}

fn queue_items(engine: &Engine, st: &mut State, args: &Value, items: Vec<Queued>, same_frame: bool) -> Result<Value> {
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::Render { code: "unsupported", message: NO_QUEUE.into() });
    }
    let output = spec::output(args)?;
    let overrides = spec::overrides(args)?;
    let pick = spec::pick(args)?;
    let device = device_arg(args, st)?;
    let failed = engine.failed_devices();
    let threads = st.threads;
    let measured = get_bool(args, "measurements").unwrap_or(false);
    let mut jobs = Vec::new();
    let mut k = 0u32;
    for item in items {
        let doc = item.doc;
        let measure = item.measure.or_else(|| {
            measured.then(|| match item.time {
                Some(t) => crate::ext::measure::drawing(&fsh_scene::animation::evaluate(&doc, t)),
                None => crate::ext::measure::drawing(&doc),
            })?
        });
        let title = match doc.info().name.trim() {
            "" => st.path.as_deref().map(crate::engine::title_from).unwrap_or_else(|| "Untitled".into()),
            t => t.to_string(),
        };
        let mut warnings = Vec::new();
        let env = spec::environment(&doc, &st.kept, &mut warnings);
        let cameras = spec::cameras(&doc, &pick)?;
        let token = |n: usize| doc.cameras().get(n).map(|c| naming::safe(&c.name).to_lowercase());
        for &i in &cameras {
            let (snapshot, samples, denoise, name) = spec::scene_at(&doc, i, &overrides, item.time)?;
            let twin = same_frame && cameras.iter().any(|&o| o != i && token(o) == token(i));
            let name = if twin { format!("{name} {}", i + 1) } else { name };
            let set = crate::textures::lookup(st, &snapshot.textures);
            let textures = (!set.images.is_empty()).then_some(set);
            let (ies, ies_warnings) = crate::ext::lighting::ies_tables(st, &snapshot);
            let mut warnings = warnings.clone();
            warnings.extend(ies_warnings);
            let p = spec::Prepared { snapshot, env: env.clone(), textures, ies, samples, denoise, camera_index: i, camera_name: name.clone(), title: title.clone(), warnings };
            let mut out = output.clone();
            out.frame = output.frame + k;
            out.tokens = item.tokens.clone();
            out.measure = measure.clone();
            if same_frame && cameras.len() > 1 && !out.name.contains("{camera}") {
                out.name.push_str("_{camera}");
            }
            k += u32::from(!same_frame);
            let s = queue::Spec {
                source: spec::Source::Ready(Box::new(p.clone())),
                pick: spec::Pick::Index(i),
                overrides: overrides.clone(),
                device: device.clone(),
                threads,
                failed: failed.clone(),
                output: out,
            };
            jobs.push(new_job(s, &item.label, Some(&p), &title, None, (i, name)));
        }
    }
    pushed(engine, jobs)
}

fn pushed(engine: &Engine, jobs: Vec<queue::Job>) -> Result<Value> {
    let ids = engine.queue().push(jobs)?;
    let list = engine.queue().list();
    let made: Vec<Value> = list["jobs"].as_array().map(|a| a.iter().filter(|j| j["id"].as_u64().is_some_and(|id| ids.contains(&id))).cloned().collect()).unwrap_or_default();
    Ok(json!({"ok": true, "change": "none", "ids": ids, "jobs": made, "queue": list}))
}
