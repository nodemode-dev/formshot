//! Live links: modelling tools keep a group of parts in step with their own scene (0.13.0).

use super::matimport::check_keys;
use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::num;
use fsh_core::DocKey;
use fsh_scene::{ChangeLevel, Outcome};
use serde_json::{json, Value};
use std::collections::BTreeSet;
use std::time::{Duration, Instant};

mod book;
mod layer;
mod look;
mod sync;
pub(super) mod wire;

pub(crate) const SOURCE: &str = "link.source";
pub(crate) const PART_OF: &str = "link.of";
pub(crate) const PART_KEY: &str = "link.key";
pub(crate) const HIDDEN: &str = "link.hidden";
pub(crate) const MATERIALS: &str = "link.materials";
pub(crate) const LOOKS: &str = "link.looks";
const PROTOCOL: u64 = 2;
const DRAG_GAP: Duration = Duration::from_millis(500);

fn source_prop() -> Value {
    json!({"type": "string", "minLength": 1, "maxLength": 512, "description": "The link's stable name, chosen by the client (for example the add-on name and the scene file); one group of parts per source"})
}

fn hello_schema() -> Value {
    json!({"type": "object", "properties": {
        "source": source_prop(),
        "client": {"type": "string", "maxLength": 256, "description": "The client's name and version, shown in FormShot and used to name the link's group"},
        "protocol": {"type": "integer", "minimum": 1, "default": 1, "description": "The link protocol the client speaks; FormShot answers the lower of it and its own (2)"},
        "material_policy": policy_prop()
    }, "required": ["source"], "additionalProperties": false})
}

fn policy_prop() -> Value {
    json!({"type": "string", "enum": ["first", "client"], "default": "first", "description": "first: a material is used when its part first arrives and FormShot owns it afterwards; client: the link keeps writing a material it made until the person edits it in FormShot"})
}

