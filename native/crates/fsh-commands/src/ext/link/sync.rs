//! `link.sync`: one history group that adds, moves, reshapes, shows and hides the parts of one link.

use super::super::motion::{bake, write, Binding, Lay};
use super::book;
use super::layer::LAYER;
use super::look;
use super::wire::{Policy, SyncRequest, Upsert};
use super::{HIDDEN, LOOKS, MATERIALS, PART_KEY, PART_OF, SOURCE};
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use fsh_core::{DocKey, Mat4, MaterialKey, MeshKey, NodeId};
use fsh_scene::{
    ChangeLevel, Command, Document, Import, ImportMaterial, ImportMesh, ImportNode, ImportPayload, Material, Mesh, MeshAdd, Node, NodeKind,
    Outcome, SetTransform, Trs,
};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;
use std::time::Instant;

/// The link's group: the lowest group node whose `link.source` names the source.
pub(super) fn find_group(doc: &Document, source: &str) -> Option<NodeId> {
    doc.nodes().iter().find(|(_, n)| matches!(n.kind, NodeKind::Group) && n.metadata.get(SOURCE).map(String::as_str) == Some(source)).map(|(id, _)| *id)
}

/// The link's parts by key; when FormShot copied a part (copies keep its metadata), the original, lowest id, holds it.
pub(super) fn parts(doc: &Document, source: &str) -> BTreeMap<String, NodeId> {
    let mut out = BTreeMap::new();
    for (id, n) in doc.nodes() {
        if n.metadata.get(PART_OF).map(String::as_str) == Some(source) {
            if let Some(k) = n.metadata.get(PART_KEY) {
                out.entry(k.clone()).or_insert(*id);
            }
        }
    }
    out
}

#[derive(Default)]
struct Report {
    added: usize,
    moved: usize,
    reshaped: usize,
    reparented: usize,
    hidden: usize,
    shown: usize,
    unchanged: usize,
    unknown_deletes: usize,
    materials_updated: usize,
    materials_kept: usize,
    kept_images: bool,
    keyed: usize,
    animated: usize,
    warnings: Vec<String>,
    created: Vec<u64>,
}

#[derive(Clone, PartialEq)]
enum Parent {
    Top,
    Key(String),
    Keep(NodeId),
}

fn exec(st: &mut State, cmd: Command, outs: &mut Vec<Outcome>) -> Result<Outcome> {
    let out = st.editor.execute(cmd)?;
    st.note(&out);
    outs.push(out.clone());
    Ok(out)
}

fn run(st: &mut State, name: &str, args: Value, outs: &mut Vec<Outcome>) -> Result<Outcome> {
    let out = st.editor.dispatch(name, args)?;
    st.note(&out);
    outs.push(out.clone());
    Ok(out)
}

fn mat(t: &Trs) -> Result<Mat4> {
    Ok(t.to_transform().map_err(EngineError::from)?.m)
}

fn inverse(m: &Mat4, what: &str) -> Result<Mat4> {
    m.inverse().ok_or_else(|| EngineError::state(format!("{what} has a singular placement, so nothing under it can be placed")))
}

fn trs_of(m: &Mat4, key: &str) -> Result<Trs> {
    let t = Trs::from_matrix(m).map_err(|_| EngineError::args(format!("upsert {key:?}: its placement under its parent is singular")))?;
    t.validate().map_err(|e| EngineError::args(format!("upsert {key:?}: {e}")))?;
    Ok(t)
}

fn close(a: &Trs, b: &Trs) -> bool {
    let near = |x: f32, y: f32| (x - y).abs() <= 1.0e-6 * x.abs().max(y.abs()).max(1.0);
    let q = |t: &Trs| {
        let s = if t.rotation.w < 0.0 { -1.0 } else { 1.0 };
        [t.rotation.x * s, t.rotation.y * s, t.rotation.z * s, t.rotation.w * s]
    };
    let (qa, qb) = (q(a), q(b));
    near(a.translation.x, b.translation.x)
        && near(a.translation.y, b.translation.y)
        && near(a.translation.z, b.translation.z)
        && near(a.scale.x, b.scale.x)
        && near(a.scale.y, b.scale.y)
        && near(a.scale.z, b.scale.z)
        && qa.iter().zip(qb.iter()).all(|(x, y)| near(*x, *y))
}

