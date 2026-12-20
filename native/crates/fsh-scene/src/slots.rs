use crate::error::{Result, SceneError};
use crate::material::SurfaceParams;
use crate::ser;
use fsh_core::TextureKey;
use fsh_materials::{ColourSpace, Field, Filter, Wrap, MAX_UV_SETS};
use serde::{Deserialize, Serialize};

/// A material input a texture slot or a graph output can drive (SurfaceParams field names plus geometry inputs).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum MaterialInput {
    /// `base_weight`.
    BaseWeight,
    /// `base_color`.
    BaseColor,
    /// `base_metalness`.
    BaseMetalness,
    /// `base_diffuse_roughness`.
    BaseDiffuseRoughness,
    /// `specular_weight`.
    SpecularWeight,
    /// `specular_color`.
    SpecularColor,
    /// `specular_roughness`.
    SpecularRoughness,
    /// `specular_ior`.
    SpecularIor,
    /// `specular_roughness_anisotropy`.
    SpecularRoughnessAnisotropy,
    /// `transmission_weight`.
    TransmissionWeight,
    /// `transmission_color`.
    TransmissionColor,
    /// `coat_weight`.
    CoatWeight,
    /// `coat_color`.
    CoatColor,
    /// `coat_roughness`.
    CoatRoughness,
    /// `coat_ior`.
    CoatIor,
    /// `fuzz_weight`.
    FuzzWeight,
    /// `fuzz_color`.
    FuzzColor,
    /// `fuzz_roughness`.
    FuzzRoughness,
    /// `emission_color` (scaled by `emission_luminance`).
    EmissionColor,
    /// `geometry_opacity`.
    GeometryOpacity,
    /// Shading normal (tangent-space normal map, or a graph normal).
    Normal,
    /// Bump height (slots only; graphs use a bump node).
    Bump,
    /// Displacement height (stored; not applied per hit).
    Displacement,
    /// `subsurface_weight`.
    SubsurfaceWeight,
    /// `subsurface_color`.
    SubsurfaceColor,
    /// `subsurface_radius_scale` (three numbers, read as data).
    SubsurfaceRadiusScale,
}

impl MaterialInput {
    /// Every input in order.
    pub const ALL: [MaterialInput; 26] = [
        MaterialInput::BaseWeight,
        MaterialInput::BaseColor,
        MaterialInput::BaseMetalness,
        MaterialInput::BaseDiffuseRoughness,
        MaterialInput::SpecularWeight,
        MaterialInput::SpecularColor,
        MaterialInput::SpecularRoughness,
        MaterialInput::SpecularIor,
        MaterialInput::SpecularRoughnessAnisotropy,
        MaterialInput::TransmissionWeight,
        MaterialInput::TransmissionColor,
        MaterialInput::CoatWeight,
        MaterialInput::CoatColor,
        MaterialInput::CoatRoughness,
        MaterialInput::CoatIor,
        MaterialInput::FuzzWeight,
        MaterialInput::FuzzColor,
        MaterialInput::FuzzRoughness,
        MaterialInput::EmissionColor,
        MaterialInput::GeometryOpacity,
        MaterialInput::Normal,
        MaterialInput::Bump,
        MaterialInput::Displacement,
        MaterialInput::SubsurfaceWeight,
        MaterialInput::SubsurfaceColor,
        MaterialInput::SubsurfaceRadiusScale,
    ];

    /// Inputs that accept a texture slot.
    pub const SLOTTABLE: [MaterialInput; 17] = [
        MaterialInput::BaseColor,
        MaterialInput::SpecularRoughness,
        MaterialInput::BaseMetalness,
        MaterialInput::SpecularWeight,
        MaterialInput::CoatWeight,
        MaterialInput::CoatRoughness,
        MaterialInput::EmissionColor,
        MaterialInput::GeometryOpacity,
        MaterialInput::Normal,
        MaterialInput::Bump,
        MaterialInput::Displacement,
        MaterialInput::SubsurfaceWeight,
        MaterialInput::SubsurfaceColor,
        MaterialInput::SubsurfaceRadiusScale,
        MaterialInput::FuzzWeight,
        MaterialInput::FuzzColor,
        MaterialInput::FuzzRoughness,
    ];

    /// True when a texture slot may drive this input.
    pub fn slottable(self) -> bool {
        Self::SLOTTABLE.contains(&self)
    }

