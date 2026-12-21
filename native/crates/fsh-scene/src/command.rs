use crate::animation::rigs::commands::{
    apply_plan, AnimAddRig, AnimCameraPath, AnimOrbit, AnimRigRef, AnimSetRig, AnimTurntable,
};
use crate::animation::commands::{AnimClear, AnimKey, AnimKeyRef, AnimMoveKey, AnimSet, AnimSetKey, AnimSetTrack, AnimTrackRef};
use crate::compile::{compile_material, TextureTable};
use crate::cutaway::{CutawaySetEnabled, CutawaySetTargets};
use crate::document::Document;
use crate::error::{non_negative, Result, SceneError};
use crate::graph::MaterialGraph;
use crate::labels::{check_label_fields, Label, MaterialLabelAdd, MaterialLabelMove, MaterialLabelRef, MaterialLabelSet};
use crate::lighting::commands::{
    check_light_refs, forget_texture, EnvironmentAddPin, EnvironmentPinRef, EnvironmentSetImage, EnvironmentSetPin, LightSetIes, LightSetLinks,
};
use crate::lighting::studio::StudioApply;
use crate::lighting::studio_lights::StudioLightAdd;
use crate::material::{Material, SurfaceParams, TextureRef, TextureRole};
use crate::slots::{MapProjection, MaterialInput, TextureSlot};
use crate::types::material_type;
use crate::mesh::Mesh;
use crate::node::{Cutaway, Light, Node, NodeKind, RayVisibility, Trs};
use crate::primitives::Primitive;
use crate::ser;
use crate::settings::{Camera, DocumentInfo, Environment, Ground, ImageStyle, RenderSettings};
use crate::shots::commands::{ShotAdd, ShotApply, ShotDuplicate, ShotMove, ShotRef, ShotSet, ShotUpdate};
use crate::tx::Tx;
use crate::variants::commands::{
    ModelSetAdd, ModelSetChange, ModelSetMove, ModelSetRef, VariantAdd, VariantAddSet, VariantCapture, VariantChange, VariantMove, VariantRef, VariantSelect, VariantSetRef,
    VariantSetSet,
};
use crate::variants::VariantChoice;
use fsh_core::{LengthUnit, MaterialKey, MeshKey, NodeId, Rgb, TextureKey, Transform, Vec3};
use serde::de::DeserializeOwned;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;

mod hooks;

/// How much of the render a change invalidates.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ChangeLevel {
    /// Overlay or bookkeeping only.
    #[default]
    None,
    /// Re-develop the existing buffer (exposure, tone map), no new samples.
    Display,
    /// Reset the pixels covered by the affected instances.
    Region,
    /// Discard accumulation.
    Full,
}

/// Commands with the same merge key merge into one history entry until an interaction barrier.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct MergeKey {
    /// Command name.
    pub command: &'static str,
    /// Target id, key or index (0 for document-wide blocks).
    pub target: u64,
}

pub(crate) struct Applied {
    pub(crate) level: ChangeLevel,
    pub(crate) created: Vec<u64>,
}

impl Applied {
    fn at(level: ChangeLevel) -> Self {
        Self { level, created: Vec::new() }
    }
}

/// `scene.add_group` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AddGroup {
    /// Id for the new node; allocated when absent.
    #[serde(default, with = "ser::key_opt")]
    pub id: Option<NodeId>,
    /// Name.
    #[serde(default)]
    pub name: String,
    /// Parent; a root when absent.
    #[serde(default, with = "ser::key_opt")]
    pub parent: Option<NodeId>,
    /// Position among the siblings; last when absent.
    #[serde(default)]
    pub index: Option<usize>,
    /// Local transform.
    #[serde(default)]
    pub transform: Trs,
}

/// `scene.add_part` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AddPart {
    /// Id for the new node; allocated when absent.
    #[serde(default, with = "ser::key_opt")]
    pub id: Option<NodeId>,
    /// Name.
    #[serde(default)]
    pub name: String,
    /// Parent; a root when absent.
    #[serde(default, with = "ser::key_opt")]
    pub parent: Option<NodeId>,
    /// Position among the siblings.
    #[serde(default)]
    pub index: Option<usize>,
    /// Local transform.
    #[serde(default)]
    pub transform: Trs,
    /// Shared mesh.
    #[serde(with = "ser::key")]
    pub mesh: MeshKey,
    /// Material.
    #[serde(default, with = "ser::key_opt")]
    pub material: Option<MaterialKey>,
}

/// `scene.add_primitive` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AddPrimitive {
    /// Id for the new part.
    #[serde(default, with = "ser::key_opt")]
    pub id: Option<NodeId>,
    /// Key for the new mesh.
    #[serde(default, with = "ser::key_opt")]
    pub mesh_key: Option<MeshKey>,
    /// Name; the shape name when empty.
    #[serde(default)]
    pub name: String,
    /// Parent.
    #[serde(default, with = "ser::key_opt")]
    pub parent: Option<NodeId>,
    /// Position among the siblings.
    #[serde(default)]
    pub index: Option<usize>,
    /// Local transform.
    #[serde(default)]
    pub transform: Trs,
    /// Shape.
    pub primitive: Primitive,
    /// Material.
    #[serde(default, with = "ser::key_opt")]
    pub material: Option<MaterialKey>,
}

/// `scene.add_light` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AddLight {
    /// Id for the new node.
    #[serde(default, with = "ser::key_opt")]
    pub id: Option<NodeId>,
    /// Name.
    #[serde(default)]
    pub name: String,
    /// Parent.
    #[serde(default, with = "ser::key_opt")]
    pub parent: Option<NodeId>,
    /// Position among the siblings.
    #[serde(default)]
    pub index: Option<usize>,
    /// Placement; the light emits along local -Z.
    #[serde(default)]
    pub transform: Trs,
    /// Light settings.
    #[serde(default)]
    pub light: Light,
}

/// `scene.add_cutaway` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct AddCutaway {
    /// Id for the new node.
    #[serde(default, with = "ser::key_opt")]
    pub id: Option<NodeId>,
    /// Name.
    #[serde(default)]
    pub name: String,
    /// Parent.
    #[serde(default, with = "ser::key_opt")]
    pub parent: Option<NodeId>,
    /// Position among the siblings.
    #[serde(default)]
    pub index: Option<usize>,
    /// Placement of the volume.
    #[serde(default)]
    pub transform: Trs,
    /// Cutaway settings.
    #[serde(default)]
    pub cutaway: Cutaway,
}

/// Arguments naming a list of nodes.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct NodeList {
    /// Nodes.
    #[serde(with = "ser::key_vec")]
    pub ids: Vec<NodeId>,
}

/// `scene.rename` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Rename {
    /// Node.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// New name.
    pub name: String,
}

/// `scene.set_transform` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetTransform {
    /// Node.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// New local transform.
    pub transform: Trs,
}

/// `scene.set_visible` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetVisible {
    /// Nodes.
    #[serde(with = "ser::key_vec")]
    pub ids: Vec<NodeId>,
    /// Visibility.
    pub visible: bool,
}

/// `scene.set_locked` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetLocked {
    /// Nodes.
    #[serde(with = "ser::key_vec")]
    pub ids: Vec<NodeId>,
    /// Lock.
    pub locked: bool,
}

/// `scene.set_ray_visibility` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetRays {
    /// Nodes.
    #[serde(with = "ser::key_vec")]
    pub ids: Vec<NodeId>,
    /// Flags.
    pub rays: RayVisibility,
}

/// `scene.set_part_colour` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetPartColour {
    /// Nodes.
    #[serde(with = "ser::key_vec")]
    pub ids: Vec<NodeId>,
    /// Colour, or null to clear.
    #[serde(default, with = "ser::rgb_opt")]
    pub colour: Option<Rgb>,
}

/// `scene.set_metadata` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetMetadata {
    /// Node.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// Field name.
    pub key: String,
    /// Value, or null to delete the field.
    #[serde(default)]
    pub value: Option<String>,
}

/// `scene.set_pivot` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetPivot {
    /// Node.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// Local pivot, or null to clear.
    #[serde(default, with = "ser::vec3_opt")]
    pub pivot: Option<Vec3>,
}

/// `scene.set_part_mesh` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct SetPartMesh {
    /// Part.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// Mesh the part shows from now on.
    #[serde(with = "ser::key")]
    pub mesh: MeshKey,
    /// Remove the part's previous mesh when no other part uses it any more.
    #[serde(default = "yes")]
    pub remove_unused: bool,
}

/// Arguments that patch one node's block (light or cutaway).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PatchNode {
    /// Node.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// Partial object merged onto the current values (stored in history as the full result).
    pub values: Value,
}

/// `scene.reparent` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Reparent {
    /// Nodes to move.
    #[serde(with = "ser::key_vec")]
    pub ids: Vec<NodeId>,
    /// New parent; root level when absent.
    #[serde(default, with = "ser::key_opt")]
    pub parent: Option<NodeId>,
    /// Position among the new siblings; last when absent.
    #[serde(default)]
    pub index: Option<usize>,
    /// Keep the world placement (default true).
    #[serde(default = "yes")]
    pub keep_world: bool,
}

/// `scene.duplicate` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Duplicate {
    /// Nodes to copy (with their descendants).
    #[serde(with = "ser::key_vec")]
    pub ids: Vec<NodeId>,
    /// Ids of the copies in pre-order; filled when the command first runs.
    #[serde(default, with = "ser::key_vec")]
    pub new_ids: Vec<NodeId>,
}

/// A mesh carried by an import.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ImportMesh {
    /// Key within the payload (rewritten to a fresh document key when the import first runs).
    #[serde(with = "ser::key")]
    pub key: MeshKey,
    /// Mesh data.
    pub mesh: Arc<Mesh>,
}

/// A material carried by an import.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ImportMaterial {
    /// Key within the payload.
    #[serde(with = "ser::key")]
    pub key: MaterialKey,
    /// Material.
    pub material: Material,
}

/// A texture carried by an import.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ImportTexture {
    /// Key within the payload.
    #[serde(with = "ser::key")]
    pub key: TextureKey,
    /// Texture reference.
    pub texture: TextureRef,
}

/// A node carried by an import; `node.parent` names an earlier payload node or is null, `node.children` is ignored.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ImportNode {
    /// Id within the payload.
    #[serde(with = "ser::key")]
    pub id: NodeId,
    /// Node; part references may name payload keys or existing document keys.
    pub node: Node,
}

/// Everything an import adds, nodes in parent-first order.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct ImportPayload {
    /// Meshes.
    pub meshes: Vec<ImportMesh>,
    /// Materials.
    pub materials: Vec<ImportMaterial>,
    /// Textures.
    pub textures: Vec<ImportTexture>,
    /// Nodes, parents before children.
    pub nodes: Vec<ImportNode>,
}

/// `scene.import` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Import {
    /// Where the imported roots go; root level when absent.
    #[serde(default, with = "ser::key_opt")]
    pub parent: Option<NodeId>,
    /// What to add.
    #[serde(default)]
    pub payload: ImportPayload,
}

/// `mesh.add` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeshAdd {
    /// Key; allocated when absent.
    #[serde(default, with = "ser::key_opt")]
    pub key: Option<MeshKey>,
    /// Mesh data.
    pub mesh: Arc<Mesh>,
}

/// Arguments naming one mesh.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MeshRef {
    /// Mesh.
    #[serde(with = "ser::key")]
    pub key: MeshKey,
}

