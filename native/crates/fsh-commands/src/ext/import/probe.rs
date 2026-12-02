use crate::error::{EngineError, Result};
use crate::util::vec3_json;
use fsh_core::LengthUnit;
use fsh_io::{IoError, RawScene, Siblings, UpAxis, Watch};
use serde_json::{json, Value};
use std::path::Path;

/// The unit an automatic import would apply to a file of this size, as the clean-up pass guesses it.
fn guess_unit(raw: &RawScene) -> LengthUnit {
    let d = fsh_io::world_bounds(raw).diagonal().length();
    if !d.is_finite() || d < 0.5 {
        LengthUnit::Metre
    } else if d < 50.0 {
        LengthUnit::Centimetre
    } else {
        LengthUnit::Millimetre
    }
}

/// Reads a model file and describes it without touching any document.
pub(crate) fn probe(path: &Path) -> Result<Value> {
    let bytes = std::fs::read(path).map_err(|e| EngineError::from(IoError::from(e)))?;
    let file = path.file_name().and_then(|n| n.to_str()).unwrap_or("");
    let format = fsh_io::detect_model(file, &bytes).ok_or_else(|| IoError::UnknownFormat(file.to_string()))?;
    let stem = path.file_stem().and_then(|s| s.to_str()).unwrap_or("model");
    let mut raw = fsh_io::read_model_bytes(format, &bytes, stem, &Siblings::of(path), &Watch::new())?;
    raw.add_nodes_for_loose_meshes();
    let declared = raw.unit.filter(|u| *u != LengthUnit::Unspecified);
    let unit = declared.unwrap_or_else(|| guess_unit(&raw));
    let b = fsh_io::world_bounds(&raw);
    let bounds = if b.is_empty() {
        Value::Null
    } else {
        let size = b.max - b.min;
        json!({"min": vec3_json(b.min), "max": vec3_json(b.max), "size": vec3_json(size), "size_m": vec3_json(size * unit.to_metres_f32())})
    };
    Ok(json!({
        "path": path.to_string_lossy(),
        "bytes": bytes.len(),
        "name": raw.name,
        "format": format.extension(),
        "units_declared": declared.map(|u| u.as_str()),
        "units_guess": unit.as_str(),
        "unit_guessed": declared.is_none(),
        "up_axis": raw.up_axis.unwrap_or(UpAxis::Y).as_str(),
        "up_axis_declared": raw.up_axis.is_some(),
        "bounds": bounds,
        "triangles": raw.triangle_count(),
        "meshes": raw.meshes.len(),
        "nodes": raw.nodes.len(),
        "materials": raw.materials.len(),
        "textures": raw.textures.len(),
        "images_in_file": raw.images.len(),
        "texture_slots": raw.extras.iter().map(|x| x.slots.len()).sum::<usize>(),
        "warnings": raw.warnings,
    }))
}
