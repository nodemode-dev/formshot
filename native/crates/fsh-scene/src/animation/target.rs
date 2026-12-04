//! What a track drives: reading and writing one value of the document, and turning JSON into a key value.

use super::KeyValue;
use crate::document::DocumentData;
use crate::error::{Result, SceneError};
use crate::material::SurfaceParams;
use crate::node::{Light, LightColour, LightShape, NodeKind, Trs};
use crate::settings::Camera;
use fsh_core::{MaterialKey, NodeId, Quat, Rgb, Vec3};
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// A node or material key as a number or a decimal string.
mod lenient_key {
    use fsh_core::DocKey;
    use serde::{Deserialize, Deserializer, Serializer};

    #[derive(Deserialize)]
    #[serde(untagged)]
    enum Raw {
        Num(u64),
        Text(String),
    }

    pub fn serialize<K: DocKey, S: Serializer>(k: &K, s: S) -> Result<S::Ok, S::Error> {
        s.serialize_u64(k.raw())
    }

    pub fn deserialize<'de, K: DocKey, D: Deserializer<'de>>(d: D) -> Result<K, D::Error> {
        match Raw::deserialize(d)? {
            Raw::Num(n) => Ok(K::from_raw(n)),
            Raw::Text(t) => t.trim().parse::<u64>().map(K::from_raw).map_err(serde::de::Error::custom),
        }
    }
}

/// The value a track drives.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case", deny_unknown_fields)]
pub enum Target {
    /// A node's local translation, rotation or scale.
    Transform {
        /// Node.
        #[serde(with = "lenient_key")]
        node: NodeId,
        /// Part of the transform.
        field: TransformField,
    },
    /// A saved camera's field, by camera index.
    Camera {
        /// Camera index.
        camera: usize,
        /// Field.
        field: CameraField,
    },
    /// A material's surface parameter (a `SurfaceParams` field name: numbers and colours).
    Material {
        /// Material.
        #[serde(with = "lenient_key")]
        material: MaterialKey,
        /// Parameter name, for example `base_color` or `specular_roughness`.
        param: String,
    },
    /// A light node's field.
    Light {
        /// Light node.
        #[serde(with = "lenient_key")]
        node: NodeId,
        /// Field.
        field: LightField,
    },
    /// A node's own visibility (always stepped).
    Visibility {
        /// Node.
        #[serde(with = "lenient_key")]
        node: NodeId,
    },
}

/// Part of a node transform.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TransformField {
    /// Translation in metres.
    Translation,
    /// Rotation, keyed as a quaternion and interpolated by slerp.
    Rotation,
    /// Per-axis scale.
    Scale,
}

/// A keyable camera field.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CameraField {
    /// Eye position, metres.
    Position,
    /// Point looked at, metres.
    Target,
    /// Viewing direction and roll as a quaternion (the camera looks along its local -Z with +Y up); keeps the
    /// distance to the target.
    Orientation,
    /// Lens focal length, millimetres.
    FocalLength,
    /// Horizontal field of view, degrees (sets the focal length through the sensor width).
    Fov,
    /// Focus distance, metres (0 focuses on the target).
    FocusDistance,
    /// Aperture as an f-number.
    Aperture,
}

/// A keyable light field.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LightField {
    /// Strength in the light's unit.
    Power,
    /// Colour as ACEScg red, green, blue.
    Colour,
    /// Colour as a black-body temperature in kelvin.
    Temperature,
    /// Spread of rect and disc lights, degrees.
    Spread,
    /// Whether the emitter itself is seen by the camera (stepped).
    Visible,
}

/// The shape of a target's value.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ValueKind {
    /// One number.
    Scalar,
    /// On or off, as 1 or 0; always stepped.
    Switch,
    /// Three numbers (positions, scales).
    Vector,
    /// Three colour components (ACEScg).
    Colour,
    /// A unit quaternion x, y, z, w, interpolated by slerp.
    Rotation,
}

impl ValueKind {
    /// Numbers in a value of this kind.
    pub fn count(self) -> usize {
        match self {
            ValueKind::Scalar | ValueKind::Switch => 1,
            ValueKind::Vector | ValueKind::Colour => 3,
            ValueKind::Rotation => 4,
        }
    }
}

