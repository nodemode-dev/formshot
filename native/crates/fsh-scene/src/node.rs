use crate::error::{finite, non_negative, positive, range, Result, SceneError};
use crate::lighting::{validate_spread, IesRef, LightLinks, FULL_SPREAD};
use crate::ser;
use fsh_core::{Mat4, MaterialKey, MeshKey, NodeId, Quat, Rgb, Transform, Vec3};
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

/// Editable local transform: translation, then rotation, then scale.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Trs {
    /// Translation in metres.
    #[serde(with = "ser::vec3")]
    pub translation: Vec3,
    /// Rotation quaternion (x, y, z, w).
    #[serde(with = "ser::quat")]
    pub rotation: Quat,
    /// Per-axis scale; no component may be zero.
    #[serde(with = "ser::vec3")]
    pub scale: Vec3,
}

impl Default for Trs {
    fn default() -> Self {
        Self::IDENTITY
    }
}

impl Trs {
    /// No translation, rotation or scale.
    pub const IDENTITY: Self = Self { translation: Vec3::ZERO, rotation: Quat::IDENTITY, scale: Vec3::ONE };

    /// Translation only.
    pub fn from_translation(t: Vec3) -> Self {
        Self { translation: t, ..Self::IDENTITY }
    }

    /// All three parts.
    pub fn new(translation: Vec3, rotation: Quat, scale: Vec3) -> Self {
        Self { translation, rotation, scale }
    }

    /// Checks the values are finite, the rotation non-zero and the scale non-zero.
    pub fn validate(&self) -> Result<()> {
        if !self.translation.is_finite() {
            return Err(SceneError::value("transform.translation", "must be finite"));
        }
        let q = self.rotation;
        let len2 = q.x * q.x + q.y * q.y + q.z * q.z + q.w * q.w;
        if !len2.is_finite() || len2 < 1.0e-12 {
            return Err(SceneError::value("transform.rotation", "must be a finite non-zero quaternion"));
        }
        let s = self.scale;
        if !s.is_finite() || s.x == 0.0 || s.y == 0.0 || s.z == 0.0 {
            return Err(SceneError::value("transform.scale", "components must be finite and non-zero"));
        }
        Ok(())
    }

    /// Local-to-parent transform.
    pub fn to_transform(&self) -> Result<Transform> {
        self.validate()?;
        Ok(Transform::from_trs(self.translation, self.rotation, self.scale)?)
    }

    /// Decomposes an affine matrix (shear is dropped); fails on a singular matrix.
    pub fn from_matrix(m: &Mat4) -> Result<Self> {
        let t = Vec3::new(m.m[0][3], m.m[1][3], m.m[2][3]);
        let c0 = Vec3::new(m.m[0][0], m.m[1][0], m.m[2][0]);
        let c1 = Vec3::new(m.m[0][1], m.m[1][1], m.m[2][1]);
        let c2 = Vec3::new(m.m[0][2], m.m[1][2], m.m[2][2]);
        let mut s = Vec3::new(c0.length(), c1.length(), c2.length());
        if !(s.x > 1.0e-12 && s.y > 1.0e-12 && s.z > 1.0e-12) || !s.is_finite() || !t.is_finite() {
            return Err(SceneError::Core(fsh_core::CoreError::SingularMatrix));
        }
        let x = c0 / s.x;
        let y0 = c1 / s.y;
        let mut z = c2 / s.z;
        if x.cross(y0).dot(z) < 0.0 {
            s.z = -s.z;
            z = -z;
        }
        let y = z.cross(x).normalize();
        let x = y.cross(z).normalize();
        let z = z.normalize();
        Ok(Self { translation: t, rotation: quat_from_basis(x, y, z), scale: s })
    }
}

fn quat_from_basis(x: Vec3, y: Vec3, z: Vec3) -> Quat {
    let (m00, m11, m22) = (x.x, y.y, z.z);
    let trace = m00 + m11 + m22;
    let q = if trace > 0.0 {
        let s = (trace + 1.0).sqrt() * 2.0;
        Quat::new((y.z - z.y) / s, (z.x - x.z) / s, (x.y - y.x) / s, 0.25 * s)
    } else if m00 > m11 && m00 > m22 {
        let s = (1.0 + m00 - m11 - m22).sqrt() * 2.0;
        Quat::new(0.25 * s, (y.x + x.y) / s, (z.x + x.z) / s, (y.z - z.y) / s)
    } else if m11 > m22 {
        let s = (1.0 + m11 - m00 - m22).sqrt() * 2.0;
        Quat::new((y.x + x.y) / s, 0.25 * s, (z.y + y.z) / s, (z.x - x.z) / s)
    } else {
        let s = (1.0 + m22 - m00 - m11).sqrt() * 2.0;
        Quat::new((z.x + x.z) / s, (z.y + y.z) / s, 0.25 * s, (x.y - y.x) / s)
    };
    q.normalize()
}

