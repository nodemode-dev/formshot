use super::options::ImportArgs;
use super::source;
use super::textures::Embeds;
use crate::engine::{frame_values, has_parts, title_from, Engine, State};
use crate::error::Result;
use fsh_core::{DocKey, NodeId};
use fsh_io::{CleanReport, Stage, Watch};
use fsh_scene::{ChangeLevel, Command, Document, ImportNode, ImportPayload, Node, NodeKind, Outcome};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

/// A model read, cleaned and converted, ready to apply to a document.
pub(crate) struct Prepared {
    pub path: PathBuf,
    pub cmd: Command,
    pub report: CleanReport,
    pub textures: Embeds,
}

/// Reads, cleans and converts `path`; touches no document (`doc` only seeds the payload's keys).
pub(crate) fn prepare(path: &Path, a: &ImportArgs, doc: &Document, watch: &Watch) -> Result<Prepared> {
    watch.set(Stage::Reading, 0.0);
    let mut raw = fsh_io::read_model_at(path, a.moment.as_ref(), watch)?;
    if !a.native {
        raw.drop_native();
    }
    let mut report = fsh_io::clean(&mut raw, &a.clean, watch)?;
    let folder = std::fs::canonicalize(path).ok().and_then(|p| p.parent().map(Path::to_path_buf));
    let textures = super::textures::embed(&mut raw, folder.as_deref(), watch);
    watch.poll(0)?;
    report.warnings.extend(textures.warnings.iter().cloned());
    let roots = raw.nodes.iter().filter(|n| n.parent.is_none()).count();
    let mut cmd = fsh_io::to_import_command(&raw, doc, &a.place, watch)?;
    let mut whole = Vec::new();
    if let Command::Import(imp) = &cmd {
        if a.place.wrap_in_group && roots > 1 {
            whole.extend(imp.payload.nodes.first().map(|n| n.id));
        }
    }
    if a.merge {
        whole.extend(merge_under_group(&mut cmd, &raw.name));
    }
    let mut kept = a.geometry.clone();
    kept.insert("units".into(), json!(report.unit.as_str()));
    kept.insert("up_axis".into(), json!(report.up_axis.as_str()));
    source::annotate(&mut cmd, path, &whole, Some(&Value::Object(kept).to_string()));
    Ok(Prepared { path: path.to_path_buf(), cmd, report, textures })
}

pub(crate) fn payload_max_key(p: &ImportPayload) -> u64 {
    let meshes = p.meshes.iter().map(|m| m.key.raw());
    let materials = p.materials.iter().map(|m| m.key.raw());
    let textures = p.textures.iter().map(|t| t.key.raw());
    let nodes = p.nodes.iter().map(|n| n.id.raw());
    meshes.chain(materials).chain(textures).chain(nodes).max().unwrap_or(0)
}

/// Makes one group hold everything the import adds (a group named after the file when the file has no single
/// top group).
fn merge_under_group(cmd: &mut Command, name: &str) -> Option<NodeId> {
    let Command::Import(imp) = cmd else { return None };
    let p = &mut imp.payload;
    let tops: Vec<usize> = p.nodes.iter().enumerate().filter(|(_, n)| n.node.parent.is_none()).map(|(i, _)| i).collect();
    if tops.is_empty() || (tops.len() == 1 && matches!(p.nodes[tops[0]].node.kind, NodeKind::Group)) {
        return None;
    }
    let id = NodeId::from_raw(payload_max_key(p) + 1);
    for &t in &tops {
        p.nodes[t].node.parent = Some(id);
    }
    p.nodes.insert(0, ImportNode { id, node: Node::new(name, NodeKind::Group) });
    Some(id)
}

pub(crate) fn report_json(report: &CleanReport) -> Value {
    json!({
        "triangles_dropped": report.triangles_dropped,
        "vertices_welded": report.vertices_welded,
        "unused_vertices_removed": report.unused_vertices_removed,
        "meshes_given_normals": report.meshes_given_normals,
        "instances_found": report.instances_found,
        "unit": report.unit.as_str(),
        "unit_guessed": report.unit_guessed,
        "up_axis": report.up_axis.as_str(),
        "warnings": report.warnings,
    })
}

/// Applies a prepared import as one history group: the import, the root rename, framing.
pub(crate) fn apply(engine: &Engine, st: &mut State, mut p: Prepared, a: &ImportArgs) -> Result<Value> {
    let path = p.path.as_path();
    let textures_json = p.textures.json();
    let new_textures = super::textures::keep(st, &mut p.textures.members);
    let was_empty = !has_parts(st.editor.document());
    let label = format!("Import {}", a.name.clone().unwrap_or_else(|| title_from(path)));
    st.editor.begin_group(&label);
    st.note_begin(&label);
    let cmd = p.cmd;
    let result = (|| -> Result<Outcome> {
        let out = st.editor.execute(cmd)?;
        st.note(&out);
        if let Some(name) = a.name.as_deref() {
            let stem = title_from(Path::new(name));
            let roots: Vec<u64> = out
                .created
                .iter()
                .copied()
                .filter(|k| st.editor.document().node(NodeId::from_raw(*k)).is_some_and(|n| n.parent.is_none() && n.name == title_from(path)))
                .collect();
            for r in roots {
                let renamed = st.editor.dispatch("scene.rename", json!({"id": r, "name": stem}))?;
                st.note(&renamed);
            }
        }
        if a.frame.unwrap_or(was_empty) {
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
    if new_textures {
        super::textures::journal_textures(st);
    }
    let mut reply = engine.changed(st, &Outcome { level: ChangeLevel::Full, ..out }, false);
    reply["name"] = json!("file.import");
    reply["report"] = report_json(&p.report);
    reply["textures"] = textures_json;
    reply["options"] = a.json();
    reply["source"] = json!(source::absolute(path).to_string_lossy());
    Ok(reply)
}
