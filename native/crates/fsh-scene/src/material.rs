use crate::error::{non_negative, range, Result, SceneError};
use crate::graph::MaterialGraph;
use crate::labels::{validate_labels, Label};
use crate::ser;
use crate::slots::{MaterialInput, TextureSlot};
use fsh_core::{Rgb, TextureKey};
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

/// Parameters of one layered physically based surface (field names follow the OpenPBR Surface parameter names).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct SurfaceParams {
    /// Base layer weight, 0..1. Default 1.
    pub base_weight: f32,
    /// Base albedo, ACEScg. Default 0.8 grey.
    #[serde(with = "ser::rgb")]
    pub base_color: Rgb,
    /// 0 dielectric, 1 metal. Default 0.
    pub base_metalness: f32,
    /// Oren-Nayar style diffuse roughness, 0..1. Default 0.
    pub base_diffuse_roughness: f32,
    /// Specular lobe weight, 0..1. Default 1.
    pub specular_weight: f32,
    /// Specular tint (dielectric Fresnel tint, metal edge colour). Default white.
    #[serde(with = "ser::rgb")]
    pub specular_color: Rgb,
    /// GGX roughness, 0..1. Default 0.3.
    pub specular_roughness: f32,
    /// Index of refraction of the dielectric base, 1..4. Default 1.5.
    pub specular_ior: f32,
    /// Roughness anisotropy, 0..1 (along the tangent). Default 0.
    pub specular_roughness_anisotropy: f32,
    /// Transmission weight, 0..1. Default 0.
    pub transmission_weight: f32,
    /// Transmission tint (reached at `transmission_depth`). Default white.
    #[serde(with = "ser::rgb")]
    pub transmission_color: Rgb,
    /// Depth in metres at which the transmission colour is reached; 0 tints at the surface. Default 0.
    pub transmission_depth: f32,
    /// Dispersion scale, 0..1. Default 0.
    pub transmission_dispersion_scale: f32,
    /// Abbe number used when dispersion is on. Default 20.
    pub transmission_dispersion_abbe_number: f32,
    /// Subsurface weight, 0..1. Default 0.
    pub subsurface_weight: f32,
    /// Subsurface albedo. Default 0.8 grey.
    #[serde(with = "ser::rgb")]
    pub subsurface_color: Rgb,
    /// Mean free path scale in metres. Default 0.01.
    pub subsurface_radius: f32,
    /// Per-channel multiplier of the radius. Default (1, 0.5, 0.25).
    #[serde(with = "ser::rgb")]
    pub subsurface_radius_scale: Rgb,
    /// Clear coat weight, 0..1. Default 0.
    pub coat_weight: f32,
    /// Coat absorption tint. Default white.
    #[serde(with = "ser::rgb")]
    pub coat_color: Rgb,
    /// Coat GGX roughness, 0..1. Default 0.
    pub coat_roughness: f32,
    /// Coat index of refraction, 1..3. Default 1.6.
    pub coat_ior: f32,
    /// How much the coat darkens and saturates the base, 0..1. Default 1.
    pub coat_darkening: f32,
    /// Fuzz (sheen) weight, 0..1. Default 0.
    pub fuzz_weight: f32,
    /// Fuzz colour. Default white.
    #[serde(with = "ser::rgb")]
    pub fuzz_color: Rgb,
    /// Fuzz roughness, 0..1. Default 0.5.
    pub fuzz_roughness: f32,
    /// Thin-film weight, 0..1. Default 0.
    pub thin_film_weight: f32,
    /// Thin-film thickness in micrometres, 0..10. Default 0.5.
    pub thin_film_thickness: f32,
    /// Thin-film index of refraction, 1..3. Default 1.4.
    pub thin_film_ior: f32,
    /// Emitted luminance in nits (cd/m2). Default 0.
    pub emission_luminance: f32,
    /// Emission colour. Default white.
    #[serde(with = "ser::rgb")]
    pub emission_color: Rgb,
    /// Coverage, 0..1. Default 1.
    pub geometry_opacity: f32,
    /// Treat the surface as an infinitely thin shell (no refraction through a volume). Default false.
    pub geometry_thin_walled: bool,
    /// Scattering inside a transmissive solid, as a multiple of `1 / transmission_depth` per channel; needs a
    /// transmission depth. Default black (no scattering; left out of the JSON).
    #[serde(with = "ser::rgb", skip_serializing_if = "is_black")]
    pub transmission_scatter: Rgb,
    /// Henyey-Greenstein anisotropy of the transmission scattering, -1..1. Default 0 (left out of the JSON).
    #[serde(skip_serializing_if = "is_zero")]
    pub transmission_scatter_anisotropy: f32,
    /// Henyey-Greenstein anisotropy of the subsurface scattering, -1..1. Default 0 (left out of the JSON).
    #[serde(skip_serializing_if = "is_zero")]
    pub subsurface_scatter_anisotropy: f32,
    /// Nested-dielectric priority of a transmissive solid, 0..1000: where solids overlap, the higher one owns the
    /// overlap and the lower one's surfaces there are ignored. 0 keeps the part out of nesting (its interfaces are
    /// against air). Default 0 (left out of the JSON).
    #[serde(skip_serializing_if = "is_zero_u32")]
    pub medium_priority: u32,
    /// Radius in metres of the rounding the shading gives edges and corners, 0..1; 0 is off. Shading only: the
    /// geometry and its silhouette stay sharp. Default 0 (left out of the JSON).
    #[serde(skip_serializing_if = "is_zero")]
    pub edge_radius: f32,
    /// Rounding also blends in other parts within the radius, not only the same part. Default false (left out of
    /// the JSON).
    #[serde(skip_serializing_if = "std::ops::Not::not")]
    pub edge_other_parts: bool,
    /// Fibres grown per square centimetre of the part's surface; 0 grows none. Default 0.
    #[serde(skip_serializing_if = "crate::fibres::skip::density")]
    pub fibre_density: f32,
    /// Fibre length in metres. Default 0.004.
    #[serde(skip_serializing_if = "crate::fibres::skip::length")]
    pub fibre_length: f32,
    /// Fibre thickness at the root in metres. Default 0.0001.
    #[serde(skip_serializing_if = "crate::fibres::skip::root_width")]
    pub fibre_root_width: f32,
    /// Fibre thickness at the tip in metres. Default 0.00004.
    #[serde(skip_serializing_if = "crate::fibres::skip::tip_width")]
    pub fibre_tip_width: f32,
    /// How far fibres lean toward `fibre_comb_direction`, 0 (along the normal) to 1 (nearly flat). Default 0.
    #[serde(skip_serializing_if = "crate::fibres::skip::zero")]
    pub fibre_comb: f32,
    /// World direction the fibres are combed toward. Default (0, -1, 0).
    #[serde(skip_serializing_if = "crate::fibres::skip::comb_direction")]
    pub fibre_comb_direction: [f32; 3],
    /// Random spread of direction and length, 0..1. Default 0.15.
    #[serde(skip_serializing_if = "crate::fibres::skip::randomness")]
    pub fibre_randomness: f32,
    /// How strongly fibres wind about their growth direction, 0..1. Default 0.
    #[serde(skip_serializing_if = "crate::fibres::skip::zero")]
    pub fibre_curl: f32,
    /// How strongly neighbouring fibre tips gather into clumps, 0..1. Default 0.
    #[serde(skip_serializing_if = "crate::fibres::skip::zero")]
    pub fibre_clumping: f32,
    /// Fibres take `fibre_color` (true) or the base colour (false). Default false.
    #[serde(skip_serializing_if = "crate::fibres::skip::no")]
    pub fibre_own_color: bool,
    /// Fibre colour when `fibre_own_color` is on. Default 0.8 grey.
    #[serde(with = "ser::rgb", skip_serializing_if = "crate::fibres::skip::color")]
    pub fibre_color: Rgb,
    /// Longitudinal roughness of the fibre surface, 0..1. Default 0.3.
    #[serde(skip_serializing_if = "crate::fibres::skip::roughness")]
    pub fibre_roughness: f32,
    /// Azimuthal roughness of the fibre surface, 0..1. Default 0.6.
    #[serde(skip_serializing_if = "crate::fibres::skip::radial_roughness")]
    pub fibre_radial_roughness: f32,
    /// Seed of the fibre growth. Default 0.
    #[serde(skip_serializing_if = "crate::fibres::skip::seed")]
    pub fibre_seed: u32,
}

