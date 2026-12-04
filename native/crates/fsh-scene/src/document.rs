use crate::animation::Animation;
use crate::configurator::Configurator;
use crate::error::{Result, SceneError};
use crate::material::{Material, TextureRef};
use crate::measure::Measurements;
use crate::shots::Shots;
use crate::variants::Variants;
use crate::mesh::Mesh;
use crate::node::{Node, NodeKind};
use crate::ser;
use crate::settings::{Camera, DocumentInfo, Environment, Ground, ImageStyle, RenderSettings};
use fsh_core::{DocKey, KeyGen, LengthUnit, MaterialKey, MeshKey, NodeId, TextureKey, Transform};
use serde::{Deserialize, Deserializer, Serialize, Serializer};
use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;

/// Version of the document JSON layout this crate writes.
pub const FORMAT_VERSION: u32 = 1;

/// The plain stored form of a document; build one and pass it to `Document::from_data` to load.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct DocumentData {
    /// Layout version.
    pub format_version: u32,
    /// Metadata.
    pub info: DocumentInfo,
    /// Unit lengths are shown and typed in; storage is always metres.
    #[serde(with = "ser::unit")]
    pub display_unit: LengthUnit,
    /// Next value of the shared key counter (never rewound).
    pub next_key: u64,
    /// Ordered root nodes.
    #[serde(with = "ser::key_vec")]
    pub roots: Vec<NodeId>,
    /// Every node by id.
    #[serde(with = "ser::key_map")]
    pub nodes: BTreeMap<NodeId, Node>,
    /// Shared meshes by key.
    #[serde(with = "ser::key_map")]
    pub meshes: BTreeMap<MeshKey, Arc<Mesh>>,
    /// Materials by key.
    #[serde(with = "ser::key_map")]
    pub materials: BTreeMap<MaterialKey, Material>,
    /// Texture references by key.
    #[serde(with = "ser::key_map")]
    pub textures: BTreeMap<TextureKey, TextureRef>,
    /// Saved cameras; never empty in a loaded document.
    pub cameras: Vec<Camera>,
    /// Index of the camera that renders.
    pub active_camera: usize,
    /// Environment lighting.
    pub environment: Environment,
    /// Ground plane.
    pub ground: Ground,
    /// Development of the image.
    pub image_style: ImageStyle,
    /// Output settings.
    pub render: RenderSettings,
    /// Shots (left out of the file when empty).
    #[serde(skip_serializing_if = "Shots::is_empty")]
    pub shots: Shots,
    /// Material variants and model sets (left out of the file when empty).
    #[serde(skip_serializing_if = "Variants::is_empty")]
    pub variants: Variants,
    /// Configurator options and rules (left out of the file when empty).
    #[serde(skip_serializing_if = "Configurator::is_empty")]
    pub configurator: Configurator,
    /// Measurements (left out of the file when empty).
    #[serde(skip_serializing_if = "Measurements::is_empty")]
    pub measurements: Measurements,
    /// Keyed animation and rigs (left out of the file when empty).
    #[serde(skip_serializing_if = "Animation::is_empty")]
    pub animation: Animation,
}

impl Default for DocumentData {
    fn default() -> Self {
        Self {
            format_version: FORMAT_VERSION,
            info: DocumentInfo::default(),
            display_unit: LengthUnit::Metre,
            next_key: 1,
            roots: Vec::new(),
            nodes: BTreeMap::new(),
            meshes: BTreeMap::new(),
            materials: BTreeMap::new(),
            textures: BTreeMap::new(),
            cameras: vec![Camera::default()],
            active_camera: 0,
            environment: Environment::default(),
            ground: Ground::default(),
            image_style: ImageStyle::default(),
            render: RenderSettings::default(),
            shots: Shots::default(),
            variants: Variants::default(),
            configurator: Configurator::default(),
            measurements: Measurements::default(),
            animation: Animation::default(),
        }
    }
}