fn sync_schema() -> Value {
    let b64 = |d: &str| json!({"type": "string", "contentEncoding": "base64", "description": d});
    let mesh = json!({"type": "object", "properties": {
        "positions": b64("Little-endian float32 x, y, z per vertex, metres, Y up"),
        "normals": b64("Little-endian float32 x, y, z per vertex; absent leaves the normals to FormShot"),
        "uvs": b64("Little-endian float32 u, v per vertex, v pointing down (0 at the top of the picture)"),
        "indices": b64("Little-endian uint32, three per triangle; absent means every three vertices are one triangle")
    }, "required": ["positions"], "additionalProperties": false});
    let material = json!({"type": "object", "properties": {
        "name": {"type": "string", "minLength": 1, "description": "Material name; objects of one link sending the same name share one FormShot material"},
        "base_color": {"type": "array", "items": {"type": "number", "minimum": 0, "maximum": 1}, "minItems": 3, "maxItems": 3, "description": "Linear RGB"},
        "metallic": {"type": "number", "minimum": 0, "maximum": 1, "default": 0},
        "roughness": {"type": "number", "minimum": 0, "maximum": 1, "default": 0.5},
        "opacity": {"type": "number", "minimum": 0, "maximum": 1, "default": 1},
        "emission": {"type": "array", "items": {"type": "number", "minimum": 0}, "minItems": 3, "maxItems": 3, "description": "Linear RGB emission"},
        "type": {"type": "string", "description": "Protocol 2: start from this material type's defaults (material.types); not with preset"},
        "preset": {"type": "string", "description": "Protocol 2: start from this library preset (library.list), as library.apply makes it; not with type"},
        "surface": {"type": "object", "description": "Protocol 2: surface parameters by their FormShot names (material.set_params), set over the type or preset; colours in linear RGB"},
        "textures": {"type": "object", "additionalProperties": {"type": "object", "properties": {
            "path": {"type": "string", "description": "Image file; kept in the project when it is a PNG, JPEG, HDR or EXR"},
            "data": {"type": "string", "contentEncoding": "base64", "description": "The image's bytes (PNG, JPEG, HDR or EXR), kept in the project"},
            "colour_space": {"type": "string", "enum": ["srgb", "linear", "acescg", "data"]},
            "uv_set": {"type": "integer", "minimum": 0, "maximum": 3},
            "channel": {"type": "string", "enum": ["rgb", "r", "g", "b", "a", "luminance"]},
            "multiply": {"type": "boolean"},
            "strength": {"type": "number"},
            "flip_y": {"type": "boolean"},
            "scale": {"type": "array", "items": {"type": "number"}, "minItems": 2, "maxItems": 2},
            "offset": {"type": "array", "items": {"type": "number"}, "minItems": 2, "maxItems": 2}
        }, "additionalProperties": false}, "description": "Protocol 2: texture slots by input name (material.set_slot lists the inputs), each with path or data"}
    }, "required": ["name"], "additionalProperties": false, "description": "base_color is needed unless type, preset, surface or textures is given. With material_policy first (the default) it is used only when the part first arrives; with client the link keeps writing it until the person edits it in FormShot"});
    let upsert = json!({"type": "object", "properties": {
        "key": {"type": "string", "minLength": 1, "maxLength": 512, "description": "The object's stable key in the client"},
        "name": {"type": "string", "description": "Name on first arrival (the key when absent); afterwards the name is FormShot's"},
        "parent": {"type": ["string", "null"], "description": "Key of the parent object, null for the top of the link; absent keeps the current parent"},
        "matrix": {"type": "array", "items": {"type": "number"}, "minItems": 16, "maxItems": 16, "description": "World placement in the client's scene, column-major, Y up, metres; FormShot places it relative to the link's group. Absent keeps the placement"},
        "mesh": mesh,
        "curves": {"type": "object", "properties": {
            "positions": b64("Little-endian float32 x, y, z per point, metres, Y up"),
            "counts": b64("Little-endian uint32 points per strand, 2 to 4096 each"),
            "radii": b64("Little-endian float32 radius per point, metres"),
            "colours": b64("Little-endian float32 linear r, g, b per point"),
            "uvs": b64("Little-endian float32 u, v per point (the strand's root uv), v pointing down")
        }, "required": ["positions", "counts", "radii"], "additionalProperties": false, "description": "Strands (hair, fur) instead of a mesh: the part becomes a strand part"},
        "material": material,
        "metadata": {"type": "object", "additionalProperties": {"type": "string"}, "description": "Text fields set on the part; an empty text removes the field; keys starting with link. or source. are refused"},
        "motion": {"type": "object", "properties": {
            "clip": {"type": "string", "description": "Name of a clip in this sync's clips"},
            "joint": {"type": "string", "description": "The joint of that clip the object follows"},
            "start": {"type": "number", "default": 0, "description": "Seconds on the timeline where the clip's first frame lands"},
            "cycles": {"type": "integer", "minimum": 1, "maximum": 1000, "default": 1},
            "in_place": {"type": "boolean", "default": false, "description": "Remove the root's horizontal travel"}
        }, "required": ["clip", "joint"], "additionalProperties": false, "description": "0.31.0: the object follows a joint of a clip relative to the clip's first frame, keyed as translation and rotation tracks (as anim.apply_clip, with the link's group as the clip's space); an object under another object with motion follows relative to it"}
    }, "required": ["key"], "additionalProperties": false});
    json!({"type": "object", "properties": {
        "source": source_prop(),
        "label": {"type": "string", "description": "Undo label of this sync"},
        "txn": {"type": "integer", "minimum": 0, "description": "Increasing transaction number; a sync older than the last applied one is refused"},
        "complete": {"type": "boolean", "default": false, "description": "The upserts are the whole scene: every key of the link not sent is hidden"},
        "upserts": {"type": "array", "items": upsert},
        "deletes": {"type": "array", "items": {"type": "string"}, "description": "Keys whose parts are hidden (never removed)"},
        "material_policy": policy_prop(),
        "time": {"type": "number", "description": "0.31.0: seconds; every placement sent (matrix) is also keyed at this time (translation, rotation and scale, linear), so a client streams motion one sync per frame. The timeline grows to hold it"},
        "clips": {"type": "object", "additionalProperties": {"type": "string", "contentEncoding": "base64"}, "description": "0.31.0: F3CLIP skeletal clips by name, for the upserts' motion"}
    }, "required": ["source", "txn"], "additionalProperties": false})
}

