//! Light groups relit after rendering (0.17.0): one render per group of lights, then a mix of the saved pictures.
//!
//! Light adds up: the picture of a scene is the sum of the pictures of each light alone. `lightgroup.render` queues
//! one final render per group, each of a copy of the document with every other group switched off, into float
//! OpenEXR files and a `lightgroups.json` list; `lightgroup.compose` adds those pictures again with a brightness,
//! a colour and an on switch per group and develops the sum with the document's image style, without rendering.

use super::output::{queue_documents, Queued};
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{base64, get_bool, get_str, get_u32};
use fsh_core::{MaterialKey, NodeId, Rgb};
use fsh_render_cpu::develop;
use fsh_scene::animation::Target;
use fsh_scene::{BackgroundMode, ChangeLevel, Document, Editor, ImageStyle, NodeKind};
use serde_json::{json, Map, Value};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

/// Node metadata field naming a light's group; a light without one is a group of its own, by its name.
pub(crate) const GROUP_KEY: &str = "light.group";
/// The group of the environment (sky or image, its background and backplate).
pub(crate) const ENVIRONMENT: &str = "Environment";
/// The group of surfaces whose material emits light.
pub(crate) const EMISSIVE: &str = "Emissive surfaces";
/// The list `lightgroup.render` writes beside the pictures and `lightgroup.compose` reads.
pub(crate) const MANIFEST: &str = "lightgroups.json";
const PREVIEW_SIDE: u32 = 960;

fn list_schema() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn render_schema() -> Value {
    let mut s = super::output::add_schema();
    if let Some(p) = s.get_mut("properties").and_then(Value::as_object_mut) {
        for k in ["project", "name", "format", "passes", "depth", "float", "quality", "compression", "precision", "overwrite", "frame", "measurements", "alpha"] {
            p.remove(k);
        }
        p.insert("camera".into(), json!({"anyOf": [{"type": "integer", "minimum": 0}, {"type": "string"}], "description": "Camera index or name; the active camera when absent (all is refused: one picture per group)"}));
        p.insert("groups".into(), json!({"type": "array", "items": {"type": "string"}, "uniqueItems": true, "description": "Only these groups; every group when absent"}));
    }
    s
}

