//! Arguments and apply of the cutaway commands (`cutaway.set_enabled`, `cutaway.set_targets`); the command table in
//! command.rs names them. Adding a cutaway is `scene.add_cutaway`, changing any of its settings `scene.set_cutaway`
//! and removing it `scene.remove`.

use crate::command::{editable, ChangeLevel};
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::lighting::commands::LinkOp;
use crate::lighting::lenient_keys;
use crate::node::{Cutaway, NodeKind};
use crate::tx::Tx;
use fsh_core::NodeId;
use serde::{Deserialize, Serialize};

/// `cutaway.set_enabled` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CutawaySetEnabled {
    /// Cutaway nodes.
    #[serde(with = "lenient_keys")]
    pub ids: Vec<NodeId>,
    /// Whether they cut.
    pub enabled: bool,
}

/// `cutaway.set_targets` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CutawaySetTargets {
    /// Cutaway nodes.
    #[serde(with = "lenient_keys")]
    pub ids: Vec<NodeId>,
    /// The change: set (default), add, remove or clear.
    #[serde(default)]
    pub op: LinkOp,
    /// Nodes (groups stand for their descendants).
    #[serde(default, with = "lenient_keys")]
    pub nodes: Vec<NodeId>,
}

fn cutaway_of(doc: &Document, id: NodeId) -> Result<&Cutaway> {
    match &doc.get_node(id)?.kind {
        NodeKind::Cutaway { cutaway } => Ok(cutaway),
        _ => Err(SceneError::WrongKind { node: id, expected: "cutaway" }),
    }
}

/// What changing a cutaway node from `old` to `new` does to the render: nothing when the settings are equal, the
/// node is hidden or the cutaway is off before and after (the snapshot holds neither), else a full restart.
pub(crate) fn cutaway_level(doc: &Document, id: NodeId, old: &Cutaway, new: &Cutaway) -> ChangeLevel {
    if old == new || !doc.is_visible(id) || !(old.enabled || new.enabled) {
        ChangeLevel::None
    } else {
        ChangeLevel::Full
    }
}

fn store(tx: &mut Tx, id: NodeId, old: &Cutaway, new: Cutaway) -> Result<ChangeLevel> {
    if *old == new {
        return Ok(ChangeLevel::None);
    }
    new.validate()?;
    let level = cutaway_level(tx.doc, id, old, &new);
    tx.node_mut(id)?.kind = NodeKind::Cutaway { cutaway: new };
    Ok(level)
}

fn non_empty(ids: &[NodeId]) -> Result<()> {
    if ids.is_empty() {
        return Err(SceneError::InvalidArguments("ids must not be empty".into()));
    }
    Ok(())
}

impl CutawaySetEnabled {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        non_empty(&self.ids)?;
        let mut level = ChangeLevel::None;
        for id in &self.ids {
            editable(tx.doc, *id)?;
            let old = cutaway_of(tx.doc, *id)?.clone();
            let new = Cutaway { enabled: self.enabled, ..old.clone() };
            level = level.max(store(tx, *id, &old, new)?);
        }
        Ok(level)
    }
}

impl CutawaySetTargets {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        non_empty(&self.ids)?;
        if matches!(self.op, LinkOp::Set | LinkOp::Add) {
            for n in &self.nodes {
                tx.doc.get_node(*n)?;
            }
        }
        let mut level = ChangeLevel::None;
        for id in &self.ids {
            editable(tx.doc, *id)?;
            let old = cutaway_of(tx.doc, *id)?.clone();
            let mut new = old.clone();
            let list = &mut new.targets;
            match self.op {
                LinkOp::Set | LinkOp::Clear => list.clear(),
                LinkOp::Remove => list.retain(|n| !self.nodes.contains(n)),
                LinkOp::Add => {}
            }
            if matches!(self.op, LinkOp::Set | LinkOp::Add) {
                for n in &self.nodes {
                    if !list.contains(n) {
                        list.push(*n);
                    }
                }
            }
            level = level.max(store(tx, *id, &old, new)?);
        }
        Ok(level)
    }
}
