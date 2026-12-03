//! Shots: named views of the scene (camera, look, lighting, visibility and output) kept in the document.

mod choice;

pub use choice::VariantChoice;

use crate::node::{LightColour, PowerUnit};
use crate::ser;
use crate::settings::{Camera, Environment, Ground, ImageStyle, RenderSettings};
use fsh_core::NodeId;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

/// Prefix of the ids shots are given when none is asked for (`shot1`, `shot2`, ...).
pub const SHOT_ID_PREFIX: &str = "shot";

/// The document's shots, in the order the user keeps them.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Shots {
    /// Ordered shots.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub list: Vec<Shot>,
}

impl Shots {
    /// True when nothing is stored, so the block is left out of the file.
    pub fn is_empty(&self) -> bool {
        *self == Self::default()
    }

    /// One shot by id.
    pub fn get(&self, id: &str) -> Option<&Shot> {
        self.list.iter().find(|s| s.id == id)
    }

    /// Position of a shot in the list.
    pub fn index_of(&self, id: &str) -> Option<usize> {
        self.list.iter().position(|s| s.id == id)
    }

    /// The prefix followed by the lowest number no shot uses.
    pub fn free_id(&self) -> String {
        (1u64..)
            .map(|n| format!("{SHOT_ID_PREFIX}{n}"))
            .find(|id| self.get(id).is_none())
            .unwrap_or_else(|| SHOT_ID_PREFIX.to_string())
    }
}

/// Which parts of the captured state a shot restores when applied. Everything is captured either way, so a part
/// turned on later restores what was there when the shot was taken.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default, deny_unknown_fields)]
pub struct Include {
    /// The camera (position, aim, lens, focus and aperture).
    pub camera: bool,
    /// The image style (exposure, white balance, tones, display transform).
    pub image: bool,
    /// The environment and the ground.
    pub environment: bool,
    /// The render settings (size, samples, bounces, passes, denoising).
    pub render: bool,
    /// Each light node's on or off, power and colour.
    pub lights: bool,
    /// Each node's own visibility.
    pub visibility: bool,
    /// The chosen material variants and model set.
    pub variants: bool,
}

impl Default for Include {
    fn default() -> Self {
        Self { camera: true, image: true, environment: true, render: true, lights: true, visibility: true, variants: true }
    }
}

impl Include {
    /// Field names in schema order.
    pub const FIELDS: [&'static str; 7] = ["camera", "image", "environment", "render", "lights", "visibility", "variants"];

    /// Names of the parts that are on.
    pub fn names(&self) -> Vec<&'static str> {
        let on = [self.camera, self.image, self.environment, self.render, self.lights, self.visibility, self.variants];
        Self::FIELDS.iter().zip(on).filter(|(_, o)| *o).map(|(n, _)| *n).collect()
    }
}

/// What a shot keeps of one light node.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct LightState {
    /// On (the node's own visibility).
    pub visible: bool,
    /// Strength in `unit`.
    pub power: f32,
    /// Unit of `power`.
    pub unit: PowerUnit,
    /// Colour.
    pub colour: LightColour,
}

/// One named view of the scene.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Shot {
    /// Short id, unique among the shots, never changed by renaming.
    pub id: String,
    /// Display name.
    pub name: String,
    /// What applying the shot restores.
    #[serde(default)]
    pub include: Include,
    /// A copy of the camera that was active (lens and focus included).
    pub camera: Camera,
    /// Image style.
    pub image_style: ImageStyle,
    /// Environment.
    pub environment: Environment,
    /// Ground.
    pub ground: Ground,
    /// Render settings.
    pub render: RenderSettings,
    /// Every light node's state by id.
    #[serde(default, with = "ser::key_map", skip_serializing_if = "BTreeMap::is_empty")]
    pub lights: BTreeMap<NodeId, LightState>,
    /// Every node's own visibility by id.
    #[serde(default, with = "ser::key_map", skip_serializing_if = "BTreeMap::is_empty")]
    pub visibility: BTreeMap<NodeId, bool>,
    /// The chosen variants and model set.
    #[serde(default, skip_serializing_if = "VariantChoice::is_default")]
    pub variants: VariantChoice,
}
