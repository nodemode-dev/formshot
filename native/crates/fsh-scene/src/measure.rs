//! Measurements: distances, dimensions and angles placed on the model and kept in the document.

pub mod commands;
mod eval;
pub mod schema;

pub use commands::{MeasureAddAngle, MeasureAddDistance, MeasureAddSize, MeasureClear, MeasureRef, MeasureSet};
pub use eval::{evaluate, format_angle, format_length, project, Evaluation, Value as MeasureValue};

use crate::error::{Result, SceneError};
use crate::ser;
use fsh_core::{NodeId, Vec3};
use serde::{Deserialize, Deserializer, Serialize};

/// Digits after the decimal point when neither the measurement nor the document says.
pub const DEFAULT_PRECISION: u8 = 1;
/// Most digits after the decimal point a label shows.
pub const MAX_PRECISION: u8 = 6;
/// Most measurements a document keeps.
pub const MAX_MEASUREMENTS: usize = 512;

/// The document's measurements, in the order the user keeps them.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(try_from = "StoredMeasurements")]
pub struct Measurements {
    /// Ordered measurements.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub list: Vec<Measurement>,
    /// Digits after the decimal point of every label that does not set its own.
    #[serde(skip_serializing_if = "is_default_precision")]
    pub precision: u8,
}

impl Default for Measurements {
    fn default() -> Self {
        Self { list: Vec::new(), precision: DEFAULT_PRECISION }
    }
}

fn is_default_precision(p: &u8) -> bool {
    *p == DEFAULT_PRECISION
}

#[derive(Deserialize)]
#[serde(default)]
struct StoredMeasurements {
    list: Vec<Measurement>,
    precision: u8,
}

impl Default for StoredMeasurements {
    fn default() -> Self {
        Self { list: Vec::new(), precision: DEFAULT_PRECISION }
    }
}

impl TryFrom<StoredMeasurements> for Measurements {
    type Error = SceneError;

    fn try_from(s: StoredMeasurements) -> Result<Self> {
        let m = Measurements { list: s.list, precision: s.precision };
        m.validate()?;
        Ok(m)
    }
}

impl Measurements {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }

    /// Checks every measurement, the precision and that no two share an id.
    pub fn validate(&self) -> Result<()> {
        if self.precision > MAX_PRECISION {
            return Err(SceneError::value("measurements.precision", format!("must be 0 to {MAX_PRECISION}")));
        }
        if self.list.len() > MAX_MEASUREMENTS {
            return Err(SceneError::value("measurements", format!("a document keeps at most {MAX_MEASUREMENTS} measurements")));
        }
        for (i, m) in self.list.iter().enumerate() {
            m.validate()?;
            if self.list[..i].iter().any(|o| o.id == m.id) {
                return Err(SceneError::InvalidDocument(format!("two measurements have the id \"{}\"", m.id)));
            }
        }
        Ok(())
    }

    /// One measurement by id.
    pub fn get(&self, id: &str) -> Option<&Measurement> {
        self.list.iter().find(|m| m.id == id)
    }

    /// Position of a measurement in the list.
    pub fn index_of(&self, id: &str) -> Option<usize> {
        self.list.iter().position(|m| m.id == id)
    }

    /// `prefix` followed by the lowest number no measurement uses.
    pub fn free_id(&self, prefix: &str) -> String {
        (1u64..).map(|n| format!("{prefix}{n}")).find(|id| self.get(id).is_none()).unwrap_or_else(|| prefix.to_string())
    }

    /// Digits after the decimal point of one measurement's label.
    pub fn precision_of(&self, m: &Measurement) -> u8 {
        m.label.precision.unwrap_or(self.precision).min(MAX_PRECISION)
    }
}

fn yes() -> bool {
    true
}

fn is_true(b: &bool) -> bool {
    *b
}

/// One measurement: what it measures, its name, whether it shows and how its label reads.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Measurement {
    /// Short id, unique among the measurements, never changed by renaming.
    pub id: String,
    /// Display name.
    pub name: String,
    /// Shown in the viewport (and in renders that draw measurements).
    #[serde(default = "yes", skip_serializing_if = "is_true")]
    pub visible: bool,
    /// How the label reads.
    #[serde(default, skip_serializing_if = "LabelOptions::is_default")]
    pub label: LabelOptions,
    /// What is measured.
    #[serde(flatten)]
    pub kind: MeasureKind,
}

impl Measurement {
    /// Checks the stored values.
    pub fn validate(&self) -> Result<()> {
        if self.id.trim().is_empty() || self.id.len() > commands::MAX_ID {
            return Err(SceneError::value("measurement.id", format!("must be 1 to {} characters", commands::MAX_ID)));
        }
        if self.name.trim().is_empty() {
            return Err(SceneError::value("measurement.name", "must not be empty"));
        }
        self.label.validate()?;
        self.kind.validate()
    }

    /// Stable name of the kind: distance, size or angle.
    pub fn kind_name(&self) -> &'static str {
        self.kind.name()
    }

    /// Every node the measurement follows.
    pub fn nodes(&self) -> Vec<NodeId> {
        let mut out: Vec<NodeId> = match &self.kind {
            MeasureKind::Distance { a, b, .. } => [a.node, b.node].into_iter().flatten().collect(),
            MeasureKind::Size { nodes, .. } => nodes.clone(),
            MeasureKind::Angle { vertex, a, b } => [vertex.node, a.node, b.node].into_iter().flatten().collect(),
        };
        out.sort();
        out.dedup();
        out
    }
}