/// A validated FormShot document. Read freely; only the command bus (`Editor`) changes it.
#[derive(Clone, Debug, PartialEq)]
pub struct Document {
    pub(crate) d: DocumentData,
}

impl Default for Document {
    fn default() -> Self {
        Self::new()
    }
}

impl Serialize for Document {
    fn serialize<S: Serializer>(&self, s: S) -> core::result::Result<S::Ok, S::Error> {
        self.d.serialize(s)
    }
}

impl<'de> Deserialize<'de> for Document {
    fn deserialize<D: Deserializer<'de>>(d: D) -> core::result::Result<Self, D::Error> {
        let data = DocumentData::deserialize(d)?;
        Document::from_data(data).map_err(serde::de::Error::custom)
    }
}

impl Document {
    /// Empty document with one default camera.
    pub fn new() -> Self {
        Self { d: DocumentData::default() }
    }

    /// Builds a document wholesale (loading is construction, not an edit): validates links, recomputes cached mesh
    /// bounds, keeps at least one camera and moves the key counter past every stored key.
    pub fn from_data(mut d: DocumentData) -> Result<Self> {
        if d.format_version > FORMAT_VERSION {
            return Err(SceneError::InvalidDocument(format!(
                "format version {} is newer than this engine supports ({FORMAT_VERSION})",
                d.format_version
            )));
        }
        d.format_version = FORMAT_VERSION;
        let mut keys = KeyGen::starting_at(d.next_key);
        for (k, mesh) in d.meshes.iter_mut() {
            nonzero(k.raw(), "mesh")?;
            keys.observe(k.raw());
            Arc::make_mut(mesh).validate()?;
        }
        for (k, t) in &d.textures {
            nonzero(k.raw(), "texture")?;
            keys.observe(k.raw());
            t.validate()?;
        }
        for (k, m) in &d.materials {
            nonzero(k.raw(), "material")?;
            keys.observe(k.raw());
            m.validate()?;
            m.validate_refs(&d.textures)?;
        }
        for (id, n) in &d.nodes {
            nonzero(id.raw(), "node")?;
            keys.observe(id.raw());
            n.validate()?;
            if let NodeKind::Part { mesh, material } = &n.kind {
                if !d.meshes.contains_key(mesh) {
                    return Err(SceneError::UnknownMesh(*mesh));
                }
                if let Some(m) = material {
                    if !d.materials.contains_key(m) {
                        return Err(SceneError::UnknownMaterial(*m));
                    }
                }
            }
        }
        check_tree(&d.roots, &d.nodes)?;
        if d.cameras.is_empty() {
            d.cameras.push(Camera::default());
        }
        for c in &d.cameras {
            c.validate()?;
        }
        if d.active_camera >= d.cameras.len() {
            d.active_camera = 0;
        }
        d.environment.validate()?;
        d.ground.validate()?;
        d.image_style.validate()?;
        d.render.validate()?;
        d.next_key = keys.peek();
        Ok(Self { d })
    }

    /// Parses and validates a document from JSON.
    pub fn from_json(text: &str) -> Result<Self> {
        let data: DocumentData =
            serde_json::from_str(text).map_err(|e| SceneError::InvalidDocument(e.to_string()))?;
        Self::from_data(data)
    }

    /// Pretty JSON (deterministic: every map is ordered).
    pub fn to_json(&self) -> String {
        serde_json::to_string_pretty(&self.d).unwrap_or_default()
    }

    /// The stored form.
    pub fn data(&self) -> &DocumentData {
        &self.d
    }

    /// Consumes the document into its stored form.
    pub fn into_data(self) -> DocumentData {
        self.d
    }

    /// Metadata.
    pub fn info(&self) -> &DocumentInfo {
        &self.d.info
    }

    /// Display unit.
    pub fn display_unit(&self) -> LengthUnit {
        self.d.display_unit
    }

    /// Value the next allocated key will have.
    pub fn next_key(&self) -> u64 {
        self.d.next_key
    }

