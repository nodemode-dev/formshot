//! Services of the material graph editor window: node setups and the live material preview (0.11.0).

use super::library::locate;
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{base64, get_str, get_u32, key_of};
use fsh_core::{MaterialKey, Transform, Vec3};
use fsh_render_cpu::{EnvImage, Renderer, STUDIO_PATH};
use fsh_scene::fsh_materials::TextureSet;
use fsh_scene::{flatten, ChangeLevel, Document, Editor, EnvironmentSource, Material, RenderSnapshot, Trs};
use serde_json::{json, Map, Value};
use std::collections::hash_map::DefaultHasher;
use std::collections::VecDeque;
use std::hash::{Hash, Hasher};
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Condvar, Mutex, OnceLock};
use std::time::{Duration, Instant};

const MIN_SIZE: u32 = 64;
const MAX_SIZE: u32 = 512;
const DEFAULT_SIZE: u32 = 256;
const MIN_SAMPLES: u32 = 1;
const MAX_SAMPLES: u32 = 256;
const DEFAULT_SAMPLES: u32 = 32;
const MAX_WAIT_MS: u32 = 30_000;
const KEEP_DONE: usize = 8;
const BOUNCES: u32 = 8;
const MAX_SETUP_NODES: usize = 64;
const MAX_NAME: usize = 80;

fn preview_args() -> Value {
    json!({"type": "object", "properties": {
        "key": {"type": "integer", "minimum": 1, "description": "Material"},
        "size": {"type": "integer", "minimum": MIN_SIZE, "maximum": MAX_SIZE, "default": DEFAULT_SIZE, "description": "Width and height in pixels"},
        "samples": {"type": "integer", "minimum": MIN_SAMPLES, "maximum": MAX_SAMPLES, "default": DEFAULT_SAMPLES, "description": "Samples per pixel (then the denoiser)"},
        "environment": {"type": "string", "enum": ["studio", "document"], "default": "studio", "description": "Light the ball with the neutral built-in studio or with the document's environment"},
        "wait_ms": {"type": "integer", "minimum": 0, "maximum": MAX_WAIT_MS, "default": 0, "description": "Wait this long for the picture before answering (0 answers at once with the state)"}
    }, "required": ["key"], "additionalProperties": false})
}

fn setups_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn save_args() -> Value {
    json!({"type": "object", "properties": {
        "name": {"type": "string", "minLength": 1, "maxLength": MAX_NAME, "description": "Name shown in the browser"},
        "graph": {"type": "object", "description": "The setup as a material graph fragment: nodes by id (kind, settings, inputs, position), links between them, and optionally outputs to material inputs"}
    }, "required": ["name", "graph"], "additionalProperties": false})
}

fn remove_args() -> Value {
    json!({"type": "object", "properties": {
        "id": {"type": "string", "description": "A user setup id (user/<n>); built-in setups cannot be removed"}
    }, "required": ["id"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "graph.preview",
        description: "A material's live preview for the node editor: a ball wearing the material under the studio or the document's environment, CPU path traced and denoised on a background worker (never the live render). Answers the state, and the PNG as base64 when ready; the newest request replaces a queued one.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: preview_args,
    },
    ExtCommand {
        name: "graph.setups",
        description: "Node setups for the graph editor's browser: FormShot's built-in multi-node setups and the user's saved ones, each a graph fragment (nodes, links, optional outputs).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: setups_args,
    },
    ExtCommand {
        name: "graph.setup_save",
        description: "Save a graph fragment (for example the editor's selection) as one of the user's node setups; answers its id.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: save_args,
    },
    ExtCommand {
        name: "graph.setup_remove",
        description: "Delete one of the user's node setups.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: remove_args,
    },
];

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "graph.preview" => preview(st, args),
        "graph.setups" => Ok(json!({"setups": all_setups()})),
        "graph.setup_save" => save_setup(args),
        "graph.setup_remove" => remove_setup(args),
        _ => return None,
    })
}

struct Job {
    hash: String,
    snapshot: Arc<RenderSnapshot>,
    textures: Option<TextureSet>,
    env: Option<EnvImage>,
    samples: u32,
}

#[derive(Clone)]
enum Done {
    Ready(Arc<String>),
    Failed(String),
}

#[derive(Default)]
struct Slot {
    pending: Option<Job>,
    rendering: Option<String>,
    done: VecDeque<(String, Done)>,
    worker: bool,
}

struct Shared {
    slot: Mutex<Slot>,
    cv: Condvar,
    cancel: AtomicBool,
}

