use super::options::ImportArgs;
use super::run;
use super::source;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use fsh_core::{DocKey, MaterialKey, MeshKey, NodeId};
use fsh_io::Watch;
use fsh_scene::{
    ChangeLevel, Command, Document, Import, ImportMaterial, ImportMesh, ImportNode, ImportPayload, ImportTexture, Mesh,
    Node, NodeKind, Outcome, SelectMode,
};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet, VecDeque};
use std::path::Path;
use std::sync::Arc;

/// What one re-read file changed.
#[derive(Default)]
struct FileReport {
    matched: usize,
    added: usize,
    hidden: usize,
    updated: usize,
    warnings: Vec<String>,
    error: Option<EngineError>,
    report: Option<Value>,
}

fn same_shape(a: &Mesh, b: &Mesh) -> bool {
    a.positions == b.positions && a.indices == b.indices && a.normals == b.normals && a.uvs == b.uvs && a.colours == b.colours
}

fn part_of(n: &Node) -> Option<(MeshKey, Option<MaterialKey>)> {
    match n.kind {
        NodeKind::Part { mesh, material } => Some((mesh, material)),
        _ => None,
    }
}

/// The import tops to re-read: those of the given nodes and of imported nodes under them, or every import.
fn tops(doc: &Document, nodes: Option<&[NodeId]>) -> Vec<NodeId> {
    let candidates: Vec<NodeId> = match nodes {
        Some(list) => list.iter().flat_map(|id| doc.subtree(*id)).collect(),
        None => doc.nodes().keys().copied().collect(),
    };
    let set: BTreeSet<NodeId> = candidates.into_iter().filter_map(|id| source::import_top(doc, id)).collect();
    set.into_iter().collect()
}

/// The new file's nodes, matched against one import's nodes in the document.
struct Plan {
    payload: ImportPayload,
    by_new: BTreeMap<NodeId, NodeId>,
    matched_doc: BTreeSet<NodeId>,
    new_order: Vec<NodeId>,
}

fn payload_of(cmd: Command) -> Result<ImportPayload> {
    match cmd {
        Command::Import(i) => Ok(i.payload),
        _ => Err(EngineError::state("the reader did not produce an import")),
    }
}

