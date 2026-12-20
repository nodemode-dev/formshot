//! Models and materials handed over by other Form apps (0.5.0).

use super::import::textures::{journal_textures, keep};
use super::ExtCommand;
use crate::engine::{frame_values, Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_str};
use fsh_core::{DocKey, MaterialKey, NodeId, TextureKey};
use fsh_format::Project;
use fsh_io::family::{self, Inspection};
use fsh_io::{surface_params, CleanOptions, ImportOptions, RawScene, Watch};
use fsh_scene::{
    ChangeLevel, Command, Document, Editor, Import, ImportMaterial, ImportPayload, ImportTexture, Material, NodeKind, Outcome, TextureRef,
};
use serde_json::{json, Value};
use std::collections::HashMap;
use std::path::Path;

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "handoff.inspect",
        description: "Tell what a file or folder another Form app wrote is (a GoF folder from FormSculpt or FormFabric, a FormSurface export folder of maps, a FormCAD, FormSculpt or FormFabric model) and what it holds, without changing the document.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: inspect_schema,
    },
    ExtCommand {
        name: "handoff.open",
        description: "Open what another Form app handed over, as a new document or added to the current one as one undo step; every node that arrives records source.app, source.path and source.node in its metadata, and FormSurface's maps arrive as texture references by role and colour space. A GoF entry's MaterialX sidecar (named by the entry's materialx field, or the model file's name with .mtlx) replaces the model's materials of the same name with its OpenPBR or Standard Surface materials and maps, in the same undo step.",
        level: ChangeLevel::Full,
        mutates: true,
        read_only: false,
        schema: open_schema,
    },
];

fn open_schema() -> Value {
    json!({
        "type": "object",
        "properties": {
            "path": path_schema(),
            "item": item_schema(),
            "as": {"type": "string", "enum": ["new", "add"], "default": "add", "description": "new replaces the document with a new one holding the hand-off; add puts it into the current document as one undo step."},
            "frame": {"type": "boolean", "description": "Frame the camera on the scene afterwards; by default when the document had no parts before, or for a new document."}
        },
        "required": ["path"],
        "additionalProperties": false
    })
}

fn path_schema() -> Value {
    json!({"type": "string", "minLength": 1, "description": "Absolute path of the file or folder: a GoF folder (holding gof.json), a FormSurface export folder or one of its files, or a model file."})
}

fn item_schema() -> Value {
    json!({"type": ["string", "integer"], "description": "For a GoF folder: the entry's file name, id or name; the newest entry meant for FormShot (target any or formshot) when omitted."})
}

fn inspect_schema() -> Value {
    json!({
        "type": "object",
        "properties": {
            "path": path_schema(),
            "item": item_schema(),
            "read": {"type": "boolean", "default": true, "description": "Read the model too, to count meshes, triangles, materials and textures."}
        },
        "required": ["path"],
        "additionalProperties": false
    })
}

fn item_of(args: &Value) -> Option<String> {
    match args.get("item") {
        Some(Value::String(s)) if !s.trim().is_empty() => Some(s.clone()),
        Some(Value::Number(n)) => Some(n.to_string()),
        _ => None,
    }
}

fn inspection(args: &Value) -> Result<Inspection> {
    let path = get_str(args, "path").filter(|p| !p.trim().is_empty()).ok_or_else(|| EngineError::args("give path: the file or folder another Form app wrote"))?;
    Ok(family::inspect(Path::new(path), item_of(args).as_deref())?)
}

fn contents(raw: &RawScene) -> Value {
    json!({
        "meshes": raw.meshes.iter().filter(|m| !m.indices.is_empty()).count(),
        "triangles": raw.triangle_count(),
        "nodes": raw.nodes.len(),
        "materials": raw.materials.iter().map(|m| m.name.clone()).collect::<Vec<_>>(),
        "textures": raw.textures.len(),
        "unit": raw.unit.map(|u| u.as_str()),
        "up_axis": raw.up_axis.map(|a| a.as_str()),
        "warnings": raw.warnings,
    })
}

fn inspect(args: &Value) -> Result<Value> {
    let insp = inspection(args)?;
    let mut out = insp.to_json();
    if get_bool(args, "read").unwrap_or(true) && (insp.model.is_some() || insp.materials_only()) {
        out["contents"] = match insp.read(&Watch::new()) {
            Ok(raw) => contents(&raw),
            Err(e) => json!({"error": e.to_string(), "code": e.code()}),
        };
    }
    out["ok"] = json!(true);
    Ok(out)
}

