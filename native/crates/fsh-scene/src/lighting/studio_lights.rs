//! Studio lights for people and products: a softbox, a key disk, a close light and a flag, each placed around the
//! subject by azimuth, elevation and distance and aimed at it, sized to the subject, as one step.

use super::lenient_keys;
use super::studio::{parts_bounds, product_parts};
use crate::document::Document;
use crate::error::{range, Result, SceneError};
use crate::material::{Material, SurfaceParams};
use crate::node::{Light, LightColour, LightShape, Node, NodeKind, PowerUnit, RayVisibility, Trs};
use crate::primitives::Primitive;
use crate::ser;
use crate::tx::Tx;
use fsh_core::math::HALF_PI;
use fsh_core::{MaterialKey, MeshKey, NodeId, Quat, Rgb, Vec3};
use serde::{Deserialize, Serialize};
use std::sync::Arc;

/// Metadata key on a node `studio.add_light` made; its value is the kind.
pub const STUDIO_LIGHT_KEY: &str = "studio.light";
/// Metadata key on a softbox made with a grid.
pub const STUDIO_GRID_KEY: &str = "studio.grid";
/// Metadata key on a flag made to cut one light; its value is that light's node id.
pub const STUDIO_BLOCK_KEY: &str = "studio.block";
/// Smallest subject radius the defaults are sized for, metres.
pub const MIN_SUBJECT_RADIUS: f32 = 0.05;

/// The kinds of studio light.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum StudioLightKind {
    /// A rectangular soft source with a diffuser: soft edges and a wide beam, narrowed by a grid.
    Softbox,
    /// A round source with a defined beam and crisper falloff, for a key light.
    KeyDisk,
    /// A small soft source very near the subject: fast falloff, catchlights.
    CloseLight,
    /// A black card that cuts light: hidden from the camera, it casts shadows and absorbs bounce light.
    Flag,
}

impl StudioLightKind {
    fn name(self) -> &'static str {
        match self {
            StudioLightKind::Softbox => "softbox",
            StudioLightKind::KeyDisk => "key_disk",
            StudioLightKind::CloseLight => "close_light",
            StudioLightKind::Flag => "flag",
        }
    }

    fn label(self) -> &'static str {
        match self {
            StudioLightKind::Softbox => "Softbox",
            StudioLightKind::KeyDisk => "Key disk",
            StudioLightKind::CloseLight => "Close light",
            StudioLightKind::Flag => "Flag",
        }
    }

    /// Azimuth and elevation in degrees, distance, width and height in subject radii, power in lumens per square
    /// subject radius.
    fn defaults(self) -> (f32, f32, f32, f32, f32, f32) {
        match self {
            StudioLightKind::Softbox => (35.0, 25.0, 2.4, 0.8, 1.1, 12000.0),
            StudioLightKind::KeyDisk => (0.0, 30.0, 2.0, 0.3, 0.3, 10000.0),
            StudioLightKind::CloseLight => (-20.0, 5.0, 0.7, 0.1, 0.1, 600.0),
            StudioLightKind::Flag => (90.0, 0.0, 1.2, 0.9, 1.3, 0.0),
        }
    }
}

/// What `studio.add_light` worked out when it was first resolved, stored so redo and journal replay repeat it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StudioLightPlan {
    /// The new node.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// A flag's card mesh.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub mesh: Option<MeshKey>,
    /// A flag's black material.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub material: Option<MaterialKey>,
    /// World placement.
    #[serde(with = "ser::vec3")]
    pub translation: Vec3,
    /// World rotation.
    #[serde(with = "ser::quat")]
    pub rotation: Quat,
    /// Width (rect sources, flags) or diameter (discs), metres.
    pub width: f32,
    /// Height, metres.
    pub height: f32,
    /// Power in lumens (0 for a flag).
    pub power: f32,
    /// Lights whose shadows the flag must not cast (a flag that cuts only one light).
    #[serde(default, with = "ser::key_vec", skip_serializing_if = "Vec::is_empty")]
    pub others: Vec<NodeId>,
}