fn same_shape(a: &Mesh, b: &Mesh) -> bool {
    a.positions == b.positions && a.indices == b.indices && a.normals == b.normals && a.uvs == b.uvs && a.colours == b.colours && a.strands == b.strands && a.radii == b.radii
}

/// Upserts in an order where every parent sent in the same sync comes before its children.
fn order(ups: &[Upsert], parent: &[Parent]) -> Vec<usize> {
    let by_key: BTreeMap<&str, usize> = ups.iter().enumerate().map(|(i, u)| (u.key.as_str(), i)).collect();
    let mut done = vec![false; ups.len()];
    let mut out = Vec::with_capacity(ups.len());
    for start in 0..ups.len() {
        let mut chain = Vec::new();
        let mut at = Some(start);
        while let Some(i) = at {
            if done[i] || chain.contains(&i) {
                break;
            }
            chain.push(i);
            at = match &parent[i] {
                Parent::Key(k) => by_key.get(k.as_str()).copied(),
                _ => None,
            };
        }
        for i in chain.into_iter().rev() {
            if !done[i] {
                done[i] = true;
                out.push(i);
            }
        }
    }
    out
}

fn create_group(engine: &Engine, st: &mut State, source: &str, outs: &mut Vec<Outcome>) -> Result<NodeId> {
    let name = book::get(engine, source).map(|l| l.client).filter(|c| !c.is_empty()).map(|c| format!("{c} link")).unwrap_or_else(|| source.to_string());
    let out = run(st, "scene.add_group", json!({"name": name}), outs)?;
    let id = out.created.first().copied().ok_or_else(|| EngineError::state("the link group was not made"))?;
    run(st, "scene.set_metadata", json!({"id": id, "key": SOURCE, "value": source}), outs)?;
    Ok(NodeId::from_raw(id))
}

/// A batch of new objects that land under one existing node, parents before children.
struct Pending {
    parent: NodeId,
    items: Vec<usize>,
}

struct Plan {
    parent: Vec<Parent>,
    local: Vec<Option<Trs>>,
    pending: Vec<Pending>,
    pending_of: BTreeMap<String, usize>,
}

fn plan(doc: &Document, group: NodeId, index: &BTreeMap<String, NodeId>, req: &SyncRequest, rep: &mut Report) -> Result<Plan> {
    let ups = &req.upserts;
    let sent: BTreeSet<&str> = ups.iter().map(|u| u.key.as_str()).collect();
    let key_of: BTreeMap<NodeId, &str> = index.iter().map(|(k, id)| (*id, k.as_str())).collect();
    let mut parent = Vec::with_capacity(ups.len());
    for u in ups {
        let p = match (&u.parent, index.get(&u.key)) {
            (Some(Some(k)), _) if index.contains_key(k) || sent.contains(k.as_str()) => Parent::Key(k.clone()),
            (Some(Some(k)), _) => {
                rep.warnings.push(format!("{:?} names the parent {k:?}, which this link has not sent; it was placed at the top of the link", u.key));
                Parent::Top
            }
            (Some(None), _) | (None, None) => Parent::Top,
            (None, Some(id)) => match doc.node(*id).and_then(|n| n.parent) {
                Some(p) if p == group => Parent::Top,
                Some(p) => key_of.get(&p).map(|k| Parent::Key(k.to_string())).unwrap_or(Parent::Keep(p)),
                None => Parent::Keep(*id),
            },
        };
        parent.push(p);
    }
    let group_inv = doc.world_transform(group).map_err(EngineError::from)?.inv;
    let rel = |id: NodeId| -> Result<Mat4> { Ok(group_inv * doc.world_transform(id).map_err(EngineError::from)?.m) };
    let by_key: BTreeMap<&str, usize> = ups.iter().enumerate().map(|(i, u)| (u.key.as_str(), i)).collect();
    let order = order(ups, &parent);
    let mut placed: Vec<Option<Mat4>> = vec![None; ups.len()];
    let mut local: Vec<Option<Trs>> = vec![None; ups.len()];
    let mut pending: Vec<Pending> = Vec::new();
    let mut pending_of: BTreeMap<String, usize> = BTreeMap::new();
    let mut by_parent: BTreeMap<NodeId, usize> = BTreeMap::new();
    for i in order {
        let u = &ups[i];
        let parent_rel = match &parent[i] {
            Parent::Top => Mat4::IDENTITY,
            Parent::Key(k) => match by_key.get(k.as_str()).and_then(|j| placed[*j]) {
                Some(m) => m,
                None => match index.get(k) {
                    Some(id) => rel(*id)?,
                    None => Mat4::IDENTITY,
                },
            },
            Parent::Keep(id) if Some(*id) == index.get(&u.key).copied() => Mat4::IDENTITY,
            Parent::Keep(id) => rel(*id)?,
        };
        let existing = index.get(&u.key).copied();
        let t = match (&u.matrix, existing) {
            (Some(m), _) => trs_of(&(inverse(&parent_rel, &u.key)? * *m), &u.key)?,
            (None, None) => Trs::IDENTITY,
            (None, Some(id)) => {
                let node = doc.get_node(id).map_err(EngineError::from)?;
                let moved_parent = match &parent[i] {
                    Parent::Top => node.parent != Some(group),
                    Parent::Key(k) => index.get(k).is_none_or(|p| node.parent != Some(*p)),
                    Parent::Keep(_) => false,
                };
                if moved_parent {
                    trs_of(&(inverse(&parent_rel, &u.key)? * rel(id)?), &u.key)?
                } else {
                    node.transform
                }
            }
        };
        placed[i] = Some(parent_rel * mat(&t)?);
        local[i] = Some(t);
        if existing.is_none() {
            let slot = match &parent[i] {
                Parent::Key(k) if !index.contains_key(k) => pending_of.get(k).copied(),
                _ => None,
            };
            let slot = match slot {
                Some(s) => s,
                None => {
                    let doc_parent = match &parent[i] {
                        Parent::Top => group,
                        Parent::Key(k) => index.get(k).copied().unwrap_or(group),
                        Parent::Keep(p) => *p,
                    };
                    *by_parent.entry(doc_parent).or_insert_with(|| {
                        pending.push(Pending { parent: doc_parent, items: Vec::new() });
                        pending.len() - 1
                    })
                }
            };
            pending[slot].items.push(i);
            pending_of.insert(u.key.clone(), slot);
        }
    }
    Ok(Plan { parent, local, pending, pending_of })
}

