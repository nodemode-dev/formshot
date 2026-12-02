use crate::error::{Result, SceneError};
use crate::ser;
use fsh_core::{MaterialKey, TextureKey, Vec3};
use fsh_materials::ColourSpace;
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// An image projected onto the parts wearing a material (a decal), placed in the object space of those parts.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Label {
    /// Id, unique within the material; allocated when 0.
    pub id: u32,
    /// Display name.
    pub name: String,
    /// Image; a label without one is kept but draws nothing.
    #[serde(with = "ser::key_opt")]
    pub texture: Option<TextureKey>,
    /// Colour space of the image; the texture's hint, else sRGB, when absent.
    pub colour_space: Option<ColourSpace>,
    /// Centre of the label on the surface, object space (metres).
    pub origin: [f32; 3],
    /// Direction the label faces (projection axis), object space.
    pub normal: [f32; 3],
    /// Direction of the image's top before rotation, object space; must not be parallel to the normal.
    pub up: [f32; 3],
    /// Width and height in metres.
    pub size: [f32; 2],
    /// Radians about the normal, counter-clockwise seen from the front.
    pub rotation: f32,
    /// Thickness of the projection volume in metres, centred on the origin.
    pub depth: f32,
    /// 0..1.
    pub opacity: f32,
    /// Also prints on surfaces facing away from the normal.
    pub two_sided: bool,
    /// Drawn at all.
    pub visible: bool,
    /// Specular roughness under the label (0..1); the surface's when absent.
    pub roughness: Option<f32>,
    /// Metalness under the label (0..1); the surface's when absent.
    pub metalness: Option<f32>,
}

impl Default for Label {
    fn default() -> Self {
        Self {
            id: 0,
            name: "Label".into(),
            texture: None,
            colour_space: None,
            origin: [0.0, 0.0, 0.0],
            normal: [0.0, 0.0, 1.0],
            up: [0.0, 1.0, 0.0],
            size: [0.1, 0.1],
            rotation: 0.0,
            depth: 0.01,
            opacity: 1.0,
            two_sided: false,
            visible: true,
            roughness: None,
            metalness: None,
        }
    }
}

/// Every field a label's JSON holds.
pub const LABEL_FIELDS: [&str; 15] = [
    "id", "name", "texture", "colour_space", "origin", "normal", "up", "size", "rotation", "depth", "opacity", "two_sided",
    "visible", "roughness", "metalness",
];

/// Refuses a partial label naming a field labels do not have (command arguments; files keep unknown fields).
pub fn check_label_fields(partial: &Value) -> Result<()> {
    if let Some(k) = partial.as_object().and_then(|o| o.keys().find(|k| !LABEL_FIELDS.contains(&k.as_str()))) {
        return Err(SceneError::value("label", format!("labels have no field \"{k}\"")));
    }
    Ok(())
}

fn v3(a: [f32; 3]) -> Vec3 {
    Vec3::new(a[0], a[1], a[2])
}

impl Label {
    /// True when the label draws: visible and with an image.
    pub fn active(&self) -> bool {
        self.visible && self.texture.is_some_and(|t| t.is_some()) && self.opacity > 0.0
    }