fn is_black(c: &Rgb) -> bool {
    c.r == 0.0 && c.g == 0.0 && c.b == 0.0
}

fn is_zero(v: &f32) -> bool {
    *v == 0.0
}

fn is_zero_u32(v: &u32) -> bool {
    *v == 0
}

const MAX_MEDIUM_PRIORITY: u32 = 1000;

impl Default for SurfaceParams {
    fn default() -> Self {
        Self {
            base_weight: 1.0,
            base_color: Rgb::new(0.8, 0.8, 0.8),
            base_metalness: 0.0,
            base_diffuse_roughness: 0.0,
            specular_weight: 1.0,
            specular_color: Rgb::WHITE,
            specular_roughness: 0.3,
            specular_ior: 1.5,
            specular_roughness_anisotropy: 0.0,
            transmission_weight: 0.0,
            transmission_color: Rgb::WHITE,
            transmission_depth: 0.0,
            transmission_dispersion_scale: 0.0,
            transmission_dispersion_abbe_number: 20.0,
            subsurface_weight: 0.0,
            subsurface_color: Rgb::new(0.8, 0.8, 0.8),
            subsurface_radius: 0.01,
            subsurface_radius_scale: Rgb::new(1.0, 0.5, 0.25),
            coat_weight: 0.0,
            coat_color: Rgb::WHITE,
            coat_roughness: 0.0,
            coat_ior: 1.6,
            coat_darkening: 1.0,
            fuzz_weight: 0.0,
            fuzz_color: Rgb::WHITE,
            fuzz_roughness: 0.5,
            thin_film_weight: 0.0,
            thin_film_thickness: 0.5,
            thin_film_ior: 1.4,
            emission_luminance: 0.0,
            emission_color: Rgb::WHITE,
            geometry_opacity: 1.0,
            geometry_thin_walled: false,
            transmission_scatter: Rgb::BLACK,
            transmission_scatter_anisotropy: 0.0,
            subsurface_scatter_anisotropy: 0.0,
            medium_priority: 0,
            edge_radius: 0.0,
            edge_other_parts: false,
            fibre_density: 0.0,
            fibre_length: crate::fibres::DEFAULT_LENGTH,
            fibre_root_width: crate::fibres::DEFAULT_ROOT_WIDTH,
            fibre_tip_width: crate::fibres::DEFAULT_TIP_WIDTH,
            fibre_comb: 0.0,
            fibre_comb_direction: crate::fibres::DEFAULT_COMB_DIRECTION,
            fibre_randomness: crate::fibres::DEFAULT_RANDOMNESS,
            fibre_curl: 0.0,
            fibre_clumping: 0.0,
            fibre_own_color: false,
            fibre_color: crate::fibres::DEFAULT_COLOR,
            fibre_roughness: crate::fibres::DEFAULT_ROUGHNESS,
            fibre_radial_roughness: crate::fibres::DEFAULT_RADIAL_ROUGHNESS,
            fibre_seed: 0,
        }
    }
}