fn camera_schema() -> Value {
    let v3 = |d: &str| json!({"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3, "description": d});
    json!({"type": "object", "properties": {
        "source": source_prop(),
        "position": v3("Eye position, metres, Y up, in the client's world"),
        "target": v3("Point looked at"),
        "focal_length_mm": {"type": "number", "minimum": 1, "maximum": 5000},
        "sensor_width_mm": {"type": "number", "minimum": 1, "maximum": 200, "default": 36}
    }, "required": ["source", "position", "target", "focal_length_mm"], "additionalProperties": false})
}

fn source_schema(required: bool) -> Value {
    let req: &[&str] = if required { &["source"] } else { &[] };
    json!({"type": "object", "properties": {"source": source_prop()}, "required": req, "additionalProperties": false})
}

fn status_schema() -> Value {
    source_schema(false)
}

fn forget_schema() -> Value {
    source_schema(true)
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "link.hello",
        description: "Start a live link session from a modelling tool: names the client and the protocol and forgets the last transaction number of the source, so a restarted client may count from 0 again, and sets the link's material policy (first or client). Answers {protocol: the lower of the client's and 2, material_policy, group: the link's group node or null before the first sync}. Changes nothing in the document.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: hello_schema,
    },
    ExtCommand {
        name: "link.sync",
        description: "Bring one link's parts in step with the client's scene as one undo step under one group node (made on the first sync, found again by its metadata link.source). Each upsert adds an object or moves it (matrix), replaces its shape (mesh, base64 buffers) and sets its metadata; a material (protocol 2: a type or library preset, surface parameters and textures) is used on first arrival only, unless material_policy is client, which keeps writing the link's materials until the person edits one in FormShot; name, labels and visibility stay FormShot's afterwards. Deleted keys are hidden, not removed; complete hides every key not sent; a txn older than the last applied one is refused. Motion: with time every placement sent is also keyed at that time (streamed motion), and an upsert's motion makes the object follow a joint of a clip sent in clips. Malformed buffers or fields refuse the whole sync with nothing changed. Answers the counts, the node id of every sent key and warnings.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: sync_schema,
    },
    ExtCommand {
        name: "link.camera",
        description: "Set the active camera from a client's view (position, target, focal length and sensor width, Y up metres); calls that follow each other within half a second merge into one undo step, as a drag does.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: camera_schema,
    },
    ExtCommand {
        name: "link.status",
        description: "The live links of this document and session: {links: [{source, group, client, protocol, connected, parts, hidden, last_txn, syncs, seconds_since_sync, seconds_since_camera}]}, or only the given source.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: status_schema,
    },
    ExtCommand {
        name: "link.forget",
        description: "Drop a link's bookkeeping and keep its parts as ordinary parts (one undo step): the group and parts lose their link metadata, so the next sync from that source starts a new group.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: forget_schema,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "link.hello" => hello(engine, st, args),
        "link.sync" => wire::parse_sync(args).and_then(|req| sync::sync(engine, st, req)),
        "link.camera" => camera(engine, st, args),
        "link.status" => status(engine, st, args),
        "link.forget" => forget(engine, st, args),
        _ => return None,
    })
}

fn id_json(id: Option<fsh_core::NodeId>) -> Value {
    id.map(|g| Value::String(g.raw().to_string())).unwrap_or(Value::Null)
}

