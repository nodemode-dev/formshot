use crate::error::{Result, SceneError};
use crate::material::TextureRef;
use crate::ser;
use crate::slots::{validate_projection, MapProjection, MaterialInput, UvTransform};
use fsh_core::TextureKey;
use fsh_materials::{ColourSpace, Filter, ProcKind, Wrap};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet};

/// Most nodes a graph may hold.
pub const MAX_GRAPH_NODES: usize = 256;
/// Most stops a colour ramp may hold.
pub const MAX_RAMP_STOPS: usize = 16;

/// Value type of a socket.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SocketType {
    /// One number.
    Float,
    /// ACEScg colour.
    Colour,
    /// Position or texture coordinate.
    Vector,
    /// Unit world normal.
    Normal,
}

impl SocketType {
    /// True when a value of type `self` may feed an input of type `to` (Cycles-style implicit conversions).
    pub fn converts_to(self, to: SocketType) -> bool {
        use SocketType::*;
        match (self, to) {
            (a, b) if a == b => true,
            (Normal, Vector) | (Vector, Normal) => true,
            (Normal, _) | (_, Normal) => false,
            _ => true,
        }
    }
}

/// One socket of a node kind.
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
pub struct SocketSpec {
    /// Socket name.
    pub name: &'static str,
    /// Value type.
    pub ty: SocketType,
    /// Value when unlinked (floats use x).
    pub default: [f32; 3],
}

/// One setting of a node kind (not a socket).
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
pub struct SettingSpec {
    /// Field name in the node JSON.
    pub name: &'static str,
    /// "enum", "u32", "bool", "texture", "projection", "transform", "colour_space", "wrap", "filter", "rgba", "stops", "value".
    pub kind: &'static str,
    /// Allowed values of an enum.
    pub values: &'static [&'static str],
}

/// A node kind: its sockets and settings.
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
pub struct GraphKind {
    /// Kind id (the node's `kind`).
    pub id: &'static str,
    /// English label.
    pub label: &'static str,
    /// Input sockets in order.
    pub inputs: &'static [SocketSpec],
    /// Output sockets in order.
    pub outputs: &'static [SocketSpec],
    /// Settings.
    pub settings: &'static [SettingSpec],
    /// Procedural evaluated by `fsh_materials::procedural`, if any.
    #[serde(skip)]
    pub procedural: Option<ProcKind>,
}

const fn s(name: &'static str, ty: SocketType, d: f32) -> SocketSpec {
    SocketSpec { name, ty, default: [d, d, d] }
}

const fn c(name: &'static str, r: f32, g: f32, b: f32) -> SocketSpec {
    SocketSpec { name, ty: SocketType::Colour, default: [r, g, b] }
}

