//! Measurement commands of the document's command table: arguments, resolve (fills ids and names and turns world
//! points on parts into the parts' own space, so redo and journal replay repeat exactly) and apply.

use super::{node_opt, node_vec, Anchor, DistanceAxis, LabelOptions, MeasureKind, Measurement, Measurements, SizeFrame, MAX_MEASUREMENTS, MAX_PRECISION};
use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::ser;
use crate::tx::Tx;
use fsh_core::{NodeId, Vec3};
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// Longest id a measurement may have.
pub const MAX_ID: usize = 64;

/// Id prefix of distances (`distance1`, ...).
pub const DISTANCE_PREFIX: &str = "distance";
/// Id prefix of size boxes (`size1`, ...).
pub const SIZE_PREFIX: &str = "size";
/// Id prefix of angles (`angle1`, ...).
pub const ANGLE_PREFIX: &str = "angle";

/// The space a point argument is given in.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Space {
    /// World coordinates (what view.pick and measure.pick answer); turned into the node's space when pinned.
    #[default]
    World,
    /// The node's own space.
    Local,
}

/// A point argument: on a node (pinned, following it) or free in the world.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AnchorArg {
    /// Node to pin the point to; a free world point when absent.
    #[serde(default, serialize_with = "ser::key_opt::serialize", deserialize_with = "node_opt", skip_serializing_if = "Option::is_none")]
    pub node: Option<NodeId>,
    /// The point in metres.
    #[serde(with = "ser::vec3")]
    pub point: Vec3,
    /// Space of `point`; world unless given (stored as local once pinned).
    #[serde(default)]
    pub space: Space,
}

impl AnchorArg {
    fn resolve(&mut self, doc: &Document, what: &str) -> Result<()> {
        if !self.point.is_finite() {
            return Err(SceneError::value(what, "the point must be three finite numbers"));
        }
        match (self.node, self.space) {
            (None, Space::Local) => Err(SceneError::value(what, "a point in local space needs its node")),
            (None, Space::World) => Ok(()),
            (Some(id), Space::World) => {
                let t = doc.world_transform(id)?;
                self.point = t.inverse().point(self.point);
                self.space = Space::Local;
                Ok(())
            }
            (Some(id), Space::Local) => doc.get_node(id).map(|_| ()),
        }
    }

    fn anchor(&self, what: &str) -> Result<Anchor> {
        if self.node.is_some() && self.space != Space::Local {
            return Err(SceneError::value(what, "the point was not resolved"));
        }
        Ok(Anchor { node: self.node, point: self.point })
    }
}

/// `measure.add_distance` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeasureAddDistance {
    /// Id; the lowest free `distance<n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name; `Distance <n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// First point.
    pub a: AnchorArg,
    /// Second point.
    pub b: AnchorArg,
    /// Straight, or along one world axis.
    #[serde(default)]
    pub axis: DistanceAxis,
    /// Shown (default true).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub visible: Option<bool>,
    /// Label options.
    #[serde(default, skip_serializing_if = "LabelOptions::is_default")]
    pub label: LabelOptions,
    /// Position in the list; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

/// `measure.add_size` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeasureAddSize {
    /// Id; the lowest free `size<n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name; `Size <n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// Nodes measured together (groups stand for their parts).
    #[serde(serialize_with = "ser::key_vec::serialize", deserialize_with = "node_vec")]
    pub nodes: Vec<NodeId>,
    /// World axes or the first node's own axes.
    #[serde(default)]
    pub frame: SizeFrame,
    /// Shown (default true).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub visible: Option<bool>,
    /// Label options.
    #[serde(default, skip_serializing_if = "LabelOptions::is_default")]
    pub label: LabelOptions,
    /// Position in the list; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

/// `measure.add_angle` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeasureAddAngle {
    /// Id; the lowest free `angle<n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// Name; `Angle <n>` when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// Corner of the angle.
    pub vertex: AnchorArg,
    /// End of the first arm.
    pub a: AnchorArg,
    /// End of the second arm.
    pub b: AnchorArg,
    /// Shown (default true).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub visible: Option<bool>,
    /// Label options.
    #[serde(default, skip_serializing_if = "LabelOptions::is_default")]
    pub label: LabelOptions,
    /// Position in the list; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