fn shared() -> &'static Shared {
    static S: OnceLock<Shared> = OnceLock::new();
    S.get_or_init(|| Shared { slot: Mutex::new(Slot::default()), cv: Condvar::new(), cancel: AtomicBool::new(false) })
}

fn lock(s: &Shared) -> std::sync::MutexGuard<'_, Slot> {
    s.slot.lock().unwrap_or_else(|p| p.into_inner())
}

fn render(job: &Job, cancel: &AtomicBool) -> std::result::Result<Option<Vec<u8>>, String> {
    let threads = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(1);
    let mut r = Renderer::with_threads(job.snapshot.clone(), threads).map_err(|e| e.to_string())?;
    if job.textures.is_some() {
        r.set_textures(job.textures.clone());
    }
    if job.env.is_some() {
        r.set_environment_image(job.env.clone());
    }
    while r.stats().samples < job.samples {
        if cancel.load(Ordering::Relaxed) {
            return Ok(None);
        }
        let n = (job.samples - r.stats().samples).min(4);
        r.render_pass(n, cancel);
    }
    if cancel.load(Ordering::Relaxed) {
        return Ok(None);
    }
    let image = r.develop(Some(fsh_denoise::DenoiseOptions { quality: fsh_render_cpu::DEFAULT_QUALITY, strength: 1.0 }));
    fsh_io::write_png_rgba8(image.width, image.height, &image.rgba8).map(Some).map_err(|e| e.to_string())
}

fn work() {
    let s = shared();
    loop {
        let job = {
            let mut q = lock(s);
            loop {
                if let Some(j) = q.pending.take() {
                    q.rendering = Some(j.hash.clone());
                    s.cancel.store(false, Ordering::Relaxed);
                    break j;
                }
                q = s.cv.wait(q).unwrap_or_else(|p| p.into_inner());
            }
        };
        let outcome = render(&job, &s.cancel);
        let mut q = lock(s);
        q.rendering = None;
        let done = match outcome {
            Ok(Some(png)) => Some(Done::Ready(Arc::new(base64(&png)))),
            Ok(None) => None,
            Err(e) => Some(Done::Failed(e)),
        };
        if let Some(d) = done {
            q.done.retain(|(h, _)| *h != job.hash);
            q.done.push_back((job.hash, d));
            while q.done.len() > KEEP_DONE {
                q.done.pop_front();
            }
        }
        s.cv.notify_all();
    }
}

fn run(ed: &mut Editor, name: &str, args: Value) -> Result<Vec<u64>> {
    Ok(ed.dispatch(name, args)?.created)
}

fn hdri(doc: &Document) -> Option<String> {
    match &doc.environment().source {
        EnvironmentSource::Hdri { path } if path != STUDIO_PATH => Some(path.clone()),
        _ => None,
    }
}

fn environment_image(st: &State, path: &str) -> Option<EnvImage> {
    let bytes = match path.strip_prefix(fsh_format::EMBED_SCHEME) {
        Some(_) => st.kept.texture_bytes(path).map(<[u8]>::to_vec),
        None => std::fs::read(path).ok(),
    }?;
    crate::textures::environment_image(path, &bytes).ok()
}

/// The preview scene: a fresh document holding the material with the texture references it uses (same keys), a
/// sphere on a shadow-catching ground, the studio (or the document's environment) and one soft key light, framed like
/// the library's thumbnails.
fn scene(doc: &Document, material: &Material, size: u32, samples: u32, document_env: bool) -> Result<Document> {
    let mut ed = Editor::new(Document::new());
    let mut keys = material.texture_keys();
    keys.sort_unstable();
    for k in &keys {
        if let Some(t) = doc.textures().get(k) {
            run(&mut ed, "texture.add", json!({"key": k.raw(), "texture": t}))?;
        }
    }
    let env = if document_env {
        let mut v = serde_json::to_value(doc.environment()).map_err(|e| EngineError::state(e.to_string()))?;
        if let Some(o) = v.as_object_mut() {
            o.insert("background".into(), json!("environment"));
        }
        v
    } else {
        json!({"source": {"kind": "studio"}, "background": "environment", "brightness": 1.0})
    };
    if run(&mut ed, "environment.set", json!({"values": env})).is_err() {
        run(&mut ed, "environment.set", json!({"values": {"source": {"kind": "studio"}, "background": "environment", "brightness": 1.0}}))?;
    }
    run(&mut ed, "ground.set", json!({"values": {"shadow_catcher": true, "reflection": 0.0}}))?;
    run(&mut ed, "render.set_settings", json!({"values": {"width": size, "height": size, "samples": samples, "max_bounces": BOUNCES, "seed": 7, "denoise": true}}))?;
    let wear = run(&mut ed, "material.create", json!({"material": material}))?.first().copied().ok_or_else(|| EngineError::state("the preview material was not made"))?;
    run(&mut ed, "scene.add_primitive", json!({"name": "Ball", "material": wear, "primitive": {"kind": "sphere", "radius": 0.5, "segments": 96, "rings": 48}, "transform": {"translation": [0.0, 0.5, 0.0]}}))?;
    let key = Transform::look_at(Vec3::new(-1.6, 2.2, 1.9), Vec3::new(0.0, 0.5, 0.0), Vec3::Y).map_err(|e| EngineError::state(e.to_string()))?;
    let trs = serde_json::to_value(Trs::from_matrix(&key.m).map_err(|e| EngineError::state(e.to_string()))?).map_err(|e| EngineError::state(e.to_string()))?;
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
        json!({"index": 0, "values": {"position": [0.0, 0.85, 2.7], "target": [0.0, 0.5, 0.0], "up": [0.0, 1.0, 0.0], "focal_length_mm": 64.0, "sensor_width_mm": 36.0}}),
    )?;
    Ok(ed.into_document())
}

