//! Studio presets: lights placed around a product of a reference size, with environment, ground, cameras, views,
//! image style and render settings, applied to a document as one step and captured from one.

use super::{env_to_world, lenient_keys, PinDirection};
use crate::document::Document;
use crate::error::{range, Result, SceneError};
use crate::node::{Light, LightShape, Node, NodeKind, PowerUnit, Trs};
use crate::ser;
use crate::settings::{Camera, Environment, Ground, ImageStyle, Projection, RenderSettings};
use crate::tx::Tx;
use fsh_core::math::{HALF_PI, PI};
use fsh_core::{Aabb, NodeId, Quat, Vec3};
use serde::{Deserialize, Serialize};
use serde_json::Value;

/// `format` of a preset file.
pub const STUDIO_FORMAT: &str = "formshot.studio";
/// The preset version this engine reads and writes.
pub const STUDIO_VERSION: u32 = 1;
/// Metadata key marking the group a preset's lights go into; its value is the preset id (or name).
pub const STUDIO_GROUP_KEY: &str = "studio.group";
/// Folder of the built-in presets inside the app's library resources (`<library>/studios/<id>.json`).
pub const BUILTIN_STUDIOS_DIR: &str = "studios";
/// Most lights, cameras and views a preset holds.
pub const MAX_STUDIO_ITEMS: usize = 64;

/// What the scale factor `s = product radius / reference radius` changes.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum StudioScale {
    /// Nothing: the studio is used at its own size around the product's centre.
    Fixed,
    /// Camera positions, focus distances and orthographic heights.
    Cameras,
    /// Cameras, light positions and sizes (lumen and candela powers by `s^2`, so the product is lit the same), the
    /// dome's radius and height.
    #[default]
    Everything,
}

/// Which of the product's axes faces the studio's front (+Z of studio space, where the main camera stands).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub enum FrontAxis {
    /// The product's +Z faces front (no turn).
    #[default]
    #[serde(rename = "+z")]
    PosZ,
    /// The product's -Z faces front (the studio turns by pi).
    #[serde(rename = "-z")]
    NegZ,
    /// The product's +X faces front (the studio turns by pi/2 about +Y).
    #[serde(rename = "+x")]
    PosX,
    /// The product's -X faces front (the studio turns by -pi/2).
    #[serde(rename = "-x")]
    NegX,
}

impl FrontAxis {
    /// Turn of the studio about +Y, radians.
    pub fn turn(self) -> f32 {
        match self {
            FrontAxis::PosZ => 0.0,
            FrontAxis::NegZ => PI,
            FrontAxis::PosX => HALF_PI,
            FrontAxis::NegX => -HALF_PI,
        }
    }
}

/// How the studio is fitted to the product.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct StudioFraming {
    /// Radius (half the bounding-box diagonal) of the product the studio was made for, metres.
    pub reference_radius: f32,
    /// What scales with the product.
    pub scale_mode: StudioScale,
    /// Fraction 0..1 of the frame's smaller side the product's bounding sphere fills; cameras move along their view
    /// axis to it. None keeps the cameras' distances.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub fill: Option<f32>,
}

impl Default for StudioFraming {
    fn default() -> Self {
        Self { reference_radius: 0.5, scale_mode: StudioScale::Everything, fill: None }
    }
}

/// What applying does to the product itself (callers may override each).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct StudioProduct {
    /// Move the product so its bounds are centred over the origin in X and Z.
    pub centre: bool,
    /// Move the product so its lowest point rests on the ground height.
    pub stand: bool,
    /// The product axis that faces the studio's front.
    pub front: FrontAxis,
}

/// One light of a preset, in studio space.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct StudioLight {
    /// Node name.
    pub name: String,
    /// Placement in studio space (product centred at the origin, Y up, front toward +Z); the light emits along -Z.
    pub transform: Trs,
    /// Light settings (no IES profile and no links in version 1).
    pub light: Light,
}

impl Default for StudioLight {
    fn default() -> Self {
        Self { name: "Light".into(), transform: Trs::IDENTITY, light: Light::default() }
    }
}