const fn e(name: &'static str, values: &'static [&'static str]) -> SettingSpec {
    SettingSpec { name, kind: "enum", values }
}

const fn k(name: &'static str, kind: &'static str) -> SettingSpec {
    SettingSpec { name, kind, values: &[] }
}

use SocketType::{Float as F, Normal as N, Vector as V};

const VEC: SocketSpec = s("vector", V, 0.0);
const SEED: SettingSpec = k("seed", "u32");
const VALUE: SocketSpec = s("value", F, 0.0);
const COLOUR: SocketSpec = c("colour", 0.0, 0.0, 0.0);

static KINDS: &[GraphKind] = &[
    GraphKind { id: "constant", label: "Constant", inputs: &[], outputs: &[s("value", F, 0.0)], settings: &[k("value", "value")], procedural: None },
    GraphKind {
        id: "texture",
        label: "Image texture",
        inputs: &[VEC],
        outputs: &[COLOUR, s("alpha", F, 1.0)],
        settings: &[
            k("texture", "texture"),
            k("projection", "projection"),
            k("transform", "transform"),
            e("wrap", &["repeat", "clamp", "mirror"]),
            e("filter", &["nearest", "bilinear", "trilinear"]),
            k("colour_space", "colour_space"),
            k("fallback", "rgba"),
        ],
        procedural: None,
    },
    GraphKind {
        id: "mapping",
        label: "Mapping",
        inputs: &[],
        outputs: &[VEC],
        settings: &[k("projection", "projection"), k("transform", "transform")],
        procedural: None,
    },
    GraphKind {
        id: "mix",
        label: "Mix",
        inputs: &[c("a", 0.0, 0.0, 0.0), c("b", 1.0, 1.0, 1.0), s("factor", F, 0.5)],
        outputs: &[c("result", 0.0, 0.0, 0.0)],
        settings: &[],
        procedural: None,
    },
    GraphKind {
        id: "math",
        label: "Math",
        inputs: &[s("a", F, 0.0), s("b", F, 0.0), s("c", F, 0.0)],
        outputs: &[VALUE],
        settings: &[e("op", &["add", "subtract", "multiply", "divide", "minimum", "maximum", "lerp", "clamp", "power", "invert"])],
        procedural: None,
    },
    GraphKind {
        id: "colour_ramp",
        label: "Colour ramp",
        inputs: &[s("factor", F, 0.5)],
        outputs: &[COLOUR, s("alpha", F, 1.0)],
        settings: &[k("stops", "stops"), e("interpolation", &["linear", "constant", "smooth"])],
        procedural: None,
    },
    GraphKind {
        id: "normal_map",
        label: "Normal map",
        inputs: &[c("colour", 0.5, 0.5, 1.0), s("strength", F, 1.0)],
        outputs: &[s("normal", N, 0.0)],
        settings: &[k("flip_y", "bool")],
        procedural: None,
    },
    GraphKind {
        id: "bump",
        label: "Bump",
        inputs: &[s("height", F, 0.0), s("strength", F, 0.001), s("normal", N, 0.0)],
        outputs: &[s("normal", N, 0.0)],
        settings: &[],
        procedural: None,
    },
    GraphKind {
        id: "noise",
        label: "Noise",
        inputs: &[VEC, s("scale", F, 5.0), s("detail", F, 2.0), s("roughness", F, 0.5), s("distortion", F, 0.0)],
        outputs: &[VALUE, COLOUR],
        settings: &[SEED],
        procedural: Some(ProcKind::Noise),
    },
    GraphKind {
        id: "fbm",
        label: "Fractal noise",
        inputs: &[VEC, s("scale", F, 5.0), s("octaves", F, 6.0), s("lacunarity", F, 2.0), s("gain", F, 0.5)],
        outputs: &[VALUE, COLOUR],
        settings: &[SEED],
        procedural: Some(ProcKind::Fbm),
    },
    GraphKind {
        id: "voronoi",
        label: "Voronoi",
        inputs: &[VEC, s("scale", F, 5.0), s("randomness", F, 1.0)],
        outputs: &[s("distance", F, 0.0), COLOUR, s("position", V, 0.0)],
        settings: &[SEED, e("metric", &["euclidean", "manhattan", "chebyshev"]), e("feature", &["f1", "f2", "edge"])],
        procedural: Some(ProcKind::Voronoi),
    },
    GraphKind {
        id: "checker",
        label: "Checker",
        inputs: &[VEC, s("scale", F, 5.0), c("colour1", 0.8, 0.8, 0.8), c("colour2", 0.2, 0.2, 0.2)],
        outputs: &[COLOUR, VALUE],
        settings: &[],
        procedural: Some(ProcKind::Checker),
    },
    GraphKind {
        id: "gradient",
        label: "Gradient",
        inputs: &[VEC],
        outputs: &[VALUE, COLOUR],
        settings: &[e("gradient", &["linear", "quadratic", "radial", "spherical"])],
        procedural: Some(ProcKind::Gradient),
    },
    GraphKind {
        id: "wave",
        label: "Wave",
        inputs: &[VEC, s("scale", F, 5.0), s("distortion", F, 0.0), s("detail", F, 2.0), s("phase", F, 0.0)],
        outputs: &[VALUE, COLOUR],
        settings: &[SEED, e("wave", &["bands", "rings"]), e("profile", &["sine", "saw", "triangle"])],
        procedural: Some(ProcKind::Wave),
    },
    GraphKind {
        id: "brushed",
        label: "Brushed",
        inputs: &[VEC, s("scale", F, 200.0), s("length", F, 0.05), s("strength", F, 1.0)],
        outputs: &[VALUE],
        settings: &[SEED],
        procedural: Some(ProcKind::Brushed),
    },
    GraphKind {
        id: "flakes",
        label: "Flakes",
        inputs: &[VEC, s("scale", F, 2000.0), s("density", F, 0.5), s("spread", F, 0.3)],
        outputs: &[s("normal", N, 0.0), s("mask", F, 0.0), COLOUR],
        settings: &[SEED],
        procedural: Some(ProcKind::Flakes),
    },
    GraphKind {
        id: "wood",
        label: "Wood",
        inputs: &[VEC, s("scale", F, 1.0), s("rings", F, 20.0), s("distortion", F, 0.5), c("colour1", 0.45, 0.28, 0.14), c("colour2", 0.2, 0.1, 0.05)],
        outputs: &[COLOUR, VALUE],
        settings: &[SEED],
        procedural: Some(ProcKind::Wood),
    },
    GraphKind {
        id: "marble",
        label: "Marble",
        inputs: &[VEC, s("scale", F, 1.0), s("veins", F, 4.0), s("distortion", F, 1.0), c("colour1", 0.85, 0.84, 0.82), c("colour2", 0.3, 0.3, 0.32)],
        outputs: &[COLOUR, VALUE],
        settings: &[SEED],
        procedural: Some(ProcKind::Marble),
    },
];

/// Every node kind, in catalogue order.
pub fn graph_kinds() -> &'static [GraphKind] {
    KINDS
}