fn hash_of(parts: &[&str]) -> String {
    let mut h = DefaultHasher::new();
    for p in parts {
        p.hash(&mut h);
    }
    format!("{:016x}", h.finish())
}

fn reply(hash: &str, size: u32, samples: u32, state: &str, extra: Option<(&str, Value)>) -> Value {
    let mut v = json!({"hash": hash, "size": size, "samples": samples, "state": state});
    if let Some((k, x)) = extra {
        v[k] = x;
    }
    v
}

fn lookup(q: &Slot, hash: &str) -> Option<Done> {
    q.done.iter().rev().find(|(h, _)| h == hash).map(|(_, d)| d.clone())
}

fn answer(q: &Slot, hash: &str, size: u32, samples: u32) -> Option<Value> {
    match lookup(q, hash) {
        Some(Done::Ready(png)) => Some(reply(hash, size, samples, "ready", Some(("png_base64", json!(png.as_str()))))),
        Some(Done::Failed(e)) => Some(reply(hash, size, samples, "failed", Some(("error", json!(e))))),
        None if q.rendering.as_deref() == Some(hash) => Some(reply(hash, size, samples, "rendering", None)),
        None if q.pending.as_ref().is_some_and(|j| j.hash == hash) => Some(reply(hash, size, samples, "queued", None)),
        None => None,
    }
}

fn preview(st: &mut State, args: &Value) -> Result<Value> {
    let raw = args.get("key").and_then(key_of).ok_or_else(|| EngineError::args("needs key (a material key)"))?;
    let size = get_u32(args, "size")?.unwrap_or(DEFAULT_SIZE).clamp(MIN_SIZE, MAX_SIZE);
    let samples = get_u32(args, "samples")?.unwrap_or(DEFAULT_SAMPLES).clamp(MIN_SAMPLES, MAX_SAMPLES);
    let wait = get_u32(args, "wait_ms")?.unwrap_or(0).min(MAX_WAIT_MS);
    let document_env = match get_str(args, "environment").unwrap_or("studio") {
        "studio" => false,
        "document" => true,
        other => return Err(EngineError::args(format!("unknown environment \"{other}\" (studio or document)"))),
    };
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::state("the live preview is rendered by the desktop engine"));
    }
    let doc = st.editor.document().clone();
    let material = doc.material(MaterialKey(raw)).ok_or_else(|| EngineError::args(format!("no material with key {raw}")))?.clone();
    let text = |v: Value| v.to_string();
    let refs: Vec<Value> = material.texture_keys().iter().map(|k| json!([k.raw(), doc.textures().get(k)])).collect();
    let env_text = if document_env { text(serde_json::to_value(doc.environment()).unwrap_or(Value::Null)) } else { "studio".into() };
    let hash = hash_of(&[
        &text(serde_json::to_value(&material).unwrap_or(Value::Null)),
        &text(Value::Array(refs)),
        &env_text,
        &size.to_string(),
        &samples.to_string(),
    ]);
    let s = shared();
    {
        let q = lock(s);
        if let Some(v) = answer(&q, &hash, size, samples) {
            if wait == 0 || matches!(v["state"].as_str(), Some("ready" | "failed")) {
                return Ok(v);
            }
        }
    }
    let queued = {
        let q = lock(s);
        answer(&q, &hash, size, samples).is_some()
    };
    if !queued {
        let preview_doc = scene(&doc, &material, size, samples, document_env)?;
        let snapshot = flatten(&preview_doc);
        let set = crate::textures::lookup(st, &snapshot.textures);
        let textures = (!set.images.is_empty()).then_some(set);
        let env = if document_env { hdri(&doc).and_then(|p| environment_image(st, &p)) } else { None };
        let job = Job { hash: hash.clone(), snapshot, textures, env, samples };
        let mut q = lock(s);
        if !q.worker {
            std::thread::Builder::new()
                .name("formshot-graph-preview".into())
                .spawn(work)
                .map_err(|e| EngineError::state(format!("the preview worker could not start: {e}")))?;
            q.worker = true;
        }
        if q.rendering.as_deref().is_some_and(|h| h != hash) {
            s.cancel.store(true, Ordering::Relaxed);
        }
        q.pending = Some(job);
        s.cv.notify_all();
    }
    let end = Instant::now() + Duration::from_millis(wait as u64);
    let mut q = lock(s);
    loop {
        let v = answer(&q, &hash, size, samples).unwrap_or_else(|| reply(&hash, size, samples, "dropped", None));
        let left = end.saturating_duration_since(Instant::now());
        if left.is_zero() || !matches!(v["state"].as_str(), Some("queued" | "rendering")) {
            return Ok(v);
        }
        q = s.cv.wait_timeout(q, left).unwrap_or_else(|p| p.into_inner()).0;
    }
}