fn plan(doc: &Document, top: NodeId, payload: ImportPayload) -> Result<Plan> {
    let top_node = doc.get_node(top)?;
    let file = source::source_path(top_node).unwrap_or_default().to_string();
    let pnodes: BTreeMap<NodeId, &Node> = payload.nodes.iter().map(|n| (n.id, &n.node)).collect();
    let tops_new: Vec<NodeId> = payload.nodes.iter().filter(|n| n.node.parent.is_none()).map(|n| n.id).collect();
    let pick = if tops_new.len() == 1 {
        tops_new.first().copied()
    } else {
        tops_new
            .iter()
            .copied()
            .find(|t| source::source_node(pnodes[t]) == source::source_node(top_node))
            .or_else(|| {
                let same: Vec<NodeId> = tops_new.iter().copied().filter(|t| pnodes[t].name == source::file_name(top_node)).collect();
                (same.len() == 1).then(|| same[0])
            })
    };
    let Some(ptop) = pick else {
        return Err(EngineError::state(format!("{file}: the file no longer has a top node that matches {}", top_node.name)));
    };
    let mut inside: BTreeSet<NodeId> = BTreeSet::from([ptop]);
    let mut new_order = vec![ptop];
    for n in &payload.nodes {
        if n.node.parent.is_some_and(|p| inside.contains(&p)) && inside.insert(n.id) {
            new_order.push(n.id);
        }
    }
    let docs: Vec<NodeId> = doc.subtree(top).into_iter().filter(|id| doc.node(*id).and_then(source::source_path) == Some(file.as_str())).collect();
    let is_part = |n: &Node| matches!(n.kind, NodeKind::Part { .. });
    let mut by_new: BTreeMap<NodeId, NodeId> = BTreeMap::from([(ptop, top)]);
    let mut matched_doc: BTreeSet<NodeId> = BTreeSet::from([top]);

    let mut by_path: BTreeMap<&str, VecDeque<NodeId>> = BTreeMap::new();
    for id in docs.iter().filter(|id| **id != top) {
        by_path.entry(source::source_node(&doc.nodes()[id])).or_default().push_back(*id);
    }
    for nid in new_order.iter().skip(1) {
        let n = pnodes[nid];
        if let Some(q) = by_path.get_mut(source::source_node(n)) {
            if let Some(pos) = q.iter().position(|d| is_part(&doc.nodes()[d]) == is_part(n)) {
                let d = q.remove(pos).unwrap_or(top);
                by_new.insert(*nid, d);
                matched_doc.insert(d);
            }
        }
    }

    let free_doc = |matched: &BTreeSet<NodeId>| -> Vec<NodeId> { docs.iter().copied().filter(|d| !matched.contains(d)).collect() };
    let free_new = |by_new: &BTreeMap<NodeId, NodeId>| -> Vec<NodeId> { new_order.iter().copied().filter(|n| !by_new.contains_key(n)).collect() };

    let (fd, fnew) = (free_doc(&matched_doc), free_new(&by_new));
    let mut doc_names: BTreeMap<(&str, bool), Vec<NodeId>> = BTreeMap::new();
    for d in &fd {
        let n = &doc.nodes()[d];
        doc_names.entry((source::file_name(n), is_part(n))).or_default().push(*d);
    }
    let mut new_names: BTreeMap<(&str, bool), Vec<NodeId>> = BTreeMap::new();
    for nid in &fnew {
        let n = pnodes[nid];
        new_names.entry((n.name.as_str(), is_part(n))).or_default().push(*nid);
    }
    for (k, ns) in &new_names {
        if let (1, Some(ds)) = (ns.len(), doc_names.get(k)) {
            if ds.len() == 1 {
                by_new.insert(ns[0], ds[0]);
                matched_doc.insert(ds[0]);
            }
        }
    }

    let meshes: BTreeMap<MeshKey, &Arc<Mesh>> = payload.meshes.iter().map(|m| (m.key, &m.mesh)).collect();
    let (fd, fnew) = (free_doc(&matched_doc), free_new(&by_new));
    let doc_mesh = |d: &NodeId| part_of(&doc.nodes()[d]).and_then(|(m, _)| doc.mesh(m));
    let new_mesh = |n: &NodeId| part_of(pnodes[n]).and_then(|(m, _)| meshes.get(&m).copied());
    for nid in &fnew {
        let Some(nm) = new_mesh(nid) else { continue };
        let ds: Vec<NodeId> = fd.iter().copied().filter(|d| !matched_doc.contains(d) && doc_mesh(d).is_some_and(|m| same_shape(m, nm))).collect();
        let twins = fnew.iter().filter(|o| new_mesh(o).is_some_and(|m| same_shape(m, nm))).count();
        if ds.len() == 1 && twins == 1 {
            by_new.insert(*nid, ds[0]);
            matched_doc.insert(ds[0]);
        }
    }
    Ok(Plan { payload, by_new, matched_doc, new_order })
}

fn exec(st: &mut State, cmd: Command, outs: &mut Vec<Outcome>) -> Result<()> {
    let out = st.editor.execute(cmd)?;
    st.note(&out);
    outs.push(out);
    Ok(())
}

fn dispatch(st: &mut State, name: &str, args: Value, outs: &mut Vec<Outcome>) -> Result<()> {
    let out = st.editor.dispatch(name, args)?;
    st.note(&out);
    outs.push(out);
    Ok(())
}

