use crate::denoise_settings::DenoiseSettings;
use crate::error::{finite, non_negative, positive, range, Result, SceneError};
use crate::lighting::{validate_pins, Backplate, BackgroundImage, Dome, EnvPin};
use crate::motion::MotionBlur;
use crate::ser;
use crate::transport::Transport;
use fsh_core::{Rgb, TextureKey, Vec3};
use serde::{Deserialize, Serialize};

/// Camera projection.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Projection {
    /// Pinhole or thin-lens perspective.
    #[default]
    Perspective,
    /// Parallel projection; `ortho_height` sets the view height.
    Orthographic,
    /// Perspective with the sensor moved by `shift_x` and `shift_y` (fractions of its width and height), so verticals
    /// stay straight while the frame slides.
    ShiftedPerspective,
    /// Fisheye of `fisheye_fov_deg` (up to 360) with `fisheye_mapping` and `fisheye_crop`.
    Fisheye,
    /// Full sphere: 360 degrees across the image width and 180 down its height.
    Equirectangular,
    /// 360 degrees across the image width; the height follows the focal length as a perspective would.
    Cylindrical,
}

impl Projection {
    /// True for the projections the thin lens applies to (depth of field, aperture shape).
    pub fn has_lens(self) -> bool {
        matches!(self, Projection::Perspective | Projection::ShiftedPerspective)
    }
}

/// How a fisheye turns the angle off the view axis into a distance on the image.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FisheyeMapping {
    /// Distance proportional to the angle (r = f theta).
    #[default]
    Equidistant,
    /// Equal solid angles cover equal areas (r = 2 f sin(theta / 2)).
    Equisolid,
}

/// Which part of the fisheye's image circle fills the frame.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FisheyeCrop {
    /// The whole circle fits the image height; outside it is black and transparent.
    #[default]
    Circular,
    /// The circle reaches the image corners, so the frame is filled.
    FullFrame,
}

/// Outline of the lens opening.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ApertureShape {
    /// A disc.
    #[default]
    Round,
    /// A regular polygon of `aperture_blades` sides.
    Bladed,
}

/// A saved camera.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Camera {
    /// Display name.
    pub name: String,
    /// Eye position in metres.
    #[serde(with = "ser::vec3")]
    pub position: Vec3,
    /// Point looked at.
    #[serde(with = "ser::vec3")]
    pub target: Vec3,
    /// Up hint.
    #[serde(with = "ser::vec3")]
    pub up: Vec3,
    /// Lens focal length in millimetres. Default 50.
    pub focal_length_mm: f32,
    /// Sensor width in millimetres. Default 36 (full frame).
    pub sensor_width_mm: f32,
    /// Depth of field on or off.
    pub depth_of_field: bool,
    /// Aperture as an f-number. Default 5.6.
    pub f_number: f32,
    /// Focus distance in metres; 0 focuses on the target.
    pub focus_distance: f32,
    /// Projection.
    pub projection: Projection,
    /// View height in metres for orthographic projection. Default 2.
    pub ortho_height: f32,
    /// Horizontal sensor shift as a fraction of the sensor width (shifted perspective). Default 0.
    #[serde(skip_serializing_if = "camera_zero")]
    pub shift_x: f32,
    /// Vertical sensor shift as a fraction of the sensor height (shifted perspective). Default 0.
    #[serde(skip_serializing_if = "camera_zero")]
    pub shift_y: f32,
    /// Fisheye mapping. Default equidistant.
    #[serde(skip_serializing_if = "camera_default")]
    pub fisheye_mapping: FisheyeMapping,
    /// Fisheye field of view across the image circle in degrees, up to 360. Default 180.
    #[serde(skip_serializing_if = "camera_fisheye_fov")]
    pub fisheye_fov_deg: f32,
    /// Fisheye crop. Default circular.
    #[serde(skip_serializing_if = "camera_default")]
    pub fisheye_crop: FisheyeCrop,
    /// Aperture outline. Default round.
    #[serde(skip_serializing_if = "camera_default")]
    pub aperture_shape: ApertureShape,
    /// Blade count of a bladed aperture, 3..16. Default 6.
    #[serde(skip_serializing_if = "camera_blades")]
    pub aperture_blades: u32,
    /// Rotation of a bladed aperture in degrees (0 puts a corner straight up). Default 0.
    #[serde(skip_serializing_if = "camera_zero")]
    pub aperture_rotation_deg: f32,
    /// Anamorphic squeeze: the lens opening is this many times taller than wide, 0.25..4. Default 1.
    #[serde(skip_serializing_if = "camera_one")]
    pub anamorphic_squeeze: f32,
    /// Keep focus: camera moves carry an explicit focus distance along with the target distance. Default false.
    #[serde(skip_serializing_if = "camera_default")]
    pub keep_focus: bool,
}

fn camera_zero(v: &f32) -> bool {
    *v == 0.0
}

fn camera_one(v: &f32) -> bool {
    *v == 1.0
}

fn camera_default<T: Default + PartialEq>(v: &T) -> bool {
    *v == T::default()
}

const DEFAULT_FISHEYE_FOV_DEG: f32 = 180.0;
const DEFAULT_APERTURE_BLADES: u32 = 6;

fn camera_fisheye_fov(v: &f32) -> bool {
    *v == DEFAULT_FISHEYE_FOV_DEG
}

fn camera_blades(v: &u32) -> bool {
    *v == DEFAULT_APERTURE_BLADES
}