/// Which ray types see an object; ancestors' flags limit their descendants.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct RayVisibility {
    /// Seen directly by the camera.
    pub camera: bool,
    /// Seen by diffuse bounces.
    pub diffuse: bool,
    /// Seen in glossy reflections.
    pub glossy: bool,
    /// Seen through transmission.
    pub transmission: bool,
    /// Casts shadows.
    pub shadow: bool,
}

impl Default for RayVisibility {
    fn default() -> Self {
        Self::ALL
    }
}

impl RayVisibility {
    /// Every ray type.
    pub const ALL: Self = Self { camera: true, diffuse: true, glossy: true, transmission: true, shadow: true };
    /// Bit for camera rays in `to_mask`.
    pub const CAMERA: u8 = 1;
    /// Bit for diffuse rays.
    pub const DIFFUSE: u8 = 2;
    /// Bit for glossy rays.
    pub const GLOSSY: u8 = 4;
    /// Bit for transmission rays.
    pub const TRANSMISSION: u8 = 8;
    /// Bit for shadow rays.
    pub const SHADOW: u8 = 16;
    /// Every bit.
    pub const MASK_ALL: u8 = 31;

    /// Packs the flags into bits.
    pub fn to_mask(self) -> u8 {
        (self.camera as u8 * Self::CAMERA)
            | (self.diffuse as u8 * Self::DIFFUSE)
            | (self.glossy as u8 * Self::GLOSSY)
            | (self.transmission as u8 * Self::TRANSMISSION)
            | (self.shadow as u8 * Self::SHADOW)
    }
}

/// Unit of a light's `power` value.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PowerUnit {
    /// Total luminous flux.
    #[default]
    Lumen,
    /// Luminous intensity (on-axis for area and spot lights).
    Candela,
    /// Luminance of the emitting surface (cd/m2).
    Nit,
    /// Illuminance (sun only; other kinds treat it as lumen).
    Lux,
}

/// How a light's colour is given.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "mode", rename_all = "snake_case")]
pub enum LightColour {
    /// Explicit ACEScg colour; normalised to luminance 1 when flattened.
    Rgb {
        #[serde(with = "ser::rgb")]
        rgb: Rgb,
    },
    /// Black-body temperature in kelvin, 1000..40000.
    Kelvin { kelvin: f32 },
}

impl Default for LightColour {
    fn default() -> Self {
        LightColour::Kelvin { kelvin: 6500.0 }
    }
}

impl LightColour {
    /// Colour with luminance 1 (black stays black).
    pub fn normalised(&self) -> Rgb {
        let c = match *self {
            LightColour::Rgb { rgb } => rgb,
            LightColour::Kelvin { kelvin } => Rgb::from_kelvin(kelvin),
        };
        let y = c.luminance();
        if y > 0.0 && y.is_finite() {
            c / y
        } else {
            Rgb::BLACK
        }
    }
}

/// Light shape; placement comes from the node transform, emitting along local -Z.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum LightShape {
    /// Rectangle in local XY, `width` along X and `height` along Y, metres.
    AreaRect { width: f32, height: f32 },
    /// Disc in local XY.
    AreaDisc { radius: f32 },
    /// Sphere light; radius 0 is a true point.
    Point { radius: f32 },
    /// Spot cone along local -Z; angles in radians (full cone angle, soft edge fraction 0..1).
    Spot { radius: f32, cone_angle: f32, blend: f32 },
    /// Distant light shining along local -Z; angular diameter in radians.
    Sun { angular_diameter: f32 },
}

impl Default for LightShape {
    fn default() -> Self {
        LightShape::AreaRect { width: 1.0, height: 1.0 }
    }
}

