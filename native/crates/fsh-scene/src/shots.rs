//! Shots: named views of the scene (camera, look, lighting, visibility and output) kept in the document.

mod choice;
pub mod commands;

pub use choice::VariantChoice;
pub use commands::{answer, ShotAdd, ShotApply, ShotDuplicate, ShotMove, ShotRef, ShotSet, ShotUpdate};

use crate::command::ChangeLevel;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::node::{LightColour, NodeKind, PowerUnit};
use crate::ser;
use crate::settings::{Camera, Environment, EnvironmentSource, Ground, ImageStyle, Projection, RenderSettings, ToneMap};
use crate::tx::Tx;
use fsh_core::NodeId;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

/// Prefix of the ids shots are given when none is asked for (`shot1`, `shot2`, ...).
pub const SHOT_ID_PREFIX: &str = "shot";

/// The document's shots, in the order the user keeps them.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(try_from = "StoredShots")]
pub struct Shots {
    /// Ordered shots.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub list: Vec<Shot>,
}

#[derive(Default, Deserialize)]
#[serde(default)]
struct StoredShots {
    list: Vec<Shot>,
}

impl TryFrom<StoredShots> for Shots {
    type Error = SceneError;

    fn try_from(s: StoredShots) -> Result<Self> {
        let shots = Shots { list: s.list };
        shots.validate()?;
        Ok(shots)
    }
}

impl Shots {
    /// Checks every shot and that no two share an id.
    pub fn validate(&self) -> Result<()> {
        for (i, s) in self.list.iter().enumerate() {
            s.validate()?;
            if self.list[..i].iter().any(|o| o.id == s.id) {
                return Err(SceneError::InvalidDocument(format!("two shots have the id \"{}\"", s.id)));
            }
        }
        Ok(())
    }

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
    #[serde(default, serialize_with = "ser::key_map::serialize", deserialize_with = "node_map", skip_serializing_if = "BTreeMap::is_empty")]
    pub lights: BTreeMap<NodeId, LightState>,
    /// Every node's own visibility by id.
    #[serde(default, serialize_with = "ser::key_map::serialize", deserialize_with = "node_map", skip_serializing_if = "BTreeMap::is_empty")]
    pub visibility: BTreeMap<NodeId, bool>,
    /// The chosen variants and model set.
    #[serde(default, skip_serializing_if = "VariantChoice::is_default")]
    pub variants: VariantChoice,
}

/// A node-keyed map read from decimal string keys, which also works from a parsed JSON value (journal replay),
/// where `ser::key_map`'s integer keys are refused.
fn node_map<'de, V: Deserialize<'de>, D: serde::Deserializer<'de>>(d: D) -> core::result::Result<BTreeMap<NodeId, V>, D::Error> {
    BTreeMap::<String, V>::deserialize(d)?
        .into_iter()
        .map(|(k, v)| {
            k.trim().parse::<u64>().map(|raw| (NodeId(raw), v)).map_err(|_| serde::de::Error::custom(format!("node id \"{k}\" is not a number")))
        })
        .collect()
}

fn light_state(doc: &Document, id: NodeId) -> Option<LightState> {
    let n = doc.node(id)?;
    match &n.kind {
        NodeKind::Light { light } => Some(LightState { visible: n.visible, power: light.power, unit: light.unit, colour: light.colour }),
        _ => None,
    }
}

fn same_view(now: &Camera, shot: &Camera) -> bool {
    *now == Camera { name: now.name.clone(), ..shot.clone() }
}

impl Shot {
    /// Captures the document as it is now: the active camera, look, lighting, visibility, output and variants.
    pub fn capture(doc: &Document, id: String, name: String, include: Include) -> Shot {
        let d = doc.data();
        let mut lights = BTreeMap::new();
        let mut visibility = BTreeMap::new();
        for (nid, n) in &d.nodes {
            visibility.insert(*nid, n.visible);
            if let Some(l) = light_state(doc, *nid) {
                lights.insert(*nid, l);
            }
        }
        Shot {
            id,
            name,
            include,
            camera: doc.active_camera().clone(),
            image_style: d.image_style,
            environment: d.environment.clone(),
            ground: d.ground,
            render: d.render,
            lights,
            visibility,
            variants: choice::current(doc),
        }
    }