/// `measure.set` arguments: change one measurement (with `id`), or the document's label precision (without).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeasureSet {
    /// Measurement; absent to change the document's precision.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub id: Option<String>,
    /// New name.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// Show or hide.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub visible: Option<bool>,
    /// Label options to change (stored in history as the full set).
    #[serde(default, skip_serializing_if = "Value::is_null")]
    pub label: Value,
    /// New first point (distance, angle).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub a: Option<AnchorArg>,
    /// New second point (distance, angle).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub b: Option<AnchorArg>,
    /// New corner (angle).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub vertex: Option<AnchorArg>,
    /// New axis (distance).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub axis: Option<DistanceAxis>,
    /// New nodes (size).
    #[serde(default, skip_serializing_if = "Option::is_none", serialize_with = "nodes_opt_ser", deserialize_with = "nodes_opt_de")]
    pub nodes: Option<Vec<NodeId>>,
    /// New frame (size).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub frame: Option<SizeFrame>,
    /// The document's digits after the decimal point (without `id`).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub precision: Option<u8>,
    /// The changed measurement, filled when the command is resolved.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub measurement: Option<Box<Measurement>>,
}

fn nodes_opt_ser<S: serde::Serializer>(v: &Option<Vec<NodeId>>, s: S) -> core::result::Result<S::Ok, S::Error> {
    v.as_ref().map(|n| n.iter().map(|k| k.raw()).collect::<Vec<_>>()).serialize(s)
}

fn nodes_opt_de<'de, D: serde::Deserializer<'de>>(d: D) -> core::result::Result<Option<Vec<NodeId>>, D::Error> {
    node_vec(d).map(Some)
}

/// Arguments naming one measurement.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeasureRef {
    /// Measurement.
    pub id: String,
}

/// `measure.clear` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeasureClear {
    /// Keep the document's precision (default true; false resets it too).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub keep_precision: Option<bool>,
}

fn list(doc: &Document) -> &Measurements {
    &doc.data().measurements
}

fn unknown(id: &str) -> SceneError {
    SceneError::value("id", format!("no measurement has the id \"{id}\""))
}

fn check_new_id(doc: &Document, id: &str) -> Result<()> {
    if id.trim().is_empty() || id.len() > MAX_ID || id.chars().any(char::is_control) {
        return Err(SceneError::value("id", format!("a measurement id is 1 to {MAX_ID} characters without control characters")));
    }
    if list(doc).get(id).is_some() {
        return Err(SceneError::value("id", format!("a measurement already has the id \"{id}\"")));
    }
    if list(doc).list.len() >= MAX_MEASUREMENTS {
        return Err(SceneError::value("id", format!("a document keeps at most {MAX_MEASUREMENTS} measurements")));
    }
    Ok(())
}

fn clean_name(name: &str) -> Result<String> {
    let n = name.trim();
    if n.is_empty() {
        return Err(SceneError::value("name", "must not be empty"));
    }
    Ok(n.to_string())
}

fn new_id_and_name(doc: &Document, id: &mut Option<String>, name: &mut Option<String>, prefix: &str, word: &str) -> Result<()> {
    let chosen = match id.take() {
        Some(i) => {
            check_new_id(doc, &i)?;
            i
        }
        None => {
            let i = list(doc).free_id(prefix);
            check_new_id(doc, &i)?;
            i
        }
    };
    let n = match name.take() {
        Some(n) => clean_name(&n)?,
        None => {
            let number = chosen.strip_prefix(prefix).filter(|s| s.chars().all(|c| c.is_ascii_digit()) && !s.is_empty());
            match number {
                Some(n) => format!("{word} {n}"),
                None => format!("{word} {}", list(doc).list.iter().filter(|m| m.id.starts_with(prefix)).count() + 1),
            }
        }
    };
    *id = Some(chosen);
    *name = Some(n);
    Ok(())
}