fn add_materials(payload: &mut ImportPayload, raw: &RawScene, which: &[usize], first_key: u64) {
    let mut next = first_key.max(1);
    let mut key = || {
        next += 1;
        next - 1
    };
    let mut tex_keys: Vec<Option<TextureKey>> = vec![None; raw.textures.len()];
    for &mi in which {
        for &ti in &raw.materials[mi].textures {
            let Some(t) = raw.textures.get(ti).filter(|_| tex_keys[ti].is_none()) else { continue };
            let k = TextureKey::from_raw(key());
            tex_keys[ti] = Some(k);
            let texture = TextureRef { path: t.uri.clone(), role: t.role, uv_set: t.uv_set, colour_space: Some(t.colour_space.to_string()) };
            payload.textures.push(ImportTexture { key: k, texture });
        }
    }
    for &mi in which {
        let m = &raw.materials[mi];
        let mut material = Material::new(m.name.clone(), if m.metallic > 0.5 { "metal" } else { "generic" }, surface_params(m));
        material.textures = m.textures.iter().filter_map(|&t| tex_keys.get(t).copied().flatten()).collect();
        payload.materials.push(ImportMaterial { key: MaterialKey::from_raw(key()), material });
    }
}

fn materials_command(raw: &RawScene, doc: &Document) -> Command {
    let mut payload = ImportPayload::default();
    add_materials(&mut payload, raw, &(0..raw.materials.len()).collect::<Vec<_>>(), doc.next_key());
    Command::Import(Import { parent: None, payload })
}

fn with_unused_materials(mut cmd: Command, raw: &RawScene, doc: &Document) -> Command {
    let used: Vec<bool> = (0..raw.materials.len()).map(|i| raw.meshes.iter().any(|m| m.material == Some(i))).collect();
    let unused: Vec<usize> = (0..raw.materials.len()).filter(|&i| !used[i]).collect();
    if let (Command::Import(import), false) = (&mut cmd, unused.is_empty()) {
        let p = &import.payload;
        let top = p
            .meshes
            .iter()
            .map(|m| m.key.raw())
            .chain(p.materials.iter().map(|m| m.key.raw()))
            .chain(p.textures.iter().map(|t| t.key.raw()))
            .chain(p.nodes.iter().map(|n| n.id.raw()))
            .max()
            .unwrap_or(0);
        add_materials(&mut import.payload, raw, &unused, (top + 1).max(doc.next_key()));
    }
    cmd
}

fn stamp(cmd: &mut Command, insp: &Inspection) {
    let Command::Import(import) = cmd else { return };
    let nodes = &mut import.payload.nodes;
    let names: HashMap<NodeId, (String, Option<NodeId>)> = nodes.iter().map(|n| (n.id, (n.node.name.clone(), n.node.parent))).collect();
    let source = insp.source_path().to_string_lossy().into_owned();
    let extra = insp.metadata();
    for n in nodes.iter_mut() {
        let mut path = vec![n.node.name.clone()];
        let mut up = n.node.parent;
        let mut guard = 0;
        while let Some(p) = up.and_then(|p| names.get(&p)) {
            path.push(p.0.clone());
            up = p.1;
            guard += 1;
            if guard > names.len() {
                break;
            }
        }
        path.reverse();
        let root = n.node.parent.is_none_or(|p| !names.contains_key(&p));
        let meta = &mut n.node.metadata;
        meta.insert("source.path".into(), source.clone());
        meta.insert("source.node".into(), path.join("/"));
        for (k, v) in &extra {
            if root || k == "source.app" || k == "source.handoff" {
                meta.insert(k.clone(), v.clone());
            }
        }
    }
}

/// Replaces the materials a GoF entry's model just brought in by the ones of the same name in its MaterialX sidecar
/// (OpenPBR or Standard Surface, with their maps), inside the hand-off's undo step: parts move to the new material
/// and the replaced one goes. A sidecar that cannot be read leaves the model's materials and says why. Answers the
/// report and whether images new to the project were kept.
fn apply_sidecar(st: &mut State, path: &Path, imported: &Outcome) -> Result<(Value, bool)> {
    let read = match fsh_io::mtlx::read_mtlx(path) {
        Ok(r) => r,
        Err(e) => return Ok((json!({"path": path.to_string_lossy(), "error": e.to_string(), "replaced": []}), false)),
    };
    let arrived: Vec<(MaterialKey, String)> = match &imported.command {
        Some(Command::Import(imp)) => imp.payload.materials.iter().map(|m| (m.key, m.material.name.clone())).collect(),
        _ => Vec::new(),
    };
    let (drafts, unmatched): (Vec<_>, Vec<_>) = read.materials.into_iter().partition(|d| arrived.iter().any(|(_, n)| *n == d.name));
    let unmatched: Vec<String> = unmatched.into_iter().map(|d| d.name).collect();
    if drafts.is_empty() {
        return Ok((json!({"path": path.to_string_lossy(), "replaced": [], "unmatched": unmatched, "warnings": read.warnings}), false));
    }
    let label = path.file_name().and_then(|n| n.to_str()).unwrap_or("MaterialX").to_string();
    let mut prep = super::matimport::apply::prepare(st, drafts, &label, read.warnings);
    let kept = keep(st, &mut prep.members);
    let out = st.editor.execute(Command::Import(Import { parent: None, payload: prep.payload }))?;
    st.note(&out);
    let made: Vec<(MaterialKey, String)> = match &out.command {
        Some(Command::Import(imp)) => imp.payload.materials.iter().map(|m| (m.key, m.material.name.clone())).collect(),
        _ => Vec::new(),
    };
    let mut replaced = Vec::new();
    for (new_key, name) in &made {
        for (old_key, _) in arrived.iter().filter(|(_, n)| n == name) {
            let parts: Vec<u64> = st
                .editor
                .document()
                .nodes()
                .iter()
                .filter(|(_, n)| matches!(n.kind, NodeKind::Part { material: Some(m), .. } if m == *old_key))
                .map(|(id, _)| id.raw())
                .collect();
            if !parts.is_empty() {
                let o = st.editor.dispatch("material.assign", json!({"ids": parts, "material": new_key.raw()}))?;
                st.note(&o);
            }
            let o = st.editor.dispatch("material.remove", json!({"key": old_key.raw()}))?;
            st.note(&o);
        }
        replaced.push(name.clone());
    }
    let report = json!({
        "path": path.to_string_lossy(),
        "replaced": replaced,
        "unmatched": unmatched,
        "materials": prep.summaries,
        "textures": prep.textures,
        "warnings": prep.warnings,
    });
    Ok((report, kept))
}