/// A named shot: which preset camera, and optionally the output size.
#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct StudioView {
    /// Display name.
    pub name: String,
    /// Index into the preset's `cameras`.
    pub camera: usize,
    /// Output width in pixels.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub width: Option<u32>,
    /// Output height in pixels.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub height: Option<u32>,
}

/// A studio preset file (`format` "formshot.studio", `version` 1). Lengths in studio space are for a product of
/// `framing.reference_radius`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct StudioPreset {
    /// Always [`STUDIO_FORMAT`].
    pub format: String,
    /// Always [`STUDIO_VERSION`]; newer versions are refused.
    pub version: u32,
    /// Stable id (lower-case words joined by `-`).
    pub id: String,
    /// Display name.
    pub name: String,
    /// Free description.
    pub description: String,
    /// Fitting to the product.
    pub framing: StudioFraming,
    /// Centre, stand and front.
    pub product: StudioProduct,
    /// Lights in studio space.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub lights: Vec<StudioLight>,
    /// The environment (rotation relative to the studio; no backplate or background image).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub environment: Option<Environment>,
    /// The ground (its height is replaced by the product's lowest point).
    #[serde(skip_serializing_if = "Option::is_none")]
    pub ground: Option<Ground>,
    /// Cameras in studio space.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub cameras: Vec<Camera>,
    /// Shots; the first is applied.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub views: Vec<StudioView>,
    /// Image style.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub image_style: Option<ImageStyle>,
    /// Render settings to change: a partial `RenderSettings` object.
    #[serde(skip_serializing_if = "Option::is_none")]
    pub render: Option<Value>,
}

impl Default for StudioPreset {
    fn default() -> Self {
        Self {
            format: STUDIO_FORMAT.into(),
            version: STUDIO_VERSION,
            id: String::new(),
            name: "Studio".into(),
            description: String::new(),
            framing: StudioFraming::default(),
            product: StudioProduct::default(),
            lights: Vec::new(),
            environment: None,
            ground: None,
            cameras: Vec::new(),
            views: Vec::new(),
            image_style: None,
            render: None,
        }
    }
}

fn size_in(v: u32, field: &str) -> Result<()> {
    if (1..=16384).contains(&v) {
        Ok(())
    } else {
        Err(SceneError::value(field, format!("{v} is outside 1..16384")))
    }
}

impl StudioPreset {
    /// Parses and validates a preset from JSON.
    pub fn from_json(v: &Value) -> Result<Self> {
        let p: StudioPreset = serde_json::from_value(v.clone()).map_err(|e| SceneError::InvalidArguments(format!("studio preset: {e}")))?;
        p.validate()?;
        Ok(p)
    }

    /// The render settings a document ends with when this preset's `render` is merged onto `current`.
    pub fn render_over(&self, current: &RenderSettings) -> Result<RenderSettings> {
        let mut r = match &self.render {
            None => *current,
            Some(patch) => crate::command::patched(current, patch)?,
        };
        if let Some(v) = self.views.first() {
            if let Some(w) = v.width {
                r.width = w;
            }
            if let Some(h) = v.height {
                r.height = h;
            }
        }
        r.validate()?;
        Ok(r)
    }