fn colour(field: &str, c: Rgb, max: f32) -> Result<()> {
    for v in [c.r, c.g, c.b] {
        if !(v.is_finite() && v >= 0.0 && v <= max) {
            return Err(SceneError::value(field, format!("component {v} is outside 0..{max}")));
        }
    }
    Ok(())
}

/// Parameter fields the JSON leaves out at their defaults, so a default block's keys do not name them.
pub const PARAMS_LEFT_OUT_AT_DEFAULT: [&str; 20] = [
    "transmission_scatter",
    "transmission_scatter_anisotropy",
    "subsurface_scatter_anisotropy",
    "medium_priority",
    "edge_radius",
    "edge_other_parts",
    "fibre_density",
    "fibre_length",
    "fibre_root_width",
    "fibre_tip_width",
    "fibre_comb",
    "fibre_comb_direction",
    "fibre_randomness",
    "fibre_curl",
    "fibre_clumping",
    "fibre_own_color",
    "fibre_color",
    "fibre_roughness",
    "fibre_radial_roughness",
    "fibre_seed",
];

impl SurfaceParams {
    /// True when `name` is a parameter field.
    pub fn is_field(name: &str) -> bool {
        PARAMS_LEFT_OUT_AT_DEFAULT.contains(&name)
            || serde_json::to_value(SurfaceParams::default()).ok().is_some_and(|v| v.get(name).is_some())
    }

