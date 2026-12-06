use crate::alias::ALIASES;
use fsh_scene::ChangeLevel;
use serde_json::{json, Map, Value};

/// One engine-level command (not a document command): name, change level, whether it changes the document,
/// whether it is free of side effects, and its description.
pub(crate) struct EngineCommand {
    pub name: &'static str,
    pub level: ChangeLevel,
    pub mutates: bool,
    pub read_only: bool,
    pub description: &'static str,
}

const fn cmd(name: &'static str, level: ChangeLevel, mutates: bool, read_only: bool, description: &'static str) -> EngineCommand {
    EngineCommand { name, level, mutates, read_only, description }
}

use ChangeLevel::{Display, Full, None as Nothing};

pub(crate) const ENGINE_COMMANDS: &[EngineCommand] = &[
    cmd("app.version", Nothing, false, true, "Engine, format and catalogue versions."),
    cmd("app.catalogue", Nothing, false, true, "This catalogue, as JSON."),
    cmd("scene.summary", Nothing, false, true, "The document tree with ids as decimal strings, cameras, environment, ground, image style, render settings, selection, history and the dirty flag; content_revision moves on every document change except camera moves."),
    cmd("selection.set", Nothing, false, false, "Select nodes (replace, add, toggle or remove); ids as numbers or decimal strings."),
    cmd("selection.clear", Nothing, false, false, "Clear the selection."),
    cmd("history.undo", Full, true, false, "Undo the last step."),
    cmd("history.redo", Full, true, false, "Redo the next step."),
    cmd("history.begin_group", Nothing, false, false, "Start a group: everything until history.end_group undoes as one step."),
    cmd("history.end_group", Nothing, false, false, "Close the innermost group."),
    cmd("history.abandon_group", Full, true, false, "Revert everything since the innermost group began and close it."),
    cmd("history.barrier", Nothing, false, false, "End merging of continuous edits (call when a drag ends)."),
    cmd("camera.frame", Full, true, false, "Move the active camera so every visible part fits the view, keeping its direction."),
    cmd("file.new", Full, true, false, "Start a new document, empty or from a template (empty-studio, product-white, studio-light, studio-dark, spheres, turntable, daylight, sample)."),
    cmd("file.open", Full, true, false, "Open a .fshot project, or a model file as a new document with the file.import options (camera framed)."),
    cmd("file.save", Nothing, false, false, "Save the document as .fshot to path, or to its own path."),
    cmd("file.import", Full, true, false, "Import a model (glb, gltf, obj, stl, ply, 3mf, fbx, step, iges) with clean-up as one undoable step; units, up_axis, stand_on_floor, center, merge and cad_quality are optional, and every node made carries source.path and source.node metadata."),
    cmd("file.close", Full, true, false, "Close the document, leaving an empty one, and stop rendering."),
    cmd("file.export_image", Nothing, false, false, "Write the latest progressive frame to png, hdr or exr."),
    cmd("file.export_model", Nothing, false, false, "Write the visible document as a binary glTF (.glb)."),
    cmd("file.snapshot", Nothing, false, true, "The whole current document as .fshot bytes in fshot_b64 (embedded textures included, no preview picture); the path, history and dirty flag are untouched. The window's engine loads it to mirror the service exactly."),
    cmd("render.start", Nothing, false, false, "Start progressive rendering in the background (preview size and sample target optional)."),
    cmd("render.status", Nothing, false, true, "State, samples done, target and size of the background render; job moves whenever the film restarts from nothing, and the counters always belong to that job."),
    cmd("render.frame", Nothing, false, true, "The latest developed frame of the current job as png_base64, optionally denoised; png_base64 is null until the job has a frame (job says which job)."),
    cmd("render.stop", Nothing, false, false, "Stop the background render, keeping its samples."),
    cmd("render.still", Nothing, false, false, "Render the document to a file at full settings and wait for it (png, hdr or exr, the beauty only). For passes, psd, tiff or jpeg, or to keep working while it renders, use render.queue_add."),
    cmd("render.develop", Display, false, false, "Re-develop the current frame (after an image style change); keeps samples."),
    cmd("file.recover_list", Nothing, false, true, "Sessions that ended without closing (a crash) and can be recovered from their journal: {sessions: [{session, project, app_version, started_ms, modified_ms, commands}], journal}."),
    cmd("file.recover", Full, true, false, "Rebuild a crashed session's document and undo history from its journal (or its newest snapshot), make it the current document, and delete the crashed session's folder."),
    cmd("render.interaction", Nothing, false, false, "Tell the engine whether the camera is moving: while active the preview adds 1-sample passes at reduced resolution (regime moving), then refines and settles at full resolution. Returns render.status."),
    cmd("render.devices", Nothing, false, true, "Render engines this machine offers: {devices: [{id, name, kind, backend, ray_query, available, reason?}], current, active}. current is the selected device, active the one drawing now."),
    cmd("render.set_device", Full, false, false, "Choose the engine for preview and final renders by id (cpu, gpu for the best adapter, gpu:<n>) for this session only, never saved in the project. A GPU that is unavailable, refuses the scene or fails falls back to the CPU with a note (also in render.status and render.still); a failed device is not retried this session."),
    cmd("render.region", Nothing, false, false, "Limit progressive passes and convergence statistics (samples, min and max samples, converged fraction) to a rectangle given as fractions of the image, or clear it with clear: true; samples are kept and the whole picture is still developed. The region stays for the session and follows device changes. GPU devices apply it; the CPU path tracer answers with region_note (not supported on this device yet) and keeps rendering the whole image. Returns render.status with applied."),
    cmd("render.viewport", Nothing, false, false, "Viewport preferences for this session: quality (smooth, balanced, sharp) or budget_ms sets the time an interaction pass aims at (16, 33, 66 ms); adaptive turns adaptive sampling on or off while refining. Returns render.status."),
    cmd("view.bounds", Nothing, false, true, "World-space bounds {min, max, center, radius} of the visible parts under the given nodes, or of every visible part."),
    cmd("view.pick", Nothing, false, true, "The visible part under a viewport pixel through the active camera: {node, distance, point, normal, locked}; node is null on a miss. Locked parts are picked and report locked true."),
    cmd("scene.meshes", Nothing, false, true, "Raster view of the scene: meshes {key, vertices, triangles, revision} and every part as an instance {node, mesh, world (16 numbers, row-major), material, color (display sRGB), metalness, roughness, material_params {base_color, metalness, roughness}, visible, selected}, with a revision that moves only when geometry, transforms, visibility, selection, assignments or part colours change."),
    cmd("scene.mesh_data", Nothing, false, true, "One mesh's geometry as base64 little-endian arrays: positions_b64 and normals_b64 (f32 xyz) and indices_b64 (u32); the service serves the same bytes as GET /api/engine/mesh/{key}."),
    cmd("view.frame", Full, true, false, "Move the active camera, keeping its view direction, so the given nodes (or every visible part) fill the given fraction of the view; one undo step that never merges with camera drags. Returns the camera."),
];