fn v3(v: Vec3) -> KeyValue {
    KeyValue(vec![v.x, v.y, v.z])
}

fn rgb(c: Rgb) -> KeyValue {
    KeyValue(vec![c.r, c.g, c.b])
}

fn quat(q: Quat) -> KeyValue {
    KeyValue(vec![q.x, q.y, q.z, q.w])
}

fn as_v3(v: &KeyValue) -> Vec3 {
    let a = &v.0;
    Vec3::new(a.first().copied().unwrap_or(0.0), a.get(1).copied().unwrap_or(0.0), a.get(2).copied().unwrap_or(0.0))
}

fn as_rgb(v: &KeyValue) -> Rgb {
    let p = as_v3(v);
    Rgb::new(p.x, p.y, p.z)
}

fn as_quat(v: &KeyValue) -> Quat {
    let a = &v.0;
    match a.as_slice() {
        [x, y, z, w] => Quat::new(*x, *y, *z, *w).normalize(),
        _ => Quat::IDENTITY,
    }
}

/// The rotation of a camera that looks from `position` at `target` with `up` as its up hint.
pub(crate) fn look_rotation(position: Vec3, target: Vec3, up: Vec3) -> Quat {
    let f = (target - position).normalize_or(-Vec3::Z);
    let r = f.cross(up).try_normalize().unwrap_or_else(|| f.cross(Vec3::X).normalize_or(Vec3::X));
    let u = r.cross(f);
    let b = -f;
    let (m00, m10, m20) = (r.x, r.y, r.z);
    let (m01, m11, m21) = (u.x, u.y, u.z);
    let (m02, m12, m22) = (b.x, b.y, b.z);
    let trace = m00 + m11 + m22;
    let q = if trace > 0.0 {
        let s = (trace + 1.0).sqrt() * 2.0;
        Quat::new((m21 - m12) / s, (m02 - m20) / s, (m10 - m01) / s, 0.25 * s)
    } else if m00 > m11 && m00 > m22 {
        let s = (1.0 + m00 - m11 - m22).sqrt() * 2.0;
        Quat::new(0.25 * s, (m01 + m10) / s, (m02 + m20) / s, (m21 - m12) / s)
    } else if m11 > m22 {
        let s = (1.0 + m11 - m00 - m22).sqrt() * 2.0;
        Quat::new((m01 + m10) / s, 0.25 * s, (m12 + m21) / s, (m02 - m20) / s)
    } else {
        let s = (1.0 + m22 - m00 - m11).sqrt() * 2.0;
        Quat::new((m02 + m20) / s, (m12 + m21) / s, 0.25 * s, (m10 - m01) / s)
    };
    q.normalize()
}

fn fov_of(c: &Camera) -> f32 {
    (2.0 * (c.sensor_width_mm / (2.0 * c.focal_length_mm.max(1.0e-6))).atan()).to_degrees()
}

fn light_rgb(c: &LightColour) -> Rgb {
    match *c {
        LightColour::Rgb { rgb } => rgb,
        LightColour::Kelvin { kelvin } => Rgb::from_kelvin(kelvin),
    }
}

fn params_json(p: &SurfaceParams) -> Value {
    serde_json::to_value(p).unwrap_or(Value::Null)
}

/// The names of the keyable surface parameters (numbers and colours), in field order.
pub fn material_params() -> Vec<(String, ValueKind)> {
    match params_json(&SurfaceParams::default()) {
        Value::Object(o) => o
            .into_iter()
            .filter_map(|(k, v)| match v {
                Value::Number(_) => Some((k, ValueKind::Scalar)),
                Value::Array(a) if a.len() == 3 => Some((k, ValueKind::Colour)),
                _ => None,
            })
            .collect(),
        _ => Vec::new(),
    }
}

fn param_kind(param: &str) -> Option<ValueKind> {
    material_params().into_iter().find(|(k, _)| k == param).map(|(_, kind)| kind)
}

