//! Lighting beyond the light shapes: spread, edge softness and IES references of area and point lights, light and
//! shadow linking, environment pins, the finite dome, the backplate and the background image, the IES table the
//! tracers sample, and studio presets.

pub mod commands;
pub mod eval;
mod ies;
pub(crate) mod schema;
pub(crate) mod snapshot;
pub mod studio;
pub mod studio_lights;

pub use ies::{IesTable, IES_HORIZONTAL, IES_VERTICAL};
pub use snapshot::{
    resolve_links, InstanceMask, RenderBackgroundImage, RenderBackplate, RenderDome, RenderIes, RenderIesProfile,
    RenderIesScale, RenderLightLinks, RenderLighting, RenderPin,
};

use crate::error::{finite, non_negative, range, Result, SceneError};
use crate::node::LightColour;
use crate::ser;
use fsh_core::math::{smoothstep, PI};
use fsh_core::{NodeId, TextureKey, Vec3};
use serde::{Deserialize, Serialize};

/// Spread of a Lambertian area light, degrees.
pub const FULL_SPREAD: f32 = 180.0;
/// Spreads below this behave as this many degrees.
pub const MIN_SPREAD: f32 = 1.0;
/// Most node ids one link list holds.
pub const MAX_LINKS: usize = 4096;
/// Most pins an environment holds.
pub const MAX_PINS: usize = 32;

/// Exponent n of the `cos^n` spread profile of a rect or disc light: 0 at 180 degrees, otherwise the n for which the
/// radiance at half the spread angle is half the on-axis radiance.
pub fn spread_exponent(spread_degrees: f32) -> f32 {
    if spread_degrees.is_nan() || spread_degrees >= FULL_SPREAD {
        return 0.0;
    }
    let half = (spread_degrees.max(MIN_SPREAD) * 0.5).to_radians();
    0.5f32.ln() / half.cos().ln()
}

/// Flux of a unit on-axis-radiance, unit-area emitter with the `cos^n` profile, over one side: `2 pi / (n + 2)`.
pub fn spread_flux_factor(n: f32) -> f32 {
    2.0 * PI / (n + 2.0)
}

/// Edge weight across a rectangle light at normalised coordinates `s`, `t` in -1..1 (the rim at plus or minus 1).
pub fn edge_weight_rect(s: f32, t: f32, softness: f32) -> f32 {
    if softness <= 0.0 {
        return 1.0;
    }
    smoothstep(0.0, softness, 1.0 - s.abs()) * smoothstep(0.0, softness, 1.0 - t.abs())
}

/// Edge weight across a disc light at normalised radius `r` in 0..1.
pub fn edge_weight_disc(r: f32, softness: f32) -> f32 {
    if softness <= 0.0 {
        return 1.0;
    }
    smoothstep(0.0, softness, 1.0 - r)
}

/// Mean of the edge weight over a rectangle: `(1 - e/2)^2`.
pub fn edge_mean_rect(softness: f32) -> f32 {
    let m = 1.0 - 0.5 * softness;
    m * m
}

/// Mean of the edge weight over a disc's area: `1 - e + 0.3 e^2`.
pub fn edge_mean_disc(softness: f32) -> f32 {
    1.0 - softness + 0.3 * softness * softness
}

/// How an IES profile's intensities are scaled.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum IesIntensity {
    /// The light's `power` and `unit` set the strength; the profile gives only the shape.
    #[default]
    Power,
    /// The file's own candela values (times its multipliers) are the strength; `power` is not used.
    File,
}

/// An IES (LM-63) profile on a point or spot light: a document texture holding the `.ies` file.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct IesRef {
    /// Document texture whose path names the file (`fshot:textures/<sha256-32>.ies` when embedded).
    #[serde(with = "ser::key")]
    pub texture: TextureKey,
    /// Multiplier on the intensity, 0..1000000. Default 1.
    #[serde(default = "one")]
    pub multiplier: f32,
    /// Turn of the profile about the light's axis in radians (counter-clockwise seen from behind the light).
    #[serde(default)]
    pub rotation: f32,
    /// Strength from the light's power or from the file.
    #[serde(default)]
    pub intensity: IesIntensity,
}

fn one() -> f32 {
    1.0
}