/// A sub-payload holding `nodes` (parents first) and the meshes, materials and textures they use; materials found in
/// `reuse` point at document materials instead.
fn subset(p: &ImportPayload, nodes: Vec<ImportNode>, reuse: &BTreeMap<MaterialKey, MaterialKey>) -> ImportPayload {
    let mut out = ImportPayload { nodes, ..ImportPayload::default() };
    let mut meshes = BTreeSet::new();
    let mut materials = BTreeSet::new();
    for n in out.nodes.iter_mut() {
        if let NodeKind::Part { mesh, material } = &mut n.node.kind {
            meshes.insert(*mesh);
            if let Some(m) = material {
                match reuse.get(m) {
                    Some(doc_key) => *m = *doc_key,
                    None => {
                        materials.insert(*m);
                    }
                }
            }
        }
    }
    out.meshes = p.meshes.iter().filter(|m| meshes.contains(&m.key)).cloned().collect();
    out.materials = p.materials.iter().filter(|m| materials.contains(&m.key)).cloned().collect::<Vec<ImportMaterial>>();
    let textures: BTreeSet<_> = out.materials.iter().flat_map(|m| m.material.textures.iter().copied()).collect();
    out.textures = p.textures.iter().filter(|t| textures.contains(&t.key)).cloned().collect::<Vec<ImportTexture>>();
    out
}

fn index_in_parent(doc: &Document, id: NodeId) -> Option<usize> {
    let parent = doc.node(id)?.parent;
    doc.children_of(parent).iter().position(|c| *c == id)
}

/// Replaces a part's mesh by the re-read one, keeping its place, name, material, transform and every other setting.
/// The part gets a new id (the document has no command that swaps a part's mesh in place).
fn replace_mesh(st: &mut State, d: NodeId, mesh: &ImportMesh, outs: &mut Vec<Outcome>) -> Result<NodeId> {
    let doc = st.editor.document();
    let old = doc.get_node(d)?.clone();
    let Some((old_mesh, material)) = part_of(&old) else { return Ok(d) };
    let index = index_in_parent(doc, d);
    let fresh = doc.next_key().max(1);
    let (mkey, nid) = (MeshKey::from_raw(fresh), NodeId::from_raw(fresh + 1));
    let mut node = old.clone();
    node.parent = None;
    node.children.clear();
    node.kind = NodeKind::Part { mesh: mkey, material };
    let payload = ImportPayload { meshes: vec![ImportMesh { key: mkey, mesh: Arc::clone(&mesh.mesh) }], nodes: vec![ImportNode { id: nid, node }], ..ImportPayload::default() };
    exec(st, Command::Import(Import { parent: old.parent, payload }), outs)?;
    let new_id = outs.last().and_then(|o| o.created.first().copied()).map(NodeId::from_raw).unwrap_or(nid);
    dispatch(st, "scene.reparent", json!({"ids": [new_id.raw()], "parent": old.parent.map(|p| p.raw()), "index": index, "keep_world": false}), outs)?;
    let cutaways: Vec<(NodeId, Vec<u64>)> = st
        .editor
        .document()
        .nodes()
        .iter()
        .filter_map(|(id, n)| match &n.kind {
            NodeKind::Cutaway { cutaway } if cutaway.targets.contains(&d) => {
                Some((*id, cutaway.targets.iter().map(|t| if *t == d { new_id.raw() } else { t.raw() }).collect()))
            }
            _ => None,
        })
        .collect();
    for (c, targets) in cutaways {
        dispatch(st, "scene.set_cutaway", json!({"id": c.raw(), "values": {"targets": targets}}), outs)?;
    }
    let selected = st.editor.selection().nodes().contains(&d);
    dispatch(st, "scene.remove", json!({"ids": [d.raw()]}), outs)?;
    if selected {
        let (sel, doc) = st.editor.selection_mut();
        sel.select(doc, &[new_id], SelectMode::Add);
    }
    if st.editor.document().parts_using_mesh(old_mesh).is_empty() {
        dispatch(st, "mesh.remove", json!({"key": old_mesh.raw()}), outs)?;
    }
    Ok(new_id)
}