fn unknown_param(param: &str) -> SceneError {
    SceneError::value("target.param", format!("{param:?} is not a keyable surface parameter (numbers and colours only)"))
}

fn not_a_light(id: NodeId) -> SceneError {
    SceneError::WrongKind { node: id, expected: "light" }
}

impl Target {
    /// The shape of this target's value (material parameters are looked up by name).
    pub fn kind(&self) -> Result<ValueKind> {
        Ok(match self {
            Target::Transform { field: TransformField::Rotation, .. } => ValueKind::Rotation,
            Target::Transform { .. } => ValueKind::Vector,
            Target::Camera { field, .. } => match field {
                CameraField::Position | CameraField::Target => ValueKind::Vector,
                CameraField::Orientation => ValueKind::Rotation,
                _ => ValueKind::Scalar,
            },
            Target::Material { param, .. } => param_kind(param).ok_or_else(|| unknown_param(param))?,
            Target::Light { field, .. } => match field {
                LightField::Colour => ValueKind::Colour,
                LightField::Visible => ValueKind::Switch,
                _ => ValueKind::Scalar,
            },
            Target::Visibility { .. } => ValueKind::Switch,
        })
    }

    /// The node the target belongs to, if any.
    pub fn node(&self) -> Option<NodeId> {
        match self {
            Target::Transform { node, .. } | Target::Light { node, .. } | Target::Visibility { node } => Some(*node),
            _ => None,
        }
    }

    /// Short readable label, for status listings.
    pub fn label(&self) -> String {
        match self {
            Target::Transform { node, field } => format!("node {} {}", node.raw(), enum_name(field)),
            Target::Camera { camera, field } => format!("camera {camera} {}", enum_name(field)),
            Target::Material { material, param } => format!("material {} {param}", material.raw()),
            Target::Light { node, field } => format!("light {} {}", node.raw(), enum_name(field)),
            Target::Visibility { node } => format!("node {} visible", node.raw()),
        }
    }

    /// Checks the target exists in the document and is of the right kind.
    pub fn check(&self, d: &DocumentData) -> Result<()> {
        self.read(d).map(|_| ())
    }

    /// The target's current value in the document.
    pub fn read(&self, d: &DocumentData) -> Result<KeyValue> {
        Ok(match self {
            Target::Transform { node, field } => {
                let t = &d.nodes.get(node).ok_or(SceneError::UnknownNode(*node))?.transform;
                match field {
                    TransformField::Translation => v3(t.translation),
                    TransformField::Rotation => quat(t.rotation.normalize()),
                    TransformField::Scale => v3(t.scale),
                }
            }
            Target::Camera { camera, field } => {
                let c = d.cameras.get(*camera).ok_or(SceneError::UnknownCamera(*camera))?;
                match field {
                    CameraField::Position => v3(c.position),
                    CameraField::Target => v3(c.target),
                    CameraField::Orientation => quat(look_rotation(c.position, c.target, c.up)),
                    CameraField::FocalLength => KeyValue::scalar(c.focal_length_mm),
                    CameraField::Fov => KeyValue::scalar(fov_of(c)),
                    CameraField::FocusDistance => KeyValue::scalar(c.focus_distance),
                    CameraField::Aperture => KeyValue::scalar(c.f_number),
                }
            }
            Target::Material { material, param } => {
                let m = d.materials.get(material).ok_or(SceneError::UnknownMaterial(*material))?;
                read_param(&m.params, param)?
            }
            Target::Light { node, field } => {
                let n = d.nodes.get(node).ok_or(SceneError::UnknownNode(*node))?;
                let NodeKind::Light { light } = &n.kind else { return Err(not_a_light(*node)) };
                match field {
                    LightField::Power => KeyValue::scalar(light.power),
                    LightField::Colour => rgb(light_rgb(&light.colour)),
                    LightField::Temperature => KeyValue::scalar(match light.colour {
                        LightColour::Kelvin { kelvin } => kelvin,
                        LightColour::Rgb { .. } => 6500.0,
                    }),
                    LightField::Spread => KeyValue::scalar(light.spread),
                    LightField::Visible => KeyValue::scalar(if light.camera { 1.0 } else { 0.0 }),
                }
            }
            Target::Visibility { node } => {
                let n = d.nodes.get(node).ok_or(SceneError::UnknownNode(*node))?;
                KeyValue::scalar(if n.visible { 1.0 } else { 0.0 })
            }
        })
    }