    /// Checks the stored values the way the document checks its own.
    pub fn validate(&self) -> Result<()> {
        if self.id.trim().is_empty() {
            return Err(SceneError::value("shot.id", "must not be empty"));
        }
        self.camera.validate()?;
        self.image_style.validate()?;
        self.environment.validate()?;
        self.ground.validate()?;
        self.render.validate()?;
        for l in self.lights.values() {
            if !(l.power >= 0.0 && l.power.is_finite()) {
                return Err(SceneError::value("shot.lights.power", "must be a finite number of at least 0"));
            }
        }
        Ok(())
    }

    /// Nodes the shot names (under its include flags) that the document no longer has, or that are no longer lights.
    pub fn missing(&self, doc: &Document) -> Vec<NodeId> {
        let mut out = Vec::new();
        if self.include.lights {
            out.extend(self.lights.keys().filter(|id| light_state(doc, **id).is_none()).copied());
        }
        if self.include.visibility {
            out.extend(self.visibility.keys().filter(|id| doc.node(**id).is_none()).copied());
        }
        out.sort();
        out.dedup();
        out
    }

    /// True when applying the shot would change nothing it includes.
    pub fn matches(&self, doc: &Document) -> bool {
        let d = doc.data();
        let inc = self.include;
        (!inc.camera || same_view(doc.active_camera(), &self.camera))
            && (!inc.image || d.image_style == self.image_style)
            && (!inc.environment || d.environment == self.environment && d.ground == self.ground)
            && (!inc.render || d.render == self.render)
            && (!inc.lights || self.lights.iter().all(|(id, l)| light_state(doc, *id).is_none_or(|now| now == *l)))
            && (!inc.visibility || self.visibility.iter().all(|(id, v)| doc.node(*id).is_none_or(|n| n.visible == *v)))
            && (!inc.variants || choice::current(doc) == self.variants)
    }

    /// One line describing what the shot restores, for lists.
    pub fn summary(&self) -> String {
        let inc = self.include;
        let mut parts = Vec::new();
        if inc.camera {
            let c = &self.camera;
            let lens = match c.projection {
                Projection::Orthographic => format!("orthographic {} m", c.ortho_height),
                Projection::Perspective | Projection::ShiftedPerspective => format!("{} mm", c.focal_length_mm),
                Projection::Fisheye => format!("fisheye {} degrees", c.fisheye_fov_deg),
                Projection::Equirectangular => "equirectangular".into(),
                Projection::Cylindrical => "cylindrical".into(),
            };
            parts.push(format!("camera \"{}\" {lens}", c.name));
        }
        if inc.environment {
            let env = match &self.environment.source {
                EnvironmentSource::Sky { .. } => "sky".to_string(),
                EnvironmentSource::Hdri { path } => {
                    let file = path.rsplit(['/', '\\']).next().unwrap_or(path);
                    format!("HDRI {file}")
                }
                EnvironmentSource::Studio => "studio environment".to_string(),
                EnvironmentSource::Uniform { .. } => "uniform environment".to_string(),
            };
            parts.push(env);
        }
        if inc.lights && !self.lights.is_empty() {
            let on = self.lights.values().filter(|l| l.visible).count();
            parts.push(format!("{on} of {} lights on", self.lights.len()));
        }
        if inc.visibility {
            let hidden = self.visibility.values().filter(|v| !**v).count();
            if hidden > 0 {
                parts.push(format!("{hidden} hidden"));
            }
        }
        if inc.image {
            parts.push(format!("exposure {:+.1} EV, {}", self.image_style.exposure, tone_map_name(&self.image_style)));
        }
        if inc.render {
            parts.push(format!("{}x{} at {} samples", self.render.width, self.render.height, self.render.samples));
        }
        if inc.variants && !self.variants.is_default() {
            let n = self.variants.variants.len() + usize::from(self.variants.model_set.is_some());
            parts.push(format!("{n} variant choices"));
        }
        if parts.is_empty() {
            "nothing included".into()
        } else {
            parts.join(", ")
        }
    }
}

