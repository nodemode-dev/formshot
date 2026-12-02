//! FormShot native project file (`.fshot`, a stored ZIP) and the crash journal with recovery.
#![cfg_attr(target_arch = "wasm32", allow(clippy::drop_non_drop))]

mod error;
pub mod journal;
pub mod json;
pub mod meshbin;
mod platform;
mod project;
pub mod session;
pub mod sha256;
mod version;
pub mod zip;

pub use error::{FormatError, Result};
pub use platform::{now_ms, process_id, set_wall_clock, HAS_FILE_SYSTEM};
pub use journal::{replay, replay_editor, Journal, JournalEntry, JournalHeader};
pub use project::{
    atomic_write, fingerprint, load_bytes, load_file, material_member, mesh_member, save_bytes, save_file, source_member,
    texture_member, LoadReport, Preserved, Project, SaveOptions, EMBED_SCHEME, EXTENSION, FORMAT_NAME, MANIFEST_MEMBER,
    MAX_EMBED_TEXTURE_BYTES, MAX_SOURCE_BYTES, PREVIEW_MEMBER, PROJECT_FILE_NAME, SCENE_MEMBER, SOURCES_PREFIX,
    TEXTURES_PREFIX,
};
pub use session::{recover, RecoverableSession, Recovered, RecoveryStrategy, Session, SnapshotDone, SnapshotJob};
pub use version::{Migration, MigrationInput, Version, FORMAT_VERSION, MIGRATIONS};