/// `material.create` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialCreate {
    /// Key; allocated when absent.
    #[serde(default, with = "ser::key_opt")]
    pub key: Option<MaterialKey>,
    /// Material.
    #[serde(default)]
    pub material: Box<Material>,
    /// Start from this material type's preset instead of `material` (dropped once resolved).
    #[serde(default, rename = "type", skip_serializing_if = "Option::is_none")]
    pub type_id: Option<String>,
    /// Name for the new material (dropped once resolved).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub name: Option<String>,
}

/// `material.set_slot` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialSetSlot {
    /// Material.
    #[serde(alias = "material", with = "ser::key")]
    pub key: MaterialKey,
    /// Input the slot drives.
    pub input: MaterialInput,
    /// Partial `TextureSlot` merged onto the current slot (stored in history as the full slot).
    #[serde(default)]
    pub slot: Value,
    /// Image file to add as a new texture in the same step.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub path: Option<String>,
    /// Colour-space hint for the new texture.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub colour_space: Option<String>,
    /// Key of the new texture; allocated when `path` is given.
    #[serde(default, with = "ser::key_opt", skip_serializing_if = "Option::is_none")]
    pub texture_key: Option<TextureKey>,
}

/// `material.clear_slot` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialClearSlot {
    /// Material.
    #[serde(alias = "material", with = "ser::key")]
    pub key: MaterialKey,
    /// Input whose slot goes.
    pub input: MaterialInput,
}

/// `material.set_graph` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialSetGraph {
    /// Material.
    #[serde(alias = "material", with = "ser::key")]
    pub key: MaterialKey,
    /// The whole graph, or null to remove it.
    #[serde(default)]
    pub graph: Option<Box<MaterialGraph>>,
    /// Merge into the previous `material.set_graph` of this material until a barrier (value drags).
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    pub merge: bool,
}

/// `material.set_params` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialSetParams {
    /// Material.
    #[serde(with = "ser::key")]
    pub key: MaterialKey,
    /// Partial `SurfaceParams` object merged onto the current ones.
    pub values: Value,
}

/// `material.set_type` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialSetType {
    /// Material.
    #[serde(alias = "material", with = "ser::key")]
    pub key: MaterialKey,
    /// Catalogue type id.
    #[serde(alias = "type")]
    pub type_id: String,
    /// Keep parameters and graph (true) or reset them to the type's preset (false).
    #[serde(default = "yes")]
    pub keep: bool,
    /// The material after a reset, filled when resolved.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub preset: Option<Box<Material>>,
}

/// `material.assign` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialAssign {
    /// Nodes; every part in their subtrees is assigned.
    #[serde(with = "ser::key_vec")]
    pub ids: Vec<NodeId>,
    /// Material, or null for the default material.
    #[serde(default, with = "ser::key_opt")]
    pub material: Option<MaterialKey>,
}

/// `material.rename` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialRename {
    /// Material.
    #[serde(with = "ser::key")]
    pub key: MaterialKey,
    /// New name.
    pub name: String,
}

/// Arguments naming one material.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct MaterialRef {
    /// Material.
    #[serde(with = "ser::key")]
    pub key: MaterialKey,
}

/// `texture.add` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TextureAdd {
    /// Key; allocated when absent.
    #[serde(default, with = "ser::key_opt")]
    pub key: Option<TextureKey>,
    /// Texture reference.
    pub texture: TextureRef,
    /// Material that should use it.
    #[serde(default, with = "ser::key_opt")]
    pub material: Option<MaterialKey>,
}

/// Arguments naming one texture.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TextureRefArgs {
    /// Texture.
    #[serde(with = "ser::key")]
    pub key: TextureKey,
}

/// `camera.add` arguments.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CameraAdd {
    /// Camera.
    #[serde(default)]
    pub camera: Camera,
    /// Position in the list; last when absent.
    #[serde(default)]
    pub index: Option<usize>,
    /// Make it the active camera.
    #[serde(default)]
    pub activate: bool,
}

/// `camera.set` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CameraSet {
    /// Camera index.
    pub index: usize,
    /// Partial `Camera` object merged onto the current one.
    pub values: Value,
}

/// Arguments naming one camera.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CameraIndex {
    /// Camera index.
    pub index: usize,
}

/// `camera.duplicate` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CameraDuplicate {
    /// Camera to copy.
    pub index: usize,
    /// Name of the copy; the original's name with " copy" when absent.
    #[serde(default)]
    pub name: Option<String>,
    /// Make the copy the active camera.
    #[serde(default)]
    pub activate: bool,
}

/// `camera.rename` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct CameraRename {
    /// Camera index.
    pub index: usize,
    /// New name.
    pub name: String,
}

/// Arguments that patch a document-wide block.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PatchBlock {
    /// Partial object merged onto the current values (stored in history as the full result).
    pub values: Value,
}

/// `image.set` arguments: the image style fields to change, at the top level (stored in history as the full style).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(transparent)]
pub struct ImageSet {
    /// Partial image style.
    pub values: Value,
}

/// `units.set_display` arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct UnitsSetDisplay {
    /// Unit: mm, cm, m, in, ft or unspecified.
    #[serde(with = "ser::unit")]
    pub unit: LengthUnit,
}

fn yes() -> bool {
    true
}

macro_rules! commands {
    ($( $variant:ident($args:ty) = $name:literal, $level:ident, $desc:literal; )*) => {
        /// Every document edit, as a closed enum with stable dotted names (`{"name": ..., "args": {...}}`).
        #[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
        #[serde(tag = "name", content = "args")]
        pub enum Command {
            $(
                #[doc = $desc]
                #[serde(rename = $name)]
                $variant($args),
            )*
        }

        impl Command {
            /// Every command name in catalogue order.
            pub const NAMES: &'static [&'static str] = &[$($name),*];

            /// Stable dotted name.
            pub fn name(&self) -> &'static str {
                match self {
                    $( Command::$variant(_) => $name, )*
                }
            }
        }

        pub(crate) const TABLE: &[(&str, ChangeLevel, &str)] = &[
            $( ($name, ChangeLevel::$level, $desc), )*
        ];
    };
}