fn material_of(u: &Upsert) -> Option<(String, Material)> {
    u.material.as_ref().map(|m| {
        let mut made = Material::new(m.name.clone(), m.look.type_id.clone(), m.look.params);
        made.graph = m.look.graph.clone();
        (m.name.clone(), made)
    })
}

/// Writes the looks of the link's materials after the parts are in place: textures of materials made in this sync,
/// and, under the client policy, every material the link wrote last whose sent look changed. A material the person
/// changed since (its signature differs from the one the link stored) is left alone. Answers the stored signatures.
fn write_looks(
    st: &mut State,
    req: &SyncRequest,
    materials: &BTreeMap<String, u64>,
    made_now: &BTreeSet<String>,
    mut looks: BTreeMap<String, String>,
    rep: &mut Report,
    outs: &mut Vec<Outcome>,
) -> Result<BTreeMap<String, String>> {
    let policy = req.policy.unwrap_or_default();
    let mut seen: BTreeSet<&str> = BTreeSet::new();
    let mut kept_images = false;
    for u in &req.upserts {
        let Some(m) = &u.material else { continue };
        if !seen.insert(m.name.as_str()) {
            continue;
        }
        let Some(&raw) = materials.get(&m.name) else { continue };
        let key = MaterialKey::from_raw(raw);
        let fresh = made_now.contains(&m.name);
        if !fresh {
            if policy != Policy::Client {
                continue;
            }
            let now = look::current(st.editor.document(), key);
            if !looks.contains_key(&m.name) || now.as_ref() != looks.get(&m.name) {
                rep.materials_kept += 1;
                continue;
            }
        }
        let (resolved, added) = look::resolve(st, &m.look);
        kept_images |= added;
        if !fresh && look::current(st.editor.document(), key).as_deref() == Some(look::signature(&resolved).as_str()) {
            continue;
        }
        let before = outs.len();
        look::write(st, key, &resolved, outs)?;
        if !fresh && outs.len() > before {
            rep.materials_updated += 1;
        }
        if let Some(sig) = look::current(st.editor.document(), key) {
            looks.insert(m.name.clone(), sig);
        }
    }
    if kept_images {
        rep.kept_images = true;
    }
    Ok(looks)
}