fn s(desc: &str) -> Value {
    json!({"type": "string", "description": desc})
}

fn int(desc: &str, min: u32) -> Value {
    json!({"type": "integer", "minimum": min, "description": desc})
}

fn b(desc: &str) -> Value {
    json!({"type": "boolean", "description": desc})
}

fn id_list() -> Value {
    json!({"type": "array", "items": {"type": ["string", "integer"]}, "description": "Node ids (decimal strings or numbers)"})
}

fn obj(props: Vec<(&str, Value)>, required: &[&str]) -> Value {
    let mut p = Map::new();
    for (k, v) in props {
        p.insert(k.to_string(), v);
    }
    json!({"type": "object", "properties": p, "required": required})
}

fn picture_format() -> Value {
    json!({"type": "string", "enum": ["png", "hdr", "exr"], "description": "File format; from the extension when absent"})
}

pub(crate) fn engine_schema(name: &str) -> Value {
    match name {
        "selection.set" => obj(
            vec![
                ("ids", id_list()),
                ("mode", json!({"type": "string", "enum": ["replace", "add", "toggle", "remove"], "default": "replace"})),
                ("level", json!({"type": "string", "enum": ["part", "group", "material"], "description": "Selection level"})),
            ],
            &["ids"],
        ),
        "history.begin_group" => obj(vec![("label", s("Label shown in the history"))], &[]),
        "camera.frame" => obj(vec![("margin", json!({"type": "number", "default": 1.1, "description": "Extra room around the parts"}))], &[]),
        "file.new" => obj(
            vec![
                ("path", s("Where the project will be saved (not written now)")),
                ("title", s("Document name")),
                ("template", s("empty-studio, product-white, studio-light, studio-dark, dark-studio, spheres, turntable, daylight or sample")),
            ],
            &[],
        ),
        "file.open" => crate::ext::import::file_open_schema(),
        "file.save" => obj(vec![("path", s("Target .fshot; the document's own path when absent"))], &[]),
        "file.import" => crate::ext::import::file_import_schema(),
        "file.export_image" => obj(vec![("path", s("Target file")), ("format", picture_format()), ("denoise", b("Denoise first"))], &["path"]),
        "file.export_model" => obj(vec![("path", s("Target .glb"))], &["path"]),
        "render.start" => obj(
            vec![
                ("width", int("Preview width in pixels; the document width when absent", 1)),
                ("height", int("Preview height in pixels", 1)),
                ("samples", int("Sample target; the document's when absent", 1)),
                ("preview", b("Preview render (size from the window)")),
            ],
            &[],
        ),
        "render.frame" => obj(vec![("denoise", b("Denoise the frame (does not touch accumulation)"))], &[]),
        "render.still" => obj(
            vec![
                ("path", s("Target file: .png, .hdr or .exr")),
                ("format", picture_format()),
                ("width", int("Width; the document's when absent", 1)),
                ("height", int("Height", 1)),
                ("samples", int("Samples per pixel", 1)),
                ("seed", int("Sampler seed", 0)),
                ("threads", int("Worker threads (0 = all cores)", 0)),
                ("denoise", b("Denoise; the document's setting when absent")),
                ("exposure", json!({"type": "number", "description": "Exposure in stops"})),
                ("tone_map", json!({
                    "anyOf": [
                        {"type": "string", "enum": ["neutral", "agx", "aces", "srgb", "raw"], "description": "Built-in display transform"},
                        {"type": "string", "pattern": "^ocio:", "description": format!("An OpenColorIO display and view as text: {}; empty parts take the config's defaults", crate::engine::OCIO_TONE_MAP_FORM)},
                        {"type": "object", "properties": {"ocio": {"type": "object", "properties": {
                            "config": {"type": "string", "description": "Path of the config.ocio file"},
                            "display": {"type": "string", "description": "Display; the config's default when empty"},
                            "view": {"type": "string", "description": "View; the display's default when empty"},
                            "looks": {"type": "array", "items": {"type": "string"}, "description": "Looks applied in order"}
                        }, "required": ["config"], "additionalProperties": false}}, "required": ["ocio"], "additionalProperties": false, "description": "An OpenColorIO display and view, as image.set takes it"}
                    ],
                    "description": "Display transform for this render only; the document's when absent"
                })),
                ("transparent", b("Transparent background")),
            ],
            &["path"],
        ),
        "view.bounds" => obj(vec![("nodes", id_list())], &[]),
        "file.recover" => obj(vec![("session", s("Session id from file.recover_list"))], &["session"]),
        "render.interaction" => obj(vec![("active", b("True while the camera is being moved, false when it stops"))], &["active"]),
        "render.region" => obj(
            vec![
                ("x", json!({"type": "number", "minimum": 0, "maximum": 1, "description": "Left edge as a fraction of the image width"})),
                ("y", json!({"type": "number", "minimum": 0, "maximum": 1, "description": "Top edge as a fraction of the image height"})),
                ("width", json!({"type": "number", "minimum": 0, "maximum": 1, "description": "Width as a fraction of the image width"})),
                ("height", json!({"type": "number", "minimum": 0, "maximum": 1, "description": "Height as a fraction of the image height"})),
                ("clear", b("Remove the region: passes cover the whole image again")),
            ],
            &[],
        ),
        "render.set_device" => obj(vec![("id", s("Device id from render.devices: cpu, gpu (the best adapter) or gpu:<n>"))], &["id"]),
        "render.viewport" => obj(
            vec![
                ("quality", json!({"type": "string", "enum": ["smooth", "balanced", "sharp"], "description": "Interaction time budget: smooth 16 ms, balanced 33 ms, sharp 66 ms"})),
                ("budget_ms", json!({"type": "number", "minimum": 5, "maximum": 1000, "description": "Interaction time budget in milliseconds (overrides quality)"})),
                ("adaptive", b("Adaptive sampling while refining at full resolution")),
            ],
            &[],
        ),
        "scene.mesh_data" => obj(vec![("key", json!({"type": ["string", "integer"], "description": "Mesh key from scene.meshes"}))], &["key"]),
        "view.pick" => obj(
            vec![
                ("x", json!({"type": "number", "description": "Viewport x in pixels from the left edge"})),
                ("y", json!({"type": "number", "description": "Viewport y in pixels from the top edge"})),
                ("width", json!({"type": "number", "minimum": 1, "description": "Viewport width in pixels"})),
                ("height", json!({"type": "number", "minimum": 1, "description": "Viewport height in pixels"})),
            ],
            &["x", "y", "width", "height"],
        ),
        "view.frame" => obj(
            vec![
                ("nodes", id_list()),
                ("fill", json!({"type": "number", "minimum": 0.05, "maximum": 1, "default": 0.8, "description": "Fraction of the shorter side of the view the framed parts take"})),
                ("width", json!({"type": "number", "minimum": 1, "description": "Viewport width in pixels (aspect only); the document's when absent"})),
                ("height", json!({"type": "number", "minimum": 1, "description": "Viewport height in pixels (aspect only)"})),
            ],
            &[],
        ),
        _ => obj(vec![], &[]),
    }
}