/// Light settings carried by a light node. The fields after `two_sided` are left out of the JSON at their defaults,
/// so documents that do not use them keep their bytes.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Light {
    /// Shape and size.
    pub shape: LightShape,
    /// Strength in `unit`.
    pub power: f32,
    /// Unit of `power`.
    pub unit: PowerUnit,
    /// Colour.
    pub colour: LightColour,
    /// Visible to camera rays (the emitter itself is drawn).
    pub camera: bool,
    /// Contributes diffuse light.
    pub diffuse: bool,
    /// Appears in glossy reflections.
    pub specular: bool,
    /// Casts shadows.
    pub shadows: bool,
    /// Area lights emit from both faces.
    pub two_sided: bool,
    /// Rect and disc lights: spread of the emission in degrees, 0..180; 180 is Lambertian (`lighting::spread_exponent`).
    #[serde(skip_serializing_if = "is_full_spread")]
    pub spread: f32,
    /// Rect and disc lights: share of the half size, 0..1, over which the radiance fades to zero at the rim.
    #[serde(skip_serializing_if = "is_zero")]
    pub edge_softness: f32,
    /// Point and spot lights: an IES profile shaping (and with `intensity: file`, setting) the intensity.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub ies: Option<IesRef>,
    /// Light and shadow linking.
    #[serde(skip_serializing_if = "LightLinks::is_empty")]
    pub links: LightLinks,
}

fn is_full_spread(v: &f32) -> bool {
    *v == FULL_SPREAD
}

fn is_zero(v: &f32) -> bool {
    *v == 0.0
}

impl Default for Light {
    fn default() -> Self {
        Self {
            shape: LightShape::default(),
            power: 1000.0,
            unit: PowerUnit::Lumen,
            colour: LightColour::default(),
            camera: false,
            diffuse: true,
            specular: true,
            shadows: true,
            two_sided: false,
            spread: FULL_SPREAD,
            edge_softness: 0.0,
            ies: None,
            links: LightLinks::default(),
        }
    }
}

impl Light {
    /// Checks sizes, angles, power and colour.
    pub fn validate(&self) -> Result<()> {
        non_negative("light.power", self.power)?;
        match self.shape {
            LightShape::AreaRect { width, height } => {
                positive("light.width", width)?;
                positive("light.height", height)?;
            }
            LightShape::AreaDisc { radius } => positive("light.radius", radius)?,
            LightShape::Point { radius } => non_negative("light.radius", radius)?,
            LightShape::Spot { radius, cone_angle, blend } => {
                non_negative("light.radius", radius)?;
                range("light.cone_angle", cone_angle, 1.0e-4, fsh_core::math::PI - 1.0e-4)?;
                range("light.blend", blend, 0.0, 1.0)?;
            }
            LightShape::Sun { angular_diameter } => range("light.angular_diameter", angular_diameter, 0.0, 0.5)?,
        }
        match self.colour {
            LightColour::Rgb { rgb } => {
                for v in [rgb.r, rgb.g, rgb.b] {
                    non_negative("light.colour", v)?;
                }
            }
            LightColour::Kelvin { kelvin } => range("light.colour.kelvin", kelvin, 1000.0, 40000.0)?,
        }
        validate_spread(self.spread, self.edge_softness)?;
        if let Some(ies) = &self.ies {
            ies.validate()?;
        }
        self.links.validate()
    }
}

/// Clipping volume shape in node space (scaled by the node transform).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum CutawayShape {
    /// Removes the half space in front of the local XY plane (local +Z side).
    Plane,
    /// Removes the inside of a box of `size` centred at the origin.
    Box {
        #[serde(with = "ser::vec3")]
        size: Vec3,
    },
    /// Removes the inside of a sphere.
    Sphere { radius: f32 },
    /// Removes the inside of a cylinder along local Y.
    Cylinder { radius: f32, height: f32 },
}

/// How the cut surface is closed.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "mode", rename_all = "snake_case")]
pub enum CapMode {
    /// No cap; the cut shows the inside.
    None,
    /// Cap with the cut part's own material.
    PartMaterial,
    /// Cap with a flat colour.
    Colour {
        #[serde(with = "ser::rgb")]
        colour: Rgb,
    },
}

/// Cutaway settings carried by a cutaway node.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Cutaway {
    /// Volume shape.
    pub shape: CutawayShape,
    /// Cap mode.
    pub cap: CapMode,
    /// Whether the cut is active.
    pub enabled: bool,
    /// Nodes (with descendants) the cut affects; empty means every part.
    #[serde(with = "ser::key_vec")]
    pub targets: Vec<NodeId>,
    /// Removes the outside of the shape instead of its inside (for a plane, the half space behind it).
    #[serde(skip_serializing_if = "is_false")]
    pub invert: bool,
}

fn is_false(v: &bool) -> bool {
    !*v
}

impl Default for Cutaway {
    fn default() -> Self {
        Self { shape: CutawayShape::Plane, cap: CapMode::PartMaterial, enabled: true, targets: Vec::new(), invert: false }
    }
}

