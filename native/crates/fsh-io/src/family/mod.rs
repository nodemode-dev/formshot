//! What other Form apps hand over: their export folders and files, read into the same raw scene as any model.

mod app;
mod gof;
mod handoff;
mod maps;
mod surface;

pub use app::{origin_of, FamilyApp, Origin};
pub use handoff::{inspect, HandoffKind, Inspection};
pub use gof::{is_gof_folder, read_gof, GofEntry, GofManifest, GOF_MANIFEST, GOF_TARGETS};
pub use maps::{read_maps, role_name, set_name, template_of, texture_sets, MapRef, MAP_EXTENSIONS};
pub use surface::{is_formsurface_obj, read_surface, SurfaceExport};
