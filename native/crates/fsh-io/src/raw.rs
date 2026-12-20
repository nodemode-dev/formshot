use fsh_core::{LengthUnit, Mat4, Vec2, Vec3, Vec4};
use fsh_scene::{MaterialInput, TextureRole, TextureSlot};

/// Which file axis points up.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Default)]
pub enum UpAxis {
    /// +Y up (glTF, most DCC tools).
    #[default]
    Y,
    /// +Z up (CAD, 3D printing); the file's -Y front ends up facing +Z.
    Z,
    /// +X up.
    X,
    /// -Y up.
    NegY,
    /// -Z up.
    NegZ,
    /// -X up.
    NegX,
}

impl UpAxis {
    /// Rotation that takes this axis to +Y.
    pub fn to_y_up(self) -> Mat4 {
        let r = |a: [f32; 3], b: [f32; 3], c: [f32; 3]| {
            Mat4::from_rows([
                [a[0], a[1], a[2], 0.0],
                [b[0], b[1], b[2], 0.0],
                [c[0], c[1], c[2], 0.0],
                [0.0, 0.0, 0.0, 1.0],
            ])
        };
        match self {
            UpAxis::Y => Mat4::IDENTITY,
            UpAxis::Z => r([1.0, 0.0, 0.0], [0.0, 0.0, 1.0], [0.0, -1.0, 0.0]),
            UpAxis::X => r([0.0, -1.0, 0.0], [1.0, 0.0, 0.0], [0.0, 0.0, 1.0]),
            UpAxis::NegY => r([1.0, 0.0, 0.0], [0.0, -1.0, 0.0], [0.0, 0.0, -1.0]),
            UpAxis::NegZ => r([1.0, 0.0, 0.0], [0.0, 0.0, -1.0], [0.0, 1.0, 0.0]),
            UpAxis::NegX => r([0.0, 1.0, 0.0], [-1.0, 0.0, 0.0], [0.0, 0.0, 1.0]),
        }
    }

    /// Short name ("y", "z", "-x", ...).
    pub fn as_str(self) -> &'static str {
        match self {
            UpAxis::Y => "y",
            UpAxis::Z => "z",
            UpAxis::X => "x",
            UpAxis::NegY => "-y",
            UpAxis::NegZ => "-z",
            UpAxis::NegX => "-x",
        }
    }

    /// Parses the short name.
    pub fn parse(s: &str) -> Option<UpAxis> {
        Some(match s.trim().to_ascii_lowercase().as_str() {
            "y" | "+y" => UpAxis::Y,
            "z" | "+z" => UpAxis::Z,
            "x" | "+x" => UpAxis::X,
            "-y" => UpAxis::NegY,
            "-z" => UpAxis::NegZ,
            "-x" => UpAxis::NegX,
            _ => return None,
        })
    }
}

/// One triangle mesh as read from a file (one glTF primitive, one OBJ group and material, one STL solid).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct RawMesh {
    /// Source name.
    pub name: String,
    /// Positions in file units.
    pub positions: Vec<Vec3>,
    /// Authored normals; empty when the file had none.
    pub normals: Vec<Vec3>,
    /// UV sets, each one entry per vertex, v growing upwards (origin at the image's bottom left, row 0 of an image at
    /// v = 1); glTF's downward v is flipped on read and on write.
    pub uvs: Vec<Vec<Vec2>>,
    /// Linear RGBA vertex colours; empty when absent.
    pub colours: Vec<Vec4>,
    /// Triangle list.
    pub indices: Vec<u32>,
    /// Points per strand over the positions, for curves (hair); empty for a triangle mesh.
    pub strands: Vec<u32>,
    /// Strand radius per point in file units; empty for a triangle mesh.
    pub radii: Vec<f32>,
    /// Index into `RawScene::materials`.
    pub material: Option<usize>,
    /// Set by the clean-up pass: this mesh equals another mesh under a rigid transform (rotation, possibly a
    /// mirror, and translation) that maps the source's local coordinates to this mesh's; its own data is cleared.
    pub instance_of: Option<(usize, Mat4)>,
}

