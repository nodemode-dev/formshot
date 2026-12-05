//! The export scene: what every model writer reads. fsh-commands builds it from the document (world units are metres,
//! Y is up, colours are linear sRGB, matrices are column major), so a writer never reads the document itself.

use std::collections::BTreeMap;

/// A document prepared for export.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ExportScene {
    /// Document name.
    pub name: String,
    /// Program and version, for the file's generator field.
    pub generator: String,
    /// Author or copyright line from the preferences; empty when not set.
    pub copyright: String,
    /// Nodes in parent-before-child order; a node's parent always has a smaller index.
    pub nodes: Vec<ExportNode>,
    /// Shared geometry; several nodes may use one mesh.
    pub meshes: Vec<ExportMesh>,
    /// Materials, each a metallic-roughness surface with its extensions.
    pub materials: Vec<ExportMaterial>,
    /// Pictures the materials' maps point at.
    pub images: Vec<ExportImage>,
    /// Cameras the nodes point at.
    pub cameras: Vec<ExportCamera>,
    /// Lights the nodes point at.
    pub lights: Vec<ExportLight>,
    /// Material variant names, indexed by [`ExportNode::variants`].
    pub variants: Vec<String>,
    /// Index of the camera the document views through, if any.
    pub active_camera: Option<usize>,
    /// Things the builder could not carry over, as sentences.
    pub warnings: Vec<String>,
}

/// One node: a group, a part, a camera or a light.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ExportNode {
    /// Display name (not unique; writers make their own unique names).
    pub name: String,
    /// Stable id of the source node in the document, for metadata and round trips.
    pub source_id: u64,
    /// Parent node index.
    pub parent: Option<usize>,
    /// Child node indices in document order.
    pub children: Vec<usize>,
    /// Transform relative to the parent, column major.
    pub local: [f32; 16],
    /// Transform to the world, column major.
    pub world: [f32; 16],
    /// Mesh this node draws.
    pub mesh: Option<usize>,
    /// Material the node's mesh wears; `None` draws a default grey.
    pub material: Option<usize>,
    /// Material per variant, as (variant index, material index); empty when variants are not exported.
    pub variants: Vec<(usize, usize)>,
    /// Camera at this node.
    pub camera: Option<usize>,
    /// Light at this node.
    pub light: Option<usize>,
    /// False for hidden nodes the builder kept (writers may drop them or write them hidden).
    pub visible: bool,
    /// Free text metadata (CAD attributes and the like).
    pub metadata: BTreeMap<String, String>,
}

/// Triangle geometry. Every per-vertex array is empty or as long as `positions`.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct ExportMesh {
    /// Display name.
    pub name: String,
    /// Positions in metres.
    pub positions: Vec<[f32; 3]>,
    /// Unit normals; empty when the mesh has none (writers then write flat or computed ones).
    pub normals: Vec<[f32; 3]>,
    /// UV sets; the first is the one materials use unless a map names another.
    pub uvs: Vec<Vec<[f32; 2]>>,
    /// Tangents with handedness in w; empty when none.
    pub tangents: Vec<[f32; 4]>,
    /// Linear RGBA vertex colours; empty when none.
    pub colours: Vec<[f32; 4]>,
    /// Three indices per triangle.
    pub indices: Vec<u32>,
}

/// How a picture's texels wrap outside 0 to 1.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum ExportWrap {
    /// Repeat.
    #[default]
    Repeat,
    /// Clamp to the edge.
    Clamp,
    /// Mirrored repeat.
    Mirror,
}

/// A map: a picture read through a UV set and a transform (applied as the glTF texture transform does).
#[derive(Clone, Debug, PartialEq)]
pub struct ExportMap {
    /// Index into [`ExportScene::images`].
    pub image: usize,
    /// UV set index.
    pub uv_set: usize,
    /// UV offset.
    pub offset: [f32; 2],
    /// UV scale.
    pub scale: [f32; 2],
    /// UV rotation in radians, counterclockwise.
    pub rotation: f32,
    /// Horizontal wrap.
    pub wrap_s: ExportWrap,
    /// Vertical wrap.
    pub wrap_t: ExportWrap,
    /// Nearest-texel filtering instead of linear with mipmaps.
    pub nearest: bool,
}

impl ExportMap {
    /// A map of an image through UV set 0 with no transform.
    pub fn of(image: usize) -> Self {
        Self { image, uv_set: 0, offset: [0.0; 2], scale: [1.0; 2], rotation: 0.0, wrap_s: ExportWrap::Repeat, wrap_t: ExportWrap::Repeat, nearest: false }
    }

