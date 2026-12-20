use crate::graph::{GraphNode, GraphOp, MaterialGraph, MathOp, SocketValue};
use crate::material::{Material, SurfaceParams};
use crate::slots::MaterialInput;
use fsh_core::Rgb;
use serde::Serialize;
use serde_json::{json, Value};
use std::sync::OnceLock;

/// How a parameter is edited.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum ParamKind {
    /// A number between `min` and `max`.
    Float,
    /// An ACEScg colour.
    Colour,
    /// On or off.
    Bool,
}

/// One parameter a type's page shows.
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
pub struct ParamSpec {
    /// `SurfaceParams` field name.
    pub field: &'static str,
    /// Editor kind.
    pub kind: ParamKind,
    /// Lowest value.
    pub min: f32,
    /// Highest value (the slider's end; validation may allow more).
    pub max: f32,
    /// Unit: "", "nits", "m" or "um".
    pub unit: &'static str,
}

impl ParamSpec {
    /// True when a texture slot may drive the parameter.
    pub fn slot(&self) -> bool {
        MaterialInput::parse(self.field).is_some_and(MaterialInput::slottable)
    }
}

/// A material type: a preset of the one surface model and the parameters its page shows.
#[derive(Clone, Debug, PartialEq)]
pub struct MaterialType {
    /// Stable id.
    pub id: &'static str,
    /// English display name.
    pub name: &'static str,
    /// Library category.
    pub category: &'static str,
    /// Default parameters.
    pub params: SurfaceParams,
    /// Parameters the page shows, in order.
    pub shown: &'static [ParamSpec],
    /// The look needs a graph.
    pub needs_graph: bool,
    /// Graph a new material of this type starts with.
    pub graph: Option<MaterialGraph>,
    /// A graph the user may switch on (the brushed bump of brushed metal); a new material does not start with it.
    pub optional_graph: Option<MaterialGraph>,
}

impl MaterialType {
    /// A new material of this type.
    pub fn material(&self, name: Option<&str>) -> Material {
        let mut m = Material::new(name.filter(|n| !n.trim().is_empty()).unwrap_or(self.name), self.id, self.params);
        m.graph = self.graph.clone().map(Box::new);
        m
    }

    /// JSON entry for `material.types`.
    pub fn json(&self) -> Value {
        json!({
            "id": self.id,
            "name": self.name,
            "category": self.category,
            "needs_graph": self.needs_graph,
            "params": serde_json::to_value(self.params).unwrap_or(Value::Null),
            "shown": self.shown.iter().map(|p| {
                let mut v = serde_json::to_value(p).unwrap_or(Value::Null);
                v["slot"] = json!(p.slot());
                v
            }).collect::<Vec<_>>(),
            "graph": self.graph.as_ref().and_then(|g| serde_json::to_value(g).ok()).unwrap_or(Value::Null),
            "optional_graph": self.optional_graph.as_ref().and_then(|g| serde_json::to_value(g).ok()).unwrap_or(Value::Null),
        })
    }
}

const fn f(field: &'static str, min: f32, max: f32) -> ParamSpec {
    ParamSpec { field, kind: ParamKind::Float, min, max, unit: "" }
}

const fn u(field: &'static str, min: f32, max: f32, unit: &'static str) -> ParamSpec {
    ParamSpec { field, kind: ParamKind::Float, min, max, unit }
}

const fn c(field: &'static str) -> ParamSpec {
    ParamSpec { field, kind: ParamKind::Colour, min: 0.0, max: 1.0, unit: "" }
}

const fn b(field: &'static str) -> ParamSpec {
    ParamSpec { field, kind: ParamKind::Bool, min: 0.0, max: 1.0, unit: "" }
}

