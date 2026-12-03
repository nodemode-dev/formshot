//! STEP and IGES through FormCAD's kernel worker (0.5.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use crate::util::get_bool;
use fsh_io::{RawScene, Watch};
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::path::Path;

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "cad.status",
        description: "Whether the CAD worker that opens STEP and IGES files is installed, where, and which release; probe starts it once to check.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: status_schema,
    },
    ExtCommand {
        name: "scene.retessellate",
        description: "Rebuild the meshes of CAD parts from their kept STEP or IGES source at a new quality; each part keeps its id, name, placement, material, visibility and selection (scene.set_part_mesh); one undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: retessellate_schema,
    },
    ExtCommand {
        name: "cad.parts",
        description: "Parts imported from STEP or IGES files, with their kept source, original path, quality, unit and up axis; nodes limits the answer to the parts under those nodes.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: parts_schema,
    },
];

fn parts_schema() -> Value {
    json!({
        "type": "object",
        "properties": {"nodes": {"type": "array", "items": {"type": ["string", "integer"]}, "description": "Parts or groups to look under; every part when absent"}},
        "required": []
    })
}

fn parts(st: &State, args: &Value) -> Result<Value> {
    use crate::error::EngineError;
    use fsh_core::NodeId;
    use fsh_scene::NodeKind;
    let doc = st.editor.document();
    let scope: Option<std::collections::BTreeSet<NodeId>> = match args.get("nodes") {
        None | Some(Value::Null) => None,
        Some(Value::Array(a)) => {
            let mut set = std::collections::BTreeSet::new();
            for v in a {
                let id = crate::util::key_of(v).map(NodeId::new).ok_or_else(|| EngineError::args(format!("nodes holds {v}, which is not a node id")))?;
                doc.get_node(id)?;
                set.extend(doc.subtree(id));
            }
            Some(set)
        }
        Some(_) => return Err(EngineError::args("nodes must be a list of node ids")),
    };
    let list: Vec<Value> = doc
        .nodes()
        .iter()
        .filter(|(id, n)| matches!(n.kind, NodeKind::Part { .. }) && scope.as_ref().is_none_or(|s| s.contains(id)))
        .filter_map(|(id, n)| {
            let source = n.metadata.get("source.cad")?;
            let meta = |k: &str| n.metadata.get(k).cloned();
            Some(json!({
                "id": id.raw().to_string(), "name": n.name, "source": source, "path": meta("source.path"),
                "quality": meta("cad.quality"), "unit": meta("cad.unit"), "up": meta("cad.up"),
            }))
        })
        .collect();
    Ok(json!({"parts": list}))
}

fn quality_schema() -> Value {
    json!({
        "description": "Tessellation of STEP and IGES surfaces: a preset, or chord (fraction of the model's diagonal) and angle (degrees)",
        "oneOf": [
            {"type": "string", "enum": ["draft", "medium", "high", "ultra"]},
            {"type": "object", "properties": {
                "chord": {"type": "number", "exclusiveMinimum": 0, "maximum": 0.1, "description": "Largest distance between the surface and its triangles, as a fraction of the model's bounding-box diagonal (not metres)"},
                "angle": {"type": "number", "minimum": 1, "maximum": 90, "description": "Largest angle between neighbouring triangle normals, in degrees"}
            }, "required": ["chord", "angle"]}
        ]
    })
}

fn retessellate_schema() -> Value {
    json!({
        "type": "object",
        "properties": {
            "nodes": {"type": "array", "items": {"type": ["string", "integer"]}, "description": "Parts or groups whose CAD parts are rebuilt; every CAD part when absent"},
            "quality": quality_schema()
        },
        "required": ["quality"]
    })
}

fn status_schema() -> Value {
    json!({
        "type": "object",
        "properties": {"probe": {"type": "boolean", "description": "Start the worker and ask its version (takes a few seconds)"}},
        "required": []
    })
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "cad.status" => Some(Ok(native::status(get_bool(args, "probe").unwrap_or(false)))),
        "scene.retessellate" => Some(native::retessellate(engine, st, args)),
        "cad.parts" => Some(parts(st, args)),
        _ => None,
    }
}

/// True for the extensions the CAD worker opens: .step, .stp, .iges, .igs.
pub(crate) fn is_cad(path: &Path) -> bool {
    path.extension()
        .and_then(|e| e.to_str())
        .is_some_and(|e| matches!(e.to_ascii_lowercase().as_str(), "step" | "stp" | "iges" | "igs"))
}