    /// JSON name.
    pub fn name(self) -> &'static str {
        match self {
            MaterialInput::BaseWeight => "base_weight",
            MaterialInput::BaseColor => "base_color",
            MaterialInput::BaseMetalness => "base_metalness",
            MaterialInput::BaseDiffuseRoughness => "base_diffuse_roughness",
            MaterialInput::SpecularWeight => "specular_weight",
            MaterialInput::SpecularColor => "specular_color",
            MaterialInput::SpecularRoughness => "specular_roughness",
            MaterialInput::SpecularIor => "specular_ior",
            MaterialInput::SpecularRoughnessAnisotropy => "specular_roughness_anisotropy",
            MaterialInput::TransmissionWeight => "transmission_weight",
            MaterialInput::TransmissionColor => "transmission_color",
            MaterialInput::CoatWeight => "coat_weight",
            MaterialInput::CoatColor => "coat_color",
            MaterialInput::CoatRoughness => "coat_roughness",
            MaterialInput::CoatIor => "coat_ior",
            MaterialInput::FuzzWeight => "fuzz_weight",
            MaterialInput::FuzzColor => "fuzz_color",
            MaterialInput::FuzzRoughness => "fuzz_roughness",
            MaterialInput::EmissionColor => "emission_color",
            MaterialInput::GeometryOpacity => "geometry_opacity",
            MaterialInput::Normal => "normal",
            MaterialInput::Bump => "bump",
            MaterialInput::Displacement => "displacement",
            MaterialInput::SubsurfaceWeight => "subsurface_weight",
            MaterialInput::SubsurfaceColor => "subsurface_color",
            MaterialInput::SubsurfaceRadiusScale => "subsurface_radius_scale",
        }
    }

    /// Input by JSON name.
    pub fn parse(s: &str) -> Option<MaterialInput> {
        Self::ALL.iter().copied().find(|i| i.name() == s)
    }

    /// True for colour inputs.
    pub fn is_colour(self) -> bool {
        matches!(
            self,
            MaterialInput::BaseColor
                | MaterialInput::SpecularColor
                | MaterialInput::TransmissionColor
                | MaterialInput::CoatColor
                | MaterialInput::FuzzColor
                | MaterialInput::EmissionColor
                | MaterialInput::SubsurfaceColor
                | MaterialInput::SubsurfaceRadiusScale
        )
    }

    /// True for three-component inputs read as data, not as a colour (the subsurface radius scale).
    pub fn is_data_triple(self) -> bool {
        self == MaterialInput::SubsurfaceRadiusScale
    }

    /// Program field written for this input (bump writes the normal).
    pub fn field(self) -> Field {
        match self {
            MaterialInput::BaseWeight => Field::BaseWeight,
            MaterialInput::BaseColor => Field::BaseColor,
            MaterialInput::BaseMetalness => Field::BaseMetalness,
            MaterialInput::BaseDiffuseRoughness => Field::BaseDiffuseRoughness,
            MaterialInput::SpecularWeight => Field::SpecularWeight,
            MaterialInput::SpecularColor => Field::SpecularColor,
            MaterialInput::SpecularRoughness => Field::SpecularRoughness,
            MaterialInput::SpecularIor => Field::SpecularIor,
            MaterialInput::SpecularRoughnessAnisotropy => Field::SpecularAnisotropy,
            MaterialInput::TransmissionWeight => Field::TransmissionWeight,
            MaterialInput::TransmissionColor => Field::TransmissionColor,
            MaterialInput::CoatWeight => Field::CoatWeight,
            MaterialInput::CoatColor => Field::CoatColor,
            MaterialInput::CoatRoughness => Field::CoatRoughness,
            MaterialInput::CoatIor => Field::CoatIor,
            MaterialInput::FuzzWeight => Field::FuzzWeight,
            MaterialInput::FuzzColor => Field::FuzzColor,
            MaterialInput::FuzzRoughness => Field::FuzzRoughness,
            MaterialInput::EmissionColor => Field::Emission,
            MaterialInput::GeometryOpacity => Field::Opacity,
            MaterialInput::Normal | MaterialInput::Bump => Field::Normal,
            MaterialInput::Displacement => Field::Displacement,
            MaterialInput::SubsurfaceWeight => Field::SubsurfaceWeight,
            MaterialInput::SubsurfaceColor => Field::SubsurfaceColor,
            MaterialInput::SubsurfaceRadiusScale => Field::SubsurfaceRadiusScale,
        }
    }

    /// The constant value of this input in a parameter block (rgb, alpha 1; scalars splatted; geometry inputs 0).
    pub fn constant(self, p: &SurfaceParams) -> [f32; 4] {
        let c = |c: fsh_core::Rgb| [c.r, c.g, c.b, 1.0];
        let s = |v: f32| [v, v, v, 1.0];
        match self {
            MaterialInput::BaseWeight => s(p.base_weight),
            MaterialInput::BaseColor => c(p.base_color),
            MaterialInput::BaseMetalness => s(p.base_metalness),
            MaterialInput::BaseDiffuseRoughness => s(p.base_diffuse_roughness),
            MaterialInput::SpecularWeight => s(p.specular_weight),
            MaterialInput::SpecularColor => c(p.specular_color),
            MaterialInput::SpecularRoughness => s(p.specular_roughness),
            MaterialInput::SpecularIor => s(p.specular_ior),
            MaterialInput::SpecularRoughnessAnisotropy => s(p.specular_roughness_anisotropy),
            MaterialInput::TransmissionWeight => s(p.transmission_weight),
            MaterialInput::TransmissionColor => c(p.transmission_color),
            MaterialInput::CoatWeight => s(p.coat_weight),
            MaterialInput::CoatColor => c(p.coat_color),
            MaterialInput::CoatRoughness => s(p.coat_roughness),
            MaterialInput::CoatIor => s(p.coat_ior),
            MaterialInput::FuzzWeight => s(p.fuzz_weight),
            MaterialInput::FuzzColor => c(p.fuzz_color),
            MaterialInput::FuzzRoughness => s(p.fuzz_roughness),
            MaterialInput::EmissionColor => c(p.emission_color),
            MaterialInput::GeometryOpacity => s(p.geometry_opacity),
            MaterialInput::Normal => [0.5, 0.5, 1.0, 1.0],
            MaterialInput::Bump | MaterialInput::Displacement => [0.0, 0.0, 0.0, 1.0],
            MaterialInput::SubsurfaceWeight => s(p.subsurface_weight),
            MaterialInput::SubsurfaceColor => c(p.subsurface_color),
            MaterialInput::SubsurfaceRadiusScale => c(p.subsurface_radius_scale),
        }
    }
}