    /// Checks the format tag, version and every block.
    pub fn validate(&self) -> Result<()> {
        if self.format != STUDIO_FORMAT {
            return Err(SceneError::value("studio.format", format!("must be \"{STUDIO_FORMAT}\", not {:?}", self.format)));
        }
        if self.version != STUDIO_VERSION {
            return Err(SceneError::value("studio.version", format!("{} is not {STUDIO_VERSION}, the version this engine reads", self.version)));
        }
        if self.id.len() > 64 || !self.id.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-') {
            return Err(SceneError::value("studio.id", format!("{:?} is not lower-case letters, digits and - (at most 64)", self.id)));
        }
        range("studio.framing.reference_radius", self.framing.reference_radius, 1.0e-4, 1.0e6)?;
        if let Some(f) = self.framing.fill {
            range("studio.framing.fill", f, 1.0e-3, 1.0)?;
        }
        for (what, n) in [("lights", self.lights.len()), ("cameras", self.cameras.len()), ("views", self.views.len())] {
            if n > MAX_STUDIO_ITEMS {
                return Err(SceneError::value(format!("studio.{what}"), format!("holds more than {MAX_STUDIO_ITEMS}")));
            }
        }
        for l in &self.lights {
            l.transform.validate()?;
            l.light.validate()?;
            if l.light.ies.is_some() || !l.light.links.is_empty() {
                return Err(SceneError::value("studio.lights", "a preset light holds no IES profile and no links"));
            }
        }
        if let Some(e) = &self.environment {
            e.validate()?;
            if e.backplate.is_some() || e.background_image.is_some() {
                return Err(SceneError::value("studio.environment", "a preset holds no backplate and no background image"));
            }
        }
        if let Some(g) = &self.ground {
            g.validate()?;
        }
        for c in &self.cameras {
            c.validate()?;
        }
        for v in &self.views {
            if v.camera >= self.cameras.len() {
                return Err(SceneError::value("studio.views.camera", format!("{} names no camera of the preset", v.camera)));
            }
            if let Some(w) = v.width {
                size_in(w, "studio.views.width")?;
            }
            if let Some(h) = v.height {
                size_in(h, "studio.views.height")?;
            }
        }
        if let Some(s) = &self.image_style {
            s.validate()?;
        }
        self.render_over(&RenderSettings::default()).map(|_| ())
    }
}

/// What `studio.apply_preset` worked out when it was first resolved; stored with the command so redo and journal
/// replay repeat it exactly.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct StudioPlan {
    /// The new lights group.
    #[serde(with = "ser::key")]
    pub group: NodeId,
    /// The new light nodes, in preset order.
    #[serde(with = "ser::key_vec")]
    pub lights: Vec<NodeId>,
    /// Root nodes of the product that move by `shift`.
    #[serde(with = "ser::key_vec")]
    pub roots: Vec<NodeId>,
    /// Translation added to each root (centring and standing).
    #[serde(with = "ser::vec3")]
    pub shift: Vec3,
    /// Product bounds centre after the shift: the studio origin in the world.
    #[serde(with = "ser::vec3")]
    pub centre: Vec3,
    /// Product radius (half the bounds diagonal); the reference radius when there is no product.
    pub radius: f32,
    /// `radius / reference_radius` (1 without a product).
    pub scale: f32,
    /// Turn of the studio about +Y, radians.
    pub turn: f32,
    /// The product's lowest point after the shift: the ground height.
    pub floor: f32,
}

/// `studio.apply_preset` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct StudioApply {
    /// The preset.
    pub preset: Box<StudioPreset>,
    /// The product: these nodes' parts (all visible parts when empty).
    #[serde(default, with = "lenient_keys", skip_serializing_if = "Vec::is_empty")]
    pub nodes: Vec<NodeId>,
    /// Overrides `preset.product.centre`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub centre: Option<bool>,
    /// Overrides `preset.product.stand`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub stand: Option<bool>,
    /// Overrides `preset.product.front`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub front: Option<FrontAxis>,
    /// Add the preset's cameras after the document's instead of replacing them.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub keep_cameras: bool,
    /// Keep the lights groups of earlier presets instead of removing them.
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub keep_lights: bool,
    /// Filled when the command is resolved.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub plan: Option<StudioPlan>,
}

/// Visible parts under `nodes` (every visible part when empty), outside studio groups.
pub fn product_parts(doc: &Document, nodes: &[NodeId]) -> Result<Vec<NodeId>> {
    let mut out = Vec::new();
    let candidates: Vec<NodeId> = if nodes.is_empty() {
        doc.nodes().keys().copied().collect()
    } else {
        let mut v = Vec::new();
        for n in nodes {
            doc.get_node(*n)?;
            v.extend(doc.subtree(*n));
        }
        v
    };
    for id in candidates {
        let Some(n) = doc.node(id) else { continue };
        if n.mesh().is_none() || out.contains(&id) || !doc.is_visible(id) {
            continue;
        }
        if doc.ancestors(id).iter().any(|a| doc.node(*a).is_some_and(|a| a.metadata.contains_key(STUDIO_GROUP_KEY))) {
            continue;
        }
        out.push(id);
    }
    out.sort_unstable();
    Ok(out)
}