fn hello(engine: &Engine, st: &State, args: &Value) -> Result<Value> {
    check_keys(args, &["source", "client", "protocol", "material_policy"]).map_err(|e| EngineError::args(format!("link.hello: {e}")))?;
    let policy = match args.get("material_policy") {
        None | Some(Value::Null) => wire::Policy::First,
        Some(v) => wire::Policy::parse(v, "link.hello material_policy")?,
    };
    let source = wire::source_of(args, "link.hello")?;
    let client = match args.get("client") {
        None | Some(Value::Null) => String::new(),
        Some(Value::String(s)) if s.len() <= 256 => s.clone(),
        Some(_) => return Err(EngineError::args("link.hello: client must be a text of at most 256 bytes")),
    };
    let asked = match args.get("protocol") {
        None | Some(Value::Null) => 1,
        Some(v) => v.as_u64().filter(|p| *p >= 1).ok_or_else(|| EngineError::args("link.hello: protocol must be a whole number of 1 or more"))?,
    };
    let protocol = asked.min(PROTOCOL);
    book::update(engine, &source, |l| {
        l.client = client.clone();
        l.protocol = protocol;
        l.hello = true;
        l.last_txn = None;
        l.policy = policy;
    });
    Ok(json!({
        "ok": true,
        "name": "link.hello",
        "change": "none",
        "protocol": protocol,
        "material_policy": policy.name(),
        "source": source,
        "group": id_json(sync::find_group(st.editor.document(), &source)),
    }))
}