/// Adds one batch of new objects as one `scene.import`, and returns the document id of each.
fn add_batch(
    st: &mut State,
    req: &mut SyncRequest,
    plan: &Plan,
    slot: usize,
    materials: &mut BTreeMap<String, u64>,
    outs: &mut Vec<Outcome>,
) -> Result<Vec<(usize, NodeId)>> {
    let pend = &plan.pending[slot];
    let base = st.editor.document().next_key().max(1);
    let mut payload = ImportPayload::default();
    let mut ids: BTreeMap<String, NodeId> = BTreeMap::new();
    let mut new_mats: BTreeMap<String, MaterialKey> = BTreeMap::new();
    let mut mat_names: Vec<String> = Vec::new();
    let mut next = base;
    let mut fresh = || {
        next += 1;
        next
    };
    for &i in &pend.items {
        let id = NodeId::from_raw(fresh());
        let made = material_of(&req.upserts[i]);
        let u = &mut req.upserts[i];
        ids.insert(u.key.clone(), id);
        let name = u.name.clone().filter(|n| !n.is_empty()).unwrap_or_else(|| u.key.clone());
        let kind = match u.mesh.take() {
            Some(mesh) => {
                let key = MeshKey::from_raw(fresh());
                payload.meshes.push(ImportMesh { key, mesh: Arc::new(mesh) });
                let material = match made {
                    None => None,
                    Some((mname, m)) => match materials.get(&mname) {
                        Some(k) => Some(MaterialKey::from_raw(*k)),
                        None => Some(*new_mats.entry(mname.clone()).or_insert_with(|| {
                            let k = MaterialKey::from_raw(fresh());
                            payload.materials.push(ImportMaterial { key: k, material: m });
                            mat_names.push(mname);
                            k
                        })),
                    },
                };
                NodeKind::Part { mesh: key, material }
            }
            None => NodeKind::Group,
        };
        let mut node = Node::new(name, kind);
        node.transform = plan.local[i].unwrap_or(Trs::IDENTITY);
        node.parent = match &plan.parent[i] {
            Parent::Key(k) if plan.pending_of.get(k) == Some(&slot) => ids.get(k).copied(),
            _ => None,
        };
        for (k, v) in &u.metadata {
            if !v.is_empty() {
                node.metadata.insert(k.clone(), v.clone());
            }
        }
        node.metadata.insert(PART_OF.to_string(), req.source.clone());
        node.metadata.insert(PART_KEY.to_string(), u.key.clone());
        payload.nodes.push(ImportNode { id, node });
    }
    let out = exec(st, Command::Import(Import { parent: Some(pend.parent), payload }), outs)?;
    let Some(Command::Import(done)) = out.command else { return Err(EngineError::state("the import of new link objects did not resolve")) };
    for (name, m) in mat_names.into_iter().zip(done.payload.materials.iter()) {
        materials.insert(name, m.key.raw());
    }
    Ok(pend.items.iter().copied().zip(done.payload.nodes.iter().map(|n| n.id)).collect())
}

fn hide(st: &mut State, ids: &[NodeId], rep: &mut Report, outs: &mut Vec<Outcome>) -> Result<()> {
    let doc = st.editor.document();
    let mut to_hide = Vec::new();
    for id in ids {
        let Some(n) = doc.node(*id) else { continue };
        if n.metadata.contains_key(HIDDEN) {
            continue;
        }
        rep.hidden += 1;
        if n.visible {
            to_hide.push(id.raw());
        }
    }
    if to_hide.is_empty() {
        return Ok(());
    }
    run(st, "scene.set_visible", json!({"ids": to_hide, "visible": false}), outs)?;
    for id in to_hide {
        run(st, "scene.set_metadata", json!({"id": id, "key": HIDDEN, "value": "true"}), outs)?;
    }
    Ok(())
}