/// A node kind by id.
pub fn graph_kind(id: &str) -> Option<&'static GraphKind> {
    KINDS.iter().find(|k| k.id == id)
}

/// Every node kind as JSON for the material page.
pub fn graph_kinds_json() -> Value {
    Value::Array(
        KINDS
            .iter()
            .map(|k| {
                let mut v = serde_json::to_value(k).unwrap_or(Value::Null);
                v["procedural"] = json!(k.procedural.is_some());
                v
            })
            .collect(),
    )
}

/// An unlinked socket value: a number or an rgb triple.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(untagged)]
pub enum SocketValue {
    /// One number.
    Float(f32),
    /// Three numbers.
    Colour([f32; 3]),
}

impl SocketValue {
    /// As a vec4 (floats splatted, w 1).
    pub fn vec4(self) -> [f32; 4] {
        match self {
            SocketValue::Float(v) => [v, v, v, 1.0],
            SocketValue::Colour(c) => [c[0], c[1], c[2], 1.0],
        }
    }

    fn finite(self) -> bool {
        self.vec4().iter().all(|v| v.is_finite())
    }
}

/// Arithmetic of a math node.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MathOp {
    /// a + b.
    #[default]
    Add,
    /// a - b.
    Subtract,
    /// a * b.
    Multiply,
    /// a / b (0 where b is 0).
    Divide,
    /// min(a, b).
    Minimum,
    /// max(a, b).
    Maximum,
    /// a + (b - a) * c.
    Lerp,
    /// min(max(a, b), c).
    Clamp,
    /// max(a, 0)^b.
    Power,
    /// 1 - a.
    Invert,
}

/// Interpolation between ramp stops.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum RampInterpolation {
    /// Straight lines.
    #[default]
    Linear,
    /// Steps (the left stop's colour).
    Constant,
    /// Smoothstep between stops.
    Smooth,
}

/// One colour ramp stop.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct RampStop {
    /// Position along the factor.
    pub position: f32,
    /// Colour and alpha.
    pub colour: [f32; 4],
}

/// Distance metric of a voronoi node.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum VoronoiMetric {
    /// Straight-line distance.
    #[default]
    Euclidean,
    /// Sum of axis distances.
    Manhattan,
    /// Largest axis distance.
    Chebyshev,
}

/// Feature of a voronoi node.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum VoronoiFeature {
    /// Nearest point.
    #[default]
    F1,
    /// Second nearest point.
    F2,
    /// Distance to the cell edge.
    Edge,
}

/// Shape of a gradient node.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum GradientKind {
    /// Along x.
    #[default]
    Linear,
    /// Along x, squared.
    Quadratic,
    /// Angle around z.
    Radial,
    /// Distance from the origin.
    Spherical,
}

/// Shape of a wave node.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum WaveKind {
    /// Straight bands.
    #[default]
    Bands,
    /// Concentric rings.
    Rings,
}

/// Profile of a wave node.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum WaveProfile {
    /// Sine.
    #[default]
    Sine,
    /// Sawtooth.
    Saw,
    /// Triangle.
    Triangle,
}

