//! Lights, environment pins, the finite dome, backplates and studio presets (0.7.0): IES files and pictures brought
//! into the project, studio presets read from files and captured, and the IES loader the renderers are handed.

mod studios;

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::textures::texture_location;
use crate::util::{get_str, key_of};
use fsh_core::{DocKey, NodeId, TextureKey};
use fsh_format::Project;
use fsh_scene::lighting::commands::{EnvironmentSetImage, ImageRole, LightSetIes};
use fsh_scene::lighting::studio::capture_studio;
use fsh_scene::lighting::{IesIntensity, IesTable};
use fsh_scene::{ChangeLevel, Command, LightShape, NodeKind, RenderSnapshot};
use serde_json::{json, Value};
use std::path::Path;
use std::sync::Arc;

/// Largest studio preset file `studio.apply` reads.
const MAX_PRESET_BYTES: u64 = 16 << 20;

fn ies_info_args() -> Value {
    json!({"type": "object", "properties": {
        "path": {"type": "string", "description": "An .ies file (relative paths start at the document's folder); fshot: members are read from the project. Without path and texture, the document's profiles are listed with their load status"},
        "texture": {"type": ["integer", "string"], "description": "A document texture holding an .ies file, instead of path"},
        "table": {"type": "boolean", "default": false, "description": "Include the resampled table's values (361 per row)"}
    }, "additionalProperties": false})
}

fn load_ies_args() -> Value {
    json!({"type": "object", "properties": {
        "id": {"type": ["integer", "string"], "description": "Point or spot light node"},
        "path": {"type": "string", "description": "The .ies file; it is checked, then kept inside the project"},
        "multiplier": {"type": "number", "minimum": 0, "description": "Intensity multiplier (default 1, or the light's current one)"},
        "rotation": {"type": "number", "description": "Turn about the light's axis in radians"},
        "intensity": {"type": "string", "enum": ["power", "file"], "description": "Strength from the light's power or from the file's candela"}
    }, "required": ["id", "path"], "additionalProperties": false})
}

fn load_image_args() -> Value {
    json!({"type": "object", "properties": {
        "role": {"type": "string", "enum": ["backplate", "background"], "description": "The backplate (placed in the frame) or the background image (equirectangular)"},
        "path": {"type": "string", "description": "A PNG, JPEG, Radiance HDR or OpenEXR file; it is kept inside the project"},
        "colour_space": {"type": "string", "enum": ["srgb", "linear", "acescg", "data"], "description": "Colour space; by default linear for .hdr and .exr, else sRGB"},
        "values": {"type": "object", "description": "Fields of the picture to set as well (fit, intensity, enabled, rotation, reflections)"}
    }, "required": ["role", "path"], "additionalProperties": false})
}

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn studio_apply_args() -> Value {
    let preset = fsh_scene::catalogue()
        .into_iter()
        .find(|c| c.name == "studio.apply_preset")
        .map(|c| c.schema)
        .unwrap_or_else(|| json!({"type": "object"}));
    let mut s = preset.clone();
    let object = s["properties"]["preset"].clone();
    s["properties"]["preset"] = json!({"anyOf": [object, {"type": "string", "description": "Path of a preset JSON file"}], "description": "A preset object, or the path of a preset file"});
    s
}