fn apply(engine: &Engine, st: &mut State, req: &mut SyncRequest, rep: &mut Report, outs: &mut Vec<Outcome>) -> Result<NodeId> {
    let group = match find_group(st.editor.document(), &req.source) {
        Some(g) => g,
        None => create_group(engine, st, &req.source, outs)?,
    };
    let doc = st.editor.document();
    let index = parts(doc, &req.source);
    let stored: BTreeMap<String, u64> = doc.node(group).and_then(|n| n.metadata.get(MATERIALS)).and_then(|s| serde_json::from_str(s).ok()).unwrap_or_default();
    let mut materials: BTreeMap<String, u64> = stored.iter().filter(|(_, k)| doc.material(MaterialKey::from_raw(**k)).is_some()).map(|(n, k)| (n.clone(), *k)).collect();
    let stored_looks: BTreeMap<String, String> = doc.node(group).and_then(|n| n.metadata.get(LOOKS)).and_then(|s| serde_json::from_str(s).ok()).unwrap_or_default();
    let known: BTreeSet<String> = materials.keys().cloned().collect();
    req.policy = Some(req.policy.or_else(|| book::get(engine, &req.source).map(|l| l.policy)).unwrap_or_default());
    let plan = plan(doc, group, &index, req, rep)?;
    let shaped: BTreeSet<String> = req.upserts.iter().filter(|u| u.mesh.is_some()).map(|u| u.key.clone()).collect();

    let mut made: BTreeMap<usize, NodeId> = BTreeMap::new();
    for slot in 0..plan.pending.len() {
        let parent = plan.pending[slot].parent;
        if st.editor.document().is_locked(parent) {
            let name = st.editor.document().node(parent).map(|n| n.name.clone()).unwrap_or_default();
            rep.warnings.push(format!("{} new objects were not added: {name} is locked in FormShot", plan.pending[slot].items.len()));
            continue;
        }
        for (i, id) in add_batch(st, req, &plan, slot, &mut materials, outs)? {
            made.insert(i, id);
            rep.added += 1;
            rep.created.push(id.raw());
        }
    }
    let slot_of: BTreeMap<String, usize> = req.upserts.iter().enumerate().map(|(i, u)| (u.key.clone(), i)).collect();
    let node_of = |key: &str, made: &BTreeMap<usize, NodeId>| -> Option<NodeId> {
        index.get(key).copied().or_else(|| slot_of.get(key).and_then(|i| made.get(i).copied()))
    };

    let mut show = Vec::new();
    for i in 0..req.upserts.len() {
        let Some(&id) = index.get(&req.upserts[i].key) else { continue };
        let doc = st.editor.document();
        let Some(node) = doc.node(id).cloned() else { continue };
        let key = req.upserts[i].key.clone();
        let locked = doc.is_locked(id);
        let mut touched = false;
        let want_parent = match &plan.parent[i] {
            Parent::Top => Some(group),
            Parent::Key(k) => node_of(k, &made),
            Parent::Keep(p) => Some(*p),
        };
        if let Some(p) = want_parent.filter(|p| node.parent != Some(*p)) {
            if locked {
                rep.warnings.push(format!("{} is locked in FormShot, so it kept its parent", node.name));
            } else if doc.is_same_or_ancestor(id, p) {
                rep.warnings.push(format!("{} cannot go under its own child; it kept its parent", node.name));
            } else {
                run(st, "scene.reparent", json!({"ids": [id.raw()], "parent": p.raw(), "keep_world": false}), outs)?;
                rep.reparented += 1;
                touched = true;
            }
        }
        if let Some(t) = plan.local[i] {
            if !close(&t, &st.editor.document().get_node(id).map_err(EngineError::from)?.transform) {
                if locked {
                    rep.warnings.push(format!("{} is locked in FormShot, so it kept its placement", node.name));
                } else {
                    exec(st, Command::SetTransform(SetTransform { id, transform: t }), outs)?;
                    rep.moved += 1;
                    touched = true;
                }
            }
        }
        if let Some(mesh) = req.upserts[i].mesh.take() {
            match node.kind {
                NodeKind::Part { mesh: current, .. } => {
                    let same = st.editor.document().mesh(current).is_some_and(|m| same_shape(m, &mesh));
                    if same {
                    } else if locked {
                        rep.warnings.push(format!("{} is locked in FormShot, so it kept its shape", node.name));
                    } else {
                        let out = exec(st, Command::MeshAdd(MeshAdd { key: None, mesh: Arc::new(mesh) }), outs)?;
                        let k = out.created.first().copied().ok_or_else(|| EngineError::state("mesh.add made no key"))?;
                        run(st, "scene.set_part_mesh", json!({"id": id.raw(), "mesh": k, "remove_unused": true}), outs)?;
                        rep.reshaped += 1;
                        touched = true;
                    }
                }
                _ => rep.warnings.push(format!("{key:?} arrived without a shape, so FormShot made it a group, which keeps no shape; send it again under a new key to give it one")),
            }
        }
        for (k, v) in &req.upserts[i].metadata {
            let now = node.metadata.get(k);
            let value = if v.is_empty() { None } else { Some(v.as_str()) };
            if now.map(String::as_str) != value {
                run(st, "scene.set_metadata", json!({"id": id.raw(), "key": k, "value": value}), outs)?;
                touched = true;
            }
        }
        if node.metadata.contains_key(HIDDEN) {
            show.push(id.raw());
            touched = true;
        }
        if !touched {
            rep.unchanged += 1;
        }
    }
    if !show.is_empty() {
        rep.shown = show.len();
        run(st, "scene.set_visible", json!({"ids": show, "visible": true}), outs)?;
        for id in show {
            run(st, "scene.set_metadata", json!({"id": id, "key": HIDDEN, "value": null}), outs)?;
        }
    }

    let mut gone: Vec<NodeId> = Vec::new();
    for d in &req.deletes {
        match index.get(d) {
            Some(id) => gone.push(*id),
            None => rep.unknown_deletes += 1,
        }
    }
    if req.complete {
        let sent: BTreeSet<&str> = req.upserts.iter().map(|u| u.key.as_str()).chain(req.deletes.iter().map(String::as_str)).collect();
        let unshaped = |k: &str| k.strip_suffix(LAYER).is_some_and(|body| sent.contains(body) && !shaped.contains(body));
        gone.extend(index.iter().filter(|(k, _)| !sent.contains(k.as_str()) && !unshaped(k)).map(|(_, id)| *id));
    } else {
        let layers = shaped.iter().map(|k| format!("{k}{LAYER}"));
        gone.extend(layers.filter(|k| !req.upserts.iter().any(|u| u.key == *k)).filter_map(|k| index.get(&k).copied()));
    }
    hide(st, &gone, rep, outs)?;

    let made_now: BTreeSet<String> = materials.keys().filter(|k| !known.contains(*k)).cloned().collect();
    let looks = write_looks(st, req, &materials, &made_now, stored_looks.clone(), rep, outs)?;
    if looks != stored_looks {
        let text = serde_json::to_string(&looks).unwrap_or_default();
        run(st, "scene.set_metadata", json!({"id": group.raw(), "key": LOOKS, "value": text}), outs)?;
    }
    if materials != stored {
        let text = serde_json::to_string(&materials).unwrap_or_default();
        run(st, "scene.set_metadata", json!({"id": group.raw(), "key": MATERIALS, "value": text}), outs)?;
    }
    if req.time.is_some() || req.upserts.iter().any(|u| u.motion.is_some()) {
        let ids: Vec<Option<NodeId>> = req.upserts.iter().map(|u| node_of(&u.key, &made)).collect();
        animate(st, req, &plan, &ids, group, rep, outs)?;
    }
    Ok(group)
}

