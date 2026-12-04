use std::collections::BTreeMap;
use std::sync::Arc;

use fsh_commands::textures::{environment_image, EnvImage};
use fsh_commands::{Engine, EngineOptions};
use fsh_scene::lighting::IesTable;
use fsh_scene::{Editor, EnvironmentSource, RenderCamera, RenderSnapshot};
use serde_json::{json, Value};
use wasm_bindgen::prelude::*;

use crate::mirror::Mirror;
use crate::textures::{self, Ident, SceneTextures, TextureStore, EMBED_SCHEME};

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
    pub(crate) textures: SceneTextures,
    pub(crate) environment: Option<(String, Arc<EnvImage>)>,
    pub(crate) ies: Vec<Arc<IesTable>>,
    pub(crate) ies_tag: Vec<(String, bool)>,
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

    /// Instance, triangle, material program and texture counts as JSON.
    pub fn counts(&self) -> String {
        let s = &self.snapshot;
        let programs: Vec<&fsh_scene::RenderMaterial> = s.materials.iter().filter(|m| !m.program.is_constant()).collect();
        let words: usize = programs.iter().map(|m| m.program.encode().len()).sum();
        json!({
            "instances": s.instances.len(),
            "meshes": s.meshes.len(),
            "triangles": s.triangle_count(),
            "lights": s.lights.len(),
            "materials": s.materials.len(),
            "programs": programs.len(),
            "program_words": words,
            "program_textures": programs.iter().map(|m| m.program.textures.len()).sum::<usize>(),
            "textures": s.textures.len(),
            "textures_ready": self.textures.set.images.iter().filter(|i| i.is_some()).count(),
            "environment_image": self.environment.as_ref().map(|(p, i)| json!({"path": p, "width": i.width, "height": i.height})),
            "ies": self.ies.len(),
            "ies_ready": self.ies_tag.iter().filter(|(_, ready)| *ready).count(),
        })
        .to_string()
    }
}

/// True when `new` differs from `old` at most in the image style (exposure, grade, effects, display transform), the
/// change the native engine develops again without clearing its film (`image.set`, change level display), given that
/// `camera` is the camera the tracer draws now. The output size is not compared, since the viewport traces at its own
/// size, nor the sample count (a new target, as natively); the camera is compared with `camera` because `set_camera`
/// moves it without a new snapshot.
pub(crate) fn display_only(old: &RenderSnapshot, new: &RenderSnapshot, camera: &RenderCamera) -> bool {
    if new.camera != *camera || old.meshes.len() != new.meshes.len() || !old.meshes.iter().zip(&new.meshes).all(|(a, b)| Arc::ptr_eq(a, b)) {
        return false;
    }
    let mut a = RenderSnapshot { meshes: Vec::new(), ..old.clone() };
    let mut b = RenderSnapshot { meshes: Vec::new(), ..new.clone() };
    a.image = b.image;
    a.camera = b.camera;
    b.render.width = a.render.width;
    b.render.height = a.render.height;
    b.render.samples = a.render.samples;
    a == b
}

impl Scene {
    /// True when this scene differs from `earlier` only in the image style: a viewport showing `earlier` keeps its
    /// samples and only presents again.
    pub fn display_only_since(&self, earlier: &Scene) -> bool {
        self.ies_tag == earlier.ies_tag
            && self.textures.tag == earlier.textures.tag
            && self.environment.as_ref().map(|(p, _)| p) == earlier.environment.as_ref().map(|(p, _)| p)
            && display_only(&earlier.snapshot, &self.snapshot, &earlier.snapshot.camera)
    }
}

/// One engine session: the document, its commands and undo, all in the window.
#[wasm_bindgen]
pub struct Session {
    engine: Engine,
    mirror: Mirror,
    revision: u64,
    embedded: BTreeMap<String, Vec<u8>>,
    store: TextureStore,
    environment: Option<(String, Arc<EnvImage>)>,
    ies: BTreeMap<String, Arc<IesTable>>,
}

impl Session {
    /// Reads the IES profiles the loaded project embeds (`fshot:` paths) while their bytes are still held, and forgets
    /// tables the document no longer names.
    fn keep_ies(&mut self) {
        let snap = self.snapshot();
        let wanted: Vec<String> = snap.lighting.ies.iter().map(|p| p.path.clone()).collect();
        self.ies.retain(|p, _| wanted.contains(p));
        for path in wanted {
            if self.ies.contains_key(&path) {
                continue;
            }
            let table = path.strip_prefix(EMBED_SCHEME).and_then(|m| self.embedded.get(m)).and_then(|b| fsh_io::ies::read_table(b).ok());
            if let Some(t) = table {
                self.ies.insert(path, Arc::new(t));
            }
        }
    }