fn check_nodes(doc: &Document, nodes: &[NodeId]) -> Result<Vec<NodeId>> {
    if nodes.is_empty() {
        return Err(SceneError::value("nodes", "a size box needs at least one node"));
    }
    let mut out = Vec::with_capacity(nodes.len());
    for n in nodes {
        doc.get_node(*n)?;
        if !out.contains(n) {
            out.push(*n);
        }
    }
    Ok(out)
}

fn insert(tx: &mut Tx, index: Option<usize>, m: Measurement) -> Result<ChangeLevel> {
    m.validate()?;
    check_new_id(tx.doc, &m.id)?;
    let l = &mut tx.measurements_mut().list;
    let at = index.unwrap_or(l.len()).min(l.len());
    l.insert(at, m);
    Ok(ChangeLevel::None)
}

fn made(id: &Option<String>, name: &Option<String>, visible: Option<bool>, label: LabelOptions, kind: MeasureKind) -> Result<Measurement> {
    let (Some(id), Some(name)) = (id.clone(), name.clone()) else { return Err(crate::command::unresolved()) };
    Ok(Measurement { id, name, visible: visible.unwrap_or(true), label, kind })
}

impl MeasureAddDistance {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        new_id_and_name(doc, &mut self.id, &mut self.name, DISTANCE_PREFIX, "Distance")?;
        self.a.resolve(doc, "a")?;
        self.b.resolve(doc, "b")?;
        self.label.validate()?;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let kind = MeasureKind::Distance { a: self.a.anchor("a")?, b: self.b.anchor("b")?, axis: self.axis };
        insert(tx, self.index, made(&self.id, &self.name, self.visible, self.label, kind)?)
    }
}

impl MeasureAddSize {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        new_id_and_name(doc, &mut self.id, &mut self.name, SIZE_PREFIX, "Size")?;
        self.nodes = check_nodes(doc, &self.nodes)?;
        self.label.validate()?;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let kind = MeasureKind::Size { nodes: check_nodes(tx.doc, &self.nodes)?, frame: self.frame };
        insert(tx, self.index, made(&self.id, &self.name, self.visible, self.label, kind)?)
    }
}

impl MeasureAddAngle {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        new_id_and_name(doc, &mut self.id, &mut self.name, ANGLE_PREFIX, "Angle")?;
        self.vertex.resolve(doc, "vertex")?;
        self.a.resolve(doc, "a")?;
        self.b.resolve(doc, "b")?;
        self.label.validate()?;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let kind = MeasureKind::Angle { vertex: self.vertex.anchor("vertex")?, a: self.a.anchor("a")?, b: self.b.anchor("b")? };
        insert(tx, self.index, made(&self.id, &self.name, self.visible, self.label, kind)?)
    }
}

fn wrong(field: &str, kind: &str) -> SceneError {
    SceneError::value(field, format!("a {kind} measurement has no {field}"))
}