/// Reads a STEP or IGES file into a raw scene (Z up, metres) at `quality`: "draft", "medium", "high", "ultra",
/// `{chord, angle}`, or null for medium. Progress and cancel go through `watch`; cancel stops the worker.
#[allow(dead_code)]
pub(crate) fn read_cad(path: &Path, quality: &Value, watch: &Watch) -> fsh_io::Result<RawScene> {
    native::read_cad(path, quality, watch)
}

/// `file.import` for a STEP or IGES file: read, clean, one undo step, kept source, `source.*` and `cad.*` metadata.
pub(crate) fn import(engine: &Engine, st: &mut State, path: &Path, args: &Value, frame: Option<bool>) -> Result<Value> {
    let prepared = prepare(path, args, &Watch::new())?;
    apply(engine, st, prepared, args, frame)
}

pub(crate) use native::Prepared;

/// `import.probe` for a STEP or IGES file: what the file's header says, then what the worker's open says (bodies,
/// groups, colours, size) without tessellating; `worker: false` skips the worker.
pub(crate) fn probe(path: &Path, args: &Value) -> Result<Value> {
    native::probe(path, get_bool(args, "worker").unwrap_or(true))
}

/// Reads and cleans a STEP or IGES file off the session (an import job's thread); progress and cancel go through
/// `watch`, and cancel stops the worker.
pub(crate) fn prepare(path: &Path, args: &Value, watch: &Watch) -> Result<Prepared> {
    native::prepare(path, args, watch)
}

/// Adds a prepared CAD read to the document as one undo step and keeps its source.
pub(crate) fn apply(engine: &Engine, st: &mut State, p: Prepared, args: &Value, frame: Option<bool>) -> Result<Value> {
    native::apply(engine, st, p, args, frame)
}

/// A kept CAD source read again for `file.reimport`.
pub(crate) type Reread = (fsh_scene::Command, fsh_io::CleanReport, Option<(Vec<u8>, String)>);

/// `file.reimport` of a STEP or IGES import: the file read again with the import's stored options at the quality its
/// parts have now, as the `scene.import` to match, plus the bytes to keep (with [`keep_source`]) when it applies.
pub(crate) fn reread(path: &Path, stored: &Value, doc: &fsh_scene::Document, top: fsh_core::NodeId) -> Result<Reread> {
    native::reread(path, stored, doc, top)
}

/// Keeps a CAD source in the project and the crash journal; true when kept.
pub(crate) fn keep_source(st: &mut State, source: Option<(Vec<u8>, String)>) -> bool {
    let kept = match source {
        Some((bytes, ext)) => st.kept.keep_source(bytes, &ext).is_ok(),
        None => false,
    };
    if kept {
        st.note_sources();
    }
    kept
}

#[cfg(not(target_arch = "wasm32"))]
mod native {
    use crate::engine::{Engine, State};
    use crate::error::{EngineError, Result};
    use crate::util::get_str;
    use crate::view;
    use fsh_cad::{locate, CadError, MeshTag, Quality, ReadOptions, Worker, PROTOCOL};
    use fsh_core::{LengthUnit, NodeId};
    use fsh_io::{CleanOptions, CleanReport, ImportOptions, RawScene, UpAxis, Watch};
    use fsh_scene::{ChangeLevel, Command, NodeKind, Outcome};
    use serde_json::{json, Value};
    use std::collections::HashMap;
    use std::path::{Path, PathBuf};

    pub(super) fn cad_error(e: CadError) -> EngineError {
        EngineError::Io { code: e.code(), message: e.to_string() }
    }