/// How a slot finds its texture coordinate.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum MapProjection {
    /// A mesh uv set.
    Uv {
        /// Uv set index (0..4).
        #[serde(default)]
        set: u32,
    },
    /// Three axis planes blended by the normal (triplanar).
    Box {
        /// Blend width, 0 (hard seams) to 1.
        #[serde(default = "half")]
        blend: f32,
    },
    /// Along object Z onto the XY plane.
    Planar,
    /// Around object Y.
    Cylindrical,
    /// Around the object origin.
    Spherical,
}

fn half() -> f32 {
    0.5
}

impl Default for MapProjection {
    fn default() -> Self {
        MapProjection::Uv { set: 0 }
    }
}

/// Space a projection reads positions in.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CoordSpace {
    /// Object space: the pattern moves with the part.
    #[default]
    Object,
    /// World space.
    World,
}

/// Offset, scale and rotation applied to texture coordinates: `uv' = R(rotation) * (uv * scale) + offset`.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct UvTransform {
    /// Added after rotation.
    pub offset: [f32; 2],
    /// Repeats per uv unit, or per metre for projections.
    pub scale: [f32; 2],
    /// Radians, counter-clockwise.
    pub rotation: f32,
    /// Space projections read positions in.
    pub space: CoordSpace,
}

impl Default for UvTransform {
    fn default() -> Self {
        Self { offset: [0.0, 0.0], scale: [1.0, 1.0], rotation: 0.0, space: CoordSpace::Object }
    }
}

impl UvTransform {
    /// Checks the values are finite.
    pub fn validate(&self, field: &str) -> Result<()> {
        if !(self.offset.iter().chain(&self.scale).all(|v| v.is_finite()) && self.rotation.is_finite()) {
            return Err(SceneError::value(field, "offset, scale and rotation must be finite"));
        }
        Ok(())
    }

    /// Program constants `(sx, sy, cos, sin, ox, oy)`.
    pub fn consts(&self) -> [f32; 6] {
        let (s, c) = self.rotation.sin_cos();
        [self.scale[0], self.scale[1], c, s, self.offset[0], self.offset[1]]
    }

    /// True when the transform changes nothing.
    pub fn is_identity(&self) -> bool {
        self.offset == [0.0, 0.0] && self.scale == [1.0, 1.0] && self.rotation == 0.0
    }
}