/// `studio.add_light` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct StudioLightAdd {
    /// What to add.
    pub kind: StudioLightKind,
    /// The subject: these nodes' visible parts (every visible part when empty).
    #[serde(default, with = "lenient_keys", skip_serializing_if = "Vec::is_empty")]
    pub nodes: Vec<NodeId>,
    /// Degrees about +Y from the subject's front (+Z), positive toward +X.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub azimuth: Option<f32>,
    /// Degrees above the subject's centre, -89 to 89.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub elevation: Option<f32>,
    /// Metres from the subject's centre.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub distance: Option<f32>,
    /// Metres; a disc's diameter.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub width: Option<f32>,
    /// Metres; ignored for discs.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub height: Option<f32>,
    /// Lumens.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub power: Option<f32>,
    /// Colour; 5600 K when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub colour: Option<LightColour>,
    /// Softbox: a grid in front of the diffuser narrows the beam.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub grid: bool,
    /// Node name; the kind's name when absent.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
    /// Flag: the light it cuts. The flag stands between that light and the subject and casts no shadow of others.
    #[serde(default, with = "crate::configurator::lenient_key_opt", skip_serializing_if = "Option::is_none")]
    pub block: Option<NodeId>,
    /// Flag with `block`: share of the way from the light to the subject, 0.05 to 0.95 (0.5).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub at: Option<f32>,
    /// Filled when the command is resolved.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub plan: Option<StudioLightPlan>,
}

fn facing(n: Vec3) -> Quat {
    let n = n.normalize_or(Vec3::Z);
    let azimuth = n.x.atan2(n.z);
    let elevation = n.y.clamp(-1.0, 1.0).asin();
    Quat::from_axis_angle(Vec3::Y, azimuth) * Quat::from_axis_angle(Vec3::X, -elevation)
}

fn is_studio_flag(doc: &Document, id: NodeId) -> bool {
    doc.node(id).is_some_and(|n| n.metadata.get(STUDIO_LIGHT_KEY).is_some_and(|v| v == StudioLightKind::Flag.name()))
}

impl StudioLightAdd {
    fn check(&self) -> Result<()> {
        let bounded = [
            ("elevation", self.elevation, -89.0, 89.0),
            ("azimuth", self.azimuth, -36000.0, 36000.0),
            ("distance", self.distance, 1.0e-3, 1.0e4),
            ("width", self.width, 1.0e-4, 1.0e3),
            ("height", self.height, 1.0e-4, 1.0e3),
            ("power", self.power, 0.0, 1.0e9),
            ("at", self.at, 0.05, 0.95),
        ];
        for (field, v, lo, hi) in bounded {
            if let Some(v) = v {
                range(field, v, lo, hi)?;
            }
        }
        if self.block.is_some() && self.kind != StudioLightKind::Flag {
            return Err(SceneError::value("block", "only a flag blocks a light"));
        }
        if let Some(LightColour::Kelvin { kelvin }) = self.colour {
            range("colour.kelvin", kelvin, 1000.0, 40000.0)?;
        }
        Ok(())
    }