    /// Checks every parameter against its documented range.
    pub fn validate(&self) -> Result<()> {
        for (f, v) in [
            ("base_weight", self.base_weight),
            ("base_metalness", self.base_metalness),
            ("base_diffuse_roughness", self.base_diffuse_roughness),
            ("specular_weight", self.specular_weight),
            ("specular_roughness", self.specular_roughness),
            ("specular_roughness_anisotropy", self.specular_roughness_anisotropy),
            ("transmission_weight", self.transmission_weight),
            ("transmission_dispersion_scale", self.transmission_dispersion_scale),
            ("subsurface_weight", self.subsurface_weight),
            ("coat_weight", self.coat_weight),
            ("coat_roughness", self.coat_roughness),
            ("coat_darkening", self.coat_darkening),
            ("fuzz_weight", self.fuzz_weight),
            ("fuzz_roughness", self.fuzz_roughness),
            ("thin_film_weight", self.thin_film_weight),
            ("geometry_opacity", self.geometry_opacity),
        ] {
            range(f, v, 0.0, 1.0)?;
        }
        range("specular_ior", self.specular_ior, 1.0, 4.0)?;
        range("coat_ior", self.coat_ior, 1.0, 3.0)?;
        range("thin_film_ior", self.thin_film_ior, 1.0, 3.0)?;
        range("thin_film_thickness", self.thin_film_thickness, 0.0, 10.0)?;
        range("transmission_dispersion_abbe_number", self.transmission_dispersion_abbe_number, 1.0, 200.0)?;
        non_negative("transmission_depth", self.transmission_depth)?;
        non_negative("subsurface_radius", self.subsurface_radius)?;
        non_negative("emission_luminance", self.emission_luminance)?;
        range("edge_radius", self.edge_radius, 0.0, 1.0)?;
        colour("base_color", self.base_color, 1.0)?;
        colour("specular_color", self.specular_color, 1.0)?;
        colour("transmission_color", self.transmission_color, 1.0)?;
        colour("subsurface_color", self.subsurface_color, 1.0)?;
        colour("subsurface_radius_scale", self.subsurface_radius_scale, 1.0e3)?;
        colour("coat_color", self.coat_color, 1.0)?;
        colour("fuzz_color", self.fuzz_color, 1.0)?;
        colour("emission_color", self.emission_color, 1.0e3)?;
        colour("transmission_scatter", self.transmission_scatter, 1.0e3)?;
        range("transmission_scatter_anisotropy", self.transmission_scatter_anisotropy, -1.0, 1.0)?;
        range("subsurface_scatter_anisotropy", self.subsurface_scatter_anisotropy, -1.0, 1.0)?;
        if self.medium_priority > MAX_MEDIUM_PRIORITY {
            return Err(SceneError::value("medium_priority", format!("{} is above {MAX_MEDIUM_PRIORITY}", self.medium_priority)));
        }
        crate::fibres::validate(self)?;
        Ok(())
    }
}

/// What a texture map drives.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TextureRole {
    /// Base colour (sRGB encoded by default).
    #[default]
    BaseColour,
    /// Specular roughness.
    Roughness,
    /// Metalness.
    Metalness,
    /// Tangent-space normal map.
    Normal,
    /// Height for bump.
    Bump,
    /// Coverage.
    Opacity,
    /// Emission colour.
    Emission,
    /// Combined occlusion, roughness, metalness (glTF layout).
    OcclusionRoughnessMetalness,
    /// Anything else.
    Other,
}

/// Reference to an image file used by materials.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct TextureRef {
    /// File path, relative to the project or absolute.
    pub path: String,
    /// Map role.
    pub role: TextureRole,
    /// UV set index.
    pub uv_set: u32,
    /// Optional colour-space override (for example "srgb" or "linear").
    pub colour_space: Option<String>,
}