    /// True when the transform is the identity.
    pub fn untransformed(&self) -> bool {
        self.offset == [0.0; 2] && self.scale == [1.0; 2] && self.rotation == 0.0
    }
}

/// How alpha is used.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum ExportAlpha {
    /// Alpha is ignored.
    #[default]
    Opaque,
    /// Texels below the cutoff are not drawn.
    Mask(f32),
    /// Alpha blends.
    Blend,
}

/// Why a material needs baking before a writer can carry it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum BakeReason {
    /// A node graph drives inputs.
    Graph,
    /// Image labels are projected onto it.
    Labels,
    /// A map uses a projection other than UV (triplanar, box, planar, cylindrical, spherical).
    Projection,
    /// A map uses channel, range, invert, multiply or strength settings a writer cannot express.
    MapSettings,
}

/// A metallic-roughness material with the glTF extension parameters. Colours are linear sRGB. A map multiplies the
/// matching constant, as in glTF.
#[derive(Clone, Debug, PartialEq)]
pub struct ExportMaterial {
    /// Display name.
    pub name: String,
    /// Stable key of the source material, for round trips.
    pub source_key: u64,
    /// Base colour and alpha (alpha is the opacity).
    pub base_colour: [f32; 4],
    /// Base colour map (RGB in sRGB, A linear).
    pub base_colour_map: Option<ExportMap>,
    /// Metalness.
    pub metallic: f32,
    /// Roughness.
    pub roughness: f32,
    /// Roughness in G and metalness in B (linear).
    pub metallic_roughness_map: Option<ExportMap>,
    /// Ambient occlusion in R (linear).
    pub occlusion_map: Option<ExportMap>,
    /// Occlusion strength.
    pub occlusion_strength: f32,
    /// Tangent space normal map (linear, OpenGL convention: +Y up).
    pub normal_map: Option<ExportMap>,
    /// Normal map scale.
    pub normal_scale: f32,
    /// Emissive colour, each channel at most 1.
    pub emissive: [f32; 3],
    /// Multiplier on `emissive` (KHR_materials_emissive_strength); emitted luminance is emissive times this times
    /// [`crate::EMISSIVE_NITS_PER_UNIT`].
    pub emissive_strength: f32,
    /// Emissive map (sRGB).
    pub emissive_map: Option<ExportMap>,
    /// Alpha use.
    pub alpha: ExportAlpha,
    /// Both sides drawn (thin-walled surfaces).
    pub double_sided: bool,
    /// Index of refraction.
    pub ior: f32,
    /// Specular weight (KHR_materials_specular factor).
    pub specular: f32,
    /// Specular tint.
    pub specular_colour: [f32; 3],
    /// Specular weight map in A (linear).
    pub specular_map: Option<ExportMap>,
    /// Specular colour map (sRGB).
    pub specular_colour_map: Option<ExportMap>,
    /// Transmission weight.
    pub transmission: f32,
    /// Transmission map in R (linear).
    pub transmission_map: Option<ExportMap>,
    /// Volume thickness in metres; 0 means thin walled.
    pub thickness: f32,
    /// Distance in metres at which light keeps `attenuation_colour`; infinite means no absorption.
    pub attenuation_distance: f32,
    /// Colour light keeps after `attenuation_distance`.
    pub attenuation_colour: [f32; 3],
    /// Dispersion as glTF defines it (20 / Abbe number); 0 for none.
    pub dispersion: f32,
    /// Coat weight.
    pub clearcoat: f32,
    /// Coat roughness.
    pub clearcoat_roughness: f32,
    /// Coat weight map in R.
    pub clearcoat_map: Option<ExportMap>,
    /// Coat roughness map in G.
    pub clearcoat_roughness_map: Option<ExportMap>,
    /// Coat normal map.
    pub clearcoat_normal_map: Option<ExportMap>,
    /// Sheen colour; black means no sheen.
    pub sheen_colour: [f32; 3],
    /// Sheen roughness.
    pub sheen_roughness: f32,
    /// Sheen colour map (sRGB).
    pub sheen_colour_map: Option<ExportMap>,
    /// Sheen roughness map in A.
    pub sheen_roughness_map: Option<ExportMap>,
    /// Thin film weight (KHR_materials_iridescence factor); 0 for none.
    pub iridescence: f32,
    /// Thin film index of refraction.
    pub iridescence_ior: f32,
    /// Thin film thickness in nanometres.
    pub iridescence_thickness: f32,
    /// Anisotropy strength.
    pub anisotropy: f32,
    /// Anisotropy direction in radians.
    pub anisotropy_rotation: f32,
    /// The OpenPBR parameters of the source material by their OpenPBR names (for writers that carry a full OpenPBR
    /// shader, such as USD with MaterialX).
    pub openpbr: BTreeMap<String, ExportValue>,
    /// Set when a writer cannot carry the material as mapped and it should be baked first.
    pub bake: Option<BakeReason>,
    /// The source material as FormShot JSON, so a FormShot reader can restore it exactly; `None` leaves it out.
    pub native: Option<String>,
}