/// World bounds of parts.
pub fn parts_bounds(doc: &Document, parts: &[NodeId]) -> Aabb {
    let mut b = Aabb::EMPTY;
    for p in parts {
        let (Some(mesh), Ok(world)) = (doc.node(*p).and_then(|n| n.mesh()).and_then(|k| doc.mesh(k)), doc.world_transform(*p)) else {
            continue;
        };
        if mesh.triangle_count() == 0 {
            continue;
        }
        b = b.union(&world.aabb(&mesh.bounds()));
    }
    b
}

fn root_of(doc: &Document, id: NodeId) -> NodeId {
    doc.ancestors(id).last().copied().unwrap_or(id)
}

fn scale_light(l: &mut Light, s: f32) {
    match &mut l.shape {
        LightShape::AreaRect { width, height } => {
            *width *= s;
            *height *= s;
        }
        LightShape::AreaDisc { radius } | LightShape::Point { radius } | LightShape::Spot { radius, .. } => *radius *= s,
        LightShape::Sun { .. } => return,
    }
    if matches!(l.unit, PowerUnit::Lumen | PowerUnit::Candela) {
        l.power *= s * s;
    }
}

impl StudioApply {
    fn front(&self) -> FrontAxis {
        self.front.unwrap_or(self.preset.product.front)
    }