impl RawMesh {
    /// Number of triangles.
    pub fn triangle_count(&self) -> usize {
        self.indices.len() / 3
    }
}

/// A node of the source hierarchy; parents always come before their children.
#[derive(Clone, Debug, PartialEq)]
pub struct RawNode {
    /// Source name.
    pub name: String,
    /// Index of the parent node, if any (always lower than this node's own index).
    pub parent: Option<usize>,
    /// Local transform relative to the parent, in file units.
    pub transform: Mat4,
    /// Meshes drawn at this node (indices into `RawScene::meshes`); several meshes become parts of a group.
    pub meshes: Vec<usize>,
}

impl RawNode {
    /// Node with an identity transform.
    pub fn new(name: impl Into<String>, parent: Option<usize>, meshes: Vec<usize>) -> Self {
        Self { name: name.into(), parent, transform: Mat4::IDENTITY, meshes }
    }
}

/// A texture reference; pixels are never loaded here.
#[derive(Clone, Debug, PartialEq)]
pub struct RawTexture {
    /// Path or URI as written in the file, or "#image<n>" for images embedded in a glTF.
    pub uri: String,
    /// What the map drives.
    pub role: TextureRole,
    /// UV set index.
    pub uv_set: u32,
    /// "srgb" or "linear".
    pub colour_space: &'static str,
}

/// A metallic-roughness material with the common extensions; colours are linear sRGB (Rec.709 primaries).
#[derive(Clone, Debug, PartialEq)]
pub struct RawMaterial {
    /// Source name.
    pub name: String,
    /// Base colour, linear sRGB.
    pub base_colour: [f32; 3],
    /// Coverage 0..1 (glTF alpha in blend mode, MTL d).
    pub opacity: f32,
    /// Metalness 0..1.
    pub metallic: f32,
    /// Perceptual roughness 0..1.
    pub roughness: f32,
    /// Specular weight 0..1.
    pub specular: f32,
    /// Emissive colour, linear sRGB, before strength.
    pub emissive: [f32; 3],
    /// Emissive multiplier (KHR_materials_emissive_strength).
    pub emissive_strength: f32,
    /// Transmission weight 0..1.
    pub transmission: f32,
    /// Index of refraction.
    pub ior: f32,
    /// Clear coat weight 0..1.
    pub clearcoat: f32,
    /// Clear coat roughness 0..1.
    pub clearcoat_roughness: f32,
    /// Rendered from both sides (glTF doubleSided).
    pub double_sided: bool,
    /// Indices into `RawScene::textures`.
    pub textures: Vec<usize>,
}

impl Default for RawMaterial {
    fn default() -> Self {
        Self {
            name: "Material".into(),
            base_colour: [0.8, 0.8, 0.8],
            opacity: 1.0,
            metallic: 0.0,
            roughness: 0.5,
            specular: 1.0,
            emissive: [0.0; 3],
            emissive_strength: 1.0,
            transmission: 0.0,
            ior: 1.5,
            clearcoat: 0.0,
            clearcoat_roughness: 0.0,
            double_sided: false,
            textures: Vec::new(),
        }
    }
}

/// Prefix of a `RawTexture::uri` that names an image held in `RawScene::images` (`#embedded:<index>`).
pub const EMBEDDED_PREFIX: &str = "#embedded:";

/// Image bytes stored inside the model file (GLB buffer views, data URIs, 3MF package parts, FBX content).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct RawImage {
    /// Name for reports (the image's name or path in the file).
    pub name: String,
    /// Encoded image file bytes.
    pub bytes: Vec<u8>,
}

/// A texture driving one material input; `slot.texture` is filled in when the scene is converted.
#[derive(Clone, Debug, PartialEq)]
pub struct RawSlot {
    /// Material input driven.
    pub input: MaterialInput,
    /// Index into `RawScene::textures`.
    pub texture: usize,
    /// Mapping, channel, factor and filtering settings.
    pub slot: TextureSlot,
}

