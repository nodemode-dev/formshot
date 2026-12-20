//! FormShot document layer: nodes, shared meshes, materials, cameras and settings; the closed command enum with
//! undo and redo; selection; and `flatten()` into an immutable render snapshot.

pub mod animation;
mod catalogue;
mod command;
mod compile;
pub mod configurator;
pub mod cutaway;
mod denoise_settings;
mod document;
mod editor;
mod error;
pub mod fibres;
mod graph;
mod history;
mod labels;
pub mod lighting;
mod material;
pub mod measure;
mod mesh;
pub mod mesh_replace;
mod motion;
mod node;
mod preview;
pub mod primitives;
pub mod ser;
mod selection;
mod settings;
pub mod shots;
mod slots;
mod snapshot;
pub mod transport;
mod tx;
mod types;
pub mod variants;

pub use catalogue::{catalogue, catalogue_json, CommandInfo};
pub use command::{
    AddCutaway, AddGroup, AddLight, AddPart, AddPrimitive, CameraAdd, CameraIndex, CameraSet, ChangeLevel, Command,
    Duplicate, Import, ImportMaterial, ImportMesh, ImportNode, ImportPayload, ImportTexture, MaterialAssign,
    MaterialCreate, MaterialRef, MaterialRename, MaterialSetParams, MaterialSetType, MergeKey, MeshAdd, MeshRef,
    NodeList, PatchBlock, PatchNode, Rename, Reparent, SetLocked, SetMetadata, SetPartColour, SetPivot, SetRays,
    SetTransform, SetVisible, TextureAdd, TextureRefArgs, UnitsSetDisplay,
};
pub use compile::{base_inputs, compile_material, TextureTable};
pub use denoise_settings::{DenoiseSettings, Denoiser, Quality};
pub use document::{Document, DocumentData, FORMAT_VERSION};
pub use editor::{Editor, Outcome};
pub use error::{Result, SceneError};
pub use graph::{
    graph_kind, graph_kinds, graph_kinds_json, GradientKind, GraphKind, GraphNode, GraphOp, Link, MaterialGraph,
    MathOp, RampInterpolation, RampStop, SettingSpec, SocketRef, SocketSpec, SocketType, SocketValue, VoronoiFeature,
    VoronoiMetric, WaveKind, WaveProfile, MAX_GRAPH_NODES, MAX_RAMP_STOPS,
};
pub use history::History;
pub use labels::{validate_labels, Label, MaterialLabelAdd, MaterialLabelMove, MaterialLabelRef, MaterialLabelSet};
pub use material::{Material, SurfaceParams, TextureRef, TextureRole, MATERIAL_FIELDS};
pub use slots::{validate_projection, Channel, CoordSpace, MapProjection, MaterialInput, TextureSlot, UvTransform};
pub use mesh::{Mesh, MAX_STRAND_POINTS};
pub use motion::{
    flatten_frame, flatten_motion, CameraKey, CameraMotion, MotionBlur, ShutterPosition, DEFAULT_MOTION_STEPS,
    DEFAULT_SHUTTER, MAX_MOTION_KEYS, MOTION_STEPS_AUTO,
};
pub use transport::{Caustics, Spectral, Transport};
pub use node::{
    CapMode, Cutaway, CutawayShape, Light, LightColour, LightShape, Node, NodeKind, PowerUnit, RayVisibility, Trs,
};
pub use fsh_materials;
pub use preview::{bake_preview, preview_hit, PreviewMaps, PREVIEW_MAX, PREVIEW_MIN};
pub use primitives::Primitive;
pub use selection::{SelectMode, Selection, SelectionLevel};
pub use settings::{
    BackgroundMode, Camera, DocumentInfo, Environment, EnvironmentSource, Ground, ImageStyle, Projection,
    RenderSettings, Sky, ToneMap,
};
pub use settings::{PassClass, PassKind, Passes, DEFAULT_AO_DISTANCE};
pub use settings::{ApertureShape, FisheyeCrop, FisheyeMapping};
pub use settings::SkyModelKind;
pub use snapshot::{
    flatten, Instance, RenderCamera, RenderCutaway, RenderLight, RenderLightShape, RenderMaterial, RenderSnapshot,
    RenderTexture, SCENE_UNITS_PER_NIT,
};
pub use tx::UndoRecord;
pub use types::{material_type, material_types, metal_colour, types_json, MaterialType, ParamKind, ParamSpec, METALS};
