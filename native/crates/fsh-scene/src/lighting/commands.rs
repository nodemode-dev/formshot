//! Arguments, resolve and apply of the lighting commands (`light.*`, `environment.*_pin`, `environment.set_image`);
//! the command table in command.rs names them.

use super::{lenient_keys, Backplate, BackgroundImage, EnvPin, IesIntensity, IesRef};
use crate::command::{editable, fresh, full_value, patched, unresolved, ChangeLevel};
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::material::{TextureRef, TextureRole};
use crate::node::{Light, LightShape, NodeKind};
use crate::ser;
use crate::tx::Tx;
use fsh_core::{DocKey, NodeId, TextureKey};
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// `light.set_ies` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LightSetIes {
    /// Light node.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// Existing document texture holding the `.ies` file.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub texture: Option<TextureKey>,
    /// A file to add as a new texture reference in the same step (the engine's `light.load_ies` embeds it first).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,
    /// Intensity multiplier.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub multiplier: Option<f32>,
    /// Turn about the light's axis, radians.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub rotation: Option<f32>,
    /// Strength from the light's power or from the file.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub intensity: Option<IesIntensity>,
    /// Remove the profile.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub clear: bool,
    /// Key of the new texture; allocated when `path` is given.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub texture_key: Option<TextureKey>,
}

/// Which list `light.set_links` edits.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LinkList {
    /// Parts lit (only these).
    Include,
    /// Parts not lit.
    Exclude,
    /// Parts casting the light's shadows (only these).
    ShadowInclude,
    /// Parts casting none of its shadows.
    ShadowExclude,
}

/// How `light.set_links` changes the list.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LinkOp {
    /// Replace the list with `nodes`.
    #[default]
    Set,
    /// Append the `nodes` not already listed.
    Add,
    /// Drop `nodes` from the list.
    Remove,
    /// Empty the list.
    Clear,
}

/// `light.set_links` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct LightSetLinks {
    /// Light nodes to change.
    #[serde(with = "lenient_keys")]
    pub ids: Vec<NodeId>,
    /// The list.
    pub list: LinkList,
    /// The change.
    #[serde(default)]
    pub op: LinkOp,
    /// Nodes (groups stand for their descendants).
    #[serde(default, with = "lenient_keys")]
    pub nodes: Vec<NodeId>,
}

/// `environment.add_pin` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct EnvironmentAddPin {
    /// Partial pin over the defaults; the id is chosen when absent or zero (stored as the full pin).
    #[serde(default)]
    pub pin: Value,
    /// Position in the list; last when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub index: Option<usize>,
}

/// `environment.set_pin` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct EnvironmentSetPin {
    /// Pin id.
    pub id: u32,
    /// Partial pin merged onto the current one (stored as the full pin).
    pub values: Value,
}

/// `environment.remove_pin` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct EnvironmentPinRef {
    /// Pin id.
    pub id: u32,
}

/// Which picture `environment.set_image` sets.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ImageRole {
    /// `environment.backplate`.
    Backplate,
    /// `environment.background_image`.
    Background,
}

/// `environment.set_image` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct EnvironmentSetImage {
    /// Backplate or background image.
    pub role: ImageRole,
    /// Existing document texture.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub texture: Option<TextureKey>,
    /// A picture file to add as a new texture reference in the same step.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,
    /// Colour-space hint for the new texture.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub colour_space: Option<String>,
    /// Partial block (fit, intensity, enabled, rotation, reflections); stored as the full block.
    #[serde(default)]
    pub values: Value,
    /// Remove the picture.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub clear: bool,
    /// Key of the new texture; allocated when `path` is given.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub texture_key: Option<TextureKey>,
}

fn light_of(doc: &Document, id: NodeId) -> Result<&Light> {
    match &doc.get_node(id)?.kind {
        NodeKind::Light { light } => Ok(light),
        _ => Err(SceneError::WrongKind { node: id, expected: "light" }),
    }
}

fn add_texture(tx: &mut Tx, path: &Option<String>, key: Option<TextureKey>, colour_space: Option<String>) -> Result<Option<TextureKey>> {
    let Some(path) = path else { return Ok(None) };
    let key = key.ok_or_else(unresolved)?;
    if !key.is_some() || tx.doc.textures().contains_key(&key) {
        return Err(SceneError::KeyNotFresh(key.raw()));
    }
    let t = TextureRef { path: path.clone(), role: TextureRole::Other, uv_set: 0, colour_space };
    t.validate()?;
    tx.doc.observe(key.raw());
    tx.set_texture(key, Some(t));
    Ok(Some(key))
}

fn light_level(doc: &Document, id: NodeId) -> ChangeLevel {
    if doc.is_visible(id) {
        ChangeLevel::Full
    } else {
        ChangeLevel::None
    }
}