impl Default for Camera {
    fn default() -> Self {
        Self {
            name: "Camera".into(),
            position: Vec3::new(3.0, 2.0, 4.0),
            target: Vec3::new(0.0, 0.5, 0.0),
            up: Vec3::Y,
            focal_length_mm: 50.0,
            sensor_width_mm: 36.0,
            depth_of_field: false,
            f_number: 5.6,
            focus_distance: 0.0,
            projection: Projection::Perspective,
            ortho_height: 2.0,
            shift_x: 0.0,
            shift_y: 0.0,
            fisheye_mapping: FisheyeMapping::Equidistant,
            fisheye_fov_deg: DEFAULT_FISHEYE_FOV_DEG,
            fisheye_crop: FisheyeCrop::Circular,
            aperture_shape: ApertureShape::Round,
            aperture_blades: DEFAULT_APERTURE_BLADES,
            aperture_rotation_deg: 0.0,
            anamorphic_squeeze: 1.0,
            keep_focus: false,
        }
    }
}

impl Camera {
    /// Checks positions, lens and sensor values.
    pub fn validate(&self) -> Result<()> {
        for (f, v) in [("camera.position", self.position), ("camera.target", self.target), ("camera.up", self.up)] {
            if !v.is_finite() {
                return Err(SceneError::value(f, "must be finite"));
            }
        }
        if (self.position - self.target).length() < 1.0e-6 {
            return Err(SceneError::value("camera.target", "must differ from the position"));
        }
        if self.up.length() < 1.0e-6 {
            return Err(SceneError::value("camera.up", "must not be zero"));
        }
        range("camera.focal_length_mm", self.focal_length_mm, 1.0, 5000.0)?;
        range("camera.sensor_width_mm", self.sensor_width_mm, 1.0, 200.0)?;
        range("camera.f_number", self.f_number, 0.5, 128.0)?;
        non_negative("camera.focus_distance", self.focus_distance)?;
        positive("camera.ortho_height", self.ortho_height)?;
        range("camera.shift_x", self.shift_x, -2.0, 2.0)?;
        range("camera.shift_y", self.shift_y, -2.0, 2.0)?;
        range("camera.fisheye_fov_deg", self.fisheye_fov_deg, 1.0, 360.0)?;
        if !(3..=16).contains(&self.aperture_blades) {
            return Err(SceneError::value("camera.aperture_blades", format!("{} is outside 3..16", self.aperture_blades)));
        }
        range("camera.aperture_rotation_deg", self.aperture_rotation_deg, -360.0, 360.0)?;
        range("camera.anamorphic_squeeze", self.anamorphic_squeeze, 0.25, 4.0)?;
        Ok(())
    }

    /// Focus distance after a move from `before` with keep focus on: an explicit distance changes by as much as the
    /// distance to the target did (0, which already follows the target, stays 0), never below 1 mm.
    pub fn kept_focus(&self, before: &Camera) -> f32 {
        if !self.keep_focus || self.focus_distance <= 0.0 {
            return self.focus_distance;
        }
        let was = (before.target - before.position).length();
        let now = (self.target - self.position).length();
        (self.focus_distance + (now - was)).max(1.0e-3)
    }

    /// Horizontal field of view in radians.
    pub fn horizontal_fov(&self) -> f32 {
        2.0 * (self.sensor_width_mm / (2.0 * self.focal_length_mm)).atan()
    }

    /// Vertical field of view in radians for an image aspect (width / height).
    pub fn vertical_fov(&self, aspect: f32) -> f32 {
        let sensor_h = self.sensor_width_mm / aspect.max(1.0e-6);
        2.0 * (sensor_h / (2.0 * self.focal_length_mm)).atan()
    }

    /// Effective focus distance in metres.
    pub fn focus(&self) -> f32 {
        if self.focus_distance > 0.0 {
            self.focus_distance
        } else {
            (self.target - self.position).length()
        }
    }

    /// Angle the picture covers (horizontal, vertical) in radians for an image aspect, per projection; `None` for
    /// orthographic. Shifted perspective covers what perspective does; a circular fisheye covers its field of view
    /// across the circle both ways; a full-frame one maps the image half-diagonal to half the field of view.
    pub fn coverage(&self, aspect: f32) -> Option<(f32, f32)> {
        let a = aspect.max(1.0e-6);
        let half = 0.5 * self.fisheye_fov_deg.to_radians();
        let fish = |rho: f32| match self.fisheye_mapping {
            FisheyeMapping::Equidistant => rho * half,
            FisheyeMapping::Equisolid => 2.0 * (rho * (0.5 * half).sin()).clamp(-1.0, 1.0).asin(),
        };
        match self.projection {
            Projection::Orthographic => None,
            Projection::Perspective | Projection::ShiftedPerspective => Some((self.horizontal_fov(), self.vertical_fov(a))),
            Projection::Fisheye => match self.fisheye_crop {
                FisheyeCrop::Circular => Some((2.0 * fish(a.min(1.0)), 2.0 * fish(1.0))),
                FisheyeCrop::FullFrame => {
                    let e = (a * a + 1.0).sqrt();
                    Some((2.0 * fish(a / e), 2.0 * fish(1.0 / e)))
                }
            },
            Projection::Equirectangular => Some((std::f32::consts::TAU, std::f32::consts::PI)),
            Projection::Cylindrical => Some((std::f32::consts::TAU, self.vertical_fov(a))),
        }
    }