impl IesRef {
    /// Checks the multiplier and rotation.
    pub fn validate(&self) -> Result<()> {
        if !self.texture.is_some() {
            return Err(SceneError::value("light.ies.texture", "must not be the zero key"));
        }
        range("light.ies.multiplier", self.multiplier, 0.0, 1.0e6)?;
        finite("light.ies.rotation", self.rotation)
    }
}

/// Node ids as numbers or decimal strings.
pub(crate) mod lenient_keys {
    use fsh_core::DocKey;
    use serde::{Deserialize, Deserializer, Serializer};

    #[derive(Deserialize)]
    #[serde(untagged)]
    enum Raw {
        Num(u64),
        Text(String),
    }

    pub fn serialize<K: DocKey, S: Serializer>(k: &[K], s: S) -> Result<S::Ok, S::Error> {
        s.collect_seq(k.iter().map(|k| k.raw()))
    }

    pub fn deserialize<'de, K: DocKey, D: Deserializer<'de>>(d: D) -> Result<Vec<K>, D::Error> {
        let raw = Vec::<Raw>::deserialize(d)?;
        raw.into_iter()
            .map(|r| match r {
                Raw::Num(n) => Ok(K::from_raw(n)),
                Raw::Text(t) => t.trim().parse::<u64>().map(K::from_raw).map_err(serde::de::Error::custom),
            })
            .collect()
    }
}

/// Light and shadow linking of one light. A listed node stands for itself and every descendant, resolved when the
/// document is flattened. A part is lit when `include` is empty or reaches it, and `exclude` does not; its geometry
/// blocks this light's shadow rays when `shadow_include` is empty or reaches it, and `shadow_exclude` does not.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct LightLinks {
    /// Only these subtrees are lit (empty: every part).
    #[serde(with = "lenient_keys", skip_serializing_if = "Vec::is_empty")]
    pub include: Vec<NodeId>,
    /// These subtrees are not lit.
    #[serde(with = "lenient_keys", skip_serializing_if = "Vec::is_empty")]
    pub exclude: Vec<NodeId>,
    /// Only these subtrees cast this light's shadows (empty: every part).
    #[serde(with = "lenient_keys", skip_serializing_if = "Vec::is_empty")]
    pub shadow_include: Vec<NodeId>,
    /// These subtrees cast no shadow of this light.
    #[serde(with = "lenient_keys", skip_serializing_if = "Vec::is_empty")]
    pub shadow_exclude: Vec<NodeId>,
}

impl LightLinks {
    /// True when the light lights every part and every part casts its shadows.
    pub fn is_empty(&self) -> bool {
        self.include.is_empty() && self.exclude.is_empty() && self.shadow_include.is_empty() && self.shadow_exclude.is_empty()
    }

    /// The four lists with their names.
    pub fn lists(&self) -> [(&'static str, &Vec<NodeId>); 4] {
        [
            ("include", &self.include),
            ("exclude", &self.exclude),
            ("shadow_include", &self.shadow_include),
            ("shadow_exclude", &self.shadow_exclude),
        ]
    }

    /// One list by name.
    pub fn list_mut(&mut self, name: &str) -> Option<&mut Vec<NodeId>> {
        match name {
            "include" => Some(&mut self.include),
            "exclude" => Some(&mut self.exclude),
            "shadow_include" => Some(&mut self.shadow_include),
            "shadow_exclude" => Some(&mut self.shadow_exclude),
            _ => None,
        }
    }

    /// Rewrites every id (`None` drops it).
    pub fn map_ids(&mut self, mut f: impl FnMut(NodeId) -> Option<NodeId>) {
        for l in [&mut self.include, &mut self.exclude, &mut self.shadow_include, &mut self.shadow_exclude] {
            *l = l.iter().filter_map(|id| f(*id)).collect();
        }
    }

    /// Checks sizes and the zero key.
    pub fn validate(&self) -> Result<()> {
        for (name, list) in self.lists() {
            if list.len() > MAX_LINKS {
                return Err(SceneError::value(format!("light.links.{name}"), format!("holds more than {MAX_LINKS} ids")));
            }
            if list.iter().any(|id| !id.is_some()) {
                return Err(SceneError::value(format!("light.links.{name}"), "must not hold the zero id"));
            }
        }
        Ok(())
    }
}

/// Where a pin sits.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "mode", rename_all = "snake_case")]
pub enum PinDirection {
    /// Environment space (turns with `environment.rotation`): latitude above the horizon and longitude about +Y
    /// from -Z toward +X, radians; the direction is `(sin lon cos lat, sin lat, -cos lon cos lat)`.
    LatLong { latitude: f32, longitude: f32 },
    /// A world direction toward the pin (normalised when flattened; not turned by the environment rotation).
    World {
        #[serde(with = "ser::vec3")]
        vector: Vec3,
    },
}

impl Default for PinDirection {
    fn default() -> Self {
        PinDirection::LatLong { latitude: 0.6, longitude: 0.0 }
    }
}

/// A pin's outline on the sky, in angles.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum PinShape {
    /// Round, angular diameter in radians.
    Disc { diameter: f32 },
    /// Rectangular, angular width and height in radians.
    Rect { width: f32, height: f32 },
}