fn level_str(l: ChangeLevel) -> &'static str {
    match l {
        ChangeLevel::None => "none",
        ChangeLevel::Display => "display",
        ChangeLevel::Region => "region",
        ChangeLevel::Full => "full",
    }
}

fn group_of(name: &str) -> &str {
    name.split('.').next().unwrap_or(name)
}

/// Commands whose effect the document's undo cannot take back: they replace or close the document, write or
/// remove files on disk, or cancel render work. Every other command that is not read-only is one undo step.
pub const DESTRUCTIVE: &[&str] = &[
    "file.new", "file.open", "file.close", "file.recover", "file.save", "file.export_image", "file.export_model",
    "handoff.open", "render.still", "render.queue_add", "render.queue_cancel", "render.queue_remove", "render.queue_clear",
    "shot.render", "config.render_all", "measure.render", "anim.render", "video.encode", "uv.export_layout",
    "export.model", "export.web", "export.web_cancel", "export.spin", "export.spin_cancel", "library.save",
    "library.remove", "template.save", "template.remove", "graph.setup_save", "graph.setup_remove", "farm.token",
    "farm.submit", "farm.cancel", "farm.remove_worker",
];

fn entry(name: &str, description: &str, schema: Value, level: ChangeLevel, mutates: bool, read_only: bool, mergeable: bool) -> Value {
    let destructive = !read_only && DESTRUCTIVE.contains(&name);
    json!({
        "name": name,
        "group": group_of(name),
        "description": description,
        "args": schema,
        "inputSchema": schema,
        "change": level_str(level),
        "mutates": mutates,
        "mergeable": mergeable,
        "annotations": {"readOnlyHint": read_only, "destructiveHint": destructive, "idempotentHint": read_only, "openWorldHint": false},
    })
}

