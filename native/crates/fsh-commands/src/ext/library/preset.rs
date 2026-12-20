//! One preset file (format 1 of LIBRARY_FORMAT.md): strict reading, and the material it builds.

use super::sha256;
use fsh_core::Rgb;
use fsh_scene::{material_type, GraphNode, GraphOp, Material, MaterialGraph, MaterialInput, MathOp, SocketValue, SurfaceParams};
use serde_json::{json, Map, Value};
use std::path::PathBuf;

pub(crate) const FORMAT: &str = "formshot-material-preset";
pub(crate) const VERSION: u64 = 1;
const KEYS: [&str; 10] = ["format", "version", "id", "name", "category", "type", "params", "tags", "source", "licence"];
const MAX_SLUG: usize = 48;
const MAX_TAGS: usize = 8;

/// The window's fourteen categories, in its order, with their folder names.
pub(crate) const CATEGORIES: [(&str, &str); 14] = [
    ("Metal", "metal"),
    ("Plastic", "plastic"),
    ("Glass", "glass"),
    ("Paint", "paint"),
    ("Rubber", "rubber"),
    ("Fabric", "fabric"),
    ("Wood", "wood"),
    ("Stone", "stone"),
    ("Ceramic", "ceramic"),
    ("Liquid", "liquid"),
    ("Gem", "gem"),
    ("Emissive", "emissive"),
    ("Skin", "skin"),
    ("Eye", "eye"),
];

/// The category of a name or folder, any case: `(name, folder, order)`.
pub(crate) fn category(s: &str) -> Option<(&'static str, &'static str, usize)> {
    let s = s.trim();
    CATEGORIES
        .iter()
        .enumerate()
        .find(|(_, (n, f))| n.eq_ignore_ascii_case(s) || f.eq_ignore_ascii_case(s))
        .map(|(i, (n, f))| (*n, *f, i))
}

/// True for `[a-z0-9]+(-[a-z0-9]+)*` of at most 48 characters.
pub(crate) fn valid_slug(s: &str) -> bool {
    !s.is_empty()
        && s.len() <= MAX_SLUG
        && !s.starts_with('-')
        && !s.ends_with('-')
        && !s.contains("--")
        && s.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-')
}

/// A preset as read from its file.
#[derive(Clone, Debug)]
pub(crate) struct Preset {
    pub id: String,
    pub name: String,
    pub category: &'static str,
    pub folder: &'static str,
    pub order: usize,
    pub type_id: String,
    pub params: Map<String, Value>,
    pub tags: Vec<String>,
    pub source: Value,
    pub raw: Value,
    pub sha256: String,
    pub file: PathBuf,
    pub user: bool,
}

/// `SurfaceParams` field names with the JSON kind of each (`n` number, `b` bool, `c` colour).
pub(crate) fn param_fields() -> Vec<(String, char)> {
    let Ok(Value::Object(m)) = serde_json::to_value(SurfaceParams::default()) else { return Vec::new() };
    m.into_iter()
        .map(|(k, v)| {
            let kind = match v {
                Value::Bool(_) => 'b',
                Value::Array(_) => 'c',
                _ => 'n',
            };
            (k, kind)
        })
        .collect()
}

fn check_params(id: &str, params: &Map<String, Value>) -> Result<(), String> {
    let fields = param_fields();
    for (k, v) in params {
        let Some((_, kind)) = fields.iter().find(|(f, _)| f == k) else {
            return Err(format!("preset {id}: unknown params key \"{k}\" (not a SurfaceParams field)"));
        };
        let ok = match kind {
            'b' => v.is_boolean(),
            'c' => v.as_array().is_some_and(|a| a.len() == 3 && a.iter().all(|x| x.as_f64().is_some_and(f64::is_finite))),
            _ => v.as_f64().is_some_and(f64::is_finite),
        };
        if !ok {
            let want = match kind {
                'b' => "true or false",
                'c' => "an [r, g, b] array of numbers",
                _ => "a number",
            };
            return Err(format!("preset {id}: params.{k} must be {want}"));
        }
    }
    Ok(())
}

/// The surface parameters a preset builds: `SurfaceParams::default()`, the type's defaults, then `params`.
pub(crate) fn build_params(id: &str, type_id: &str, params: &Map<String, Value>) -> Result<SurfaceParams, String> {
    let t = material_type(type_id).ok_or_else(|| format!("preset {id}: unknown material type \"{type_id}\""))?;
    let mut base = serde_json::to_value(t.params).map_err(|e| e.to_string())?;
    if let Value::Object(b) = &mut base {
        for (k, v) in params {
            b.insert(k.clone(), v.clone());
        }
    }
    let p: SurfaceParams = serde_json::from_value(base).map_err(|e| format!("preset {id}: params: {e}"))?;
    p.validate().map_err(|e| format!("preset {id}: {e}"))?;
    Ok(p)
}