const BASE: ParamSpec = c("base_color");
const ROUGH: ParamSpec = f("specular_roughness", 0.0, 1.0);
const IOR: ParamSpec = f("specular_ior", 1.0, 4.0);
const METAL: ParamSpec = f("base_metalness", 0.0, 1.0);
const SPEC: ParamSpec = f("specular_weight", 0.0, 1.0);
const ANISO: ParamSpec = f("specular_roughness_anisotropy", 0.0, 1.0);
const EDGE: ParamSpec = c("specular_color");
const DIFF_ROUGH: ParamSpec = f("base_diffuse_roughness", 0.0, 1.0);
const TRANS: ParamSpec = f("transmission_weight", 0.0, 1.0);
const TRANS_COL: ParamSpec = c("transmission_color");
const TRANS_DEPTH: ParamSpec = u("transmission_depth", 0.0, 1.0, "m");
const ABBE: ParamSpec = f("transmission_dispersion_abbe_number", 1.0, 200.0);
const DISPERSION: ParamSpec = f("transmission_dispersion_scale", 0.0, 1.0);
const COAT: ParamSpec = f("coat_weight", 0.0, 1.0);
const COAT_ROUGH: ParamSpec = f("coat_roughness", 0.0, 1.0);
const COAT_COL: ParamSpec = c("coat_color");
const COAT_IOR: ParamSpec = f("coat_ior", 1.0, 3.0);
const FUZZ: ParamSpec = f("fuzz_weight", 0.0, 1.0);
const FUZZ_COL: ParamSpec = c("fuzz_color");
const FUZZ_ROUGH: ParamSpec = f("fuzz_roughness", 0.0, 1.0);
const LUM: ParamSpec = u("emission_luminance", 0.0, 10000.0, "nits");
const EMIT_COL: ParamSpec = c("emission_color");
const OPACITY: ParamSpec = f("geometry_opacity", 0.0, 1.0);
const THIN: ParamSpec = b("geometry_thin_walled");
const SSS: ParamSpec = f("subsurface_weight", 0.0, 1.0);
const SSS_COL: ParamSpec = c("subsurface_color");
const SSS_RADIUS: ParamSpec = u("subsurface_radius", 0.0, 0.1, "m");
const FILM: ParamSpec = f("thin_film_weight", 0.0, 1.0);
const FILM_THICK: ParamSpec = u("thin_film_thickness", 0.0, 2.0, "um");
const FILM_IOR: ParamSpec = f("thin_film_ior", 1.0, 3.0);
const SCATTER: ParamSpec = ParamSpec { field: "transmission_scatter", kind: ParamKind::Colour, min: 0.0, max: 10.0, unit: "" };
const SCATTER_ANISO: ParamSpec = f("transmission_scatter_anisotropy", -1.0, 1.0);
const SSS_SCALE: ParamSpec = ParamSpec { field: "subsurface_radius_scale", kind: ParamKind::Colour, min: 0.0, max: 1.0, unit: "" };
const SSS_ANISO: ParamSpec = f("subsurface_scatter_anisotropy", -1.0, 1.0);
const PRIORITY: ParamSpec = f("medium_priority", 0.0, 10.0);
const VOLUME_DEPTH: ParamSpec = u("transmission_depth", 0.0, 10.0, "m");
const ROUND: ParamSpec = u("edge_radius", 0.0, 0.01, "m");
const ROUND_OTHERS: ParamSpec = b("edge_other_parts");
const FIBRE_DENSITY: ParamSpec = f("fibre_density", 0.0, 2000.0);
const FIBRE_LENGTH: ParamSpec = u("fibre_length", 0.0, 0.05, "m");
const FIBRE_ROOT: ParamSpec = u("fibre_root_width", 0.0, 0.001, "m");
const FIBRE_TIP: ParamSpec = u("fibre_tip_width", 0.0, 0.001, "m");
const FIBRE_COMB: ParamSpec = f("fibre_comb", 0.0, 1.0);
const FIBRE_RANDOM: ParamSpec = f("fibre_randomness", 0.0, 1.0);
const FIBRE_CURL: ParamSpec = f("fibre_curl", 0.0, 1.0);
const FIBRE_CLUMP: ParamSpec = f("fibre_clumping", 0.0, 1.0);
const FIBRE_OWN: ParamSpec = b("fibre_own_color");
const FIBRE_COL: ParamSpec = c("fibre_color");
const FIBRE_ROUGH: ParamSpec = f("fibre_roughness", 0.0, 1.0);
const FIBRE_RADIAL: ParamSpec = f("fibre_radial_roughness", 0.0, 1.0);