    fn opt<'a>(args: &'a Value, key: &str) -> Option<&'a Value> {
        args.get(key).filter(|v| !v.is_null())
    }

    fn opt_str<'a>(args: &'a Value, key: &str) -> Option<&'a str> {
        opt(args, key).and_then(Value::as_str)
    }

    fn opt_bool(args: &Value, key: &str) -> Option<bool> {
        opt(args, key).and_then(Value::as_bool)
    }

    fn legacy(args: &Value) -> Value {
        args.get("options").filter(|o| o.is_object()).cloned().unwrap_or_else(|| json!({}))
    }

    fn wrap_of(args: &Value) -> bool {
        opt_bool(args, "merge") == Some(true) || opt_bool(&legacy(args), "wrap_in_group").unwrap_or(true)
    }

    pub(super) fn quality_of(args: &Value, key: &str) -> Result<Quality> {
        Quality::from_json(opt(args, key).unwrap_or(&Value::Null)).map_err(|m| EngineError::args(format!("{key}: {m}")))
    }

    pub(super) fn probe(path: &Path, use_worker: bool) -> Result<Value> {
        fsh_cad::probe(path, &ReadOptions::default(), use_worker, &Watch::new()).map_err(cad_error)
    }

    pub(super) fn read_cad(path: &Path, quality: &Value, watch: &Watch) -> fsh_io::Result<RawScene> {
        let quality = Quality::from_json(quality).map_err(fsh_io::IoError::InvalidData)?;
        let opts = ReadOptions { quality, ..ReadOptions::default() };
        Ok(fsh_cad::read(path, &opts, watch)?.scene)
    }

    fn clean_options(args: &Value) -> Result<CleanOptions> {
        let mut c = CleanOptions { detect_instances: false, ..crate::engine::clean_options(&legacy(args))? };
        if let Some(u) = opt_str(args, "units").filter(|u| *u != "auto") {
            c.unit = Some(u.parse::<LengthUnit>().map_err(|e| EngineError::args(e.to_string()))?);
        }
        if let Some(a) = opt_str(args, "up_axis").filter(|a| *a != "auto") {
            c.up_axis = Some(UpAxis::parse(a).ok_or_else(|| EngineError::args(format!("unknown up axis \"{a}\"")))?);
        }
        if let Some(b) = opt_bool(args, "stand_on_floor") {
            c.stand_on_floor = b;
        }
        if let Some(b) = opt_bool(args, "center") {
            c.centre = b;
        }
        Ok(c)
    }

    /// A CAD file read and cleaned off the session, ready for [`apply`].
    pub(crate) struct Prepared {
        path: PathBuf,
        raw: RawScene,
        tags: Vec<MeshTag>,
        report: CleanReport,
        read: Value,
        quality: Quality,
        source: Option<(Vec<u8>, String)>,
    }

    /// Reads and cleans a CAD file without touching the session; safe on a worker thread.
    pub(crate) fn prepare(path: &Path, args: &Value, watch: &Watch) -> Result<Prepared> {
        let quality = quality_of(args, "cad_quality")?;
        let clean = clean_options(args)?;
        let abs = path.canonicalize().map_err(|e| EngineError::File(format!("{} cannot be opened: {e}", path.display())))?;
        let read = fsh_cad::read(&abs, &ReadOptions { quality, ..ReadOptions::default() }, watch).map_err(cad_error)?;
        let mut raw = read.scene;
        let report = fsh_io::clean(&mut raw, &clean, watch)?;
        let ext = read.format.extension().to_string();
        let size = std::fs::metadata(&abs).map(|m| m.len()).unwrap_or(u64::MAX);
        let source = if size <= fsh_format::MAX_SOURCE_BYTES as u64 {
            Some((std::fs::read(&abs).map_err(|e| EngineError::File(format!("{} cannot be read: {e}", abs.display())))?, ext))
        } else {
            None
        };
        let info = json!({
            "format": read.format.extension(),
            "bodies": read.bodies,
            "shared": read.shared,
            "quality": read.quality.to_json(),
            "linear_mm": read.linear_mm,
            "angular_deg": read.angular_rad.to_degrees(),
            "diagonal_mm": read.diagonal_mm,
            "occt": read.occt,
            "worker_tag": read.tag,
        });
        Ok(Prepared { path: abs, raw, tags: read.tags, report, read: info, quality, source })
    }

    fn stored_options(p: &Prepared, args: &Value) -> String {
        let mut kept = serde_json::Map::new();
        for k in ["options", "stand_on_floor", "center", "merge", "cad_quality"] {
            if let Some(v) = args.get(k).filter(|v| !v.is_null()) {
                kept.insert(k.into(), v.clone());
            }
        }
        kept.insert("units".into(), json!(p.report.unit.as_str()));
        kept.insert("up_axis".into(), json!(p.report.up_axis.as_str()));
        Value::Object(kept).to_string()
    }

    fn tag_payload(cmd: &mut Command, p: &Prepared, wrap: bool, reference: &str, args: &Value) {
        let options = stored_options(p, args);
        let Command::Import(imp) = cmd else { return };
        let raw = &p.raw;
        let mut referenced = vec![false; raw.meshes.len()];
        for n in &raw.nodes {
            for &m in &n.meshes {
                if let Some(r) = referenced.get_mut(m) {
                    *r = true;
                }
            }
        }
        let emitted: Vec<usize> = (0..raw.meshes.len()).filter(|&i| referenced[i] && !raw.meshes[i].indices.is_empty()).collect();
        let mesh_tag: HashMap<u64, MeshTag> = if emitted.len() == imp.payload.meshes.len() {
            imp.payload.meshes.iter().zip(&emitted).filter_map(|(m, &i)| p.tags.get(i).map(|t| (m.key.raw(), *t))).collect()
        } else {
            HashMap::new()
        };
        let source_path = p.path.to_string_lossy().to_string();
        let wrap_id = wrap.then(|| imp.payload.nodes.first().map(|n| n.id)).flatten();
        let mut paths: HashMap<NodeId, String> = HashMap::new();
        for n in &mut imp.payload.nodes {
            let own = n.node.name.clone();
            let inside = match n.node.parent.and_then(|q| paths.get(&q)) {
                Some(up) if !up.is_empty() => format!("{up}/{own}"),
                _ if Some(n.id) == wrap_id => String::new(),
                _ => own,
            };
            paths.insert(n.id, inside.clone());
            let meta = &mut n.node.metadata;
            meta.insert("source.path".into(), source_path.clone());
            meta.insert("source.node".into(), inside);
            if n.node.parent.is_none() {
                meta.insert("source.options".into(), options.clone());
            }
            if let NodeKind::Part { mesh, .. } = n.node.kind {
                meta.insert("source.cad".into(), reference.to_string());
                meta.insert("cad.quality".into(), p.quality.to_text());
                meta.insert("cad.unit".into(), p.report.unit.as_str().into());
                meta.insert("cad.up".into(), p.report.up_axis.as_str().into());
                if let Some(t) = mesh_tag.get(&mesh.raw()) {
                    meta.insert("cad.mesh".into(), format!("{}:{}", t.body, t.slot));
                }
            }
        }
    }

    fn frame_camera(st: &mut State) -> Result<()> {
        let snap = st.editor.snapshot();
        let doc = st.editor.document();
        let Ok(b) = view::bounds(doc, &snap, None) else { return Ok(()) };
        let values = view::frame_values(doc.active_camera(), &b, 0.8, doc.render_settings().aspect());
        let index = doc.active_camera_index();
        let out = st.editor.dispatch("camera.set", json!({"index": index, "values": values}))?;
        st.note(&out);
        Ok(())
    }

    fn reference_of(p: &Prepared) -> String {
        match &p.source {
            Some((bytes, ext)) => fsh_format::source_member(bytes, ext)
                .map(|m| format!("{}{m}", fsh_format::EMBED_SCHEME))
                .unwrap_or_else(|| p.path.to_string_lossy().to_string()),
            None => p.path.to_string_lossy().to_string(),
        }
    }

    /// With merge, a file whose one top node is a part still gets a group named after the file around it, as
    /// file.import's merge promises; true when the group was added.
    fn merge_single_part(cmd: &mut Command, name: &str) -> bool {
        let Command::Import(imp) = cmd else { return false };
        let p = &mut imp.payload;
        let tops: Vec<usize> = p.nodes.iter().enumerate().filter(|(_, n)| n.node.parent.is_none()).map(|(i, _)| i).collect();
        let [top] = tops[..] else { return false };
        if matches!(p.nodes[top].node.kind, NodeKind::Group) {
            return false;
        }
        let meshes = p.meshes.iter().map(|m| m.key.raw());
        let materials = p.materials.iter().map(|m| m.key.raw());
        let textures = p.textures.iter().map(|t| t.key.raw());
        let next = meshes.chain(materials).chain(textures).chain(p.nodes.iter().map(|n| n.id.raw())).max().unwrap_or(0) + 1;
        let id = NodeId::new(next);
        p.nodes[top].node.parent = Some(id);
        p.nodes.insert(0, fsh_scene::ImportNode { id, node: fsh_scene::Node::new(name, NodeKind::Group) });
        true
    }

    fn import_command(p: &Prepared, doc: &fsh_scene::Document, args: &Value) -> Result<(Command, String)> {
        let wrap = wrap_of(args);
        let roots = p.raw.nodes.iter().filter(|n| n.parent.is_none()).count();
        let mut cmd = fsh_io::to_import_command(&p.raw, doc, &ImportOptions { parent: None, wrap_in_group: wrap }, &Watch::new())?;
        let merged = opt_bool(args, "merge") == Some(true) && merge_single_part(&mut cmd, &p.raw.name);
        let reference = reference_of(p);
        tag_payload(&mut cmd, p, merged || (wrap && roots > 1), &reference, args);
        Ok((cmd, reference))
    }

    /// The `scene.import` a re-import compares against the document: the file read again with the import's stored
    /// options, tagged like an import; also the source bytes to keep when the re-import applies.
    pub(crate) fn reread(path: &Path, stored: &Value, doc: &fsh_scene::Document, top: NodeId) -> Result<super::Reread> {
        let mut args = if stored.is_object() { stored.clone() } else { json!({}) };
        let current = doc.subtree(top).into_iter().find_map(|id| doc.node(id).and_then(|n| n.metadata.get("cad.quality")).and_then(|q| Quality::from_text(q)));
        if let Some(q) = current {
            args["cad_quality"] = q.to_json();
        }
        let p = prepare(path, &args, &Watch::new())?;
        let (cmd, _) = import_command(&p, doc, &args)?;
        Ok((cmd, p.report, p.source))
    }

    /// Adds a prepared CAD import to the document as one undo step and keeps its source in the project.
    pub(crate) fn apply(engine: &Engine, st: &mut State, p: Prepared, args: &Value, frame: Option<bool>) -> Result<Value> {
        let (cmd, reference) = import_command(&p, st.editor.document(), args)?;
        let was_empty = !st.editor.document().nodes().values().any(|n| matches!(n.kind, NodeKind::Part { .. }));
        let stem = p.path.file_stem().and_then(|s| s.to_str()).unwrap_or("CAD").to_string();
        let label = format!("Import {}", get_str(args, "name").filter(|n| !n.is_empty()).unwrap_or(&stem));
        st.editor.begin_group(&label);
        st.note_begin(&label);
        let result = (|| -> Result<Outcome> {
            let out = st.editor.execute(cmd)?;
            st.note(&out);
            if let Some(name) = get_str(args, "name").filter(|n| !n.is_empty()) {
                let roots: Vec<u64> = out
                    .created
                    .iter()
                    .copied()
                    .filter(|k| st.editor.document().node(NodeId::new(*k)).is_some_and(|n| n.parent.is_none() && n.name == stem))
                    .collect();
                for r in roots {
                    let renamed = st.editor.dispatch("scene.rename", json!({"id": r, "name": name}))?;
                    st.note(&renamed);
                }
            }
            if frame.unwrap_or(was_empty) {
                frame_camera(st)?;
            }
            Ok(out)
        })();
        let out = match result {
            Ok(o) => {
                st.editor.end_group()?;
                st.note_end();
                o
            }
            Err(e) => {
                if let Ok(back) = st.editor.abandon_group() {
                    st.note(&back);
                }
                return Err(e);
            }
        };
        let kept = super::keep_source(st, p.source);
        let mut reply = engine.changed(st, &Outcome { level: ChangeLevel::Full, ..out }, false);
        reply["name"] = json!("file.import");
        reply["report"] = json!({
            "triangles_dropped": p.report.triangles_dropped,
            "vertices_welded": p.report.vertices_welded,
            "unused_vertices_removed": p.report.unused_vertices_removed,
            "meshes_given_normals": p.report.meshes_given_normals,
            "instances_found": p.report.instances_found,
            "unit": p.report.unit.as_str(),
            "unit_guessed": p.report.unit_guessed,
            "up_axis": p.report.up_axis.as_str(),
            "warnings": p.report.warnings,
        });
        let mut cad = p.read;
        cad["source"] = json!(reference);
        cad["kept"] = json!(kept);
        cad["triangles"] = json!(p.raw.triangle_count());
        reply["cad"] = cad;
        let clean = clean_options(args).unwrap_or_default();
        reply["options"] = json!({
            "units": opt_str(args, "units").unwrap_or("auto"),
            "up_axis": opt_str(args, "up_axis").unwrap_or("auto"),
            "stand_on_floor": clean.stand_on_floor,
            "center": clean.centre,
            "merge": opt_bool(args, "merge").unwrap_or(false),
            "cad_quality": p.quality.to_json(),
        });
        reply["source"] = json!(p.path.to_string_lossy());
        Ok(reply)
    }

    struct Scratch(Option<PathBuf>);

    impl Drop for Scratch {
        fn drop(&mut self) {
            if let Some(d) = self.0.take() {
                let _ = std::fs::remove_dir_all(d);
            }
        }
    }

    fn source_file(st: &State, reference: &str, fallback: Option<&str>, scratch: &mut Scratch, n: usize) -> Result<PathBuf> {
        if let Some(bytes) = st.kept.source_bytes(reference).filter(|_| reference.starts_with(fsh_format::EMBED_SCHEME)) {
            let ext = reference.rsplit('.').next().unwrap_or("step");
            let dir = match &scratch.0 {
                Some(d) => d.clone(),
                None => {
                    let d = std::env::temp_dir().join(format!("formshot-retessellate-{}-{}", std::process::id(), st.revision));
                    std::fs::create_dir_all(&d).map_err(|e| EngineError::File(format!("no scratch folder for the CAD source: {e}")))?;
                    scratch.0 = Some(d.clone());
                    d
                }
            };
            let file = dir.join(format!("source{n}.{ext}"));
            std::fs::write(&file, bytes).map_err(|e| EngineError::File(format!("the kept CAD source could not be written out: {e}")))?;
            return Ok(file);
        }
        let direct = (!reference.starts_with(fsh_format::EMBED_SCHEME)).then(|| PathBuf::from(reference));
        if let Some(p) = direct.into_iter().chain(fallback.map(PathBuf::from)).find(|p| p.is_file()) {
            return Ok(p);
        }
        Err(EngineError::state(format!(
            "the CAD source {reference} is neither kept in this project nor on disk{}",
            fallback.map(|f| format!(" (nor at {f})")).unwrap_or_default()
        )))
    }

    fn parse_tag(s: &str) -> Option<(usize, usize)> {
        let (b, k) = s.split_once(':')?;
        Some((b.trim().parse().ok()?, k.trim().parse().ok()?))
    }

    struct Target {
        id: NodeId,
        name: String,
        mesh: fsh_core::MeshKey,
        tag: (usize, usize),
    }

    pub(super) fn retessellate(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
        use fsh_scene::{Mesh, MeshAdd};
        use std::collections::{BTreeMap, BTreeSet};
        use std::sync::Arc;

        if opt(args, "quality").is_none() {
            return Err(EngineError::args("scene.retessellate needs quality: draft, medium, high, ultra or {chord, angle}"));
        }
        let quality = quality_of(args, "quality")?;
        let doc = st.editor.document();
        let scope: Option<BTreeSet<NodeId>> = match args.get("nodes") {
            None | Some(Value::Null) => None,
            Some(Value::Array(a)) => {
                let mut set = BTreeSet::new();
                for v in a {
                    let id = crate::util::key_of(v).map(NodeId::new).ok_or_else(|| EngineError::args(format!("nodes holds {v}, which is not a node id")))?;
                    doc.get_node(id)?;
                    set.extend(doc.subtree(id));
                }
                Some(set)
            }
            Some(_) => return Err(EngineError::args("nodes must be a list of node ids")),
        };
        let mut warnings = Vec::new();
        let mut groups: BTreeMap<(String, String, String, String), Vec<Target>> = BTreeMap::new();
        for (id, n) in doc.nodes() {
            if scope.as_ref().is_some_and(|s| !s.contains(id)) {
                continue;
            }
            let NodeKind::Part { mesh, .. } = n.kind else { continue };
            let (Some(reference), Some(tag)) = (n.metadata.get("source.cad"), n.metadata.get("cad.mesh").and_then(|t| parse_tag(t))) else {
                continue;
            };
            if doc.is_locked(*id) {
                warnings.push(format!("{} ({id}) is locked and was left as it is", n.name));
                continue;
            }
            let unit = n.metadata.get("cad.unit").cloned().unwrap_or_else(|| "m".into());
            let up = n.metadata.get("cad.up").cloned().unwrap_or_else(|| "z".into());
            let fallback = n.metadata.get("source.path").cloned().unwrap_or_default();
            groups.entry((reference.clone(), unit, up, fallback)).or_default().push(Target { id: *id, name: n.name.clone(), mesh, tag });
        }
        if groups.is_empty() {
            return Err(EngineError::state("there are no CAD parts to re-tessellate (parts imported from STEP or IGES carry source.cad)"));
        }
        let mut scratch = Scratch(None);
        let mut new_meshes: BTreeMap<u64, Arc<Mesh>> = BTreeMap::new();
        let mut plan: Vec<Target> = Vec::new();
        let mut triangles_before = 0usize;
        let mut triangles_after = 0usize;
        let watch = Watch::new();
        for (i, ((reference, unit, up, fallback), targets)) in groups.into_iter().enumerate() {
            let file = source_file(st, &reference, Some(fallback.as_str()).filter(|f| !f.is_empty()), &mut scratch, i)?;
            let read = fsh_cad::read(&file, &ReadOptions { quality, ..ReadOptions::default() }, &watch).map_err(cad_error)?;
            let clean = CleanOptions {
                unit: Some(unit.parse::<LengthUnit>().map_err(|e| EngineError::args(e.to_string()))?),
                up_axis: Some(UpAxis::parse(&up).unwrap_or(UpAxis::Z)),
                detect_instances: false,
                stand_on_floor: false,
                centre: false,
                ..CleanOptions::default()
            };
            let mut raw = read.scene;
            fsh_io::clean(&mut raw, &clean, &watch)?;
            let index: HashMap<(usize, usize), usize> = read.tags.iter().enumerate().map(|(i, t)| ((t.body, t.slot), i)).collect();
            for t in targets {
                if let std::collections::btree_map::Entry::Vacant(slot) = new_meshes.entry(t.mesh.raw()) {
                    let Some(r) = index.get(&t.tag).and_then(|&i| raw.meshes.get(i)).filter(|r| !r.indices.is_empty()) else {
                        warnings.push(format!("{} ({}) has no body {}:{} in its source any more and was left as it is", t.name, t.id, t.tag.0, t.tag.1));
                        continue;
                    };
                    let old = st.editor.document().mesh(t.mesh);
                    triangles_before += old.map(|m| m.indices.len() / 3).unwrap_or(0);
                    let name = old.map(|m| m.name.clone()).unwrap_or_else(|| r.name.clone());
                    let mut mesh = Mesh::new(name, r.positions.clone(), r.indices.clone())?;
                    mesh.normals = r.normals.clone();
                    mesh.validate()?;
                    triangles_after += mesh.indices.len() / 3;
                    slot.insert(Arc::new(mesh));
                }
                plan.push(t);
            }
        }
        if plan.is_empty() {
            return Err(EngineError::state(format!("nothing was re-tessellated: {}", warnings.join("; "))));
        }
        let label = format!("Re-tessellate {} CAD parts ({})", plan.len(), quality.name());
        st.editor.begin_group(&label);
        st.note_begin(&label);
        let mut replaced = Vec::new();
        let result = (|| -> Result<Outcome> {
            let mut swapped: BTreeMap<u64, fsh_core::MeshKey> = BTreeMap::new();
            let mut last = None;
            for (old, mesh) in &new_meshes {
                let out = st.editor.execute(Command::MeshAdd(MeshAdd { key: None, mesh: mesh.clone() }))?;
                st.note(&out);
                let key = out.created.first().copied().ok_or_else(|| EngineError::state("mesh.add created no key"))?;
                swapped.insert(*old, fsh_core::MeshKey::new(key));
            }
            for t in &plan {
                let Some(&mesh) = swapped.get(&t.mesh.raw()) else { continue };
                let out = st.editor.dispatch("scene.set_part_mesh", json!({"id": t.id.raw(), "mesh": mesh.raw(), "remove_unused": true}))?;
                st.note(&out);
                let tagged = st.editor.dispatch("scene.set_metadata", json!({"id": t.id.raw(), "key": "cad.quality", "value": quality.to_text()}))?;
                st.note(&tagged);
                replaced.push(json!({"id": t.id.raw().to_string(), "name": t.name, "mesh": mesh.raw().to_string()}));
                last = Some(out);
            }
            last.ok_or_else(|| EngineError::state("nothing was re-tessellated"))
        })();
        let out = match result {
            Ok(o) => {
                st.editor.end_group()?;
                st.note_end();
                o
            }
            Err(e) => {
                if let Ok(back) = st.editor.abandon_group() {
                    st.note(&back);
                }
                return Err(e);
            }
        };
        let mut reply = engine.changed(st, &Outcome { level: ChangeLevel::Full, ..out }, false);
        reply["name"] = json!("scene.retessellate");
        reply["quality"] = quality.to_json();
        reply["parts"] = json!(replaced.len());
        reply["meshes"] = json!(new_meshes.len());
        reply["triangles_before"] = json!(triangles_before);
        reply["triangles_after"] = json!(triangles_after);
        reply["replaced"] = json!(replaced);
        if !warnings.is_empty() {
            let mut all: Vec<Value> = reply.get("warnings").and_then(Value::as_array).cloned().unwrap_or_default();
            all.extend(warnings.into_iter().map(Value::from));
            reply["warnings"] = json!(all);
        }
        Ok(reply)
    }


    fn capabilities() -> Value {
        json!({
            "progress": {"supported": "per body", "reason": "the worker answers each request with one line and sends no progress while it opens a file or tessellates one body"},
            "body_colours": {"supported": true},
            "face_colours": {"supported": "STEP, from the file", "reason": "xde_read reports one rgb per body (label_color on the body's shape), never a colour per face; FormShot reads STEP face styles itself and matches each body to the one manifold solid with its face count (faces in shell order), and reads face_rgb when a worker sends it"},
            "iges_colours": {"supported": "from the file", "reason": "the worker gives IGES bodies no colour; FormShot reads the colours and names of the file's manifold solids (entity 186) when they match the bodies one to one"},
            "instance_transforms": {"supported": "derived", "reason": "xde_read returns bodies already placed and only the shared def key; FormShot recovers each instance's transform by matching its tessellation to the first one"},
            "pmi": {"supported": false, "reason": "not asked for (pmi: false)"},
        })
    }

    pub(super) fn status(probe: bool) -> Value {
        let cache = fsh_cad::workers_dir().map(|p| p.to_string_lossy().to_string());
        let installed: Vec<Value> =
            fsh_cad::installed().into_iter().map(|(t, p)| json!({"tag": t, "path": p.to_string_lossy()})).collect();
        let located = match locate() {
            Ok(l) => l,
            Err(e) => {
                return json!({"available": false, "reason": e.to_string(), "code": e.code(), "cache": cache, "installed": installed, "protocol": PROTOCOL})
            }
        };
        let mut out = json!({
            "available": true,
            "path": located.path.to_string_lossy(),
            "tag": located.tag,
            "origin": located.origin.as_str(),
            "cache": cache,
            "installed": installed,
            "protocol": PROTOCOL,
            "capabilities": capabilities(),
        });
        if probe {
            match Worker::start(&located, fsh_cad::hello_timeout(), None) {
                Ok(w) => {
                    out["occt"] = json!(w.hello().occt);
                    out["worker_protocol"] = json!(w.hello().protocol);
                    out["methods"] = json!(w.hello().methods.len());
                    w.shutdown();
                }
                Err(e) => {
                    out["available"] = json!(false);
                    out["reason"] = json!(e.to_string());
                    out["code"] = json!(e.code());
                }
            }
        }
        out
    }
}