    /// Checks the values against their ranges.
    pub fn validate(&self) -> Result<()> {
        let f = |s: &str| format!("labels.{}.{s}", self.id);
        let finite = |v: &[f32]| v.iter().all(|x| x.is_finite());
        if !finite(&self.origin) || !finite(&self.normal) || !finite(&self.up) || !self.rotation.is_finite() {
            return Err(SceneError::value(f("origin"), "origin, normal, up and rotation must be finite"));
        }
        if !self.size.iter().all(|s| s.is_finite() && *s > 0.0) {
            return Err(SceneError::value(f("size"), "width and height must be positive"));
        }
        if !(self.depth.is_finite() && self.depth > 0.0) {
            return Err(SceneError::value(f("depth"), "must be positive"));
        }
        if !(self.opacity.is_finite() && (0.0..=1.0).contains(&self.opacity)) {
            return Err(SceneError::value(f("opacity"), "must be within 0..1"));
        }
        for (name, v) in [("roughness", self.roughness), ("metalness", self.metalness)] {
            if v.is_some_and(|v| !(v.is_finite() && (0.0..=1.0).contains(&v))) {
                return Err(SceneError::value(f(name), "must be within 0..1"));
            }
        }
        let (n, u) = (v3(self.normal), v3(self.up));
        if n.length() < 1.0e-6 || u.length() < 1.0e-6 {
            return Err(SceneError::value(f("normal"), "normal and up must not be zero"));
        }
        if n.normalize().cross(u.normalize()).length() < 1.0e-4 {
            return Err(SceneError::value(f("up"), "must not be parallel to the normal"));
        }
        if self.texture.is_some_and(|t| !t.is_some()) {
            return Err(SceneError::value(f("texture"), "names the zero key"));
        }
        Ok(())
    }

    /// The unit frame (right, up, normal) after rotation; right = up x normal, so the image reads unmirrored from the
    /// front.
    pub fn frame(&self) -> (Vec3, Vec3, Vec3) {
        let n = v3(self.normal).normalize();
        let u0 = (v3(self.up) - n * n.dot(v3(self.up))).normalize();
        let r0 = u0.cross(n);
        let (s, c) = self.rotation.sin_cos();
        (r0 * c + u0 * s, u0 * c - r0 * s, n)
    }

    /// The twelve constants of the `Label` opcode: origin, right / width, up / height, normal / (depth / 2).
    pub fn consts(&self) -> [f32; 12] {
        let (r, u, n) = self.frame();
        let (r, u, n) = (r / self.size[0], u / self.size[1], n / (0.5 * self.depth));
        let o = self.origin;
        [o[0], o[1], o[2], r.x, r.y, r.z, u.x, u.y, u.z, n.x, n.y, n.z]
    }
}

/// `material.label_add` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialLabelAdd {
    /// Material.
    #[serde(alias = "material", with = "ser::key")]
    pub key: MaterialKey,
    /// Partial label over the defaults (stored in history as the full label with its id).
    #[serde(default)]
    pub label: Value,
    /// Position in the list; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
    /// Image file to add as a new texture for the label in the same step.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,
    /// Colour-space hint for the new texture.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub colour_space: Option<String>,
    /// Key of the new texture; allocated when `path` is given.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub texture_key: Option<TextureKey>,
}

/// `material.label_set` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialLabelSet {
    /// Material.
    #[serde(alias = "material", with = "ser::key")]
    pub key: MaterialKey,
    /// Label id.
    pub id: u32,
    /// Partial label merged onto the current one (stored in history as the full label).
    #[serde(default)]
    pub label: Value,
    /// Image file to add as a new texture and use for the label in the same step.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,
    /// Colour-space hint for the new texture.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub colour_space: Option<String>,
    /// Key of the new texture; allocated when `path` is given.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub texture_key: Option<TextureKey>,
}

/// `material.label_remove` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialLabelRef {
    /// Material.
    #[serde(alias = "material", with = "ser::key")]
    pub key: MaterialKey,
    /// Label id.
    pub id: u32,
}

/// `material.label_move` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialLabelMove {
    /// Material.
    #[serde(alias = "material", with = "ser::key")]
    pub key: MaterialKey,
    /// Label id.
    pub id: u32,
    /// New position in the list (clamped to the end); later labels draw over earlier ones.
    pub index: usize,
}

/// Checks a material's label list: each label, and ids non-zero and unique.
pub fn validate_labels(labels: &[Label]) -> Result<()> {
    let mut seen = std::collections::BTreeSet::new();
    for l in labels {
        if l.id == 0 || !seen.insert(l.id) {
            return Err(SceneError::value("labels", format!("label id {} is zero or appears twice", l.id)));
        }
        l.validate()?;
    }
    Ok(())
}
