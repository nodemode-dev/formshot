//! The material library: presets, search, thumbnails and drops (0.6.0).

mod apply;
mod ball;
pub(super) mod locate;
pub(super) mod preset;
mod search;
mod sha256;
mod state;
pub(super) mod store;
mod thumbs;

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{base64, get_bool, get_str, get_u32};
use fsh_scene::ChangeLevel;
use preset::{procedurals_live, GraphMode, Preset, CATEGORIES};
use serde_json::{json, Value};

const SHELVES: [&str; 4] = ["all", "favorites", "recent", "user"];

fn id_arg(what: &str) -> Value {
    json!({"type": "string", "minLength": 1, "description": what})
}

fn list_args() -> Value {
    json!({"type": "object", "properties": {
        "category": {"type": "string", "description": "Category name (Metal) or folder (metal), any case"},
        "query": {"type": "string", "description": "Words matched against name, tags, category and type, case- and accent-insensitive; results ranked"},
        "shelf": {"type": "string", "enum": SHELVES, "default": "all", "description": "all, favorites, recent (most recent first) or user (the user's own presets)"},
        "limit": {"type": "integer", "minimum": 1, "description": "At most this many presets"},
        "offset": {"type": "integer", "minimum": 0, "default": 0, "description": "Skip this many presets first"}
    }, "additionalProperties": false})
}

fn get_args() -> Value {
    json!({"type": "object", "properties": {"id": id_arg("Preset id (metal/gold-polished, user/my-red)")}, "required": ["id"], "additionalProperties": false})
}

fn favorite_args() -> Value {
    json!({"type": "object", "properties": {
        "id": id_arg("Preset id"),
        "on": {"type": "boolean", "default": true, "description": "true marks it a favourite, false unmarks it"}
    }, "required": ["id"], "additionalProperties": false})
}

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn apply_args() -> Value {
    json!({"type": "object", "properties": {
        "id": id_arg("Preset id"),
        "nodes": {"type": "array", "items": {"type": ["integer", "string"]}, "minItems": 1, "description": "Node ids the preset is dropped on (parts or groups)"},
        "scope": {"type": "string", "enum": apply::SCOPES, "default": "part", "description": "part: the parts in the given nodes; group: every part of their parent group; same_material: every part wearing the same material as a given part"}
    }, "required": ["id", "nodes"], "additionalProperties": false})
}

fn save_args() -> Value {
    json!({"type": "object", "properties": {
        "material": {"type": "integer", "minimum": 1, "description": "Material key of the document material to save"},
        "name": {"type": "string", "maxLength": 48, "description": "Preset name (the material's name when absent)"},
        "category": {"type": "string", "enum": CATEGORIES.map(|c| c.0), "description": "Library category"}
    }, "required": ["material", "category"], "additionalProperties": false})
}

fn remove_args() -> Value {
    json!({"type": "object", "properties": {"id": id_arg("Id of one of the user's own presets (user/...)")}, "required": ["id"], "additionalProperties": false})
}

fn size_arg() -> Value {
    json!({"type": "integer", "minimum": thumbs::MIN_SIZE, "maximum": thumbs::MAX_SIZE, "default": thumbs::DEFAULT_SIZE, "description": "Width and height in pixels"})
}

fn thumbnail_args() -> Value {
    json!({"type": "object", "properties": {
        "id": id_arg("Preset id"),
        "size": size_arg(),
        "wait": {"type": "boolean", "default": false, "description": "Wait for a missing thumbnail to be rendered (otherwise it is queued and the reply says queued)"},
        "timeout": {"type": "integer", "minimum": 1, "maximum": 600, "default": 120, "description": "Seconds to wait at most"},
        "inline": {"type": "boolean", "default": false, "description": "Add the PNG as base64 when it is ready"},
        "retry": {"type": "boolean", "default": false, "description": "Queue again a thumbnail whose render failed"}
    }, "required": ["id"], "additionalProperties": false})
}