fn grey_fallback() -> [f32; 4] {
    [0.5, 0.5, 0.5, 1.0]
}

fn default_stops() -> Vec<RampStop> {
    vec![RampStop { position: 0.0, colour: [0.0, 0.0, 0.0, 1.0] }, RampStop { position: 1.0, colour: [1.0, 1.0, 1.0, 1.0] }]
}

/// What a node does, with its settings; JSON tagged by `kind`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum GraphOp {
    /// A fixed value.
    Constant {
        /// Number or rgb.
        value: SocketValue,
    },
    /// An image texture.
    Texture {
        /// Document texture; null samples the fallback.
        #[serde(default, with = "ser::key_opt")]
        texture: Option<TextureKey>,
        /// Coordinate source when `vector` is unlinked.
        #[serde(default)]
        projection: MapProjection,
        /// Coordinate transform.
        #[serde(default)]
        transform: UvTransform,
        /// Wrapping.
        #[serde(default)]
        wrap: Wrap,
        /// Filtering.
        #[serde(default)]
        filter: Filter,
        /// Colour space; sRGB when absent.
        #[serde(default)]
        colour_space: Option<ColourSpace>,
        /// Value without an image.
        #[serde(default = "grey_fallback")]
        fallback: [f32; 4],
    },
    /// Texture coordinates from a projection and a transform.
    Mapping {
        /// Projection.
        #[serde(default)]
        projection: MapProjection,
        /// Transform.
        #[serde(default)]
        transform: UvTransform,
    },
    /// Linear blend of two colours.
    Mix {},
    /// Arithmetic on floats.
    Math {
        /// Operation.
        #[serde(default)]
        op: MathOp,
    },
    /// Colour ramp.
    ColourRamp {
        /// Stops, sorted by position.
        #[serde(default = "default_stops")]
        stops: Vec<RampStop>,
        /// Interpolation.
        #[serde(default)]
        interpolation: RampInterpolation,
    },
    /// Tangent-space normal map.
    NormalMap {
        /// Green points down (DirectX).
        #[serde(default)]
        flip_y: bool,
    },
    /// Bump from a height.
    Bump {},
    /// Gradient noise.
    Noise {
        /// Seed.
        #[serde(default)]
        seed: u32,
    },
    /// Fractal noise.
    Fbm {
        /// Seed.
        #[serde(default)]
        seed: u32,
    },
    /// Cellular pattern.
    Voronoi {
        /// Seed.
        #[serde(default)]
        seed: u32,
        /// Metric.
        #[serde(default)]
        metric: VoronoiMetric,
        /// Feature.
        #[serde(default)]
        feature: VoronoiFeature,
    },
    /// Checker.
    Checker {},
    /// Gradient.
    Gradient {
        /// Shape.
        #[serde(default)]
        gradient: GradientKind,
    },
    /// Bands or rings.
    Wave {
        /// Seed.
        #[serde(default)]
        seed: u32,
        /// Shape.
        #[serde(default)]
        wave: WaveKind,
        /// Profile.
        #[serde(default)]
        profile: WaveProfile,
    },
    /// Brushed streaks.
    Brushed {
        /// Seed.
        #[serde(default)]
        seed: u32,
    },
    /// Metallic flakes.
    Flakes {
        /// Seed.
        #[serde(default)]
        seed: u32,
    },
    /// Wood rings.
    Wood {
        /// Seed.
        #[serde(default)]
        seed: u32,
    },
    /// Marble veins.
    Marble {
        /// Seed.
        #[serde(default)]
        seed: u32,
    },
}