fn capture_args() -> Value {
    json!({"type": "object", "properties": {
        "name": {"type": "string", "description": "Name of the captured preset"},
        "path": {"type": "string", "description": "Also write the preset as a JSON file here (relative paths start at the document's folder)"},
        "nodes": {"type": "array", "items": {"type": ["integer", "string"]}, "description": "The product: these nodes' parts (default every visible part)"}
    }, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "light.ies_info",
        description: "Read an IES (LM-63) file and report its edition, keywords, tilt, photometric type, angle ranges, symmetry, peak candela and lumens (optionally the resampled table); without a file, list the document's profiles and whether each loads.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: ies_info_args,
    },
    ExtCommand {
        name: "light.load_ies",
        description: "Check an IES file, keep it inside the project and give a point or spot light that profile, as one undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: load_ies_args,
    },
    ExtCommand {
        name: "environment.load_image",
        description: "Keep a picture inside the project and make it the backplate or the background image, as one undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: load_image_args,
    },
    ExtCommand {
        name: "studio.list",
        description: "The studio presets: the built-in ones from the app's library, then the user's own from the user library's studios folder, each with its id, name, description, lights, environment, views, image style, the file path studio.apply takes, and valid plus error (a preset that does not validate is listed with its error).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "studio.apply",
        description: "Apply a studio preset (an object or a preset file) to the document as one undo step; see studio.apply_preset for the options.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: studio_apply_args,
    },
    ExtCommand {
        name: "studio.capture",
        description: "The current lights, environment, ground, cameras, image style and render settings as a studio preset normalised to the product's radius, with notes on what was left out; with path, also written as a preset file. The document is not changed.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: capture_args,
    },
];

fn base(st: &State) -> Option<&Path> {
    st.path.as_deref().and_then(Path::parent)
}

/// Bytes of a file a document names: an `fshot:` member from the project, otherwise from disk (relative paths start
/// at the document's folder).
pub(super) fn file_bytes(st: &State, path: &str, limit: u64) -> Result<Vec<u8>> {
    bytes_of(&st.kept, base(st), path, limit)
}

fn bytes_of(project: &Project, folder: Option<&Path>, path: &str, limit: u64) -> Result<Vec<u8>> {
    if path.starts_with(fsh_format::EMBED_SCHEME) {
        return project.texture_bytes(path).map(<[u8]>::to_vec).ok_or_else(|| EngineError::File(format!("the project holds no member {path}")));
    }
    let at = texture_location(path, folder);
    let meta = std::fs::metadata(&at).map_err(|e| EngineError::File(format!("{}: {e}", at.display())))?;
    if !meta.is_file() || meta.len() > limit {
        return Err(EngineError::File(format!("{} is not a file of at most {} MiB", at.display(), limit >> 20)));
    }
    std::fs::read(&at).map_err(|e| EngineError::File(format!("{}: {e}", at.display())))
}

fn ies_err(e: fsh_io::ies::IesError) -> EngineError {
    EngineError::Io { code: "ies", message: e.to_string() }
}

/// The IES tables of a snapshot, one per `snap.lighting.ies` in order: a file that cannot be read or parsed stands as
/// `IesTable::uniform()`, with a warning naming it. Wave 2 hands these to the renderers.
pub(crate) fn ies_tables(st: &State, snap: &RenderSnapshot) -> (Vec<Arc<IesTable>>, Vec<String>) {
    tables_from(snap, |path, limit| file_bytes(st, path, limit))
}

/// `ies_tables` for a project read from disk, which is not the open document.
pub(crate) fn project_ies_tables(project: &Project, folder: Option<&Path>, snap: &RenderSnapshot) -> (Vec<Arc<IesTable>>, Vec<String>) {
    tables_from(snap, |path, limit| bytes_of(project, folder, path, limit))
}

fn tables_from(snap: &RenderSnapshot, read: impl Fn(&str, u64) -> Result<Vec<u8>>) -> (Vec<Arc<IesTable>>, Vec<String>) {
    let mut out = Vec::with_capacity(snap.lighting.ies.len());
    let mut warnings = Vec::new();
    for p in &snap.lighting.ies {
        let table = read(&p.path, fsh_io::ies::MAX_IES_BYTES as u64).and_then(|b| fsh_io::ies::read_table(&b).map_err(ies_err));
        match table {
            Ok(t) => out.push(Arc::new(t)),
            Err(e) => {
                warnings.push(format!("IES profile {}: {e}; the light shines evenly instead", p.path));
                out.push(Arc::new(IesTable::uniform()));
            }
        }
    }
    (out, warnings)
}

fn table_json(t: &IesTable, values: bool) -> Value {
    let mut v = json!({
        "horizontal": t.horizontal,
        "vertical": fsh_scene::lighting::IES_VERTICAL,
        "peak_candela": t.peak_candela,
        "flux_per_peak": t.flux_per_peak,
        "lumens": t.peak_candela * t.flux_per_peak,
    });
    if values {
        v["values"] = json!(t.values);
    }
    v
}

fn ies_info(st: &State, args: &Value) -> Result<Value> {
    let want_table = args.get("table").and_then(Value::as_bool).unwrap_or(false);
    let path = match (get_str(args, "path"), args.get("texture").and_then(key_of)) {
        (Some(p), _) => p.to_string(),
        (None, Some(k)) => {
            st.editor.document().textures().get(&TextureKey::from_raw(k)).map(|t| t.path.clone()).ok_or_else(|| EngineError::args(format!("no texture {k}")))?
        }
        (None, None) => {
            let snap = st.editor.snapshot();
            let (tables, warnings) = ies_tables(st, &snap);
            let profiles: Vec<Value> = snap
                .lighting
                .ies
                .iter()
                .zip(&tables)
                .map(|(p, t)| json!({"texture": p.key.raw(), "path": p.path, "table": table_json(t, want_table)}))
                .collect();
            return Ok(json!({"profiles": profiles, "warnings": warnings}));
        }
    };
    let bytes = file_bytes(st, &path, fsh_io::ies::MAX_IES_BYTES as u64)?;
    let file = fsh_io::ies::parse(&bytes).map_err(ies_err)?;
    let mut info = file.info();
    info["path"] = json!(path);
    if want_table {
        if let Ok(t) = file.to_table() {
            info["table"] = table_json(&t, true);
        }
    }
    Ok(info)
}

fn node_arg(args: &Value) -> Result<NodeId> {
    args.get("id").and_then(key_of).map(NodeId::from_raw).ok_or_else(|| EngineError::args("id must be a node id"))
}

fn existing_texture(st: &State, path: &str) -> Option<TextureKey> {
    st.editor.document().textures().iter().find(|(_, t)| t.path == path).map(|(k, _)| *k)
}

fn keep_member(st: &mut State, bytes: Vec<u8>, ext: &str) -> Result<(String, bool)> {
    let member = fsh_format::texture_member(&bytes, ext).ok_or_else(|| EngineError::args(format!("cannot keep a .{ext} file")))?;
    let path = format!("{}{member}", fsh_format::EMBED_SCHEME);
    let new = !st.kept.textures.contains_key(&member);
    st.kept.textures.entry(member).or_insert(bytes);
    Ok((path, new))
}

fn run(engine: &Engine, st: &mut State, cmd: Command, embedded: bool) -> Result<Value> {
    let out = st.editor.execute(cmd)?;
    st.note(&out);
    st.journal_embedded(embedded);
    Ok(engine.changed(st, &out, false))
}

fn load_ies(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let id = node_arg(args)?;
    match st.editor.document().node(id).map(|n| &n.kind) {
        Some(NodeKind::Light { light }) if matches!(light.shape, LightShape::Point { .. } | LightShape::Spot { .. }) => {}
        Some(NodeKind::Light { .. }) => return Err(EngineError::args("IES profiles shape point and spot lights only")),
        _ => return Err(EngineError::args(format!("{} is not a light node", id.raw()))),
    }
    let path = get_str(args, "path").filter(|p| !p.trim().is_empty()).ok_or_else(|| EngineError::args("path must name an .ies file"))?;
    let bytes = file_bytes(st, path, fsh_io::ies::MAX_IES_BYTES as u64)?;
    let file = fsh_io::ies::parse(&bytes).map_err(ies_err)?;
    let table = file.to_table().map_err(ies_err)?;
    let (member, new) = if path.starts_with(fsh_format::EMBED_SCHEME) { (path.to_string(), false) } else { keep_member(st, bytes, "ies")? };
    let texture = existing_texture(st, &member);
    let number = |k: &str| args.get(k).and_then(Value::as_f64).map(|v| v as f32);
    let intensity = match get_str(args, "intensity") {
        None => None,
        Some("power") => Some(IesIntensity::Power),
        Some("file") => Some(IesIntensity::File),
        Some(o) => return Err(EngineError::args(format!("intensity must be power or file, not {o}"))),
    };
    let cmd = LightSetIes {
        id,
        texture,
        path: texture.is_none().then(|| member.clone()),
        multiplier: number("multiplier"),
        rotation: number("rotation"),
        intensity,
        clear: false,
        texture_key: None,
    };
    let mut reply = run(engine, st, Command::LightSetIes(cmd), new)?;
    reply["path"] = json!(member);
    reply["table"] = table_json(&table, false);
    reply["file_warnings"] = json!(file.warnings);
    Ok(reply)
}

fn load_image(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let role = match get_str(args, "role") {
        Some("backplate") => ImageRole::Backplate,
        Some("background") => ImageRole::Background,
        _ => return Err(EngineError::args("role must be backplate or background")),
    };
    let path = get_str(args, "path").filter(|p| !p.trim().is_empty()).ok_or_else(|| EngineError::args("path must name a picture"))?;
    let mut probe = json!({"texture": {"path": path}});
    let new = crate::textures::embed_command_path(st, "texture.add", &mut probe);
    let member = probe["texture"]["path"].as_str().unwrap_or(path).to_string();
    if !member.starts_with(fsh_format::EMBED_SCHEME) {
        return Err(EngineError::File(format!("{path} is not a readable PNG, JPEG, Radiance HDR or OpenEXR file of at most 256 MiB")));
    }
    let texture = existing_texture(st, &member);
    let cmd = EnvironmentSetImage {
        role,
        texture,
        path: texture.is_none().then(|| member.clone()),
        colour_space: get_str(args, "colour_space").map(str::to_string),
        values: args.get("values").cloned().unwrap_or(Value::Null),
        clear: false,
        texture_key: None,
    };
    let mut reply = run(engine, st, Command::EnvironmentSetImage(cmd), new)?;
    reply["path"] = json!(member);
    Ok(reply)
}

/// Keeps the HDRI a preset's environment names inside the project, as `environment.set` does: a relative path starts
/// at the preset file's folder (or the document's for a preset object). True when a member new to the project was kept.
fn embed_preset_hdri(st: &mut State, preset: &mut Value, folder: Option<&Path>) -> bool {
    let Some(source) = preset.pointer_mut("/environment/source") else { return false };
    if source.get("kind").and_then(Value::as_str) != Some("hdri") {
        return false;
    }
    let Some(path) = source.get("path").and_then(Value::as_str).map(str::to_string) else { return false };
    if path.starts_with(fsh_format::EMBED_SCHEME) || path.starts_with("builtin:") {
        return false;
    }
    let at = match folder {
        Some(f) if Path::new(&path).is_relative() => f.join(&path).to_string_lossy().into_owned(),
        _ => path,
    };
    let mut probe = json!({"values": {"source": {"kind": "hdri", "path": at}}});
    let new = crate::textures::embed_command_path(st, "environment.set", &mut probe);
    source["path"] = probe["values"]["source"]["path"].clone();
    new
}

fn studio_apply(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let mut args = args.clone();
    let mut folder = base(st).map(Path::to_path_buf);
    if let Some(path) = args.get("preset").and_then(Value::as_str).map(str::to_string) {
        let bytes = file_bytes(st, &path, MAX_PRESET_BYTES)?;
        let v: Value = serde_json::from_slice(&bytes).map_err(|e| EngineError::args(format!("{path} is not a studio preset: {e}")))?;
        folder = texture_location(&path, base(st)).parent().map(Path::to_path_buf);
        args["preset"] = v;
    }
    let embedded = match args.get_mut("preset") {
        Some(p) => {
            let mut p = std::mem::take(p);
            let new = embed_preset_hdri(st, &mut p, folder.as_deref());
            args["preset"] = p;
            new
        }
        None => false,
    };
    let cmd = Command::from_name_args("studio.apply_preset", args)?;
    let out = st.editor.execute(cmd)?;
    st.note(&out);
    st.journal_embedded(embedded);
    let plan = match &out.command {
        Some(Command::StudioApplyPreset(a)) => a.plan.as_ref().map(|p| serde_json::to_value(p).unwrap_or(Value::Null)),
        _ => None,
    };
    let mut reply = engine.changed(st, &out, false);
    reply["plan"] = plan.unwrap_or(Value::Null);
    Ok(reply)
}

fn studio_capture(st: &State, args: &Value) -> Result<Value> {
    let name = get_str(args, "name").unwrap_or("Captured studio");
    let nodes: Vec<NodeId> = match args.get("nodes") {
        Some(Value::Array(a)) => a.iter().map(|v| key_of(v).map(NodeId::from_raw).ok_or_else(|| EngineError::args("nodes must be node ids"))).collect::<Result<_>>()?,
        Some(_) => return Err(EngineError::args("nodes must be a list of node ids")),
        None => Vec::new(),
    };
    let (preset, notes) = capture_studio(st.editor.document(), name, &nodes)?;
    let mut reply = json!({"preset": preset, "notes": notes});
    if let Some(path) = get_str(args, "path").filter(|p| !p.trim().is_empty()) {
        let at = texture_location(path, base(st));
        let mut text = serde_json::to_string_pretty(&reply["preset"]).map_err(|e| EngineError::state(e.to_string()))?;
        text.push('\n');
        fsh_format::atomic_write(&at, text.as_bytes())?;
        reply["path"] = json!(at.to_string_lossy());
    }
    Ok(reply)
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "light.ies_info" => ies_info(st, args),
        "light.load_ies" => load_ies(engine, st, args),
        "environment.load_image" => load_image(engine, st, args),
        "studio.list" => Ok(studios::list()),
        "studio.apply" => studio_apply(engine, st, args),
        "studio.capture" => studio_capture(st, args),
        _ => return None,
    })
}