    /// Works out the plan and allocates the new node ids.
    pub(crate) fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        self.preset.validate()?;
        let parts = product_parts(doc, &self.nodes)?;
        let b = parts_bounds(doc, &parts);
        let reference = self.preset.framing.reference_radius;
        let centre_it = self.centre.unwrap_or(self.preset.product.centre);
        let stand_it = self.stand.unwrap_or(self.preset.product.stand);
        let (shift, centre, radius, scale, floor, roots) = if b.is_empty() {
            (Vec3::ZERO, Vec3::new(0.0, doc.ground().height + reference, 0.0), reference, 1.0, doc.ground().height, Vec::new())
        } else {
            let c = (b.min + b.max) * 0.5;
            let r = ((b.max - b.min).length() * 0.5).max(1.0e-6);
            let shift = Vec3::new(
                if centre_it { -c.x } else { 0.0 },
                if stand_it { doc.ground().height - b.min.y } else { 0.0 },
                if centre_it { -c.z } else { 0.0 },
            );
            let mut roots: Vec<NodeId> = Vec::new();
            if shift != Vec3::ZERO {
                for p in &parts {
                    let r = root_of(doc, *p);
                    if !roots.contains(&r) {
                        roots.push(r);
                    }
                }
                for r in &roots {
                    if doc.is_locked(*r) || doc.subtree(*r).iter().any(|n| doc.node(*n).is_some_and(|n| n.locked)) {
                        return Err(SceneError::Locked(*r));
                    }
                }
            }
            let s = match self.preset.framing.scale_mode {
                StudioScale::Fixed => 1.0,
                _ => r / reference,
            };
            (shift, c + shift, r, s, b.min.y + shift.y, roots)
        };
        let group = doc.alloc_key();
        let lights = (0..self.preset.lights.len()).map(|_| doc.alloc_key()).collect();
        self.plan = Some(StudioPlan { group, lights, roots, shift, centre, radius, scale, turn: self.front().turn(), floor });
        Ok(())
    }

    fn place_camera(&self, plan: &StudioPlan, c: &Camera, aspect: f32) -> Camera {
        let s = if self.preset.framing.scale_mode == StudioScale::Fixed { 1.0 } else { plan.scale };
        let to_world = |p: Vec3| plan.centre + env_to_world(p * s, plan.turn);
        let mut c = c.clone();
        c.position = to_world(c.position);
        c.target = to_world(c.target);
        c.up = env_to_world(c.up, plan.turn);
        if c.focus_distance > 0.0 {
            c.focus_distance *= s;
        }
        c.ortho_height *= s;
        if let Some(fill) = self.preset.framing.fill {
            match c.projection {
                Projection::Perspective | Projection::ShiftedPerspective => {
                    let half = 0.5 * c.horizontal_fov().min(c.vertical_fov(aspect));
                    let alpha = (fill * half.tan()).atan();
                    let d = plan.radius / alpha.sin().max(1.0e-6);
                    let dir = (c.position - c.target).normalize_or(Vec3::Z);
                    c.position = c.target + dir * d;
                }
                Projection::Orthographic => {
                    let h = 2.0 * plan.radius / fill;
                    c.ortho_height = if aspect >= 1.0 { h } else { h / aspect };
                }
                Projection::Fisheye | Projection::Equirectangular | Projection::Cylindrical => {}
            }
        }
        c
    }

    /// Applies the resolved plan.
    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<Vec<u64>> {
        let plan = self.plan.as_ref().ok_or_else(|| SceneError::InvalidArguments("the command was not resolved before applying".into()))?;
        if plan.lights.len() != self.preset.lights.len() {
            return Err(SceneError::InvalidArguments("plan.lights does not match the preset's lights".into()));
        }
        for id in std::iter::once(&plan.group).chain(&plan.lights) {
            if !id.is_some() || tx.doc.node(*id).is_some() {
                return Err(SceneError::KeyNotFresh(id.raw()));
            }
        }
        for r in &plan.roots {
            let n = tx.node_mut(*r)?;
            n.transform.translation += plan.shift;
            n.transform.validate()?;
        }
        if !self.keep_lights {
            let old: Vec<NodeId> = tx
                .doc
                .nodes()
                .iter()
                .filter(|(_, n)| n.metadata.contains_key(STUDIO_GROUP_KEY))
                .map(|(id, _)| *id)
                .filter(|id| !tx.doc.ancestors(*id).iter().any(|a| tx.doc.node(*a).is_some_and(|a| a.metadata.contains_key(STUDIO_GROUP_KEY))))
                .collect();
            for g in old {
                if tx.doc.is_locked(g) {
                    return Err(SceneError::Locked(g));
                }
                let sub = tx.doc.subtree(g);
                tx.detach(g)?;
                for n in sub {
                    tx.take_node(n);
                }
            }
        }
        let p = &self.preset;
        let ls = if p.framing.scale_mode == StudioScale::Everything { plan.scale } else { 1.0 };
        let mut group = Node::new(format!("Studio: {}", p.name), NodeKind::Group);
        group.transform = Trs::new(plan.centre, Quat::from_axis_angle(Vec3::Y, plan.turn), Vec3::ONE);
        group.metadata.insert(STUDIO_GROUP_KEY.into(), if p.id.is_empty() { p.name.clone() } else { p.id.clone() });
        group.validate()?;
        tx.doc.observe(plan.group.raw());
        tx.put_node(plan.group, group);
        tx.attach(plan.group, None, None)?;
        for (sl, id) in p.lights.iter().zip(&plan.lights) {
            let mut light = sl.light.clone();
            scale_light(&mut light, ls);
            let name = if sl.name.trim().is_empty() { "Light".to_string() } else { sl.name.clone() };
            let mut node = Node::new(name, NodeKind::Light { light });
            node.transform = Trs { translation: sl.transform.translation * ls, ..sl.transform };
            node.validate()?;
            tx.doc.observe(id.raw());
            tx.put_node(*id, node);
            tx.attach(*id, Some(plan.group), None)?;
        }
        if let Some(e) = &p.environment {
            let cur = tx.doc.environment();
            let mut env = e.clone();
            env.rotation += plan.turn;
            for pin in env.pins.iter_mut() {
                if let PinDirection::World { vector } = &mut pin.direction {
                    *vector = env_to_world(*vector, plan.turn);
                }
            }
            if let Some(d) = env.dome.as_mut() {
                d.radius *= ls;
                d.height *= ls;
            }
            env.backplate = cur.backplate;
            env.background_image = cur.background_image;
            env.validate()?;
            tx.set_environment(env);
        }
        if let Some(g) = &p.ground {
            let mut g = *g;
            g.height = plan.floor;
            g.validate()?;
            tx.set_ground(g);
        }
        if let Some(s) = &p.image_style {
            tx.set_image_style(*s);
        }
        let render = p.render_over(tx.doc.render_settings())?;
        if render != *tx.doc.render_settings() {
            tx.set_render(render);
        }
        if !p.cameras.is_empty() {
            let aspect = render.aspect();
            let placed: Vec<Camera> = p.cameras.iter().map(|c| self.place_camera(plan, c, aspect)).collect();
            for c in &placed {
                c.validate()?;
            }
            let first = p.views.first().map_or(0, |v| v.camera);
            let (cams, active) = tx.cameras_mut();
            if self.keep_cameras {
                let base = cams.len();
                cams.extend(placed);
                *active = base + first;
            } else {
                *cams = placed;
                *active = first;
            }
        }
        let mut created = vec![plan.group.raw()];
        created.extend(plan.lights.iter().map(|l| l.raw()));
        Ok(created)
    }
}

