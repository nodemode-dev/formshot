//! What other Form apps hand over: their export folders and files, read into the same raw scene as any model.

mod app;
mod gof;

pub use app::{origin_of, FamilyApp, Origin};
pub use gof::{is_gof_folder, read_gof, GofEntry, GofManifest, GOF_MANIFEST, GOF_TARGETS};