impl TextureRef {
    /// Checks the reference.
    pub fn validate(&self) -> Result<()> {
        if self.path.trim().is_empty() {
            return Err(SceneError::value("texture.path", "must not be empty"));
        }
        Ok(())
    }
}

/// A material: name, catalogue type and one surface parameter block.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Material {
    /// Display name.
    pub name: String,
    /// Catalogue type id (generic, plastic, metal, glass, paint, ...); decides which controls the UI shows.
    pub type_id: String,
    /// Surface parameters.
    pub params: SurfaceParams,
    /// Textures this material uses.
    #[serde(with = "ser::key_vec")]
    pub textures: Vec<TextureKey>,
    /// Image textures driving inputs, by input (left out of the JSON when empty).
    #[serde(skip_serializing_if = "BTreeMap::is_empty")]
    pub slots: BTreeMap<MaterialInput, TextureSlot>,
    /// Node graph whose outputs drive inputs over slots and constants (left out of the JSON when absent).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub graph: Option<Box<MaterialGraph>>,
    /// Images projected onto the parts, drawn in order over slots and graph (left out of the JSON when empty).
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub labels: Vec<Label>,
}

/// Every field a material's JSON may hold, including those left out when empty (for readers that keep unknown
/// fields apart).
pub const MATERIAL_FIELDS: [&str; 7] = ["name", "type_id", "params", "textures", "slots", "graph", "labels"];

impl Default for Material {
    fn default() -> Self {
        Self {
            name: "Material".into(),
            type_id: "generic".into(),
            params: SurfaceParams::default(),
            textures: Vec::new(),
            slots: BTreeMap::new(),
            graph: None,
            labels: Vec::new(),
        }
    }
}

impl Material {
    /// Material with a name, type and parameters.
    pub fn new(name: impl Into<String>, type_id: impl Into<String>, params: SurfaceParams) -> Self {
        Self { name: name.into(), type_id: type_id.into(), params, ..Default::default() }
    }

    /// Every texture key the material refers to (list, slots and graph), sorted and unique.
    pub fn texture_keys(&self) -> Vec<TextureKey> {
        let mut v: Vec<TextureKey> = self.textures.clone();
        v.extend(self.slots.values().map(|s| s.texture));
        if let Some(g) = &self.graph {
            v.extend(g.texture_keys());
        }
        v.extend(self.labels.iter().filter_map(|l| l.texture));
        v.sort_unstable();
        v.dedup();
        v
    }

    /// Checks slots and graph against the document's textures.
    pub fn validate_refs(&self, textures: &BTreeMap<TextureKey, TextureRef>) -> Result<()> {
        if let Some(t) = self.texture_keys().into_iter().find(|t| !textures.contains_key(t)) {
            return Err(SceneError::UnknownTexture(t));
        }
        if let Some(g) = &self.graph {
            g.validate(textures)?;
        }
        Ok(())
    }

    /// Rewrites texture keys in the list, slots and graph; slots whose texture maps to `None` are dropped.
    pub fn map_textures(&mut self, f: impl Fn(TextureKey) -> Option<TextureKey>) {
        self.textures = self.textures.iter().filter_map(|t| f(*t)).collect();
        self.slots.retain(|_, s| match f(s.texture) {
            Some(t) => {
                s.texture = t;
                true
            }
            None => false,
        });
        if let Some(g) = &mut self.graph {
            g.map_textures(&f);
        }
        for l in &mut self.labels {
            l.texture = l.texture.and_then(&f);
        }
    }

    /// Checks parameters and name.
    pub fn validate(&self) -> Result<()> {
        if self.type_id.trim().is_empty() {
            return Err(SceneError::value("material.type_id", "must not be empty"));
        }
        if self.textures.iter().any(|t| !t.is_some()) {
            return Err(SceneError::value("material.textures", "contains the zero key"));
        }
        for (input, slot) in &self.slots {
            slot.validate(*input)?;
        }
        validate_labels(&self.labels)?;
        self.params.validate()
    }
}