    /// Works out the placement and allocates the new keys.
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        self.check()?;
        let parts: Vec<NodeId> = product_parts(doc, &self.nodes)?.into_iter().filter(|p| !is_studio_flag(doc, *p)).collect();
        let b = parts_bounds(doc, &parts);
        let (centre, radius) = if b.is_empty() {
            (Vec3::new(0.0, doc.ground().height + 0.5, 0.0), 0.5)
        } else {
            ((b.min + b.max) * 0.5, ((b.max - b.min).length() * 0.5).max(MIN_SUBJECT_RADIUS))
        };
        let (az, el, dist, w, h, lm) = self.kind.defaults();
        let width = self.width.unwrap_or(w * radius);
        let height = self.height.unwrap_or(h * radius);
        let power = if self.kind == StudioLightKind::Flag { 0.0 } else { self.power.unwrap_or(lm * radius * radius) };
        let mut others = Vec::new();
        let (translation, rotation) = match self.block {
            Some(light) => {
                let n = doc.get_node(light)?;
                if !matches!(n.kind, NodeKind::Light { .. }) {
                    return Err(SceneError::value("block", "names a node that is not a light"));
                }
                let from = doc.world_transform(light)?.point(Vec3::ZERO);
                let at = self.at.unwrap_or(0.5);
                let p = from + (centre - from) * at;
                for (id, n) in doc.nodes() {
                    if *id != light && matches!(n.kind, NodeKind::Light { .. }) {
                        others.push(*id);
                    }
                }
                others.sort_unstable();
                (p, facing(from - p) * Quat::from_axis_angle(Vec3::X, HALF_PI))
            }
            None => {
                let a = self.azimuth.unwrap_or(az).to_radians();
                let e = self.elevation.unwrap_or(el).to_radians();
                let d = self.distance.unwrap_or(dist * radius);
                let dir = Vec3::new(a.sin() * e.cos(), e.sin(), a.cos() * e.cos());
                let q = facing(dir);
                let q = if self.kind == StudioLightKind::Flag { q * Quat::from_axis_angle(Vec3::X, HALF_PI) } else { q };
                (centre + dir * d, q)
            }
        };
        let flag = self.kind == StudioLightKind::Flag;
        let id = doc.alloc_key();
        let mesh = flag.then(|| doc.alloc_key());
        let material = flag.then(|| doc.alloc_key());
        self.plan = Some(StudioLightPlan { id, mesh, material, translation, rotation, width, height, power, others });
        Ok(())
    }

    fn light(&self, plan: &StudioLightPlan) -> Light {
        let colour = self.colour.unwrap_or(LightColour::Kelvin { kelvin: 5600.0 });
        let (shape, spread, edge_softness) = match self.kind {
            StudioLightKind::Softbox => {
                (LightShape::AreaRect { width: plan.width, height: plan.height }, if self.grid { 50.0 } else { 120.0 }, 0.25)
            }
            StudioLightKind::KeyDisk => (LightShape::AreaDisc { radius: 0.5 * plan.width }, 90.0, 0.1),
            _ => (LightShape::AreaDisc { radius: 0.5 * plan.width }, 180.0, 0.3),
        };
        Light {
            shape,
            power: plan.power,
            unit: PowerUnit::Lumen,
            colour,
            camera: false,
            spread,
            edge_softness,
            ..Light::default()
        }
    }

    /// Applies the resolved plan.
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<Vec<u64>> {
        let plan = self.plan.as_ref().ok_or_else(|| SceneError::InvalidArguments("the command was not resolved before applying".into()))?;
        if !plan.id.is_some() || tx.doc.node(plan.id).is_some() {
            return Err(SceneError::KeyNotFresh(plan.id.raw()));
        }
        let name = self.name.clone().filter(|n| !n.trim().is_empty()).unwrap_or_else(|| self.kind.label().to_string());
        let mut created = vec![plan.id.raw()];
        let kind = match (self.kind, plan.mesh, plan.material) {
            (StudioLightKind::Flag, Some(mesh), Some(material)) => {
                if !mesh.is_some() || tx.doc.mesh(mesh).is_some() {
                    return Err(SceneError::KeyNotFresh(mesh.raw()));
                }
                if !material.is_some() || tx.doc.material(material).is_some() {
                    return Err(SceneError::KeyNotFresh(material.raw()));
                }
                let card = Primitive::Plane { width: plan.width, depth: plan.height, subdivisions: 1 }.build()?;
                tx.doc.observe(mesh.raw());
                tx.set_mesh(mesh, Some(Arc::new(card)));
                let params = SurfaceParams { base_color: Rgb::new(0.02, 0.02, 0.02), specular_weight: 0.2, specular_roughness: 0.9, ..SurfaceParams::default() };
                tx.doc.observe(material.raw());
                tx.set_material(material, Some(Material::new(format!("{name} black"), "generic", params)));
                created.push(mesh.raw());
                created.push(material.raw());
                NodeKind::Part { mesh, material: Some(material) }
            }
            (StudioLightKind::Flag, _, _) => return Err(SceneError::InvalidArguments("the flag's plan has no mesh or material".into())),
            _ => NodeKind::Light { light: self.light(plan) },
        };
        let mut node = Node::new(name, kind);
        node.transform = Trs::new(plan.translation, plan.rotation, Vec3::ONE);
        if self.kind == StudioLightKind::Flag {
            node.rays = RayVisibility { camera: false, ..node.rays };
        }
        node.metadata.insert(STUDIO_LIGHT_KEY.into(), self.kind.name().into());
        if self.grid && self.kind == StudioLightKind::Softbox {
            node.metadata.insert(STUDIO_GRID_KEY.into(), "true".into());
        }
        if let (StudioLightKind::Flag, Some(b)) = (self.kind, self.block) {
            node.metadata.insert(STUDIO_BLOCK_KEY.into(), b.raw().to_string());
        }
        node.validate()?;
        tx.doc.observe(plan.id.raw());
        tx.put_node(plan.id, node);
        tx.attach(plan.id, None, None)?;
        for other in &plan.others {
            if tx.doc.is_locked(*other) {
                return Err(SceneError::Locked(*other));
            }
            let n = tx.node_mut(*other)?;
            if let NodeKind::Light { light } = &mut n.kind {
                if !light.links.shadow_exclude.contains(&plan.id) {
                    light.links.shadow_exclude.push(plan.id);
                }
            }
        }
        Ok(created)
    }
}
