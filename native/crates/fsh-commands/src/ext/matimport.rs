//! Importing materials: MaterialX documents and PBR texture sets (0.12.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::get_str;
use fsh_io::mapset::{self, Projection};
use fsh_io::mtlx;
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

pub(super) mod apply;

fn path_prop() -> Value {
    json!({"type": "string", "description": "A .mtlx file, a folder of maps, a ZIP archive of maps, or one map of a set"})
}

fn probe_schema() -> Value {
    json!({"type": "object", "properties": {"path": path_prop()}, "required": ["path"], "additionalProperties": false})
}

fn mtlx_schema() -> Value {
    json!({"type": "object", "properties": {
        "path": {"type": "string", "description": "The .mtlx file; image paths in it start at its folder"},
        "materials": {"type": "array", "items": {"type": "string"}, "description": "Names of the materials to add; every material the document holds when absent"}
    }, "required": ["path"], "additionalProperties": false})
}

fn maps_schema() -> Value {
    json!({"type": "object", "properties": {
        "path": path_prop(),
        "name": {"type": "string", "description": "Material name; with several sets, put before each set's name"},
        "projection": {"type": "string", "enum": ["triplanar", "uv"], "default": "triplanar", "description": "triplanar: three axis planes in object space, one repeat per the set's real-world size (1 m unless the set declares one); uv: the part's first uv set, one repeat per uv unit"}
    }, "required": ["path"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "material.probe_import",
        description: "Read a MaterialX document or a PBR texture set without changing the document: for .mtlx {kind: materialx, version, colorspace, materials: [{name, model, type, params (OpenPBR names the file sets), maps: [{input, file, path, exists, role, colour_space, channel, projection, scale, offset, rotation, invert, range, multiply, strength, flip_y}], warnings}], skipped, warnings}; for a folder, ZIP or map file {kind: maps, container, sets: [{name, key, size_m, size_from, maps: [{role, file, path, directx, decoded}], skipped}], unmatched, materialx, warnings, drafts (what material.import_maps would add)}.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: probe_schema,
    },
    ExtCommand {
        name: "material.import_mtlx",
        description: "Add the materials of a MaterialX document (open_pbr_surface, standard_surface, UsdPreviewSurface and gltf_pbr surfaces) as FormShot materials with their texture slots, images kept in the project, as one undo step. Answers {keys, materials: [{key, name, model, type, slots, warnings}], warnings, textures: {embedded, referenced, missing, skipped}}.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: mtlx_schema,
    },
    ExtCommand {
        name: "material.import_maps",
        description: "Add one material per PBR texture set found in a folder, a ZIP archive or the folder of one map (roles from the last role word of each file name: base colour, roughness or glossiness, metalness, normal OpenGL or DirectX, height, occlusion, opacity, emission, specular, sheen, coat), images kept in the project, as one undo step. Answers {keys, materials: [{key, name, model, type, slots, warnings}], warnings, textures}.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: maps_schema,
    },
];

fn path_arg(args: &Value) -> Result<PathBuf> {
    let p = get_str(args, "path").filter(|p| !p.trim().is_empty()).ok_or_else(|| EngineError::args("needs path"))?;
    let p = PathBuf::from(p);
    if !p.exists() {
        return Err(EngineError::args(format!("{} does not exist", p.display())));
    }
    Ok(p)
}

fn is_mtlx(p: &Path) -> bool {
    if p.extension().and_then(|e| e.to_str()).is_some_and(|e| e.eq_ignore_ascii_case("mtlx")) {
        return true;
    }
    if !p.is_file() {
        return false;
    }
    let mut head = vec![0u8; 4096];
    let n = std::fs::File::open(p).and_then(|mut f| std::io::Read::read(&mut f, &mut head)).unwrap_or(0);
    head.truncate(n);
    mtlx::is_mtlx(&head)
}

pub(super) fn check_keys(args: &Value, allowed: &[&str]) -> Result<()> {
    if let Some(o) = args.as_object() {
        if let Some(k) = o.keys().find(|k| !allowed.contains(&k.as_str())) {
            return Err(EngineError::args(format!("unknown argument \"{k}\"")));
        }
    }
    Ok(())
}

fn probe(args: &Value) -> Result<Value> {
    check_keys(args, &["path"])?;
    let path = path_arg(args)?;
    if is_mtlx(&path) {
        return Ok(mtlx::read_mtlx(&path)?.to_json());
    }
    let scan = mapset::scan(&path)?;
    let mut v = scan.to_json();
    v["drafts"] = json!(scan.sets.iter().map(|s| mapset::draft(s, Projection::Triplanar, None).to_json()).collect::<Vec<_>>());
    Ok(v)
}

fn import_mtlx(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    check_keys(args, &["path", "materials"])?;
    let path = path_arg(args)?;
    if !is_mtlx(&path) {
        return Err(EngineError::args(format!("{} is not a MaterialX document (material.import_maps reads folders, ZIP archives and maps)", path.display())));
    }
    let read = mtlx::read_mtlx(&path)?;
    let mut warnings = read.warnings.clone();
    let mut drafts = read.materials;
    if let Some(list) = args.get("materials").filter(|v| !v.is_null()) {
        let names: Vec<String> = list
            .as_array()
            .ok_or_else(|| EngineError::args("materials must be a list of names"))?
            .iter()
            .map(|v| v.as_str().map(str::to_string).ok_or_else(|| EngineError::args("materials must be a list of names")))
            .collect::<Result<_>>()?;
        for n in names.iter().filter(|n| !drafts.iter().any(|d| &&d.name == n)) {
            warnings.push(format!("{n}: no material of that name in the document"));
        }
        drafts.retain(|d| names.contains(&d.name));
    }
    if drafts.is_empty() {
        return Err(EngineError::args(format!("{} holds no material FormShot can read{}", path.display(), if warnings.is_empty() { String::new() } else { format!(" ({})", warnings.join("; ")) })));
    }
    let label = format!("Import materials from {}", file_label(&path));
    let mut reply = apply::add(engine, st, drafts, &label, warnings)?;
    reply["name"] = json!("material.import_mtlx");
    reply["source"] = json!(read.path.to_string_lossy());
    Ok(reply)
}

fn import_maps(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    check_keys(args, &["path", "name", "projection"])?;
    let path = path_arg(args)?;
    let projection = match get_str(args, "projection") {
        None => Projection::Triplanar,
        Some(p) => Projection::parse(p).ok_or_else(|| EngineError::args(format!("unknown projection \"{p}\" (triplanar or uv)")))?,
    };
    let scan = mapset::scan(&path)?;
    if scan.sets.is_empty() {
        let mut why = format!("{} holds no maps whose names carry a role word", path.display());
        if !scan.unmatched.is_empty() {
            why.push_str(&format!(" (images without one: {})", scan.unmatched.join(", ")));
        }
        return Err(EngineError::args(why));
    }
    let name = get_str(args, "name").map(str::trim).filter(|n| !n.is_empty());
    let several = scan.sets.len() > 1;
    let drafts = scan
        .sets
        .iter()
        .map(|s| {
            let n = name.map(|n| if several { format!("{n} {}", s.name) } else { n.to_string() });
            mapset::draft(s, projection, n.as_deref())
        })
        .collect();
    let label = format!("Import maps from {}", file_label(&path));
    let mut reply = apply::add(engine, st, drafts, &label, scan.warnings.clone())?;
    reply["name"] = json!("material.import_maps");
    reply["source"] = json!(scan.path.to_string_lossy());
    reply["sets"] = json!(scan.sets.iter().map(mapset::MapSet::to_json).collect::<Vec<_>>());
    Ok(reply)
}

fn file_label(p: &Path) -> String {
    p.file_name().and_then(|n| n.to_str()).unwrap_or("files").to_string()
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "material.probe_import" => probe(args),
        "material.import_mtlx" => import_mtlx(engine, st, args),
        "material.import_maps" => import_maps(engine, st, args),
        _ => return None,
    })
}
