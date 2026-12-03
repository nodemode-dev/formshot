use crate::animation::Animation;
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::material::{Material, TextureRef};
use crate::mesh::Mesh;
use crate::node::Node;
use crate::settings::{Camera, DocumentInfo, Environment, Ground, ImageStyle, RenderSettings};
use crate::variants::Variants;
use fsh_core::{LengthUnit, MaterialKey, MeshKey, NodeId, TextureKey};
use std::collections::BTreeSet;
use std::sync::Arc;

#[derive(Clone, Debug)]
pub(crate) enum UndoOp {
    Node(NodeId, Option<Node>),
    Roots(Vec<NodeId>),
    Mesh(MeshKey, Option<Arc<Mesh>>),
    Material(MaterialKey, Option<Material>),
    Texture(TextureKey, Option<TextureRef>),
    Cameras(Vec<Camera>, usize),
    Environment(Environment),
    Ground(Ground),
    ImageStyle(ImageStyle),
    Render(RenderSettings),
    Unit(LengthUnit),
    Info(DocumentInfo),
    Rigs(Vec<crate::animation::rigs::Rig>),
    Configurator(Box<crate::configurator::Configurator>),
    Shots(crate::shots::Shots),
    Variants(Variants),
    Animation(Box<Animation>),
    Measurements(Box<crate::measure::Measurements>),
}

/// What a command overwrote, kept beside it in history so it can be undone.
#[derive(Clone, Debug, Default)]
pub struct UndoRecord {
    pub(crate) ops: Vec<UndoOp>,
}

impl UndoRecord {
    /// True when nothing was recorded.
    pub fn is_empty(&self) -> bool {
        self.ops.is_empty()
    }

    /// Number of recorded items.
    pub fn len(&self) -> usize {
        self.ops.len()
    }
}

impl Document {
    pub(crate) fn restore(&mut self, rec: UndoRecord) {
        for op in rec.ops.into_iter().rev() {
            match op {
                UndoOp::Node(id, Some(n)) => {
                    self.d.nodes.insert(id, n);
                }
                UndoOp::Node(id, None) => {
                    self.d.nodes.remove(&id);
                }
                UndoOp::Roots(r) => self.d.roots = r,
                UndoOp::Mesh(k, Some(m)) => {
                    self.d.meshes.insert(k, m);
                }
                UndoOp::Mesh(k, None) => {
                    self.d.meshes.remove(&k);
                }
                UndoOp::Material(k, Some(m)) => {
                    self.d.materials.insert(k, m);
                }
                UndoOp::Material(k, None) => {
                    self.d.materials.remove(&k);
                }
                UndoOp::Texture(k, Some(t)) => {
                    self.d.textures.insert(k, t);
                }
                UndoOp::Texture(k, None) => {
                    self.d.textures.remove(&k);
                }
                UndoOp::Cameras(c, a) => {
                    self.d.cameras = c;
                    self.d.active_camera = a;
                }
                UndoOp::Environment(e) => self.d.environment = e,
                UndoOp::Ground(g) => self.d.ground = g,
                UndoOp::ImageStyle(s) => self.d.image_style = s,
                UndoOp::Render(r) => self.d.render = r,
                UndoOp::Unit(u) => self.d.display_unit = u,
                UndoOp::Info(i) => self.d.info = i,
                UndoOp::Rigs(r) => self.d.animation.rigs = r,
                UndoOp::Configurator(c) => self.d.configurator = *c,
                UndoOp::Shots(s) => self.d.shots = s,
                UndoOp::Variants(v) => self.d.variants = v,
                UndoOp::Animation(a) => self.d.animation = *a,
                UndoOp::Measurements(m) => self.d.measurements = *m,
            }
        }
    }
}

const F_ROOTS: u32 = 1;
const F_CAMERAS: u32 = 2;
const F_ENV: u32 = 4;
const F_GROUND: u32 = 8;
const F_IMAGE: u32 = 16;
const F_RENDER: u32 = 32;
const F_UNIT: u32 = 64;
const F_INFO: u32 = 128;
const F_CONFIGURATOR: u32 = 256;
const F_RIGS: u32 = 512;
const F_SHOTS: u32 = 1024;
const F_VARIANTS: u32 = 2048;
const F_ANIMATION: u32 = 4096;
const F_MEASUREMENTS: u32 = 8192;