/// The reader turns a file node holding one mesh into a part, and one holding several into a group of parts. When
/// the document has the group and the file now has the part, the part is split back into a group and its one part
/// (named after the mesh), so the parts match by path.
fn expand_top(p: &mut ImportPayload, i: usize) {
    let Some((mesh, material)) = part_of(&p.nodes[i].node) else { return };
    let mesh_name = p.meshes.iter().find(|m| m.key == mesh).map(|m| m.mesh.name.clone()).unwrap_or_else(|| p.nodes[i].node.name.clone());
    let child_id = NodeId::from_raw(run::payload_max_key(p) + 1);
    let top = &mut p.nodes[i];
    let mut child = Node::new(mesh_name.clone(), NodeKind::Part { mesh, material });
    child.parent = Some(top.id);
    child.metadata = top.node.metadata.clone();
    child.metadata.remove(source::OPTIONS);
    child.metadata.insert(source::NODE.to_string(), source::join(source::source_node(&top.node), &mesh_name));
    top.node.kind = NodeKind::Group;
    p.nodes.insert(i + 1, ImportNode { id: child_id, node: child });
}

/// The other way round: the document has the part and the file now has a group. The part is put under a new group
/// in its place that takes over its transform and its top-node metadata; returns the group.
fn wrap_top(st: &mut State, top: NodeId, top_path: String, outs: &mut Vec<Outcome>) -> Result<NodeId> {
    let doc = st.editor.document();
    let old = doc.get_node(top)?.clone();
    if doc.is_locked(top) {
        return Err(EngineError::state(format!("{} is locked, and the file now holds a group in its place", old.name)));
    }
    let mesh_name = part_of(&old).and_then(|(m, _)| doc.mesh(m)).map(|m| m.name.clone()).filter(|n| !n.is_empty()).unwrap_or_else(|| old.name.clone());
    let index = index_in_parent(doc, top);
    let transform = serde_json::to_value(old.transform).map_err(|e| EngineError::state(e.to_string()))?;
    dispatch(st, "scene.add_group", json!({"name": old.name, "parent": old.parent.map(|p| p.raw()), "index": index, "transform": transform}), outs)?;
    let group = outs.last().and_then(|o| o.created.first().copied()).ok_or_else(|| EngineError::state("the group was not made"))?;
    let mut meta: Vec<(&str, Value)> = vec![(source::PATH, json!(source::source_path(&old))), (source::NODE, json!(top_path))];
    if let Some(o) = old.metadata.get(source::OPTIONS) {
        meta.push((source::OPTIONS, json!(o)));
    }
    for (k, v) in meta {
        dispatch(st, "scene.set_metadata", json!({"id": group, "key": k, "value": v}), outs)?;
    }
    dispatch(st, "scene.reparent", json!({"ids": [top.raw()], "parent": group, "keep_world": true}), outs)?;
    dispatch(st, "scene.set_metadata", json!({"id": top.raw(), "key": source::OPTIONS, "value": null}), outs)?;
    dispatch(st, "scene.set_metadata", json!({"id": top.raw(), "key": source::NODE, "value": source::join(&top_path, &mesh_name)}), outs)?;
    if old.name == source::file_name(&old) && mesh_name != old.name {
        dispatch(st, "scene.rename", json!({"id": top.raw(), "name": mesh_name}), outs)?;
    }
    Ok(NodeId::from_raw(group))
}

