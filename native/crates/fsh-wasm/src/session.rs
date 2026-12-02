use std::sync::Arc;

use fsh_commands::{Engine, EngineOptions};
use fsh_scene::{Editor, RenderSnapshot};
use serde_json::{json, Value};
use wasm_bindgen::prelude::*;

use crate::mirror::Mirror;

#[cfg(target_arch = "wasm32")]
const WINDOW_REFUSED: &[&str] = &["render.start", "render.status", "render.frame", "render.still", "render.develop", "file.export_image"];

fn err(e: impl std::fmt::Display) -> JsError {
    JsError::new(&e.to_string())
}

fn parse(text: &str) -> Result<Value, JsError> {
    if text.trim().is_empty() {
        return Ok(Value::Null);
    }
    serde_json::from_str(text).map_err(|e| err(format!("not JSON: {e}")))
}

/// The render view of a document at one moment, handed to a `GpuViewport`.
#[wasm_bindgen]
pub struct Scene {
    pub(crate) snapshot: Arc<RenderSnapshot>,
    pub(crate) revision: u64,
}

#[wasm_bindgen]
impl Scene {
    /// Document revision the scene was taken at.
    pub fn revision(&self) -> f64 {
        self.revision as f64
    }

    /// Output width and height of the document.
    pub fn size(&self) -> Vec<u32> {
        vec![self.snapshot.render.width, self.snapshot.render.height]
    }

    /// Instance and triangle counts as JSON.
    pub fn counts(&self) -> String {
        json!({"instances": self.snapshot.instances.len(), "meshes": self.snapshot.meshes.len(), "triangles": self.snapshot.triangle_count(), "lights": self.snapshot.lights.len()}).to_string()
    }
}

/// One engine session: the document, its commands and undo, all in the window.
#[wasm_bindgen]
pub struct Session {
    engine: Engine,
    mirror: Mirror,
    revision: u64,
}

#[wasm_bindgen]
impl Session {
    /// A session with the empty studio document; it renders nothing on its own.
    #[wasm_bindgen(constructor)]
    pub fn new() -> Session {
        Session { engine: Engine::with_options(EngineOptions { threaded: false, threads: 1 }), mirror: Mirror::default(), revision: 1 }
    }

    /// Runs a catalogue command; returns the JSON reply or throws the engine's message.
    pub fn dispatch(&mut self, name: &str, args_json: &str) -> Result<String, JsError> {
        #[cfg(target_arch = "wasm32")]
        if WINDOW_REFUSED.contains(&name) {
            return Err(err(format!(
                "{name} does not run in the window session: the CPU render loop times its passes with std::time::Instant, which wasm32 lacks; the GPU viewport renders here"
            )));
        }
        let reply = self.engine.dispatch(name, args_json).map_err(err)?;
        if serde_json::from_str::<Value>(&reply).ok().and_then(|v| v.get("change").and_then(Value::as_str).map(str::to_owned)).is_some_and(|c| c != "none") {
            self.revision += 1;
        }
        Ok(reply)
    }

    /// Local revision: moves on every load and on every command that changed the document.
    pub fn revision(&self) -> f64 {
        self.revision as f64
    }

    /// Replaces the document with a .fshot project read from bytes; returns the load report as JSON.
    pub fn load_project(&mut self, bytes: &[u8]) -> Result<String, JsError> {
        let (project, report) = fsh_format::load_bytes(bytes).map_err(err)?;
        let title = project.document.info().name.clone();
        self.engine.set_document(project.document, None);
        self.revision += 1;
        Ok(json!({"ok": true, "title": title, "format_version": report.version.to_string(), "warnings": report.warnings, "migrations": report.migrations}).to_string())
    }

    /// Replaces the document with a model (glTF binary, OBJ, STL or PLY) read from bytes, framed by the camera.
    pub fn load_model(&mut self, bytes: &[u8], name: &str) -> Result<String, JsError> {
        let format = fsh_io::detect_model(name, bytes).ok_or_else(|| err(format!("{name} is not a model this engine reads")))?;
        let watch = fsh_io::Watch::new();
        let mut raw = fsh_io::read_model_bytes(format, bytes, name, &fsh_io::Siblings::none(), &watch).map_err(err)?;
        let report = fsh_io::clean(&mut raw, &fsh_io::CleanOptions::default(), &watch).map_err(err)?;
        let stem = name.rsplit(['/', '\\']).next().unwrap_or(name).rsplit_once('.').map_or(name, |(s, _)| s);
        let doc = fsh_commands::build_template(None, stem).map_err(err)?;
        let opts = fsh_io::ImportOptions { parent: None, wrap_in_group: true };
        let cmd = fsh_io::to_import_command(&raw, &doc, &opts, &watch).map_err(err)?;
        let mut ed = Editor::new(doc);
        ed.execute(cmd).map_err(err)?;
        self.engine.set_document(ed.into_document(), None);
        let framed = self.engine.dispatch("view.frame", "{}").is_ok();
        self.revision += 1;
        Ok(json!({"ok": true, "title": stem, "format": format.extension(), "framed": framed, "warnings": report.warnings}).to_string())
    }

    /// True when the mirror already holds mesh `key` at `revision`.
    pub fn mirror_has(&self, key: &str, revision: f64) -> bool {
        key.parse().is_ok_and(|k| self.mirror.has(k, revision as u64))
    }

    /// Stages one mesh of the service document (positions and normals as xyz floats, indices as triangles).
    pub fn mirror_mesh(&mut self, key: &str, revision: f64, positions: &[f32], normals: &[f32], indices: &[u32]) -> Result<(), JsError> {
        let k = key.parse::<u64>().map_err(|_| err(format!("mesh key {key} is not a number")))?;
        self.mirror.stage(k, revision as u64, positions, normals, indices).map_err(err)
    }

    /// Replaces the document with the service document rebuilt from a `scene.meshes` listing and a `scene.summary`
    /// (meshes staged first); returns the notes about what could not be carried over.
    pub fn mirror_apply(&mut self, listing_json: &str, summary_json: &str) -> Result<String, JsError> {
        let listing = parse(listing_json)?;
        let summary = parse(summary_json)?;
        let keep: Vec<u64> = listing
            .get("meshes")
            .and_then(Value::as_array)
            .map(|a| a.iter().filter_map(|m| m.get("key").and_then(|k| k.as_u64().or_else(|| k.as_str().and_then(|s| s.parse().ok())))).collect())
            .unwrap_or_default();
        self.mirror.forget_except(&keep);
        let (doc, notes) = self.mirror.build(&listing, &summary).map_err(err)?;
        self.engine.set_document(doc, None);
        self.revision += 1;
        Ok(json!({"ok": true, "notes": notes}).to_string())
    }

    /// The current render view of the document.
    pub fn scene(&self) -> Scene {
        Scene { snapshot: Editor::new(self.engine.document()).snapshot(), revision: self.revision }
    }
}

impl Default for Session {
    fn default() -> Self {
        Self::new()
    }
}
