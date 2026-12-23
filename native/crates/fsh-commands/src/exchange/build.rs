//! The open document as an `fsh_io::export::ExportScene` (0.12.0).

use crate::engine::State;
use crate::error::{EngineError, Result};
use fsh_core::{MaterialKey, MeshKey, NodeId, Transform, Vec3};
use fsh_io::export::{ExportCamera, ExportLight, ExportLightKind, ExportMaterial, ExportMesh, ExportNode, ExportScene};
use fsh_scene::{Document, Light, LightShape, Material, NodeKind, PowerUnit, Projection, TextureRef};
use serde_json::{json, Map, Value};
use std::collections::{BTreeMap, BTreeSet};
use std::f32::consts::PI;
use std::path::Path;

#[path = "maps.rs"]
mod maps;

/// What the export scene holds.
#[derive(Clone, Debug, Default)]
pub(crate) struct BuildOptions {
    /// Only the selected parts and their ancestors.
    pub selection_only: bool,
    /// Keep hidden nodes, marked hidden.
    pub hidden: bool,
    /// Carry material variants.
    pub variants: bool,
    /// Bake the materials that need it (`fsh_io::export::BakeReason`).
    pub bake: bool,
    /// Square size of baked pictures in pixels.
    pub bake_size: u32,
    /// Write each material's and light's FormShot JSON into `ExportMaterial::native` and `ExportLight::native`.
    pub native: bool,
}

/// Builds the export scene of the open document, baking the materials that need it when `opts.bake` is set.
pub(crate) fn build_scene(st: &mut State, opts: &BuildOptions) -> Result<ExportScene> {
    let mut scene = build(st, opts)?;
    if opts.bake {
        if opts.bake_size > fsh_bake::MAX_SIZE && scene.materials.iter().any(|m| m.bake.is_some()) {
            scene.warnings.push(format!("bake_size {} is above the baker's largest picture; pictures are baked at {} texels square", opts.bake_size, fsh_bake::MAX_SIZE));
        }
        let left = super::bake::apply(st, &mut scene, opts.bake_size.clamp(16, 8192))?;
        scene.warnings.extend(left);
    }
    Ok(scene)
}

fn cols(t: &Transform) -> [f32; 16] {
    t.m.to_cols_array()
}

fn column_lengths(t: &Transform) -> [f32; 3] {
    [Vec3::X, Vec3::Y, Vec3::Z].map(|a| t.vector(a).length())
}

struct Builder<'a> {
    doc: &'a Document,
    opts: &'a BuildOptions,
    scene: ExportScene,
    keep: Option<BTreeSet<NodeId>>,
    mesh_of: BTreeMap<MeshKey, usize>,
    material_of: BTreeMap<Option<MaterialKey>, usize>,
    material_keys: Vec<Option<MaterialKey>>,
    thickness: Vec<f32>,
    node_of: BTreeMap<NodeId, usize>,
    cutaways: usize,
    hidden_dropped: usize,
}

