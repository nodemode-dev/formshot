use crate::error::{EngineError, Result};
use crate::util::{get_f32, get_str};
use fsh_core::Rgb;
use fsh_scene::Document;
use serde_json::{json, Map, Value};

/// One name the window (or an older caller) dispatches that is not a catalogue command, or a short argument form of one.
#[derive(Clone, Copy, Debug)]
pub struct Alias {
    /// Name as dispatched.
    pub name: &'static str,
    /// Catalogue command it runs.
    pub target: &'static str,
    /// How the fields map, for people and the catalogue.
    pub fields: &'static str,
}

/// Every alias and short form, in one table. Short forms keep their catalogue name and are used when `values` is absent.
pub const ALIASES: &[Alias] = &[
    Alias { name: "node.set_visible", target: "scene.set_visible", fields: "{id, visible} -> {ids: [id], visible}" },
    Alias { name: "node.set_locked", target: "scene.set_locked", fields: "{id, locked} -> {ids: [id], locked}" },
    Alias { name: "node.rename", target: "scene.rename", fields: "{id, name} unchanged" },
    Alias { name: "node.remove", target: "scene.remove", fields: "{id} or {ids} -> {ids}" },
    Alias { name: "document.new", target: "file.new", fields: "{path?, title?, template?} unchanged" },
    Alias { name: "document.open", target: "file.open", fields: "{path} unchanged" },
    Alias { name: "document.import", target: "file.import", fields: "{path, name?, options?} unchanged" },
    Alias { name: "document.save", target: "file.save", fields: "{path?} unchanged" },
    Alias { name: "document.close", target: "file.close", fields: "{} unchanged" },
    Alias { name: "undo", target: "history.undo", fields: "{}" },
    Alias { name: "redo", target: "history.redo", fields: "{}" },
    Alias {
        name: "camera.set",
        target: "camera.set",
        fields: "short form without values: {index?, position, target, up, focal_length_mm, f_number, focus_distance_m, sensor_width_mm, depth_of_field, projection, ortho_height} -> {index: active camera, values}; focus_distance_m -> focus_distance; f_number or focus_distance_m alone also turn depth_of_field on",
    },
    Alias {
        name: "environment.set",
        target: "environment.set",
        fields: "short form without values: mode sky|studio -> source {kind} and background environment; mode color|transparent -> background colour|transparent; color \"#rrggbb\" (display sRGB) -> background_colour (ACEScg); rotation_deg -> rotation (radians); intensity -> brightness; hdri path -> source {kind: hdri, path}",
    },
    Alias {
        name: "image.set_style",
        target: "image.set_style",
        fields: "short form without values: exposure_ev -> exposure; tone_map standard -> srgb, others unchanged",
    },
    Alias {
        name: "render.set_settings",
        target: "render.set_settings",
        fields: "short form without values: {width, height, samples, max_bounces, seed, denoise} -> values",
    },
];

/// The alias entry for a dispatched name, if it is one that renames.
pub fn rename_of(name: &str) -> Option<&'static Alias> {
    ALIASES.iter().find(|a| a.name == name && a.name != a.target)
}

fn obj(args: &Value) -> Map<String, Value> {
    args.as_object().cloned().unwrap_or_default()
}

fn ids_from(args: &Value) -> Result<Value> {
    if let Some(ids) = args.get("ids") {
        return Ok(ids.clone());
    }
    match args.get("id") {
        Some(id) => Ok(Value::Array(vec![id.clone()])),
        None => Err(EngineError::args("needs id or ids")),
    }
}

/// Rewrites a dispatched name and arguments to a catalogue command; unchanged when no alias or short form applies.
pub fn translate(name: &str, args: Value, doc: &Document) -> Result<(String, Value)> {
    let short = args.get("values").is_none();
    let out = match name {
        "node.set_visible" | "node.set_locked" => {
            let field = if name == "node.set_visible" { "visible" } else { "locked" };
            let flag = args.get(field).cloned().ok_or_else(|| EngineError::args(format!("{name} needs {field}")))?;
            let target = if name == "node.set_visible" { "scene.set_visible" } else { "scene.set_locked" };
            (target.to_string(), json!({"ids": ids_from(&args)?, field: flag}))
        }
        "node.remove" => ("scene.remove".to_string(), json!({"ids": ids_from(&args)?})),
        "camera.set" if short => ("camera.set".to_string(), camera_short(&args, doc)?),
        "environment.set" if short => ("environment.set".to_string(), environment_short(&args)?),
        "image.set_style" if short => ("image.set_style".to_string(), image_short(&args)?),
        "render.set_settings" if short => {
            let mut v = obj(&args);
            v.remove("preview");
            ("render.set_settings".to_string(), json!({"values": v}))
        }
        _ => match rename_of(name) {
            Some(a) => (a.target.to_string(), args),
            None => (name.to_string(), args),
        },
    };
    Ok(out)
}

