//! FormShot's one command catalogue and dispatcher: an `Engine` session owning the document, history, selection,
//! project and a background CPU renderer. Every UI, CLI, Python, WebAssembly and agent call goes through it.

mod alias;
mod catalogue;
mod clock;
mod device;
mod engine;
mod error;
mod exchange;
mod export;
mod ext;
mod gpu;
mod journal;
mod meshes;
mod render;
mod sample;
mod summary;
pub mod textures;
mod util;
mod view;

pub use alias::{Alias, ALIASES};
pub use catalogue::catalogue_value;
pub use clock::{set_clock, Clock};
pub use engine::{encode_image, parse_tone_map, still_json, Engine, EngineOptions, StillOptions, StillReport};
pub use error::{EngineError, Result};
pub use export::raw_scene;
pub use render::RenderState;
pub use sample::{build as build_template, TEMPLATES};
pub use util::base64;

/// The full catalogue (document commands, engine commands, aliases) as a JSON string.
pub fn catalogue() -> String {
    catalogue_value().to_string()
}

/// Engine version.
pub const VERSION: &str = fsh_core::ENGINE_VERSION;

/// Re-exports the CLI needs to read and write files without depending on every crate.
pub mod files {
    pub use fsh_format::{load_file, FORMAT_VERSION};
    pub use fsh_io::{detect_model, import_file, write_glb, CleanOptions, ImportOptions, ModelFormat, Watch};
    pub use fsh_scene::{Document, Editor};
}