    /// The camera as JSON with every field, the lens fields included even at their defaults, numbers in their shortest
    /// f32 decimal form (5.6, not 5.599999904632568).
    pub fn to_full_json(&self) -> serde_json::Value {
        let mut v = serde_json::to_string(self)
            .ok()
            .and_then(|s| serde_json::from_str::<serde_json::Value>(&s).ok())
            .unwrap_or(serde_json::Value::Null);
        let lens = serde_json::json!({
            "shift_x": self.shift_x,
            "shift_y": self.shift_y,
            "fisheye_mapping": self.fisheye_mapping,
            "fisheye_fov_deg": self.fisheye_fov_deg,
            "fisheye_crop": self.fisheye_crop,
            "aperture_shape": self.aperture_shape,
            "aperture_blades": self.aperture_blades,
            "aperture_rotation_deg": self.aperture_rotation_deg,
            "anamorphic_squeeze": self.anamorphic_squeeze,
            "keep_focus": self.keep_focus,
        });
        if let (serde_json::Value::Object(m), serde_json::Value::Object(l)) = (&mut v, lens) {
            for (k, x) in l {
                m.entry(k).or_insert(x);
            }
        }
        v
    }

    /// Thin-lens aperture radius in metres (0 without depth of field, and on projections without a lens).
    pub fn aperture_radius(&self) -> f32 {
        if self.depth_of_field && self.projection.has_lens() {
            self.focal_length_mm * 0.001 / (2.0 * self.f_number)
        } else {
            0.0
        }
    }
}

/// Which model renders a `Sky`.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SkyModelKind {
    /// The original single-scattering sky in relative units (about 5 scene units of horizontal irradiance at
    /// noon); every document without a `model` field uses it.
    #[default]
    Simple,
    /// Hosek and Wilkie's clear sky (2012) with their solar radiance function (2013), in absolute units:
    /// radiance in nits times `SCENE_UNITS_PER_NIT`, so a clear noon gives about 1000 scene units (100 klux).
    HosekWilkie,
}

impl SkyModelKind {
    fn is_simple(&self) -> bool {
        *self == Self::Simple
    }
}

/// Procedural sky parameters.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Sky {
    /// Sun height above the horizon in radians, -pi/2..pi/2. Default 0.6.
    pub sun_elevation: f32,
    /// Sun direction around Y in radians, 0 toward -Z. Default 0.8.
    pub sun_azimuth: f32,
    /// Atmospheric turbidity, 1..10. Default 2.5.
    pub turbidity: f32,
    /// Albedo of the ground below the horizon, 0..1. Default 0.3.
    pub ground_albedo: f32,
    /// Multiplier of the sun disc, 0..10. Default 1.
    pub sun_intensity: f32,
    /// Apparent sun diameter in radians. Default 0.0093. The physical model keeps the sun's irradiance and
    /// spreads it over this disc.
    pub sun_size: f32,
    /// The sky model; left out of the file when `Simple`, so documents made before keep their bytes.
    #[serde(skip_serializing_if = "SkyModelKind::is_simple")]
    pub model: SkyModelKind,
}

impl Default for Sky {
    fn default() -> Self {
        Self {
            sun_elevation: 0.6,
            sun_azimuth: 0.8,
            turbidity: 2.5,
            ground_albedo: 0.3,
            sun_intensity: 1.0,
            sun_size: 0.0093,
            model: SkyModelKind::Simple,
        }
    }
}

impl Sky {
    /// True for the physical (Hosek-Wilkie) sky.
    pub fn is_physical(&self) -> bool {
        self.model == SkyModelKind::HosekWilkie
    }
}

/// Where environment light comes from.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum EnvironmentSource {
    /// Procedural sky.
    Sky {
        #[serde(default)]
        sky: Sky,
    },
    /// Equirectangular HDR image.
    Hdri { path: String },
    /// The renderer's built-in studio sweep with softboxes.
    Studio,
    /// Uniform colour.
    Uniform {
        #[serde(with = "ser::rgb")]
        colour: Rgb,
    },
}

/// What the camera sees behind the scene where no backplate covers the frame (see `Environment::backplate` and
/// `Environment::background_image` for the full order).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum BackgroundMode {
    /// The environment itself.
    #[default]
    Environment,
    /// A flat colour (the environment still lights the scene).
    Colour,
    /// Transparent alpha.
    Transparent,
}

/// Environment lighting and background. The fields after `background_colour` are left out of the JSON at their
/// defaults, so documents that do not use them keep their bytes. A camera ray that leaves the scene sees, in order:
/// nothing (alpha 0) in `Transparent` mode; else the backplate where it covers the frame; else the background colour
/// in `Colour` mode; else the background image; else the environment with its camera-visible pins.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Environment {
    /// Light source.
    pub source: EnvironmentSource,
    /// Rotation about Y in radians.
    pub rotation: f32,
    /// Multiplier, 0..100. Default 1.
    pub brightness: f32,
    /// Background mode.
    pub background: BackgroundMode,
    /// Background colour for `BackgroundMode::Colour`.
    #[serde(with = "ser::rgb")]
    pub background_colour: Rgb,
    /// Studio lights painted into the environment, added to its radiance (not scaled by `brightness`).
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub pins: Vec<EnvPin>,
    /// Projects the environment onto a finite dome with a flat floor instead of infinity.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub dome: Option<Dome>,
    /// A picture placed in the frame behind the product, seen only by camera rays.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub backplate: Option<Backplate>,
    /// An equirectangular image the camera sees instead of the lighting environment.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub background_image: Option<BackgroundImage>,
}

impl Default for Environment {
    fn default() -> Self {
        Self {
            source: EnvironmentSource::Sky { sky: Sky::default() },
            rotation: 0.0,
            brightness: 1.0,
            background: BackgroundMode::Environment,
            background_colour: Rgb::new(0.9, 0.9, 0.9),
            pins: Vec::new(),
            dome: None,
            backplate: None,
            background_image: None,
        }
    }
}