    /// Ordered roots.
    pub fn roots(&self) -> &[NodeId] {
        &self.d.roots
    }

    /// All nodes by id.
    pub fn nodes(&self) -> &BTreeMap<NodeId, Node> {
        &self.d.nodes
    }

    /// One node.
    pub fn node(&self, id: NodeId) -> Option<&Node> {
        self.d.nodes.get(&id)
    }

    /// One node or `UnknownNode`.
    pub fn get_node(&self, id: NodeId) -> Result<&Node> {
        self.d.nodes.get(&id).ok_or(SceneError::UnknownNode(id))
    }

    /// Ordered children of a node, or the roots for `None`.
    pub fn children_of(&self, parent: Option<NodeId>) -> &[NodeId] {
        match parent {
            None => &self.d.roots,
            Some(p) => self.d.nodes.get(&p).map(|n| n.children.as_slice()).unwrap_or(&[]),
        }
    }

    /// Meshes by key.
    pub fn meshes(&self) -> &BTreeMap<MeshKey, Arc<Mesh>> {
        &self.d.meshes
    }

    /// One mesh.
    pub fn mesh(&self, key: MeshKey) -> Option<&Arc<Mesh>> {
        self.d.meshes.get(&key)
    }

    /// Materials by key.
    pub fn materials(&self) -> &BTreeMap<MaterialKey, Material> {
        &self.d.materials
    }

    /// One material.
    pub fn material(&self, key: MaterialKey) -> Option<&Material> {
        self.d.materials.get(&key)
    }

    /// Textures by key.
    pub fn textures(&self) -> &BTreeMap<TextureKey, TextureRef> {
        &self.d.textures
    }

    /// Saved cameras (never empty).
    pub fn cameras(&self) -> &[Camera] {
        &self.d.cameras
    }

    /// Index of the active camera.
    pub fn active_camera_index(&self) -> usize {
        self.d.active_camera
    }

    /// The active camera.
    pub fn active_camera(&self) -> &Camera {
        &self.d.cameras[self.d.active_camera.min(self.d.cameras.len() - 1)]
    }

    /// Environment.
    pub fn environment(&self) -> &Environment {
        &self.d.environment
    }

    /// Ground.
    pub fn ground(&self) -> &Ground {
        &self.d.ground
    }

    /// Image style.
    pub fn image_style(&self) -> &ImageStyle {
        &self.d.image_style
    }

    /// Render settings.
    pub fn render_settings(&self) -> &RenderSettings {
        &self.d.render
    }

    /// Ancestors from the parent upward.
    pub fn ancestors(&self, id: NodeId) -> Vec<NodeId> {
        let mut out = Vec::new();
        let mut cur = self.d.nodes.get(&id).and_then(|n| n.parent);
        while let Some(p) = cur {
            if out.contains(&p) || out.len() > self.d.nodes.len() {
                break;
            }
            out.push(p);
            cur = self.d.nodes.get(&p).and_then(|n| n.parent);
        }
        out
    }

    /// True when `ancestor` is `id` or above it.
    pub fn is_same_or_ancestor(&self, ancestor: NodeId, id: NodeId) -> bool {
        ancestor == id || self.ancestors(id).contains(&ancestor)
    }

    /// The node and all its descendants in pre-order.
    pub fn subtree(&self, id: NodeId) -> Vec<NodeId> {
        let mut out = Vec::new();
        if !self.d.nodes.contains_key(&id) {
            return out;
        }
        let mut stack = vec![id];
        while let Some(n) = stack.pop() {
            out.push(n);
            if let Some(node) = self.d.nodes.get(&n) {
                stack.extend(node.children.iter().rev().copied());
            }
        }
        out
    }

    /// Effective visibility: the node and every ancestor visible.
    pub fn is_visible(&self, id: NodeId) -> bool {
        match self.d.nodes.get(&id) {
            None => false,
            Some(n) => n.visible && self.ancestors(id).iter().all(|a| self.d.nodes.get(a).is_some_and(|n| n.visible)),
        }
    }