/// A recording transaction: every mutation stores the previous value once.
pub(crate) struct Tx<'a> {
    pub(crate) doc: &'a mut Document,
    rec: UndoRecord,
    nodes: BTreeSet<NodeId>,
    meshes: BTreeSet<MeshKey>,
    materials: BTreeSet<MaterialKey>,
    textures: BTreeSet<TextureKey>,
    flags: u32,
}

impl<'a> Tx<'a> {
    pub(crate) fn new(doc: &'a mut Document) -> Self {
        Self {
            doc,
            rec: UndoRecord::default(),
            nodes: BTreeSet::new(),
            meshes: BTreeSet::new(),
            materials: BTreeSet::new(),
            textures: BTreeSet::new(),
            flags: 0,
        }
    }

    pub(crate) fn finish(self) -> UndoRecord {
        self.rec
    }

    pub(crate) fn rollback(self) {
        self.doc.restore(self.rec);
    }

    fn flag(&mut self, f: u32) -> bool {
        let first = self.flags & f == 0;
        self.flags |= f;
        first
    }

    fn touch_node(&mut self, id: NodeId) {
        if self.nodes.insert(id) {
            let old = self.doc.d.nodes.get(&id).cloned();
            self.rec.ops.push(UndoOp::Node(id, old));
        }
    }

    pub(crate) fn node_mut(&mut self, id: NodeId) -> Result<&mut Node> {
        if !self.doc.d.nodes.contains_key(&id) {
            return Err(SceneError::UnknownNode(id));
        }
        self.touch_node(id);
        self.doc.d.nodes.get_mut(&id).ok_or(SceneError::UnknownNode(id))
    }

    pub(crate) fn put_node(&mut self, id: NodeId, node: Node) {
        self.touch_node(id);
        self.doc.d.nodes.insert(id, node);
    }

    pub(crate) fn take_node(&mut self, id: NodeId) -> Option<Node> {
        self.touch_node(id);
        self.doc.d.nodes.remove(&id)
    }

    pub(crate) fn roots_mut(&mut self) -> &mut Vec<NodeId> {
        if self.flag(F_ROOTS) {
            self.rec.ops.push(UndoOp::Roots(self.doc.d.roots.clone()));
        }
        &mut self.doc.d.roots
    }

    pub(crate) fn set_mesh(&mut self, key: MeshKey, mesh: Option<Arc<Mesh>>) {
        if self.meshes.insert(key) {
            self.rec.ops.push(UndoOp::Mesh(key, self.doc.d.meshes.get(&key).cloned()));
        }
        match mesh {
            Some(m) => self.doc.d.meshes.insert(key, m),
            None => self.doc.d.meshes.remove(&key),
        };
    }

    pub(crate) fn material_mut(&mut self, key: MaterialKey) -> Result<&mut Material> {
        if !self.doc.d.materials.contains_key(&key) {
            return Err(SceneError::UnknownMaterial(key));
        }
        if self.materials.insert(key) {
            self.rec.ops.push(UndoOp::Material(key, self.doc.d.materials.get(&key).cloned()));
        }
        self.doc.d.materials.get_mut(&key).ok_or(SceneError::UnknownMaterial(key))
    }

    pub(crate) fn set_material(&mut self, key: MaterialKey, m: Option<Material>) {
        if self.materials.insert(key) {
            self.rec.ops.push(UndoOp::Material(key, self.doc.d.materials.get(&key).cloned()));
        }
        match m {
            Some(m) => self.doc.d.materials.insert(key, m),
            None => self.doc.d.materials.remove(&key),
        };
    }

    pub(crate) fn set_texture(&mut self, key: TextureKey, t: Option<TextureRef>) {
        if self.textures.insert(key) {
            self.rec.ops.push(UndoOp::Texture(key, self.doc.d.textures.get(&key).cloned()));
        }
        match t {
            Some(t) => self.doc.d.textures.insert(key, t),
            None => self.doc.d.textures.remove(&key),
        };
    }

    pub(crate) fn cameras_mut(&mut self) -> (&mut Vec<Camera>, &mut usize) {
        if self.flag(F_CAMERAS) {
            self.rec.ops.push(UndoOp::Cameras(self.doc.d.cameras.clone(), self.doc.d.active_camera));
        }
        (&mut self.doc.d.cameras, &mut self.doc.d.active_camera)
    }