impl Environment {
    /// Texture keys the backplate and the background image name.
    pub fn texture_keys(&self) -> Vec<TextureKey> {
        let mut out = Vec::new();
        out.extend(self.backplate.map(|b| b.texture));
        out.extend(self.background_image.map(|b| b.texture));
        out
    }

    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        finite("environment.rotation", self.rotation)?;
        range("environment.brightness", self.brightness, 0.0, 100.0)?;
        for v in [self.background_colour.r, self.background_colour.g, self.background_colour.b] {
            non_negative("environment.background_colour", v)?;
        }
        validate_pins(&self.pins)?;
        if let Some(d) = &self.dome {
            d.validate()?;
        }
        if let Some(b) = &self.backplate {
            b.validate()?;
        }
        if let Some(b) = &self.background_image {
            b.validate()?;
        }
        match &self.source {
            EnvironmentSource::Sky { sky } => {
                range("sky.sun_elevation", sky.sun_elevation, -fsh_core::math::HALF_PI, fsh_core::math::HALF_PI)?;
                finite("sky.sun_azimuth", sky.sun_azimuth)?;
                range("sky.turbidity", sky.turbidity, 1.0, 10.0)?;
                range("sky.ground_albedo", sky.ground_albedo, 0.0, 1.0)?;
                range("sky.sun_intensity", sky.sun_intensity, 0.0, 10.0)?;
                range("sky.sun_size", sky.sun_size, 0.0, 0.5)?;
            }
            EnvironmentSource::Hdri { path } => {
                if path.trim().is_empty() {
                    return Err(SceneError::value("environment.path", "must not be empty"));
                }
            }
            EnvironmentSource::Studio => {}
            EnvironmentSource::Uniform { colour } => {
                for v in [colour.r, colour.g, colour.b] {
                    non_negative("environment.colour", v)?;
                }
            }
        }
        Ok(())
    }
}

/// The ground plane under the product.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Ground {
    /// Draw a shadow-catching ground plane.
    pub shadow_catcher: bool,
    /// Reflection strength, 0..1.
    pub reflection: f32,
    /// Reflection roughness, 0..1.
    pub roughness: f32,
    /// Height of the plane in metres.
    pub height: f32,
}

impl Default for Ground {
    fn default() -> Self {
        Self { shadow_catcher: true, reflection: 0.0, roughness: 0.3, height: 0.0 }
    }
}

impl Ground {
    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        range("ground.reflection", self.reflection, 0.0, 1.0)?;
        range("ground.roughness", self.roughness, 0.0, 1.0)?;
        finite("ground.height", self.height)
    }
}

/// Display transform: how graded scene-linear light becomes display values.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ToneMap {
    /// Khronos PBR Neutral.
    #[default]
    Neutral,
    /// AgX base: Rec.2020 inset, log2 encoding of -10 to +6.5 stops about mid grey, the tunable sigmoid, outset.
    Agx,
    /// ACES 1.3 output transform: the RRT and the sRGB 100 nit dim-surround ODT.
    Aces,
    /// Plain sRGB clamp.
    Srgb,
    /// Linear output, no curve.
    Raw,
    /// An OpenColorIO display and view, from the config's ACEScg space.
    Ocio(OcioView),
}

/// Fields of an OpenColorIO display transform choice. Empty display or view mean the config's defaults.
#[derive(Clone, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct OcioSpec {
    /// Path of the config.ocio file.
    pub config: String,
    /// Display name.
    pub display: String,
    /// View name.
    pub view: String,
    /// Looks applied in order.
    pub looks: Vec<String>,
}

/// An interned `OcioSpec`, so `ToneMap` and `ImageStyle` stay `Copy`; equal specs share one id for the process.
#[derive(Clone, Copy, PartialEq, Eq, Hash)]
pub struct OcioView(u32);

static OCIO_SPECS: std::sync::Mutex<Vec<std::sync::Arc<OcioSpec>>> = std::sync::Mutex::new(Vec::new());

impl OcioView {
    /// Interns a spec.
    pub fn new(spec: OcioSpec) -> Self {
        let mut t = OCIO_SPECS.lock().unwrap_or_else(|e| e.into_inner());
        if let Some(i) = t.iter().position(|s| **s == spec) {
            return Self(i as u32);
        }
        t.push(std::sync::Arc::new(spec));
        Self(t.len() as u32 - 1)
    }

    /// The spec behind this id.
    pub fn spec(&self) -> std::sync::Arc<OcioSpec> {
        let t = OCIO_SPECS.lock().unwrap_or_else(|e| e.into_inner());
        t.get(self.0 as usize).cloned().unwrap_or_default()
    }

    /// Process-wide id, stable while the process runs (for caches).
    pub fn id(&self) -> u32 {
        self.0
    }
}

impl std::fmt::Debug for OcioView {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        self.spec().fmt(f)
    }
}

impl Serialize for OcioView {
    fn serialize<S: serde::Serializer>(&self, s: S) -> std::result::Result<S::Ok, S::Error> {
        self.spec().serialize(s)
    }
}

impl<'de> Deserialize<'de> for OcioView {
    fn deserialize<D: serde::Deserializer<'de>>(d: D) -> std::result::Result<Self, D::Error> {
        OcioSpec::deserialize(d).map(OcioView::new)
    }
}

impl ToneMap {
    /// Stable name: neutral, agx, aces, srgb, raw or ocio.
    pub fn name(&self) -> &'static str {
        match self {
            ToneMap::Neutral => "neutral",
            ToneMap::Agx => "agx",
            ToneMap::Aces => "aces",
            ToneMap::Srgb => "srgb",
            ToneMap::Raw => "raw",
            ToneMap::Ocio(_) => "ocio",
        }
    }
}