fn studio_in_environment_schema(schema: &mut Value) {
    let studio = json!({"type": "object", "properties": {"kind": {"const": "studio"}}, "required": ["kind"]});
    if let Some(one_of) = schema
        .pointer_mut("/properties/values/properties/source/oneOf")
        .and_then(Value::as_array_mut)
    {
        one_of.push(studio);
    }
}

/// The full catalogue: document commands, engine commands and aliases, as one JSON object.
pub fn catalogue_value() -> Value {
    let mut commands = Vec::new();
    for c in fsh_scene::catalogue() {
        let mut schema = c.schema.clone();
        if c.name == "environment.set" {
            studio_in_environment_schema(&mut schema);
        }
        commands.push(entry(c.name, c.description, schema, c.level, true, false, c.mergeable));
    }
    for e in ENGINE_COMMANDS {
        commands.push(entry(e.name, e.description, engine_schema(e.name), e.level, e.mutates, e.read_only, false));
    }
    for e in crate::ext::commands() {
        commands.push(entry(e.name, e.description, (e.schema)(), e.level, e.mutates, e.read_only, false));
    }
    let mut aliases = Vec::new();
    for a in ALIASES {
        aliases.push(json!({"name": a.name, "target": a.target, "fields": a.fields}));
        if a.name == a.target {
            continue;
        }
        let Some(target) = commands.iter().find(|c| c["name"] == a.target).cloned() else { continue };
        let mut alias = target;
        alias["name"] = json!(a.name);
        alias["group"] = json!(group_of(a.name));
        alias["alias_of"] = json!(a.target);
        alias["description"] = json!(format!("Same as {} ({}).", a.target, a.fields));
        let schema = alias_schema(a.name).unwrap_or_else(|| alias["args"].clone());
        alias["args"] = schema.clone();
        alias["inputSchema"] = schema;
        commands.push(alias);
    }
    json!({
        "engine": "formshot-engine",
        "version": fsh_core::ENGINE_VERSION,
        "format_version": fsh_format::FORMAT_VERSION.to_string(),
        "commands": commands,
        "aliases": aliases,
        "envelope": {
            "request": "{id, name, args}",
            "reply": "{id, result, meta} on success, {id, error: {message, code}, meta} on failure",
            "meta": {
                "revision": "Session change counter after the command: moves on every change (document, camera, selection, saves); never goes down",
                "content_revision": "Document content counter after the command: moves on document changes other than camera moves and on every load; never goes down; scene.summary and file.snapshot report the same number",
            },
            "note": "Compare meta with the last values seen to notice changes made by other clients (CLI, MCP, agents) without polling scene.summary; transports that cannot carry meta leave it out",
        },
    })
}

fn alias_schema(name: &str) -> Option<Value> {
    let id = json!({"type": ["string", "integer"], "description": "Node id"});
    Some(match name {
        "node.set_visible" => obj(vec![("id", id), ("visible", b("Visibility"))], &["id", "visible"]),
        "node.set_locked" => obj(vec![("id", id), ("locked", b("Lock"))], &["id", "locked"]),
        "node.rename" => obj(vec![("id", id), ("name", s("New name"))], &["id", "name"]),
        "node.remove" => obj(vec![("id", id), ("ids", id_list())], &[]),
        _ => return None,
    })
}