/// Streamed placements keyed at `time`, and objects bound to a joint of a sent clip baked into tracks, with the
/// link's group as the clip's space.
fn animate(st: &mut State, req: &SyncRequest, plan: &Plan, ids: &[Option<NodeId>], group: NodeId, rep: &mut Report, outs: &mut Vec<Outcome>) -> Result<()> {
    if let Some(time) = req.time {
        for (i, u) in req.upserts.iter().enumerate() {
            let (Some(id), Some(t), Some(_)) = (ids[i], plan.local[i], u.matrix) else { continue };
            if u.motion.is_some() {
                continue;
            }
            if st.editor.document().is_locked(id) {
                rep.warnings.push(format!("{:?} is locked in FormShot, so its placement was not keyed", u.key));
                continue;
            }
            let q = t.rotation;
            let fields = [
                ("translation", json!([t.translation.x, t.translation.y, t.translation.z])),
                ("rotation", json!([q.x, q.y, q.z, q.w])),
                ("scale", json!([t.scale.x, t.scale.y, t.scale.z])),
            ];
            for (field, value) in fields {
                let target = json!({"kind": "transform", "node": id.raw(), "field": field});
                run(st, "anim.key", json!({"target": target, "time": time, "value": value, "interpolation": "linear"}), outs)?;
            }
            rep.keyed += 1;
        }
        if rep.keyed > 0 && time > st.editor.document().data().animation.end {
            run(st, "anim.set", json!({"end": time}), outs)?;
        }
    }
    let mut lays: BTreeMap<(String, u32, u32, bool), Vec<Binding>> = BTreeMap::new();
    for (i, u) in req.upserts.iter().enumerate() {
        let (Some(id), Some(m)) = (ids[i], &u.motion) else { continue };
        if st.editor.document().is_locked(id) {
            rep.warnings.push(format!("{:?} is locked in FormShot, so it does not follow its clip", u.key));
            continue;
        }
        lays.entry((m.clip.clone(), m.start.to_bits(), m.cycles, m.in_place)).or_default().push(Binding { node: id, joint: m.joint });
    }
    if lays.is_empty() {
        return Ok(());
    }
    let space = st.editor.document().world_transform(group).map_err(EngineError::from)?.m;
    for ((clip, start, cycles, in_place), binds) in lays {
        let Some(c) = req.clips.get(&clip) else { continue };
        let lay = Lay { start: f32::from_bits(start), cycles, in_place, space };
        let baked = bake(st.editor.document(), c, &binds, &lay)?;
        rep.animated += binds.len();
        write(st, baked, |st, name, a| run(st, name, a, outs).map(|_| ()))?;
    }
    Ok(())
}