fn has_parts(doc: &Document) -> bool {
    doc.nodes().values().any(|n| matches!(n.kind, NodeKind::Part { .. }))
}

fn open(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let mode = get_str(args, "as").unwrap_or("add");
    if !matches!(mode, "new" | "add") {
        return Err(EngineError::args(format!("as is new or add, not \"{mode}\"")));
    }
    let insp = inspection(args)?;
    let watch = Watch::new();
    let mut raw = insp.read(&watch)?;
    let materials_only = insp.materials_only();
    let clean = CleanOptions { unit: insp.declared_unit(), ..CleanOptions::default() };
    let report = if materials_only { None } else { Some(fsh_io::clean(&mut raw, &clean, &watch)?) };
    if mode == "new" {
        let doc = crate::sample::build(None, &insp.title)?;
        let mut editor = Editor::new(doc);
        editor.history_mut().mark_saved();
        engine.install_editor(st, editor, None, Project::default());
    }
    let was_empty = !has_parts(st.editor.document());
    let mut cmd = if materials_only {
        materials_command(&raw, st.editor.document())
    } else {
        let cmd = fsh_io::to_import_command(&raw, st.editor.document(), &ImportOptions { parent: None, wrap_in_group: true }, &watch)?;
        with_unused_materials(cmd, &raw, st.editor.document())
    };
    stamp(&mut cmd, &insp);
    let from = insp.app.map(|a| a.name()).or(insp.writer.as_deref()).unwrap_or("another app");
    let label = format!("Hand-off from {from}: {}", insp.title);
    let frame = get_bool(args, "frame").unwrap_or(was_empty && !materials_only);
    let sidecar = insp.materialx();
    let mut sidecar_report = Value::Null;
    let mut kept_images = false;
    st.editor.begin_group(&label);
    st.note_begin(&label);
    let result = (|| -> Result<Outcome> {
        let out = st.editor.execute(cmd)?;
        st.note(&out);
        if let Some(path) = &sidecar {
            let (report, kept) = apply_sidecar(st, path, &out)?;
            sidecar_report = report;
            kept_images = kept;
        }
        if frame {
            if let Ok(values) = frame_values(st.editor.document(), 1.15) {
                let index = st.editor.document().active_camera_index();
                let framed = st.editor.dispatch("camera.set", json!({"index": index, "values": values}))?;
                st.note(&framed);
            }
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
    if kept_images {
        journal_textures(st);
    }
    let mut reply = engine.changed(st, &Outcome { level: ChangeLevel::Full, ..out }, false);
    reply["name"] = json!("handoff.open");
    reply["materialx"] = sidecar_report;
    reply["as"] = json!(mode);
    reply["app"] = json!(insp.app.map(|a| a.id()));
    reply["app_name"] = json!(from);
    reply["kind"] = json!(insp.kind.as_str());
    reply["title"] = json!(insp.title);
    reply["source"] = json!(insp.source_path().to_string_lossy());
    reply["materials_only"] = json!(materials_only);
    reply["contents"] = contents(&raw);
    reply["maps"] = json!(insp.maps().iter().map(|m| m.to_json()).collect::<Vec<_>>());
    if let Some(r) = report {
        reply["report"] = json!({
            "triangles_dropped": r.triangles_dropped, "vertices_welded": r.vertices_welded, "meshes_given_normals": r.meshes_given_normals,
            "instances_found": r.instances_found, "unit": r.unit.as_str(), "unit_guessed": r.unit_guessed, "up_axis": r.up_axis.as_str(),
            "warnings": r.warnings,
        });
    }
    if !insp.warnings.is_empty() {
        reply["notes"] = json!(insp.warnings);
    }
    Ok(reply)
}

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "handoff.inspect" => Some(inspect(args)),
        "handoff.open" => Some(open(engine, st, args)),
        _ => None,
    }
}