impl LightSetIes {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let cur = light_of(doc, self.id)?.ies;
        if self.clear {
            self.path = None;
            self.texture_key = None;
            return Ok(());
        }
        self.texture_key = match self.path {
            Some(_) => Some(fresh(doc, self.texture_key)?),
            None => None,
        };
        let texture = self.texture_key.or(self.texture).or(cur.map(|c| c.texture));
        let Some(texture) = texture else {
            return Err(SceneError::InvalidArguments("light.set_ies needs texture or path when the light has no profile".into()));
        };
        let base = cur.unwrap_or(IesRef { texture, multiplier: 1.0, rotation: 0.0, intensity: IesIntensity::Power });
        self.texture = Some(texture);
        self.multiplier = Some(self.multiplier.unwrap_or(base.multiplier));
        self.rotation = Some(self.rotation.unwrap_or(base.rotation));
        self.intensity = Some(self.intensity.unwrap_or(base.intensity));
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<(ChangeLevel, Vec<u64>)> {
        editable(tx.doc, self.id)?;
        let mut light = light_of(tx.doc, self.id)?.clone();
        let mut created = Vec::new();
        if self.clear {
            light.ies = None;
        } else {
            if !matches!(light.shape, LightShape::Point { .. } | LightShape::Spot { .. }) {
                return Err(SceneError::value("light.ies", "IES profiles shape point and spot lights only"));
            }
            let made = add_texture(tx, &self.path, self.texture_key, None)?;
            created.extend(made.map(|k| k.raw()));
            let texture = made.or(self.texture).ok_or_else(unresolved)?;
            if !tx.doc.textures().contains_key(&texture) {
                return Err(SceneError::UnknownTexture(texture));
            }
            let (Some(multiplier), Some(rotation), Some(intensity)) = (self.multiplier, self.rotation, self.intensity) else {
                return Err(unresolved());
            };
            light.ies = Some(IesRef { texture, multiplier, rotation, intensity });
        }
        light.validate()?;
        let level = light_level(tx.doc, self.id);
        tx.node_mut(self.id)?.kind = NodeKind::Light { light };
        Ok((level, created))
    }
}

impl LightSetLinks {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        if self.ids.is_empty() {
            return Err(SceneError::InvalidArguments("ids must not be empty".into()));
        }
        if matches!(self.op, LinkOp::Set | LinkOp::Add) {
            for n in &self.nodes {
                tx.doc.get_node(*n)?;
            }
        }
        let name = match self.list {
            LinkList::Include => "include",
            LinkList::Exclude => "exclude",
            LinkList::ShadowInclude => "shadow_include",
            LinkList::ShadowExclude => "shadow_exclude",
        };
        let mut level = ChangeLevel::None;
        for id in &self.ids {
            editable(tx.doc, *id)?;
            let mut light = light_of(tx.doc, *id)?.clone();
            let list = light.links.list_mut(name).ok_or_else(unresolved)?;
            match self.op {
                LinkOp::Set => {
                    list.clear();
                    for n in &self.nodes {
                        if !list.contains(n) {
                            list.push(*n);
                        }
                    }
                }
                LinkOp::Add => {
                    for n in &self.nodes {
                        if !list.contains(n) {
                            list.push(*n);
                        }
                    }
                }
                LinkOp::Remove => list.retain(|n| !self.nodes.contains(n)),
                LinkOp::Clear => list.clear(),
            }
            light.validate()?;
            level = level.max(light_level(tx.doc, *id));
            tx.node_mut(*id)?.kind = NodeKind::Light { light };
        }
        Ok(level)
    }
}

fn pin_from(v: &Value, base: &EnvPin) -> Result<EnvPin> {
    if v.is_null() {
        return Ok(base.clone());
    }
    patched(base, v)
}

impl EnvironmentAddPin {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let mut pin = pin_from(&self.pin, &EnvPin::default())?;
        if pin.id == 0 {
            pin.id = doc.environment().pins.iter().map(|p| p.id).max().unwrap_or(0) + 1;
        }
        self.pin = full_value(&pin)?;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<(ChangeLevel, Vec<u64>)> {
        let pin: EnvPin = serde_json::from_value(self.pin.clone()).map_err(|e| SceneError::InvalidArguments(format!("pin: {e}")))?;
        let mut env = tx.doc.environment().clone();
        if env.pins.iter().any(|p| p.id == pin.id) {
            return Err(SceneError::value("pin.id", format!("{} is already used", pin.id)));
        }
        let id = pin.id;
        let at = self.index.unwrap_or(env.pins.len()).min(env.pins.len());
        env.pins.insert(at, pin);
        env.validate()?;
        tx.set_environment(env);
        Ok((ChangeLevel::Full, vec![id as u64]))
    }
}

fn pin_index(doc: &Document, id: u32) -> Result<usize> {
    doc.environment().pins.iter().position(|p| p.id == id).ok_or_else(|| SceneError::value("id", format!("the environment has no pin {id}")))
}