impl MeasureSet {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let Some(id) = self.id.clone() else {
            let p = self.precision.ok_or_else(|| SceneError::InvalidArguments("measure.set needs id (a measurement) or precision (the document's)".into()))?;
            if p > MAX_PRECISION {
                return Err(SceneError::value("precision", format!("must be 0 to {MAX_PRECISION}")));
            }
            let other = self.name.is_some() || self.visible.is_some() || !self.label.is_null() || self.a.is_some() || self.b.is_some();
            if other || self.vertex.is_some() || self.axis.is_some() || self.nodes.is_some() || self.frame.is_some() {
                return Err(SceneError::InvalidArguments("measure.set without id only changes precision".into()));
            }
            return Ok(());
        };
        if self.precision.is_some() {
            return Err(SceneError::InvalidArguments("precision without id is the document's; a measurement's own precision is label.precision".into()));
        }
        let mut m = list(doc).get(&id).cloned().ok_or_else(|| unknown(&id))?;
        if let Some(n) = &self.name {
            m.name = clean_name(n)?;
        }
        if let Some(v) = self.visible {
            m.visible = v;
        }
        if !self.label.is_null() {
            m.label = crate::command::patched(&m.label, &self.label).map_err(|e| SceneError::value("label", e.to_string()))?;
        }
        let kind_name = m.kind.name();
        for (arg, field) in [(&mut self.a, "a"), (&mut self.b, "b"), (&mut self.vertex, "vertex")] {
            if let Some(a) = arg {
                a.resolve(doc, field)?;
            }
        }
        match &mut m.kind {
            MeasureKind::Distance { a, b, axis } => {
                if self.vertex.is_some() {
                    return Err(wrong("vertex", kind_name));
                }
                if self.nodes.is_some() || self.frame.is_some() {
                    return Err(wrong(if self.nodes.is_some() { "nodes" } else { "frame" }, kind_name));
                }
                if let Some(x) = &self.a {
                    *a = x.anchor("a")?;
                }
                if let Some(x) = &self.b {
                    *b = x.anchor("b")?;
                }
                if let Some(x) = self.axis {
                    *axis = x;
                }
            }
            MeasureKind::Angle { vertex, a, b } => {
                if self.axis.is_some() || self.nodes.is_some() || self.frame.is_some() {
                    return Err(wrong(if self.axis.is_some() { "axis" } else if self.nodes.is_some() { "nodes" } else { "frame" }, kind_name));
                }
                if let Some(x) = &self.vertex {
                    *vertex = x.anchor("vertex")?;
                }
                if let Some(x) = &self.a {
                    *a = x.anchor("a")?;
                }
                if let Some(x) = &self.b {
                    *b = x.anchor("b")?;
                }
            }
            MeasureKind::Size { nodes, frame } => {
                if self.a.is_some() || self.b.is_some() || self.vertex.is_some() || self.axis.is_some() {
                    return Err(wrong(if self.axis.is_some() { "axis" } else { "point" }, kind_name));
                }
                if let Some(n) = &self.nodes {
                    *nodes = check_nodes(doc, n)?;
                }
                if let Some(f) = self.frame {
                    *frame = f;
                }
            }
        }
        m.validate()?;
        self.measurement = Some(Box::new(m));
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        match &self.id {
            None => {
                let p = self.precision.ok_or_else(crate::command::unresolved)?.min(MAX_PRECISION);
                tx.measurements_mut().precision = p;
            }
            Some(id) => {
                let m = self.measurement.as_deref().ok_or_else(crate::command::unresolved)?;
                if m.id != *id {
                    return Err(SceneError::value("measurement.id", "the changed measurement must keep its id"));
                }
                m.validate()?;
                let at = list(tx.doc).index_of(id).ok_or_else(|| unknown(id))?;
                tx.measurements_mut().list[at] = m.clone();
            }
        }
        Ok(ChangeLevel::None)
    }
}

/// `measure.remove`.
pub(crate) fn apply_remove(tx: &mut Tx, a: &MeasureRef) -> Result<ChangeLevel> {
    let at = list(tx.doc).index_of(&a.id).ok_or_else(|| unknown(&a.id))?;
    tx.measurements_mut().list.remove(at);
    Ok(ChangeLevel::None)
}

/// `measure.clear`.
pub(crate) fn apply_clear(tx: &mut Tx, a: &MeasureClear) -> Result<ChangeLevel> {
    let keep = a.keep_precision.unwrap_or(true);
    let cur = list(tx.doc);
    if cur.list.is_empty() && (keep || cur.precision == super::DEFAULT_PRECISION) {
        return Ok(ChangeLevel::None);
    }
    let m = tx.measurements_mut();
    m.list.clear();
    if !keep {
        m.precision = super::DEFAULT_PRECISION;
    }
    Ok(ChangeLevel::None)
}

/// Names of the commands that make a measurement and answer its id.
pub const MAKES: [&str; 3] = ["measure.add_distance", "measure.add_size", "measure.add_angle"];