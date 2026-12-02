//! STEP and IGES through FormCAD's kernel worker (0.5.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use crate::util::get_bool;
use fsh_io::{RawScene, Watch};
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::path::Path;

pub(super) static COMMANDS: &[ExtCommand] = &[ExtCommand {
    name: "cad.status",
    description: "Whether the CAD worker that opens STEP and IGES files is installed, where, and which release; probe starts it once to check.",
    level: ChangeLevel::None,
    mutates: false,
    read_only: true,
    schema: status_schema,
}];

fn status_schema() -> Value {
    json!({
        "type": "object",
        "properties": {"probe": {"type": "boolean", "description": "Start the worker and ask its version (takes a few seconds)"}},
        "required": []
    })
}

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "cad.status" => Some(Ok(native::status(get_bool(args, "probe").unwrap_or(false)))),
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
    #[cfg(not(target_arch = "wasm32"))]
    {
        let prepared: Prepared = prepare(path, args, &Watch::new())?;
        apply(engine, st, prepared, args, frame)
    }
    #[cfg(target_arch = "wasm32")]
    native::import(engine, st, path, args, frame)
}

#[cfg(not(target_arch = "wasm32"))]
pub(crate) use native::{apply, prepare, Prepared};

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
    use std::time::Duration;

    pub(super) fn cad_error(e: CadError) -> EngineError {
        EngineError::Io { code: e.code(), message: e.to_string() }
    }

    fn opt<'a>(args: &'a Value, key: &str) -> Option<&'a Value> {
        args.get(key).filter(|v| !v.is_null()).or_else(|| args.get("options").and_then(|o| o.get(key)).filter(|v| !v.is_null()))
    }

    fn opt_str<'a>(args: &'a Value, key: &str) -> Option<&'a str> {
        opt(args, key).and_then(Value::as_str)
    }

    fn opt_bool(args: &Value, key: &str) -> Option<bool> {
        opt(args, key).and_then(Value::as_bool)
    }

    pub(super) fn quality_of(args: &Value, key: &str) -> Result<Quality> {
        Quality::from_json(opt(args, key).unwrap_or(&Value::Null)).map_err(EngineError::args)
    }

    pub(super) fn read_cad(path: &Path, quality: &Value, watch: &Watch) -> fsh_io::Result<RawScene> {
        let quality = Quality::from_json(quality).map_err(fsh_io::IoError::InvalidData)?;
        let opts = ReadOptions { quality, ..ReadOptions::default() };
        Ok(fsh_cad::read(path, &opts, watch)?.scene)
    }

    fn clean_options(args: &Value) -> Result<CleanOptions> {
        let mut c = CleanOptions { detect_instances: false, ..CleanOptions::default() };
        if let Some(u) = opt_str(args, "units").or_else(|| opt_str(args, "unit")).filter(|u| *u != "auto") {
            c.unit = Some(u.parse::<LengthUnit>().map_err(|e| EngineError::args(e.to_string()))?);
        }
        if let Some(a) = opt_str(args, "up_axis").filter(|a| *a != "auto") {
            c.up_axis = Some(UpAxis::parse(a).ok_or_else(|| EngineError::args(format!("unknown up axis \"{a}\"")))?);
        }
        if let Some(b) = opt_bool(args, "stand_on_floor") {
            c.stand_on_floor = b;
        }
        if let Some(b) = opt_bool(args, "center").or_else(|| opt_bool(args, "centre")) {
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
        let ext = abs.extension().and_then(|e| e.to_str()).unwrap_or("step").to_ascii_lowercase();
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

    fn tag_payload(cmd: &mut Command, p: &Prepared, wrap: bool, reference: &str) {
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

    /// Adds a prepared CAD import to the document as one undo step and keeps its source in the project.
    pub(crate) fn apply(engine: &Engine, st: &mut State, p: Prepared, args: &Value, frame: Option<bool>) -> Result<Value> {
        let wrap = opt_bool(args, "merge").or_else(|| opt_bool(args, "wrap_in_group")).unwrap_or(true);
        let roots = p.raw.nodes.iter().filter(|n| n.parent.is_none()).count();
        let watch = Watch::new();
        let mut cmd = fsh_io::to_import_command(&p.raw, st.editor.document(), &ImportOptions { parent: None, wrap_in_group: wrap }, &watch)?;
        let reference = match &p.source {
            Some((bytes, ext)) => fsh_format::source_member(bytes, ext)
                .map(|m| format!("{}{m}", fsh_format::EMBED_SCHEME))
                .unwrap_or_else(|| p.path.to_string_lossy().to_string()),
            None => p.path.to_string_lossy().to_string(),
        };
        tag_payload(&mut cmd, &p, wrap && roots > 1, &reference);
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
        let kept = match p.source {
            Some((bytes, ext)) => st.kept.keep_source(bytes, &ext).is_ok(),
            None => false,
        };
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
        Ok(reply)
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
        });
        if probe {
            match Worker::start(&located, Duration::from_secs(90), None) {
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

    pub(super) fn import(_engine: &Engine, _st: &mut State, _path: &Path, _args: &Value, _frame: Option<bool>) -> Result<Value> {
        Err(IoError::Unsupported(NO_WORKER.into()).into())
    }
}
