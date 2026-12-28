//! The web configurator export: a static folder with the product as GLB, a small WebGL2 viewer and the
//! configurator's choices (0.12.0).

mod light;
mod model;
mod shadow;

use super::output::{queue_documents, Queued};
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{base64, get_str, get_u32};
use fsh_core::{srgb_encode, Rgb};
use fsh_render_cpu::{EnvImage, Renderer, STUDIO_PATH};
use fsh_scene::configurator::{Action, Space, SEARCH_BUDGET};
use fsh_scene::{BackgroundMode, ChangeLevel, Command, Document, Editor, EnvironmentSource, Projection, RenderSnapshot};
use serde_json::{json, Map, Value};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};

const INDEX_HTML: &str = include_str!("web/index.html");
const VIEWER_JS: &str = include_str!("web/viewer.js");
const VIEWER_CSS: &str = include_str!("web/viewer.css");
const DEFAULT_LIMIT: u32 = 32;
const MAX_LIMIT: u32 = 256;
const DEFAULT_SIZE: u32 = 1600;

type ExportJobs = BTreeMap<String, Vec<(u64, String, String)>>;

static JOBS: Mutex<ExportJobs> = Mutex::new(BTreeMap::new());

fn export_schema() -> Value {
    json!({"type": "object", "properties": {
        "folder": {"type": "string", "description": "Absolute folder the page is written into; created when missing. index.html opens from disk without a server."},
        "mode": {"type": "string", "enum": ["3d", "images", "both"], "default": "3d", "description": "3d: the product as GLB in an interactive viewer; images: one path-traced picture per valid configuration, queued in the render queue; both: the viewer with a switch to the pictures"},
        "size": {"type": "integer", "minimum": 64, "maximum": 8192, "default": DEFAULT_SIZE, "description": "Longest side of the pictures in pixels, at the document's aspect"},
        "samples": {"type": "integer", "minimum": 1, "maximum": 1 << 20, "description": "Samples per pixel of the pictures; the document's when absent"},
        "format": {"type": "string", "enum": ["jpeg", "png"], "description": "Picture format; jpeg unless the background is transparent"},
        "device": {"type": "string", "description": "Render device of the pictures: cpu, gpu or gpu:<n>; the session's when absent"},
        "title": {"type": "string", "description": "Page title; the document's name when absent"},
        "limit": {"type": "integer", "minimum": 1, "maximum": MAX_LIMIT, "default": DEFAULT_LIMIT, "description": "Most configurations exported, in list order"}
    }, "required": ["folder"], "additionalProperties": false})
}