impl Builder<'_> {
    fn mesh(&mut self, key: MeshKey) -> Option<usize> {
        if let Some(i) = self.mesh_of.get(&key) {
            return Some(*i);
        }
        let m = self.doc.mesh(key)?;
        self.scene.meshes.push(ExportMesh {
            name: m.name.clone(),
            positions: m.positions.iter().map(|p| [p.x, p.y, p.z]).collect(),
            normals: m.normals.iter().map(|n| [n.x, n.y, n.z]).collect(),
            uvs: m.uvs.iter().map(|set| set.iter().map(|t| [t.x, t.y]).collect()).collect(),
            tangents: m.tangents.iter().map(|t| [t.x, t.y, t.z, t.w]).collect(),
            colours: m.colours.iter().map(|c| [c.x, c.y, c.z, c.w]).collect(),
            indices: m.indices.clone(),
        });
        let i = self.scene.meshes.len() - 1;
        self.mesh_of.insert(key, i);
        Some(i)
    }

    fn material(&mut self, key: Option<MaterialKey>) -> usize {
        let key = key.filter(|k| self.doc.material(*k).is_some());
        if let Some(i) = self.material_of.get(&key) {
            return *i;
        }
        self.material_keys.push(key);
        self.thickness.push(f32::INFINITY);
        let i = self.material_keys.len() - 1;
        self.material_of.insert(key, i);
        i
    }

    fn visit(&mut self, id: NodeId, parent: Option<usize>, shown: bool) -> Result<()> {
        let doc = self.doc;
        let Some(n) = doc.node(id) else { return Ok(()) };
        if self.keep.as_ref().is_some_and(|k| !k.contains(&id)) {
            return Ok(());
        }
        if matches!(n.kind, NodeKind::Cutaway { .. }) {
            self.cutaways += 1;
            return Ok(());
        }
        let visible = shown && n.visible;
        if !visible && !self.opts.hidden {
            self.hidden_dropped += 1;
            return Ok(());
        }
        let local = n.transform.to_transform()?;
        let world = doc.world_transform(id)?;
        let mut node = ExportNode {
            name: n.name.clone(),
            source_id: id.raw(),
            parent,
            children: Vec::new(),
            local: cols(&local),
            world: cols(&world),
            visible,
            metadata: n.metadata.clone(),
            ..ExportNode::default()
        };
        match &n.kind {
            NodeKind::Part { mesh, material } => {
                node.mesh = self.mesh(*mesh);
                if node.mesh.is_some() {
                    let mi = self.material(*material);
                    node.material = Some(mi);
                    if let Some(m) = doc.mesh(*mesh) {
                        let mut lo = [f32::INFINITY; 3];
                        let mut hi = [f32::NEG_INFINITY; 3];
                        for p in &m.positions {
                            for (c, v) in [p.x, p.y, p.z].into_iter().enumerate() {
                                lo[c] = lo[c].min(v);
                                hi[c] = hi[c].max(v);
                            }
                        }
                        let s = column_lengths(&world);
                        let ext = (0..3).map(|c| (hi[c] - lo[c]) * s[c]).filter(|e| e.is_finite() && *e > 0.0).fold(f32::INFINITY, f32::min);
                        self.thickness[mi] = self.thickness[mi].min(ext);
                    }
                }
            }
            NodeKind::Light { light } => {
                let l = self.light(&n.name, light, &world);
                self.scene.lights.push(l);
                node.light = Some(self.scene.lights.len() - 1);
            }
            NodeKind::Group | NodeKind::Cutaway { .. } => {}
        }
        self.scene.nodes.push(node);
        let me = self.scene.nodes.len() - 1;
        self.node_of.insert(id, me);
        if let Some(p) = parent {
            self.scene.nodes[p].children.push(me);
        }
        for c in &n.children {
            self.visit(*c, Some(me), visible)?;
        }
        Ok(())
    }

    fn light(&mut self, name: &str, l: &Light, world: &Transform) -> ExportLight {
        let colour = l.colour.normalised().to_linear_srgb();
        let value = l.power.max(0.0);
        let s = column_lengths(world);
        let mean_scale = (s[0] + s[1] + s[2]) / 3.0;
        let sides = if l.two_sided { 2.0 } else { 1.0 };
        let area_nits = |area: f32| -> f32 {
            if area <= 0.0 {
                return 0.0;
            }
            match l.unit {
                PowerUnit::Nit => value,
                PowerUnit::Candela => value / area,
                PowerUnit::Lumen | PowerUnit::Lux => value / (PI * area),
            }
        };
        if l.ies.is_some() {
            self.scene.warnings.push(format!("light {name}: its IES profile is left out"));
        }
        if !l.links.is_empty() {
            self.scene.warnings.push(format!("light {name}: its light and shadow links are left out"));
        }
        let sized = match l.shape {
            LightShape::Point { radius } | LightShape::Spot { radius, .. } => radius > 0.0,
            LightShape::Sun { angular_diameter } => angular_diameter > 0.0,
            _ => false,
        };
        if sized && !self.opts.native {
            self.scene.warnings.push(format!("light {name}: its size is left out (model formats write a fixed size or none, so its soft shadows can come out sharper)"));
        }
        let (kind, intensity) = match l.shape {
            LightShape::Point { radius } => {
                let r = radius * mean_scale;
                let cd = match l.unit {
                    PowerUnit::Candela => value,
                    PowerUnit::Nit if r > 0.0 => value * PI * r * r,
                    PowerUnit::Nit => value,
                    PowerUnit::Lumen | PowerUnit::Lux => value / (4.0 * PI),
                };
                (ExportLightKind::Point, cd)
            }
            LightShape::Spot { radius, cone_angle, blend } => {
                let r = radius * mean_scale;
                let half = cone_angle * 0.5;
                let cd = match l.unit {
                    PowerUnit::Candela => value,
                    PowerUnit::Nit if r > 0.0 => value * PI * r * r,
                    PowerUnit::Nit => value,
                    PowerUnit::Lumen | PowerUnit::Lux => value / (2.0 * PI * (1.0 - half.cos())).max(1.0e-6),
                };
                (ExportLightKind::Spot { inner: half * (1.0 - blend.clamp(0.0, 1.0)), outer: half }, cd)
            }
            LightShape::Sun { angular_diameter } => {
                let half = angular_diameter * 0.5;
                let lux = match l.unit {
                    PowerUnit::Nit => value * 2.0 * PI * (1.0 - half.cos()),
                    _ => value,
                };
                (ExportLightKind::Directional, lux)
            }
            LightShape::AreaRect { width, height } => {
                let area = world.vector(Vec3::X * width).cross(world.vector(Vec3::Y * height)).length();
                (ExportLightKind::Rect { width, height }, area_nits(area * sides))
            }
            LightShape::AreaDisc { radius } => {
                let area = PI * world.vector(Vec3::X * radius).cross(world.vector(Vec3::Y * radius)).length();
                (ExportLightKind::Disc { radius }, area_nits(area * sides))
            }
        };
        let native = self.opts.native.then(|| native_light_json(l));
        ExportLight { name: name.to_string(), kind, colour, intensity, range: f32::INFINITY, native }
    }

    fn cameras(&mut self) {
        let doc = self.doc;
        let aspect = doc.render_settings().aspect();
        for (i, c) in doc.cameras().iter().enumerate() {
            let t = Transform::look_at(c.position, c.target, c.up).unwrap_or_else(|_| Transform::translate(c.position));
            let orthographic = c.projection == Projection::Orthographic;
            if !matches!(c.projection, Projection::Perspective | Projection::Orthographic) {
                self.scene.warnings.push(format!("camera {}: its {:?} projection is written as a plain perspective", c.name, c.projection));
            }
            let dof = c.depth_of_field && c.projection.has_lens();
            self.scene.cameras.push(ExportCamera {
                name: c.name.clone(),
                orthographic,
                yfov: c.vertical_fov(aspect),
                ymag: c.ortho_height * 0.5,
                aspect,
                znear: 0.001,
                zfar: f32::INFINITY,
                focal_length_mm: c.focal_length_mm,
                sensor_height_mm: c.sensor_width_mm / aspect.max(1.0e-6),
                focus_distance: if dof { c.focus() } else { 0.0 },
                f_stop: if dof { c.f_number } else { 0.0 },
            });
            self.scene.nodes.push(ExportNode {
                name: c.name.clone(),
                local: cols(&t),
                world: cols(&t),
                camera: Some(i),
                visible: true,
                ..ExportNode::default()
            });
        }
        self.scene.active_camera = (!doc.cameras().is_empty()).then(|| doc.active_camera_index().min(doc.cameras().len() - 1));
    }

    fn variants(&mut self) {
        let sets = &self.doc.data().variants.sets;
        for set in sets {
            for v in &set.variants {
                let name = if sets.len() > 1 { format!("{}: {}", set.name, v.name) } else { v.name.clone() };
                self.scene.variants.push(name);
                let vi = self.scene.variants.len() - 1;
                for pm in &v.materials {
                    let Some(&ni) = self.node_of.get(&pm.part) else { continue };
                    if self.scene.nodes[ni].mesh.is_none() {
                        continue;
                    }
                    let mi = self.material(pm.material);
                    self.scene.nodes[ni].variants.push((vi, mi));
                }
            }
        }
    }
}