commands! {
    AddGroup(AddGroup) = "scene.add_group", None, "Add an empty group node.";
    AddPart(AddPart) = "scene.add_part", Full, "Add a part that shows an existing mesh, optionally with a material.";
    AddPrimitive(AddPrimitive) = "scene.add_primitive", Full, "Add a part with a new primitive mesh (plane, cube, sphere or cylinder).";
    AddLight(AddLight) = "scene.add_light", Full, "Add a light node (area rectangle, area disc, point, spot or sun).";
    AddCutaway(AddCutaway) = "scene.add_cutaway", Full, "Add a cutaway volume (plane, box, sphere or cylinder) that clips parts.";
    Remove(NodeList) = "scene.remove", Full, "Remove nodes with everything under them; cutaways, variants, model sets, shots, rigs, tracks, measurements and configurator actions stop naming them in the same undo step.";
    Rename(Rename) = "scene.rename", None, "Rename a node.";
    SetTransform(SetTransform) = "scene.set_transform", Full, "Set a node's local translation, rotation and scale.";
    SetVisible(SetVisible) = "scene.set_visible", Full, "Show or hide nodes; hidden groups hide their children and hidden lights are off.";
    SetLocked(SetLocked) = "scene.set_locked", None, "Lock or unlock nodes; locked nodes and their children refuse edits.";
    SetRayVisibility(SetRays) = "scene.set_ray_visibility", Full, "Set which ray types (camera, diffuse, glossy, transmission, shadow) see nodes.";
    SetPartColour(SetPartColour) = "scene.set_part_colour", Region, "Set or clear the per-part colour that materials may read.";
    SetMetadata(SetMetadata) = "scene.set_metadata", None, "Set or delete one metadata field on a node.";
    SetPivot(SetPivot) = "scene.set_pivot", None, "Set or clear a node's gizmo pivot (local space).";
    SetPartMesh(SetPartMesh) = "scene.set_part_mesh", Full, "Make a part show another existing mesh in place, keeping its id, name, material, transform and metadata; its old mesh is removed when nothing else uses it.";
    SetLight(PatchNode) = "scene.set_light", Region, "Change a light node's settings; give only the fields to change.";
    SetCutaway(PatchNode) = "scene.set_cutaway", Full, "Change a cutaway node's settings; give only the fields to change.";
    CutawaySetEnabled(CutawaySetEnabled) = "cutaway.set_enabled", Full, "Turn cutaways on or off.";
    CutawaySetTargets(CutawaySetTargets) = "cutaway.set_targets", Full, "Set, add to, remove from or clear the nodes cutaways cut (an empty list cuts every part); a group stands for its descendants.";
    Reparent(Reparent) = "scene.reparent", Full, "Move nodes under another parent (or to the root), keeping their world placement by default.";
    Duplicate(Duplicate) = "scene.duplicate", Full, "Copy nodes with their children; copies share meshes and materials, and cutaways, variants, model sets, shots and configurator actions treat each copy as its original.";
    Import(Import) = "scene.import", Full, "Add imported meshes, materials, textures and nodes as one step.";
    MeshAdd(MeshAdd) = "mesh.add", None, "Add a mesh to the shared mesh store.";
    MeshRemove(MeshRef) = "mesh.remove", None, "Remove a mesh no part uses.";
    MeshReplace(crate::mesh_replace::MeshReplace) = "mesh.replace", Full, "Replace a mesh's data in place under the same key, so every part showing it changes; merge true lets continuous edits of the same mesh merge into one undo step until the next barrier.";
    MaterialCreate(MaterialCreate) = "material.create", None, "Create a material, from a material type's preset when type is given.";
    MaterialSetParams(MaterialSetParams) = "material.set_params", Region, "Change a material's surface parameters; give only the fields to change.";
    MaterialSetType(MaterialSetType) = "material.set_type", Region, "Change a material's type; keep false resets parameters and graph to the type's preset.";
    MaterialSetSlot(MaterialSetSlot) = "material.set_slot", Region, "Drive a material input with an image texture (an existing texture or a new path); give only the slot fields to change.";
    MaterialClearSlot(MaterialClearSlot) = "material.clear_slot", Region, "Remove the texture slot of a material input; the constant applies again.";
    MaterialSetGraph(MaterialSetGraph) = "material.set_graph", Region, "Replace a material's node graph, or remove it with null.";
    MaterialLabelAdd(MaterialLabelAdd) = "material.label_add", Region, "Add a label (an image projected onto the parts wearing the material), optionally adding its image file in the same step; answers the new label id.";
    MaterialLabelSet(MaterialLabelSet) = "material.label_set", Region, "Change a label; give only the fields to change (path replaces its image with a new texture).";
    MaterialLabelRemove(MaterialLabelRef) = "material.label_remove", Region, "Remove a label from a material.";
    MaterialLabelMove(MaterialLabelMove) = "material.label_move", Region, "Move a label within its material's list; later labels print over earlier ones.";
    MaterialAssign(MaterialAssign) = "material.assign", Region, "Assign a material to every part in the given nodes' subtrees.";
    MaterialRename(MaterialRename) = "material.rename", None, "Rename a material.";
    MaterialRemove(MaterialRef) = "material.remove", Region, "Remove a material; parts wearing it fall back to the default material. Refused while a variant or a configurator choice puts it on parts.";
    TextureAdd(TextureAdd) = "texture.add", None, "Add a texture reference, optionally attaching it to a material.";
    TextureRemove(TextureRefArgs) = "texture.remove", Region, "Remove a texture reference and detach it from materials.";
    CameraAdd(CameraAdd) = "camera.add", Full, "Add a saved camera, optionally making it active.";
    CameraSet(CameraSet) = "camera.set", Full, "Change a saved camera; give only the fields to change.";
    CameraSetActive(CameraIndex) = "camera.set_active", Full, "Choose the camera that renders.";
    CameraRemove(CameraIndex) = "camera.remove", Full, "Remove a saved camera (the last one cannot be removed).";
    CameraDuplicate(CameraDuplicate) = "camera.duplicate", Full, "Copy a saved camera with all its lens settings; the copy goes right after it, optionally made active.";
    CameraRename(CameraRename) = "camera.rename", None, "Rename a saved camera.";
    EnvironmentSet(PatchBlock) = "environment.set", Full, "Change the environment (sky or HDRI, rotation, brightness, background); give only the fields to change.";
    GroundSet(PatchBlock) = "ground.set", Full, "Change the ground (shadow catcher, reflection, roughness, height).";
    LightSetIes(LightSetIes) = "light.set_ies", Full, "Give a point or spot light an IES profile (an existing texture or a new file path), change its multiplier, rotation or intensity source, or clear it.";
    LightSetLinks(LightSetLinks) = "light.set_links", Full, "Set, add to, remove from or clear one link list (include, exclude, shadow_include, shadow_exclude) of lights; a group stands for its descendants.";
    EnvironmentAddPin(EnvironmentAddPin) = "environment.add_pin", Full, "Paint a studio light (a pin) into the environment; give only the fields that differ from the defaults; answers the new pin id.";
    EnvironmentSetPin(EnvironmentSetPin) = "environment.set_pin", Full, "Change an environment pin; give only the fields to change.";
    EnvironmentRemovePin(EnvironmentPinRef) = "environment.remove_pin", Full, "Remove an environment pin.";
    EnvironmentSetImage(EnvironmentSetImage) = "environment.set_image", Full, "Set the backplate or the background image (an existing texture or a new file path) and its placement, or clear it; neither lights the scene.";
    StudioApplyPreset(StudioApply) = "studio.apply_preset", Full, "Apply a studio preset object as one step: fit it to the product's size, optionally centre and stand the product, replace the previous studio's lights group, set environment, ground, cameras, image style and render settings, and apply its first view.";
    StudioAddLight(StudioLightAdd) = "studio.add_light", Full, "Add a studio light around the subject as one step, sized to it and aimed at its centre: a softbox (optionally with a grid), a key disk, a close light, or a flag (a black card hidden from the camera; with block it stands between that light and the subject and cuts only that light).";
    ImageSetStyle(PatchBlock) = "image.set_style", Display, "Change exposure and tone mapping; only re-develops the image.";
    ImageSet(ImageSet) = "image.set", Display, "Change the image style (exposure, white balance, tones, saturation, contrast, bloom, sharpening, chromatic aberration, vignette, display transform); give only the fields to change at the top level; keeps every sample.";
    RenderSetSettings(PatchBlock) = "render.set_settings", Full, "Change resolution, samples, bounces, seed and denoising.";
    UnitsSetDisplay(UnitsSetDisplay) = "units.set_display", None, "Change the unit lengths are shown in; nothing moves.";
    DocumentSetInfo(PatchBlock) = "document.set_info", None, "Change document metadata (name, author, description).";
    AnimAddRig(AnimAddRig) = "anim.add_rig", Full, "Add a rig (turntable, orbit or camera_path): motion made from a few settings; fields left out take their defaults and the animation's range.";
    AnimSetRig(AnimSetRig) = "anim.set_rig", Full, "Change a rig; give only the fields to change (null clears an optional one); its id and kind stay.";
    AnimRemoveRig(AnimRigRef) = "anim.remove_rig", Full, "Remove a rig.";
    AnimTurntable(AnimTurntable) = "anim.turntable", Full, "Turn the product (or one node) about its centre as a seamless loop over the animation's range; frames or seconds set the range to exactly that many frames, the turn spanning one frame more so no frame repeats.";
    AnimOrbit(AnimOrbit) = "anim.orbit", Full, "Circle a camera (the active one by default) around the product at its current distance and height, looking at the product's centre, as a loop over the animation's range.";
    AnimCameraPath(AnimCameraPath) = "anim.camera_path", Full, "Move a camera (the active one by default) along a smooth curve through points at constant speed over the animation's range, looking at a point, a node or the product's centre.";
    ConfigAddOption(crate::configurator::commands::ConfigAddOption) = "config.add_option", None, "Add a configurator option (something the customer chooses, such as colour or trim), optionally with its first choices and a default; the id is option<n> when not given.";
    ConfigSetOption(crate::configurator::commands::ConfigSetOption) = "config.set_option", None, "Rename a configurator option or change its default choice (null clears it).";
    ConfigRemoveOption(crate::configurator::commands::ConfigOptionRef) = "config.remove_option", None, "Remove a configurator option with its choices and every rule that names it; the scene is not changed.";
    ConfigMoveOption(crate::configurator::commands::ConfigMoveOption) = "config.move_option", None, "Move a configurator option to another position in the list.";
    ConfigAddChoice(crate::configurator::commands::ConfigAddChoice) = "config.add_choice", None, "Add a choice to a configurator option with the actions choosing it runs (variant, model_set, shot, show, hide, material); the id is choice<n> when not given.";
    ConfigSetChoice(crate::configurator::commands::ConfigSetChoice) = "config.set_choice", None, "Rename a configurator choice or replace its actions; give only what changes.";
    ConfigRemoveChoice(crate::configurator::commands::ConfigChoiceRef) = "config.remove_choice", None, "Remove a choice from a configurator option; rules it triggers go, and it leaves the choice lists of rules on its option (a rule left with none goes).";
    ConfigMoveChoice(crate::configurator::commands::ConfigMoveChoice) = "config.move_choice", None, "Move a choice to another position in its configurator option.";
    ConfigAddRule(crate::configurator::commands::ConfigAddRule) = "config.add_rule", None, "Add a configurator rule: while option is on choice, target requires one of choices (kind requires) or none of them (kind excludes); the id is rule<n> when not given.";
    ConfigRemoveRule(crate::configurator::commands::ConfigRuleRef) = "config.remove_rule", None, "Remove a configurator rule.";
    ConfigSelect(crate::configurator::commands::ConfigSelect) = "config.select", Full, "Choose one choice of a configurator option and run its actions; options a rule now forbids move to their first allowed choice and run theirs, all as one undo step.";
    ConfigApply(crate::configurator::commands::ConfigApply) = "config.apply", Full, "Set a whole configuration at once (choice per option; options left out keep their choice where the rules allow) and run every option's actions in option order, as one undo step.";
    ShotAdd(ShotAdd) = "shot.add", None, "Save the current view as a named shot: the active camera with its lens, image style, environment and ground, render settings, each light's on, power and colour, every node's visibility and the chosen variants; include picks what applying it restores.";
    ShotUpdate(ShotUpdate) = "shot.update", None, "Recapture a shot from the current document, keeping its id and name; include changes its flags at the same time.";
    ShotSet(ShotSet) = "shot.set", None, "Rename a shot or change its include flags; the captured state is kept.";
    ShotRemove(ShotRef) = "shot.remove", None, "Remove a shot.";
    ShotMove(ShotMove) = "shot.move", None, "Move a shot to another position in the list.";
    ShotDuplicate(ShotDuplicate) = "shot.duplicate", None, "Copy a shot; the copy goes right after it with a new id.";
    ShotApply(ShotApply) = "shot.apply", Full, "Restore the parts of a shot its include flags name, as one undo step; lights and nodes that no longer exist are skipped and listed.";
    VariantAddSet(VariantAddSet) = "variant.add_set", None, "Add a material variant set (such as Colourway) covering parts; a group stands for its descendant parts.";
    VariantSetSet(VariantSetSet) = "variant.set_set", None, "Rename a variant set or change the parts it covers; give only the fields to change.";
    VariantRemoveSet(VariantSetRef) = "variant.remove_set", None, "Remove a variant set with its variants; the parts keep the materials they wear.";
    VariantCapture(VariantCapture) = "variant.capture", None, "Add a variant to a set from the materials its covered parts wear now, and make it the active one.";
    VariantAdd(VariantAdd) = "variant.add", None, "Add a variant to a set: one material for every covered part, or a material per part or group.";
    VariantSet(VariantChange) = "variant.set", None, "Rename a variant or replace its materials; give only the fields to change.";
    VariantRemove(VariantRef) = "variant.remove", None, "Remove a variant from its set; the parts keep the materials they wear.";
    VariantMove(VariantMove) = "variant.move", None, "Move a variant within its set, or the set among the sets when no variant id is given.";
    VariantSelect(VariantSelect) = "variant.select", Region, "Choose a set's variant: its parts put on the variant's materials as one step; missing parts and materials are skipped (variant.diff lists them).";
    ModelSetAdd(ModelSetAdd) = "model_set.add", None, "Add a model set (such as Open lid) listing the nodes it shows; without nodes, the product nodes visible now under the roots.";
    ModelSetSet(ModelSetChange) = "model_set.set", None, "Rename a model set or replace the nodes it shows; give only the fields to change.";
    ModelSetRemove(ModelSetRef) = "model_set.remove", None, "Remove a model set; every node keeps its visibility.";
    ModelSetMove(ModelSetMove) = "model_set.move", None, "Move a model set among the model sets.";
    ModelSetSelect(ModelSetRef) = "model_set.select", Full, "Choose a model set as one step: show its nodes and hide the nodes of the other model sets; nodes in no model set are left alone.";
    VariantApplyChoice(VariantChoice) = "variant.apply_choice", Full, "Apply a stored choice as one step: a variant per set (in the document's set order), then a model set; sets, variants and model sets that no longer exist are skipped.";
    AnimSet(AnimSet) = "anim.set", Full, "Change the animation timeline: frames per second, start and end in seconds; give only the fields to change.";
    AnimKey(AnimKey) = "anim.key", Full, "Key a target (a node's translation, rotation or scale, a camera field, a material parameter, a light field or a node's visibility) at a time; without a value it keys the value the target has at that time. Replaces a key already at that time.";
    AnimSetKey(AnimSetKey) = "anim.set_key", Full, "Change one key's time, value or interpolation (step, linear, smooth, ease); name the track or its target, and the key or its time.";
    AnimRemoveKey(AnimKeyRef) = "anim.remove_key", Full, "Remove one key; a track left without keys is removed.";
    AnimMoveKey(AnimMoveKey) = "anim.move_key", Full, "Move one key to another time; drags of the same key merge into one undo step.";
    AnimRemoveTrack(AnimTrackRef) = "anim.remove_track", Full, "Remove a track with all its keys; the target keeps its stored value.";
    AnimSetTrack(AnimSetTrack) = "anim.set_track", Full, "Set every key of a target's track at once (creating the track), replacing the keys it had: for baked or streamed motion, one command instead of a key at a time.";
    AnimClear(AnimClear) = "anim.clear", Full, "Remove every keyed track; with all true also remove the rigs and reset the timeline, leaving no animation.";
    MeasureAddDistance(crate::measure::MeasureAddDistance) = "measure.add_distance", None, "Add a distance between two points, each pinned to a part in the part's own space (it follows the part) or free in the world; points are given in world space as picked; the id is distance<n> when not given.";
    MeasureAddSize(crate::measure::MeasureAddSize) = "measure.add_size", None, "Add a size box: the width (x), height (y) and depth (z) of the bounds of nodes together, in world axes or the first node's own axes; the id is size<n> when not given.";
    MeasureAddAngle(crate::measure::MeasureAddAngle) = "measure.add_angle", None, "Add an angle at a vertex between the lines to two points, each pinned to a part or free; the id is angle<n> when not given.";
    MeasureSet(crate::measure::MeasureSet) = "measure.set", None, "Change a measurement (name, visibility, label options, points, axis, nodes or frame; give only what changes), or without id the document's label precision.";
    MeasureRemove(crate::measure::MeasureRef) = "measure.remove", None, "Remove a measurement.";
    MeasureClear(crate::measure::MeasureClear) = "measure.clear", None, "Remove every measurement as one undo step.";
}

