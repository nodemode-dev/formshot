//! Model export in every format the export writers know, and the export formats list (0.12.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::exchange::{build_scene, BuildOptions};
use crate::util::{get_str, get_u32};
use fsh_io::export::{ExportLightKind, ExportScene, ExportValue, GlbOptions, ObjOptions, PlyOptions, StlOptions};
use fsh_io::usd::{UsdForm, UsdOptions};
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::path::{Component, Path, PathBuf};

const FORMATS: &[&str] = &["glb", "obj", "stl", "ply", "usda", "usdc", "usd", "usdz"];

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "export.formats",
        description: "Model formats export.model writes: for each its extensions, what it carries (hierarchy, materials, textures, cameras, lights, variants), the side files written beside it and the options it reads.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "export.model",
        description: "Write the document as a model file: glb (binary glTF 2.0 with the material extensions, texture transforms, variants, cameras and lights), obj (with its MTL and pictures beside it), stl, ply, usda, usdc, usd or usdz. The format follows the path's extension unless format is given. Files are written whole or not at all. Cutaways are left out; the reply lists everything else left out or approximated in warnings.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: export_args,
    },
];

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn export_args() -> Value {
    json!({"type": "object", "properties": {
        "path": {"type": "string", "description": "Target file; side files (MTL, pictures, USD textures) are written beside it"},
        "format": {"type": "string", "enum": FORMATS, "description": "Model format; by default the path's extension"},
        "selection_only": {"type": "boolean", "description": "Only the selected nodes, their descendants and their ancestors (default false)"},
        "hidden": {"type": "boolean", "description": "Keep hidden nodes, marked hidden (default false: they are left out)"},
        "variants": {"type": "boolean", "description": "Carry material variants (glb: KHR_materials_variants; default true)"},
        "bake": {"type": "boolean", "description": "Bake materials a format cannot carry as mapped (graphs, labels, projections, map settings) into pictures (default false)"},
        "bake_size": {"type": "integer", "minimum": 16, "maximum": 8192, "description": "Square size of baked pictures in pixels (default 1024)"},
        "native": {"type": "boolean", "description": "glb: write each material's and light's FormShot JSON into its extras so FormShot reopens them exactly (default false)"},
        "ascii": {"type": "boolean", "description": "stl and ply: write text instead of binary (default false)"}
    }, "required": ["path"], "additionalProperties": false})
}

fn formats_json() -> Value {
    let row = |format: &str, extensions: &[&str], carries: &str, side: &str, options: &[&str]| {
        json!({"format": format, "extensions": extensions, "carries": carries, "side_files": side, "options": options})
    };
    let common = ["selection_only", "hidden"];
    let with = |extra: &[&'static str]| -> Vec<&'static str> { common.iter().copied().chain(extra.iter().copied()).collect() };
    json!({"formats": [
        row("glb", &["glb"], "hierarchy, shared meshes, metallic-roughness materials with their extensions, textures, cameras, lights, variants, metadata", "none", &with(&["variants", "bake", "bake_size", "native"])),
        row("obj", &["obj"], "meshes in world space with UVs and normals, MTL materials and their pictures", "<name>.mtl and pictures", &with(&["bake", "bake_size"])),
        row("stl", &["stl"], "triangles in world space", "none", &with(&["ascii"])),
        row("ply", &["ply"], "triangles in world space with normals, UVs and colours", "none", &with(&["ascii"])),
        row("usda", &["usda"], "hierarchy, meshes, preview surface and OpenPBR materials, cameras, lights", "textures folder", &with(&["bake", "bake_size"])),
        row("usdc", &["usdc", "usd"], "as usda, in the binary crate form", "textures folder", &with(&["bake", "bake_size"])),
        row("usdz", &["usdz"], "an AR package: preview surface materials and their textures inside the file", "none", &with(&["bake", "bake_size"])),
    ]})
}

fn format_of(path: &Path, given: Option<&str>) -> Result<String> {
    let f = match given {
        Some(f) => f.to_ascii_lowercase(),
        None => path.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default(),
    };
    if FORMATS.contains(&f.as_str()) {
        Ok(f)
    } else {
        Err(EngineError::args(format!("unknown model format \"{f}\" (glb, obj, stl, ply, usda, usdc, usd or usdz)")))
    }
}

fn flag(args: &Value, k: &str, default: bool) -> Result<bool> {
    match args.get(k) {
        None | Some(Value::Null) => Ok(default),
        Some(Value::Bool(b)) => Ok(*b),
        Some(_) => Err(EngineError::args(format!("{k} must be true or false"))),
    }
}

fn write(path: &Path, bytes: &[u8]) -> Result<()> {
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::File(format!("{} cannot be written: this build has no file system", path.display())));
    }
    fsh_format::atomic_write(path, bytes).map_err(EngineError::from)
}