fn thumbnails_args() -> Value {
    json!({"type": "object", "properties": {
        "ids": {"type": "array", "items": {"type": "string"}, "description": "Preset ids, most wanted first"},
        "size": size_arg()
    }, "required": ["ids"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "library.list",
        description: "List material library presets by shelf (all, favorites, recent, user), category and search words, ranked when searching, with category counts and library warnings.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: list_args,
    },
    ExtCommand {
        name: "library.get",
        description: "One library preset: its file, its source and the material applying it would make.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: get_args,
    },
    ExtCommand {
        name: "library.favorite",
        description: "Mark or unmark a library preset as a favourite (kept in the user's library state).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: favorite_args,
    },
    ExtCommand {
        name: "library.recent",
        description: "The library presets applied most recently, newest first.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "library.apply",
        description: "Apply a library preset to parts as one undo step: builds its material (or reuses an identical one) and assigns it to the parts the scope reaches (part, group or same_material).",
        level: ChangeLevel::Region,
        mutates: true,
        read_only: false,
        schema: apply_args,
    },
    ExtCommand {
        name: "library.save",
        description: "Save a document material as one of the user's own library presets (user/<slug>).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: save_args,
    },
    ExtCommand {
        name: "library.remove",
        description: "Delete one of the user's own library presets; built-in presets cannot be removed.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: remove_args,
    },
    ExtCommand {
        name: "library.thumbnail",
        description: "A preset's thumbnail (the material ball under the studio, CPU path traced, cached as PNG by preset hash and size); a missing one is queued on a background worker.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: thumbnail_args,
    },
    ExtCommand {
        name: "library.thumbnails",
        description: "Queue the thumbnails of several presets on the background worker, in the order given, and report each one's state.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: thumbnails_args,
    },
];

fn lib_err(e: String) -> EngineError {
    if e.starts_with("no preset") || e.starts_with("no user preset") {
        return EngineError::args(e);
    }
    EngineError::state(e)
}

fn id_of(args: &Value) -> Result<&str> {
    get_str(args, "id").map(str::trim).filter(|s| !s.is_empty()).ok_or_else(|| EngineError::args("needs id (a preset id such as metal/gold-polished)"))
}

fn list(args: &Value) -> Result<Value> {
    let shelf = get_str(args, "shelf").unwrap_or("all");
    if !SHELVES.contains(&shelf) {
        return Err(EngineError::args(format!("shelf must be one of {}", SHELVES.join(", "))));
    }
    let category = match get_str(args, "category").map(str::trim).filter(|s| !s.is_empty()) {
        Some(c) => Some(preset::category(c).ok_or_else(|| EngineError::args(format!("unknown category \"{c}\"")))?.0),
        None => None,
    };
    let words = search::words(get_str(args, "query").unwrap_or(""));
    let limit = get_u32(args, "limit")?.map(|n| n as usize);
    let offset = get_u32(args, "offset")?.unwrap_or(0) as usize;
    let (lib, presets, warnings) = store::all().map_err(lib_err)?;
    let shelves = state::read();
    let fav = |p: &Preset| shelves.favorites.contains(&p.id);
    let mut on_shelf: Vec<(Preset, u32)> = match shelf {
        "favorites" => presets.into_iter().filter(|p| fav(p)).map(|p| (p, 0)).collect(),
        "user" => presets.into_iter().filter(|p| p.user).map(|p| (p, 0)).collect(),
        "recent" => shelves.recent.iter().filter_map(|(id, _)| presets.iter().find(|p| p.id == *id).cloned()).map(|p| (p, 0)).collect(),
        _ => presets.into_iter().map(|p| (p, 0)).collect(),
    };
    if !words.is_empty() {
        on_shelf = on_shelf.into_iter().filter_map(|(p, _)| search::score(&p, &words).map(|s| (p, s))).collect();
        on_shelf.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.name.chars().count().cmp(&b.0.name.chars().count())));
    }
    let categories: Vec<Value> = CATEGORIES
        .iter()
        .map(|(name, folder)| json!({"name": name, "folder": folder, "count": on_shelf.iter().filter(|(p, _)| p.category == *name).count()}))
        .collect();
    if let Some(c) = category {
        on_shelf.retain(|(p, _)| p.category == c);
    }
    let total = on_shelf.len();
    let page: Vec<Value> = on_shelf
        .iter()
        .skip(offset)
        .take(limit.unwrap_or(usize::MAX))
        .map(|(p, s)| {
            let mut e = p.entry(fav(p));
            if !words.is_empty() {
                e["score"] = json!(s);
            }
            e
        })
        .collect();
    Ok(json!({
        "root": lib.root.to_string_lossy(),
        "origin": lib.origin.as_str(),
        "shelf": shelf,
        "total": total,
        "count": page.len(),
        "offset": offset,
        "categories": categories,
        "presets": page,
        "warnings": warnings,
    }))
}