static GENERIC: &[ParamSpec] = &[
    BASE, METAL, DIFF_ROUGH, SPEC, EDGE, ROUGH, IOR, ANISO, TRANS, TRANS_COL, TRANS_DEPTH, SSS, SSS_COL, SSS_RADIUS, COAT,
    COAT_COL, COAT_ROUGH, COAT_IOR, FUZZ, FUZZ_COL, FUZZ_ROUGH, FILM, FILM_THICK, FILM_IOR, LUM, EMIT_COL, OPACITY, THIN,
    SCATTER, SCATTER_ANISO, SSS_ANISO, PRIORITY, ROUND, ROUND_OTHERS, FIBRE_DENSITY, FIBRE_LENGTH, FIBRE_ROOT, FIBRE_TIP,
    FIBRE_COMB, FIBRE_RANDOM, FIBRE_CURL, FIBRE_CLUMP, FIBRE_OWN, FIBRE_COL, FIBRE_ROUGH, FIBRE_RADIAL,
];
static TRANSLUCENT: &[ParamSpec] =
    &[SSS_COL, SSS_RADIUS, SSS_SCALE, SSS_ANISO, SSS, BASE, ROUGH, IOR, COAT, COAT_ROUGH, ROUND, ROUND_OTHERS];
static VOLUME: &[ParamSpec] = &[TRANS_COL, VOLUME_DEPTH, SCATTER, SCATTER_ANISO, IOR, PRIORITY];
static PLASTIC: &[ParamSpec] = &[BASE, ROUGH, IOR, SPEC, COAT, COAT_ROUGH, OPACITY, ROUND, ROUND_OTHERS];
static CLEAR: &[ParamSpec] = &[TRANS_COL, TRANS_DEPTH, ROUGH, IOR, BASE, THIN, OPACITY, ROUND, ROUND_OTHERS];
static METAL_PAGE: &[ParamSpec] = &[BASE, EDGE, ROUGH, ANISO, COAT, COAT_ROUGH, ROUND, ROUND_OTHERS];
static PAINT: &[ParamSpec] = &[BASE, ROUGH, COAT, COAT_COL, COAT_ROUGH, COAT_IOR, ROUND, ROUND_OTHERS];
static PAINT_METAL: &[ParamSpec] = &[BASE, METAL, ROUGH, EDGE, COAT, COAT_COL, COAT_ROUGH, COAT_IOR, ROUND, ROUND_OTHERS];
static GLASS: &[ParamSpec] = &[TRANS_COL, TRANS_DEPTH, ROUGH, IOR, DISPERSION, ABBE, THIN, PRIORITY, ROUND, ROUND_OTHERS];
static GEM: &[ParamSpec] = &[TRANS_COL, TRANS_DEPTH, ROUGH, IOR, DISPERSION, ABBE, ROUND, ROUND_OTHERS];
static RUBBER: &[ParamSpec] = &[BASE, ROUGH, DIFF_ROUGH, SPEC, IOR, ROUND, ROUND_OTHERS];
static FABRIC: &[ParamSpec] = &[
    BASE, DIFF_ROUGH, FUZZ, FUZZ_COL, FUZZ_ROUGH, SPEC, ROUGH, FIBRE_DENSITY, FIBRE_LENGTH, FIBRE_ROOT, FIBRE_TIP,
    FIBRE_COMB, FIBRE_RANDOM, FIBRE_CURL, FIBRE_CLUMP, FIBRE_OWN, FIBRE_COL, FIBRE_ROUGH, FIBRE_RADIAL,
];
static CERAMIC: &[ParamSpec] = &[BASE, ROUGH, COAT, COAT_ROUGH, COAT_IOR, ROUND, ROUND_OTHERS];
static DIFFUSE: &[ParamSpec] = &[BASE, DIFF_ROUGH, ROUND, ROUND_OTHERS];
static EMISSIVE: &[ParamSpec] = &[EMIT_COL, LUM, BASE, OPACITY];
static TEXTURED: &[ParamSpec] = &[BASE, ROUGH, DIFF_ROUGH, SPEC, COAT, COAT_ROUGH, ROUND, ROUND_OTHERS];
static SKIN: &[ParamSpec] = &[
    SSS_COL, SSS_RADIUS, SSS_SCALE, SSS, SSS_ANISO, BASE, ROUGH, IOR, DIFF_ROUGH, COAT, COAT_ROUGH, COAT_IOR, FUZZ, FUZZ_COL,
    FUZZ_ROUGH,
];
static EYE_CLEAR: &[ParamSpec] = &[TRANS_COL, TRANS_DEPTH, ROUGH, IOR, THIN, PRIORITY];
static SCLERA: &[ParamSpec] = &[SSS_COL, SSS_RADIUS, SSS_SCALE, SSS, BASE, ROUGH, IOR, COAT, COAT_ROUGH, COAT_IOR];
static IRIS: &[ParamSpec] = &[BASE, ROUGH, DIFF_ROUGH, IOR, SSS, SSS_COL, SSS_RADIUS, SSS_SCALE, COAT, COAT_ROUGH];