/// The current studio as a preset normalised to the product radius: reference radius 1, studio space centred on the
/// product's bounds, every visible light (IES profiles and links left out, as they name document items), the
/// environment without backplate and background image, the ground, every camera with the active one as the first
/// view, the image style and the render settings. Answers the preset and notes on what was left out.
pub fn capture_studio(doc: &Document, name: &str, nodes: &[NodeId]) -> Result<(StudioPreset, Vec<String>)> {
    let mut notes = Vec::new();
    let parts = product_parts(doc, nodes)?;
    let b = parts_bounds(doc, &parts);
    let (c, r) = if b.is_empty() {
        notes.push("no visible parts: the studio is captured around the origin at radius 1".to_string());
        (Vec3::ZERO, 1.0)
    } else {
        ((b.min + b.max) * 0.5, ((b.max - b.min).length() * 0.5).max(1.0e-6))
    };
    let inv = 1.0 / r;
    let mut lights = Vec::new();
    for (id, n) in doc.nodes() {
        let NodeKind::Light { light } = &n.kind else { continue };
        if !doc.is_visible(*id) {
            continue;
        }
        let world = doc.world_transform(*id)?;
        let trs = Trs::from_matrix(&world.m)?;
        let mut light = light.clone();
        if light.ies.take().is_some() {
            notes.push(format!("{}: IES profile left out", n.name));
        }
        if !light.links.is_empty() {
            light.links = Default::default();
            notes.push(format!("{}: links left out", n.name));
        }
        scale_light(&mut light, inv);
        lights.push(StudioLight { name: n.name.clone(), transform: Trs { translation: (trs.translation - c) * inv, ..trs }, light });
    }
    let mut env = doc.environment().clone();
    let backplate = env.backplate.take().is_some();
    let background = env.background_image.take().is_some();
    if backplate || background {
        notes.push("backplate and background image left out".into());
    }
    if let Some(d) = env.dome.as_mut() {
        d.radius *= inv;
        d.height *= inv;
    }
    let cameras: Vec<Camera> = doc
        .cameras()
        .iter()
        .map(|cam| {
            let mut cam = cam.clone();
            cam.position = (cam.position - c) * inv;
            cam.target = (cam.target - c) * inv;
            cam.focus_distance *= inv;
            cam.ortho_height *= inv;
            cam
        })
        .collect();
    let active = doc.active_camera_index();
    let rs = *doc.render_settings();
    let views = vec![StudioView { name: doc.active_camera().name.clone(), camera: active, width: Some(rs.width), height: Some(rs.height) }];
    let render = serde_json::to_value(rs).map_err(|e| SceneError::InvalidArguments(e.to_string()))?;
    let preset = StudioPreset {
        id: slug(name),
        name: if name.trim().is_empty() { "Studio".into() } else { name.trim().to_string() },
        framing: StudioFraming { reference_radius: 1.0, scale_mode: StudioScale::Everything, fill: None },
        lights,
        environment: Some(env),
        ground: Some(*doc.ground()),
        cameras,
        views,
        image_style: Some(*doc.image_style()),
        render: Some(render),
        ..StudioPreset::default()
    };
    preset.validate()?;
    Ok((preset, notes))
}

/// Lower-case ASCII words of `name` joined by `-` (at most 48 characters), or "studio".
pub fn slug(name: &str) -> String {
    let mut s = String::new();
    for w in name.split(|c: char| !c.is_ascii_alphanumeric()).filter(|w| !w.is_empty()) {
        if s.len() + w.len() + 1 > 48 {
            break;
        }
        if !s.is_empty() {
            s.push('-');
        }
        s.push_str(&w.to_ascii_lowercase());
    }
    if s.is_empty() {
        "studio".into()
    } else {
        s
    }
}
