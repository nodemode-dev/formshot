//! FormShot document layer: nodes, shared meshes, materials, cameras and settings; the closed command enum with
//! undo and redo; selection; and `flatten()` into an immutable render snapshot.

mod catalogue;
mod command;
mod document;
mod editor;
mod error;
mod history;
mod material;
mod mesh;
mod node;
pub mod primitives;
pub mod ser;
mod selection;
mod settings;
mod snapshot;
mod tx;

pub use catalogue::{catalogue, catalogue_json, CommandInfo};
pub use command::{
    AddCutaway, AddGroup, AddLight, AddPart, AddPrimitive, CameraAdd, CameraIndex, CameraSet, ChangeLevel, Command,
    Duplicate, Import, ImportMaterial, ImportMesh, ImportNode, ImportPayload, ImportTexture, MaterialAssign,
    MaterialCreate, MaterialRef, MaterialRename, MaterialSetParams, MaterialSetType, MergeKey, MeshAdd, MeshRef,
    NodeList, PatchBlock, PatchNode, Rename, Reparent, SetLocked, SetMetadata, SetPartColour, SetPivot, SetRays,
    SetTransform, SetVisible, TextureAdd, TextureRefArgs, UnitsSetDisplay,
};
pub use document::{Document, DocumentData, FORMAT_VERSION};
pub use editor::{Editor, Outcome};
pub use error::{Result, SceneError};
pub use history::History;
pub use material::{Material, SurfaceParams, TextureRef, TextureRole};
pub use mesh::Mesh;
pub use node::{
    CapMode, Cutaway, CutawayShape, Light, LightColour, LightShape, Node, NodeKind, PowerUnit, RayVisibility, Trs,
};
pub use primitives::Primitive;
pub use selection::{SelectMode, Selection, SelectionLevel};
pub use settings::{
    BackgroundMode, Camera, DocumentInfo, Environment, EnvironmentSource, Ground, ImageStyle, Projection,
    RenderSettings, Sky, ToneMap,
};
pub use snapshot::{
    flatten, Instance, RenderCamera, RenderCutaway, RenderLight, RenderLightShape, RenderMaterial, RenderSnapshot,
    SCENE_UNITS_PER_NIT,
};
pub use tx::UndoRecord;