fn camera_short(args: &Value, doc: &Document) -> Result<Value> {
    let mut v = obj(args);
    let index = match v.remove("index") {
        Some(i) => i.as_u64().ok_or_else(|| EngineError::args("camera.set index must be a whole number"))?,
        None => doc.active_camera_index() as u64,
    };
    let mut lens = false;
    if let Some(f) = v.remove("focus_distance_m") {
        v.insert("focus_distance".into(), f);
        lens = true;
    }
    if v.contains_key("f_number") {
        lens = true;
    }
    if lens && !v.contains_key("depth_of_field") {
        v.insert("depth_of_field".into(), Value::Bool(true));
    }
    Ok(json!({"index": index, "values": v}))
}

fn environment_short(args: &Value) -> Result<Value> {
    let mut v = Map::new();
    if let Some(mode) = get_str(args, "mode") {
        match mode {
            "sky" => {
                v.insert("source".into(), json!({"kind": "sky"}));
                v.insert("background".into(), json!("environment"));
            }
            "studio" => {
                v.insert("source".into(), json!({"kind": "studio"}));
                v.insert("background".into(), json!("environment"));
            }
            "hdri" => {
                let path = get_str(args, "path").ok_or_else(|| EngineError::args("mode hdri needs path"))?;
                v.insert("source".into(), json!({"kind": "hdri", "path": path}));
                v.insert("background".into(), json!("environment"));
            }
            "environment" => {
                v.insert("background".into(), json!("environment"));
            }
            "color" | "colour" => {
                v.insert("background".into(), json!("colour"));
            }
            "transparent" => {
                v.insert("background".into(), json!("transparent"));
            }
            other => return Err(EngineError::args(format!("unknown environment mode \"{other}\" (sky, studio, hdri, color, transparent)"))),
        }
    } else if let Some(path) = get_str(args, "path") {
        v.insert("source".into(), json!({"kind": "hdri", "path": path}));
    }
    if let Some(c) = args.get("color").or_else(|| args.get("colour")) {
        let rgb = match c {
            Value::String(s) => Rgb::from_srgb_hex(s)?,
            Value::Array(a) if a.len() == 3 => {
                let f = |i: usize| a[i].as_f64().unwrap_or(0.0) as f32;
                Rgb::new(f(0), f(1), f(2))
            }
            _ => return Err(EngineError::args("color must be \"#rrggbb\" or [r, g, b]")),
        };
        v.insert("background_colour".into(), json!([rgb.r, rgb.g, rgb.b]));
    }
    if let Some(deg) = get_f32(args, "rotation_deg")? {
        v.insert("rotation".into(), json!(deg.to_radians()));
    }
    if let Some(i) = get_f32(args, "intensity")? {
        v.insert("brightness".into(), json!(i));
    }
    for k in ["rotation", "brightness", "background", "background_colour", "source"] {
        if let Some(x) = args.get(k) {
            v.entry(k.to_string()).or_insert_with(|| x.clone());
        }
    }
    if v.is_empty() {
        return Err(EngineError::args("environment.set needs values or one of mode, color, rotation_deg, intensity, path"));
    }
    Ok(json!({"values": v}))
}

fn image_short(args: &Value) -> Result<Value> {
    let mut v = Map::new();
    if let Some(e) = get_f32(args, "exposure_ev")?.or(get_f32(args, "exposure")?) {
        v.insert("exposure".into(), json!(e));
    }
    if let Some(t) = get_str(args, "tone_map") {
        let t = match t {
            "standard" | "clamp" => "srgb",
            "pbr_neutral" => "neutral",
            other => other,
        };
        v.insert("tone_map".into(), json!(t));
    }
    if v.is_empty() {
        return Err(EngineError::args("image.set_style needs values or one of exposure_ev, tone_map"));
    }
    Ok(json!({"values": v}))
}