fn node(kind: &str, x: i32, y: i32, extra: Value) -> Value {
    let mut n = json!({"kind": kind, "inputs": {}, "position": [x, y], "label": ""});
    if let (Some(o), Some(e)) = (n.as_object_mut(), extra.as_object()) {
        for (k, v) in e {
            o.insert(k.clone(), v.clone());
        }
    }
    n
}

fn builtin_setups() -> Vec<Value> {
    let link = |a: u32, out: &str, b: u32, inp: &str| json!({"from": [a, out], "to": [b, inp]});
    vec![
        json!({"id": "builtin/tiled-texture", "name": "Tiled texture with scale", "builtin": true, "graph": {
            "nodes": {
                "1": node("mapping", 0, 0, json!({"projection": {"kind": "uv", "set": 0}, "transform": {"offset": [0.0, 0.0], "scale": [4.0, 4.0], "rotation": 0.0, "space": "object"}})),
                "2": node("texture", 260, 0, json!({"wrap": "repeat"}))
            },
            "links": [link(1, "vector", 2, "vector")],
            "outputs": {"base_color": [2, "colour"]}
        }}),
        json!({"id": "builtin/noise-ramp", "name": "Noise into colour ramp", "builtin": true, "graph": {
            "nodes": {
                "1": node("noise", 0, 0, json!({"inputs": {"scale": 6.0, "detail": 4.0}})),
                "2": node("colour_ramp", 260, 0, json!({"stops": [{"position": 0.3, "colour": [0.08, 0.06, 0.05, 1.0]}, {"position": 0.7, "colour": [0.8, 0.7, 0.55, 1.0]}], "interpolation": "smooth"}))
            },
            "links": [link(1, "value", 2, "factor")],
            "outputs": {"base_color": [2, "colour"]}
        }}),
        json!({"id": "builtin/bumpy-surface", "name": "Fine bumps from fractal noise", "builtin": true, "graph": {
            "nodes": {
                "1": node("fbm", 0, 0, json!({"inputs": {"scale": 40.0}})),
                "2": node("bump", 260, 0, json!({"inputs": {"strength": 0.3}}))
            },
            "links": [link(1, "value", 2, "height")],
            "outputs": {"normal": [2, "normal"]}
        }}),
        json!({"id": "builtin/roughness-variation", "name": "Roughness variation", "builtin": true, "graph": {
            "nodes": {
                "1": node("noise", 0, 0, json!({"inputs": {"scale": 12.0}})),
                "2": node("math", 260, 0, json!({"op": "multiply", "inputs": {"b": 0.3}})),
                "3": node("math", 520, 0, json!({"op": "add", "inputs": {"b": 0.25}}))
            },
            "links": [link(1, "value", 2, "a"), link(2, "value", 3, "a")],
            "outputs": {"specular_roughness": [3, "value"]}
        }}),
        json!({"id": "builtin/cells", "name": "Cells with dark edges", "builtin": true, "graph": {
            "nodes": {
                "1": node("voronoi", 0, 0, json!({"feature": "edge", "metric": "euclidean", "inputs": {"scale": 8.0}})),
                "2": node("colour_ramp", 260, 0, json!({"stops": [{"position": 0.0, "colour": [0.02, 0.02, 0.02, 1.0]}, {"position": 0.08, "colour": [0.6, 0.6, 0.6, 1.0]}], "interpolation": "linear"}))
            },
            "links": [link(1, "distance", 2, "factor")],
            "outputs": {"base_color": [2, "colour"]}
        }}),
        json!({"id": "builtin/checker-mix", "name": "Two colours by checker", "builtin": true, "graph": {
            "nodes": {
                "1": node("checker", 0, 0, json!({"inputs": {"scale": 8.0}})),
                "2": node("mix", 260, 0, json!({"inputs": {"a": [0.75, 0.75, 0.72], "b": [0.1, 0.12, 0.16]}}))
            },
            "links": [link(1, "value", 2, "factor")],
            "outputs": {"base_color": [2, "result"]}
        }}),
    ]
}