fn side_path(folder: &Path, rel: &str) -> Result<PathBuf> {
    let p = Path::new(rel);
    if p.components().any(|c| !matches!(c, Component::Normal(_))) {
        return Err(EngineError::state(format!("a writer named the side file \"{rel}\" outside the export's folder")));
    }
    Ok(folder.join(p))
}

fn opb(m: &fsh_io::export::ExportMaterial, k: &str) -> f32 {
    match m.openpbr.get(k) {
        Some(ExportValue::Float(v)) => *v,
        _ => 0.0,
    }
}

fn colour_not_white(m: &fsh_io::export::ExportMaterial, k: &str) -> bool {
    matches!(m.openpbr.get(k), Some(ExportValue::Colour(c)) if c.iter().any(|v| (v - 1.0).abs() > 1.0e-4))
}

fn glb_warnings(scene: &ExportScene, native: bool) -> Vec<String> {
    let mut out = Vec::new();
    for l in &scene.lights {
        if matches!(l.kind, ExportLightKind::Rect { .. } | ExportLightKind::Disc { .. }) {
            let note = if native { "; the FormShot JSON in its extras keeps the area light for FormShot" } else { "" };
            out.push(format!("area light {} is written as a wide spot light of the same on-axis intensity (glTF has no area lights){note}", l.name));
        }
    }
    let kept = if native { "; the FormShot JSON in its extras keeps it" } else { "" };
    for m in &scene.materials {
        let mut lost = Vec::new();
        if opb(m, "subsurface_weight") > 0.0 {
            lost.push("subsurface");
        }
        if opb(m, "coat_weight") > 0.0 && (colour_not_white(m, "coat_color") || (opb(m, "coat_ior") - 1.5).abs() > 1.0e-4) {
            lost.push("coat tint and index of refraction");
        }
        if opb(m, "base_diffuse_roughness") > 0.0 {
            lost.push("diffuse roughness");
        }
        if matches!(m.openpbr.get("transmission_scatter"), Some(ExportValue::Colour(c)) if c.iter().any(|v| *v > 0.0)) {
            lost.push("volume scattering");
        }
        if !lost.is_empty() {
            out.push(format!("material {}: glTF has no {}{kept}", m.name, lost.join(", ")));
        }
    }
    out
}

fn format_warnings(scene: &ExportScene, format: &str) -> Vec<String> {
    let mut out = Vec::new();
    let plural = |n: usize, one: &str, many: &str| if n == 1 { format!("1 {one}") } else { format!("{n} {many}") };
    let no_lights = matches!(format, "obj" | "stl" | "ply" | "usdz");
    if no_lights && !scene.lights.is_empty() {
        out.push(format!("{} left out ({format} carries no lights)", plural(scene.lights.len(), "light was", "lights were")));
    }
    if matches!(format, "obj" | "stl" | "ply") && !scene.cameras.is_empty() {
        out.push(format!("{} left out ({format} carries no cameras)", plural(scene.cameras.len(), "camera was", "cameras were")));
    }
    if matches!(format, "stl" | "ply") && !scene.materials.is_empty() {
        out.push(format!("{} left out ({format} carries no materials)", plural(scene.materials.len(), "material was", "materials were")));
    }
    out
}