fn camera(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    check_keys(args, &["source", "position", "target", "focal_length_mm", "sensor_width_mm"]).map_err(|e| EngineError::args(format!("link.camera: {e}")))?;
    let source = wire::source_of(args, "link.camera")?;
    let need = |k: &str| args.get(k).ok_or_else(|| EngineError::args(format!("link.camera needs {k}")));
    let position = wire::triple(need("position")?, "link.camera position")?;
    let target = wire::triple(need("target")?, "link.camera target")?;
    let in_range = |k: &str, lo: f32, hi: f32, v: Option<&Value>, default: Option<f32>| -> Result<f32> {
        let x = match v {
            None | Some(Value::Null) => default.ok_or_else(|| EngineError::args(format!("link.camera needs {k}")))?,
            Some(v) => v.as_f64().map(|x| x as f32).ok_or_else(|| EngineError::args(format!("link.camera {k} must be a number")))?,
        };
        if !(lo..=hi).contains(&x) {
            return Err(EngineError::args(format!("link.camera {k} must be between {lo} and {hi}, not {x}")));
        }
        Ok(x)
    };
    let focal = in_range("focal_length_mm", 1.0, 5000.0, args.get("focal_length_mm"), None)?;
    let sensor = in_range("sensor_width_mm", 1.0, 200.0, args.get("sensor_width_mm"), Some(36.0))?;
    let d = [target[0] - position[0], target[1] - position[1], target[2] - position[2]];
    let len = (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt();
    if len.is_nan() || len <= 1.0e-6 {
        return Err(EngineError::args("link.camera: position and target are the same point, so there is no view direction"));
    }
    let up = if (d[1] / len).abs() > 0.999 { if d[1] < 0.0 { [0.0, 0.0, -1.0] } else { [0.0, 0.0, 1.0] } } else { [0.0, 1.0, 0.0] };
    let now = Instant::now();
    let fresh = match book::get(engine, &source).and_then(|l| l.last_camera) {
        Some(t) => now.duration_since(t) > DRAG_GAP || book::camera_taken(engine, &source, t),
        None => true,
    };
    if fresh {
        st.editor.barrier();
        st.note_barrier();
    }
    let index = st.editor.document().active_camera_index();
    let values = json!({"position": position, "target": target, "up": up, "focal_length_mm": focal, "sensor_width_mm": sensor});
    let out = st.editor.dispatch("camera.set", json!({"index": index, "values": values}))?;
    st.note(&out);
    book::update(engine, &source, |l| l.last_camera = Some(now));
    let mut reply = engine.changed(st, &out, true);
    reply["name"] = json!("link.camera");
    reply["camera"] = json!(index);
    reply["focal_length_mm"] = num(focal);
    Ok(reply)
}

fn status(engine: &Engine, st: &State, args: &Value) -> Result<Value> {
    check_keys(args, &["source"]).map_err(|e| EngineError::args(format!("link.status: {e}")))?;
    let only = match args.get("source") {
        None | Some(Value::Null) => None,
        Some(_) => Some(wire::source_of(args, "link.status")?),
    };
    let doc = st.editor.document();
    let booked = book::sources(engine);
    let mut names: BTreeSet<String> = doc.nodes().values().filter_map(|n| n.metadata.get(SOURCE).cloned()).collect();
    names.extend(booked.iter().map(|(s, _)| s.clone()));
    if let Some(o) = &only {
        names.retain(|s| s == o);
    }
    let now = Instant::now();
    let secs = |t: Option<Instant>| t.map(|t| num(now.duration_since(t).as_secs_f32())).unwrap_or(Value::Null);
    let links: Vec<Value> = names
        .into_iter()
        .map(|s| {
            let parts = sync::parts(doc, &s);
            let hidden = parts.values().filter(|id| doc.node(**id).is_some_and(|n| n.metadata.contains_key(HIDDEN))).count();
            let l = booked.iter().find(|(k, _)| *k == s).map(|(_, l)| l.clone()).unwrap_or_default();
            json!({
                "source": s,
                "group": id_json(sync::find_group(doc, &s)),
                "client": l.client,
                "protocol": if l.hello { json!(l.protocol) } else { Value::Null },
                "material_policy": l.policy.name(),
                "connected": l.hello,
                "parts": parts.len(),
                "hidden": hidden,
                "last_txn": l.last_txn,
                "syncs": l.syncs,
                "seconds_since_sync": secs(l.last_sync),
                "seconds_since_camera": secs(l.last_camera),
            })
        })
        .collect();
    Ok(json!({"ok": true, "name": "link.status", "change": "none", "links": links}))
}

fn forget(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    check_keys(args, &["source"]).map_err(|e| EngineError::args(format!("link.forget: {e}")))?;
    let source = wire::source_of(args, "link.forget")?;
    let booked = book::forget(engine, &source);
    let doc = st.editor.document();
    let groups: Vec<u64> = doc.nodes().iter().filter(|(_, n)| n.metadata.get(SOURCE) == Some(&source)).map(|(id, _)| id.raw()).collect();
    let parts: Vec<(u64, Vec<&'static str>)> = doc
        .nodes()
        .iter()
        .filter(|(_, n)| n.metadata.get(PART_OF) == Some(&source))
        .map(|(id, n)| (id.raw(), [PART_OF, PART_KEY, HIDDEN].into_iter().filter(|k| n.metadata.contains_key(*k)).collect()))
        .collect();
    let group = sync::find_group(doc, &source);
    let mut reply = if groups.is_empty() && parts.is_empty() {
        json!({"ok": true, "change": "none", "revision": st.revision})
    } else {
        let label = "Forget live link";
        st.editor.begin_group(label);
        st.note_begin(label);
        let result = (|| -> Result<ChangeLevel> {
            let mut level = ChangeLevel::None;
            let mut set = |st: &mut State, id: u64, key: &str| -> Result<()> {
                let out = st.editor.dispatch("scene.set_metadata", json!({"id": id, "key": key, "value": null}))?;
                st.note(&out);
                level = level.max(out.level);
                Ok(())
            };
            for g in &groups {
                set(st, *g, SOURCE)?;
                for k in [MATERIALS, LOOKS] {
                    if st.editor.document().node(fsh_core::NodeId::from_raw(*g)).is_some_and(|n| n.metadata.contains_key(k)) {
                        set(st, *g, k)?;
                    }
                }
            }
            for (id, keys) in &parts {
                for k in keys {
                    set(st, *id, k)?;
                }
            }
            Ok(level)
        })();
        match result {
            Ok(level) => {
                st.editor.end_group()?;
                st.note_end();
                engine.changed(st, &Outcome { name: "link.forget".into(), level, created: Vec::new(), merged: false, command: None }, false)
            }
            Err(e) => {
                if let Ok(back) = st.editor.abandon_group() {
                    st.note(&back);
                }
                return Err(e);
            }
        }
    };
    reply["name"] = json!("link.forget");
    reply["source"] = json!(source);
    reply["group"] = id_json(group);
    reply["parts"] = json!(parts.len());
    reply["forgot"] = json!(booked || !groups.is_empty() || !parts.is_empty());
    Ok(reply)
}
