//! What the other blocks of a document keep about nodes when nodes are removed, so the same undo step leaves no
//! reference to a node that is gone. Each block is touched (and so recorded for undo) only when it names one.

use crate::animation::rigs::{LookAt, Rig};
use crate::configurator::Action;
use crate::document::Document;
use crate::error::Result;
use crate::measure::{Anchor, MeasureKind};
use crate::node::NodeKind;
use crate::tx::Tx;
use crate::variants::PartMaterial;
use fsh_core::{MaterialKey, NodeId};
use std::collections::{BTreeMap, BTreeSet};

/// The nodes `tops` and everything under them.
pub(super) fn subtrees(doc: &Document, tops: &[NodeId]) -> BTreeSet<NodeId> {
    tops.iter().flat_map(|t| doc.subtree(*t)).collect()
}

/// Drops every reference to `gone`. Runs before the nodes are taken out: pinned points need their world place.
pub(super) fn forget_nodes(tx: &mut Tx, gone: &BTreeSet<NodeId>) -> Result<()> {
    forget_cut_targets(tx, gone)?;
    forget_in_variants(tx, gone);
    forget_in_shots(tx, gone);
    forget_in_animation(tx, gone);
    forget_in_measurements(tx, gone)?;
    forget_in_configurator(tx, gone);
    Ok(())
}

fn cuts_naming(doc: &Document, nodes: &BTreeSet<NodeId>, skip: &BTreeSet<NodeId>) -> Vec<NodeId> {
    doc.data()
        .nodes
        .iter()
        .filter(|(id, n)| {
            !skip.contains(id) && matches!(&n.kind, NodeKind::Cutaway { cutaway } if cutaway.targets.iter().any(|t| nodes.contains(t)))
        })
        .map(|(id, _)| *id)
        .collect()
}

fn forget_cut_targets(tx: &mut Tx, gone: &BTreeSet<NodeId>) -> Result<()> {
    for id in cuts_naming(tx.doc, gone, gone) {
        if let NodeKind::Cutaway { cutaway } = &mut tx.node_mut(id)?.kind {
            cutaway.targets.retain(|t| !gone.contains(t));
            if cutaway.targets.is_empty() {
                cutaway.enabled = false;
            }
        }
    }
    Ok(())
}

fn forget_in_variants(tx: &mut Tx, gone: &BTreeSet<NodeId>) {
    let v = &tx.doc.data().variants;
    let named = v.sets.iter().any(|s| {
        s.parts.iter().any(|p| gone.contains(p)) || s.variants.iter().flat_map(|x| &x.materials).any(|pm| gone.contains(&pm.part))
    }) || v.model_sets.iter().any(|m| m.nodes.iter().any(|n| gone.contains(n)));
    if !named {
        return;
    }
    let v = tx.variants_mut();
    for s in &mut v.sets {
        s.parts.retain(|p| !gone.contains(p));
        for x in &mut s.variants {
            x.materials.retain(|pm| !gone.contains(&pm.part));
        }
    }
    for m in &mut v.model_sets {
        m.nodes.retain(|n| !gone.contains(n));
    }
}

fn forget_in_shots(tx: &mut Tx, gone: &BTreeSet<NodeId>) {
    let named = tx.doc.data().shots.list.iter().any(|s| s.lights.keys().chain(s.visibility.keys()).any(|n| gone.contains(n)));
    if !named {
        return;
    }
    for s in &mut tx.shots_mut().list {
        s.lights.retain(|n, _| !gone.contains(n));
        s.visibility.retain(|n, _| !gone.contains(n));
    }
}

fn forget_in_animation(tx: &mut Tx, gone: &BTreeSet<NodeId>) {
    let a = &tx.doc.data().animation;
    let track_named = a.tracks.iter().any(|t| t.target.node().is_some_and(|n| gone.contains(&n)));
    let mut looks = Vec::new();
    let mut turns = false;
    for (i, r) in a.rigs.iter().enumerate() {
        match r {
            Rig::Turntable(t) if t.node.is_some_and(|n| gone.contains(&n)) => turns = true,
            Rig::CameraPath(p) => {
                if let Some(LookAt::Node(n)) = p.look_at {
                    if gone.contains(&n) {
                        let centre = crate::animation::rigs::scene::node_centre(tx.doc, n);
                        looks.push((i, centre.map(|c| LookAt::Point([c.x, c.y, c.z]))));
                    }
                }
            }
            _ => {}
        }
    }
    if !track_named && !turns && looks.is_empty() {
        return;
    }
    let a = tx.animation_mut();
    a.tracks.retain(|t| !t.target.node().is_some_and(|n| gone.contains(&n)));
    for (i, look) in looks {
        if let Some(Rig::CameraPath(p)) = a.rigs.get_mut(i) {
            p.look_at = look;
        }
    }
    a.rigs.retain(|r| !matches!(r, Rig::Turntable(t) if t.node.is_some_and(|n| gone.contains(&n))));
}