/// Which texel channel a scalar input reads.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Channel {
    /// All three colour channels; number inputs read their ACEScg luminance (equal to the value on grey maps).
    #[default]
    Rgb,
    /// Red.
    R,
    /// Green.
    G,
    /// Blue.
    B,
    /// Alpha.
    A,
    /// ACEScg luminance of rgb.
    Luminance,
}

/// An image texture driving one material input.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct TextureSlot {
    /// Document texture.
    #[serde(with = "ser::key")]
    pub texture: TextureKey,
    /// Coordinate source.
    pub projection: MapProjection,
    /// Coordinate transform.
    pub transform: UvTransform,
    /// Wrapping outside 0..1.
    pub wrap: Wrap,
    /// Filtering.
    pub filter: Filter,
    /// Colour space override; by default sRGB for colour inputs and data otherwise.
    pub colour_space: Option<ColourSpace>,
    /// Channel scalar inputs read.
    pub channel: Channel,
    /// Scalar inputs: value = range[0] + t * (range[1] - range[0]).
    pub range: [f32; 2],
    /// Scalar inputs: t = 1 - t before the range.
    pub invert: bool,
    /// Multiply by the input's constant value (glTF factor semantics).
    pub multiply: bool,
    /// Normal: tangent xy scale; bump: metres of height per unit; displacement: metres per unit.
    pub strength: f32,
    /// Normal: the green channel points down (DirectX convention).
    pub flip_y: bool,
    /// Value when the image is missing; the input's constant when absent.
    pub fallback: Option<[f32; 4]>,
}

impl Default for TextureSlot {
    fn default() -> Self {
        Self {
            texture: TextureKey::NONE,
            projection: MapProjection::default(),
            transform: UvTransform::default(),
            wrap: Wrap::Repeat,
            filter: Filter::Trilinear,
            colour_space: None,
            channel: Channel::Rgb,
            range: [0.0, 1.0],
            invert: false,
            multiply: false,
            strength: 1.0,
            flip_y: false,
            fallback: None,
        }
    }
}

impl TextureSlot {
    /// Default slot for an input (bump strength 1 mm).
    pub fn for_input(input: MaterialInput, texture: TextureKey) -> Self {
        let strength = match input {
            MaterialInput::Bump => 0.001,
            MaterialInput::Displacement => 0.01,
            _ => 1.0,
        };
        Self { texture, strength, ..Default::default() }
    }

    /// Checks values against their ranges.
    pub fn validate(&self, input: MaterialInput) -> Result<()> {
        let f = |s: &str| format!("slots.{}.{s}", input.name());
        if !input.slottable() {
            return Err(SceneError::value(f("input"), "takes no texture slot"));
        }
        if !self.texture.is_some() {
            return Err(SceneError::value(f("texture"), "must name a texture"));
        }
        validate_projection(&self.projection, &f("projection"))?;
        self.transform.validate(&f("transform"))?;
        if !self.range.iter().all(|v| v.is_finite()) {
            return Err(SceneError::value(f("range"), "must be finite"));
        }
        if !self.strength.is_finite() || self.strength.abs() > 1.0e3 {
            return Err(SceneError::value(f("strength"), "must be finite and at most 1000 in size"));
        }
        if self.fallback.is_some_and(|c| !c.iter().all(|v| v.is_finite())) {
            return Err(SceneError::value(f("fallback"), "must be finite"));
        }
        Ok(())
    }

    /// Colour space used: the override, else sRGB for colour inputs and data otherwise.
    pub fn colour_space_for(&self, input: MaterialInput, hint: Option<&str>) -> ColourSpace {
        let colour = input.is_colour() && !input.is_data_triple();
        self.colour_space.or_else(|| if colour { hint.and_then(ColourSpace::parse) } else { None }).unwrap_or(
            if colour {
                ColourSpace::Srgb
            } else {
                ColourSpace::Data
            },
        )
    }
}

/// Checks a projection's numbers.
pub fn validate_projection(p: &MapProjection, field: &str) -> Result<()> {
    match p {
        MapProjection::Uv { set } if *set as usize >= MAX_UV_SETS => {
            Err(SceneError::value(field, format!("uv set {set} is outside 0..{}", MAX_UV_SETS - 1)))
        }
        MapProjection::Box { blend } if !(blend.is_finite() && (0.0..=1.0).contains(blend)) => {
            Err(SceneError::value(field, "blend must be within 0..1"))
        }
        _ => Ok(()),
    }
}