/// How the linear image is developed for display: grade, spatial effects, display transform. Fields at their
/// defaults change nothing and are left out of the JSON.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct ImageStyle {
    /// Exposure in stops, -20..20.
    pub exposure: f32,
    /// Display transform.
    pub tone_map: ToneMap,
    /// White balance: colour temperature in kelvin of the white that becomes neutral, 1667..25000. Default 6000 (the ACES white).
    #[serde(skip_serializing_if = "is_6000")]
    pub temperature: f32,
    /// White balance tint, -100..100; positive takes a greener white as neutral (the picture turns magenta).
    #[serde(skip_serializing_if = "is_zero")]
    pub tint: f32,
    /// Highlights, -1..1: up to 1.25 stops on tones 2.5 to 3 stops over mid grey, fading to mid grey and to 7 over.
    #[serde(skip_serializing_if = "is_zero")]
    pub highlights: f32,
    /// Shadows, -1..1: up to 1.25 stops on tones 2.5 to 4 stops under mid grey, fading to mid grey and to 8 under.
    #[serde(skip_serializing_if = "is_zero")]
    pub shadows: f32,
    /// Whites, -1..1: up to 1.25 stops on tones from 3 stops over mid grey, full from 7 over.
    #[serde(skip_serializing_if = "is_zero")]
    pub whites: f32,
    /// Blacks, -1..1: up to 1.25 stops on tones under 4 stops below mid grey, full from 8 under.
    #[serde(skip_serializing_if = "is_zero")]
    pub blacks: f32,
    /// Saturation about ACEScg luminance, 0..4. Default 1.
    #[serde(skip_serializing_if = "is_one")]
    pub saturation: f32,
    /// Contrast: power about mid grey 0.18, 0.25..4. Default 1.
    #[serde(skip_serializing_if = "is_one")]
    pub contrast: f32,
    /// Bloom: share of the light above the threshold spread by the glow, 0..1. Default 0 (off).
    #[serde(skip_serializing_if = "is_zero")]
    pub bloom: f32,
    /// Bloom threshold in stops above mid grey, -4..16. Default 3.
    #[serde(skip_serializing_if = "is_3")]
    pub bloom_threshold: f32,
    /// Bloom soft knee as a fraction of the threshold, 0..1. Default 0.5.
    #[serde(skip_serializing_if = "is_half")]
    pub bloom_knee: f32,
    /// Bloom Gaussian standard deviation as a fraction of the image's short side, 0.001..0.25. Default 0.03.
    #[serde(skip_serializing_if = "is_bloom_size")]
    pub bloom_size: f32,
    /// Sharpening amount (unsharp mask on log luminance), 0..4. Default 0 (off).
    #[serde(skip_serializing_if = "is_zero")]
    pub sharpen: f32,
    /// Sharpening Gaussian standard deviation in output pixels, 0.3..10. Default 1.
    #[serde(skip_serializing_if = "is_one")]
    pub sharpen_radius: f32,
    /// Lateral chromatic aberration: red scales outward and blue inward by this fraction, -0.05..0.05. Default 0.
    #[serde(skip_serializing_if = "is_zero")]
    pub chromatic_aberration: f32,
    /// Vignette: light lost in the corners, 0..0.95. Default 0 (off).
    #[serde(skip_serializing_if = "is_zero")]
    pub vignette: f32,
    /// Vignette roundness, 0 (follows the frame's aspect) ..1 (circular). Default 1.
    #[serde(skip_serializing_if = "is_one")]
    pub vignette_roundness: f32,
}

fn is_zero(v: &f32) -> bool {
    *v == 0.0
}

fn is_one(v: &f32) -> bool {
    *v == 1.0
}

fn is_half(v: &f32) -> bool {
    *v == 0.5
}

fn is_3(v: &f32) -> bool {
    *v == 3.0
}

fn is_6000(v: &f32) -> bool {
    *v == 6000.0
}

fn is_bloom_size(v: &f32) -> bool {
    *v == 0.03
}

impl Default for ImageStyle {
    fn default() -> Self {
        Self {
            exposure: 0.0,
            tone_map: ToneMap::Neutral,
            temperature: 6000.0,
            tint: 0.0,
            highlights: 0.0,
            shadows: 0.0,
            whites: 0.0,
            blacks: 0.0,
            saturation: 1.0,
            contrast: 1.0,
            bloom: 0.0,
            bloom_threshold: 3.0,
            bloom_knee: 0.5,
            bloom_size: 0.03,
            sharpen: 0.0,
            sharpen_radius: 1.0,
            chromatic_aberration: 0.0,
            vignette: 0.0,
            vignette_roundness: 1.0,
        }
    }
}