fn string(id: &str, v: &Value, k: &str) -> Result<String, String> {
    v.get(k).and_then(Value::as_str).map(str::to_string).ok_or_else(|| format!("preset {id}: \"{k}\" must be a string"))
}

/// Reads a preset strictly. `expect_id` is the id its place gives it, `folder` the category folder it lies in.
pub(crate) fn parse(bytes: &[u8], expect_id: &str, folder: &str, file: PathBuf, user: bool) -> Result<Preset, String> {
    let id = expect_id;
    let raw: Value = serde_json::from_slice(bytes).map_err(|e| format!("preset {id}: not JSON: {e}"))?;
    let Value::Object(obj) = &raw else { return Err(format!("preset {id}: not a JSON object")) };
    if let Some(k) = obj.keys().find(|k| !KEYS.contains(&k.as_str())) {
        return Err(format!("preset {id}: unknown key \"{k}\""));
    }
    if raw.get("format").and_then(Value::as_str) != Some(FORMAT) {
        return Err(format!("preset {id}: \"format\" must be \"{FORMAT}\""));
    }
    match raw.get("version").and_then(Value::as_u64) {
        Some(VERSION) => {}
        Some(v) => return Err(format!("preset {id}: format version {v} is not known (this engine reads {VERSION})")),
        None => return Err(format!("preset {id}: \"version\" must be an integer")),
    }
    let own = string(id, &raw, "id")?;
    if own != id {
        return Err(format!("preset {id}: its id \"{own}\" does not match its place"));
    }
    let slug = id.rsplit('/').next().unwrap_or("");
    if !valid_slug(slug) {
        return Err(format!("preset {id}: \"{slug}\" is not a valid slug"));
    }
    let name = string(id, &raw, "name")?;
    if name.trim().is_empty() {
        return Err(format!("preset {id}: empty name"));
    }
    let cat = string(id, &raw, "category")?;
    let (category, cat_folder, order) = category(&cat).filter(|c| c.0 == cat).ok_or_else(|| format!("preset {id}: unknown category \"{cat}\""))?;
    if cat_folder != folder {
        return Err(format!("preset {id}: category {category} does not belong in folder {folder}"));
    }
    let type_id = string(id, &raw, "type")?;
    let Some(Value::Object(params)) = raw.get("params") else { return Err(format!("preset {id}: \"params\" must be an object")) };
    check_params(id, params)?;
    build_params(id, &type_id, params)?;
    let tags = match raw.get("tags") {
        Some(Value::Array(a)) if a.len() <= MAX_TAGS && a.iter().all(Value::is_string) => {
            a.iter().filter_map(Value::as_str).map(str::to_string).collect()
        }
        _ => return Err(format!("preset {id}: \"tags\" must be at most {MAX_TAGS} strings")),
    };
    let source = match raw.get("source") {
        Some(s @ Value::Object(_)) => s.clone(),
        _ => return Err(format!("preset {id}: \"source\" must be an object")),
    };
    string(id, &raw, "licence")?;
    Ok(Preset {
        id: id.to_string(),
        name,
        category,
        folder: cat_folder,
        order,
        type_id,
        params: params.clone(),
        tags,
        source,
        sha256: sha256::hex(bytes),
        raw,
        file,
        user,
    })
}

/// Whether the procedural patterns are in the engine yet (the wave 1 stub answers one constant everywhere).
pub(crate) fn procedurals_live() -> bool {
    use fsh_scene::fsh_materials::{procedural, ProcKind};
    let at = |x: f32| {
        let mut args = vec![[0.0f32; 4]; 8];
        args[0] = [x, 0.37 * x, 0.11, 0.0];
        args[1] = [1.0, 0.0, 0.0, 0.0];
        args[2] = [20.0, 0.0, 0.0, 0.0];
        args[3] = [0.5, 0.0, 0.0, 0.0];
        args[4] = [0.45, 0.28, 0.14, 0.0];
        args[5] = [0.2, 0.1, 0.05, 0.0];
        procedural(ProcKind::Wood, 0, &args)
    };
    [0.013f32, 0.29, 0.61].iter().any(|x| at(*x) != at(0.83))
}

/// How a preset's graph is handled when building its material.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum GraphMode {
    /// The type's preset graph, its colour and finish inputs taken from the preset.
    Type,
    /// No graph: the preset's average tone and finish as constants.
    Flat,
}

fn scaled(c: Rgb, f: f32) -> [f32; 3] {
    [(c.r * f).clamp(0.0, 1.0), (c.g * f).clamp(0.0, 1.0), (c.b * f).clamp(0.0, 1.0)]
}