fn reread(st: &mut State, top: NodeId, outs: &mut Vec<Outcome>, rep: &mut FileReport) -> Result<()> {
    let doc = st.editor.document();
    let top_node = doc.get_node(top)?;
    let file = source::source_path(top_node).unwrap_or_default().to_string();
    let stored: Value = top_node.metadata.get(source::OPTIONS).and_then(|s| serde_json::from_str(s).ok()).unwrap_or_else(|| json!({}));
    let a = ImportArgs::parse(&stored, Some(false))?;
    let prepared = run::prepare(Path::new(&file), &a, doc, &Watch::new())?;
    rep.warnings.extend(prepared.report.warnings.iter().cloned());
    rep.report = Some(run::report_json(&prepared.report));
    let mut payload = payload_of(prepared.cmd)?;
    let top_is_part = part_of(top_node).is_some();
    let new_tops: Vec<usize> = payload.nodes.iter().enumerate().filter(|(_, n)| n.node.parent.is_none()).map(|(i, _)| i).collect();
    let mut top = top;
    if let [i] = new_tops[..] {
        match (top_is_part, part_of(&payload.nodes[i].node).is_some()) {
            (false, true) => expand_top(&mut payload, i),
            (true, false) => top = wrap_top(st, top, source::source_node(&payload.nodes[i].node).to_string(), outs)?,
            _ => {}
        }
    }
    let doc = st.editor.document();
    let p = plan(doc, top, payload)?;
    let pnodes: BTreeMap<NodeId, &ImportNode> = p.payload.nodes.iter().map(|n| (n.id, n)).collect();
    let meshes: BTreeMap<MeshKey, &ImportMesh> = p.payload.meshes.iter().map(|m| (m.key, m)).collect();

    let mut reuse: BTreeMap<MaterialKey, MaterialKey> = BTreeMap::new();
    let mut renames = Vec::new();
    let mut paths = Vec::new();
    let mut swaps = Vec::new();
    let mut returned = Vec::new();
    for (nid, d) in &p.by_new {
        let (new, old) = (&pnodes[nid].node, &doc.nodes()[d]);
        rep.matched += 1;
        if old.metadata.contains_key(source::MISSING) {
            returned.push(*d);
        }
        if old.name == source::file_name(old) && new.name != old.name && *d != top {
            renames.push((*d, new.name.clone()));
        }
        if source::source_node(new) != source::source_node(old) {
            paths.push((*d, source::source_node(new).to_string()));
        }
        if let (Some((nm, nmat)), Some((om, omat))) = (part_of(new), part_of(old)) {
            if let (Some(n), Some(o)) = (nmat, omat) {
                reuse.entry(n).or_insert(o);
            }
            let Some(fresh) = meshes.get(&nm) else { continue };
            if doc.mesh(om).is_some_and(|m| same_shape(m, &fresh.mesh)) {
                continue;
            }
            if doc.is_locked(*d) || !old.children.is_empty() {
                rep.warnings.push(format!("{} kept its old shape: it is locked or has children", old.name));
            } else {
                swaps.push((*d, (*fresh).clone()));
            }
        }
    }
    let mut added: BTreeMap<Option<NodeId>, Vec<ImportNode>> = BTreeMap::new();
    let mut taken: BTreeSet<NodeId> = BTreeSet::new();
    for nid in &p.new_order {
        if p.by_new.contains_key(nid) {
            continue;
        }
        let n = pnodes[nid];
        let Some(parent) = n.node.parent else { continue };
        let mut node = (*n).clone();
        let target = if taken.contains(&parent) {
            Some(parent)
        } else {
            node.node.parent = None;
            p.by_new.get(&parent).copied()
        };
        let Some(doc_parent) = target else { continue };
        if !taken.contains(&parent) && doc.is_locked(doc_parent) {
            rep.warnings.push(format!("{} was not added: {} is locked", n.node.name, doc.nodes()[&doc_parent].name));
            continue;
        }
        if taken.contains(&parent) {
            if let Some(list) = added.values_mut().find(|l| l.iter().any(|x| x.id == parent)) {
                list.push(node);
            }
        } else {
            added.entry(Some(doc_parent)).or_default().push(node);
        }
        taken.insert(*nid);
        rep.added += 1;
    }
    let has_matched_below = |id: NodeId| doc.subtree(id).iter().any(|x| p.matched_doc.contains(x));
    let vanished: Vec<NodeId> = doc
        .subtree(top)
        .into_iter()
        .filter(|id| doc.node(*id).and_then(source::source_path) == Some(file.as_str()))
        .filter(|id| !has_matched_below(*id))
        .collect();
    rep.hidden = vanished.iter().filter(|id| !doc.nodes()[*id].metadata.contains_key(source::MISSING)).count();
    let hide: Vec<u64> = vanished.iter().filter(|id| doc.node(**id).is_some_and(|n| n.visible)).map(|id| id.raw()).collect();

    for (d, name) in renames {
        dispatch(st, "scene.rename", json!({"id": d.raw(), "name": name}), outs)?;
    }
    for (d, path) in paths {
        dispatch(st, "scene.set_metadata", json!({"id": d.raw(), "key": source::NODE, "value": path}), outs)?;
    }
    if !returned.is_empty() {
        let ids: Vec<u64> = returned.iter().map(|d| d.raw()).collect();
        dispatch(st, "scene.set_visible", json!({"ids": ids, "visible": true}), outs)?;
        for id in ids {
            dispatch(st, "scene.set_metadata", json!({"id": id, "key": source::MISSING, "value": null}), outs)?;
        }
    }
    for (d, mesh) in swaps {
        replace_mesh(st, d, &mesh, outs)?;
        rep.updated += 1;
    }
    for (parent, nodes) in added {
        let payload = subset(&p.payload, nodes, &reuse);
        exec(st, Command::Import(Import { parent, payload }), outs)?;
    }
    if !hide.is_empty() {
        dispatch(st, "scene.set_visible", json!({"ids": hide, "visible": false}), outs)?;
        for id in &hide {
            dispatch(st, "scene.set_metadata", json!({"id": id, "key": source::MISSING, "value": "true"}), outs)?;
        }
    }
    Ok(())
}

