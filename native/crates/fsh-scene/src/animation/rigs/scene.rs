//! What rigs read from the scene: centres of bounds, world and parent frames, the product's root nodes.

use fsh_core::{Mat4, NodeId, Transform, Vec3};

use crate::document::{Document, DocumentData};
use crate::lighting::studio::{parts_bounds, product_parts};

/// Runs `f` on the data seen as a `Document`, for the read-only helpers that take one.
pub(super) fn view<R>(d: &mut DocumentData, f: impl FnOnce(&Document) -> R) -> R {
    let doc = Document { d: std::mem::take(d) };
    let r = f(&doc);
    *d = doc.d;
    r
}

/// Centre of the bounds of every visible product part (outside studio groups), or `None` without one.
pub(super) fn product_centre(doc: &Document) -> Option<Vec3> {
    let parts = product_parts(doc, &[]).ok()?;
    let b = parts_bounds(doc, &parts);
    (!b.is_empty()).then(|| b.centroid())
}

/// Centre of the bounds of the visible parts under a node; its world origin when it has none.
pub(crate) fn node_centre(doc: &Document, id: NodeId) -> Option<Vec3> {
    doc.node(id)?;
    let parts = product_parts(doc, &[id]).ok()?;
    let b = parts_bounds(doc, &parts);
    if b.is_empty() {
        Some(world(&doc.d, id).point(Vec3::ZERO))
    } else {
        Some(b.centroid())
    }
}

/// Root nodes holding the visible product parts.
pub(super) fn product_roots(doc: &Document) -> Vec<NodeId> {
    let mut out: Vec<NodeId> = Vec::new();
    for p in product_parts(doc, &[]).unwrap_or_default() {
        let r = doc.ancestors(p).last().copied().unwrap_or(p);
        if !out.contains(&r) {
            out.push(r);
        }
    }
    out
}

/// Local-to-world transform of a node (identity for a missing node; a bad transform counts as identity).
pub(super) fn world(d: &DocumentData, id: NodeId) -> Transform {
    let mut t = Transform::IDENTITY;
    let mut cur = Some(id);
    let mut guard = 0;
    while let Some(c) = cur {
        let Some(n) = d.nodes.get(&c) else { break };
        t = n.transform.to_transform().unwrap_or(Transform::IDENTITY).compose(&t);
        cur = n.parent;
        guard += 1;
        if guard > d.nodes.len() {
            break;
        }
    }
    t
}

/// Transform of a node's parent frame (identity for a root).
pub(super) fn parent_world(d: &DocumentData, id: NodeId) -> Transform {
    match d.nodes.get(&id).and_then(|n| n.parent) {
        Some(p) => world(d, p),
        None => Transform::IDENTITY,
    }
}

/// Determinant of the linear part.
pub(super) fn det3(m: &Mat4) -> f32 {
    let a = &m.m;
    a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0])
        + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0])
}
