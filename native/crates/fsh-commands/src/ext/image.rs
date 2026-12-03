//! Grading, effects, display transforms and OpenColorIO configs (0.7.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::get_str;
use fsh_render_cpu::{ocio_available, ocio_info, ocio_processor, ocio_refusal, OcioConfigInfo, OcioDisplay, DISPLAY_TRANSFORMS, NO_OCIO};
use fsh_scene::{ChangeLevel, ImageStyle, ToneMap};
use serde_json::{json, Map, Value};
use std::path::Path;

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn path_arg() -> Value {
    json!({"type": "object", "properties": {
        "path": {"type": "string", "description": "Path of a config.ocio file; the current style's config when absent"}
    }, "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "image.display_transforms",
        description: "The built-in display transforms (name, label, description, source), whether OpenColorIO configs can be read, and the current image style with its display transform; current_error says why an OpenColorIO choice cannot be built (the picture then shows PBR Neutral, named in shown).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "image.ocio_info",
        description: "An OpenColorIO config's displays with their views and defaults, looks, colour spaces and its ACEScg space, for choosing an ocio display transform; each display lists the views this engine can show (shown_views) and why the others are refused (refused_views, view to reason).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: path_arg,
    },
];

fn display_json(path: &str, d: &OcioDisplay) -> Value {
    let refused: Map<String, Value> =
        d.views.iter().filter_map(|v| ocio_refusal(Path::new(path), &d.name, v, &[]).map(|e| (v.clone(), json!(e)))).collect();
    let shown: Vec<&String> = d.views.iter().filter(|v| !refused.contains_key(*v)).collect();
    json!({"name": d.name, "views": d.views, "default_view": d.default_view, "shown_views": shown, "refused_views": refused})
}

fn info_json(path: &str, i: &OcioConfigInfo) -> Value {
    json!({
        "path": path,
        "displays": i.displays.iter().map(|d| display_json(path, d)).collect::<Vec<_>>(),
        "default_display": i.default_display,
        "looks": i.looks,
        "colour_spaces": i.colour_spaces,
        "scene_linear_ap1": i.scene_linear_ap1,
    })
}

fn current_config(style: &ImageStyle) -> Option<String> {
    match style.tone_map {
        ToneMap::Ocio(v) => Some(v.spec().config.clone()),
        _ => None,
    }
}

pub(super) fn dispatch(_engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    let style = *st.editor.document().image_style();
    match name {
        "image.display_transforms" => {
            let error = match style.tone_map {
                ToneMap::Ocio(_) => ocio_processor(style.tone_map).err(),
                _ => None,
            };
            let shown = if error.is_some() { ToneMap::Neutral.name() } else { style.tone_map.name() };
            Some(Ok(json!({
                "transforms": DISPLAY_TRANSFORMS.iter().map(|t| json!({"name": t.name, "label": t.label, "description": t.description, "source": t.source})).collect::<Vec<_>>(),
                "default": ToneMap::default().name(),
                "ocio": {"available": ocio_available(), "note": if ocio_available() { Value::Null } else { json!(NO_OCIO) }},
                "current": style.tone_map.name(),
                "current_error": error,
                "shown": shown,
                "style": serde_json::to_value(style).unwrap_or(Value::Null),
            })))
        }
        "image.ocio_info" => {
            let path = match get_str(args, "path").map(str::to_string).or_else(|| current_config(&style)) {
                Some(p) => p,
                None => return Some(Err(EngineError::args("image.ocio_info needs path (the current display transform is not an OpenColorIO one)"))),
            };
            Some(ocio_info(Path::new(&path)).map(|i| info_json(&path, &i)).map_err(EngineError::state))
        }
        _ => None,
    }
}