    /// Writes a value into the document; a target that no longer exists is skipped.
    pub fn write(&self, d: &mut DocumentData, v: &KeyValue) {
        match self {
            Target::Transform { node, field } => {
                if let Some(n) = d.nodes.get_mut(node) {
                    write_trs(&mut n.transform, *field, v);
                }
            }
            Target::Camera { camera, field } => {
                if let Some(c) = d.cameras.get_mut(*camera) {
                    write_camera(c, *field, v);
                }
            }
            Target::Material { material, param } => {
                if let Some(m) = d.materials.get_mut(material) {
                    write_param(&mut m.params, param, v);
                }
            }
            Target::Light { node, field } => {
                if let Some(NodeKind::Light { light }) = d.nodes.get_mut(node).map(|n| &mut n.kind) {
                    write_light(light, *field, v);
                }
            }
            Target::Visibility { node } => {
                if let Some(n) = d.nodes.get_mut(node) {
                    n.visible = v.first() >= 0.5;
                }
            }
        }
    }

    /// Checks that writing `v` leaves the target's object valid (ranges, non-zero scale, lens limits).
    pub fn check_value(&self, d: &DocumentData, v: &KeyValue) -> Result<()> {
        if v.0.len() != self.kind()?.count() || v.0.iter().any(|x| !x.is_finite()) {
            return Err(SceneError::value("value", format!("{} needs {} finite number(s)", self.label(), self.kind()?.count())));
        }
        match self {
            Target::Transform { node, field } => {
                let mut t = d.nodes.get(node).ok_or(SceneError::UnknownNode(*node))?.transform;
                write_trs(&mut t, *field, v);
                t.validate()
            }
            Target::Camera { camera, field } => {
                let mut c = d.cameras.get(*camera).ok_or(SceneError::UnknownCamera(*camera))?.clone();
                write_camera(&mut c, *field, v);
                c.validate()
            }
            Target::Material { material, param } => {
                let mut p = d.materials.get(material).ok_or(SceneError::UnknownMaterial(*material))?.params;
                write_param(&mut p, param, v);
                p.validate()
            }
            Target::Light { node, field } => {
                let n = d.nodes.get(node).ok_or(SceneError::UnknownNode(*node))?;
                let NodeKind::Light { light } = &n.kind else { return Err(not_a_light(*node)) };
                if *field == LightField::Spread && !matches!(light.shape, LightShape::AreaRect { .. } | LightShape::AreaDisc { .. }) {
                    return Err(SceneError::value("target.field", "spread belongs to rect and disc lights"));
                }
                let mut l = light.clone();
                write_light(&mut l, *field, v);
                l.validate()
            }
            Target::Visibility { node } => d.nodes.get(node).map(|_| ()).ok_or(SceneError::UnknownNode(*node)),
        }
    }