/// How a label reads.
#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct LabelOptions {
    /// Digits after the decimal point; the document's precision when absent.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub precision: Option<u8>,
    /// Put the measurement's name before its value.
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub show_name: bool,
    /// Hide the label and keep the lines.
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub hidden: bool,
}

impl LabelOptions {
    /// Field names in schema order.
    pub const FIELDS: [&'static str; 3] = ["precision", "show_name", "hidden"];

    /// True when every option is at its default.
    pub fn is_default(&self) -> bool {
        *self == Self::default()
    }

    fn validate(&self) -> Result<()> {
        if self.precision.is_some_and(|p| p > MAX_PRECISION) {
            return Err(SceneError::value("label.precision", format!("must be 0 to {MAX_PRECISION}")));
        }
        Ok(())
    }
}

/// A point a measurement uses: pinned to a part in the part's own space (so it follows the part), or free in the
/// world when `node` is absent.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Anchor {
    /// The node the point is pinned to.
    #[serde(default, serialize_with = "ser::key_opt::serialize", deserialize_with = "node_opt", skip_serializing_if = "Option::is_none")]
    pub node: Option<NodeId>,
    /// The point: in the node's own space when pinned, else in the world (metres).
    #[serde(with = "ser::vec3")]
    pub point: Vec3,
}

impl Anchor {
    fn validate(&self, what: &str) -> Result<()> {
        if !self.point.is_finite() {
            return Err(SceneError::value(what, "the point must be three finite numbers"));
        }
        Ok(())
    }
}

/// Which part of a distance is measured.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DistanceAxis {
    /// The straight line between the points.
    #[default]
    Direct,
    /// Along the world X axis only.
    X,
    /// Along the world Y (up) axis only.
    Y,
    /// Along the world Z axis only.
    Z,
}

impl DistanceAxis {
    /// Every axis in schema order.
    pub const NAMES: [&'static str; 4] = ["direct", "x", "y", "z"];

    fn is_direct(&self) -> bool {
        *self == DistanceAxis::Direct
    }
}

/// The axes a size box is measured in.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SizeFrame {
    /// World axes: width along X, height along Y (up), depth along Z.
    #[default]
    World,
    /// The first node's own axes (its world rotation), so a turned product reads its own width, height and depth.
    Local,
}

impl SizeFrame {
    /// Every frame in schema order.
    pub const NAMES: [&'static str; 2] = ["world", "local"];

    fn is_world(&self) -> bool {
        *self == SizeFrame::World
    }
}

/// What a measurement measures.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum MeasureKind {
    /// The distance between two points.
    Distance {
        /// First point.
        a: Anchor,
        /// Second point.
        b: Anchor,
        /// Straight, or along one world axis.
        #[serde(default, skip_serializing_if = "DistanceAxis::is_direct")]
        axis: DistanceAxis,
    },
    /// Width, height and depth of the bounds of nodes (groups stand for their parts).
    Size {
        /// The nodes measured together.
        #[serde(serialize_with = "ser::key_vec::serialize", deserialize_with = "node_vec")]
        nodes: Vec<NodeId>,
        /// World axes or the first node's own axes.
        #[serde(default, skip_serializing_if = "SizeFrame::is_world")]
        frame: SizeFrame,
    },
    /// The angle at `vertex` between the lines to `a` and to `b`.
    Angle {
        /// Corner of the angle.
        vertex: Anchor,
        /// End of the first arm.
        a: Anchor,
        /// End of the second arm.
        b: Anchor,
    },
}

impl MeasureKind {
    /// Kinds in schema order.
    pub const NAMES: [&'static str; 3] = ["distance", "size", "angle"];

    /// Stable name.
    pub fn name(&self) -> &'static str {
        match self {
            MeasureKind::Distance { .. } => "distance",
            MeasureKind::Size { .. } => "size",
            MeasureKind::Angle { .. } => "angle",
        }
    }

    fn validate(&self) -> Result<()> {
        match self {
            MeasureKind::Distance { a, b, .. } => {
                a.validate("a")?;
                b.validate("b")
            }
            MeasureKind::Size { nodes, .. } => {
                if nodes.is_empty() {
                    return Err(SceneError::value("nodes", "a size box needs at least one node"));
                }
                Ok(())
            }
            MeasureKind::Angle { vertex, a, b } => {
                vertex.validate("vertex")?;
                a.validate("a")?;
                b.validate("b")
            }
        }
    }
}

#[derive(Deserialize)]
#[serde(untagged)]
enum RawKey {
    Number(u64),
    Text(String),
}

fn key_of(raw: RawKey) -> core::result::Result<NodeId, String> {
    let n = match raw {
        RawKey::Number(n) => n,
        RawKey::Text(s) => s.trim().parse::<u64>().map_err(|_| format!("node id \"{s}\" is not a number"))?,
    };
    if n == 0 {
        return Err("node ids start at 1".into());
    }
    Ok(NodeId(n))
}

/// An optional node id from an integer, a decimal string or null.
pub(crate) fn node_opt<'de, D: Deserializer<'de>>(d: D) -> core::result::Result<Option<NodeId>, D::Error> {
    Option::<RawKey>::deserialize(d)?.map(key_of).transpose().map_err(serde::de::Error::custom)
}

/// Node ids from integers or decimal strings.
pub(crate) fn node_vec<'de, D: Deserializer<'de>>(d: D) -> core::result::Result<Vec<NodeId>, D::Error> {
    Vec::<RawKey>::deserialize(d)?.into_iter().map(key_of).collect::<core::result::Result<_, _>>().map_err(serde::de::Error::custom)
}