/// Fits the type's preset graph to a preset: wood and marble colours around the preset's average tone (light 1.3x,
/// dark 0.55x for wood; base 1.08x, vein 0.45x for marble), the flake tint around its base colour (1x between flakes,
/// 1.5x on them) and the flake lerps around its roughness and metalness.
fn tune(graph: &mut MaterialGraph, p: &SurfaceParams) {
    let outputs: Vec<(MaterialInput, u32)> = graph.outputs.iter().map(|(i, s)| (*i, s.0)).collect();
    for (input, node) in outputs {
        let Some(n) = graph.nodes.get_mut(&node) else { continue };
        match (&n.op, input) {
            (GraphOp::Wood { .. }, MaterialInput::BaseColor) => {
                n.inputs.insert("colour1".into(), SocketValue::Colour(scaled(p.base_color, 1.3)));
                n.inputs.insert("colour2".into(), SocketValue::Colour(scaled(p.base_color, 0.55)));
            }
            (GraphOp::Marble { .. }, MaterialInput::BaseColor) => {
                n.inputs.insert("colour1".into(), SocketValue::Colour(scaled(p.base_color, 1.08)));
                n.inputs.insert("colour2".into(), SocketValue::Colour(scaled(p.base_color, 0.45)));
            }
            (GraphOp::Mix {}, MaterialInput::BaseColor) => {
                n.inputs.insert("a".into(), SocketValue::Colour(scaled(p.base_color, 1.0)));
                n.inputs.insert("b".into(), SocketValue::Colour(scaled(p.base_color, 1.5)));
            }
            (GraphOp::Math { op: MathOp::Lerp }, MaterialInput::SpecularRoughness) => {
                let r = p.specular_roughness;
                n.inputs.insert("a".into(), SocketValue::Float(r));
                n.inputs.insert("b".into(), SocketValue::Float(r * 0.35));
            }
            (GraphOp::Math { op: MathOp::Lerp }, MaterialInput::BaseMetalness) => {
                let m = p.base_metalness;
                n.inputs.insert("a".into(), SocketValue::Float((m * 0.8).clamp(0.0, 1.0)));
                n.inputs.insert("b".into(), SocketValue::Float((m * 1.3).clamp(0.0, 1.0)));
            }
            _ => {}
        }
    }
}

/// The graph of a stone without veins (granite, concrete, limestone, sandstone, travertine, slate), which the stone
/// type's marble graph would draw with marble veins: granite as 4 mm grains (cell colours from 0.35x to 1.5x the
/// preset's tone), the others as a fine mottle (fractal noise from 0.8x to 1.2x, 15 features per metre).
fn granular_stone(id: &str, p: &SurfaceParams) -> MaterialGraph {
    let mut g = MaterialGraph::new();
    let granite = id.contains("granite");
    let (pattern, out, lo, hi) = if granite {
        let n = GraphNode::new(GraphOp::Voronoi { seed: 0, metric: Default::default(), feature: Default::default() }).with("scale", SocketValue::Float(250.0));
        (g.add(n), "colour", 0.35, 1.5)
    } else {
        let n = GraphNode::new(GraphOp::Fbm { seed: 0 }).with("scale", SocketValue::Float(15.0)).with("octaves", SocketValue::Float(6.0));
        (g.add(n), "value", 0.8, 1.2)
    };
    let mix = g.add(GraphNode::new(GraphOp::Mix {}).with("a", SocketValue::Colour(scaled(p.base_color, lo))).with("b", SocketValue::Colour(scaled(p.base_color, hi))));
    g.link(pattern, out, mix, "factor");
    g.output(MaterialInput::BaseColor, mix, "result");
    g.nodes.entry(mix).and_modify(|n| n.position = [240.0, 0.0]);
    g
}

impl Preset {
    /// True when the look depends on the type's graph (`needs-graph` tag or a type with a preset graph).
    pub(crate) fn needs_graph(&self) -> bool {
        self.tags.iter().any(|t| t == "needs-graph") || material_type(&self.type_id).is_some_and(|t| t.graph.is_some())
    }

    /// The surface parameters (type defaults, then `params`).
    pub(crate) fn params(&self) -> Result<SurfaceParams, String> {
        build_params(&self.id, &self.type_id, &self.params)
    }

    /// The material applying this preset makes, named after it.
    pub(crate) fn material(&self, mode: GraphMode) -> Result<Material, String> {
        let params = self.params()?;
        let mut m = Material::new(self.name.clone(), self.type_id.clone(), params);
        if mode == GraphMode::Type {
            if let Some(mut g) = material_type(&self.type_id).and_then(|t| t.graph.clone()) {
                tune(&mut g, &params);
                if self.type_id == "stone" && !self.id.contains("marble") {
                    g = granular_stone(&self.id, &params);
                }
                m.graph = Some(Box::new(g));
            }
        }
        Ok(m)
    }

    /// The summary entry the list, recent and get replies carry.
    pub(crate) fn entry(&self, favorite: bool) -> Value {
        json!({
            "id": self.id,
            "name": self.name,
            "category": self.category,
            "type": self.type_id,
            "tags": self.tags,
            "sha256": self.sha256,
            "user": self.user,
            "favorite": favorite,
            "needs_graph": self.needs_graph(),
        })
    }
}