fn export_model(st: &mut State, args: &Value) -> Result<Value> {
    const KNOWN: [&str; 9] = ["path", "format", "selection_only", "hidden", "variants", "bake", "bake_size", "native", "ascii"];
    if let Some(k) = args.as_object().and_then(|o| o.keys().find(|k| !KNOWN.contains(&k.as_str()))) {
        return Err(EngineError::args(format!("unknown argument \"{k}\" (export.model takes {})", KNOWN.join(", "))));
    }
    let path = PathBuf::from(get_str(args, "path").filter(|p| !p.is_empty()).ok_or_else(|| EngineError::args("export.model needs path"))?);
    let format = format_of(&path, get_str(args, "format"))?;
    let bake_size = get_u32(args, "bake_size")?.unwrap_or(1024);
    if !(16..=8192).contains(&bake_size) {
        return Err(EngineError::args("bake_size must be within 16..8192"));
    }
    let opts = BuildOptions {
        selection_only: flag(args, "selection_only", false)?,
        hidden: flag(args, "hidden", false)?,
        variants: flag(args, "variants", true)? && format == "glb",
        bake: flag(args, "bake", false)?,
        bake_size,
        native: flag(args, "native", false)? && format == "glb",
    };
    let ascii = flag(args, "ascii", false)?;
    let scene = build_scene(st, &opts)?;
    let mut warnings = scene.warnings.clone();
    warnings.extend(format_warnings(&scene, &format));
    let folder = path.parent().map(Path::to_path_buf).unwrap_or_default();
    let stem = path.file_stem().and_then(|s| s.to_str()).unwrap_or("model").to_string();
    let mut side: Vec<(PathBuf, Vec<u8>)> = Vec::new();
    let main = match format.as_str() {
        "glb" => {
            warnings.extend(glb_warnings(&scene, opts.native));
            fsh_io::export::write_glb_scene(&scene, &GlbOptions { native: opts.native })?
        }
        "obj" => {
            let mtl_name = format!("{stem}.mtl");
            let files = fsh_io::export::write_obj(&scene, &ObjOptions { mtl_name: mtl_name.clone() })?;
            if !files.mtl.is_empty() {
                side.push((side_path(&folder, &mtl_name)?, files.mtl));
            }
            for (name, bytes) in files.images {
                side.push((side_path(&folder, &name)?, bytes));
            }
            files.obj
        }
        "stl" => fsh_io::export::write_stl(&scene, &StlOptions { ascii })?,
        "ply" => fsh_io::export::write_ply(&scene, &PlyOptions { ascii })?,
        "usdz" => fsh_io::usd::write_usdz(&scene, &UsdOptions { ar: true })?,
        f => {
            let form = if f == "usda" { UsdForm::Text } else { UsdForm::Crate };
            let (layer, files) = fsh_io::usd::write_usd(&scene, &UsdOptions::default(), form)?;
            for (name, bytes) in files {
                side.push((side_path(&folder, &name)?, bytes));
            }
            layer
        }
    };
    let mut written = Vec::new();
    for (p, bytes) in &side {
        if let Some(dir) = p.parent().filter(|d| !d.as_os_str().is_empty()) {
            std::fs::create_dir_all(dir).map_err(|e| EngineError::File(format!("cannot create {}: {e}", dir.display())))?;
        }
        write(p, bytes)?;
        written.push(p.to_string_lossy().into_owned());
    }
    write(&path, &main)?;
    Ok(json!({
        "ok": true,
        "change": "none",
        "path": path.to_string_lossy(),
        "format": format,
        "bytes": main.len(),
        "side_files": written,
        "nodes": scene.nodes.len(),
        "meshes": scene.meshes.len(),
        "materials": scene.materials.len(),
        "images": scene.images.len(),
        "cameras": scene.cameras.len(),
        "lights": scene.lights.len(),
        "variants": scene.variants.len(),
        "baked": opts.bake,
        "native": opts.native,
        "warnings": warnings,
    }))
}

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "export.formats" => super::matimport::check_keys(args, &[]).map(|_| formats_json()),
        "export.model" => export_model(st, args),
        _ => return None,
    })
}