impl ImageStyle {
    /// Every field name, in order.
    pub const FIELDS: &'static [&'static str] = &[
        "exposure",
        "tone_map",
        "temperature",
        "tint",
        "highlights",
        "shadows",
        "whites",
        "blacks",
        "saturation",
        "contrast",
        "bloom",
        "bloom_threshold",
        "bloom_knee",
        "bloom_size",
        "sharpen",
        "sharpen_radius",
        "chromatic_aberration",
        "vignette",
        "vignette_roundness",
    ];

    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        range("image.exposure", self.exposure, -20.0, 20.0)?;
        range("image.temperature", self.temperature, 1667.0, 25000.0)?;
        range("image.tint", self.tint, -100.0, 100.0)?;
        for (f, v) in [("image.highlights", self.highlights), ("image.shadows", self.shadows), ("image.whites", self.whites), ("image.blacks", self.blacks)] {
            range(f, v, -1.0, 1.0)?;
        }
        range("image.saturation", self.saturation, 0.0, 4.0)?;
        range("image.contrast", self.contrast, 0.25, 4.0)?;
        range("image.bloom", self.bloom, 0.0, 1.0)?;
        range("image.bloom_threshold", self.bloom_threshold, -4.0, 16.0)?;
        range("image.bloom_knee", self.bloom_knee, 0.0, 1.0)?;
        range("image.bloom_size", self.bloom_size, 0.001, 0.25)?;
        range("image.sharpen", self.sharpen, 0.0, 4.0)?;
        range("image.sharpen_radius", self.sharpen_radius, 0.3, 10.0)?;
        range("image.chromatic_aberration", self.chromatic_aberration, -0.05, 0.05)?;
        range("image.vignette", self.vignette, 0.0, 0.95)?;
        range("image.vignette_roundness", self.vignette_roundness, 0.0, 1.0)?;
        if let ToneMap::Ocio(v) = self.tone_map {
            if v.spec().config.trim().is_empty() {
                return Err(SceneError::value("image.tone_map.ocio.config", "must name a config file"));
            }
        }
        Ok(())
    }

    /// True when the grade (white balance, tones, saturation, contrast; not exposure) changes nothing.
    pub fn grade_is_identity(&self) -> bool {
        self.temperature == 6000.0
            && self.tint == 0.0
            && self.highlights == 0.0
            && self.shadows == 0.0
            && self.whites == 0.0
            && self.blacks == 0.0
            && self.saturation == 1.0
            && self.contrast == 1.0
    }

    /// True when every spatial effect is off.
    pub fn effects_off(&self) -> bool {
        self.bloom == 0.0 && self.sharpen == 0.0 && self.chromatic_aberration == 0.0 && self.vignette == 0.0
    }
}

/// What a pass holds, which decides how it is stored, filtered and written.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PassClass {
    /// Scene-linear light in ACEScg; the light passes together sum to the beauty.
    Light,
    /// Scene-linear measurements (distances, directions, fractions, counts); never tone mapped.
    Data,
    /// Document ids stored as exact float values below 2^24; never filtered.
    Id,
    /// Cryptomatte 1.2 ranked id and coverage pairs.
    Cryptomatte,
}

/// One render pass (AOV) beside the beauty.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PassKind {
    /// Light through a diffuse lobe at the first scattering vertex, reaching it straight from a light.
    DiffuseDirect,
    /// Light through a diffuse lobe at the first scattering vertex, after further bounces.
    DiffuseIndirect,
    /// Light through a reflecting glossy or mirror lobe at the first scattering vertex, straight from a light.
    SpecularDirect,
    /// Light through a reflecting glossy or mirror lobe at the first scattering vertex, after further bounces.
    SpecularIndirect,
    /// Light through a transmitting lobe at the first scattering vertex, direct and indirect.
    Transmission,
    /// Lamps and emissive surfaces seen before any scattering.
    Emission,
    /// The background seen before any scattering.
    Environment,
    /// The background as the shadow catcher shows it, darkened by the product's shadow.
    CatcherShadow,
    /// Everything the shadow catcher's mirror reflection gathers.
    CatcherReflection,
    /// Distance from the camera to the first hit in metres (first sample; 0 where nothing was hit).
    Depth,
    /// World shading normal facing the camera (mean over hit samples).
    Normal,
    /// World position of the first hit (first sample).
    Position,
    /// Directional albedo of the first hit (mean over hit samples; the denoiser guide).
    Albedo,
    /// Specular roughness of the first hit after textures (first sample).
    Roughness,
    /// Uv set 0 at the first hit (first sample; 0 without uvs).
    Uv,
    /// Document node id of the first part hit (first sample; 0 for none).
    ObjectId,
    /// Document material key of the first part hit (first sample; 0 for none or the default material).
    MaterialId,
    /// Coverage alpha of the beauty (mean).
    Alpha,
    /// Samples taken by the pixel.
    SampleCount,
    /// Share of the light at the first hit that is blocked (mean; 0 lit, 1 in shadow).
    Shadow,
    /// Unoccluded share of short cosine rays from the first hit (mean; 1 open, 0 enclosed).
    AmbientOcclusion,
    /// Cryptomatte of part names.
    CryptoObject,
    /// Cryptomatte of material names.
    CryptoMaterial,
}

const RGB: &[&str] = &["R", "G", "B"];
const CRYPTO_CHANNELS: &[&str] =
    &["00.R", "00.G", "00.B", "00.A", "01.R", "01.G", "01.B", "01.A", "02.R", "02.G", "02.B", "02.A"];

impl PassKind {
    /// Every pass in its fixed order (the order of `Passes` and of the readback).
    pub const ALL: [PassKind; 23] = [
        PassKind::DiffuseDirect,
        PassKind::DiffuseIndirect,
        PassKind::SpecularDirect,
        PassKind::SpecularIndirect,
        PassKind::Transmission,
        PassKind::Emission,
        PassKind::Environment,
        PassKind::CatcherShadow,
        PassKind::CatcherReflection,
        PassKind::Depth,
        PassKind::Normal,
        PassKind::Position,
        PassKind::Albedo,
        PassKind::Roughness,
        PassKind::Uv,
        PassKind::ObjectId,
        PassKind::MaterialId,
        PassKind::Alpha,
        PassKind::SampleCount,
        PassKind::Shadow,
        PassKind::AmbientOcclusion,
        PassKind::CryptoObject,
        PassKind::CryptoMaterial,
    ];

    /// The nine light passes, whose sum is the beauty.
    pub const LIGHT: [PassKind; 9] = [
        PassKind::DiffuseDirect,
        PassKind::DiffuseIndirect,
        PassKind::SpecularDirect,
        PassKind::SpecularIndirect,
        PassKind::Transmission,
        PassKind::Emission,
        PassKind::Environment,
        PassKind::CatcherShadow,
        PassKind::CatcherReflection,
    ];