fn folder_schema() -> Value {
    json!({"type": "object", "properties": {
        "folder": {"type": "string", "description": "The folder given to export.web"}
    }, "required": ["folder"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "export.web",
        description: "Write the web configurator: a static folder (index.html, viewer.js, viewer.css, data.js and the embedded product, light and pictures) that opens from disk in a browser. Mode 3d shows the product as GLB with one material variant per valid configuration in FormShot's own WebGL2 viewer, lit by the document's environment and lamps, with its display transform and a soft ground shadow; mode images queues one path-traced picture per valid configuration (follow them with export.web_status); both does the two. The configurator's options are chips and rules disable invalid choices.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: export_schema,
    },
    ExtCommand {
        name: "export.web_status",
        description: "Progress of the pictures a web configurator export queued into a folder: each configuration's render job with its state (queued, running, writing, done, failed, cancelled) and progress, the counts, and whether all have finished.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: folder_schema,
    },
    ExtCommand {
        name: "export.web_cancel",
        description: "Cancel the pictures a web configurator export queued into a folder that have not finished; finished pictures stay. Answers like export.web_status.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: folder_schema,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "export.web" => export(engine, st, args),
        "export.web_status" => super::matimport::check_keys(args, &["folder"]).and_then(|_| folder_arg(args)).map(|f| status(engine, &f)),
        "export.web_cancel" => super::matimport::check_keys(args, &["folder"]).and_then(|_| folder_arg(args)).map(|f| cancel(engine, &f)),
        _ => return None,
    })
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Mode {
    Viewer,
    Images,
    Both,
}

fn folder_arg(args: &Value) -> Result<String> {
    let f = get_str(args, "folder").map(str::trim).filter(|f| !f.is_empty()).ok_or_else(|| EngineError::args("the folder is required"))?;
    if !Path::new(f).is_absolute() {
        return Err(EngineError::args(format!("the folder must be an absolute path, got \"{f}\"")));
    }
    Ok(f.trim_end_matches(['/', '\\']).to_string())
}

fn file_error(path: &Path, e: std::io::Error) -> EngineError {
    EngineError::File(format!("{} could not be written: {e}", path.display()))
}

fn write(dir: &Path, name: &str, bytes: &[u8], files: &mut Vec<Value>) -> Result<()> {
    let p = dir.join(name);
    std::fs::write(&p, bytes).map_err(|e| file_error(&p, e))?;
    files.push(json!({"name": name, "bytes": bytes.len()}));
    Ok(())
}

fn packed(bytes: &[u8]) -> String {
    base64(&fsh_io::deflate::zlib_compress(bytes))
}

fn script(global: &str, v: &Value) -> Vec<u8> {
    format!("window.{global} = {};\n", serde_json::to_string(v).unwrap_or_else(|_| "null".into()).replace("</", "<\\/")).into_bytes()
}

fn html_escape(s: &str) -> String {
    s.replace('&', "&amp;").replace('<', "&lt;").replace('>', "&gt;").replace('"', "&quot;")
}

fn hex(c: Rgb) -> String {
    let s = c.to_linear_srgb().map(|v| (srgb_encode(v.clamp(0.0, 1.0)) * 255.0 + 0.5) as u8);
    format!("#{:02x}{:02x}{:02x}", s[0], s[1], s[2])
}

fn configured(doc: &Document, sel: &[(String, String)]) -> Result<Document> {
    let selection: BTreeMap<&str, &str> = sel.iter().map(|(o, c)| (o.as_str(), c.as_str())).collect();
    let mut ed = Editor::new(doc.clone());
    ed.execute(Command::from_name_args("config.apply", json!({"selection": selection}))?)?;
    Ok(ed.into_document())
}

struct Config {
    name: String,
    selection: Vec<(String, String)>,
    current: bool,
    doc: Document,
}

fn configurations(doc: &Document, limit: usize) -> Result<(Vec<Config>, u64, bool)> {
    let c = &doc.data().configurator;
    let space = Space::new(c);
    if space.sizes.is_empty() {
        let name = if doc.info().name.trim().is_empty() { "Product".to_string() } else { doc.info().name.clone() };
        return Ok((vec![Config { name, selection: Vec::new(), current: true, doc: doc.clone() }], 1, true));
    }
    let current = space.current(c);
    let l = space.enumerate(limit, SEARCH_BUDGET);
    if l.configurations.is_empty() {
        return Err(EngineError::args("no configuration keeps every rule; see config.check"));
    }
    let mut out = Vec::with_capacity(l.configurations.len());
    for a in &l.configurations {
        let name = space.name(c, a);
        let selection = space.selection(c, a);
        let copy = configured(doc, &selection).map_err(|e| EngineError::args(format!("configuration \"{name}\" could not be applied: {e}")))?;
        out.push(Config { name, selection, current: *a == current, doc: copy });
    }
    Ok((out, l.total, l.complete))
}

fn options_json(doc: &Document) -> Value {
    let c = &doc.data().configurator;
    let options: Vec<Value> = c
        .options
        .iter()
        .filter(|o| !o.choices.is_empty())
        .map(|o| {
            let choices: Vec<Value> = o
                .choices
                .iter()
                .map(|ch| {
                    let swatch = ch.actions.iter().find_map(|a| match a {
                        Action::Material { material: Some(k), .. } => doc.material(*k).map(|m| hex(m.params.base_color)),
                        _ => None,
                    });
                    json!({"id": ch.id, "name": ch.name, "swatch": swatch})
                })
                .collect();
            json!({"id": o.id, "name": o.name, "choices": choices})
        })
        .collect();
    json!({"options": options, "rules": serde_json::to_value(&c.rules).unwrap_or(Value::Null)})
}

fn environment_image(st: &State, doc: &Document, warnings: &mut Vec<String>) -> Option<EnvImage> {
    let EnvironmentSource::Hdri { path } = &doc.environment().source else { return None };
    if path == STUDIO_PATH {
        return None;
    }
    let bytes = match path.strip_prefix(fsh_format::EMBED_SCHEME) {
        Some(_) => st.kept.texture_bytes(path).map(<[u8]>::to_vec).ok_or_else(|| format!("environment image {path} is not in the project")),
        None => std::fs::read(path).map_err(|e| format!("cannot read environment image {path}: {e}")),
    };
    match bytes.and_then(|b| crate::textures::environment_image(path, &b)) {
        Ok(img) => Some(img),
        Err(e) => {
            warnings.push(format!("{e}; the studio environment is used instead"));
            None
        }
    }
}

fn product_bounds(snap: &RenderSnapshot) -> Option<([f32; 3], [f32; 3])> {
    snap.instances
        .iter()
        .map(|i| ([i.bounds.min.x, i.bounds.min.y, i.bounds.min.z], [i.bounds.max.x, i.bounds.max.y, i.bounds.max.z]))
        .filter(|(lo, hi)| lo.iter().chain(hi.iter()).all(|v| v.is_finite()))
        .reduce(|(a, b), (c, d)| ([a[0].min(c[0]), a[1].min(c[1]), a[2].min(c[2])], [b[0].max(d[0]), b[1].max(d[1]), b[2].max(d[2])]))
}

fn camera_json(snap: &RenderSnapshot) -> Value {
    let c = &snap.camera;
    let v = |p: fsh_core::Vec3| json!([p.x, p.y, p.z]);
    let ortho = c.projection == Projection::Orthographic;
    json!({
        "position": v(c.position), "forward": v(c.forward), "up": v(c.up), "right": v(c.right),
        "orthographic": ortho,
        "tan_x": (c.sensor_width.max(1.0e-5) / (2.0 * c.focal_length.max(1.0e-5))).min(1.0e4),
        "ortho_height": c.ortho_height,
        "aspect": snap.render.width as f32 / snap.render.height.max(1) as f32,
        "focus": c.focus_distance,
    })
}

fn picture_size(doc: &Document, size: u32) -> (u32, u32) {
    let rs = doc.render_settings();
    let aspect = rs.width.max(1) as f32 / rs.height.max(1) as f32;
    if aspect >= 1.0 {
        (size, ((size as f32 / aspect).round() as u32).max(1))
    } else {
        (((size as f32 * aspect).round() as u32).max(1), size)
    }
}

fn export(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::Render { code: "unsupported", message: "the web configurator is written by the engine, which this build has no file system for".into() });
    }
    let folder = folder_arg(args)?;
    let mode = match get_str(args, "mode").unwrap_or("3d") {
        "3d" => Mode::Viewer,
        "images" => Mode::Images,
        "both" => Mode::Both,
        m => return Err(EngineError::args(format!("mode must be 3d, images or both, got \"{m}\""))),
    };
    let limit = match get_u32(args, "limit")? {
        Some(0) => return Err(EngineError::args("limit must be at least 1")),
        Some(n) => n.min(MAX_LIMIT) as usize,
        None => DEFAULT_LIMIT as usize,
    };
    let size = get_u32(args, "size")?.unwrap_or(DEFAULT_SIZE).clamp(64, 8192);
    let doc = st.editor.document().clone();
    let transparent = doc.environment().background == BackgroundMode::Transparent;
    let format = match get_str(args, "format") {
        Some("jpeg") => "jpeg",
        Some("png") => "png",
        Some(f) => return Err(EngineError::args(format!("format must be jpeg or png, got \"{f}\""))),
        None if transparent => "png",
        None => "jpeg",
    };
    let title = get_str(args, "title").map(str::trim).filter(|t| !t.is_empty()).map(str::to_string).unwrap_or_else(|| {
        let n = doc.info().name.trim();
        if n.is_empty() { "Product".to_string() } else { n.to_string() }
    });
    let (configs, total, complete) = configurations(&doc, limit)?;
    let dir = PathBuf::from(&folder);
    std::fs::create_dir_all(&dir).map_err(|e| file_error(&dir, e))?;
    let mut files = Vec::new();
    let mut warnings = Vec::new();
    if (total as usize) > configs.len() || !complete {
        warnings.push(format!("{} of {} valid configurations are exported (limit {limit})", configs.len(), total));
    }
    let ext = if format == "png" { "png" } else { "jpg" };
    let slugs: Vec<String> = (0..configs.len()).map(|k| format!("config-{:03}", k + 1)).collect();
    let mut entries: Vec<Map<String, Value>> = configs
        .iter()
        .map(|c| {
            let mut m = Map::new();
            m.insert("name".into(), json!(c.name));
            m.insert("selection".into(), Value::Object(c.selection.iter().map(|(o, ch)| (o.clone(), json!(ch))).collect()));
            m
        })
        .collect();
    let mut data = Map::new();
    data.insert("title".into(), json!(title));
    data.insert("generator".into(), json!(format!("FormShot {}", env!("CARGO_PKG_VERSION"))));
    data.insert("mode".into(), json!(match mode {
        Mode::Viewer => "3d",
        Mode::Images => "images",
        Mode::Both => "both",
    }));
    if let Value::Object(o) = options_json(&doc) {
        data.extend(o);
    }
    data.insert("initial".into(), json!(configs.iter().position(|c| c.current).unwrap_or(0)));
    let mut model_info = json!(null);
    if mode != Mode::Images {
        let docs: Vec<(String, Document)> = configs.iter().map(|c| (c.name.clone(), c.doc.clone())).collect();
        let product = model::product(st, &docs)?;
        warnings.extend(product.warnings.iter().cloned());
        let snap = st.editor.snapshot();
        let mut renderer = Renderer::new(Arc::clone(&snap)).map_err(|e| EngineError::Render { code: "export_failed", message: e.to_string() })?;
        if let Some(img) = environment_image(st, &doc, &mut warnings) {
            renderer.set_environment_image(Some(img));
        }
        let table = renderer.environment_table();
        let lamps = renderer.light_table().lamps;
        drop(renderer);
        let bounds = product_bounds(&snap);
        let centre = bounds.map_or([0.0; 3], |(lo, hi)| [(lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5, (lo[2] + hi[2]) * 0.5]);
        let env_background = doc.environment().background == BackgroundMode::Environment;
        let lit = light::lighting(&table, &lamps, centre, env_background);
        let mut shadows: Vec<shadow::Shadow> = Vec::new();
        let mut shadow_keys: Vec<String> = Vec::new();
        for (k, c) in configs.iter().enumerate() {
            let s = Editor::new(c.doc.clone()).snapshot();
            let key = format!("{:?}", s.instances.iter().map(|i| (i.node.raw(), i.mesh.index())).collect::<Vec<_>>());
            let idx = match shadow_keys.iter().position(|x| *x == key) {
                Some(i) => Some(i),
                None => match shadow::shadow(&s, &table, &lamps)? {
                    Some(sh) => {
                        shadows.push(sh);
                        shadow_keys.push(key);
                        Some(shadows.len() - 1)
                    }
                    None => None,
                },
            };
            entries[k].insert("shadow".into(), json!(idx));
            entries[k].insert("model".into(), json!(product.model[k]));
            entries[k].insert("variant".into(), json!(product.variant[k]));
            entries[k].insert("hidden".into(), json!(product.hidden[k]));
        }
        let spec_refs: Vec<&light::Map> = lit.specular.iter().collect();
        let style = doc.image_style();
        let bg = doc.environment();
        let scene = json!({
            "specular": {"width": light::SPEC_W, "height": light::SPEC_H, "levels": light::LEVELS, "data": packed(&light::rgbe(&spec_refs))},
            "sh": lit.sh.iter().flat_map(|c| c.iter().copied()).collect::<Vec<f32>>(),
            "background": lit.background.as_ref().map(|m| json!({"width": m.w, "height": m.h, "data": packed(&light::rgbe(&[m]))})),
            "lut": {"size": light::LUT_SIZE, "low": light::LUT_LOW, "high": light::LUT_HIGH, "data": packed(&light::display_table(style))},
            "shadows": shadows.iter().map(|s| json!({"min": s.min, "max": s.max, "height": s.height, "size": shadow::SIZE, "data": packed(&s.texels)})).collect::<Vec<_>>(),
        });
        write(&dir, "scene.js", &script("FORMSHOT_SCENE", &scene), &mut files)?;
        let models: Vec<String> = product.models.iter().map(|m| base64(m)).collect();
        write(&dir, "product.js", &script("FORMSHOT_MODELS", &json!(models)), &mut files)?;
        let initial = configs.iter().position(|c| c.current).unwrap_or(0);
        if let Some(glb) = product.models.get(product.model[initial]) {
            write(&dir, "product.glb", glb, &mut files)?;
        }
        data.insert("camera".into(), camera_json(&snap));
        data.insert("bounds".into(), bounds.map_or(Value::Null, |(lo, hi)| json!({"min": lo, "max": hi})));
        data.insert("display".into(), json!({"exposure": style.exposure, "tone_map": serde_json::to_value(style.tone_map).unwrap_or(Value::Null)}));
        data.insert("background".into(), json!({
            "mode": match bg.background {
                BackgroundMode::Environment => "environment",
                BackgroundMode::Colour => "colour",
                BackgroundMode::Transparent => "transparent",
            },
            "colour": bg.background_colour.to_linear_srgb(),
        }));
        data.insert("ground".into(), json!({"shadow_catcher": doc.ground().shadow_catcher, "height": doc.ground().height}));
        data.insert("lamps".into(), json!(light::emitters(&lamps)));
        data.insert("variants".into(), json!(product.variants));
        data.insert("with_variants".into(), json!(product.with_variants));
        model_info = json!({"models": product.models.len(), "with_variants": product.with_variants, "bytes": product.models.iter().map(Vec::len).sum::<usize>(), "shadows": shadows.len()});
    }
    let mut jobs = Value::Null;
    if mode != Mode::Viewer {
        let images = dir.join("images");
        std::fs::create_dir_all(&images).map_err(|e| file_error(&images, e))?;
        let (w, h) = picture_size(&doc, size);
        let mut q = json!({"folder": images.to_string_lossy(), "name": "{config}", "format": format, "overwrite": true, "passes": [], "width": w, "height": h, "camera": "active"});
        if let Some(s) = get_u32(args, "samples")? {
            q["samples"] = json!(s.max(1));
        }
        if let Some(d) = get_str(args, "device") {
            q["device"] = json!(d);
        }
        let items: Vec<Queued> = configs
            .iter()
            .zip(&slugs)
            .map(|(c, slug)| {
                let mut tokens = BTreeMap::new();
                tokens.insert("config", slug.clone());
                Queued { doc: c.doc.clone(), label: format!("{title}: {}", c.name), tokens, time: st.editor.time(), measure: None }
            })
            .collect();
        let out = queue_documents(engine, st, &q, items)?;
        let ids: Vec<u64> = out["ids"].as_array().map(|a| a.iter().filter_map(Value::as_u64).collect()).unwrap_or_default();
        let mut list = Vec::new();
        for (k, id) in ids.iter().enumerate() {
            let file = format!("images/{}.{ext}", slugs.get(k).cloned().unwrap_or_default());
            list.push((*id, configs.get(k).map(|c| c.name.clone()).unwrap_or_default(), file));
        }
        if let Ok(mut m) = JOBS.lock() {
            m.insert(folder.clone(), list);
        }
        for (k, slug) in slugs.iter().enumerate() {
            entries[k].insert("image".into(), json!(format!("images/{slug}.{ext}")));
        }
        data.insert("image_size".into(), json!([w, h]));
        jobs = json!(ids);
    }
    data.insert("configurations".into(), Value::Array(entries.into_iter().map(Value::Object).collect()));
    data.insert("total".into(), json!(total));
    write(&dir, "data.js", &script("FORMSHOT_DATA", &Value::Object(data)), &mut files)?;
    write(&dir, "index.html", INDEX_HTML.replace("{{title}}", &html_escape(&title)).as_bytes(), &mut files)?;
    write(&dir, "viewer.js", VIEWER_JS.as_bytes(), &mut files)?;
    write(&dir, "viewer.css", VIEWER_CSS.as_bytes(), &mut files)?;
    Ok(json!({
        "ok": true,
        "change": "none",
        "folder": folder,
        "index": dir.join("index.html").to_string_lossy(),
        "configurations": configs.len(),
        "total": total,
        "files": files,
        "model": model_info,
        "jobs": jobs,
        "warnings": warnings,
    }))
}

fn status(engine: &Engine, folder: &str) -> Value {
    let list = JOBS.lock().ok().and_then(|m| m.get(folder.trim_end_matches(['/', '\\'])).cloned()).unwrap_or_default();
    let mut counts: BTreeMap<&str, usize> = BTreeMap::new();
    let mut progress = 0.0;
    let jobs: Vec<Value> = list
        .iter()
        .map(|(id, name, file)| {
            let j = engine.queue().job(*id).unwrap_or(Value::Null);
            let state = j["state"].as_str().unwrap_or("removed").to_string();
            let p = if state == "done" { 1.0 } else { j["progress"].as_f64().unwrap_or(0.0) };
            progress += p;
            let key: &str = match state.as_str() {
                "queued" => "queued",
                "running" | "writing" => "running",
                "done" => "done",
                "failed" => "failed",
                "cancelled" => "cancelled",
                _ => "removed",
            };
            *counts.entry(key).or_default() += 1;
            json!({"id": id, "configuration": name, "file": file, "state": state, "progress": p, "error": j["error"]})
        })
        .collect();
    let n = jobs.len();
    let open = counts.get("queued").copied().unwrap_or(0) + counts.get("running").copied().unwrap_or(0);
    json!({
        "folder": folder,
        "total": n,
        "counts": counts,
        "progress": if n == 0 { 1.0 } else { progress / n as f64 },
        "finished": open == 0,
        "jobs": jobs,
    })
}

fn cancel(engine: &Engine, folder: &str) -> Value {
    let list = JOBS.lock().ok().and_then(|m| m.get(folder.trim_end_matches(['/', '\\'])).cloned()).unwrap_or_default();
    for (id, _, _) in &list {
        let _ = engine.queue().cancel(*id);
    }
    status(engine, folder)
}