/// Material values beyond [`RawMaterial`], kept beside the materials (indexed like them) so older callers that
/// build `RawMaterial` literally keep compiling. Colours are linear sRGB.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct RawMaterialExtra {
    /// Texture slots by input; the first slot of an input wins.
    pub slots: Vec<RawSlot>,
    /// Specular tint (KHR_materials_specular).
    pub specular_colour: Option<[f32; 3]>,
    /// Clear coat index of refraction (1.5 for glTF clearcoat).
    pub coat_ior: Option<f32>,
    /// Sheen colour and roughness.
    pub sheen: Option<([f32; 3], f32)>,
    /// Volume attenuation colour and distance in metres (KHR_materials_volume).
    pub attenuation: Option<([f32; 3], f32)>,
    /// Thin walled surface (transmission without a volume).
    pub thin_walled: Option<bool>,
    /// Thin film weight, index of refraction and thickness in micrometres (KHR_materials_iridescence).
    pub thin_film: Option<[f32; 3]>,
    /// Abbe number (KHR_materials_dispersion).
    pub abbe: Option<f32>,
    /// Roughness anisotropy 0..1.
    pub anisotropy: Option<f32>,
    /// Alpha cutoff of a masked material (glTF alphaMode MASK); coverage is soft until a cutoff opcode exists.
    pub alpha_cutoff: Option<f32>,
    /// Transmission tint (glTF tints full transmission without a volume by the base colour).
    pub transmission_colour: Option<[f32; 3]>,
    /// The material as FormShot wrote it, restored exactly on import unless dropped with [`RawScene::drop_native`].
    pub native: Option<RawNative>,
}

/// A material's FormShot JSON read from a file, with the scene textures standing for its texture keys.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct RawNative {
    /// The material as FormShot JSON (`fsh_scene::Material`).
    pub material: String,
    /// For each texture key the JSON names: the key, the index into `RawScene::textures` holding its picture, and
    /// its texture reference as FormShot JSON (`fsh_scene::TextureRef`, the path left to the import).
    pub textures: Vec<(u64, usize, String)>,
}

/// Kind of a light read from a file.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum RawLightKind {
    /// Point light, intensity in candela.
    Point,
    /// Spot light with inner and outer cone half angles in radians, intensity in candela.
    Spot { inner: f32, outer: f32 },
    /// Directional light along the node's -Z, intensity in lux.
    Directional,
}

/// A light read from a file (glTF KHR_lights_punctual), shining along its node's -Z.
#[derive(Clone, Debug, PartialEq)]
pub struct RawLight {
    /// Source name.
    pub name: String,
    /// Kind and cone.
    pub kind: RawLightKind,
    /// Linear sRGB colour.
    pub colour: [f32; 3],
    /// Candela for point and spot lights, lux for directional lights.
    pub intensity: f32,
    /// The light as FormShot wrote it (`fsh_scene::Light` JSON), restored exactly on import unless dropped with
    /// [`RawScene::drop_native`].
    pub native: Option<String>,
}

/// Node values beyond [`RawNode`], kept beside the nodes (indexed like them) so older callers keep compiling.
#[derive(Clone, Debug, PartialEq)]
pub struct RawNodeExtra {
    /// False for nodes the file marks hidden.
    pub visible: bool,
    /// Free text metadata.
    pub metadata: std::collections::BTreeMap<String, String>,
    /// Light at this node, an index into `RawScene::lights`.
    pub light: Option<usize>,
}

impl Default for RawNodeExtra {
    fn default() -> Self {
        Self { visible: true, metadata: Default::default(), light: None }
    }
}