fn bake_what(r: &fsh_io::export::BakeReason) -> &'static str {
    match r {
        fsh_io::export::BakeReason::Graph => "node graph",
        fsh_io::export::BakeReason::Labels => "labels",
        fsh_io::export::BakeReason::Projection => "projected maps",
        fsh_io::export::BakeReason::MapSettings => "map settings",
    }
}

fn native_json(m: &Material, pics: &mut maps::Pictures) -> String {
    let mut textures = Map::new();
    for key in m.texture_keys() {
        let Some(r) = pics_ref(pics, key) else { continue };
        if let Some(image) = pics.original(key) {
            textures.insert(key.raw().to_string(), json!({"image": image, "ref": r}));
        }
    }
    let material = serde_json::to_value(m).unwrap_or(Value::Null);
    json!({"format": "formshot.material", "version": 1, "material": material, "textures": Value::Object(textures)}).to_string()
}

fn native_light_json(l: &Light) -> String {
    let light = Light { ies: None, links: Default::default(), ..l.clone() };
    let light = serde_json::to_value(&light).unwrap_or(Value::Null);
    json!({"format": "formshot.light", "version": 1, "light": light}).to_string()
}

fn pics_ref(pics: &maps::Pictures, key: fsh_core::TextureKey) -> Option<Value> {
    pics.texture_ref(key).and_then(|r| serde_json::to_value(r).ok())
}