/// Measured metal colours: id, English name, normal-incidence reflectance in linear sRGB (Real-Time Rendering
/// 4th edition, table 9.2).
pub static METALS: &[(&str, &str, [f32; 3])] = &[
    ("iron", "Iron", [0.560, 0.570, 0.580]),
    ("silver", "Silver", [0.972, 0.960, 0.915]),
    ("aluminium", "Aluminium", [0.913, 0.921, 0.925]),
    ("gold", "Gold", [1.000, 0.766, 0.336]),
    ("copper", "Copper", [0.955, 0.637, 0.538]),
    ("chromium", "Chromium", [0.550, 0.556, 0.554]),
    ("nickel", "Nickel", [0.660, 0.609, 0.526]),
    ("titanium", "Titanium", [0.542, 0.497, 0.449]),
    ("cobalt", "Cobalt", [0.662, 0.655, 0.634]),
    ("platinum", "Platinum", [0.672, 0.637, 0.585]),
];

/// A measured metal's base colour in ACEScg (clamped to 0..1).
pub fn metal_colour(id: &str) -> Option<Rgb> {
    METALS.iter().find(|m| m.0 == id).map(|m| lin(m.2))
}

fn lin(c: [f32; 3]) -> Rgb {
    Rgb::from_linear_srgb(c).clamp(0.0, 1.0)
}

fn flakes_graph() -> MaterialGraph {
    let mut g = MaterialGraph::new();
    let flakes = g.add(
        GraphNode::new(GraphOp::Flakes { seed: 0 })
            .with("scale", SocketValue::Float(2000.0))
            .with("density", SocketValue::Float(0.5))
            .with("spread", SocketValue::Float(0.25)),
    );
    let rough = g.add(
        GraphNode::new(GraphOp::Math { op: MathOp::Lerp })
            .with("a", SocketValue::Float(0.35))
            .with("b", SocketValue::Float(0.12)),
    );
    let metal = g.add(
        GraphNode::new(GraphOp::Math { op: MathOp::Lerp })
            .with("a", SocketValue::Float(0.5))
            .with("b", SocketValue::Float(0.9)),
    );
    g.link(flakes, "mask", rough, "c");
    g.link(flakes, "mask", metal, "c");
    g.output(MaterialInput::SpecularRoughness, rough, "value");
    g.output(MaterialInput::BaseMetalness, metal, "value");
    let tint = g.add(GraphNode::new(GraphOp::Mix {}).with("a", col([0.08, 0.15, 0.45])).with("b", col([0.16, 0.27, 0.62])));
    g.link(flakes, "mask", tint, "factor");
    g.output(MaterialInput::BaseColor, tint, "result");
    let bent = g.add(GraphNode::new(GraphOp::NormalMap { flip_y: false }).with("strength", SocketValue::Float(1.0)));
    g.link(flakes, "colour", bent, "colour");
    g.output(MaterialInput::Normal, bent, "normal");
    g.nodes.entry(rough).and_modify(|n| n.position = [240.0, -60.0]);
    g.nodes.entry(metal).and_modify(|n| n.position = [240.0, 60.0]);
    g.nodes.entry(tint).and_modify(|n| n.position = [240.0, 180.0]);
    g.nodes.entry(bent).and_modify(|n| n.position = [240.0, 300.0]);
    g
}

