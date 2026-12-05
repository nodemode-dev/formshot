//! Import options, progress, cancel and re-import (0.5.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_str};
use fsh_io::Watch;
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

mod jobs;
mod options;
mod probe;
mod reimport;
mod run;
mod source;
pub(crate) mod textures;

use options::ImportArgs;

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "import.probe",
        description: "Read a model file without changing the document: {format, units_declared, units_guess, unit_guessed, up_axis, bounds: {min, max, size} in file units and size_m (the size in metres at units_guess), triangles, meshes, nodes, materials, textures, images_in_file (images stored inside the model), texture_slots, warnings}.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: probe_schema,
    },
    ExtCommand {
        name: "import.start",
        description: "Start importing a model in the background with the file.import options and return {job}; the read and clean-up run on a worker, and the document changes (one undo step) on the first engine call after the worker finishes. Follow it with import.status.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: file_import_schema,
    },
    ExtCommand {
        name: "import.status",
        description: "An import job's progress: {job, state (running, done, failed, cancelled, or stale when the document was replaced while it ran and nothing was applied), stage (reading, validating, welding, normals, instancing, placing, converting, then waiting while a history group is open, done), fraction (0 to 1 over the whole import), path, seconds, result (the file.import reply) when done, error {message, code} when failed}; without job, {jobs: [...]} for every job of this session.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: job_schema_optional,
    },
    ExtCommand {
        name: "import.cancel",
        description: "Cancel a running import job; the document stays exactly as it was. Answers the job's status with cancelled true when it was still running.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: job_schema,
    },
    ExtCommand {
        name: "file.reimport",
        description: "Read the source files of the given imported nodes again (every imported node when none): parts match by source.node, then by unique name, then by identical shape; matched parts keep their materials and transforms and take the new shape, new parts are added, parts gone from the file are hidden (marked source.missing), all as one undo step. Answers {matched, added, hidden, updated, files: [{path, matched, added, hidden, updated, warnings, report (the clean-up report of the re-read), error?}]}.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: reimport_schema,
    },
];

fn reimport_schema() -> Value {
    let mut p = serde_json::Map::new();
    p.insert("nodes".into(), json!({"type": "array", "items": {"type": ["string", "integer"]}, "description": "Imported nodes (or groups holding them) whose files to read again; every imported node when absent"}));
    object(p, &[])
}

fn probe_schema() -> Value {
    let mut p = serde_json::Map::new();
    p.insert("path".into(), json!({"type": "string", "description": "Model file to read"}));
    p.insert("worker".into(), json!({"type": "boolean", "default": true, "description": "STEP and IGES: also open the file with the CAD worker (bodies, groups, colours, size; a few seconds); false answers from the file's header alone"}));
    object(p, &["path"])
}

fn job_props() -> serde_json::Map<String, Value> {
    let mut p = serde_json::Map::new();
    p.insert("job".into(), json!({"type": ["integer", "string"], "description": "Job id from import.start"}));
    p
}

fn job_schema() -> Value {
    object(job_props(), &["job"])
}

fn job_schema_optional() -> Value {
    object(job_props(), &[])
}

fn job_of(args: &Value) -> Option<u64> {
    args.get("job").and_then(crate::util::key_of)
}

fn need_path(args: &Value, command: &str) -> Result<PathBuf> {
    get_str(args, "path").filter(|p| !p.is_empty()).map(PathBuf::from).ok_or_else(|| EngineError::args(format!("{command} needs path")))
}

fn object(props: serde_json::Map<String, Value>, required: &[&str]) -> Value {
    json!({"type": "object", "properties": props, "required": required})
}

/// The `file.import` argument schema (the catalogue's engine table asks for it).
pub(crate) fn file_import_schema() -> Value {
    object(options::properties(), &["path"])
}

/// The `file.open` argument schema: a project, or a model opened as a new document with the import options (the
/// camera is always framed, so `frame` is not one of them).
pub(crate) fn file_open_schema() -> Value {
    let mut p = options::properties();
    p.remove("frame");
    p.insert(
        "path".into(),
        json!({"type": "string", "description": "A .fshot project, or a model file (glb, gltf, obj, stl, ply, 3mf, fbx, usd, usda, usdc, usdz, 3dm, ifc, step, stp, iges, igs) opened as a new document; the other options apply to a model only"}),
    );
    object(p, &["path"])
}

/// `file.import` (and `file.open` of a model): reads the options, imports now, one undo step.
pub(crate) fn import_now(engine: &Engine, st: &mut State, path: &Path, args: &Value, frame: Option<bool>) -> Result<Value> {
    let a = ImportArgs::parse(args, frame)?;
    let prepared = run::prepare(path, &a, st.editor.document(), &Watch::new())?;
    dressed(engine, st, path, &a, |engine, st| run::apply(engine, st, prepared, &a))
}

/// Runs the apply step of an import; with a material `template`, the import and the template dressing the parts it
/// added are one history group (one undo step, under the import's label), and the reply gains `template`.
fn dressed(engine: &Engine, st: &mut State, path: &Path, a: &ImportArgs, apply: impl FnOnce(&Engine, &mut State) -> Result<Value>) -> Result<Value> {
    let Some(id) = a.template.as_deref() else { return apply(engine, st) };
    let (template, _) = super::templates::load(id)?;
    let before: std::collections::BTreeSet<fsh_core::NodeId> = st.editor.document().nodes().keys().copied().collect();
    let label = format!("Import {}", a.name.clone().unwrap_or_else(|| crate::engine::title_from(path)));
    st.editor.begin_group(&label);
    st.note_begin(&label);
    let result = (|| -> Result<Value> {
        let mut reply = apply(engine, st)?;
        let added: Vec<fsh_core::NodeId> = st.editor.document().nodes().keys().copied().filter(|n| !before.contains(n)).collect();
        reply["template"] = super::templates::dress(engine, st, &template, Some(&added))?;
        Ok(reply)
    })();
    match result {
        Ok(reply) => {
            st.editor.end_group()?;
            st.note_end();
            Ok(reply)
        }
        Err(e) => {
            if let Ok(back) = st.editor.abandon_group() {
                st.note(&back);
            }
            Err(e)
        }
    }
}

/// Applies finished background imports; the engine calls it before every command.
pub(crate) fn pump(engine: &Engine, st: &mut State) {
    jobs::pump(engine, st);
}

pub(crate) use jobs::Jobs;

/// The engine installed another document; running import jobs stop and report stale.
pub(crate) fn document_changed(st: &mut State) {
    st.jobs.document_changed();
}

fn start(st: &mut State, args: &Value) -> Result<Value> {
    let path = need_path(args, "import.start")?;
    let a = ImportArgs::parse(args, get_bool(args, "frame"))?;
    let job = jobs::start(st, path, a)?;
    Ok(json!({"ok": true, "change": "none", "job": job, "state": "running"}))
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    if !name.starts_with("import.") && name != "file.reimport" {
        return None;
    }
    jobs::pump(engine, st);
    Some(match name {
        "file.reimport" => crate::view::node_list(st.editor.document(), args).and_then(|nodes| reimport::reimport(engine, st, nodes)),
        "import.probe" => need_path(args, name).and_then(|p| if super::cad::is_cad(&p) { super::cad::probe(&p, args) } else { probe::probe(&p) }),
        "import.start" => start(st, args),
        "import.status" => jobs::status(st, job_of(args)),
        "import.cancel" => job_of(args).ok_or_else(|| EngineError::args("import.cancel needs job")).and_then(|j| jobs::cancel(st, j)),
        _ => return None,
    })
}