    /// Position in `ALL`.
    pub fn index(self) -> usize {
        self as usize
    }

    /// Stable snake_case name used in documents, commands and file layers.
    pub fn name(self) -> &'static str {
        match self {
            PassKind::DiffuseDirect => "diffuse_direct",
            PassKind::DiffuseIndirect => "diffuse_indirect",
            PassKind::SpecularDirect => "specular_direct",
            PassKind::SpecularIndirect => "specular_indirect",
            PassKind::Transmission => "transmission",
            PassKind::Emission => "emission",
            PassKind::Environment => "environment",
            PassKind::CatcherShadow => "catcher_shadow",
            PassKind::CatcherReflection => "catcher_reflection",
            PassKind::Depth => "depth",
            PassKind::Normal => "normal",
            PassKind::Position => "position",
            PassKind::Albedo => "albedo",
            PassKind::Roughness => "roughness",
            PassKind::Uv => "uv",
            PassKind::ObjectId => "object_id",
            PassKind::MaterialId => "material_id",
            PassKind::Alpha => "alpha",
            PassKind::SampleCount => "sample_count",
            PassKind::Shadow => "shadow",
            PassKind::AmbientOcclusion => "ambient_occlusion",
            PassKind::CryptoObject => "crypto_object",
            PassKind::CryptoMaterial => "crypto_material",
        }
    }

    /// The pass with this name.
    pub fn from_name(name: &str) -> Option<PassKind> {
        PassKind::ALL.into_iter().find(|k| k.name() == name)
    }

    /// Channel names in storage order (interleaved per pixel in every pass buffer); vector passes (normal, position)
    /// name their x, y and z channels R, G and B so files open them as one layer.
    pub fn channels(self) -> &'static [&'static str] {
        match self.class() {
            PassClass::Light => RGB,
            PassClass::Cryptomatte => CRYPTO_CHANNELS,
            PassClass::Id => &["id"],
            PassClass::Data => match self {
                PassKind::Depth => &["Z"],
                PassKind::Normal | PassKind::Position | PassKind::Albedo => RGB,
                PassKind::Uv => &["U", "V"],
                PassKind::Alpha => &["A"],
                _ => &["Y"],
            },
        }
    }

    /// How the pass is stored and written.
    pub fn class(self) -> PassClass {
        match self {
            PassKind::DiffuseDirect
            | PassKind::DiffuseIndirect
            | PassKind::SpecularDirect
            | PassKind::SpecularIndirect
            | PassKind::Transmission
            | PassKind::Emission
            | PassKind::Environment
            | PassKind::CatcherShadow
            | PassKind::CatcherReflection => PassClass::Light,
            PassKind::ObjectId | PassKind::MaterialId => PassClass::Id,
            PassKind::CryptoObject | PassKind::CryptoMaterial => PassClass::Cryptomatte,
            _ => PassClass::Data,
        }
    }

    /// One plain sentence for listings and tool descriptions.
    pub fn description(self) -> &'static str {
        match self {
            PassKind::DiffuseDirect => "Light reflected by diffuse surfaces straight from lamps, emitters and the environment.",
            PassKind::DiffuseIndirect => "Light reflected by diffuse surfaces after bouncing off other surfaces.",
            PassKind::SpecularDirect => "Reflections of lamps, emitters and the environment in glossy and mirror surfaces.",
            PassKind::SpecularIndirect => "Reflections of other surfaces in glossy and mirror surfaces.",
            PassKind::Transmission => "Light seen through glass and other transmitting surfaces.",
            PassKind::Emission => "Lamps and glowing surfaces seen directly.",
            PassKind::Environment => "The background seen directly.",
            PassKind::CatcherShadow => "The background on the shadow catcher, darkened where the product casts shadow.",
            PassKind::CatcherReflection => "The product reflected in the shadow catcher.",
            PassKind::Depth => "Distance from the camera to the first surface in metres.",
            PassKind::Normal => "World-space surface normal facing the camera.",
            PassKind::Position => "World-space position of the first surface in metres.",
            PassKind::Albedo => "Surface colour without lighting, as the denoiser uses it.",
            PassKind::Roughness => "Specular roughness of the first surface.",
            PassKind::Uv => "Texture coordinates of the first surface.",
            PassKind::ObjectId => "Document id of the part seen first.",
            PassKind::MaterialId => "Document key of the material seen first.",
            PassKind::Alpha => "Coverage of the product and the catcher's shadow.",
            PassKind::SampleCount => "Samples each pixel took.",
            PassKind::Shadow => "How much of the light reaching the first surface is blocked.",
            PassKind::AmbientOcclusion => "How open the first surface is to its surroundings within the occlusion distance.",
            PassKind::CryptoObject => "Cryptomatte mattes of every part by name.",
            PassKind::CryptoMaterial => "Cryptomatte mattes of every material by name.",
        }
    }
}

/// A set of passes, stored as bits in `PassKind::ALL` order and written as a list of pass names.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub struct Passes(pub u32);

impl Passes {
    /// No pass: the beauty alone.
    pub const NONE: Passes = Passes(0);

    /// Every pass.
    pub fn all() -> Passes {
        Passes((1u32 << PassKind::ALL.len()) - 1)
    }

    /// The set of these passes.
    pub fn of(kinds: &[PassKind]) -> Passes {
        Passes(kinds.iter().fold(0, |m, k| m | 1 << k.index()))
    }

    /// True when no pass is asked for.
    pub fn is_empty(&self) -> bool {
        self.0 == 0
    }