fn compose_schema() -> Value {
    json!({"type": "object", "properties": {
        "folder": {"type": "string", "description": "Folder lightgroup.render wrote (holds lightgroups.json)"},
        "mix": {"type": "object", "additionalProperties": {"type": "object", "properties": {
            "on": {"type": "boolean", "default": true, "description": "Include the group"},
            "exposure": {"type": "number", "minimum": -20, "maximum": 20, "default": 0, "description": "Brightness change in stops"},
            "tint": {"type": "array", "items": {"type": "number", "minimum": 0, "maximum": 100}, "minItems": 3, "maxItems": 3, "default": [1, 1, 1], "description": "Colour multiplier, linear sRGB"}
        }, "additionalProperties": false}, "description": "Per group name; a group left out is on, unchanged"},
        "path": {"type": "string", "description": "Absolute .png path to write the full-size picture to"},
        "transparent": {"type": "boolean", "default": false, "description": "Keep the pictures' alpha"},
        "preview": {"type": "integer", "minimum": 64, "maximum": 4096, "default": PREVIEW_SIDE, "description": "Longest side of the preview answered as png_base64"}
    }, "required": ["folder"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "lightgroup.list",
        description: "The document's light groups: each visible light belongs to the group its light.group metadata names (set it with scene.set_metadata), or to a group of its own by its name; the environment and emissive surfaces are groups of their own when they give light.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: list_schema,
    },
    ExtCommand {
        name: "lightgroup.render",
        description: "Queue one final render per light group into folder, each of a copy of the document with every other group off and a neutral image style, at the time shown (anim.seek), as float OpenEXR files lightgroup_<group>.exr, and write lightgroups.json there. Takes render.queue_add's size, samples, seed, denoise, transparent, camera and device arguments. The document itself is not changed; lightgroup.compose then mixes the pictures without rendering.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: render_schema,
    },
    ExtCommand {
        name: "lightgroup.compose",
        description: "Add the pictures lightgroup.render left in folder, each group with its own on switch, exposure in stops and tint, and develop the sum with the document's image style (exposure, grade, effects, display transform). Answers a preview as png_base64 and writes the full picture to path when given. Nothing is rendered.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: compose_schema,
    },
];

/// One light group: its name and the lights in it (none for the environment and emissive groups).
#[derive(Clone, Debug)]
pub(crate) struct Group {
    pub name: String,
    pub lights: Vec<NodeId>,
}

fn emissive(doc: &Document) -> Vec<MaterialKey> {
    doc.materials().iter().filter(|(_, m)| m.params.emission_luminance > 0.0).map(|(k, _)| *k).collect()
}

/// True when the environment gives light or shows in the picture: its light, its pins, a background colour, a
/// backplate or a background image.
fn environment_shows(doc: &Document) -> bool {
    let e = doc.environment();
    let c = e.background_colour;
    e.brightness > 0.0
        || !e.pins.is_empty()
        || e.backplate.is_some()
        || e.background_image.is_some()
        || (e.background == BackgroundMode::Colour && (c.r > 0.0 || c.g > 0.0 || c.b > 0.0))
}

/// The document's groups: lights by group name, then the environment, then emissive surfaces.
pub(crate) fn groups(doc: &Document) -> Vec<Group> {
    let mut by: BTreeMap<String, Vec<NodeId>> = BTreeMap::new();
    for (id, n) in doc.nodes() {
        if !matches!(n.kind, NodeKind::Light { .. }) || !doc.is_visible(*id) {
            continue;
        }
        let named = n.metadata.get(GROUP_KEY).map(|s| s.trim()).filter(|s| !s.is_empty());
        let mut name = named.map(str::to_string).unwrap_or_else(|| n.name.trim().to_string());
        if name.is_empty() {
            name = format!("Light {}", id.raw());
        }
        if name == ENVIRONMENT || name == EMISSIVE {
            name.push_str(" (lights)");
        }
        by.entry(name).or_default().push(*id);
    }
    let mut out: Vec<Group> = by.into_iter().map(|(name, lights)| Group { name, lights }).collect();
    if environment_shows(doc) {
        out.push(Group { name: ENVIRONMENT.into(), lights: Vec::new() });
    }
    if !emissive(doc).is_empty() {
        out.push(Group { name: EMISSIVE.into(), lights: Vec::new() });
    }
    out
}

/// A copy of the document lit by `group` alone, with the neutral image style (so the file is plain light).
pub(crate) fn isolate(doc: &Document, group: &Group, all: &[Group]) -> Result<Document> {
    let mut ed = Editor::new(doc.clone());
    let overriding: Vec<String> = doc
        .data()
        .animation
        .tracks
        .iter()
        .filter(|t| match &t.target {
            Target::Material { param, .. } => group.name != EMISSIVE && param == "emission_luminance",
            Target::Visibility { node } => all.iter().any(|g| g.name != group.name && g.lights.contains(node)),
            _ => false,
        })
        .map(|t| t.id.clone())
        .collect();
    for track in overriding {
        ed.dispatch("anim.remove_track", json!({"track": track}))?;
    }
    let hide: Vec<u64> = all.iter().filter(|g| g.name != group.name).flat_map(|g| g.lights.iter().map(|id| id.raw())).collect();
    if !hide.is_empty() {
        ed.dispatch("scene.set_visible", json!({"ids": hide, "visible": false}))?;
    }
    if group.name != ENVIRONMENT && environment_shows(doc) {
        let mut off = json!({"brightness": 0.0, "pins": [], "backplate": null, "background_image": null});
        if doc.environment().background == BackgroundMode::Colour {
            off["background_colour"] = json!([0.0, 0.0, 0.0]);
        }
        ed.dispatch("environment.set", json!({"values": off}))?;
    }
    if group.name != EMISSIVE {
        for k in emissive(doc) {
            ed.dispatch("material.set_params", json!({"key": k.raw(), "values": {"emission_luminance": 0.0}}))?;
        }
    }
    let neutral = serde_json::to_value(ImageStyle::default()).map_err(|e| EngineError::state(e.to_string()))?;
    ed.dispatch("image.set", neutral)?;
    Ok(ed.into_document())
}

/// The group's file stem: letters, digits, - and _ kept, everything else _.
pub(crate) fn stem(name: &str) -> String {
    let s: String = name.chars().map(|c| if c.is_alphanumeric() || c == '-' || c == '_' { c } else { '_' }).collect();
    format!("lightgroup_{s}")
}

fn list(st: &State) -> Result<Value> {
    let doc = st.editor.document();
    let gs = groups(doc);
    let rows: Vec<Value> = gs
        .iter()
        .map(|g| {
            let names: Vec<String> = g.lights.iter().filter_map(|id| doc.node(*id)).map(|n| n.name.clone()).collect();
            let kind = match g.name.as_str() {
                ENVIRONMENT => "environment",
                EMISSIVE => "emissive",
                _ => "lights",
            };
            json!({"name": g.name, "kind": kind, "lights": g.lights.iter().map(|id| id.raw()).collect::<Vec<_>>(), "light_names": names, "file": format!("{}.exr", stem(&g.name))})
        })
        .collect();
    Ok(json!({"count": rows.len(), "groups": rows, "key": GROUP_KEY}))
}

fn render(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let folder = get_str(args, "folder").filter(|f| Path::new(f).is_absolute()).ok_or_else(|| EngineError::args("lightgroup.render needs an absolute folder"))?;
    if get_str(args, "camera") == Some("all") {
        return Err(EngineError::args("lightgroup.render makes one picture per group: give one camera, not all"));
    }
    let doc = st.editor.document().clone();
    let all = groups(&st.editor.evaluated());
    if all.is_empty() {
        return Err(EngineError::args("the scene gives no light: add a light, an environment or an emissive material"));
    }
    let only: Option<Vec<String>> = match args.get("groups") {
        None | Some(Value::Null) => None,
        Some(Value::Array(a)) => Some(a.iter().filter_map(|v| v.as_str().map(str::to_string)).collect()),
        Some(_) => return Err(EngineError::args("groups must be a list of group names")),
    };
    if let Some(bad) = only.as_ref().and_then(|o| o.iter().find(|n| !all.iter().any(|g| &g.name == *n))) {
        return Err(EngineError::args(format!("no light group is called \"{bad}\"")));
    }
    std::fs::create_dir_all(folder).map_err(|e| EngineError::state(format!("cannot make {folder}: {e}")))?;
    let mut listed = Vec::new();
    let mut jobs = Vec::new();
    for g in all.iter().filter(|g| only.as_ref().is_none_or(|o| o.contains(&g.name))) {
        let copy = isolate(&doc, g, &all)?;
        let name = stem(&g.name);
        let mut a = args.clone();
        if let Some(o) = a.as_object_mut() {
            o.remove("groups");
            o.insert("format".into(), json!("exr"));
            o.insert("precision".into(), json!("float"));
            o.insert("passes".into(), json!([]));
            o.insert("name".into(), json!(name));
            o.insert("overwrite".into(), json!(true));
            o.insert("label".into(), json!(format!("Light group: {}", g.name)));
        }
        let queued = Queued { doc: copy, label: format!("Light group: {}", g.name), tokens: BTreeMap::new(), time: st.editor.time(), measure: None };
        jobs.push(queue_documents(engine, st, &a, vec![queued])?);
        listed.push(json!({"name": g.name, "file": format!("{name}.exr")}));
    }
    let manifest = json!({"version": 1, "groups": listed});
    let text = serde_json::to_string_pretty(&manifest).map_err(|e| EngineError::state(e.to_string()))?;
    std::fs::write(Path::new(folder).join(MANIFEST), text).map_err(|e| EngineError::state(format!("cannot write {MANIFEST}: {e}")))?;
    Ok(json!({"folder": folder, "groups": listed, "jobs": jobs}))
}

struct Layer {
    width: u32,
    height: u32,
    rgba: Vec<f32>,
}

fn read_layer(path: &Path) -> Result<Layer> {
    let bytes = std::fs::read(path).map_err(|e| EngineError::args(format!("cannot read {}: {e} (has its render finished?)", path.display())))?;
    let name = path.to_string_lossy();
    let d = fsh_io::decode_image(&name, &bytes).map_err(|e| EngineError::args(format!("{name}: {e}")))?;
    let fsh_io::ImagePixels::RgbaF32(rgba) = d.pixels else {
        return Err(EngineError::args(format!("{name} does not hold float pixels")));
    };
    Ok(Layer { width: d.width, height: d.height, rgba })
}

struct Mix {
    on: bool,
    gain: [f32; 3],
}

fn mix_of(v: Option<&Value>) -> Result<Mix> {
    let Some(v) = v else { return Ok(Mix { on: true, gain: [1.0; 3] }) };
    let on = v.get("on").and_then(Value::as_bool).unwrap_or(true);
    let stops = v.get("exposure").and_then(Value::as_f64).unwrap_or(0.0).clamp(-20.0, 20.0) as f32;
    let tint = match v.get("tint") {
        None | Some(Value::Null) => [1.0f32; 3],
        Some(Value::Array(a)) if a.len() == 3 => {
            let mut t = [1.0f32; 3];
            for (i, x) in a.iter().enumerate() {
                t[i] = x.as_f64().filter(|x| x.is_finite() && *x >= 0.0).ok_or_else(|| EngineError::args("tint holds three numbers from 0"))? as f32;
            }
            t
        }
        Some(_) => return Err(EngineError::args("tint holds three numbers")),
    };
    let t = Rgb::from_linear_srgb(tint);
    let g = 2f32.powf(stops);
    Ok(Mix { on, gain: [t.r * g, t.g * g, t.b * g] })
}

fn shrink(rgba: &[u8], w: u32, h: u32, side: u32) -> (Vec<u8>, u32, u32) {
    let longest = w.max(h);
    if longest <= side {
        return (rgba.to_vec(), w, h);
    }
    let (nw, nh) = ((w as u64 * side as u64 / longest as u64).max(1) as u32, (h as u64 * side as u64 / longest as u64).max(1) as u32);
    let mut out = vec![0u8; (nw * nh * 4) as usize];
    for y in 0..nh {
        let (y0, y1) = (y * h / nh, ((y + 1) * h / nh).max(y * h / nh + 1));
        for x in 0..nw {
            let (x0, x1) = (x * w / nw, ((x + 1) * w / nw).max(x * w / nw + 1));
            let mut sum = [0u32; 4];
            for sy in y0..y1.min(h) {
                for sx in x0..x1.min(w) {
                    let i = ((sy * w + sx) * 4) as usize;
                    for c in 0..4 {
                        sum[c] += rgba[i + c] as u32;
                    }
                }
            }
            let n = ((y1.min(h) - y0) * (x1.min(w) - x0)).max(1);
            let o = ((y * nw + x) * 4) as usize;
            for c in 0..4 {
                out[o + c] = (sum[c] / n) as u8;
            }
        }
    }
    (out, nw, nh)
}

fn compose(st: &State, args: &Value) -> Result<Value> {
    let folder = PathBuf::from(get_str(args, "folder").ok_or_else(|| EngineError::args("lightgroup.compose needs folder"))?);
    let text = std::fs::read_to_string(folder.join(MANIFEST)).map_err(|_| EngineError::args(format!("{} holds no {MANIFEST}: run lightgroup.render first", folder.display())))?;
    let manifest: Value = serde_json::from_str(&text).map_err(|e| EngineError::args(format!("{MANIFEST}: {e}")))?;
    let entries = manifest.get("groups").and_then(Value::as_array).cloned().unwrap_or_default();
    let mixes: Map<String, Value> = args.get("mix").and_then(Value::as_object).cloned().unwrap_or_default();
    if let Some(bad) = mixes.keys().find(|k| !entries.iter().any(|e| e.get("name").and_then(Value::as_str) == Some(k.as_str()))) {
        return Err(EngineError::args(format!("no light group is called \"{bad}\" in {MANIFEST}")));
    }
    let transparent = get_bool(args, "transparent").unwrap_or(false);
    let (mut w, mut h) = (0u32, 0u32);
    let mut sum: Vec<Rgb> = Vec::new();
    let mut alpha: Vec<f32> = Vec::new();
    let mut used = Vec::new();
    for e in &entries {
        let (Some(name), Some(file)) = (e.get("name").and_then(Value::as_str), e.get("file").and_then(Value::as_str)) else { continue };
        if file.contains(['/', '\\']) {
            return Err(EngineError::args(format!("{MANIFEST} names a file outside its folder: {file}")));
        }
        let m = mix_of(mixes.get(name))?;
        let layer = read_layer(&folder.join(file))?;
        if sum.is_empty() {
            (w, h) = (layer.width, layer.height);
            sum = vec![Rgb::BLACK; (w * h) as usize];
            alpha = vec![0.0; (w * h) as usize];
        } else if (layer.width, layer.height) != (w, h) {
            return Err(EngineError::args(format!("{file} is {}x{}, the others {w}x{h}: render every group again", layer.width, layer.height)));
        }
        for (i, p) in layer.rgba.as_chunks::<4>().0.iter().enumerate() {
            alpha[i] = alpha[i].max(p[3]);
            if m.on {
                let s = &mut sum[i];
                *s = Rgb::new(s.r + p[0] * m.gain[0], s.g + p[1] * m.gain[1], s.b + p[2] * m.gain[2]);
            }
        }
        used.push(json!({"name": name, "on": m.on}));
    }
    if sum.is_empty() {
        return Err(EngineError::args(format!("{MANIFEST} lists no group")));
    }
    if !transparent {
        alpha.iter_mut().for_each(|a| *a = 1.0);
    }
    let style = *st.editor.document().image_style();
    let image = develop(&sum, &alpha, w, h, &style, transparent);
    let mut written = Value::Null;
    if let Some(path) = get_str(args, "path") {
        let p = Path::new(path);
        if !p.is_absolute() || p.extension().and_then(|x| x.to_str()).map(str::to_ascii_lowercase).as_deref() != Some("png") {
            return Err(EngineError::args("path must be an absolute .png path"));
        }
        let png = fsh_io::write_png_rgba8(w, h, &image.rgba8)?;
        std::fs::write(p, &png).map_err(|e| EngineError::state(format!("cannot write {path}: {e}")))?;
        written = json!(path);
    }
    let side = get_u32(args, "preview")?.unwrap_or(PREVIEW_SIDE).clamp(64, 4096);
    let (small, pw, ph) = shrink(&image.rgba8, w, h, side);
    let png = fsh_io::write_png_rgba8(pw, ph, &small)?;
    Ok(json!({"width": w, "height": h, "groups": used, "path": written, "png_base64": base64(&png), "preview_width": pw, "preview_height": ph}))
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "lightgroup.list" => Some(list(st)),
        "lightgroup.render" => Some(render(engine, st, args)),
        "lightgroup.compose" => Some(compose(st, args)),
        _ => None,
    }
}