impl GraphOp {
    /// Kind id.
    pub fn kind_id(&self) -> &'static str {
        match self {
            GraphOp::Constant { .. } => "constant",
            GraphOp::Texture { .. } => "texture",
            GraphOp::Mapping { .. } => "mapping",
            GraphOp::Mix {} => "mix",
            GraphOp::Math { .. } => "math",
            GraphOp::ColourRamp { .. } => "colour_ramp",
            GraphOp::NormalMap { .. } => "normal_map",
            GraphOp::Bump {} => "bump",
            GraphOp::Noise { .. } => "noise",
            GraphOp::Fbm { .. } => "fbm",
            GraphOp::Voronoi { .. } => "voronoi",
            GraphOp::Checker {} => "checker",
            GraphOp::Gradient { .. } => "gradient",
            GraphOp::Wave { .. } => "wave",
            GraphOp::Brushed { .. } => "brushed",
            GraphOp::Flakes { .. } => "flakes",
            GraphOp::Wood { .. } => "wood",
            GraphOp::Marble { .. } => "marble",
        }
    }

    /// The kind's catalogue entry.
    pub fn kind(&self) -> &'static GraphKind {
        graph_kind(self.kind_id()).unwrap_or(&KINDS[0])
    }

    /// Type of an output socket (a constant's type follows its value).
    pub fn output_type(&self, socket: &str) -> Option<SocketType> {
        if let GraphOp::Constant { value } = self {
            return (socket == "value").then_some(match value {
                SocketValue::Float(_) => SocketType::Float,
                SocketValue::Colour(_) => SocketType::Colour,
            });
        }
        self.kind().outputs.iter().find(|s| s.name == socket).map(|s| s.ty)
    }

    /// Spec of an input socket.
    pub fn input(&self, socket: &str) -> Option<&'static SocketSpec> {
        self.kind().inputs.iter().find(|s| s.name == socket)
    }

    /// Settings vector of a procedural: (seed, mode 1, mode 2, 0).
    pub fn procedural_settings(&self) -> [f32; 4] {
        match *self {
            GraphOp::Noise { seed } | GraphOp::Fbm { seed } | GraphOp::Brushed { seed } | GraphOp::Flakes { seed } => {
                [seed as f32, 0.0, 0.0, 0.0]
            }
            GraphOp::Wood { seed } | GraphOp::Marble { seed } => [seed as f32, 0.0, 0.0, 0.0],
            GraphOp::Voronoi { seed, metric, feature } => [seed as f32, metric as u8 as f32, feature as u8 as f32, 0.0],
            GraphOp::Gradient { gradient } => [0.0, gradient as u8 as f32, 0.0, 0.0],
            GraphOp::Wave { seed, wave, profile } => [seed as f32, wave as u8 as f32, profile as u8 as f32, 0.0],
            _ => [0.0; 4],
        }
    }

    /// The texture a node samples.
    pub fn texture(&self) -> Option<TextureKey> {
        match self {
            GraphOp::Texture { texture, .. } => *texture,
            _ => None,
        }
    }

    fn validate(&self, field: &str, textures: &BTreeMap<TextureKey, TextureRef>) -> Result<()> {
        match self {
            GraphOp::Constant { value } if !value.finite() => Err(SceneError::value(field, "value must be finite")),
            GraphOp::Texture { texture, projection, transform, fallback, .. } => {
                if let Some(t) = texture {
                    if !textures.contains_key(t) {
                        return Err(SceneError::UnknownTexture(*t));
                    }
                }
                validate_projection(projection, field)?;
                transform.validate(field)?;
                if !fallback.iter().all(|v| v.is_finite()) {
                    return Err(SceneError::value(field, "fallback must be finite"));
                }
                Ok(())
            }
            GraphOp::Mapping { projection, transform } => {
                validate_projection(projection, field)?;
                transform.validate(field)
            }
            GraphOp::ColourRamp { stops, .. } => {
                if stops.is_empty() || stops.len() > MAX_RAMP_STOPS {
                    return Err(SceneError::value(field, format!("a ramp needs 1 to {MAX_RAMP_STOPS} stops")));
                }
                if stops.iter().any(|s| !s.position.is_finite() || !s.colour.iter().all(|v| v.is_finite())) {
                    return Err(SceneError::value(field, "ramp stops must be finite"));
                }
                if stops.windows(2).any(|w| w[1].position < w[0].position) {
                    return Err(SceneError::value(field, "ramp stops must be sorted by position"));
                }
                Ok(())
            }
            _ => Ok(()),
        }
    }
}

/// A graph node: what it does, its unlinked input values and its place on the canvas.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct GraphNode {
    /// Kind and settings.
    #[serde(flatten)]
    pub op: GraphOp,
    /// Values of unlinked inputs (absent inputs use the kind's default).
    #[serde(default)]
    pub inputs: BTreeMap<String, SocketValue>,
    /// Canvas position.
    #[serde(default)]
    pub position: [f32; 2],
    /// Optional label.
    #[serde(default)]
    pub label: String,
}