fn deep_merge(base: &mut Value, patch: &Value) {
    let replace = match (&*base, patch) {
        (Value::Object(b), Value::Object(p)) => {
            ["kind", "mode", "type"].iter().any(|t| matches!((b.get(*t), p.get(*t)), (Some(x), Some(y)) if x != y))
        }
        _ => true,
    };
    if replace {
        *base = patch.clone();
        return;
    }
    if let (Value::Object(b), Value::Object(p)) = (base, patch) {
        for (k, v) in p {
            match b.get_mut(k) {
                Some(bv) => deep_merge(bv, v),
                None => {
                    b.insert(k.clone(), v.clone());
                }
            }
        }
    }
}

pub(crate) fn patched<T: Serialize + DeserializeOwned>(current: &T, patch: &Value) -> Result<T> {
    if !patch.is_object() {
        return Err(SceneError::InvalidArguments("values must be an object".into()));
    }
    let mut base = serde_json::to_value(current).map_err(|e| SceneError::InvalidArguments(e.to_string()))?;
    deep_merge(&mut base, patch);
    serde_json::from_value(base).map_err(|e| SceneError::InvalidArguments(e.to_string()))
}

pub(crate) fn full_value<T: Serialize>(v: &T) -> Result<Value> {
    serde_json::to_value(v).map_err(|e| SceneError::InvalidArguments(e.to_string()))
}

fn camera_value(c: &Camera) -> Result<Value> {
    match c.to_full_json() {
        Value::Null => full_value(c),
        v => Ok(v),
    }
}

pub(crate) fn unresolved() -> SceneError {
    SceneError::InvalidArguments("the command was not resolved before applying".into())
}

pub(crate) fn fresh<K: fsh_core::DocKey>(doc: &mut Document, k: Option<K>) -> Result<K> {
    match k {
        Some(k) => {
            doc.claim(k.raw())?;
            Ok(k)
        }
        None => Ok(doc.alloc_key()),
    }
}

fn top_level(doc: &Document, ids: &[NodeId]) -> Result<Vec<NodeId>> {
    if ids.is_empty() {
        return Err(SceneError::InvalidArguments("ids must not be empty".into()));
    }
    for id in ids {
        doc.get_node(*id)?;
    }
    let set: BTreeSet<NodeId> = ids.iter().copied().collect();
    let mut out: Vec<NodeId> = Vec::new();
    for id in ids {
        if out.contains(id) || doc.ancestors(*id).iter().any(|a| set.contains(a)) {
            continue;
        }
        out.push(*id);
    }
    Ok(out)
}

pub(crate) fn editable(doc: &Document, id: NodeId) -> Result<()> {
    doc.get_node(id)?;
    if doc.is_locked(id) {
        Err(SceneError::Locked(id))
    } else {
        Ok(())
    }
}

fn default_name(name: &str, fallback: &str) -> String {
    if name.trim().is_empty() {
        fallback.to_string()
    } else {
        name.to_string()
    }
}

fn material_level(doc: &Document, key: MaterialKey) -> ChangeLevel {
    if doc.parts_using_material(key).is_empty() {
        ChangeLevel::None
    } else {
        ChangeLevel::Region
    }
}

fn role_of(input: MaterialInput) -> TextureRole {
    match input {
        MaterialInput::BaseColor => TextureRole::BaseColour,
        MaterialInput::SpecularRoughness => TextureRole::Roughness,
        MaterialInput::BaseMetalness => TextureRole::Metalness,
        MaterialInput::Normal => TextureRole::Normal,
        MaterialInput::Bump => TextureRole::Bump,
        MaterialInput::GeometryOpacity => TextureRole::Opacity,
        MaterialInput::EmissionColor => TextureRole::Emission,
        _ => TextureRole::Other,
    }
}

fn check_part_refs(doc: &Document, kind: &NodeKind) -> Result<()> {
    if let NodeKind::Part { mesh, material } = kind {
        if !doc.meshes().contains_key(mesh) {
            return Err(SceneError::UnknownMesh(*mesh));
        }
        if let Some(m) = material {
            if !doc.materials().contains_key(m) {
                return Err(SceneError::UnknownMaterial(*m));
            }
        }
    }
    Ok(())
}

#[allow(clippy::too_many_arguments)]
fn add_node(
    tx: &mut Tx,
    id: Option<NodeId>,
    name: String,
    kind: NodeKind,
    parent: Option<NodeId>,
    index: Option<usize>,
    transform: Trs,
) -> Result<NodeId> {
    let id = id.ok_or_else(unresolved)?;
    if !id.is_some() || tx.doc.node(id).is_some() {
        return Err(SceneError::KeyNotFresh(id.raw()));
    }
    if let Some(p) = parent {
        editable(tx.doc, p)?;
    }
    check_part_refs(tx.doc, &kind)?;
    let mut node = Node::new(name, kind);
    node.transform = transform;
    node.validate()?;
    tx.doc.observe(id.raw());
    tx.put_node(id, node);
    tx.attach(id, parent, index)?;
    Ok(id)
}

fn check_mesh(mesh: &Arc<Mesh>) -> Result<Arc<Mesh>> {
    let mut m = mesh.clone();
    if m.bounds().is_empty() && !m.positions.is_empty() {
        Arc::make_mut(&mut m).validate()?;
    } else {
        validate_shared(&m)?;
    }
    Ok(m)
}

fn validate_shared(m: &Mesh) -> Result<()> {
    let n = m.positions.len();
    let bad_attr = (!m.normals.is_empty() && m.normals.len() != n)
        || (!m.colours.is_empty() && m.colours.len() != n)
        || (!m.tangents.is_empty() && m.tangents.len() != n)
        || m.uvs.iter().any(|s| s.len() != n);
    if bad_attr || !m.indices.len().is_multiple_of(3) || m.indices.iter().any(|&i| i as usize >= n) {
        return Err(SceneError::InvalidMesh(format!("{:?} is inconsistent", m.name)));
    }
    Ok(())
}

impl Command {
    /// Parses a command from its name and JSON arguments (null means no arguments).
    pub fn from_name_args(name: &str, args: Value) -> Result<Command> {
        if !Self::NAMES.contains(&name) {
            return Err(SceneError::UnknownCommand(name.to_string()));
        }
        let args = if args.is_null() { Value::Object(Default::default()) } else { args };
        let mut obj = serde_json::Map::new();
        obj.insert("name".into(), Value::String(name.to_string()));
        obj.insert("args".into(), args);
        serde_json::from_value(Value::Object(obj)).map_err(|e| SceneError::InvalidArguments(format!("{name}: {e}")))
    }

    /// Parses a command from `{"name": ..., "args": {...}}`.
    pub fn from_json(v: &Value) -> Result<Command> {
        let name = v.get("name").and_then(Value::as_str).ok_or_else(|| SceneError::InvalidArguments("missing name".into()))?;
        Self::from_name_args(name, v.get("args").cloned().unwrap_or(Value::Null))
    }

    /// `{"name": ..., "args": {...}}`.
    pub fn to_json(&self) -> Value {
        serde_json::to_value(self).unwrap_or(Value::Null)
    }

    /// Reply fields beyond the numeric keys a command created: the string id of an item it made (shots, variant
    /// sets, variants, model sets, configurator options, choices and rules, rigs), and what `shot.apply` skipped.
    pub fn answer(&self) -> Option<Value> {
        if let Some(v) = crate::shots::commands::answer(self) {
            return Some(v);
        }
        let makes = matches!(
            self.name(),
            "variant.add_set"
                | "variant.add"
                | "variant.capture"
                | "model_set.add"
                | "config.add_option"
                | "config.add_choice"
                | "config.add_rule"
                | "anim.add_rig"
                | "anim.turntable"
                | "anim.orbit"
                | "anim.camera_path"
        ) || crate::measure::commands::MAKES.contains(&self.name());
        if !makes {
            return None;
        }
        let json = self.to_json();
        let args = json.get("args")?;
        let rig = args.get("plan").and_then(|p| p.get("rig")).or_else(|| args.get("rig"));
        let id = args.get("id").or_else(|| rig.and_then(|r| r.get("id"))).filter(|v| v.is_string())?;
        Some(serde_json::json!({ "id": id }))
    }

    /// The level the catalogue lists for this command (the applied level may be lower).
    pub fn catalogue_level(&self) -> ChangeLevel {
        let n = self.name();
        TABLE.iter().find(|(name, _, _)| *name == n).map(|t| t.1).unwrap_or(ChangeLevel::Full)
    }

    /// Merge key for continuous edits, if this command merges.
    pub fn merge_key(&self) -> Option<MergeKey> {
        let k = |target: u64| Some(MergeKey { command: self.name(), target });
        match self {
            Command::SetTransform(a) => k(a.id.raw()),
            Command::SetLight(a) | Command::SetCutaway(a) => k(a.id.raw()),
            Command::SetPivot(a) => k(a.id.raw()),
            Command::MeshReplace(a) if a.merge => k(a.key.raw()),
            Command::MaterialSetParams(a) => k(a.key.raw()),
            Command::MaterialSetSlot(a) if a.path.is_none() => k(a.key.raw() << 5 | a.input as u64),
            Command::MaterialLabelSet(a) if a.path.is_none() => k(a.key.raw() << 24 | (a.id as u64 & 0xff_ffff)),
            Command::MaterialSetGraph(a) if a.merge => k(a.key.raw()),
            Command::CameraSet(a) => k(a.index as u64),
            Command::EnvironmentSet(_) | Command::GroundSet(_) | Command::ImageSetStyle(_) | Command::RenderSetSettings(_) => k(0),
            Command::LightSetIes(a) if a.path.is_none() && !a.clear => k(a.id.raw()),
            Command::EnvironmentSetPin(a) => k(a.id as u64),
            Command::EnvironmentSetImage(a) if a.path.is_none() && !a.clear => k(a.role as u64),
            Command::ImageSet(_) => k(0),
            Command::AnimSetRig(a) => k(crate::animation::rigs::commands::merge_target(&a.id)),
            Command::AnimSet(a) => a.merge_key(),
            Command::AnimKey(a) => a.merge_key(),
            Command::AnimSetKey(a) => a.merge_key(),
            Command::AnimMoveKey(a) => a.merge_key(),
            _ => None,
        }
    }