fn abandon(st: &mut State) {
    if let Ok(back) = st.editor.abandon_group() {
        st.note(&back);
    }
}

/// `file.reimport`: re-reads the source files of the given nodes (every imported node when none), as one undo step.
pub(crate) fn reimport(engine: &Engine, st: &mut State, nodes: Option<Vec<NodeId>>) -> Result<Value> {
    let list = tops(st.editor.document(), nodes.as_deref());
    if list.is_empty() {
        return Err(EngineError::state("no imported nodes to re-import (nodes made by an import carry source.path)"));
    }
    let label = "Re-import";
    st.editor.begin_group(label);
    st.note_begin(label);
    let mut outs = Vec::new();
    let mut files: Vec<(String, FileReport)> = Vec::new();
    for top in list {
        let Some(file) = st.editor.document().node(top).and_then(source::source_path).map(str::to_string) else { continue };
        let mut rep = FileReport::default();
        let before = outs.len();
        if let Err(e) = reread(st, top, &mut outs, &mut rep) {
            if outs.len() > before {
                abandon(st);
                return Err(e);
            }
            rep = FileReport { error: Some(e), ..FileReport::default() };
        }
        files.push((file, rep));
    }
    let changed = !outs.is_empty();
    st.editor.end_group()?;
    st.note_end();
    let total = |f: fn(&FileReport) -> usize| files.iter().map(|(_, r)| f(r)).sum::<usize>();
    let files_json: Vec<Value> = files
        .iter()
        .map(|(path, r)| {
            let mut v = json!({"path": path, "matched": r.matched, "added": r.added, "hidden": r.hidden, "updated": r.updated, "warnings": r.warnings});
            if let Some(rp) = &r.report {
                v["report"] = rp.clone();
            }
            if let Some(e) = &r.error {
                v["error"] = json!({"message": e.to_string(), "code": e.code()});
            }
            v
        })
        .collect();
    let created: Vec<u64> = outs.iter().filter(|o| o.name == "scene.import").flat_map(|o| o.created.iter().copied()).collect();
    let mut reply = if changed {
        engine.changed(st, &Outcome { name: "file.reimport".into(), level: ChangeLevel::Full, created, merged: false, command: None }, false)
    } else {
        json!({"ok": true, "change": "none", "revision": st.revision})
    };
    reply["name"] = json!("file.reimport");
    reply["matched"] = json!(total(|r| r.matched));
    reply["added"] = json!(total(|r| r.added));
    reply["hidden"] = json!(total(|r| r.hidden));
    reply["updated"] = json!(total(|r| r.updated));
    reply["files"] = json!(files_json);
    Ok(reply)
}