impl Default for ExportMaterial {
    fn default() -> Self {
        Self {
            name: "Material".into(),
            source_key: 0,
            base_colour: [0.8, 0.8, 0.8, 1.0],
            base_colour_map: None,
            metallic: 0.0,
            roughness: 0.5,
            metallic_roughness_map: None,
            occlusion_map: None,
            occlusion_strength: 1.0,
            normal_map: None,
            normal_scale: 1.0,
            emissive: [0.0; 3],
            emissive_strength: 1.0,
            emissive_map: None,
            alpha: ExportAlpha::Opaque,
            double_sided: false,
            ior: 1.5,
            specular: 1.0,
            specular_colour: [1.0; 3],
            specular_map: None,
            specular_colour_map: None,
            transmission: 0.0,
            transmission_map: None,
            thickness: 0.0,
            attenuation_distance: f32::INFINITY,
            attenuation_colour: [1.0; 3],
            dispersion: 0.0,
            clearcoat: 0.0,
            clearcoat_roughness: 0.0,
            clearcoat_map: None,
            clearcoat_roughness_map: None,
            clearcoat_normal_map: None,
            sheen_colour: [0.0; 3],
            sheen_roughness: 0.0,
            sheen_colour_map: None,
            sheen_roughness_map: None,
            iridescence: 0.0,
            iridescence_ior: 1.3,
            iridescence_thickness: 400.0,
            anisotropy: 0.0,
            anisotropy_rotation: 0.0,
            openpbr: BTreeMap::new(),
            bake: None,
            native: None,
        }
    }
}

/// An OpenPBR parameter value.
#[derive(Clone, Debug, PartialEq)]
pub enum ExportValue {
    /// A number.
    Float(f32),
    /// A linear sRGB colour or a vector.
    Colour([f32; 3]),
    /// A switch.
    Bool(bool),
}

/// An encoded picture.
#[derive(Clone, Debug, PartialEq)]
pub struct ExportImage {
    /// File name to use inside a package, with its extension (unique within the scene).
    pub name: String,
    /// `image/png` or `image/jpeg`.
    pub mime: String,
    /// The encoded file.
    pub bytes: Vec<u8>,
    /// Pixel size.
    pub width: u32,
    /// Pixel size.
    pub height: u32,
}

/// A camera.
#[derive(Clone, Debug, PartialEq)]
pub struct ExportCamera {
    /// Display name.
    pub name: String,
    /// True for an orthographic camera.
    pub orthographic: bool,
    /// Vertical field of view in radians (perspective).
    pub yfov: f32,
    /// Half the vertical view height in metres (orthographic).
    pub ymag: f32,
    /// Width over height of the render.
    pub aspect: f32,
    /// Near clip in metres.
    pub znear: f32,
    /// Far clip in metres.
    pub zfar: f32,
    /// Focal length in millimetres.
    pub focal_length_mm: f32,
    /// Sensor height in millimetres.
    pub sensor_height_mm: f32,
    /// Focus distance in metres; 0 when depth of field is off.
    pub focus_distance: f32,
    /// Aperture f-number; 0 when depth of field is off.
    pub f_stop: f32,
}

/// Light kinds.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum ExportLightKind {
    /// Point light.
    Point,
    /// Spot light with inner and outer cone half angles in radians.
    Spot { inner: f32, outer: f32 },
    /// Directional light (the sun).
    Directional,
    /// Rectangle in the node's XY plane, facing -Z, with its width and height in metres.
    Rect { width: f32, height: f32 },
    /// Disc in the node's XY plane, facing -Z, with its radius in metres.
    Disc { radius: f32 },
}

/// A light, in the node's space: lights shine along the node's -Z.
#[derive(Clone, Debug, PartialEq)]
pub struct ExportLight {
    /// Display name.
    pub name: String,
    /// Kind and shape.
    pub kind: ExportLightKind,
    /// Linear sRGB colour.
    pub colour: [f32; 3],
    /// Candela for point and spot lights, lux for directional lights, nits for area lights.
    pub intensity: f32,
    /// Range in metres; infinite when none.
    pub range: f32,
    /// The light as FormShot JSON, written by GLB with `native` so FormShot restores shape, size and unit exactly.
    pub native: Option<String>,
}