    /// Fills in new keys and turns partial updates into full values, so redo and journal replay repeat exactly.
    pub fn resolve(&mut self, doc: &mut Document) -> Result<()> {
        match self {
            Command::AddGroup(a) => a.id = Some(fresh(doc, a.id)?),
            Command::AddPart(a) => a.id = Some(fresh(doc, a.id)?),
            Command::AddLight(a) => a.id = Some(fresh(doc, a.id)?),
            Command::AddCutaway(a) => a.id = Some(fresh(doc, a.id)?),
            Command::AddPrimitive(a) => {
                a.id = Some(fresh(doc, a.id)?);
                a.mesh_key = Some(fresh(doc, a.mesh_key)?);
            }
            Command::MeshAdd(a) => {
                Arc::make_mut(&mut a.mesh).validate()?;
                a.key = Some(fresh(doc, a.key)?);
            }
            Command::MaterialCreate(a) => {
                if let Some(id) = a.type_id.take() {
                    let t = material_type(&id).ok_or_else(|| SceneError::value("type", format!("unknown material type \"{id}\"")))?;
                    *a.material = t.material(a.name.as_deref());
                } else if let Some(n) = a.name.as_ref().filter(|n| !n.trim().is_empty()) {
                    a.material.name = n.clone();
                }
                a.name = None;
                a.key = Some(fresh(doc, a.key)?);
            }
            Command::MaterialSetType(a) => {
                a.preset = None;
                if !a.keep {
                    let t = material_type(&a.type_id)
                        .ok_or_else(|| SceneError::value("type", format!("unknown material type \"{}\"", a.type_id)))?;
                    let cur = doc.material(a.key).ok_or(SceneError::UnknownMaterial(a.key))?;
                    let mut m = t.material(Some(&cur.name));
                    m.textures = cur.textures.clone();
                    m.slots = cur.slots.clone();
                    m.labels = cur.labels.clone();
                    a.preset = Some(Box::new(m));
                }
            }
            Command::MaterialSetSlot(a) => {
                let m = doc.material(a.key).ok_or(SceneError::UnknownMaterial(a.key))?;
                let mut cur = m.slots.get(&a.input).cloned().unwrap_or_else(|| TextureSlot::for_input(a.input, TextureKey::NONE));
                if a.path.is_some() {
                    let key = fresh(doc, a.texture_key)?;
                    a.texture_key = Some(key);
                    cur.texture = key;
                } else {
                    a.texture_key = None;
                }
                let texture = cur.texture;
                let mut slot: TextureSlot = if a.slot.is_null() { cur } else { patched(&cur, &a.slot)? };
                if a.path.is_some() {
                    slot.texture = texture;
                }
                a.slot = full_value(&slot)?;
            }
            Command::MaterialLabelAdd(a) => resolve_label_add(doc, a)?,
            Command::MaterialLabelSet(a) => resolve_label_set(doc, a)?,
            Command::TextureAdd(a) => a.key = Some(fresh(doc, a.key)?),
            Command::Duplicate(a) => {
                let tops = top_level(doc, &a.ids)?;
                let count: usize = tops.iter().map(|t| doc.subtree(*t).len()).sum();
                if a.new_ids.is_empty() {
                    a.new_ids = (0..count).map(|_| doc.alloc_key()).collect();
                } else if a.new_ids.len() != count {
                    return Err(SceneError::InvalidArguments(format!(
                        "new_ids has {} entries for {count} copied nodes",
                        a.new_ids.len()
                    )));
                } else {
                    for id in &a.new_ids {
                        doc.claim(id.raw())?;
                    }
                }
            }
            Command::Import(a) => resolve_import(doc, &mut a.payload)?,
            Command::SetLight(a) => {
                let cur = match &doc.get_node(a.id)?.kind {
                    NodeKind::Light { light } => light.clone(),
                    _ => return Err(SceneError::WrongKind { node: a.id, expected: "light" }),
                };
                a.values = full_value(&patched(&cur, &a.values)?)?;
            }
            Command::SetCutaway(a) => {
                let cur = match &doc.get_node(a.id)?.kind {
                    NodeKind::Cutaway { cutaway } => cutaway.clone(),
                    _ => return Err(SceneError::WrongKind { node: a.id, expected: "cutaway" }),
                };
                a.values = full_value(&patched(&cur, &a.values)?)?;
            }
            Command::MaterialSetParams(a) => {
                let cur = doc.material(a.key).ok_or(SceneError::UnknownMaterial(a.key))?.params;
                a.values = full_value(&patched(&cur, &a.values)?)?;
            }
            Command::CameraSet(a) => {
                let cur = doc.cameras().get(a.index).ok_or(SceneError::UnknownCamera(a.index))?.clone();
                let explicit = a.values.get("focus_distance").is_some();
                let mut new: Camera = patched(&cur, &a.values)?;
                if !explicit {
                    new.focus_distance = new.kept_focus(&cur);
                }
                a.values = camera_value(&new)?;
            }
            Command::EnvironmentSet(a) => a.values = full_value(&patched(doc.environment(), &a.values)?)?,
            Command::GroundSet(a) => a.values = full_value(&patched(doc.ground(), &a.values)?)?,
            Command::ImageSetStyle(a) => a.values = full_value(&patched(doc.image_style(), &a.values)?)?,
            Command::ImageSet(a) => {
                let patch = match a.values.as_object() {
                    Some(m) if m.len() == 1 && m.get("values").is_some_and(Value::is_object) => m["values"].clone(),
                    Some(_) => a.values.clone(),
                    None => return Err(SceneError::InvalidArguments("image.set takes an object of image style fields".into())),
                };
                if let Some(bad) = patch.as_object().and_then(|m| m.keys().find(|k| !ImageStyle::FIELDS.contains(&k.as_str()))) {
                    return Err(SceneError::InvalidArguments(format!("image.set: unknown field \"{bad}\" (fields: {})", ImageStyle::FIELDS.join(", "))));
                }
                a.values = full_value(&patched(doc.image_style(), &patch)?)?;
            }
            Command::RenderSetSettings(a) => {
                let new: RenderSettings = patched(doc.render_settings(), &a.values)?;
                a.values = full_value(&new)?;
                a.values["denoising"] = full_value(&new.denoising)?;
            }
            Command::DocumentSetInfo(a) => a.values = full_value(&patched(doc.info(), &a.values)?)?,
            Command::LightSetIes(a) => a.resolve(doc)?,
            Command::EnvironmentAddPin(a) => a.resolve(doc)?,
            Command::EnvironmentSetPin(a) => a.resolve(doc)?,
            Command::EnvironmentSetImage(a) => a.resolve(doc)?,
            Command::StudioApplyPreset(a) => a.resolve(doc)?,
            Command::StudioAddLight(a) => a.resolve(doc)?,
            Command::AnimAddRig(a) => a.resolve(doc)?,
            Command::AnimSetRig(a) => a.resolve(doc)?,
            Command::AnimTurntable(a) => a.resolve(doc)?,
            Command::AnimOrbit(a) => a.resolve(doc)?,
            Command::AnimCameraPath(a) => a.resolve(doc)?,
            Command::ConfigAddOption(a) => a.resolve(doc)?,
            Command::ConfigSetOption(a) => a.resolve(doc)?,
            Command::ConfigAddChoice(a) => a.resolve(doc)?,
            Command::ConfigSetChoice(a) => a.resolve(doc)?,
            Command::ConfigAddRule(a) => a.resolve(doc)?,
            Command::ShotAdd(a) => a.resolve(doc)?,
            Command::ShotUpdate(a) => a.resolve(doc)?,
            Command::ShotSet(a) => a.resolve(doc)?,
            Command::ShotDuplicate(a) => a.resolve(doc)?,
            Command::ShotApply(a) => a.resolve(doc)?,
            Command::VariantAddSet(a) => a.resolve(doc)?,
            Command::VariantCapture(a) => a.resolve(doc)?,
            Command::VariantAdd(a) => a.resolve(doc)?,
            Command::VariantSet(a) => a.resolve(doc)?,
            Command::ModelSetAdd(a) => a.resolve(doc)?,
            Command::AnimSet(a) => a.resolve(doc),
            Command::AnimKey(a) => a.resolve(doc)?,
            Command::AnimSetKey(a) => a.resolve(doc)?,
            Command::AnimRemoveKey(a) => a.resolve(doc)?,
            Command::AnimMoveKey(a) => a.resolve(doc)?,
            Command::AnimRemoveTrack(a) => a.resolve(doc)?,
            Command::AnimSetTrack(a) => a.resolve(doc)?,
            Command::MeasureAddDistance(a) => a.resolve(doc)?,
            Command::MeasureAddSize(a) => a.resolve(doc)?,
            Command::MeasureAddAngle(a) => a.resolve(doc)?,
            Command::MeasureSet(a) => a.resolve(doc)?,
            _ => {}
        }
        Ok(())
    }