impl GraphNode {
    /// Node with default inputs.
    pub fn new(op: GraphOp) -> Self {
        Self { op, inputs: BTreeMap::new(), position: [0.0, 0.0], label: String::new() }
    }

    /// Sets an unlinked input value.
    pub fn with(mut self, socket: &str, value: SocketValue) -> Self {
        self.inputs.insert(socket.to_string(), value);
        self
    }

    /// Value of an unlinked input (vec4), the kind's default when unset.
    pub fn input_value(&self, socket: &str) -> [f32; 4] {
        if let Some(v) = self.inputs.get(socket) {
            return v.vec4();
        }
        self.op.input(socket).map(|s| [s.default[0], s.default[1], s.default[2], 1.0]).unwrap_or([0.0, 0.0, 0.0, 1.0])
    }
}

mod node_map {
    use super::GraphNode;
    use serde::{Deserialize, Deserializer, Serializer};
    use std::collections::BTreeMap;

    pub fn serialize<S: Serializer>(m: &BTreeMap<u32, GraphNode>, s: S) -> Result<S::Ok, S::Error> {
        s.collect_map(m.iter().map(|(k, v)| (k.to_string(), v)))
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<BTreeMap<u32, GraphNode>, D::Error> {
        let raw = BTreeMap::<String, GraphNode>::deserialize(d)?;
        let mut out = BTreeMap::new();
        for (k, v) in raw {
            let id = k.trim().parse::<u32>().map_err(|_| serde::de::Error::custom(format!("node id \"{k}\" is not a number")))?;
            out.insert(id, v);
        }
        Ok(out)
    }
}

/// A node socket: `[node, "socket"]`.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct SocketRef(pub u32, pub String);

impl SocketRef {
    /// Socket of a node.
    pub fn new(node: u32, socket: &str) -> Self {
        Self(node, socket.to_string())
    }
}

/// A connection from an output socket to an input socket.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub struct Link {
    /// Output socket.
    pub from: SocketRef,
    /// Input socket.
    pub to: SocketRef,
}

/// A material's node graph; its outputs drive material inputs.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct MaterialGraph {
    /// Nodes by id.
    #[serde(with = "node_map")]
    pub nodes: BTreeMap<u32, GraphNode>,
    /// Links, sorted by (to, from).
    pub links: Vec<Link>,
    /// Material input driven by each output socket.
    pub outputs: BTreeMap<MaterialInput, SocketRef>,
}

impl MaterialGraph {
    /// Empty graph.
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds a node and returns its id (one past the largest id).
    pub fn add(&mut self, node: GraphNode) -> u32 {
        let id = self.nodes.keys().next_back().copied().unwrap_or(0) + 1;
        self.nodes.insert(id, node);
        id
    }

    /// Links an output socket to an input socket.
    pub fn link(&mut self, from: u32, from_socket: &str, to: u32, to_socket: &str) {
        self.links.push(Link { from: SocketRef::new(from, from_socket), to: SocketRef::new(to, to_socket) });
        self.normalize();
    }

    /// Drives a material input from an output socket.
    pub fn output(&mut self, input: MaterialInput, node: u32, socket: &str) {
        self.outputs.insert(input, SocketRef::new(node, socket));
    }

    /// Sorts and deduplicates links so serialisation is stable.
    pub fn normalize(&mut self) {
        self.links.sort_by(|a, b| (&a.to, &a.from).cmp(&(&b.to, &b.from)));
        self.links.dedup();
    }

    /// The link feeding an input socket.
    pub fn link_into(&self, node: u32, socket: &str) -> Option<&SocketRef> {
        self.links.iter().find(|l| l.to.0 == node && l.to.1 == socket).map(|l| &l.from)
    }

    /// Texture keys the graph samples.
    pub fn texture_keys(&self) -> Vec<TextureKey> {
        let mut v: Vec<TextureKey> = self.nodes.values().filter_map(|n| n.op.texture()).collect();
        v.sort_unstable();
        v.dedup();
        v
    }

    /// Rewrites texture keys through `f` (imports and texture removal).
    pub fn map_textures(&mut self, f: impl Fn(TextureKey) -> Option<TextureKey>) {
        for n in self.nodes.values_mut() {
            if let GraphOp::Texture { texture, .. } = &mut n.op {
                *texture = texture.and_then(&f);
            }
        }
    }