    /// Effective lock: the node or any ancestor locked.
    pub fn is_locked(&self, id: NodeId) -> bool {
        match self.d.nodes.get(&id) {
            None => false,
            Some(n) => n.locked || self.ancestors(id).iter().any(|a| self.d.nodes.get(a).is_some_and(|n| n.locked)),
        }
    }

    /// Local-to-world transform of a node.
    pub fn world_transform(&self, id: NodeId) -> Result<Transform> {
        let node = self.get_node(id)?;
        let mut t = node.transform.to_transform()?;
        for a in self.ancestors(id) {
            t = self.get_node(a)?.transform.to_transform()?.compose(&t);
        }
        Ok(t)
    }

    /// Parts that reference a mesh.
    pub fn parts_using_mesh(&self, key: MeshKey) -> Vec<NodeId> {
        self.d.nodes.iter().filter(|(_, n)| n.mesh() == Some(key)).map(|(id, _)| *id).collect()
    }

    /// Parts that wear a material.
    pub fn parts_using_material(&self, key: MaterialKey) -> Vec<NodeId> {
        self.d.nodes.iter().filter(|(_, n)| n.material() == Some(key)).map(|(id, _)| *id).collect()
    }

    /// True when the raw key value is in use by any store.
    pub fn key_in_use(&self, raw: u64) -> bool {
        self.d.nodes.contains_key(&NodeId(raw))
            || self.d.meshes.contains_key(&MeshKey(raw))
            || self.d.materials.contains_key(&MaterialKey(raw))
            || self.d.textures.contains_key(&TextureKey(raw))
    }

    pub(crate) fn alloc(&mut self) -> u64 {
        let mut g = KeyGen::starting_at(self.d.next_key);
        let v = g.next_raw();
        self.d.next_key = g.peek();
        v
    }

    pub(crate) fn alloc_key<K: DocKey>(&mut self) -> K {
        K::from_raw(self.alloc())
    }

    pub(crate) fn claim(&mut self, raw: u64) -> Result<()> {
        if raw == 0 || raw < self.d.next_key || self.key_in_use(raw) {
            return Err(SceneError::KeyNotFresh(raw));
        }
        let mut g = KeyGen::starting_at(self.d.next_key);
        g.observe(raw);
        self.d.next_key = g.peek();
        Ok(())
    }

    pub(crate) fn observe(&mut self, raw: u64) {
        let mut g = KeyGen::starting_at(self.d.next_key);
        g.observe(raw);
        self.d.next_key = g.peek();
    }
}

fn nonzero(raw: u64, what: &str) -> Result<()> {
    if raw == 0 {
        Err(SceneError::InvalidDocument(format!("a {what} has the zero key")))
    } else {
        Ok(())
    }
}

fn check_tree(roots: &[NodeId], nodes: &BTreeMap<NodeId, Node>) -> Result<()> {
    let mut seen = BTreeSet::new();
    let mut stack: Vec<(NodeId, Option<NodeId>)> = roots.iter().rev().map(|r| (*r, None)).collect();
    while let Some((id, parent)) = stack.pop() {
        let node = nodes.get(&id).ok_or(SceneError::UnknownNode(id))?;
        if node.parent != parent {
            return Err(SceneError::InvalidDocument(format!("node {id} has a parent link that does not match the tree")));
        }
        if !seen.insert(id) {
            return Err(SceneError::InvalidDocument(format!("node {id} appears more than once in the tree")));
        }
        stack.extend(node.children.iter().rev().map(|c| (*c, Some(id))));
    }
    if seen.len() != nodes.len() {
        return Err(SceneError::InvalidDocument(format!(
            "{} node(s) are not reachable from the roots",
            nodes.len() - seen.len()
        )));
    }
    Ok(())
}