    pub(crate) fn set_environment(&mut self, e: Environment) {
        if self.flag(F_ENV) {
            self.rec.ops.push(UndoOp::Environment(self.doc.d.environment.clone()));
        }
        self.doc.d.environment = e;
    }

    pub(crate) fn set_ground(&mut self, g: Ground) {
        if self.flag(F_GROUND) {
            self.rec.ops.push(UndoOp::Ground(self.doc.d.ground));
        }
        self.doc.d.ground = g;
    }

    pub(crate) fn set_image_style(&mut self, s: ImageStyle) {
        if self.flag(F_IMAGE) {
            self.rec.ops.push(UndoOp::ImageStyle(self.doc.d.image_style));
        }
        self.doc.d.image_style = s;
    }

    pub(crate) fn set_render(&mut self, r: RenderSettings) {
        if self.flag(F_RENDER) {
            self.rec.ops.push(UndoOp::Render(self.doc.d.render));
        }
        self.doc.d.render = r;
    }

    pub(crate) fn set_unit(&mut self, u: LengthUnit) {
        if self.flag(F_UNIT) {
            self.rec.ops.push(UndoOp::Unit(self.doc.d.display_unit));
        }
        self.doc.d.display_unit = u;
    }

    pub(crate) fn set_info(&mut self, i: DocumentInfo) {
        if self.flag(F_INFO) {
            self.rec.ops.push(UndoOp::Info(self.doc.d.info.clone()));
        }
        self.doc.d.info = i;
    }

    pub(crate) fn rigs_mut(&mut self) -> &mut Vec<crate::animation::rigs::Rig> {
        if self.flag(F_RIGS) {
            self.rec.ops.push(UndoOp::Rigs(self.doc.d.animation.rigs.clone()));
        }
        &mut self.doc.d.animation.rigs
    }

    pub(crate) fn configurator_mut(&mut self) -> &mut crate::configurator::Configurator {
        if self.flag(F_CONFIGURATOR) {
            self.rec.ops.push(UndoOp::Configurator(Box::new(self.doc.d.configurator.clone())));
        }
        &mut self.doc.d.configurator
    }

    pub(crate) fn shots_mut(&mut self) -> &mut crate::shots::Shots {
        if self.flag(F_SHOTS) {
            self.rec.ops.push(UndoOp::Shots(self.doc.d.shots.clone()));
        }
        &mut self.doc.d.shots
    }

    pub(crate) fn variants_mut(&mut self) -> &mut Variants {
        if self.flag(F_VARIANTS) {
            self.rec.ops.push(UndoOp::Variants(self.doc.d.variants.clone()));
        }
        &mut self.doc.d.variants
    }

    pub(crate) fn animation_mut(&mut self) -> &mut Animation {
        if self.flag(F_ANIMATION) {
            self.rec.ops.push(UndoOp::Animation(Box::new(self.doc.d.animation.clone())));
        }
        &mut self.doc.d.animation
    }

    pub(crate) fn measurements_mut(&mut self) -> &mut crate::measure::Measurements {
        if self.flag(F_MEASUREMENTS) {
            self.rec.ops.push(UndoOp::Measurements(Box::new(self.doc.d.measurements.clone())));
        }
        &mut self.doc.d.measurements
    }

    pub(crate) fn detach(&mut self, id: NodeId) -> Result<(Option<NodeId>, usize)> {
        let parent = self.doc.get_node(id)?.parent;
        let list = match parent {
            None => self.roots_mut(),
            Some(p) => &mut self.node_mut(p)?.children,
        };
        let idx = list.iter().position(|c| *c == id).unwrap_or(list.len());
        if idx < list.len() {
            list.remove(idx);
        }
        self.node_mut(id)?.parent = None;
        Ok((parent, idx))
    }

    pub(crate) fn attach(&mut self, id: NodeId, parent: Option<NodeId>, index: Option<usize>) -> Result<()> {
        let list = match parent {
            None => self.roots_mut(),
            Some(p) => &mut self.node_mut(p)?.children,
        };
        let at = index.unwrap_or(list.len()).min(list.len());
        list.insert(at, id);
        self.node_mut(id)?.parent = parent;
        Ok(())
    }
}