fn freeze(doc: &Document, gone: &BTreeSet<NodeId>, a: &mut Anchor) -> Result<()> {
    if let Some(n) = a.node.filter(|n| gone.contains(n)) {
        a.point = doc.world_transform(n)?.point(a.point);
        a.node = None;
    }
    Ok(())
}

fn forget_in_measurements(tx: &mut Tx, gone: &BTreeSet<NodeId>) -> Result<()> {
    let named = tx.doc.data().measurements.list.iter().any(|m| m.nodes().iter().any(|n| gone.contains(n)));
    if !named {
        return Ok(());
    }
    let mut list = tx.doc.data().measurements.list.clone();
    for m in &mut list {
        match &mut m.kind {
            MeasureKind::Distance { a, b, .. } => {
                freeze(tx.doc, gone, a)?;
                freeze(tx.doc, gone, b)?;
            }
            MeasureKind::Angle { vertex, a, b } => {
                freeze(tx.doc, gone, vertex)?;
                freeze(tx.doc, gone, a)?;
                freeze(tx.doc, gone, b)?;
            }
            MeasureKind::Size { nodes, .. } => nodes.retain(|n| !gone.contains(n)),
        }
    }
    list.retain(|m| !matches!(&m.kind, MeasureKind::Size { nodes, .. } if nodes.is_empty()));
    tx.measurements_mut().list = list;
    Ok(())
}

fn action_nodes(a: &mut Action) -> Option<&mut Vec<NodeId>> {
    match a {
        Action::Show { nodes } | Action::Hide { nodes } | Action::Material { nodes, .. } => Some(nodes),
        _ => None,
    }
}

/// What still puts `key` on parts besides the parts themselves: the first variant or configurator choice, named
/// for a message.
pub(super) fn material_user(doc: &Document, key: MaterialKey) -> Option<String> {
    let d = doc.data();
    if d.variants.uses_material(key) {
        for s in &d.variants.sets {
            if let Some(v) = s.variants.iter().find(|v| v.materials.iter().any(|pm| pm.material == Some(key))) {
                return Some(format!("variant {:?} of the variant set {:?}", v.name, s.name));
            }
        }
    }
    for o in &d.configurator.options {
        for c in &o.choices {
            if c.actions.iter().any(|a| matches!(a, Action::Material { material: Some(m), .. } if *m == key)) {
                return Some(format!("choice {:?} of the configurator option {:?}", c.name, o.name));
            }
        }
    }
    None
}

fn rig_camera(r: &mut Rig) -> Option<&mut usize> {
    match r {
        Rig::Orbit(o) => Some(&mut o.camera),
        Rig::CameraPath(p) => Some(&mut p.camera),
        Rig::Turntable(_) => None,
    }
}

/// Moves camera indices held by rigs and keyed tracks after the camera list changed: `to` gives each old index its
/// new one, or `None` for a removed camera, whose rigs and tracks go.
pub(super) fn renumber_cameras(tx: &mut Tx, to: impl Fn(usize) -> Option<usize>) {
    let a = &tx.doc.data().animation;
    let moves = a.rigs.iter().filter_map(|r| match r {
        Rig::Orbit(o) => Some(o.camera),
        Rig::CameraPath(p) => Some(p.camera),
        Rig::Turntable(_) => None,
    });
    let keyed = a.tracks.iter().filter_map(|t| match t.target {
        crate::animation::Target::Camera { camera, .. } => Some(camera),
        _ => None,
    });
    if moves.chain(keyed).all(|c| to(c) == Some(c)) {
        return;
    }
    let a = tx.animation_mut();
    a.rigs.retain_mut(|r| match rig_camera(r) {
        Some(c) => to(*c).map(|n| *c = n).is_some(),
        None => true,
    });
    a.tracks.retain_mut(|t| match &mut t.target {
        crate::animation::Target::Camera { camera, .. } => to(*camera).map(|n| *camera = n).is_some(),
        _ => true,
    });
}

fn with_copies(list: &mut Vec<NodeId>, copies: &BTreeMap<NodeId, NodeId>) {
    let add: Vec<NodeId> = list.iter().filter_map(|n| copies.get(n).copied()).filter(|c| !list.contains(c)).collect();
    list.extend(add);
}