/// Everything a reader found, independent of any document.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct RawScene {
    /// Name for the import's top group, usually the file stem.
    pub name: String,
    /// Meshes.
    pub meshes: Vec<RawMesh>,
    /// Nodes, parents first.
    pub nodes: Vec<RawNode>,
    /// Materials.
    pub materials: Vec<RawMaterial>,
    /// Texture references.
    pub textures: Vec<RawTexture>,
    /// Tangents per mesh, indexed like `meshes` (xyz plus handedness sign in w, one per vertex); a missing or
    /// empty entry means none. Kept beside the meshes so `RawMesh` stays constructible by older callers.
    pub tangents: Vec<Vec<Vec4>>,
    /// Material values beyond `RawMaterial`, indexed like `materials`; a missing entry means none.
    pub extras: Vec<RawMaterialExtra>,
    /// Images stored inside the file, named by `RawTexture::uri` `#embedded:<index>`.
    pub images: Vec<RawImage>,
    /// Lights the nodes point at through `node_extras`.
    pub lights: Vec<RawLight>,
    /// Node values beyond `RawNode`, indexed like `nodes`; a missing entry means visible, no metadata, no light.
    pub node_extras: Vec<RawNodeExtra>,
    /// Material variant names (glTF KHR_materials_variants).
    pub variants: Vec<String>,
    /// Material per variant for each mesh, as (variant index, material index), indexed like `meshes`.
    pub variant_materials: Vec<Vec<(usize, usize)>>,
    /// Unit the file declares, if it declares one.
    pub unit: Option<LengthUnit>,
    /// Up axis the file declares, if it declares one.
    pub up_axis: Option<UpAxis>,
    /// Things the reader skipped or changed.
    pub warnings: Vec<String>,
}

impl RawScene {
    /// Empty scene with a name.
    pub fn named(name: impl Into<String>) -> Self {
        Self { name: name.into(), ..Default::default() }
    }

    /// The extra values of a material, created on first use.
    pub fn extra_mut(&mut self, material: usize) -> &mut RawMaterialExtra {
        if self.extras.len() <= material {
            self.extras.resize(material + 1, RawMaterialExtra::default());
        }
        &mut self.extras[material]
    }

    /// Forgets every material's and light's FormShot JSON, so an import maps the file's own values instead.
    pub fn drop_native(&mut self) {
        for x in &mut self.extras {
            x.native = None;
        }
        for l in &mut self.lights {
            l.native = None;
        }
    }

    /// The extra values of a node, created on first use.
    pub fn node_extra_mut(&mut self, node: usize) -> &mut RawNodeExtra {
        if self.node_extras.len() <= node {
            self.node_extras.resize(node + 1, RawNodeExtra::default());
        }
        &mut self.node_extras[node]
    }

    /// Adds an embedded image and returns the texture uri that names it.
    pub fn add_image(&mut self, name: impl Into<String>, bytes: Vec<u8>) -> String {
        self.images.push(RawImage { name: name.into(), bytes });
        format!("{EMBEDDED_PREFIX}{}", self.images.len() - 1)
    }

    /// Bytes of an embedded image by texture uri.
    pub fn image_of(&self, uri: &str) -> Option<&RawImage> {
        uri.strip_prefix(EMBEDDED_PREFIX).and_then(|i| i.parse::<usize>().ok()).and_then(|i| self.images.get(i))
    }

    /// Total triangles over meshes that carry their own data.
    pub fn triangle_count(&self) -> usize {
        self.meshes.iter().map(|m| m.triangle_count()).sum()
    }

    /// World transform of a node (product of its ancestors' local transforms).
    pub fn world_matrix(&self, node: usize) -> Mat4 {
        let mut m = Mat4::IDENTITY;
        let mut cur = Some(node);
        let mut guard = 0;
        while let Some(i) = cur {
            let Some(n) = self.nodes.get(i) else { break };
            m = n.transform * m;
            cur = n.parent.filter(|&p| p < i);
            guard += 1;
            if guard > self.nodes.len() {
                break;
            }
        }
        m
    }

    /// Adds one root node per mesh not referenced by any node.
    pub fn add_nodes_for_loose_meshes(&mut self) {
        let mut used = vec![false; self.meshes.len()];
        for n in &self.nodes {
            for &m in &n.meshes {
                if let Some(u) = used.get_mut(m) {
                    *u = true;
                }
            }
        }
        for (i, u) in used.into_iter().enumerate() {
            if !u {
                let name = self.meshes[i].name.clone();
                self.nodes.push(RawNode::new(name, None, vec![i]));
            }
        }
    }
}