    /// Checks structure, types, settings and texture references; graphs must have no cycles.
    pub fn validate(&self, textures: &BTreeMap<TextureKey, TextureRef>) -> Result<()> {
        let bad = |m: String| Err(SceneError::value("graph", m));
        if self.nodes.len() > MAX_GRAPH_NODES {
            return bad(format!("has {} nodes; at most {MAX_GRAPH_NODES} are allowed", self.nodes.len()));
        }
        for (id, n) in &self.nodes {
            if *id == 0 {
                return bad("node id 0 is not allowed".into());
            }
            let field = format!("graph.nodes.{id}");
            n.op.validate(&field, textures)?;
            for (name, v) in &n.inputs {
                let Some(spec) = n.op.input(name) else {
                    return bad(format!("node {id} ({}) has no input {name}", n.op.kind_id()));
                };
                if !v.finite() {
                    return bad(format!("node {id} input {name} must be finite"));
                }
                if spec.ty == SocketType::Float && matches!(v, SocketValue::Colour(_)) {
                    return bad(format!("node {id} input {name} takes a number"));
                }
            }
        }
        let mut fed = BTreeSet::new();
        for l in &self.links {
            let (Some(from), Some(to)) = (self.nodes.get(&l.from.0), self.nodes.get(&l.to.0)) else {
                return bad(format!("link {} {} -> {} {} names a missing node", l.from.0, l.from.1, l.to.0, l.to.1));
            };
            let Some(ft) = from.op.output_type(&l.from.1) else {
                return bad(format!("node {} ({}) has no output {}", l.from.0, from.op.kind_id(), l.from.1));
            };
            let Some(spec) = to.op.input(&l.to.1) else {
                return bad(format!("node {} ({}) has no input {}", l.to.0, to.op.kind_id(), l.to.1));
            };
            if !ft.converts_to(spec.ty) {
                return bad(format!("{:?} output {} {} cannot feed {:?} input {} {}", ft, l.from.0, l.from.1, spec.ty, l.to.0, l.to.1));
            }
            if !fed.insert((l.to.0, l.to.1.clone())) {
                return bad(format!("input {} {} has more than one link", l.to.0, l.to.1));
            }
        }
        for (input, r) in &self.outputs {
            if *input == MaterialInput::Bump {
                return bad("bump is not a graph output; link a bump node into normal".into());
            }
            let Some(n) = self.nodes.get(&r.0) else {
                return bad(format!("output {} names missing node {}", input.name(), r.0));
            };
            let Some(ty) = n.op.output_type(&r.1) else {
                return bad(format!("node {} ({}) has no output {}", r.0, n.op.kind_id(), r.1));
            };
            let want = match input {
                MaterialInput::Normal => SocketType::Normal,
                i if i.is_colour() => SocketType::Colour,
                _ => SocketType::Float,
            };
            if !ty.converts_to(want) {
                return bad(format!("{:?} output {} {} cannot drive {}", ty, r.0, r.1, input.name()));
            }
        }
        self.order().map(|_| ())
    }

    /// Node ids in dependency order (inputs before users); fails on a cycle.
    pub fn order(&self) -> Result<Vec<u32>> {
        let mut state: BTreeMap<u32, u8> = BTreeMap::new();
        let mut out = Vec::with_capacity(self.nodes.len());
        for start in self.nodes.keys() {
            if state.contains_key(start) {
                continue;
            }
            let mut stack = vec![(*start, false)];
            while let Some((id, done)) = stack.pop() {
                if done {
                    state.insert(id, 2);
                    out.push(id);
                    continue;
                }
                match state.get(&id) {
                    Some(2) => continue,
                    Some(1) => return Err(SceneError::value("graph", format!("has a cycle through node {id}"))),
                    _ => {}
                }
                state.insert(id, 1);
                stack.push((id, true));
                for l in self.links.iter().filter(|l| l.to.0 == id) {
                    match state.get(&l.from.0) {
                        Some(1) => return Err(SceneError::value("graph", format!("has a cycle through node {}", l.from.0))),
                        Some(2) => {}
                        _ => stack.push((l.from.0, false)),
                    }
                }
            }
        }
        Ok(out)
    }
}