/// `link.sync`, checked by `wire::parse_sync` before it comes here.
pub(super) fn sync(engine: &Engine, st: &mut State, mut req: SyncRequest) -> Result<Value> {
    if let Some(last) = book::get(engine, &req.source).and_then(|l| l.last_txn) {
        if req.txn < last {
            return Err(EngineError::Scene {
                code: "stale_txn",
                message: format!("link.sync txn {} is older than txn {last}, the last one applied for {:?}; nothing changed", req.txn, req.source),
            });
        }
    }
    let started = Instant::now();
    let label = if req.label.is_empty() { "Live link".to_string() } else { req.label.clone() };
    st.editor.begin_group(&label);
    st.note_begin(&label);
    let mut outs = Vec::new();
    let mut rep = Report::default();
    let group = match apply(engine, st, &mut req, &mut rep, &mut outs) {
        Ok(g) => {
            st.editor.end_group()?;
            st.note_end();
            g
        }
        Err(e) => {
            if let Ok(back) = st.editor.abandon_group() {
                st.note(&back);
            }
            return Err(e);
        }
    };
    book::update(engine, &req.source, |l| {
        l.last_txn = Some(req.txn);
        l.syncs += 1;
        l.last_sync = Some(Instant::now());
        if let Some(p) = req.policy {
            l.policy = p;
        }
    });
    if rep.kept_images {
        super::super::import::textures::journal_textures(st);
    }
    let policy = book::get(engine, &req.source).map(|l| l.policy).unwrap_or_default();
    let level = outs.iter().map(|o| o.level).max().unwrap_or(ChangeLevel::None);
    let mut reply = if outs.is_empty() {
        json!({"ok": true, "name": "link.sync", "change": "none", "revision": st.revision})
    } else {
        let out = Outcome { name: "link.sync".into(), level, created: rep.created.clone(), merged: false, command: None };
        engine.changed(st, &out, false)
    };
    let doc = st.editor.document();
    let ids: serde_json::Map<String, Value> = parts(doc, &req.source)
        .into_iter()
        .filter(|(k, _)| req.upserts.iter().any(|u| &u.key == k))
        .map(|(k, id)| (k, Value::String(id.raw().to_string())))
        .collect();
    let mut warnings: Vec<Value> = reply.get("warnings").and_then(Value::as_array).cloned().unwrap_or_default();
    warnings.extend(rep.warnings.into_iter().map(Value::String));
    reply["name"] = json!("link.sync");
    reply["source"] = json!(req.source);
    reply["txn"] = json!(req.txn);
    reply["group"] = json!(group.raw().to_string());
    reply["added"] = json!(rep.added);
    reply["moved"] = json!(rep.moved);
    reply["reshaped"] = json!(rep.reshaped);
    reply["reparented"] = json!(rep.reparented);
    reply["shown"] = json!(rep.shown);
    reply["hidden"] = json!(rep.hidden);
    reply["unchanged"] = json!(rep.unchanged);
    reply["unknown_deletes"] = json!(rep.unknown_deletes);
    reply["material_policy"] = json!(policy.name());
    reply["materials_updated"] = json!(rep.materials_updated);
    reply["materials_kept"] = json!(rep.materials_kept);
    reply["keyed"] = json!(rep.keyed);
    reply["animated"] = json!(rep.animated);
    reply["ids"] = Value::Object(ids);
    reply["warnings"] = Value::Array(warnings);
    reply["ms"] = json!(started.elapsed().as_millis() as u64);
    Ok(reply)
}
