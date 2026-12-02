use crate::document::Document;
use crate::ser;
use fsh_core::{MaterialKey, NodeId};
use serde::{Deserialize, Serialize};

/// What a pick selects.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SelectionLevel {
    /// The picked node.
    #[default]
    Part,
    /// The top-level group holding the picked node.
    Group,
    /// Every part wearing the picked part's material.
    Material,
}

/// How a pick combines with the current selection.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SelectMode {
    /// Replace the selection.
    #[default]
    Replace,
    /// Add to it.
    Add,
    /// Toggle each node.
    Toggle,
    /// Remove from it.
    Remove,
}

/// The one selection shared by viewport, tree and material panel; not part of history.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Selection {
    #[serde(with = "ser::key_vec")]
    nodes: Vec<NodeId>,
    #[serde(with = "ser::key_opt")]
    active: Option<NodeId>,
    level: SelectionLevel,
}

impl Selection {
    /// Empty selection at part level.
    pub fn new() -> Self {
        Self::default()
    }

    /// Selected nodes in selection order.
    pub fn nodes(&self) -> &[NodeId] {
        &self.nodes
    }

    /// Active node (the last one picked).
    pub fn active(&self) -> Option<NodeId> {
        self.active
    }

    /// Pick level.
    pub fn level(&self) -> SelectionLevel {
        self.level
    }

    /// Changes the pick level (the current selection is kept).
    pub fn set_level(&mut self, level: SelectionLevel) {
        self.level = level;
    }

    /// True when the node is selected.
    pub fn contains(&self, id: NodeId) -> bool {
        self.nodes.contains(&id)
    }

    /// True when nothing is selected.
    pub fn is_empty(&self) -> bool {
        self.nodes.is_empty()
    }

    /// Clears the selection.
    pub fn clear(&mut self) {
        self.nodes.clear();
        self.active = None;
    }

    /// Selects nodes as given (unknown ids are ignored).
    pub fn select(&mut self, doc: &Document, ids: &[NodeId], mode: SelectMode) {
        let ids: Vec<NodeId> = ids.iter().copied().filter(|id| doc.node(*id).is_some()).collect();
        if mode == SelectMode::Replace {
            self.nodes.clear();
        }
        for id in &ids {
            let present = self.nodes.contains(id);
            match mode {
                SelectMode::Replace | SelectMode::Add => {
                    if !present {
                        self.nodes.push(*id);
                    }
                }
                SelectMode::Toggle => {
                    if present {
                        self.nodes.retain(|n| n != id);
                    } else {
                        self.nodes.push(*id);
                    }
                }
                SelectMode::Remove => self.nodes.retain(|n| n != id),
            }
        }
        self.active = match self.active {
            Some(a) if self.nodes.contains(&a) && mode == SelectMode::Remove => Some(a),
            _ => ids.iter().rev().find(|id| self.nodes.contains(id)).copied().or_else(|| self.nodes.last().copied()),
        };
    }

    /// Picks one node, expanded by the current level.
    pub fn pick(&mut self, doc: &Document, id: NodeId, mode: SelectMode) {
        let ids = self.expand(doc, id);
        self.select(doc, &ids, mode);
        if ids.contains(&id) && self.nodes.contains(&id) {
            self.active = Some(id);
        }
    }

    /// The nodes a pick on `id` selects at the current level.
    pub fn expand(&self, doc: &Document, id: NodeId) -> Vec<NodeId> {
        if doc.node(id).is_none() {
            return Vec::new();
        }
        match self.level {
            SelectionLevel::Part => vec![id],
            SelectionLevel::Group => vec![doc.ancestors(id).last().copied().unwrap_or(id)],
            SelectionLevel::Material => match doc.node(id).and_then(|n| n.material()) {
                Some(m) => doc.parts_using_material(m),
                None => vec![id],
            },
        }
    }

    /// Materials worn by the selected parts, in key order.
    pub fn materials(&self, doc: &Document) -> Vec<MaterialKey> {
        let mut out: Vec<MaterialKey> = self.nodes.iter().filter_map(|id| doc.node(*id).and_then(|n| n.material())).collect();
        out.sort();
        out.dedup();
        out
    }

    /// Drops ids that no longer exist.
    pub fn prune(&mut self, doc: &Document) {
        self.nodes.retain(|id| doc.node(*id).is_some());
        if self.active.is_some_and(|a| !self.nodes.contains(&a)) {
            self.active = self.nodes.last().copied();
        }
    }
}