/// Treats each copy (`copies`: original to copy, the copies already in the document) as its original is treated:
/// cutaways that cut an original also cut its copy, unless the cutaway was copied too: its copy cuts the copies of
/// the targets copied with it instead (and the original keeps cutting the originals), and variant sets, variants, model sets, shots and configurator actions that name an original name its
/// copy too. Measurements and rigs stay on the originals.
pub(super) fn copy_references(tx: &mut Tx, copies: &BTreeMap<NodeId, NodeId>) -> Result<()> {
    let originals: BTreeSet<NodeId> = copies.keys().copied().collect();
    let new: BTreeSet<NodeId> = copies.values().copied().collect();
    for id in cuts_naming(tx.doc, &originals, &originals) {
        let copied_cut = new.contains(&id);
        if let NodeKind::Cutaway { cutaway } = &mut tx.node_mut(id)?.kind {
            if copied_cut {
                for t in &mut cutaway.targets {
                    *t = copies.get(t).copied().unwrap_or(*t);
                }
            } else {
                with_copies(&mut cutaway.targets, copies);
            }
        }
    }
    copy_in_variants(tx, copies);
    copy_in_shots(tx, copies);
    copy_in_configurator(tx, copies);
    Ok(())
}

fn copy_in_variants(tx: &mut Tx, copies: &BTreeMap<NodeId, NodeId>) {
    let v = &tx.doc.data().variants;
    let named = v.sets.iter().any(|s| {
        s.parts.iter().any(|p| copies.contains_key(p)) || s.variants.iter().flat_map(|x| &x.materials).any(|pm| copies.contains_key(&pm.part))
    }) || v.model_sets.iter().any(|m| m.nodes.iter().any(|n| copies.contains_key(n)));
    if !named {
        return;
    }
    let v = tx.variants_mut();
    for s in &mut v.sets {
        with_copies(&mut s.parts, copies);
        for x in &mut s.variants {
            let add: Vec<PartMaterial> =
                x.materials.iter().filter_map(|pm| copies.get(&pm.part).map(|c| PartMaterial { part: *c, material: pm.material })).collect();
            x.materials.extend(add);
            x.materials.sort_by_key(|pm| pm.part);
            x.materials.dedup_by_key(|pm| pm.part);
        }
    }
    for m in &mut v.model_sets {
        with_copies(&mut m.nodes, copies);
    }
}

fn copy_in_shots(tx: &mut Tx, copies: &BTreeMap<NodeId, NodeId>) {
    let named = tx.doc.data().shots.list.iter().any(|s| s.lights.keys().chain(s.visibility.keys()).any(|n| copies.contains_key(n)));
    if !named {
        return;
    }
    for s in &mut tx.shots_mut().list {
        for (o, c) in copies {
            if let Some(l) = s.lights.get(o).copied() {
                s.lights.insert(*c, l);
            }
            if let Some(v) = s.visibility.get(o).copied() {
                s.visibility.insert(*c, v);
            }
        }
    }
}

fn copy_in_configurator(tx: &mut Tx, copies: &BTreeMap<NodeId, NodeId>) {
    let named = tx.doc.data().configurator.options.iter().flat_map(|o| &o.choices).flat_map(|c| &c.actions).any(|a| match a {
        Action::Show { nodes } | Action::Hide { nodes } | Action::Material { nodes, .. } => nodes.iter().any(|n| copies.contains_key(n)),
        _ => false,
    });
    if !named {
        return;
    }
    for c in tx.configurator_mut().options.iter_mut().flat_map(|o| &mut o.choices) {
        for a in &mut c.actions {
            if let Some(nodes) = action_nodes(a) {
                with_copies(nodes, copies);
            }
        }
    }
}

fn forget_in_configurator(tx: &mut Tx, gone: &BTreeSet<NodeId>) {
    let named = tx.doc.data().configurator.options.iter().flat_map(|o| &o.choices).flat_map(|c| &c.actions).any(|a| match a {
        Action::Show { nodes } | Action::Hide { nodes } | Action::Material { nodes, .. } => nodes.iter().any(|n| gone.contains(n)),
        _ => false,
    });
    if !named {
        return;
    }
    for c in tx.configurator_mut().options.iter_mut().flat_map(|o| &mut o.choices) {
        for a in &mut c.actions {
            if let Some(nodes) = action_nodes(a) {
                nodes.retain(|n| !gone.contains(n));
            }
        }
        c.actions.retain_mut(|a| action_nodes(a).is_none_or(|n| !n.is_empty()));
    }
}