    /// Decodes the environment image the loaded project embeds (`fshot:` HDRI path), keeping the decoded one while
    /// the path stays the same; images outside the project are not read in the window.
    fn keep_environment(&mut self) {
        let path = match &self.engine.document().environment().source {
            EnvironmentSource::Hdri { path } if path.starts_with(EMBED_SCHEME) => path.clone(),
            _ => {
                self.environment = None;
                return;
            }
        };
        if self.environment.as_ref().is_some_and(|(p, _)| *p == path) {
            return;
        }
        let member = &path[EMBED_SCHEME.len()..];
        self.environment = self.embedded.get(member).and_then(|b| environment_image(&path, b).ok()).map(|img| (path, Arc::new(img)));
    }

    fn snapshot(&self) -> Arc<RenderSnapshot> {
        let mut ed = Editor::new(self.engine.document());
        ed.set_time(self.engine.time());
        ed.snapshot()
    }

    fn keep_pending_members(&mut self) {
        let snap = self.snapshot();
        let pending: Vec<String> = snap
            .textures
            .iter()
            .filter(|t| !self.store.settled(&Ident::of(t)))
            .filter_map(|t| t.path.strip_prefix(EMBED_SCHEME).map(str::to_owned))
            .collect();
        self.embedded.retain(|m, _| pending.contains(m));
    }
}

#[wasm_bindgen]
impl Session {
    /// A session with the empty studio document; it renders nothing on its own.
    #[wasm_bindgen(constructor)]
    pub fn new() -> Session {
        crate::install_clock();
        Session {
            engine: Engine::with_options(EngineOptions { threaded: false, threads: 1 }),
            mirror: Mirror::default(),
            revision: 1,
            embedded: BTreeMap::new(),
            store: TextureStore::default(),
            environment: None,
            ies: BTreeMap::new(),
        }
    }

    /// Runs a catalogue command; returns the JSON reply or throws the engine's message.
    pub fn dispatch(&mut self, name: &str, args_json: &str) -> Result<String, JsError> {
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
        self.embedded = project.textures;
        self.keep_environment();
        self.ies.clear();
        self.keep_ies();
        self.keep_pending_members();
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
        self.embedded.clear();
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
        self.embedded.clear();
        self.revision += 1;
        Ok(json!({"ok": true, "notes": notes}).to_string())
    }

    /// The current render view of the document, with every texture decoded so far (missing ones sample their
    /// fallback).
    pub fn scene(&self) -> Scene {
        let snapshot = self.snapshot();
        let textures = self.store.scene_textures(&snapshot);
        let found: Vec<Option<Arc<IesTable>>> = snapshot.lighting.ies.iter().map(|p| self.ies.get(&p.path).cloned()).collect();
        let ies_tag = snapshot.lighting.ies.iter().zip(&found).map(|(p, t)| (p.path.clone(), t.is_some())).collect();
        let ies = found.into_iter().map(|t| t.unwrap_or_else(|| Arc::new(IesTable::uniform()))).collect();
        Scene { snapshot, revision: self.revision, textures, environment: self.environment.clone(), ies, ies_tag }
    }

    /// Gives the session the bytes of the IES profile a lamp names at `path` (a file the window read); the next
    /// `scene()` hands its table to the viewport. Lamps whose profile was not given shine evenly, as the native engine
    /// does for a profile it cannot read.
    pub fn put_ies(&mut self, path: &str, bytes: &[u8]) -> Result<(), JsError> {
        let table = fsh_io::ies::read_table(bytes).map_err(|e| err(format!("IES profile {path}: {e}")))?;
        self.ies.insert(path.to_string(), Arc::new(table));
        Ok(())
    }

    /// The IES profile paths the document's lamps name that the session holds no table for: the window reads them
    /// and calls `put_ies`.
    pub fn ies_wanted(&self) -> Vec<String> {
        let snap = self.snapshot();
        let mut out: Vec<String> = snap.lighting.ies.iter().map(|p| p.path.clone()).filter(|p| !self.ies.contains_key(p)).collect();
        out.dedup();
        out
    }

    /// The textures the current document samples, each `{index, key, path, colour_space, mipmaps, embedded, held,
    /// state: ready|failed|pending, reason, size}`, plus `bytes` of decoded texels held; releases decoded images the
    /// document no longer names (`released`).
    pub fn textures(&mut self) -> String {
        let snap = self.snapshot();
        let released = self.store.retain_for(&snap);
        let mut v = self.store.listing(&snap, &self.embedded);
        v["released"] = json!(released);
        v.to_string()
    }

    /// Takes the bytes of an embedded texture (`fshot:textures/...`) out of the loaded project, for decoding; the
    /// session keeps no copy.
    pub fn take_embedded(&mut self, path: &str) -> Result<Vec<u8>, JsError> {
        let member = path.strip_prefix(EMBED_SCHEME).ok_or_else(|| err(format!("{path} is not an embedded texture")))?;
        self.embedded.remove(member).ok_or_else(|| err(format!("the project holds no texture member {member}")))
    }