fn col(c: [f32; 3]) -> SocketValue {
    let r = lin(c);
    SocketValue::Colour([r.r, r.g, r.b])
}

fn pattern_graph(node: GraphNode) -> MaterialGraph {
    let mut g = MaterialGraph::new();
    let n = g.add(node);
    g.output(MaterialInput::BaseColor, n, "colour");
    g
}

fn wood_graph() -> MaterialGraph {
    pattern_graph(
        GraphNode::new(GraphOp::Wood { seed: 0 })
            .with("scale", SocketValue::Float(1.0))
            .with("rings", SocketValue::Float(250.0))
            .with("distortion", SocketValue::Float(1.5))
            .with("colour1", col([0.48, 0.30, 0.15]))
            .with("colour2", col([0.20, 0.10, 0.04])),
    )
}

fn brushed_graph() -> MaterialGraph {
    let mut g = MaterialGraph::new();
    let lines = g.add(
        GraphNode::new(GraphOp::Brushed { seed: 0 })
            .with("scale", SocketValue::Float(1000.0))
            .with("length", SocketValue::Float(0.02))
            .with("strength", SocketValue::Float(1.0)),
    );
    let bump = g.add(GraphNode::new(GraphOp::Bump {}).with("strength", SocketValue::Float(3.0e-5)));
    g.link(lines, "value", bump, "height");
    g.output(MaterialInput::Normal, bump, "normal");
    g.nodes.entry(bump).and_modify(|n| n.position = [240.0, 0.0]);
    g
}

fn marble_graph() -> MaterialGraph {
    pattern_graph(
        GraphNode::new(GraphOp::Marble { seed: 0 })
            .with("scale", SocketValue::Float(1.0))
            .with("veins", SocketValue::Float(8.0))
            .with("distortion", SocketValue::Float(1.0))
            .with("colour1", col([0.80, 0.79, 0.76]))
            .with("colour2", col([0.22, 0.22, 0.24])),
    )
}