fn get(args: &Value) -> Result<Value> {
    let id = id_of(args)?;
    let p = store::find(id).map_err(lib_err)?;
    let favorite = state::read().favorites.iter().any(|f| f == id);
    let material = p.material(GraphMode::Type).map_err(lib_err)?;
    let mut notes = Vec::new();
    let graph = if material.graph.is_none() {
        "none"
    } else if procedurals_live() {
        "type"
    } else {
        notes.push("the type's procedural graph is applied, but the engine's procedural patterns are not built yet, so it renders as a flat colour".to_string());
        "flat"
    };
    Ok(json!({
        "entry": p.entry(favorite),
        "preset": p.raw,
        "source": p.source,
        "material": serde_json::to_value(&material).map_err(|e| EngineError::state(e.to_string()))?,
        "file": p.file.to_string_lossy(),
        "graph": graph,
        "notes": notes,
    }))
}

fn favorite(args: &Value) -> Result<Value> {
    let id = id_of(args)?;
    store::find(id).map_err(lib_err)?;
    let on = get_bool(args, "on").unwrap_or(true);
    let s = state::set_favorite(id, on).map_err(lib_err)?;
    Ok(json!({"id": id, "favorite": on, "favorites": s.favorites}))
}

fn recent() -> Result<Value> {
    let (_, presets, _) = store::all().map_err(lib_err)?;
    let s = state::read();
    let list: Vec<Value> = s
        .recent
        .iter()
        .filter_map(|(id, at)| {
            let p = presets.iter().find(|p| p.id == *id)?;
            let mut e = p.entry(s.favorites.iter().any(|f| f == id));
            e["used_at"] = json!(at);
            Some(e)
        })
        .collect();
    Ok(json!({"recent": list}))
}

fn size_of(args: &Value) -> Result<u32> {
    let size = get_u32(args, "size")?.unwrap_or(thumbs::DEFAULT_SIZE);
    if !(thumbs::MIN_SIZE..=thumbs::MAX_SIZE).contains(&size) {
        return Err(EngineError::args(format!("size must be {} to {} pixels", thumbs::MIN_SIZE, thumbs::MAX_SIZE)));
    }
    Ok(size)
}

fn thumb_json(p: &Preset, size: u32, status: &thumbs::Status) -> Value {
    let mut v = json!({
        "id": p.id,
        "size": size,
        "sha256": p.sha256,
        "path": thumbs::path(&p.sha256, size).map(|f| f.to_string_lossy().into_owned()).unwrap_or_default(),
        "state": status.as_str(),
    });
    if let thumbs::Status::Failed(e) = status {
        v["error"] = json!(e);
    }
    v
}

fn thumbnail(args: &Value) -> Result<Value> {
    let id = id_of(args)?;
    let size = size_of(args)?;
    let p = store::find(id).map_err(lib_err)?;
    let wait = get_bool(args, "wait").unwrap_or(false);
    let mut status = thumbs::request(&p, size, get_bool(args, "retry").unwrap_or(false)).map_err(lib_err)?;
    if wait && matches!(status, thumbs::Status::Queued | thumbs::Status::Rendering) {
        let limit = get_u32(args, "timeout")?.unwrap_or(120).clamp(1, 600);
        status = thumbs::wait(&p, size, std::time::Duration::from_secs(limit as u64)).map_err(lib_err)?;
    }
    let mut v = thumb_json(&p, size, &status);
    if status == thumbs::Status::Ready && get_bool(args, "inline").unwrap_or(false) {
        let file = thumbs::path(&p.sha256, size).map_err(lib_err)?;
        let bytes = std::fs::read(&file).map_err(|e| EngineError::File(format!("{}: {e}", file.display())))?;
        v["png_base64"] = json!(base64(&bytes));
    }
    Ok(v)
}

fn thumbnails(args: &Value) -> Result<Value> {
    let size = size_of(args)?;
    let ids: Vec<&str> = match args.get("ids") {
        Some(Value::Array(a)) => a.iter().filter_map(Value::as_str).collect(),
        _ => return Err(EngineError::args("needs ids (a list of preset ids)")),
    };
    let mut queued = 0;
    let mut items = Vec::with_capacity(ids.len());
    for id in ids {
        match store::find(id).and_then(|p| thumbs::request(&p, size, false).map(|s| (p, s))) {
            Ok((p, s)) => {
                if s == thumbs::Status::Queued {
                    queued += 1;
                }
                items.push(thumb_json(&p, size, &s));
            }
            Err(e) => items.push(json!({"id": id, "size": size, "state": "failed", "error": e})),
        }
    }
    Ok(json!({"size": size, "items": items, "queued": queued}))
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "library.list" => list(args),
        "library.get" => get(args),
        "library.favorite" => favorite(args),
        "library.recent" => recent(),
        "library.apply" => apply::apply(engine, st, args),
        "library.save" => apply::save(st, args),
        "library.remove" => apply::remove(args),
        "library.thumbnail" => thumbnail(args),
        "library.thumbnails" => thumbnails(args),
        _ => return None,
    })
}