    /// True when `kind` is in the set.
    pub fn contains(&self, kind: PassKind) -> bool {
        self.0 & (1 << kind.index()) != 0
    }

    /// True when some pass of `class` is in the set.
    pub fn any_of(&self, class: PassClass) -> bool {
        self.iter().any(|k| k.class() == class)
    }

    /// Adds `kind`.
    pub fn insert(&mut self, kind: PassKind) {
        self.0 |= 1 << kind.index();
    }

    /// The passes in `PassKind::ALL` order.
    pub fn iter(&self) -> impl Iterator<Item = PassKind> + '_ {
        PassKind::ALL.into_iter().filter(|k| self.contains(*k))
    }

    /// Number of passes.
    pub fn len(&self) -> usize {
        self.0.count_ones() as usize
    }

    /// Names that stand for several passes in a pass list.
    pub const GROUPS: [&'static str; 5] = ["all", "light", "data", "id", "cryptomatte"];

    /// The passes a group name stands for: "all", or a class ("light", "data", "id", "cryptomatte").
    pub fn group(name: &str) -> Option<Passes> {
        let class = match name {
            "all" => return Some(Passes::all()),
            "light" => PassClass::Light,
            "data" => PassClass::Data,
            "id" => PassClass::Id,
            "cryptomatte" => PassClass::Cryptomatte,
            _ => return None,
        };
        Some(Passes(PassKind::ALL.iter().filter(|k| k.class() == class).fold(0, |m, k| m | 1 << k.index())))
    }
}

impl Serialize for Passes {
    fn serialize<S: serde::Serializer>(&self, s: S) -> std::result::Result<S::Ok, S::Error> {
        s.collect_seq(self.iter().map(PassKind::name))
    }
}

impl<'de> Deserialize<'de> for Passes {
    fn deserialize<D: serde::Deserializer<'de>>(d: D) -> std::result::Result<Self, D::Error> {
        let names: Vec<String> = Vec::deserialize(d)?;
        let mut p = Passes::NONE;
        for n in &names {
            if let Some(group) = Passes::group(n) {
                p.0 |= group.0;
                continue;
            }
            let k = PassKind::from_name(n).ok_or_else(|| serde::de::Error::custom(format!("unknown pass {n:?}")))?;
            p.insert(k);
        }
        Ok(p)
    }
}

/// Default ambient occlusion distance in metres.
pub const DEFAULT_AO_DISTANCE: f32 = 1.0;

fn default_ao(v: &f32) -> bool {
    *v == DEFAULT_AO_DISTANCE
}

/// Output resolution and sampling.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct RenderSettings {
    /// Width in pixels, 1..16384.
    pub width: u32,
    /// Height in pixels, 1..16384.
    pub height: u32,
    /// Samples per pixel, 1..1048576.
    pub samples: u32,
    /// Maximum path depth, 1..256.
    pub max_bounces: u32,
    /// Sampler seed.
    pub seed: u32,
    /// Run the denoiser on the result.
    pub denoise: bool,
    /// Denoiser choice, qualities and strength (left out of the JSON when default).
    #[serde(skip_serializing_if = "DenoiseSettings::is_default")]
    pub denoising: DenoiseSettings,
    /// Passes rendered beside the beauty, written as a list of pass names; empty renders the beauty alone.
    #[serde(skip_serializing_if = "Passes::is_empty")]
    pub passes: Passes,
    /// Length of the ambient occlusion rays in metres, above 0 and at most 1000. Default 1.
    #[serde(skip_serializing_if = "default_ao")]
    pub ao_distance: f32,
    /// Motion blur (left out of the JSON when default).
    #[serde(skip_serializing_if = "MotionBlur::is_default")]
    pub motion_blur: MotionBlur,
    /// Spectral rendering and caustics (left out of the JSON when default).
    #[serde(skip_serializing_if = "Transport::is_default")]
    pub transport: Transport,
}

impl Default for RenderSettings {
    fn default() -> Self {
        Self {
            width: 1920,
            height: 1080,
            samples: 256,
            max_bounces: 8,
            seed: 0,
            denoise: true,
            denoising: DenoiseSettings::default(),
            passes: Passes::NONE,
            ao_distance: DEFAULT_AO_DISTANCE,
            motion_blur: MotionBlur::default(),
            transport: Transport::default(),
        }
    }
}

impl RenderSettings {
    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        let chk = |f: &str, v: u32, lo: u32, hi: u32| {
            if v < lo || v > hi {
                Err(SceneError::value(f, format!("{v} is outside {lo}..{hi}")))
            } else {
                Ok(())
            }
        };
        chk("render.width", self.width, 1, 16384)?;
        chk("render.height", self.height, 1, 16384)?;
        chk("render.samples", self.samples, 1, 1 << 20)?;
        chk("render.max_bounces", self.max_bounces, 1, 256)?;
        positive("render.ao_distance", self.ao_distance)?;
        range("render.ao_distance", self.ao_distance, 0.0, 1000.0)?;
        self.motion_blur.validate()?;
        self.transport.validate()?;
        self.denoising.validate()
    }

    /// Width over height.
    pub fn aspect(&self) -> f32 {
        self.width.max(1) as f32 / self.height.max(1) as f32
    }
}

/// Document metadata.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct DocumentInfo {
    /// Document name.
    pub name: String,
    /// Author.
    pub author: String,
    /// Free description.
    pub description: String,
    /// Engine version that last wrote the document.
    pub writer: String,
}

impl Default for DocumentInfo {
    fn default() -> Self {
        Self { name: "Untitled".into(), author: String::new(), description: String::new(), writer: fsh_core::ENGINE_VERSION.into() }
    }
}