impl Default for PinShape {
    fn default() -> Self {
        PinShape::Rect { width: 0.5, height: 0.35 }
    }
}

/// A studio light painted into the environment.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct EnvPin {
    /// Unique non-zero id within the environment.
    pub id: u32,
    /// Display name.
    pub name: String,
    /// Shown at all.
    pub enabled: bool,
    /// Where it sits.
    pub direction: PinDirection,
    /// Outline.
    pub shape: PinShape,
    /// Turn about the pin's direction in radians.
    pub roll: f32,
    /// Share of each half size, 0..1, over which the radiance fades to zero at the rim.
    pub softness: f32,
    /// Radiance in nits.
    pub intensity: f32,
    /// Colour.
    pub colour: LightColour,
    /// Seen by camera rays (it lights the scene either way).
    pub camera: bool,
}

impl Default for EnvPin {
    fn default() -> Self {
        Self {
            id: 0,
            name: "Pin".into(),
            enabled: true,
            direction: PinDirection::default(),
            shape: PinShape::default(),
            roll: 0.0,
            softness: 0.2,
            intensity: 1000.0,
            colour: LightColour::default(),
            camera: true,
        }
    }
}

impl EnvPin {
    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        if self.id == 0 {
            return Err(SceneError::value("pin.id", "must not be zero"));
        }
        match self.direction {
            PinDirection::LatLong { latitude, longitude } => {
                range("pin.latitude", latitude, -fsh_core::math::HALF_PI, fsh_core::math::HALF_PI)?;
                finite("pin.longitude", longitude)?;
            }
            PinDirection::World { vector } => {
                if !vector.is_finite() || vector.length() < 1.0e-6 {
                    return Err(SceneError::value("pin.vector", "must be finite and not zero"));
                }
            }
        }
        match self.shape {
            PinShape::Disc { diameter } => range("pin.diameter", diameter, 1.0e-4, PI)?,
            PinShape::Rect { width, height } => {
                range("pin.width", width, 1.0e-4, PI)?;
                range("pin.height", height, 1.0e-4, PI)?;
            }
        }
        finite("pin.roll", self.roll)?;
        range("pin.softness", self.softness, 0.0, 1.0)?;
        range("pin.intensity", self.intensity, 0.0, 1.0e9)?;
        match self.colour {
            LightColour::Rgb { rgb } => {
                for v in [rgb.r, rgb.g, rgb.b] {
                    non_negative("pin.colour", v)?;
                }
            }
            LightColour::Kelvin { kelvin } => range("pin.colour.kelvin", kelvin, 1000.0, 40000.0)?,
        }
        Ok(())
    }

    /// Unit direction toward the pin in environment space for lat-long pins, world space for world pins.
    pub fn unit_direction(&self) -> Vec3 {
        match self.direction {
            PinDirection::LatLong { latitude, longitude } => lat_long(latitude, longitude),
            PinDirection::World { vector } => vector.normalize_or(Vec3::Y),
        }
    }
}

/// Environment-space direction of a latitude and longitude.
pub fn lat_long(latitude: f32, longitude: f32) -> Vec3 {
    let (se, ce) = latitude.sin_cos();
    let (sa, ca) = longitude.sin_cos();
    Vec3::new(sa * ce, se, -ca * ce)
}