    /// Turns JSON into a value of this target's kind: a number, true or false for switches, three numbers or an sRGB
    /// hex string for colours, and for rotations a quaternion `[x, y, z, w]` or Euler angles `[x, y, z]` in degrees
    /// (applied X, then Y, then Z about the fixed axes).
    pub fn parse_value(&self, v: &Value) -> Result<KeyValue> {
        let kind = self.kind()?;
        let bad = || SceneError::InvalidArguments(format!("value {v} does not fit {} ({})", self.label(), enum_name(&kind)));
        let nums = |a: &Vec<Value>| -> Option<Vec<f32>> { a.iter().map(|x| x.as_f64().map(|f| f as f32)).collect() };
        let out = match (kind, v) {
            (ValueKind::Scalar, Value::Number(n)) => KeyValue::scalar(n.as_f64().ok_or_else(bad)? as f32),
            (ValueKind::Switch, Value::Bool(b)) => KeyValue::scalar(if *b { 1.0 } else { 0.0 }),
            (ValueKind::Switch, Value::Number(n)) => KeyValue::scalar(if n.as_f64().unwrap_or(0.0) >= 0.5 { 1.0 } else { 0.0 }),
            (ValueKind::Colour, Value::String(s)) => rgb(Rgb::from_srgb_hex(s).map_err(|_| bad())?),
            (ValueKind::Vector | ValueKind::Colour, Value::Array(a)) if a.len() == 3 => KeyValue(nums(a).ok_or_else(bad)?),
            (ValueKind::Rotation, Value::Array(a)) if a.len() == 4 => {
                let q = nums(a).ok_or_else(bad)?;
                let q = Quat::new(q[0], q[1], q[2], q[3]);
                if q.dot(q) < 1.0e-12 || !q.dot(q).is_finite() {
                    return Err(bad());
                }
                quat(q.normalize())
            }
            (ValueKind::Rotation, Value::Array(a)) if a.len() == 3 => {
                let e = nums(a).ok_or_else(bad)?;
                quat(Quat::from_euler_xyz(e[0].to_radians(), e[1].to_radians(), e[2].to_radians()).normalize())
            }
            _ => return Err(bad()),
        };
        Ok(out)
    }
}

/// The snake_case name a serde enum value serialises to.
pub(crate) fn enum_name<T: Serialize>(v: &T) -> String {
    serde_json::to_value(v).ok().and_then(|v| v.as_str().map(str::to_owned)).unwrap_or_default()
}

fn write_trs(t: &mut Trs, field: TransformField, v: &KeyValue) {
    match field {
        TransformField::Translation => t.translation = as_v3(v),
        TransformField::Rotation => t.rotation = as_quat(v),
        TransformField::Scale => t.scale = as_v3(v),
    }
}

fn write_camera(c: &mut Camera, field: CameraField, v: &KeyValue) {
    match field {
        CameraField::Position => c.position = as_v3(v),
        CameraField::Target => c.target = as_v3(v),
        CameraField::Orientation => {
            let q = as_quat(v);
            let dist = (c.target - c.position).length().max(1.0e-3);
            c.target = c.position + q.rotate(-Vec3::Z) * dist;
            c.up = q.rotate(Vec3::Y);
        }
        CameraField::FocalLength => c.focal_length_mm = v.first(),
        CameraField::Fov => {
            let half = (v.first().clamp(1.0e-3, 179.9) * 0.5).to_radians();
            c.focal_length_mm = c.sensor_width_mm / (2.0 * half.tan());
        }
        CameraField::FocusDistance => c.focus_distance = v.first(),
        CameraField::Aperture => c.f_number = v.first(),
    }
}

fn write_light(l: &mut Light, field: LightField, v: &KeyValue) {
    match field {
        LightField::Power => l.power = v.first(),
        LightField::Colour => l.colour = LightColour::Rgb { rgb: as_rgb(v) },
        LightField::Temperature => l.colour = LightColour::Kelvin { kelvin: v.first() },
        LightField::Spread => l.spread = v.first(),
        LightField::Visible => l.camera = v.first() >= 0.5,
    }
}

fn read_param(p: &SurfaceParams, param: &str) -> Result<KeyValue> {
    let kind = param_kind(param).ok_or_else(|| unknown_param(param))?;
    let j = params_json(p);
    let field = j.get(param).ok_or_else(|| unknown_param(param))?;
    Ok(match (kind, field) {
        (ValueKind::Scalar, Value::Number(n)) => KeyValue::scalar(n.as_f64().unwrap_or(0.0) as f32),
        (_, Value::Array(a)) => KeyValue(a.iter().map(|x| x.as_f64().unwrap_or(0.0) as f32).collect()),
        _ => return Err(unknown_param(param)),
    })
}

fn write_param(p: &mut SurfaceParams, param: &str, v: &KeyValue) {
    let mut j = params_json(p);
    let Some(slot) = j.get_mut(param) else { return };
    *slot = v.to_json();
    if let Ok(np) = serde_json::from_value::<SurfaceParams>(j) {
        *p = np;
    }
}