#[cfg(target_arch = "wasm32")]
mod native {
    use crate::engine::{Engine, State};
    use crate::error::Result;
    use fsh_io::{IoError, RawScene, Watch};
    use serde_json::{json, Value};
    use std::path::Path;

    const NO_WORKER: &str = "this build has no CAD worker; STEP and IGES open in the desktop app and the service";

    pub(super) fn status(_probe: bool) -> Value {
        json!({"available": false, "reason": NO_WORKER, "code": "cad_unsupported"})
    }

    pub(super) fn read_cad(_path: &Path, _quality: &Value, _watch: &Watch) -> fsh_io::Result<RawScene> {
        Err(IoError::Unsupported(NO_WORKER.into()))
    }

    pub(crate) struct Prepared;

    pub(super) fn probe(path: &Path, _use_worker: bool) -> Result<Value> {
        let bytes = std::fs::metadata(path).map_err(|e| crate::error::EngineError::File(format!("{}: {e}", path.display())))?.len();
        let ext = path.extension().and_then(|e| e.to_str()).unwrap_or("").to_ascii_lowercase();
        let format = if matches!(ext.as_str(), "iges" | "igs") { "iges" } else { "step" };
        Ok(json!({"path": path.to_string_lossy(), "bytes": bytes, "format": format, "warnings": [], "cad": {"worker": false, "reason": NO_WORKER}}))
    }

    pub(super) fn prepare(_path: &Path, _args: &Value, _watch: &Watch) -> Result<Prepared> {
        Err(IoError::Unsupported(NO_WORKER.into()).into())
    }

    pub(super) fn apply(_engine: &Engine, _st: &mut State, _p: Prepared, _args: &Value, _frame: Option<bool>) -> Result<Value> {
        Err(IoError::Unsupported(NO_WORKER.into()).into())
    }

    pub(super) fn reread(_path: &Path, _stored: &Value, _doc: &fsh_scene::Document, _top: fsh_core::NodeId) -> Result<super::Reread> {
        Err(IoError::Unsupported(NO_WORKER.into()).into())
    }

    pub(super) fn retessellate(_engine: &Engine, _st: &mut State, _args: &Value) -> Result<Value> {
        Err(IoError::Unsupported(NO_WORKER.into()).into())
    }
}