/// Turns an environment-space direction into world space by the environment rotation about +Y.
pub fn env_to_world(d: Vec3, rotation: f32) -> Vec3 {
    let (s, c) = if rotation.is_finite() { rotation.sin_cos() } else { (0.0, 1.0) };
    Vec3::new(c * d.x + s * d.z, d.y, -s * d.x + c * d.z)
}

/// A finite environment: the image is projected onto a dome around the product instead of lying at infinity.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Dome {
    /// Radius of the dome in metres, centred on the ground under the world origin.
    pub radius: f32,
    /// Height of the projection centre above the ground in metres, 0..radius.
    pub height: f32,
    /// The part of the dome below the horizon is a flat floor at the ground height.
    pub ground: bool,
}

impl Default for Dome {
    fn default() -> Self {
        Self { radius: 20.0, height: 1.7, ground: true }
    }
}

impl Dome {
    /// Checks the sizes.
    pub fn validate(&self) -> Result<()> {
        range("dome.radius", self.radius, 1.0e-3, 1.0e6)?;
        non_negative("dome.height", self.height)?;
        if self.height >= self.radius {
            return Err(SceneError::value("dome.height", "must be less than the radius"));
        }
        Ok(())
    }
}

/// How a backplate fills the frame.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum BackplateFit {
    /// Covers the frame, keeping its aspect (cropped).
    #[default]
    Fill,
    /// Fits inside the frame, keeping its aspect; outside it the background shows.
    Fit,
    /// Stretched to the frame.
    Stretch,
}

/// An image behind the product seen only by camera rays, placed in the frame; it never lights.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Backplate {
    /// Document texture holding the picture.
    #[serde(with = "ser::key")]
    pub texture: TextureKey,
    /// Placement in the frame.
    #[serde(default)]
    pub fit: BackplateFit,
    /// Multiplier on the decoded, scene-linear texels, 0..100.
    #[serde(default = "one")]
    pub intensity: f32,
    /// Shown at all.
    #[serde(default = "yes")]
    pub enabled: bool,
}

fn yes() -> bool {
    true
}

/// An equirectangular image the camera sees instead of the lighting environment; it never lights.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct BackgroundImage {
    /// Document texture holding the image.
    #[serde(with = "ser::key")]
    pub texture: TextureKey,
    /// Turn about +Y in radians, added to `environment.rotation`.
    #[serde(default)]
    pub rotation: f32,
    /// Multiplier on the decoded, scene-linear texels, 0..100.
    #[serde(default = "one")]
    pub intensity: f32,
    /// Also seen by pure-specular chains from the camera (reflections and refractions of the background).
    #[serde(default)]
    pub reflections: bool,
    /// Shown at all.
    #[serde(default = "yes")]
    pub enabled: bool,
}

impl Backplate {
    /// Checks the values.
    pub fn validate(&self) -> Result<()> {
        if !self.texture.is_some() {
            return Err(SceneError::value("backplate.texture", "must not be the zero key"));
        }
        range("backplate.intensity", self.intensity, 0.0, 100.0)
    }
}

impl BackgroundImage {
    /// Checks the values.
    pub fn validate(&self) -> Result<()> {
        if !self.texture.is_some() {
            return Err(SceneError::value("background_image.texture", "must not be the zero key"));
        }
        finite("background_image.rotation", self.rotation)?;
        range("background_image.intensity", self.intensity, 0.0, 100.0)
    }
}

/// Checks a pin list: size, unique ids and every pin.
pub fn validate_pins(pins: &[EnvPin]) -> Result<()> {
    if pins.len() > MAX_PINS {
        return Err(SceneError::value("environment.pins", format!("holds more than {MAX_PINS} pins")));
    }
    let mut seen = std::collections::BTreeSet::new();
    for p in pins {
        p.validate()?;
        if !seen.insert(p.id) {
            return Err(SceneError::value("pin.id", format!("{} is used twice", p.id)));
        }
    }
    Ok(())
}

pub(crate) fn validate_spread(spread: f32, softness: f32) -> Result<()> {
    range("light.spread", spread, 0.0, FULL_SPREAD)?;
    range("light.edge_softness", softness, 0.0, 1.0)
}