    pub(crate) fn apply(&self, tx: &mut Tx) -> Result<Applied> {
        match self {
            Command::AddGroup(a) => {
                let id = add_node(tx, a.id, default_name(&a.name, "Group"), NodeKind::Group, a.parent, a.index, a.transform)?;
                Ok(Applied { level: ChangeLevel::None, created: vec![id.raw()] })
            }
            Command::AddPart(a) => {
                let kind = NodeKind::Part { mesh: a.mesh, material: a.material };
                let id = add_node(tx, a.id, default_name(&a.name, "Part"), kind, a.parent, a.index, a.transform)?;
                Ok(Applied { level: ChangeLevel::Full, created: vec![id.raw()] })
            }
            Command::AddPrimitive(a) => {
                let key = a.mesh_key.ok_or_else(unresolved)?;
                if !key.is_some() || tx.doc.mesh(key).is_some() {
                    return Err(SceneError::KeyNotFresh(key.raw()));
                }
                let mesh = a.primitive.build()?;
                let name = default_name(&a.name, mesh.name.as_str());
                tx.doc.observe(key.raw());
                tx.set_mesh(key, Some(Arc::new(mesh)));
                let kind = NodeKind::Part { mesh: key, material: a.material };
                let id = add_node(tx, a.id, name, kind, a.parent, a.index, a.transform)?;
                Ok(Applied { level: ChangeLevel::Full, created: vec![id.raw(), key.raw()] })
            }
            Command::AddLight(a) => {
                check_light_refs(tx.doc, &a.light)?;
                let kind = NodeKind::Light { light: a.light.clone() };
                let id = add_node(tx, a.id, default_name(&a.name, "Light"), kind, a.parent, a.index, a.transform)?;
                Ok(Applied { level: ChangeLevel::Full, created: vec![id.raw()] })
            }
            Command::AddCutaway(a) => {
                let kind = NodeKind::Cutaway { cutaway: a.cutaway.clone() };
                let id = add_node(tx, a.id, default_name(&a.name, "Cutaway"), kind, a.parent, a.index, a.transform)?;
                Ok(Applied { level: ChangeLevel::Full, created: vec![id.raw()] })
            }
            Command::Remove(a) => {
                let tops = top_level(tx.doc, &a.ids)?;
                for t in &tops {
                    editable(tx.doc, *t)?;
                    if let Some(p) = tx.doc.get_node(*t)?.parent {
                        editable(tx.doc, p)?;
                    }
                }
                let gone = hooks::subtrees(tx.doc, &tops);
                hooks::forget_nodes(tx, &gone)?;
                for t in tops {
                    let sub = tx.doc.subtree(t);
                    tx.detach(t)?;
                    for n in sub {
                        tx.take_node(n);
                    }
                }
                Ok(Applied::at(ChangeLevel::Full))
            }
            Command::Rename(a) => {
                tx.node_mut(a.id)?.name = a.name.clone();
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::SetTransform(a) => {
                editable(tx.doc, a.id)?;
                a.transform.validate()?;
                tx.node_mut(a.id)?.transform = a.transform;
                Ok(Applied::at(ChangeLevel::Full))
            }
            Command::SetVisible(a) => {
                for id in &a.ids {
                    tx.node_mut(*id)?.visible = a.visible;
                }
                Ok(Applied::at(ChangeLevel::Full))
            }
            Command::SetLocked(a) => {
                for id in &a.ids {
                    tx.node_mut(*id)?.locked = a.locked;
                }
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::SetRayVisibility(a) => {
                for id in &a.ids {
                    editable(tx.doc, *id)?;
                    tx.node_mut(*id)?.rays = a.rays;
                }
                Ok(Applied::at(ChangeLevel::Full))
            }
            Command::SetPartColour(a) => {
                if let Some(c) = a.colour {
                    for v in [c.r, c.g, c.b] {
                        non_negative("colour", v)?;
                    }
                }
                for id in &a.ids {
                    editable(tx.doc, *id)?;
                    tx.node_mut(*id)?.colour = a.colour;
                }
                Ok(Applied::at(ChangeLevel::Region))
            }
            Command::SetMetadata(a) => {
                if a.key.trim().is_empty() {
                    return Err(SceneError::value("key", "must not be empty"));
                }
                let n = tx.node_mut(a.id)?;
                match &a.value {
                    Some(v) => n.metadata.insert(a.key.clone(), v.clone()),
                    None => n.metadata.remove(&a.key),
                };
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::SetPivot(a) => {
                editable(tx.doc, a.id)?;
                if a.pivot.is_some_and(|p| !p.is_finite()) {
                    return Err(SceneError::value("pivot", "must be finite"));
                }
                tx.node_mut(a.id)?.pivot = a.pivot;
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::SetPartMesh(a) => {
                editable(tx.doc, a.id)?;
                let NodeKind::Part { mesh: old, material } = tx.doc.get_node(a.id)?.kind else {
                    return Err(SceneError::WrongKind { node: a.id, expected: "part" });
                };
                if tx.doc.mesh(a.mesh).is_none() {
                    return Err(SceneError::UnknownMesh(a.mesh));
                }
                if old == a.mesh {
                    return Ok(Applied::at(ChangeLevel::None));
                }
                tx.node_mut(a.id)?.kind = NodeKind::Part { mesh: a.mesh, material };
                if a.remove_unused && tx.doc.mesh(old).is_some() && tx.doc.parts_using_mesh(old).is_empty() {
                    tx.set_mesh(old, None);
                }
                Ok(Applied::at(ChangeLevel::Full))
            }
            Command::SetLight(a) => {
                editable(tx.doc, a.id)?;
                let n = tx.doc.get_node(a.id)?;
                let NodeKind::Light { .. } = &n.kind else {
                    return Err(SceneError::WrongKind { node: a.id, expected: "light" });
                };
                let new: Light = patched(&Light::default(), &a.values)?;
                new.validate()?;
                check_light_refs(tx.doc, &new)?;
                let level = if tx.doc.is_visible(a.id) { ChangeLevel::Region } else { ChangeLevel::None };
                tx.node_mut(a.id)?.kind = NodeKind::Light { light: new };
                Ok(Applied::at(level))
            }
            Command::SetCutaway(a) => {
                editable(tx.doc, a.id)?;
                let n = tx.doc.get_node(a.id)?;
                let NodeKind::Cutaway { cutaway } = &n.kind else {
                    return Err(SceneError::WrongKind { node: a.id, expected: "cutaway" });
                };
                let new: Cutaway = patched(&Cutaway::default(), &a.values)?;
                new.validate()?;
                let level = crate::cutaway::cutaway_level(tx.doc, a.id, cutaway, &new);
                tx.node_mut(a.id)?.kind = NodeKind::Cutaway { cutaway: new };
                Ok(Applied::at(level))
            }
            Command::Reparent(a) => apply_reparent(tx, a),
            Command::Duplicate(a) => apply_duplicate(tx, a),
            Command::Import(a) => apply_import(tx, a),
            Command::MeshAdd(a) => {
                let key = a.key.ok_or_else(unresolved)?;
                if !key.is_some() || tx.doc.mesh(key).is_some() {
                    return Err(SceneError::KeyNotFresh(key.raw()));
                }
                let m = check_mesh(&a.mesh)?;
                tx.doc.observe(key.raw());
                tx.set_mesh(key, Some(m));
                Ok(Applied { level: ChangeLevel::None, created: vec![key.raw()] })
            }
            Command::MeshRemove(a) => {
                if tx.doc.mesh(a.key).is_none() {
                    return Err(SceneError::UnknownMesh(a.key));
                }
                let users = tx.doc.parts_using_mesh(a.key).len();
                if users > 0 {
                    return Err(SceneError::MeshInUse { mesh: a.key, parts: users });
                }
                tx.set_mesh(a.key, None);
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::MeshReplace(a) => a.apply(tx).map(Applied::at),
            Command::MaterialCreate(a) => {
                let key = a.key.ok_or_else(unresolved)?;
                if !key.is_some() || tx.doc.material(key).is_some() {
                    return Err(SceneError::KeyNotFresh(key.raw()));
                }
                a.material.validate()?;
                a.material.validate_refs(tx.doc.textures())?;
                tx.doc.observe(key.raw());
                tx.set_material(key, Some((*a.material).clone()));
                Ok(Applied { level: ChangeLevel::None, created: vec![key.raw()] })
            }
            Command::MaterialSetParams(a) => {
                tx.doc.material(a.key).ok_or(SceneError::UnknownMaterial(a.key))?;
                let new: SurfaceParams = patched(&SurfaceParams::default(), &a.values)?;
                new.validate()?;
                let used = !tx.doc.parts_using_material(a.key).is_empty();
                tx.material_mut(a.key)?.params = new;
                Ok(Applied::at(if used { ChangeLevel::Region } else { ChangeLevel::None }))
            }
            Command::MaterialSetType(a) => {
                if a.type_id.trim().is_empty() {
                    return Err(SceneError::value("type_id", "must not be empty"));
                }
                let Some(preset) = &a.preset else {
                    tx.material_mut(a.key)?.type_id = a.type_id.clone();
                    return Ok(Applied::at(ChangeLevel::None));
                };
                preset.validate()?;
                preset.validate_refs(tx.doc.textures())?;
                *tx.material_mut(a.key)? = (**preset).clone();
                Ok(Applied::at(material_level(tx.doc, a.key)))
            }
            Command::MaterialSetSlot(a) => {
                let slot: TextureSlot = serde_json::from_value(a.slot.clone()).map_err(|e| SceneError::InvalidArguments(e.to_string()))?;
                if tx.doc.material(a.key).is_none() {
                    return Err(SceneError::UnknownMaterial(a.key));
                }
                if let Some(path) = &a.path {
                    let key = a.texture_key.ok_or_else(unresolved)?;
                    if !key.is_some() || tx.doc.textures().contains_key(&key) {
                        return Err(SceneError::KeyNotFresh(key.raw()));
                    }
                    let uv_set = match slot.projection {
                        MapProjection::Uv { set } => set,
                        _ => 0,
                    };
                    let texture = TextureRef { path: path.clone(), role: role_of(a.input), uv_set, colour_space: a.colour_space.clone() };
                    texture.validate()?;
                    tx.doc.observe(key.raw());
                    tx.set_texture(key, Some(texture));
                    tx.material_mut(a.key)?.textures.push(key);
                }
                slot.validate(a.input)?;
                if !tx.doc.textures().contains_key(&slot.texture) {
                    return Err(SceneError::UnknownTexture(slot.texture));
                }
                tx.material_mut(a.key)?.slots.insert(a.input, slot);
                let mut created = Vec::new();
                if a.path.is_some() {
                    created.extend(a.texture_key.map(|k| k.raw()));
                }
                Ok(Applied { level: material_level(tx.doc, a.key), created })
            }
            Command::MaterialClearSlot(a) => {
                let m = tx.material_mut(a.key)?;
                if m.slots.remove(&a.input).is_none() {
                    return Err(SceneError::value("input", format!("{} has no texture slot", a.input.name())));
                }
                Ok(Applied::at(material_level(tx.doc, a.key)))
            }
            Command::MaterialSetGraph(a) => {
                let mut m = tx.doc.material(a.key).ok_or(SceneError::UnknownMaterial(a.key))?.clone();
                m.graph = a.graph.clone().map(|mut g| {
                    g.normalize();
                    g
                });
                m.validate_refs(tx.doc.textures())?;
                compile_material(&m, &mut TextureTable::new(tx.doc.textures()))?;
                tx.material_mut(a.key)?.graph = m.graph;
                Ok(Applied::at(material_level(tx.doc, a.key)))
            }
            Command::MaterialLabelAdd(a) => apply_label_add(tx, a),
            Command::MaterialLabelSet(a) => apply_label_set(tx, a),
            Command::MaterialLabelRemove(a) => apply_label_remove(tx, a),
            Command::MaterialLabelMove(a) => apply_label_move(tx, a),
            Command::MaterialAssign(a) => {
                if let Some(m) = a.material {
                    if tx.doc.material(m).is_none() {
                        return Err(SceneError::UnknownMaterial(m));
                    }
                }
                let mut parts = Vec::new();
                for t in top_level(tx.doc, &a.ids)? {
                    for n in tx.doc.subtree(t) {
                        if tx.doc.get_node(n)?.mesh().is_some() {
                            editable(tx.doc, n)?;
                            parts.push(n);
                        }
                    }
                }
                if parts.is_empty() {
                    return Err(SceneError::InvalidArguments("the given nodes contain no parts".into()));
                }
                for p in parts {
                    if let NodeKind::Part { material, .. } = &mut tx.node_mut(p)?.kind {
                        *material = a.material;
                    }
                }
                Ok(Applied::at(ChangeLevel::Region))
            }
            Command::MaterialRename(a) => {
                tx.material_mut(a.key)?.name = a.name.clone();
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::MaterialRemove(a) => {
                if tx.doc.material(a.key).is_none() {
                    return Err(SceneError::UnknownMaterial(a.key));
                }
                if let Some(user) = hooks::material_user(tx.doc, a.key) {
                    return Err(SceneError::value("key", format!("material {} is still used by {user}; take it out there first", a.key)));
                }
                for p in tx.doc.parts_using_material(a.key) {
                    if let NodeKind::Part { material, .. } = &mut tx.node_mut(p)?.kind {
                        *material = None;
                    }
                }
                tx.set_material(a.key, None);
                Ok(Applied::at(ChangeLevel::Region))
            }
            Command::TextureAdd(a) => {
                let key = a.key.ok_or_else(unresolved)?;
                if !key.is_some() || tx.doc.textures().contains_key(&key) {
                    return Err(SceneError::KeyNotFresh(key.raw()));
                }
                a.texture.validate()?;
                if let Some(m) = a.material {
                    tx.material_mut(m)?.textures.push(key);
                }
                tx.doc.observe(key.raw());
                tx.set_texture(key, Some(a.texture.clone()));
                let level = if a.material.is_some() { ChangeLevel::Region } else { ChangeLevel::None };
                Ok(Applied { level, created: vec![key.raw()] })
            }
            Command::TextureRemove(a) => {
                if !tx.doc.textures().contains_key(&a.key) {
                    return Err(SceneError::UnknownTexture(a.key));
                }
                let users: Vec<MaterialKey> =
                    tx.doc.materials().iter().filter(|(_, m)| m.texture_keys().contains(&a.key)).map(|(k, _)| *k).collect();
                let gone = a.key;
                for m in users {
                    tx.material_mut(m)?.map_textures(|t| (t != gone).then_some(t));
                }
                forget_texture(tx, gone)?;
                tx.set_texture(a.key, None);
                Ok(Applied::at(ChangeLevel::Region))
            }
            Command::CameraAdd(a) => {
                a.camera.validate()?;
                let (cams, active) = tx.cameras_mut();
                let at = a.index.unwrap_or(cams.len()).min(cams.len());
                cams.insert(at, a.camera.clone());
                if a.activate {
                    *active = at;
                } else if *active >= at {
                    *active += 1;
                }
                hooks::renumber_cameras(tx, |c| Some(if c >= at { c + 1 } else { c }));
                Ok(Applied { level: if a.activate { ChangeLevel::Full } else { ChangeLevel::None }, created: vec![at as u64] })
            }
            Command::CameraSet(a) => {
                let cur = tx.doc.cameras().get(a.index).ok_or(SceneError::UnknownCamera(a.index))?;
                let new: Camera = patched(cur, &a.values)?;
                new.validate()?;
                let level = if a.index == tx.doc.active_camera_index() { ChangeLevel::Full } else { ChangeLevel::None };
                let (cams, _) = tx.cameras_mut();
                cams[a.index] = new;
                Ok(Applied::at(level))
            }
            Command::CameraSetActive(a) => {
                if a.index >= tx.doc.cameras().len() {
                    return Err(SceneError::UnknownCamera(a.index));
                }
                let (_, active) = tx.cameras_mut();
                *active = a.index;
                Ok(Applied::at(ChangeLevel::Full))
            }
            Command::CameraRemove(a) => {
                let len = tx.doc.cameras().len();
                if a.index >= len {
                    return Err(SceneError::UnknownCamera(a.index));
                }
                if len == 1 {
                    return Err(SceneError::LastCamera);
                }
                let (cams, active) = tx.cameras_mut();
                cams.remove(a.index);
                let was_active = *active == a.index;
                if *active > a.index || *active >= cams.len() {
                    *active = active.saturating_sub(1);
                }
                let gone = a.index;
                hooks::renumber_cameras(tx, |c| match c.cmp(&gone) {
                    std::cmp::Ordering::Less => Some(c),
                    std::cmp::Ordering::Equal => None,
                    std::cmp::Ordering::Greater => Some(c - 1),
                });
                Ok(Applied::at(if was_active { ChangeLevel::Full } else { ChangeLevel::None }))
            }
            Command::CameraDuplicate(a) => {
                let src = tx.doc.cameras().get(a.index).ok_or(SceneError::UnknownCamera(a.index))?;
                let mut copy = src.clone();
                copy.name = match &a.name {
                    Some(n) if !n.trim().is_empty() => n.clone(),
                    _ => format!("{} copy", src.name),
                };
                let at = a.index + 1;
                let (cams, active) = tx.cameras_mut();
                cams.insert(at, copy);
                if a.activate {
                    *active = at;
                } else if *active >= at {
                    *active += 1;
                }
                hooks::renumber_cameras(tx, |c| Some(if c >= at { c + 1 } else { c }));
                Ok(Applied { level: if a.activate { ChangeLevel::Full } else { ChangeLevel::None }, created: vec![at as u64] })
            }
            Command::CameraRename(a) => {
                if a.name.trim().is_empty() {
                    return Err(SceneError::value("camera.name", "must not be empty"));
                }
                if a.index >= tx.doc.cameras().len() {
                    return Err(SceneError::UnknownCamera(a.index));
                }
                let (cams, _) = tx.cameras_mut();
                cams[a.index].name = a.name.clone();
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::EnvironmentSet(a) => {
                let new: Environment = patched(&Environment::default(), &a.values)?;
                new.validate()?;
                if let Some(k) = new.texture_keys().into_iter().find(|k| !tx.doc.textures().contains_key(k)) {
                    return Err(SceneError::UnknownTexture(k));
                }
                tx.set_environment(new);
                Ok(Applied::at(ChangeLevel::Full))
            }
            Command::GroundSet(a) => {
                let new: Ground = patched(&Ground::default(), &a.values)?;
                new.validate()?;
                tx.set_ground(new);
                Ok(Applied::at(ChangeLevel::Full))
            }
            Command::ImageSetStyle(PatchBlock { values }) | Command::ImageSet(ImageSet { values }) => {
                let new: ImageStyle = patched(&ImageStyle::default(), values)?;
                new.validate()?;
                tx.set_image_style(new);
                Ok(Applied::at(ChangeLevel::Display))
            }
            Command::RenderSetSettings(a) => {
                let cur = *tx.doc.render_settings();
                let new: RenderSettings = patched(&RenderSettings::default(), &a.values)?;
                new.validate()?;
                let restart = new.width != cur.width
                    || new.height != cur.height
                    || new.max_bounces != cur.max_bounces
                    || new.seed != cur.seed
                    || new.passes != cur.passes
                    || new.ao_distance != cur.ao_distance
                    || new.transport != cur.transport
                    || (new.motion_blur != cur.motion_blur && !tx.doc.data().animation.is_empty());
                tx.set_render(new);
                Ok(Applied::at(if restart { ChangeLevel::Full } else { ChangeLevel::None }))
            }
            Command::UnitsSetDisplay(a) => {
                tx.set_unit(a.unit);
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::DocumentSetInfo(a) => {
                let new: DocumentInfo = patched(&DocumentInfo::default(), &a.values)?;
                tx.set_info(new);
                Ok(Applied::at(ChangeLevel::None))
            }
            Command::LightSetIes(a) => a.apply(tx).map(|(level, created)| Applied { level, created }),
            Command::LightSetLinks(a) => a.apply(tx).map(Applied::at),
            Command::CutawaySetEnabled(a) => a.apply(tx).map(Applied::at),
            Command::CutawaySetTargets(a) => a.apply(tx).map(Applied::at),
            Command::EnvironmentAddPin(a) => a.apply(tx).map(|(level, created)| Applied { level, created }),
            Command::EnvironmentSetPin(a) => a.apply(tx).map(Applied::at),
            Command::EnvironmentRemovePin(a) => a.apply(tx).map(Applied::at),
            Command::EnvironmentSetImage(a) => a.apply(tx).map(|(level, created)| Applied { level, created }),
            Command::StudioApplyPreset(a) => a.apply(tx).map(|created| Applied { level: ChangeLevel::Full, created }),
            Command::StudioAddLight(a) => a.apply(tx).map(|created| Applied { level: ChangeLevel::Full, created }),
            Command::AnimAddRig(a) => a.apply(tx).map(Applied::at),
            Command::AnimSetRig(a) => a.apply(tx).map(Applied::at),
            Command::AnimRemoveRig(a) => a.apply(tx).map(Applied::at),
            Command::AnimTurntable(a) => apply_plan(tx, &a.plan).map(Applied::at),
            Command::AnimOrbit(a) => apply_plan(tx, &a.plan).map(Applied::at),
            Command::AnimCameraPath(a) => apply_plan(tx, &a.plan).map(Applied::at),
            Command::ConfigAddOption(a) => a.apply(tx).map(Applied::at),
            Command::ConfigSetOption(a) => a.apply(tx).map(Applied::at),
            Command::ConfigRemoveOption(a) => a.apply_remove(tx).map(Applied::at),
            Command::ConfigMoveOption(a) => a.apply(tx).map(Applied::at),
            Command::ConfigAddChoice(a) => a.apply(tx).map(Applied::at),
            Command::ConfigSetChoice(a) => a.apply(tx).map(Applied::at),
            Command::ConfigRemoveChoice(a) => a.apply_remove(tx).map(Applied::at),
            Command::ConfigMoveChoice(a) => a.apply(tx).map(Applied::at),
            Command::ConfigAddRule(a) => a.apply(tx).map(Applied::at),
            Command::ConfigRemoveRule(a) => a.apply_remove(tx).map(Applied::at),
            Command::ConfigSelect(a) => a.apply(tx).map(Applied::at),
            Command::ConfigApply(a) => a.apply(tx).map(Applied::at),
            Command::ShotAdd(a) => a.apply(tx).map(Applied::at),
            Command::ShotUpdate(a) => a.apply(tx).map(Applied::at),
            Command::ShotSet(a) => a.apply(tx).map(Applied::at),
            Command::ShotRemove(a) => crate::shots::commands::apply_remove(tx, a).map(Applied::at),
            Command::ShotMove(a) => a.apply(tx).map(Applied::at),
            Command::ShotDuplicate(a) => a.apply(tx).map(Applied::at),
            Command::ShotApply(a) => a.apply(tx).map(Applied::at),
            Command::VariantAddSet(a) => a.apply(tx).map(Applied::at),
            Command::VariantSetSet(a) => a.apply(tx).map(Applied::at),
            Command::VariantRemoveSet(a) => a.apply_remove(tx).map(Applied::at),
            Command::VariantCapture(a) => a.apply(tx).map(Applied::at),
            Command::VariantAdd(a) => a.apply(tx).map(Applied::at),
            Command::VariantSet(a) => a.apply(tx).map(Applied::at),
            Command::VariantRemove(a) => a.apply_remove(tx).map(Applied::at),
            Command::VariantMove(a) => a.apply(tx).map(Applied::at),
            Command::VariantSelect(a) => a.apply(tx).map(Applied::at),
            Command::ModelSetAdd(a) => a.apply(tx).map(Applied::at),
            Command::ModelSetSet(a) => a.apply(tx).map(Applied::at),
            Command::ModelSetRemove(a) => a.apply_remove(tx).map(Applied::at),
            Command::ModelSetMove(a) => a.apply(tx).map(Applied::at),
            Command::ModelSetSelect(a) => a.apply_select(tx).map(Applied::at),
            Command::VariantApplyChoice(a) => crate::variants::apply_choice(tx, a).map(Applied::at),
            Command::AnimSet(a) => a.apply(tx).map(Applied::at),
            Command::AnimKey(a) => a.apply(tx).map(Applied::at),
            Command::AnimSetKey(a) => a.apply(tx).map(Applied::at),
            Command::AnimRemoveKey(a) => a.apply(tx).map(Applied::at),
            Command::AnimMoveKey(a) => a.apply(tx).map(Applied::at),
            Command::AnimRemoveTrack(a) => a.apply(tx).map(Applied::at),
            Command::AnimSetTrack(a) => a.apply(tx).map(Applied::at),
            Command::AnimClear(a) => a.apply(tx).map(Applied::at),
            Command::MeasureAddDistance(a) => a.apply(tx).map(Applied::at),
            Command::MeasureAddSize(a) => a.apply(tx).map(Applied::at),
            Command::MeasureAddAngle(a) => a.apply(tx).map(Applied::at),
            Command::MeasureSet(a) => a.apply(tx).map(Applied::at),
            Command::MeasureRemove(a) => crate::measure::commands::apply_remove(tx, a).map(Applied::at),
            Command::MeasureClear(a) => crate::measure::commands::apply_clear(tx, a).map(Applied::at),
        }
    }
}

fn apply_reparent(tx: &mut Tx, a: &Reparent) -> Result<Applied> {
    if let Some(p) = a.parent {
        editable(tx.doc, p)?;
    }
    let tops = top_level(tx.doc, &a.ids)?;
    for id in &tops {
        editable(tx.doc, *id)?;
        if let Some(p) = a.parent {
            if tx.doc.is_same_or_ancestor(*id, p) {
                return Err(SceneError::Cycle { node: *id, parent: p });
            }
        }
    }
    let parent_world = match a.parent {
        Some(p) => tx.doc.world_transform(p)?,
        None => Transform::IDENTITY,
    };
    let mut at = a.index;
    for id in tops {
        let world = if a.keep_world { Some(tx.doc.world_transform(id)?) } else { None };
        tx.detach(id)?;
        tx.attach(id, a.parent, at)?;
        if let Some(i) = at.as_mut() {
            *i += 1;
        }
        if let Some(w) = world {
            let local = parent_world.inverse().compose(&w);
            let trs = Trs::from_matrix(&local.m)?;
            tx.node_mut(id)?.transform = trs;
        }
    }
    Ok(Applied::at(ChangeLevel::Full))
}

fn apply_duplicate(tx: &mut Tx, a: &Duplicate) -> Result<Applied> {
    let tops = top_level(tx.doc, &a.ids)?;
    let mut next = a.new_ids.iter();
    let mut created = Vec::new();
    let mut copies = BTreeMap::new();
    for top in tops {
        let parent = tx.doc.get_node(top)?.parent;
        if let Some(p) = parent {
            editable(tx.doc, p)?;
        }
        let sub = tx.doc.subtree(top);
        let mut map = BTreeMap::new();
        for old in &sub {
            let new = *next.next().ok_or_else(unresolved)?;
            if !new.is_some() || tx.doc.node(new).is_some() || map.values().any(|v| *v == new) {
                return Err(SceneError::KeyNotFresh(new.raw()));
            }
            map.insert(*old, new);
        }
        for old in &sub {
            let mut n = tx.doc.get_node(*old)?.clone();
            n.parent = n.parent.map(|p| map.get(&p).copied().unwrap_or(p));
            n.children = n.children.iter().map(|c| map.get(c).copied().unwrap_or(*c)).collect();
            let new = map[old];
            tx.doc.observe(new.raw());
            tx.put_node(new, n);
        }
        let new_top = map[&top];
        let pos = tx.doc.children_of(parent).iter().position(|c| *c == top).map(|i| i + 1);
        tx.attach(new_top, parent, pos)?;
        created.push(new_top.raw());
        copies.extend(map);
    }
    hooks::copy_references(tx, &copies)?;
    Ok(Applied { level: ChangeLevel::Full, created })
}

fn no_label(id: u32) -> SceneError {
    SceneError::value("id", format!("the material has no label {id}"))
}

fn label_of(v: &Value) -> Result<Label> {
    serde_json::from_value(v.clone()).map_err(|e| SceneError::InvalidArguments(format!("label: {e}")))
}

fn resolve_label_texture(doc: &mut Document, path: &Option<String>, key: &mut Option<TextureKey>, label: &mut Label) -> Result<()> {
    *key = match path {
        Some(_) => Some(fresh(doc, *key)?),
        None => None,
    };
    if let Some(k) = *key {
        label.texture = Some(k);
    }
    Ok(())
}

fn resolve_label_add(doc: &mut Document, a: &mut MaterialLabelAdd) -> Result<()> {
    let m = doc.material(a.key).ok_or(SceneError::UnknownMaterial(a.key))?;
    let next = m.labels.iter().map(|l| l.id).max().unwrap_or(0) + 1;
    check_label_fields(&a.label)?;
    let mut label: Label = if a.label.is_null() { Label::default() } else { patched(&Label::default(), &a.label)? };
    if label.id == 0 {
        label.id = next;
    }
    resolve_label_texture(doc, &a.path, &mut a.texture_key, &mut label)?;
    a.label = full_value(&label)?;
    Ok(())
}

fn resolve_label_set(doc: &mut Document, a: &mut MaterialLabelSet) -> Result<()> {
    let m = doc.material(a.key).ok_or(SceneError::UnknownMaterial(a.key))?;
    let cur = m.labels.iter().find(|l| l.id == a.id).cloned().ok_or_else(|| no_label(a.id))?;
    check_label_fields(&a.label)?;
    let mut label: Label = if a.label.is_null() { cur } else { patched(&cur, &a.label)? };
    label.id = a.id;
    resolve_label_texture(doc, &a.path, &mut a.texture_key, &mut label)?;
    a.label = full_value(&label)?;
    Ok(())
}

fn add_label_texture(tx: &mut Tx, material: MaterialKey, path: &Option<String>, key: Option<TextureKey>, colour_space: &Option<String>) -> Result<Vec<u64>> {
    let Some(path) = path else { return Ok(Vec::new()) };
    let key = key.ok_or_else(unresolved)?;
    if !key.is_some() || tx.doc.textures().contains_key(&key) {
        return Err(SceneError::KeyNotFresh(key.raw()));
    }
    let texture = TextureRef { path: path.clone(), role: TextureRole::BaseColour, uv_set: 0, colour_space: colour_space.clone() };
    texture.validate()?;
    tx.doc.observe(key.raw());
    tx.set_texture(key, Some(texture));
    tx.material_mut(material)?.textures.push(key);
    Ok(vec![key.raw()])
}

fn check_label(doc: &Document, label: &Label) -> Result<()> {
    label.validate()?;
    match label.texture {
        Some(t) if !doc.textures().contains_key(&t) => Err(SceneError::UnknownTexture(t)),
        _ => Ok(()),
    }
}

fn label_index(doc: &Document, key: MaterialKey, id: u32) -> Result<usize> {
    let m = doc.material(key).ok_or(SceneError::UnknownMaterial(key))?;
    m.labels.iter().position(|l| l.id == id).ok_or_else(|| no_label(id))
}

fn apply_label_add(tx: &mut Tx, a: &MaterialLabelAdd) -> Result<Applied> {
    let label = label_of(&a.label)?;
    let m = tx.doc.material(a.key).ok_or(SceneError::UnknownMaterial(a.key))?;
    if label.id == 0 || m.labels.iter().any(|l| l.id == label.id) {
        return Err(SceneError::value("label.id", format!("{} is zero or already used in this material", label.id)));
    }
    let made = add_label_texture(tx, a.key, &a.path, a.texture_key, &a.colour_space)?;
    check_label(tx.doc, &label)?;
    let id = label.id;
    let labels = &mut tx.material_mut(a.key)?.labels;
    let at = a.index.unwrap_or(labels.len()).min(labels.len());
    labels.insert(at, label);
    let mut created = vec![id as u64];
    created.extend(made);
    Ok(Applied { level: material_level(tx.doc, a.key), created })
}

fn apply_label_set(tx: &mut Tx, a: &MaterialLabelSet) -> Result<Applied> {
    let label = label_of(&a.label)?;
    if label.id != a.id {
        return Err(SceneError::value("label.id", "cannot change a label's id"));
    }
    let i = label_index(tx.doc, a.key, a.id)?;
    let created = add_label_texture(tx, a.key, &a.path, a.texture_key, &a.colour_space)?;
    check_label(tx.doc, &label)?;
    tx.material_mut(a.key)?.labels[i] = label;
    Ok(Applied { level: material_level(tx.doc, a.key), created })
}

fn apply_label_remove(tx: &mut Tx, a: &MaterialLabelRef) -> Result<Applied> {
    let i = label_index(tx.doc, a.key, a.id)?;
    tx.material_mut(a.key)?.labels.remove(i);
    Ok(Applied::at(material_level(tx.doc, a.key)))
}

fn apply_label_move(tx: &mut Tx, a: &MaterialLabelMove) -> Result<Applied> {
    let i = label_index(tx.doc, a.key, a.id)?;
    let labels = &mut tx.material_mut(a.key)?.labels;
    let label = labels.remove(i);
    let at = a.index.min(labels.len());
    labels.insert(at, label);
    Ok(Applied::at(material_level(tx.doc, a.key)))
}

fn resolve_import(doc: &mut Document, p: &mut ImportPayload) -> Result<()> {
    let mut meshes = BTreeMap::new();
    let mut materials = BTreeMap::new();
    let mut textures = BTreeMap::new();
    let mut nodes = BTreeMap::new();
    for m in &mut p.meshes {
        Arc::make_mut(&mut m.mesh).validate()?;
        let k: MeshKey = doc.alloc_key();
        if meshes.insert(m.key, k).is_some() {
            return Err(SceneError::InvalidArguments(format!("mesh key {} appears twice in the payload", m.key)));
        }
        m.key = k;
    }
    for t in &mut p.textures {
        t.texture.validate()?;
        let k: TextureKey = doc.alloc_key();
        if textures.insert(t.key, k).is_some() {
            return Err(SceneError::InvalidArguments(format!("texture key {} appears twice in the payload", t.key)));
        }
        t.key = k;
    }
    for m in &mut p.materials {
        let k: MaterialKey = doc.alloc_key();
        if materials.insert(m.key, k).is_some() {
            return Err(SceneError::InvalidArguments(format!("material key {} appears twice in the payload", m.key)));
        }
        m.key = k;
        m.material.map_textures(|t| Some(textures.get(&t).copied().unwrap_or(t)));
    }
    for n in &mut p.nodes {
        let k: NodeId = doc.alloc_key();
        if nodes.insert(n.id, k).is_some() {
            return Err(SceneError::InvalidArguments(format!("node id {} appears twice in the payload", n.id)));
        }
        n.id = k;
    }
    for n in &mut p.nodes {
        if let Some(par) = n.node.parent {
            n.node.parent = Some(*nodes.get(&par).ok_or_else(|| {
                SceneError::InvalidArguments(format!("payload node parent {par} is not a payload node"))
            })?);
        }
        n.node.children.clear();
        match &mut n.node.kind {
            NodeKind::Part { mesh, material } => {
                *mesh = meshes.get(mesh).copied().unwrap_or(*mesh);
                if let Some(m) = material {
                    *m = materials.get(m).copied().unwrap_or(*m);
                }
            }
            NodeKind::Cutaway { cutaway } => {
                for t in &mut cutaway.targets {
                    *t = nodes.get(t).copied().unwrap_or(*t);
                }
            }
            NodeKind::Light { light } => {
                if let Some(r) = light.ies.as_mut() {
                    r.texture = textures.get(&r.texture).copied().unwrap_or(r.texture);
                }
                light.links.map_ids(|id| Some(nodes.get(&id).copied().unwrap_or(id)));
            }
            _ => {}
        }
    }
    Ok(())
}

fn apply_import(tx: &mut Tx, a: &Import) -> Result<Applied> {
    if let Some(p) = a.parent {
        editable(tx.doc, p)?;
    }
    let p = &a.payload;
    for t in &p.textures {
        if !t.key.is_some() || tx.doc.textures().contains_key(&t.key) {
            return Err(SceneError::KeyNotFresh(t.key.raw()));
        }
        t.texture.validate()?;
        tx.doc.observe(t.key.raw());
        tx.set_texture(t.key, Some(t.texture.clone()));
    }
    for m in &p.meshes {
        if !m.key.is_some() || tx.doc.mesh(m.key).is_some() {
            return Err(SceneError::KeyNotFresh(m.key.raw()));
        }
        let mesh = check_mesh(&m.mesh)?;
        tx.doc.observe(m.key.raw());
        tx.set_mesh(m.key, Some(mesh));
    }
    for m in &p.materials {
        if !m.key.is_some() || tx.doc.material(m.key).is_some() {
            return Err(SceneError::KeyNotFresh(m.key.raw()));
        }
        m.material.validate()?;
        m.material.validate_refs(tx.doc.textures())?;
        tx.doc.observe(m.key.raw());
        tx.set_material(m.key, Some(m.material.clone()));
    }
    let mut created = Vec::new();
    let payload_ids: BTreeSet<NodeId> = p.nodes.iter().map(|n| n.id).collect();
    for n in &p.nodes {
        if !n.id.is_some() || tx.doc.node(n.id).is_some() {
            return Err(SceneError::KeyNotFresh(n.id.raw()));
        }
        let parent = match n.node.parent {
            Some(par) if payload_ids.contains(&par) && tx.doc.node(par).is_some() => Some(par),
            Some(par) => {
                return Err(SceneError::InvalidArguments(format!("node {} comes before its parent {par}", n.id)));
            }
            None => a.parent,
        };
        let mut node = n.node.clone();
        node.parent = None;
        node.children.clear();
        node.validate()?;
        check_part_refs(tx.doc, &node.kind)?;
        if let NodeKind::Light { light } = &node.kind {
            check_light_refs(tx.doc, light)?;
        }
        tx.doc.observe(n.id.raw());
        tx.put_node(n.id, node);
        tx.attach(n.id, parent, None)?;
        created.push(n.id.raw());
    }
    Ok(Applied { level: ChangeLevel::Full, created })
}
