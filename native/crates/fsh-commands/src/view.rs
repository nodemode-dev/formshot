use crate::error::{EngineError, Result};
use crate::util::{key_of, num, vec3_json};
use fsh_core::{Aabb, DocKey, NodeId};
use fsh_scene::{Document, RenderSnapshot};
use serde_json::{json, Value};
use std::collections::BTreeSet;

/// Node ids from `args.nodes` (decimal strings or numbers); `None` when absent or empty. Unknown ids are refused.
pub(crate) fn node_list(doc: &Document, args: &Value) -> Result<Option<Vec<NodeId>>> {
    let Some(v) = args.get("nodes") else { return Ok(None) };
    let items: Vec<&Value> = match v {
        Value::Null => return Ok(None),
        Value::Array(a) => a.iter().collect(),
        other => vec![other],
    };
    let mut out = Vec::with_capacity(items.len());
    for item in items {
        let k = key_of(item).ok_or_else(|| EngineError::args("nodes must hold node ids"))?;
        let id = NodeId::from_raw(k);
        if doc.node(id).is_none() {
            return Err(EngineError::Scene { code: "unknown_node", message: format!("no node {k}") });
        }
        out.push(id);
    }
    Ok((!out.is_empty()).then_some(out))
}

/// World bounds of the visible parts under `nodes` (every visible part when `None`).
pub(crate) fn bounds(doc: &Document, snap: &RenderSnapshot, nodes: Option<&[NodeId]>) -> Result<Aabb> {
    let wanted: Option<BTreeSet<NodeId>> = nodes.map(|ns| ns.iter().flat_map(|n| doc.subtree(*n)).collect());
    let b = snap
        .instances
        .iter()
        .filter(|i| wanted.as_ref().is_none_or(|w| w.contains(&i.node)))
        .fold(Aabb::EMPTY, |acc, i| acc.union(&i.bounds));
    if b.is_empty() || !b.min.is_finite() || !b.max.is_finite() {
        return Err(EngineError::state("nothing visible there"));
    }
    Ok(b)
}

/// Radius of the sphere around a box.
pub(crate) fn radius(b: &Aabb) -> f32 {
    (b.diagonal().length() * 0.5).max(1.0e-3)
}

/// `{min, max, center, radius}` of a box.
pub(crate) fn bounds_json(b: &Aabb) -> Value {
    json!({"min": vec3_json(b.min), "max": vec3_json(b.max), "center": vec3_json(b.centroid()), "radius": num(radius(b))})
}
