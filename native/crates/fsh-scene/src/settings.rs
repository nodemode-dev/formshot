use crate::error::{finite, non_negative, positive, range, Result, SceneError};
use crate::lighting::{validate_pins, Backplate, BackgroundImage, Dome, EnvPin};
use crate::ser;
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
        Ok(())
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

    /// Thin-lens aperture radius in metres (0 without depth of field).
    pub fn aperture_radius(&self) -> f32 {
        if self.depth_of_field && self.projection == Projection::Perspective {
            self.focal_length_mm * 0.001 / (2.0 * self.f_number)
        } else {
            0.0
        }
    }
}

/// Procedural sky parameters.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Sky {
    /// Sun height above the horizon in radians. Default 0.6.
    pub sun_elevation: f32,
    /// Sun direction around Y in radians, 0 toward -Z. Default 0.8.
    pub sun_azimuth: f32,
    /// Atmospheric turbidity, 1..10. Default 2.5.
    pub turbidity: f32,
    /// Albedo of the ground below the horizon, 0..1. Default 0.3.
    pub ground_albedo: f32,
    /// Multiplier of the sun disc, 0..10. Default 1.
    pub sun_intensity: f32,
    /// Apparent sun diameter in radians. Default 0.0093.
    pub sun_size: f32,
}

impl Default for Sky {
    fn default() -> Self {
        Self { sun_elevation: 0.6, sun_azimuth: 0.8, turbidity: 2.5, ground_albedo: 0.3, sun_intensity: 1.0, sun_size: 0.0093 }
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

/// Tone mapping curve.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ToneMap {
    /// Neutral filmic curve that keeps hues.
    #[default]
    Neutral,
    /// AgX-style curve.
    Agx,
    /// ACES-style filmic curve.
    Aces,
    /// Plain sRGB clamp.
    Srgb,
    /// Linear output, no curve.
    Raw,
}

/// How the linear image is developed for display.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct ImageStyle {
    /// Exposure in stops, -20..20.
    pub exposure: f32,
    /// Tone map.
    pub tone_map: ToneMap,
}

impl Default for ImageStyle {
    fn default() -> Self {
        Self { exposure: 0.0, tone_map: ToneMap::Neutral }
    }
}

impl ImageStyle {
    /// Checks every value.
    pub fn validate(&self) -> Result<()> {
        range("image.exposure", self.exposure, -20.0, 20.0)
    }
}

/// Output resolution and sampling.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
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
}

impl Default for RenderSettings {
    fn default() -> Self {
        Self { width: 1920, height: 1080, samples: 256, max_bounces: 8, seed: 0, denoise: true }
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
        chk("render.max_bounces", self.max_bounces, 1, 256)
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