    /// Stores an image decoded elsewhere (the form `decode_texture` returns) for `(path, colour_space, mipmaps)`.
    pub fn put_texture(&mut self, path: &str, colour_space: &str, mipmaps: bool, packed: &[u8]) -> Result<(), JsError> {
        let id = Ident::new(path, colour_space, mipmaps).map_err(err)?;
        let image = textures::unpack(packed, id.colour_space).map_err(err)?;
        self.store.put(id, image);
        Ok(())
    }

    /// Records that a texture could not be read or decoded; it samples its fallback until it is put again.
    pub fn fail_texture(&mut self, path: &str, colour_space: &str, mipmaps: bool, reason: &str) -> Result<(), JsError> {
        let id = Ident::new(path, colour_space, mipmaps).map_err(err)?;
        self.store.fail(id, reason.to_string());
        Ok(())
    }

    /// Decodes an image file in this session (when no decoding worker is available); a failure is recorded like
    /// `fail_texture` and returned as the reason, success returns null.
    pub fn decode_texture(&mut self, path: &str, colour_space: &str, mipmaps: bool, bytes: &[u8]) -> Result<Option<String>, JsError> {
        let id = Ident::new(path, colour_space, mipmaps).map_err(err)?;
        match textures::decode(bytes, path, id.colour_space, mipmaps) {
            Ok(image) => {
                self.store.put(id, image);
                Ok(None)
            }
            Err(reason) => {
                self.store.fail(id, reason.clone());
                Ok(Some(reason))
            }
        }
    }
}

/// Decodes an image file (PNG, Radiance HDR; JPEG and OpenEXR once the engine reads them) into the flat form
/// `Session.put_texture` takes, with the mip pyramid when `mipmaps`. Used by the decoding worker.
#[wasm_bindgen]
pub fn decode_texture(bytes: &[u8], path: &str, colour_space: &str, mipmaps: bool) -> Result<Vec<u8>, JsError> {
    let id = Ident::new(path, colour_space, mipmaps).map_err(err)?;
    let image = textures::decode(bytes, path, id.colour_space, mipmaps).map_err(err)?;
    Ok(textures::pack(&image))
}

impl Default for Session {
    fn default() -> Self {
        Self::new()
    }
}

#[wasm_bindgen]
impl Session {
    /// Gives the window's engine the text of the OpenColorIO config that lives at `path` (the path the document's
    /// display transform names). Returns its displays, views, looks, ACEScg space and `files`, the paths its file
    /// transforms may read: give the ones that exist with `ocio_file`. The viewport and the develop step use it at once.
    pub fn ocio_config(&mut self, path: &str, text: &str) -> Result<String, JsError> {
        crate::ocio_window::install();
        let mut v = crate::ocio_window::put_config(path, text).map_err(err)?;
        v["ready"] = serde_json::json!(self.ocio_prepare());
        Ok(v.to_string())
    }

    /// Gives the config at `path` the bytes of a file it reads, named by one of its listed `files` or relative to the
    /// config's folder. Returns whether the document's OpenColorIO view can now be shown.
    pub fn ocio_file(&mut self, path: &str, file: &str, bytes: &[u8]) -> Result<bool, JsError> {
        crate::ocio_window::put_file(path, file, bytes).map_err(err)?;
        Ok(self.ocio_prepare())
    }

    /// Bakes the GPU table of the document's OpenColorIO view now rather than in the next frame; true when the view
    /// has a processor (false also when the document shows no OpenColorIO view).
    pub fn ocio_prepare(&self) -> bool {
        let tone = self.engine.document().image_style().tone_map;
        matches!(tone, fsh_scene::ToneMap::Ocio(_)) && crate::ocio_window::baked(tone).is_some()
    }

    /// Forgets the config at `path`; true when it was held.
    pub fn ocio_forget(&mut self, path: &str) -> bool {
        crate::ocio_window::forget(path)
    }

    /// The config path the document's display transform names when the window does not hold its text yet, else
    /// undefined: the window hands that config over with `ocio_config`.
    pub fn ocio_wanted(&self) -> Option<String> {
        match self.engine.document().image_style().tone_map {
            fsh_scene::ToneMap::Ocio(v) => Some(v.spec().config.clone()).filter(|p| !crate::ocio_window::holds(p)),
            _ => None,
        }
    }

    /// The image style of the document as JSON (every field), for the window to compare with the service's.
    pub fn image_style(&self) -> String {
        serde_json::to_value(self.engine.document().image_style()).map_or_else(|_| "null".into(), |v| v.to_string())
    }
}