fn build(st: &State, opts: &BuildOptions) -> Result<ExportScene> {
    let shown = st.editor.time().map(|t| fsh_scene::animation::posed(st.editor.document(), t));
    let doc = shown.as_ref().unwrap_or_else(|| st.editor.document());
    let keep = if opts.selection_only {
        let sel = st.editor.selection().nodes();
        if sel.is_empty() {
            return Err(EngineError::args("selection_only is set but nothing is selected"));
        }
        let mut k = BTreeSet::new();
        for id in sel {
            k.extend(doc.subtree(*id));
            k.extend(doc.ancestors(*id));
        }
        Some(k)
    } else {
        None
    };
    let mut b = Builder {
        doc,
        opts,
        scene: ExportScene {
            name: doc.info().name.clone(),
            generator: format!("FormShot {}", fsh_core::ENGINE_VERSION),
            copyright: doc.info().author.trim().to_string(),
            ..ExportScene::default()
        },
        keep,
        mesh_of: BTreeMap::new(),
        material_of: BTreeMap::new(),
        material_keys: Vec::new(),
        thickness: Vec::new(),
        node_of: BTreeMap::new(),
        cutaways: 0,
        hidden_dropped: 0,
    };
    for r in doc.roots() {
        b.visit(*r, None, true)?;
    }
    b.cameras();
    if opts.variants {
        b.variants();
    }
    if b.cutaways > 0 {
        b.scene.warnings.push(format!("{} cutaway{} left out: model formats cannot cut geometry", b.cutaways, if b.cutaways == 1 { " was" } else { "s were" }));
    }
    if b.hidden_dropped > 0 {
        b.scene.warnings.push(format!("{} hidden node{} left out (set hidden to keep them)", b.hidden_dropped, if b.hidden_dropped == 1 { " was" } else { "s were" }));
    }
    if !opts.variants && !doc.data().variants.sets.is_empty() {
        b.scene.warnings.push("material variants were left out (only glb keeps them, while variants is on)".into());
    }

    let base = st.path.as_deref().and_then(Path::parent).map(Path::to_path_buf);
    let kept = &st.kept;
    let load = move |r: &TextureRef| -> Option<Vec<u8>> {
        if r.path.starts_with(fsh_format::EMBED_SCHEME) {
            kept.texture_bytes(&r.path).map(<[u8]>::to_vec)
        } else {
            std::fs::read(crate::textures::texture_location(&r.path, base.as_deref())).ok()
        }
    };
    let mut pics = maps::Pictures::new(doc.textures(), load);
    let default_material = Material::new("Default", "generic", fsh_scene::SurfaceParams::default());
    let mut materials = Vec::with_capacity(b.material_keys.len());
    for (i, key) in b.material_keys.iter().enumerate() {
        let m = key.and_then(|k| doc.material(k)).unwrap_or(&default_material);
        let mut e: ExportMaterial = maps::export_material(&mut pics, m, key.map_or(0, |k| k.raw()), b.thickness[i]);
        if let Some(r) = e.bake.as_ref().filter(|_| !opts.bake) {
            pics.warnings.push(format!("material {} is written with its constants and simple maps only; set bake to carry its {} ({r:?})", m.name, bake_what(r)));
        }
        if opts.native {
            e.native = Some(native_json(m, &mut pics));
        }
        materials.push(e);
    }
    let mut scene = b.scene;
    scene.materials = materials;
    scene.images = std::mem::take(&mut pics.images);
    scene.warnings.append(&mut pics.warnings);
    Ok(scene)
}