fn setups_file() -> Option<PathBuf> {
    locate::user_data_dir().map(|d| d.join("formshot").join("graph").join("setups.json"))
}

fn user_setups() -> Vec<Value> {
    let Some(file) = setups_file() else { return Vec::new() };
    std::fs::read(&file)
        .ok()
        .and_then(|b| serde_json::from_slice::<Value>(&b).ok())
        .and_then(|v| v.as_array().cloned())
        .unwrap_or_default()
        .into_iter()
        .filter(|s| s["id"].as_str().is_some_and(|i| i.starts_with("user/")) && s["graph"].is_object())
        .map(|mut s| {
            s["builtin"] = json!(false);
            s
        })
        .collect()
}

fn write_user(list: &[Value]) -> Result<()> {
    let file = setups_file().ok_or_else(|| EngineError::state("no user data folder (set FORMSHOT_USER_DATA)"))?;
    let bytes = serde_json::to_vec_pretty(list).map_err(|e| EngineError::state(e.to_string()))?;
    locate::write_atomic(&file, &bytes).map_err(|e| EngineError::File(format!("{}: {e}", file.display())))
}

fn all_setups() -> Vec<Value> {
    let mut v = builtin_setups();
    v.extend(user_setups());
    v
}

fn clean_graph(g: &Value) -> Result<Value> {
    let nodes = g.get("nodes").and_then(Value::as_object).ok_or_else(|| EngineError::args("graph needs nodes"))?;
    if nodes.is_empty() || nodes.len() > MAX_SETUP_NODES {
        return Err(EngineError::args(format!("a setup holds 1 to {MAX_SETUP_NODES} nodes")));
    }
    let mut out = Map::new();
    for (id, n) in nodes {
        if id.parse::<u32>().ok().filter(|i| *i > 0).is_none() || !n.get("kind").is_some_and(Value::is_string) {
            return Err(EngineError::args(format!("setup node {id} needs a positive id and a kind")));
        }
        out.insert(id.clone(), n.clone());
    }
    let known = |r: &Value| r.get(0).and_then(key_of).is_some_and(|i| out.contains_key(&i.to_string())) && r.get(1).is_some_and(Value::is_string);
    let links: Vec<Value> = g.get("links").and_then(Value::as_array).cloned().unwrap_or_default().into_iter().filter(|l| known(&l["from"]) && known(&l["to"])).collect();
    let outputs: Map<String, Value> = g.get("outputs").and_then(Value::as_object).cloned().unwrap_or_default().into_iter().filter(|(_, r)| known(r)).collect();
    Ok(json!({"nodes": out, "links": links, "outputs": outputs}))
}

fn save_setup(args: &Value) -> Result<Value> {
    let name = get_str(args, "name").map(str::trim).filter(|n| !n.is_empty()).ok_or_else(|| EngineError::args("needs a name"))?;
    let name: String = name.chars().take(MAX_NAME).collect();
    let graph = clean_graph(args.get("graph").unwrap_or(&Value::Null))?;
    let mut list = user_setups();
    let next = list.iter().filter_map(|s| s["id"].as_str()?.strip_prefix("user/")?.parse::<u64>().ok()).max().unwrap_or(0) + 1;
    let id = format!("user/{next}");
    list.push(json!({"id": id, "name": name, "graph": graph}));
    write_user(&list)?;
    Ok(json!({"ok": true, "id": id, "setups": all_setups()}))
}

fn remove_setup(args: &Value) -> Result<Value> {
    let id = get_str(args, "id").ok_or_else(|| EngineError::args("needs id"))?;
    if !id.starts_with("user/") {
        return Err(EngineError::args("built-in setups cannot be removed"));
    }
    let mut list = user_setups();
    let before = list.len();
    list.retain(|s| s["id"].as_str() != Some(id));
    if list.len() == before {
        return Err(EngineError::args(format!("no user setup {id}")));
    }
    write_user(&list)?;
    Ok(json!({"ok": true, "setups": all_setups()}))
}