impl Cutaway {
    /// Checks the sizes.
    pub fn validate(&self) -> Result<()> {
        match self.shape {
            CutawayShape::Plane => {}
            CutawayShape::Box { size } => {
                positive("cutaway.size.x", size.x)?;
                positive("cutaway.size.y", size.y)?;
                positive("cutaway.size.z", size.z)?;
            }
            CutawayShape::Sphere { radius } => positive("cutaway.radius", radius)?,
            CutawayShape::Cylinder { radius, height } => {
                positive("cutaway.radius", radius)?;
                positive("cutaway.height", height)?;
            }
        }
        if let CapMode::Colour { colour } = self.cap {
            for v in [colour.r, colour.g, colour.b] {
                non_negative("cutaway.cap.colour", v)?;
            }
        }
        Ok(())
    }
}

/// What a node is.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum NodeKind {
    /// Container.
    Group,
    /// Geometry: one shared mesh and an optional material.
    Part {
        #[serde(with = "ser::key")]
        mesh: MeshKey,
        #[serde(default, with = "ser::key_opt")]
        material: Option<MaterialKey>,
    },
    /// Light source.
    Light { light: Light },
    /// Clipping volume.
    Cutaway { cutaway: Cutaway },
}

impl NodeKind {
    /// Stable kind name.
    pub fn name(&self) -> &'static str {
        match self {
            NodeKind::Group => "group",
            NodeKind::Part { .. } => "part",
            NodeKind::Light { .. } => "light",
            NodeKind::Cutaway { .. } => "cutaway",
        }
    }

    /// Checks the payload of the kind.
    pub fn validate(&self) -> Result<()> {
        match self {
            NodeKind::Group => Ok(()),
            NodeKind::Part { mesh, material } => {
                if !mesh.is_some() {
                    return Err(SceneError::value("part.mesh", "must not be the zero key"));
                }
                if matches!(material, Some(k) if !k.is_some()) {
                    return Err(SceneError::value("part.material", "must not be the zero key"));
                }
                Ok(())
            }
            NodeKind::Light { light } => light.validate(),
            NodeKind::Cutaway { cutaway } => cutaway.validate(),
        }
    }
}

/// One node of the scene tree.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Node {
    /// Display name (not unique).
    #[serde(default)]
    pub name: String,
    /// Kind and its payload.
    pub kind: NodeKind,
    /// Parent node; `None` for a root.
    #[serde(default, with = "ser::key_opt")]
    pub parent: Option<NodeId>,
    /// Ordered children.
    #[serde(default, with = "ser::key_vec")]
    pub children: Vec<NodeId>,
    /// Local transform relative to the parent.
    #[serde(default)]
    pub transform: Trs,
    /// Own visibility (effective visibility also needs every ancestor visible).
    #[serde(default = "yes")]
    pub visible: bool,
    /// Own lock (effective lock is set when any ancestor is locked).
    #[serde(default)]
    pub locked: bool,
    /// Per-ray visibility.
    #[serde(default)]
    pub rays: RayVisibility,
    /// Per-part colour that materials may read (one material, many tints).
    #[serde(default, with = "ser::rgb_opt")]
    pub colour: Option<Rgb>,
    /// Free string metadata.
    #[serde(default)]
    pub metadata: BTreeMap<String, String>,
    /// Gizmo pivot in local space; does not change the transform.
    #[serde(default, with = "ser::vec3_opt")]
    pub pivot: Option<Vec3>,
}

fn yes() -> bool {
    true
}

impl Node {
    /// Node of a kind with defaults for everything else.
    pub fn new(name: impl Into<String>, kind: NodeKind) -> Self {
        Self {
            name: name.into(),
            kind,
            parent: None,
            children: Vec::new(),
            transform: Trs::IDENTITY,
            visible: true,
            locked: false,
            rays: RayVisibility::ALL,
            colour: None,
            metadata: BTreeMap::new(),
            pivot: None,
        }
    }

    /// Checks the node's own values (not its links).
    pub fn validate(&self) -> Result<()> {
        self.transform.validate()?;
        self.kind.validate()?;
        if let Some(c) = self.colour {
            for v in [c.r, c.g, c.b] {
                non_negative("node.colour", v)?;
            }
        }
        if let Some(p) = self.pivot {
            for v in [p.x, p.y, p.z] {
                finite("node.pivot", v)?;
            }
        }
        Ok(())
    }

    /// Mesh key when this is a part.
    pub fn mesh(&self) -> Option<MeshKey> {
        match self.kind {
            NodeKind::Part { mesh, .. } => Some(mesh),
            _ => None,
        }
    }

    /// Material key when this is a part with a material.
    pub fn material(&self) -> Option<MaterialKey> {
        match self.kind {
            NodeKind::Part { material, .. } => material,
            _ => None,
        }
    }
}