impl EnvironmentSetPin {
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        let cur = &doc.environment().pins[pin_index(doc, self.id)?];
        let mut pin = pin_from(&self.values, cur)?;
        pin.id = self.id;
        self.values = full_value(&pin)?;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let pin: EnvPin = serde_json::from_value(self.values.clone()).map_err(|e| SceneError::InvalidArguments(format!("pin: {e}")))?;
        if pin.id != self.id {
            return Err(SceneError::value("pin.id", "cannot change a pin's id"));
        }
        let i = pin_index(tx.doc, self.id)?;
        let mut env = tx.doc.environment().clone();
        env.pins[i] = pin;
        env.validate()?;
        tx.set_environment(env);
        Ok(ChangeLevel::Full)
    }
}

impl EnvironmentPinRef {
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<ChangeLevel> {
        let i = pin_index(tx.doc, self.id)?;
        let mut env = tx.doc.environment().clone();
        env.pins.remove(i);
        tx.set_environment(env);
        Ok(ChangeLevel::Full)
    }
}

impl EnvironmentSetImage {
    fn current(&self, doc: &Document) -> Result<Option<Value>> {
        let env = doc.environment();
        Ok(match self.role {
            ImageRole::Backplate => env.backplate.map(|b| full_value(&b)).transpose()?,
            ImageRole::Background => env.background_image.map(|b| full_value(&b)).transpose()?,
        })
    }

    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        if self.clear {
            self.path = None;
            self.texture_key = None;
            self.values = Value::Null;
            return Ok(());
        }
        self.texture_key = match self.path {
            Some(_) => Some(fresh(doc, self.texture_key)?),
            None => None,
        };
        let mut base = self.current(doc)?.unwrap_or_else(|| serde_json::json!({}));
        if let Some(t) = self.texture_key.or(self.texture) {
            base["texture"] = Value::from(t.raw());
        }
        if base.get("texture").is_none() {
            return Err(SceneError::InvalidArguments("environment.set_image needs texture or path when there is no picture yet".into()));
        }
        let full = match self.role {
            ImageRole::Backplate => full_value(&patched_from::<Backplate>(&base, &self.values)?)?,
            ImageRole::Background => full_value(&patched_from::<BackgroundImage>(&base, &self.values)?)?,
        };
        self.texture = full.get("texture").and_then(Value::as_u64).map(TextureKey::from_raw);
        self.values = full;
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<(ChangeLevel, Vec<u64>)> {
        let mut env = tx.doc.environment().clone();
        let mut created = Vec::new();
        if self.clear {
            match self.role {
                ImageRole::Backplate => env.backplate = None,
                ImageRole::Background => env.background_image = None,
            }
        } else {
            let made = add_texture(tx, &self.path, self.texture_key, self.colour_space.clone())?;
            created.extend(made.map(|k| k.raw()));
            let parse = |what: &str| SceneError::InvalidArguments(format!("{what}: the command was not resolved"));
            match self.role {
                ImageRole::Backplate => env.backplate = Some(serde_json::from_value(self.values.clone()).map_err(|_| parse("backplate"))?),
                ImageRole::Background => {
                    env.background_image = Some(serde_json::from_value(self.values.clone()).map_err(|_| parse("background_image"))?)
                }
            }
            for k in env.texture_keys() {
                if !tx.doc.textures().contains_key(&k) {
                    return Err(SceneError::UnknownTexture(k));
                }
            }
        }
        env.validate()?;
        tx.set_environment(env);
        Ok((ChangeLevel::Full, created))
    }
}

fn patched_from<T: Serialize + serde::de::DeserializeOwned>(base: &Value, patch: &Value) -> Result<T> {
    let start: T = serde_json::from_value(base.clone()).map_err(|e| SceneError::InvalidArguments(e.to_string()))?;
    if patch.is_null() {
        return Ok(start);
    }
    patched(&start, patch)
}

/// Clears what lights and the environment hold of a texture that goes away (IES profiles, backplate, background).
pub(crate) fn forget_texture(tx: &mut Tx, key: TextureKey) -> Result<()> {
    let users: Vec<NodeId> = tx
        .doc
        .nodes()
        .iter()
        .filter(|(_, n)| matches!(&n.kind, NodeKind::Light { light } if light.ies.is_some_and(|r| r.texture == key)))
        .map(|(id, _)| *id)
        .collect();
    for id in users {
        if let NodeKind::Light { light } = &mut tx.node_mut(id)?.kind {
            light.ies = None;
        }
    }
    let env = tx.doc.environment();
    if env.texture_keys().contains(&key) {
        let mut env = env.clone();
        if env.backplate.is_some_and(|b| b.texture == key) {
            env.backplate = None;
        }
        if env.background_image.is_some_and(|b| b.texture == key) {
            env.background_image = None;
        }
        tx.set_environment(env);
    }
    Ok(())
}

/// Checks that a light's IES texture exists in the document.
pub(crate) fn check_light_refs(doc: &Document, light: &Light) -> Result<()> {
    match light.ies {
        Some(r) if !doc.textures().contains_key(&r.texture) => Err(SceneError::UnknownTexture(r.texture)),
        _ => Ok(()),
    }
}