fn tone_map_name(s: &ImageStyle) -> &'static str {
    match s.tone_map {
        ToneMap::Neutral => "neutral",
        ToneMap::Agx => "AgX",
        ToneMap::Aces => "ACES",
        ToneMap::Srgb => "sRGB",
        ToneMap::Raw => "raw",
        ToneMap::Ocio(_) => "OCIO view",
    }
}

fn unknown(id: &str) -> SceneError {
    SceneError::value("id", format!("no shot has the id \"{id}\""))
}

/// Restores the parts of shot `id` its include flags name, through the transaction (one undo step with whatever else
/// the calling command does). Light and visibility entries whose node is gone are skipped (`Shot::missing` lists them).
pub(crate) fn apply_shot(tx: &mut Tx, id: &str) -> Result<ChangeLevel> {
    let shot = tx.doc.data().shots.get(id).cloned().ok_or_else(|| unknown(id))?;
    shot.validate()?;
    let inc = shot.include;
    let mut scene = false;
    if inc.camera && !same_view(tx.doc.active_camera(), &shot.camera) {
        let found = tx.doc.cameras().iter().position(|c| same_view(c, &shot.camera));
        let (cams, active) = tx.cameras_mut();
        match found {
            Some(i) => *active = i,
            None => {
                let name = cams[*active].name.clone();
                cams[*active] = Camera { name, ..shot.camera.clone() };
            }
        }
        scene = true;
    }
    if inc.environment {
        let mut env = shot.environment.clone();
        if env.backplate.is_some_and(|b| !tx.doc.textures().contains_key(&b.texture)) {
            env.backplate = None;
        }
        if env.background_image.is_some_and(|b| !tx.doc.textures().contains_key(&b.texture)) {
            env.background_image = None;
        }
        if *tx.doc.environment() != env {
            tx.set_environment(env);
            scene = true;
        }
        if *tx.doc.ground() != shot.ground {
            tx.set_ground(shot.ground);
            scene = true;
        }
    }
    if inc.render && *tx.doc.render_settings() != shot.render {
        tx.set_render(shot.render);
        scene = true;
    }
    if inc.visibility {
        for (nid, v) in &shot.visibility {
            if tx.doc.node(*nid).is_some_and(|n| n.visible != *v) {
                tx.node_mut(*nid)?.visible = *v;
                scene = true;
            }
        }
    }
    if inc.lights {
        for (nid, l) in &shot.lights {
            if light_state(tx.doc, *nid).is_none_or(|now| now == *l) {
                continue;
            }
            let n = tx.node_mut(*nid)?;
            n.visible = l.visible;
            if let NodeKind::Light { light } = &mut n.kind {
                light.power = l.power;
                light.unit = l.unit;
                light.colour = l.colour;
            }
            scene = true;
        }
    }
    let mut level = if scene { ChangeLevel::Full } else { ChangeLevel::None };
    if inc.image && *tx.doc.image_style() != shot.image_style {
        tx.set_image_style(shot.image_style);
        level = level.max(ChangeLevel::Display);
    }
    if inc.variants {
        level = level.max(choice::apply(tx, &shot.variants)?);
    }
    Ok(level)
}

/// A copy of the document with shot `id` applied, for rendering; the document itself is not changed.
pub fn shot_document(doc: &Document, id: &str) -> Result<Document> {
    let mut copy = doc.clone();
    let mut tx = Tx::new(&mut copy);
    apply_shot(&mut tx, id)?;
    tx.finish();
    Ok(copy)
}