fn build() -> Vec<MaterialType> {
    let d = SurfaceParams::default;
    let metal = SurfaceParams {
        base_metalness: 1.0,
        base_color: lin(METALS[2].2),
        specular_roughness: 0.2,
        ..d()
    };
    let glass = SurfaceParams {
        base_color: Rgb::WHITE,
        transmission_weight: 1.0,
        specular_roughness: 0.0,
        specular_ior: 1.52,
        ..d()
    };
    let t = |id, name, category, params, shown, graph: Option<MaterialGraph>| MaterialType {
        id,
        name,
        category,
        params,
        shown,
        needs_graph: graph.is_some(),
        graph,
        optional_graph: None,
    };
    vec![
        t("generic", "Generic", "Generic", d(), GENERIC, None),
        t(
            "plastic",
            "Plastic",
            "Plastic",
            SurfaceParams { base_color: lin([0.6, 0.6, 0.6]), specular_roughness: 0.3, specular_ior: 1.49, ..d() },
            PLASTIC,
            None,
        ),
        t(
            "plastic_clear",
            "Clear plastic",
            "Plastic",
            SurfaceParams { specular_roughness: 0.02, specular_ior: 1.49, ..glass },
            CLEAR,
            None,
        ),
        t("metal", "Metal", "Metal", metal, METAL_PAGE, None),
        MaterialType {
            optional_graph: Some(brushed_graph()),
            ..t(
                "metal_brushed",
                "Brushed metal",
                "Metal",
                SurfaceParams { specular_roughness: 0.3, specular_roughness_anisotropy: 0.7, ..metal },
                METAL_PAGE,
                None,
            )
        },
        t(
            "paint",
            "Paint",
            "Paint",
            SurfaceParams {
                base_color: lin([0.5, 0.03, 0.03]),
                specular_roughness: 0.4,
                coat_weight: 1.0,
                coat_roughness: 0.03,
                coat_ior: 1.5,
                ..d()
            },
            PAINT,
            None,
        ),
        t(
            "paint_metallic",
            "Metallic paint",
            "Paint",
            SurfaceParams {
                base_color: lin([0.08, 0.15, 0.45]),
                base_metalness: 0.6,
                specular_roughness: 0.35,
                coat_weight: 1.0,
                coat_roughness: 0.02,
                coat_ior: 1.5,
                ..d()
            },
            PAINT_METAL,
            Some(flakes_graph()),
        ),
        t("glass", "Glass", "Glass", glass, GLASS, None),
        t("glass_thin", "Thin glass", "Glass", SurfaceParams { geometry_thin_walled: true, ..glass }, GLASS, None),
        t("liquid", "Liquid", "Liquid", SurfaceParams { specular_ior: 1.333, ..glass }, GLASS, None),
        t(
            "gem",
            "Gem",
            "Gem",
            SurfaceParams {
                specular_ior: 2.417,
                transmission_dispersion_scale: 1.0,
                transmission_dispersion_abbe_number: 55.0,
                ..glass
            },
            GEM,
            None,
        ),
        t(
            "rubber",
            "Rubber",
            "Rubber",
            SurfaceParams {
                base_color: lin([0.04, 0.04, 0.04]),
                specular_roughness: 0.6,
                specular_ior: 1.52,
                base_diffuse_roughness: 0.5,
                ..d()
            },
            RUBBER,
            None,
        ),
        t(
            "fabric",
            "Fabric",
            "Fabric",
            SurfaceParams {
                base_color: lin([0.3, 0.3, 0.35]),
                specular_weight: 0.25,
                specular_roughness: 0.8,
                base_diffuse_roughness: 1.0,
                fuzz_weight: 1.0,
                fuzz_roughness: 0.5,
                ..d()
            },
            FABRIC,
            None,
        ),
        t(
            "ceramic",
            "Ceramic",
            "Ceramic",
            SurfaceParams {
                base_color: lin([0.8, 0.8, 0.8]),
                specular_roughness: 0.4,
                coat_weight: 1.0,
                coat_roughness: 0.05,
                coat_ior: 1.5,
                ..d()
            },
            CERAMIC,
            None,
        ),
        t("diffuse", "Diffuse", "Generic", SurfaceParams { specular_weight: 0.0, base_diffuse_roughness: 0.5, ..d() }, DIFFUSE, None),
        t(
            "emissive",
            "Emissive",
            "Emissive",
            SurfaceParams { base_color: Rgb::BLACK, emission_luminance: 500.0, emission_color: Rgb::WHITE, ..d() },
            EMISSIVE,
            None,
        ),
        t(
            "wood",
            "Wood",
            "Wood",
            SurfaceParams { specular_roughness: 0.45, base_diffuse_roughness: 0.3, ..d() },
            TEXTURED,
            Some(wood_graph()),
        ),
        t(
            "stone",
            "Stone",
            "Stone",
            SurfaceParams { specular_roughness: 0.5, base_diffuse_roughness: 0.5, ..d() },
            TEXTURED,
            Some(marble_graph()),
        ),
        t(
            "translucent",
            "Translucent",
            "Generic",
            SurfaceParams {
                base_color: lin([0.85, 0.80, 0.70]),
                specular_roughness: 0.35,
                specular_ior: 1.45,
                subsurface_weight: 1.0,
                subsurface_color: lin([0.85, 0.80, 0.70]),
                subsurface_radius: 0.005,
                ..d()
            },
            TRANSLUCENT,
            None,
        ),
        t(
            "volume",
            "Volume",
            "Generic",
            SurfaceParams {
                base_color: Rgb::WHITE,
                specular_roughness: 0.0,
                specular_ior: 1.0,
                transmission_weight: 1.0,
                transmission_depth: 1.0,
                transmission_scatter: Rgb::gray(0.5),
                ..d()
            },
            VOLUME,
            None,
        ),
        t(
            "skin",
            "Skin",
            "Skin",
            SurfaceParams {
                base_color: lin([0.56, 0.38, 0.29]),
                base_diffuse_roughness: 0.3,
                specular_roughness: 0.5,
                specular_ior: 1.4,
                subsurface_weight: 1.0,
                subsurface_color: lin([0.56, 0.38, 0.29]),
                subsurface_radius: 0.004,
                subsurface_radius_scale: Rgb::new(1.0, 0.38, 0.2),
                coat_weight: 0.3,
                coat_roughness: 0.25,
                coat_ior: 1.47,
                fuzz_weight: 0.06,
                fuzz_color: lin([0.9, 0.85, 0.8]),
                fuzz_roughness: 0.65,
                ..d()
            },
            SKIN,
            None,
        ),
        t("eye_cornea", "Cornea", "Eye", SurfaceParams { specular_ior: 1.376, medium_priority: 2, ..glass }, EYE_CLEAR, None),
        t(
            "eye_sclera",
            "Sclera",
            "Eye",
            SurfaceParams {
                base_color: lin([0.82, 0.78, 0.74]),
                specular_roughness: 0.25,
                specular_ior: 1.37,
                subsurface_weight: 1.0,
                subsurface_color: lin([0.84, 0.76, 0.72]),
                subsurface_radius: 0.0015,
                subsurface_radius_scale: Rgb::new(1.0, 0.55, 0.4),
                coat_weight: 1.0,
                coat_roughness: 0.03,
                coat_ior: 1.336,
                ..d()
            },
            SCLERA,
            None,
        ),
        t(
            "eye_iris",
            "Iris",
            "Eye",
            SurfaceParams {
                base_color: lin([0.28, 0.17, 0.09]),
                base_diffuse_roughness: 0.5,
                specular_roughness: 0.55,
                specular_ior: 1.4,
                subsurface_weight: 0.2,
                subsurface_color: lin([0.40, 0.26, 0.15]),
                subsurface_radius: 0.0005,
                subsurface_radius_scale: Rgb::new(1.0, 0.6, 0.4),
                ..d()
            },
            IRIS,
            None,
        ),
        t("tear", "Tear film", "Eye", SurfaceParams { specular_ior: 1.336, medium_priority: 1, ..glass }, EYE_CLEAR, None),
    ]
}

/// Every material type, in catalogue order.
pub fn material_types() -> &'static [MaterialType] {
    static TYPES: OnceLock<Vec<MaterialType>> = OnceLock::new();
    TYPES.get_or_init(build)
}

/// A material type by id.
pub fn material_type(id: &str) -> Option<&'static MaterialType> {
    material_types().iter().find(|t| t.id == id)
}

/// The registry as JSON: `{types, metals}`.
pub fn types_json() -> Value {
    json!({
        "types": material_types().iter().map(MaterialType::json).collect::<Vec<_>>(),
        "metals": METALS.iter().map(|(id, name, _)| {
            let c = metal_colour(id).unwrap_or(Rgb::WHITE);
            json!({"id": id, "name": name, "base_color": [c.r, c.g, c.b]})
        }).collect::<Vec<_>>(),
    })
}
