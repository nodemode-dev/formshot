use crate::alias;
use crate::catalogue::{catalogue_value, ENGINE_COMMANDS};
use crate::error::{EngineError, Result};
use crate::journal::CrashJournal;
use crate::meshes::MeshView;
use crate::render::{Build, Held, RenderControl};
use crate::sample;
use crate::summary::{summary, DocInfo};
use crate::util::{base64, get_bool, get_f32, get_str, get_u32, key_of, numeric_keys, parse_args, vec3_json};
use crate::view;
use fsh_core::{DocKey, LengthUnit, NodeId, Vec3};
use fsh_format::{Project, SaveOptions};
use fsh_io::{CleanOptions, FloatPicture, UpAxis};
use crate::device::{self, PreviewRenderer, RegionReset};
use fsh_render_cpu::{EnvImage, Image, STUDIO_PATH};
use fsh_scene::{
    BackgroundMode, ChangeLevel, Command, Document, Editor, EnvironmentSource, NodeKind, Outcome, RenderSnapshot,
    SelectMode, SelectionLevel, ToneMap,
};
use serde_json::{json, Value};
use std::path::{Path, PathBuf};
use std::sync::atomic::AtomicBool;
use std::sync::{mpsc, Arc, Mutex, MutexGuard};

use crate::clock::Moment;

const MAX_PREVIEW_SIDE: u32 = 4096;

/// How an engine session runs its background render.
#[derive(Clone, Copy, Debug)]
pub struct EngineOptions {
    /// Run progressive passes on a worker thread (false: passes run inside render.status calls).
    pub threaded: bool,
    /// Render worker count, 0 for every core.
    pub threads: usize,
}

impl Default for EngineOptions {
    fn default() -> Self {
        Self { threaded: true, threads: 0 }
    }
}

/// Options of a blocking still render (CLI `render`, `render.still`).
#[derive(Clone, Debug, Default)]
pub struct StillOptions {
    pub path: PathBuf,
    pub format: Option<String>,
    pub width: Option<u32>,
    pub height: Option<u32>,
    pub samples: Option<u32>,
    pub seed: Option<u32>,
    pub threads: Option<usize>,
    pub denoise: Option<bool>,
    pub exposure: Option<f32>,
    pub tone_map: Option<ToneMap>,
    pub transparent: bool,
}

/// What a still render did.
#[derive(Clone, Debug)]
pub struct StillReport {
    pub path: PathBuf,
    pub format: &'static str,
    pub width: u32,
    pub height: u32,
    pub samples: u32,
    pub rays: u64,
    pub seconds: f64,
    pub build_seconds: f64,
    pub denoised: bool,
    pub bytes: usize,
    pub warnings: Vec<String>,
    /// Device that drew the picture (`cpu` or `gpu:<n>`).
    pub device: String,
    /// Its backend (`cpu`, `Vulkan`, `Gl`, ...).
    pub backend: String,
    /// Why the device asked for did not draw it, when it fell back.
    pub note: Option<String>,
}

#[derive(Clone, Copy, Default, PartialEq)]
struct View {
    width: Option<u32>,
    height: Option<u32>,
    samples: Option<u32>,
}

pub(crate) struct State {
    pub(crate) editor: Editor,
    pub(crate) path: Option<PathBuf>,
    pub(crate) kept: Project,
    pub(crate) revision: u64,
    pub(crate) content: u64,
    view: View,
    pub(crate) threads: usize,
    env_cache: Option<(String, EnvImage)>,
    renderer_env: Option<String>,
    renderer_ies: Option<Vec<String>>,
    pub(crate) textures: crate::textures::Textures,
    png_cache: Option<(u64, Arc<String>)>,
    pub(crate) picks: view::PickCache,
    mesh_view: MeshView,
    pub(crate) device: String,
    last_reset: &'static str,
    last_region: Option<RegionReset>,
    pub(crate) journal: Option<CrashJournal>,
    pub(crate) jobs: crate::ext::import::Jobs,
    textures_unjournaled: bool,
}

impl State {
    pub(crate) fn note(&mut self, out: &Outcome) {
        if let Some(j) = self.journal.as_mut() {
            j.record(out, &self.editor);
        }
    }

    pub(crate) fn note_begin(&mut self, label: &str) {
        if let Some(j) = self.journal.as_mut() {
            j.begin(label, &self.editor);
        }
    }

    pub(crate) fn note_end(&mut self) {
        if let Some(j) = self.journal.as_mut() {
            j.end(&self.editor);
        }
    }

    pub(crate) fn note_sources(&mut self) {
        if let Some(j) = self.journal.as_mut() {
            j.keep_sources(&self.kept.preserved.sources);
        }
    }

    pub(crate) fn note_barrier(&mut self) {
        if let Some(j) = self.journal.as_mut() {
            j.barrier(&self.editor);
        }
    }

    /// Hands images a command embedded to the crash journal once no history group is open (inside a group the
    /// journal cannot snapshot yet, so the hand-over waits for the group's end).
    pub(crate) fn journal_embedded(&mut self, embedded: bool) {
        self.textures_unjournaled |= embedded;
        if self.textures_unjournaled && self.editor.history().group_depth() == 0 {
            crate::ext::import::textures::journal_textures(self);
            self.textures_unjournaled = false;
        }
    }
}

/// One engine session: the document with its history and selection, the project it came from, and a background renderer.
/// Every UI, CLI, Python and agent call goes through `dispatch`.
pub struct Engine {
    state: Mutex<State>,
    render: RenderControl,
    queue: crate::ext::output::Queue,
}

fn lock(m: &Mutex<State>) -> MutexGuard<'_, State> {
    m.lock().unwrap_or_else(|p| p.into_inner())
}

fn level_str(l: ChangeLevel) -> &'static str {
    match l {
        ChangeLevel::None => "none",
        ChangeLevel::Display => "display",
        ChangeLevel::Region => "region",
        ChangeLevel::Full => "full",
    }
}

fn ids_json(ids: &[u64]) -> Value {
    Value::Array(ids.iter().map(|k| Value::String(k.to_string())).collect())
}

fn picture_format(path: &Path, format: Option<&str>) -> Result<&'static str> {
    let f = format
        .map(str::to_ascii_lowercase)
        .or_else(|| path.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase))
        .unwrap_or_default();
    match f.as_str() {
        "png" => Ok("png"),
        "hdr" | "rgbe" => Ok("hdr"),
        "exr" => Ok("exr"),
        other => Err(EngineError::args(format!("unknown picture format \"{other}\" (png, hdr or exr)"))),
    }
}

/// Encodes a developed image in png, hdr (RGB) or exr (RGBA).
pub fn encode_image(image: &Image, format: &str) -> Result<Vec<u8>> {
    Ok(match format {
        "png" => fsh_io::write_png_rgba8(image.width, image.height, &image.rgba8)?,
        "hdr" => {
            let rgb: Vec<f32> = image.linear.as_chunks::<4>().0.iter().flat_map(|p| [p[0], p[1], p[2]]).collect();
            fsh_io::write_hdr(&FloatPicture::new(image.width, image.height, 3, rgb)?)?
        }
        _ => {
            let premultiplied: Vec<f32> = image.linear.as_chunks::<4>().0.iter().flat_map(|p| [p[0] * p[3], p[1] * p[3], p[2] * p[3], p[3]]).collect();
            fsh_io::write_exr(&FloatPicture::new(image.width, image.height, 4, premultiplied)?)?
        }
    })
}

fn write_file(path: &Path, bytes: &[u8]) -> Result<()> {
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::File(format!("{} cannot be written: this build has no file system", path.display())));
    }
    fsh_format::atomic_write(path, bytes).map_err(EngineError::from)
}

fn load_env_image(path: &str, kept: &Project) -> std::result::Result<EnvImage, String> {
    let bytes = match path.strip_prefix(fsh_format::EMBED_SCHEME) {
        Some(_) => kept.texture_bytes(path).map(<[u8]>::to_vec).ok_or_else(|| format!("environment image {path} is not in the project"))?,
        None => std::fs::read(path).map_err(|e| format!("cannot read environment image {path}: {e}"))?,
    };
    crate::textures::environment_image(path, &bytes)
}

fn parse_unit(s: &str) -> Result<LengthUnit> {
    s.parse::<LengthUnit>().map_err(|e| EngineError::args(e.to_string()))
}

pub(crate) fn clean_options(o: &Value) -> Result<CleanOptions> {
    let mut c = CleanOptions::default();
    if let Some(u) = get_str(o, "unit") {
        c.unit = Some(parse_unit(u)?);
    }
    if let Some(a) = get_str(o, "up_axis") {
        c.up_axis = Some(UpAxis::parse(a).ok_or_else(|| EngineError::args(format!("unknown up axis \"{a}\"")))?);
    }
    if let Some(a) = get_f32(o, "smoothing_angle_deg")? {
        c.smoothing_angle_deg = a;
    }
    for (k, slot) in [
        ("weld", &mut c.weld),
        ("generate_normals", &mut c.generate_normals),
        ("detect_instances", &mut c.detect_instances),
        ("stand_on_floor", &mut c.stand_on_floor),
        ("centre", &mut c.centre),
    ] {
        if let Some(b) = get_bool(o, k) {
            *slot = b;
        }
    }
    Ok(c)
}

pub(crate) fn has_parts(doc: &Document) -> bool {
    doc.nodes().values().any(|n| matches!(n.kind, NodeKind::Part { .. }))
}

fn is_model(path: &Path) -> bool {
    let ext = path.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default();
    fsh_io::ModelFormat::from_extension(&ext).is_some()
}

pub(crate) fn title_from(path: &Path) -> String {
    path.file_stem().and_then(|s| s.to_str()).unwrap_or("Untitled").to_string()
}

impl Default for Engine {
    fn default() -> Self {
        Self::new()
    }
}

impl Drop for Engine {
    fn drop(&mut self) {
        if let Some(j) = lock(&self.state).journal.take() {
            j.close();
        }
    }
}

impl Engine {
    /// A session with an empty studio document and a threaded background renderer on every core.
    pub fn new() -> Self {
        Self::with_options(EngineOptions::default())
    }

    /// A session with chosen render threading.
    pub fn with_options(opts: EngineOptions) -> Self {
        fsh_render_cpu::install_ocio();
        crate::ext::character::install();
        let doc = sample::build(None, "Untitled").unwrap_or_default();
        let mut editor = Editor::new(doc);
        editor.history_mut().mark_saved();
        Self {
            state: Mutex::new(State {
                editor,
                path: None,
                kept: Project::default(),
                revision: 1,
                content: 1,
                view: View::default(),
                threads: opts.threads,
                env_cache: None,
                renderer_env: None,
                renderer_ies: None,
                textures: Default::default(),
                png_cache: None,
                picks: view::PickCache::default(),
                mesh_view: MeshView::default(),
                device: device::CPU.to_string(),
                last_reset: "none",
                last_region: None,
                journal: None,
                jobs: Default::default(),
                textures_unjournaled: false,
            }),
            render: RenderControl::new(opts.threaded, opts.threads),
            queue: crate::ext::output::Queue::new(),
        }
    }

    /// The session's render queue.
    pub(crate) fn queue(&self) -> &crate::ext::output::Queue {
        &self.queue
    }

    /// Devices that failed in this session (queued jobs do not retry them).
    pub(crate) fn failed_devices(&self) -> device::Failed {
        self.render.failed()
    }

    /// Runs one command by name with JSON arguments and returns the JSON reply.
    pub fn dispatch(&self, name: &str, args_json: &str) -> Result<String> {
        let args = parse_args(args_json)?;
        let v = self.dispatch_value(name, args)?;
        Ok(v.to_string())
    }

    /// `dispatch` with parsed arguments.
    pub fn dispatch_value(&self, name: &str, args: Value) -> Result<Value> {
        let args = match args {
            Value::Null => json!({}),
            Value::Object(_) => args,
            _ => return Err(EngineError::args("arguments must be a JSON object")),
        };
        let mut st = lock(&self.state);
        crate::ext::import::pump(self, &mut st);
        let (name, mut args) = alias::translate(name, args, st.editor.document())?;
        numeric_keys(&mut args);
        if ENGINE_COMMANDS.iter().any(|c| c.name == name) || crate::ext::commands().any(|c| c.name == name) {
            return self.engine_command(&mut st, &name, &args);
        }
        if !Command::NAMES.contains(&name.as_str()) {
            return Err(EngineError::UnknownCommand(name));
        }
        let camera_only = matches!(name.as_str(), "camera.set" | "camera.set_active");
        let embedded = crate::textures::embed_command_path(&mut st, &name, &mut args);
        let out = st.editor.dispatch(&name, args)?;
        st.note(&out);
        st.journal_embedded(embedded);
        Ok(self.changed(&mut st, &out, camera_only))
    }

    /// Replaces the document (used by the CLI for files given on the command line).
    pub fn set_document(&self, doc: Document, path: Option<PathBuf>) {
        let mut st = lock(&self.state);
        self.install(&mut st, doc, path, Project::default());
    }

    /// Starts (or with `None` stops and deletes) the crash journal: one fsh-format session directory under `root`
    /// recording every history change, listed by `file.recover_list` after a crash. Returns the session directory.
    pub fn set_journal_root(&self, root: Option<PathBuf>) -> Result<Option<PathBuf>> {
        let mut st = lock(&self.state);
        if let Some(j) = st.journal.take() {
            j.close();
        }
        let Some(root) = root else { return Ok(None) };
        let j = CrashJournal::start(root, &st.editor, &st.kept, st.path.as_deref());
        if let Some(e) = j.error() {
            return Err(EngineError::File(format!("the crash journal could not start: {e}")));
        }
        let dir = j.dir().map(Path::to_path_buf);
        st.journal = Some(j);
        Ok(dir)
    }

    /// The session's change counters: `revision` (moves on every change, selection and camera included) and
    /// `content_revision` (moves on document changes other than camera moves, and on every document load). Both only
    /// grow. Transports put them in each reply's `meta` so a client notices changes made by other clients.
    pub fn revisions(&self) -> (u64, u64) {
        let st = lock(&self.state);
        (st.revision, st.content)
    }

    /// `revisions` as the `meta` object of a reply envelope.
    pub fn reply_meta(&self) -> Value {
        let (revision, content) = self.revisions();
        json!({"revision": revision, "content_revision": content})
    }

    /// A copy of the current document.
    pub fn document(&self) -> Document {
        lock(&self.state).editor.document().clone()
    }

    pub(crate) fn changed(&self, st: &mut State, out: &Outcome, camera_only: bool) -> Value {
        st.revision += 1;
        if !camera_only {
            st.content += 1;
        }
        st.last_reset = "none";
        st.last_region = None;
        let warnings = self.refresh_render(st, out.level, camera_only);
        let mut reply = json!({
            "ok": true,
            "name": out.name,
            "change": level_str(out.level),
            "reset": st.last_reset,
            "created": ids_json(&out.created),
            "merged": out.merged,
            "revision": st.revision,
            "dirty": st.editor.history().is_dirty(),
        });
        if let Some(RegionReset::Region { rect, cleared, total }) = st.last_region {
            reply["region"] = json!({
                "rect": rect.map(|r| json!([r.x0, r.y0, r.x1, r.y1])).unwrap_or(Value::Null),
                "cleared": cleared,
                "total": total,
            });
        }
        if !warnings.is_empty() {
            reply["warnings"] = json!(warnings);
        }
        if let (Some(Value::Object(extra)), Some(r)) = (out.command.as_ref().and_then(|c| c.answer()), reply.as_object_mut()) {
            for (k, v) in extra {
                r.entry(k).or_insert(v);
            }
        }
        reply
    }

    /// The time, in seconds, the viewport and renders show the animation at (`anim.seek`); `None` shows the stored
    /// values.
    pub fn time(&self) -> Option<f32> {
        lock(&self.state).editor.time()
    }

    /// Sets the evaluation time. When the document moves and the time differs, the viewport restarts as for a
    /// document change (render.status's revision moves, so the window fetches the new frame); the document, its
    /// history and `content_revision` stay as they are.
    pub(crate) fn time_changed(&self, st: &mut State, t: Option<f32>) -> Value {
        let before = st.editor.time();
        st.editor.set_time(t);
        let moved = before != st.editor.time() && st.editor.document().data().animation.moves();
        let level = if moved { ChangeLevel::Full } else { ChangeLevel::None };
        st.revision += 1;
        st.last_reset = "none";
        st.last_region = None;
        let warnings = self.refresh_render(st, level, false);
        let mut reply = json!({"ok": true, "change": level_str(level), "reset": st.last_reset, "revision": st.revision});
        if !warnings.is_empty() {
            reply["warnings"] = json!(warnings);
        }
        reply
    }

    fn target(st: &State) -> u32 {
        st.view.samples.unwrap_or(st.editor.document().render_settings().samples).max(1)
    }

    fn view_snapshot(st: &State) -> Arc<RenderSnapshot> {
        let snap = st.editor.snapshot();
        if st.view.width.is_none() && st.view.height.is_none() {
            return snap;
        }
        let mut s = (*snap).clone();
        if let Some(w) = st.view.width {
            s.render.width = w;
        }
        if let Some(h) = st.view.height {
            s.render.height = h;
        }
        Arc::new(s)
    }

    fn hdri_path(doc: &Document) -> Option<String> {
        match &doc.environment().source {
            EnvironmentSource::Hdri { path } if path != STUDIO_PATH => Some(path.clone()),
            _ => None,
        }
    }

    fn cached_env(st: &mut State, path: &str, warnings: &mut Vec<String>) -> Option<EnvImage> {
        if let Some((p, img)) = &st.env_cache {
            if p == path {
                return Some(img.clone());
            }
        }
        match load_env_image(path, &st.kept) {
            Ok(img) => {
                st.env_cache = Some((path.to_string(), img.clone()));
                Some(img)
            }
            Err(e) => {
                warnings.push(format!("{e}; the studio environment is used instead"));
                None
            }
        }
    }

    fn env_image(st: &mut State, warnings: &mut Vec<String>) -> Option<(String, Option<EnvImage>)> {
        let want = Self::hdri_path(st.editor.document());
        let key = want.clone().unwrap_or_default();
        if st.renderer_env.as_deref() == Some(key.as_str()) {
            return None;
        }
        st.renderer_env = Some(key.clone());
        let img = want.and_then(|p| Self::cached_env(st, &p, warnings));
        Some((key, img))
    }

    fn sync_ies(st: &mut State, held: &mut Held, snap: &RenderSnapshot, warnings: &mut Vec<String>) {
        let paths: Vec<String> = snap.lighting.ies.iter().map(|p| p.path.clone()).collect();
        if st.renderer_ies.as_ref() == Some(&paths) {
            return;
        }
        let (tables, w) = crate::ext::lighting::ies_tables(st, snap);
        warnings.extend(w);
        if held.set_ies(tables) {
            st.renderer_ies = Some(paths);
        }
    }

    fn request_ies(st: &mut State, snap: &RenderSnapshot, warnings: &mut Vec<String>) -> Option<Vec<Arc<fsh_scene::lighting::IesTable>>> {
        let paths: Vec<String> = snap.lighting.ies.iter().map(|p| p.path.clone()).collect();
        if st.renderer_ies.as_ref() == Some(&paths) {
            return None;
        }
        let (tables, w) = crate::ext::lighting::ies_tables(st, snap);
        warnings.extend(w);
        st.renderer_ies = Some(paths);
        Some(tables)
    }

    fn sync_env(st: &mut State, held: &mut Held, warnings: &mut Vec<String>) {
        if let Some((_, img)) = Self::env_image(st, warnings) {
            if let Some(r) = held.renderer() {
                r.set_environment_image(img);
            }
        }
    }

    fn build_env(st: &mut State, warnings: &mut Vec<String>) -> (String, Option<EnvImage>) {
        let want = Self::hdri_path(st.editor.document());
        let key = want.clone().unwrap_or_default();
        st.renderer_env = Some(key.clone());
        (key, want.and_then(|p| Self::cached_env(st, &p, warnings)))
    }

    fn request_renderer(&self, st: &mut State, warnings: &mut Vec<String>) {
        let snap = Self::view_snapshot(st);
        let (key, env) = Self::build_env(st, warnings);
        let textures = crate::textures::for_snapshot(st, &snap, warnings);
        st.renderer_ies = None;
        let ies = Self::request_ies(st, &snap, warnings).unwrap_or_default();
        self.render.request(Build::new(&st.device, snap, env, key).with_textures(textures).with_ies(ies));
    }

    fn update_request(&self, st: &mut State, warnings: &mut Vec<String>) -> bool {
        let snap = Self::view_snapshot(st);
        let env = Self::env_image(st, warnings);
        let pending = self.render.update_request(Arc::clone(&snap), env);
        if pending {
            let textures = crate::textures::for_snapshot(st, &snap, warnings);
            self.render.update_request_textures(textures);
            if let Some(ies) = Self::request_ies(st, &snap, warnings) {
                self.render.update_request_ies(ies);
            }
        }
        pending
    }

    pub(crate) fn refresh_render(&self, st: &mut State, level: ChangeLevel, camera_only: bool) -> Vec<String> {
        let mut warnings = Vec::new();
        st.png_cache = None;
        if level != ChangeLevel::None && self.render.building() && self.update_request(st, &mut warnings) {
            st.last_reset = "full";
            self.render.set_target(Self::target(st));
            return warnings;
        }
        if !self.render.has_renderer() {
            return warnings;
        }
        match level {
            ChangeLevel::None => {}
            ChangeLevel::Display => {
                st.last_reset = "display";
                let style = *st.editor.document().image_style();
                let mut held = self.render.hold();
                if let Some(r) = held.renderer() {
                    r.update_display(style);
                }
                held.redevelop();
            }
            ChangeLevel::Region => {
                let snap = Self::view_snapshot(st);
                let mut held = self.render.hold();
                let new_textures = crate::textures::sync(st, &mut held, &snap, &mut warnings);
                Self::sync_ies(st, &mut held, &snap, &mut warnings);
                let reset =match held.renderer().map(|r| r.update_region(&snap)) {
                    Some(Ok(_)) if new_textures => RegionReset::Full,
                    Some(Ok(r)) => r,
                    Some(Err(e)) => {
                        warnings.push(format!("the renderer kept the previous scene: {e}"));
                        RegionReset::Full
                    }
                    None => RegionReset::Full,
                };
                st.last_reset = if matches!(reset, RegionReset::Full) { "full" } else { "region" };
                st.last_region = Some(reset);
                if new_textures {
                    held.restarted_full();
                } else {
                    held.restarted();
                }
            }
            ChangeLevel::Full => {
                st.last_reset = "full";
                let snap = Self::view_snapshot(st);
                let mut held = self.render.hold();
                if camera_only {
                    if let Some(r) = held.renderer() {
                        r.update_camera(&snap.camera);
                    }
                } else {
                    Self::sync_env(st, &mut held, &mut warnings);
                    crate::textures::sync(st, &mut held, &snap, &mut warnings);
                    Self::sync_ies(st, &mut held, &snap, &mut warnings);
                    if let Some(r) = held.renderer() {
                        if let Err(e) = r.set_snapshot(snap) {
                            warnings.push(format!("the renderer kept the previous scene: {e}"));
                        }
                    }
                }
                held.restarted_full();
            }
        }
        if level != ChangeLevel::Display && !camera_only {
            self.return_to_gpu(st, &mut warnings);
        }
        self.render.set_target(Self::target(st));
        warnings
    }

    /// When a GPU is selected but the CPU draws because the GPU refused an earlier scene, and the scene now passes the
    /// refusal check, asks the render thread for the GPU again. Failed devices stay on the CPU.
    fn return_to_gpu(&self, st: &mut State, warnings: &mut Vec<String>) {
        if st.device == device::CPU || self.render.building() || self.render.failed().contains_key(&st.device) {
            return;
        }
        if self.render.engine().is_none_or(|(d, _)| d == st.device) {
            return;
        }
        if device::refusal(&st.device, &Self::view_snapshot(st)).is_none() {
            self.request_renderer(st, warnings);
        }
    }

    fn install(&self, st: &mut State, doc: Document, path: Option<PathBuf>, kept: Project) {
        let mut editor = Editor::new(doc);
        editor.history_mut().mark_saved();
        self.install_editor(st, editor, path, kept);
    }

    pub(crate) fn install_editor(&self, st: &mut State, editor: Editor, path: Option<PathBuf>, kept: Project) {
        if st.editor.history().is_dirty() {
            if let Some(j) = st.journal.as_mut() {
                j.keep_aside();
            }
        }
        st.editor = editor;
        st.path = path;
        st.kept = Project { document: Document::default(), ..kept };
        if let Some(j) = st.journal.as_mut() {
            j.restart(&st.editor, &st.kept, st.path.as_deref());
        }
        crate::ext::import::document_changed(st);
        st.revision += 1;
        st.content += 1;
        st.png_cache = None;
        st.renderer_env = None;
        let mut w = Vec::new();
        if self.render.building() && self.update_request(st, &mut w) {
            self.render.set_target(Self::target(st));
        } else if self.render.has_renderer() {
            let snap = Self::view_snapshot(st);
            let mut held = self.render.hold();
            Self::sync_env(st, &mut held, &mut w);
            crate::textures::sync(st, &mut held, &snap, &mut w);
            Self::sync_ies(st, &mut held, &snap, &mut w);
            if let Some(r) = held.renderer() {
                if r.set_snapshot(snap).is_err() {
                    held.set(None);
                }
            }
            held.restarted_full();
            drop(held);
            self.render.set_target(Self::target(st));
        }
    }

    fn engine_command(&self, st: &mut State, name: &str, args: &Value) -> Result<Value> {
        match name {
            "app.version" => Ok(json!({
                "app": "FormShot",
                "engine": "formshot-engine",
                "version": fsh_core::ENGINE_VERSION,
                "format_version": fsh_format::FORMAT_VERSION.to_string(),
                "renderer": "cpu",
                "templates": sample::TEMPLATES.iter().map(|t| t.0).collect::<Vec<_>>(),
            })),
            "app.catalogue" => Ok(catalogue_value()),
            "scene.summary" => {
                let path = st.path.as_ref().map(|p| p.to_string_lossy().into_owned());
                let mut v = summary(&st.editor, &DocInfo { path: path.as_deref(), revision: st.revision });
                v["content_revision"] = json!(st.content);
                let (queued, running, finished) = self.queue.counts();
                v["queue"] = json!({"queued": queued, "running": running, "finished": finished});
                Ok(v)
            }
            "selection.set" => {
                let ids: Vec<NodeId> = match args.get("ids") {
                    Some(Value::Array(a)) => a.iter().filter_map(key_of).map(NodeId::from_raw).collect(),
                    Some(v) => key_of(v).map(NodeId::from_raw).into_iter().collect(),
                    None => return Err(EngineError::args("selection.set needs ids")),
                };
                let mode: SelectMode = match args.get("mode") {
                    Some(m) => serde_json::from_value(m.clone()).map_err(|e| EngineError::args(format!("mode: {e}")))?,
                    None => SelectMode::Replace,
                };
                let level: Option<SelectionLevel> = match args.get("level") {
                    Some(l) => Some(serde_json::from_value(l.clone()).map_err(|e| EngineError::args(format!("level: {e}")))?),
                    None => None,
                };
                let (sel, doc) = st.editor.selection_mut();
                if let Some(l) = level {
                    sel.set_level(l);
                }
                sel.select(doc, &ids, mode);
                let now: Vec<u64> = sel.nodes().iter().map(|n| n.raw()).collect();
                st.revision += 1;
                Ok(json!({"ok": true, "change": "none", "selection": ids_json(&now), "revision": st.revision}))
            }
            "selection.clear" => {
                st.editor.selection_mut().0.clear();
                st.revision += 1;
                Ok(json!({"ok": true, "change": "none", "selection": [], "revision": st.revision}))
            }
            "history.undo" => {
                let out = st.editor.undo()?;
                st.note(&out);
                Ok(self.changed(st, &out, false))
            }
            "history.redo" => {
                let out = st.editor.redo()?;
                st.note(&out);
                Ok(self.changed(st, &out, false))
            }
            "history.abandon_group" => {
                let out = st.editor.abandon_group()?;
                st.note(&out);
                Ok(self.changed(st, &out, false))
            }
            "history.begin_group" => {
                let label = get_str(args, "label").unwrap_or("Group");
                st.editor.begin_group(label);
                st.note_begin(label);
                Ok(json!({"ok": true, "change": "none", "group_depth": st.editor.history().group_depth()}))
            }
            "history.end_group" => {
                st.editor.end_group()?;
                st.note_end();
                st.journal_embedded(false);
                st.revision += 1;
                Ok(json!({"ok": true, "change": "none", "group_depth": st.editor.history().group_depth(), "revision": st.revision}))
            }
            "history.barrier" => {
                st.editor.barrier();
                st.note_barrier();
                Ok(json!({"ok": true, "change": "none"}))
            }
            "camera.frame" => {
                let margin = get_f32(args, "margin")?.unwrap_or(1.1).max(0.1);
                let values = frame_values(st.editor.document(), margin)?;
                let index = st.editor.document().active_camera_index();
                let out = st.editor.dispatch("camera.set", json!({"index": index, "values": values}))?;
                st.note(&out);
                Ok(self.changed(st, &out, true))
            }
            "file.new" => {
                let template = get_str(args, "template").filter(|t| !t.is_empty());
                let title = get_str(args, "title").filter(|t| !t.is_empty()).unwrap_or("Untitled");
                let doc = sample::build(template, title)?;
                let path = get_str(args, "path").filter(|p| !p.is_empty()).map(PathBuf::from);
                self.install(st, doc, path, Project::default());
                self.render.clear_frame();
                Ok(json!({"ok": true, "change": "full", "title": title, "template": template.unwrap_or("empty-studio"), "revision": st.revision}))
            }
            "file.open" => {
                let path = PathBuf::from(get_str(args, "path").ok_or_else(|| EngineError::args("file.open needs path"))?);
                if is_model(&path) {
                    let doc = sample::build(None, &title_from(&path))?;
                    self.install(st, doc, None, Project::default());
                    let reply = self.import(st, &path, args, Some(true))?;
                    st.editor.history_mut().mark_saved();
                    self.render.clear_frame();
                    return Ok(json!({"ok": true, "change": "full", "title": title_from(&path), "path": Value::Null, "import": reply, "revision": st.revision}));
                }
                let (project, report) = fsh_format::load_file(&path)?;
                let doc = project.document.clone();
                let title = doc.info().name.clone();
                self.install(st, doc, Some(path.clone()), project);
                self.render.clear_frame();
                Ok(json!({
                    "ok": true, "change": "full", "title": title, "path": path.to_string_lossy(),
                    "format_version": report.version.to_string(), "warnings": report.warnings, "migrations": report.migrations,
                    "revision": st.revision,
                }))
            }
            "file.save" => {
                let path = match get_str(args, "path").filter(|p| !p.is_empty()) {
                    Some(p) => PathBuf::from(p),
                    None => st.path.clone().ok_or_else(|| EngineError::state("the document has no path yet: give file.save a path"))?,
                };
                let mut project = Project {
                    document: st.editor.document().clone(),
                    textures: st.kept.textures.clone(),
                    preview_png: st.kept.preview_png.clone(),
                    preserved: st.kept.preserved.clone(),
                };
                if let Some(f) = self.render.frame() {
                    if let Ok(png) = fsh_io::write_png_rgba8(f.image.width, f.image.height, &f.image.rgba8) {
                        project.preview_png = Some(png);
                    }
                }
                let bytes = fsh_format::save_bytes(&project, &SaveOptions::default())?;
                write_file(&path, &bytes)?;
                st.kept.preview_png = project.preview_png;
                st.editor.history_mut().mark_saved();
                st.path = Some(path.clone());
                if st.editor.history().group_depth() == 0 {
                    if let Some(j) = st.journal.as_mut() {
                        j.restart(&st.editor, &st.kept, st.path.as_deref());
                    }
                }
                st.revision += 1;
                Ok(json!({"ok": true, "change": "none", "path": path.to_string_lossy(), "bytes": bytes.len(), "revision": st.revision}))
            }
            "file.import" => {
                let path = PathBuf::from(get_str(args, "path").ok_or_else(|| EngineError::args("file.import needs path"))?);
                let frame = get_bool(args, "frame");
                self.import(st, &path, args, frame)
            }
            "file.close" => {
                let doc = sample::build(None, "Untitled")?;
                self.render.stop();
                self.install(st, doc, None, Project::default());
                self.render.clear_frame();
                Ok(json!({"ok": true, "change": "full", "revision": st.revision}))
            }
            "file.export_image" => {
                let path = PathBuf::from(get_str(args, "path").ok_or_else(|| EngineError::args("file.export_image needs path"))?);
                let format = picture_format(&path, get_str(args, "format"))?;
                let (image, samples) = if get_bool(args, "denoise").unwrap_or(false) {
                    self.render.denoised(crate::render::viewport_denoise(st.editor.document().render_settings()))?.ok_or_else(|| EngineError::state("nothing rendered yet: run render.start first"))?
                } else {
                    let f = self.render.frame().ok_or_else(|| EngineError::state("nothing rendered yet: run render.start first"))?;
                    ((*f.image).clone(), f.samples)
                };
                let bytes = encode_image(&image, format)?;
                write_file(&path, &bytes)?;
                Ok(json!({"ok": true, "change": "none", "path": path.to_string_lossy(), "format": format, "width": image.width, "height": image.height, "samples": samples, "bytes": bytes.len()}))
            }
            "file.export_model" => {
                let path = get_str(args, "path").ok_or_else(|| EngineError::args("file.export_model needs path"))?;
                let routed = json!({"path": path, "format": "glb"});
                crate::ext::dispatch(self, st, "export.model", &routed).unwrap_or_else(|| Err(EngineError::state("export.model is not registered")))
            }
            "file.snapshot" => {
                let project = Project {
                    document: st.editor.document().clone(),
                    textures: st.kept.textures.clone(),
                    preview_png: None,
                    preserved: st.kept.preserved.clone(),
                };
                let bytes = fsh_format::save_bytes(&project, &SaveOptions::default())?;
                Ok(json!({"ok": true, "change": "none", "fshot_b64": base64(&bytes), "bytes": bytes.len(), "revision": st.revision, "content_revision": st.content}))
            }
            "render.start" => self.render_start(st, args),
            "render.status" => {
                self.render.pump();
                Ok(self.status(st))
            }
            "render.frame" => self.frame(st, get_bool(args, "denoise").unwrap_or(false)),
            "render.stop" => {
                self.render.stop();
                Ok(self.status(st))
            }
            "render.develop" => {
                let style = *st.editor.document().image_style();
                let mut held = self.render.hold();
                if let Some(r) = held.renderer() {
                    r.update_display(style);
                }
                held.redevelop();
                drop(held);
                st.png_cache = None;
                Ok(json!({"ok": true, "change": "display"}))
            }
            "render.still" => {
                let opts = still_options(args)?;
                let report = self.still_locked(st, &opts, &mut |_, _| {})?;
                Ok(still_json(&report))
            }
            "view.bounds" => {
                let nodes = view::node_list(st.editor.document(), args)?;
                let snap = st.editor.snapshot();
                let b = view::bounds(st.editor.document(), &snap, nodes.as_deref())?;
                Ok(view::bounds_json(&b))
            }
            "file.recover_list" => {
                let Some(j) = st.journal.as_ref() else {
                    return Ok(json!({"sessions": [], "journal": null, "note": "this engine session keeps no crash journal"}));
                };
                let found = fsh_format::recover(j.root())?;
                let sessions: Vec<Value> = found
                    .iter()
                    .map(|s| {
                        json!({
                            "session": s.id, "project": s.project, "app_version": s.app_version,
                            "started_ms": s.started_ms, "modified_ms": s.modified_ms, "commands": s.commands,
                            "journal_error": s.journal_error,
                        })
                    })
                    .collect();
                let own = j.dir().map(|d| d.to_string_lossy().into_owned());
                Ok(json!({"sessions": sessions, "journal": {"root": j.root().to_string_lossy(), "session": own, "error": j.error()}}))
            }
            "file.recover" => {
                let id = get_str(args, "session").ok_or_else(|| EngineError::args("file.recover needs session (an id from file.recover_list)"))?;
                let root = st.journal.as_ref().map(|j| j.root().to_path_buf()).ok_or_else(|| EngineError::state("this engine session keeps no crash journal"))?;
                let found = fsh_format::recover(&root)?;
                let crashed = found.into_iter().find(|s| s.id == id).ok_or_else(|| EngineError::state(format!("no recoverable session \"{id}\"")))?;
                let rec = crashed.recover()?;
                let strategy = match &rec.strategy {
                    fsh_format::RecoveryStrategy::Journal { entries } => json!({"kind": "journal", "entries": entries}),
                    fsh_format::RecoveryStrategy::SnapshotAndJournal { slot, entries } => json!({"kind": "snapshot_and_journal", "slot": slot, "entries": entries}),
                    fsh_format::RecoveryStrategy::Snapshot { slot } => json!({"kind": "snapshot", "slot": slot}),
                };
                let path = crashed.project.clone().map(PathBuf::from);
                let kept = Project { textures: rec.textures, preserved: fsh_format::Preserved { sources: rec.sources, ..Default::default() }, ..Project::default() };
                let commands = crashed.commands;
                self.install_editor(st, rec.editor, path, kept);
                self.render.clear_frame();
                let discarded = crashed.discard().is_ok();
                Ok(json!({
                    "ok": true, "change": "full", "session": id, "strategy": strategy, "notes": rec.notes,
                    "commands": commands, "discarded": discarded, "title": st.editor.document().info().name,
                    "dirty": st.editor.history().is_dirty(), "undo_depth": st.editor.history().depth(), "revision": st.revision,
                }))
            }
            "render.interaction" => {
                let active = get_bool(args, "active").ok_or_else(|| EngineError::args("render.interaction needs active (true or false)"))?;
                self.render.set_interaction(active);
                Ok(self.status(st))
            }
            "render.viewport" => {
                let quality = match get_str(args, "quality") {
                    None => None,
                    Some("smooth") => Some(0.016),
                    Some("balanced") => Some(crate::render::DEFAULT_BUDGET),
                    Some("sharp") => Some(0.066),
                    Some(other) => return Err(EngineError::args(format!("unknown quality \"{other}\" (smooth, balanced or sharp)"))),
                };
                let budget = get_f32(args, "budget_ms")?.map(|ms| ms as f64 / 1000.0).or(quality);
                self.render.set_viewport(budget, get_bool(args, "adaptive"));
                Ok(self.status(st))
            }
            "render.region" => {
                let rect = if get_bool(args, "clear").unwrap_or(false) {
                    None
                } else {
                    let need = |k: &str| {
                        get_f32(args, k)?
                            .filter(|v| v.is_finite())
                            .ok_or_else(|| EngineError::args(format!("render.region needs {k} (a fraction of the image), or clear: true")))
                    };
                    let (x, y) = (need("x")?.clamp(0.0, 1.0), need("y")?.clamp(0.0, 1.0));
                    let (w, h) = (need("width")?.clamp(0.0, 1.0 - x), need("height")?.clamp(0.0, 1.0 - y));
                    if w <= 0.0 || h <= 0.0 {
                        return Err(EngineError::args("render.region needs a width and height above 0"));
                    }
                    Some([x, y, w, h])
                };
                let note = self.render.set_region(rect);
                st.png_cache = None;
                let mut v = self.status(st);
                v["ok"] = json!(true);
                v["change"] = json!("none");
                v["applied"] = json!(rect.is_none() || note.is_none());
                Ok(v)
            }
            "render.devices" => {
                let list: Vec<Value> = device::devices(st.threads, &self.render.failed()).iter().map(device::DeviceInfo::json).collect();
                let active = self.render.engine().map(|(d, _)| d).unwrap_or_else(|| st.device.clone());
                Ok(json!({"devices": list, "current": st.device, "active": active}))
            }
            "render.set_device" => {
                let id = get_str(args, "id").ok_or_else(|| EngineError::args("render.set_device needs id"))?.to_string();
                self.set_device(st, &id)
            }
            "scene.meshes" => {
                let State { editor, mesh_view, .. } = st;
                Ok(mesh_view.listing(editor))
            }
            "scene.mesh_data" => {
                let key = args.get("key").and_then(key_of).ok_or_else(|| EngineError::args("scene.mesh_data needs key"))?;
                crate::meshes::mesh_data(st.editor.document(), key)
            }
            "view.pick" => {
                let need = |k: &str| get_f32(args, k)?.ok_or_else(|| EngineError::args(format!("view.pick needs {k}")));
                let (x, y, w, h) = (need("x")?, need("y")?, need("width")?, need("height")?);
                let snap = st.editor.snapshot();
                let State { editor, picks, .. } = st;
                view::pick(editor.document(), &snap, picks, x, y, w, h)
            }
            "view.frame" => {
                let fill = get_f32(args, "fill")?.unwrap_or(0.8);
                let doc = st.editor.document();
                let nodes = view::node_list(doc, args)?;
                let snap = st.editor.snapshot();
                let b = view::bounds(doc, &snap, nodes.as_deref())?;
                let aspect = match (get_f32(args, "width")?, get_f32(args, "height")?) {
                    (Some(w), Some(h)) if w >= 1.0 && h >= 1.0 => w / h,
                    _ => doc.render_settings().aspect(),
                };
                let values = view::frame_values(doc.active_camera(), &b, fill, aspect);
                let index = doc.active_camera_index();
                st.editor.barrier();
                st.note_barrier();
                let out = st.editor.dispatch("camera.set", json!({"index": index, "values": values}))?;
                st.note(&out);
                st.editor.barrier();
                st.note_barrier();
                let mut reply = self.changed(st, &out, true);
                reply["name"] = json!("view.frame");
                reply["camera"] = serde_json::to_value(st.editor.document().active_camera()).unwrap_or(Value::Null);
                reply["bounds"] = view::bounds_json(&b);
                Ok(reply)
            }
            other => crate::ext::dispatch(self, st, other, args).unwrap_or_else(|| Err(EngineError::UnknownCommand(other.to_string()))),
        }
    }

    pub(crate) fn import(&self, st: &mut State, path: &Path, args: &Value, frame: Option<bool>) -> Result<Value> {
        if crate::ext::cad::is_cad(path) {
            return crate::ext::cad::import(self, st, path, args, frame);
        }
        crate::ext::import::import_now(self, st, path, args, frame)
    }

    fn render_start(&self, st: &mut State, args: &Value) -> Result<Value> {
        let clamp = |v: Option<u32>| v.map(|x| x.clamp(1, MAX_PREVIEW_SIDE));
        let mut view = st.view;
        let (w, h) = (clamp(get_u32(args, "width")?), clamp(get_u32(args, "height")?));
        if w.is_some() || h.is_some() {
            view.width = w;
            view.height = h;
        }
        if let Some(s) = get_u32(args, "samples")? {
            view.samples = Some(s.max(1));
        }
        let changed = view != st.view;
        st.view = view;
        let mut warnings = Vec::new();
        if !self.render.active() {
            self.request_renderer(st, &mut warnings);
        } else if changed && !(self.render.building() && self.update_request(st, &mut warnings)) {
            let snap = Self::view_snapshot(st);
            let mut held = self.render.hold();
            if let Some(r) = held.renderer() {
                r.set_snapshot(snap)?;
            }
            held.restarted_full();
        } else if !self.render.building() {
            let snap = Self::view_snapshot(st);
            let mut held = self.render.hold();
            let ies = st.renderer_ies.is_none() && !snap.lighting.ies.is_empty();
            if ies {
                Self::sync_ies(st, &mut held, &snap, &mut warnings);
            }
            if crate::textures::sync(st, &mut held, &snap, &mut warnings) || ies {
                held.restarted_full();
            }
        }
        self.render.start(Self::target(st));
        st.png_cache = None;
        let mut s = self.status(st);
        if !warnings.is_empty() {
            s["warnings"] = json!(warnings);
        }
        Ok(s)
    }

    fn device_info(&self, st: &State, id: &str) -> device::DeviceInfo {
        let all = device::devices(st.threads, &self.render.failed());
        all.iter().find(|d| d.id == id).cloned().unwrap_or_else(|| device::cpu_device(st.threads))
    }

    /// Resolves a device id as `render.set_device` and `render.still` take it: the device to select, and the note
    /// when the CPU must render instead.
    fn resolve_device(&self, st: &State, id: &str) -> Result<(String, Option<String>)> {
        let failed = self.render.failed();
        let all = device::devices(st.threads, &failed);
        let wanted = if id == "gpu" { device::preferred_gpu(&failed) } else { Some(id.to_string()) };
        Ok(match wanted.as_deref().and_then(|w| all.iter().find(|d| d.id == w)) {
            Some(d) if d.available => (d.id.clone(), None),
            Some(d) => (device::CPU.to_string(), Some(device::fallback_note(&d.id, d.reason.as_deref().unwrap_or("it is not available")))),
            None if id == "gpu" => (device::CPU.to_string(), Some(device::NO_GPU.to_string())),
            None if id.starts_with("gpu:") => (device::CPU.to_string(), Some(device::fallback_note(id, "there is no such adapter"))),
            None => {
                let ids: Vec<&str> = all.iter().map(|d| d.id.as_str()).collect();
                return Err(EngineError::args(format!("unknown device \"{id}\" (this machine offers {}, or gpu for the best)", ids.join(", "))));
            }
        })
    }

    fn set_device(&self, st: &mut State, id: &str) -> Result<Value> {
        let (chosen, mut note) = self.resolve_device(st, id)?;
        let snap = Self::view_snapshot(st);
        if chosen != device::CPU {
            if let Some(why) = device::refusal(&chosen, &snap) {
                note = Some(device::fallback_note(&chosen, &format!("the GPU engine refuses this scene: {why}")));
            }
        }
        let switched = chosen != st.device;
        st.device = chosen.clone();
        let mut warnings = Vec::new();
        if switched && self.render.active() {
            self.request_renderer(st, &mut warnings);
            st.png_cache = None;
        }
        let effective = if note.is_some() { device::CPU.to_string() } else { chosen.clone() };
        let info = self.device_info(st, &effective);
        let mut reply = json!({
            "ok": true, "change": if switched { "full" } else { "none" }, "device": info.id, "backend": info.backend,
            "name": info.name, "selected": chosen, "requested": id, "pending": self.render.building(),
        });
        if let Some(n) = note {
            reply["note"] = json!(n);
        }
        if !warnings.is_empty() {
            reply["warnings"] = json!(warnings);
        }
        Ok(reply)
    }

    fn status(&self, st: &State) -> Value {
        let s = self.render.status();
        let mut v = json!({
            "state": s.state.as_str(),
            "running": matches!(s.state, crate::render::RenderState::Running),
            "samples": s.samples,
            "samples_done": s.samples,
            "target": s.target,
            "width": s.width,
            "height": s.height,
            "revision": st.revision,
        });
        let (device, backend) = self.render.engine().unwrap_or_else(|| {
            let id = self.render.requested_device().unwrap_or_else(|| st.device.clone());
            let info = self.device_info(st, &id);
            (info.id, info.backend)
        });
        v["device"] = json!(device);
        v["backend"] = json!(backend);
        v["selected"] = json!(st.device);
        v["preparing"] = json!(s.preparing);
        v["job"] = json!(s.job);
        v["regime"] = json!(s.regime());
        v["resolution_scale"] = crate::util::num(s.scale);
        v["budget_ms"] = json!((s.budget * 1000.0).round());
        v["adaptive"] = json!(s.adaptive);
        v["textures"] = st.textures.status();
        v["denoiser"] = crate::ext::denoise::status_note();
        if let Some(l) = s.live {
            v["rays"] = json!(l.rays);
            v["seconds"] = json!(l.seconds);
            v["passes"] = json!(l.passes);
            v["min_samples"] = json!(l.min_samples);
            v["max_samples"] = json!(l.max_samples);
            v["converged_fraction"] = crate::util::num(l.converged);
        }
        let (region, region_note) = self.render.region();
        v["region"] = match region {
            Some([x, y, w, h]) => json!({
                "x": crate::util::num(x), "y": crate::util::num(y), "width": crate::util::num(w), "height": crate::util::num(h),
                "active": region_note.is_none(),
            }),
            None => Value::Null,
        };
        if let Some(n) = region_note.filter(|_| region.is_some()) {
            v["region_note"] = json!(n);
        }
        if let Some(n) = self.render.note() {
            v["note"] = json!(n);
        }
        if let Some(e) = self.render.error() {
            v["error"] = json!(e);
        }
        v
    }

    fn frame(&self, st: &mut State, denoise: bool) -> Result<Value> {
        self.render.pump();
        let job = self.render.job();
        let none = json!({"png_base64": null, "width": 0, "height": 0, "samples": 0, "denoised": false, "job": job});
        let Some(f) = self.render.frame() else {
            return Ok(none);
        };
        if denoise {
            let options = crate::render::viewport_denoise(st.editor.document().render_settings());
            return match self.render.denoised(options)? {
                Some((img, samples)) => {
                    let png = fsh_io::write_png_rgba8(img.width, img.height, &img.rgba8)?;
                    Ok(json!({"png_base64": base64(&png), "width": img.width, "height": img.height, "samples": samples, "denoised": true, "job": job}))
                }
                None => Ok(none),
            };
        }
        let encoded = match &st.png_cache {
            Some((serial, s)) if *serial == f.serial => Arc::clone(s),
            _ => {
                let png = fsh_io::write_png_rgba8(f.image.width, f.image.height, &f.image.rgba8)?;
                let s = Arc::new(base64(&png));
                st.png_cache = Some((f.serial, Arc::clone(&s)));
                s
            }
        };
        Ok(json!({"png_base64": encoded.as_str(), "width": f.image.width, "height": f.image.height, "samples": f.samples, "denoised": false, "serial": f.serial, "job": f.job}))
    }

    /// Renders the document to a file and waits; `progress(done, target)` is called after every pass.
    pub fn render_still(&self, opts: &StillOptions, progress: &mut dyn FnMut(u32, u32)) -> Result<StillReport> {
        let mut st = lock(&self.state);
        self.still_locked(&mut st, opts, progress)
    }

    fn still_locked(&self, st: &mut State, opts: &StillOptions, progress: &mut dyn FnMut(u32, u32)) -> Result<StillReport> {
        let format = picture_format(&opts.path, opts.format.as_deref())?;
        let doc = st.editor.document();
        let mut snap = (*st.editor.snapshot()).clone();
        if let Some(w) = opts.width {
            snap.render.width = w;
        }
        if let Some(h) = opts.height {
            snap.render.height = h;
        }
        if let Some(s) = opts.seed {
            snap.render.seed = s;
        }
        if let Some(e) = opts.exposure {
            snap.image.exposure = e;
        }
        if let Some(t) = opts.tone_map {
            snap.image.tone_map = t;
        }
        if opts.transparent {
            snap.environment.background = BackgroundMode::Transparent;
        }
        let target = opts.samples.unwrap_or(doc.render_settings().samples).max(1);
        let denoise = opts.denoise.unwrap_or(doc.render_settings().denoise);
        let threads = opts.threads.unwrap_or(st.threads);
        let mut warnings = Vec::new();
        let env = Self::hdri_path(doc).and_then(|p| Self::cached_env(st, &p, &mut warnings));
        let textures = crate::textures::for_snapshot(st, &snap, &mut warnings);
        let (ies, ies_warnings) = crate::ext::lighting::ies_tables(st, &snap);
        warnings.extend(ies_warnings);
        let job = StillJob { device: st.device.clone(), snapshot: Arc::new(snap), env, textures, ies, threads, target, denoise };
        let out = if self.render.threaded() {
            let (tx, rx) = mpsc::channel::<StillMessage>();
            self.render.on_render_thread(move |failed| {
                let step = tx.clone();
                let result = job.run(failed, &mut |d, t| {
                    let _ = step.send(StillMessage::Progress(d, t));
                });
                let _ = tx.send(StillMessage::Done(Box::new(result)));
            });
            loop {
                match rx.recv() {
                    Ok(StillMessage::Progress(d, t)) => progress(d, t),
                    Ok(StillMessage::Done(r)) => break *r,
                    Err(_) => break Err(EngineError::state("the render thread stopped during the still render")),
                }
            }
        } else {
            self.render.with_failed(|failed| job.run(failed, progress))
        }?;
        let bytes = encode_image(&out.image, format)?;
        write_file(&opts.path, &bytes)?;
        Ok(StillReport {
            path: opts.path.clone(),
            format,
            width: out.image.width,
            height: out.image.height,
            samples: out.samples,
            rays: out.rays,
            seconds: out.seconds,
            build_seconds: out.build_seconds,
            denoised: denoise,
            bytes: bytes.len(),
            warnings,
            device: out.device,
            backend: out.backend,
            note: out.note,
        })
    }
}

enum StillMessage {
    Progress(u32, u32),
    Done(Box<Result<StillOut>>),
}

struct StillOut {
    image: Image,
    samples: u32,
    rays: u64,
    seconds: f64,
    build_seconds: f64,
    device: String,
    backend: String,
    note: Option<String>,
}

/// One blocking still render, run where renderers are made: the render thread, or the only thread.
struct StillJob {
    device: String,
    snapshot: Arc<RenderSnapshot>,
    env: Option<EnvImage>,
    textures: Option<fsh_scene::fsh_materials::TextureSet>,
    ies: Vec<Arc<fsh_scene::lighting::IesTable>>,
    threads: usize,
    target: u32,
    denoise: bool,
}

impl StillJob {
    fn passes(&self, r: &mut dyn PreviewRenderer, progress: &mut dyn FnMut(u32, u32)) -> Result<(Image, u32, u64, f64)> {
        let never = AtomicBool::new(false);
        let mut rays = 0u64;
        let t1 = Moment::now();
        while r.stats().samples < self.target {
            let done = r.stats().samples;
            let n = (self.target - done).min(if done < 4 { 1 } else { 8 });
            rays += r.render_pass(n, &never)?.rays;
            progress(r.stats().samples, self.target);
        }
        let seconds = t1.elapsed().as_secs_f64();
        let image = crate::ext::output::denoise::still_develop(r, &self.snapshot, self.denoise)?;
        Ok((image, r.stats().samples, rays.max(r.stats().rays), seconds))
    }

    fn run(self, failed: &mut device::Failed, progress: &mut dyn FnMut(u32, u32)) -> Result<StillOut> {
        let t0 = Moment::now();
        let opened = device::open(&self.device, Arc::clone(&self.snapshot), self.env.clone(), self.threads, failed)?;
        let mut note = opened.note;
        let mut r = opened.renderer;
        if self.textures.is_some() {
            r.set_textures(self.textures.clone());
        }
        if !self.ies.is_empty() {
            r.set_ies(self.ies.clone());
        }
        let mut build_seconds = t0.elapsed().as_secs_f64();
        let (image, samples, rays, seconds) = match self.passes(r.as_mut(), progress) {
            Ok(done) => done,
            Err(e) if r.device() != device::CPU => {
                note = Some(device::failure_note(r.device(), &e, failed));
                let t0 = Moment::now();
                r = device::cpu(Arc::clone(&self.snapshot), self.env.clone(), self.threads)?;
                if self.textures.is_some() {
                    r.set_textures(self.textures.clone());
                }
                if !self.ies.is_empty() {
                    r.set_ies(self.ies.clone());
                }
                build_seconds += t0.elapsed().as_secs_f64();
                self.passes(r.as_mut(), progress)?
            }
            Err(e) => return Err(e),
        };
        Ok(StillOut { image, samples, rays, seconds, build_seconds, device: r.device().to_string(), backend: r.backend().to_string(), note })
    }
}

/// The JSON form of a still report.
pub fn still_json(r: &StillReport) -> Value {
    json!({
        "ok": true,
        "change": "none",
        "path": r.path.to_string_lossy(),
        "format": r.format,
        "width": r.width,
        "height": r.height,
        "samples": r.samples,
        "rays": r.rays,
        "seconds": r.seconds,
        "build_seconds": r.build_seconds,
        "denoised": r.denoised,
        "bytes": r.bytes,
        "warnings": r.warnings,
        "device": r.device,
        "backend": r.backend,
        "note": r.note,
    })
}

/// The text form of an OpenColorIO display transform that `parse_tone_map` reads.
pub const OCIO_TONE_MAP_FORM: &str = "ocio:<config.ocio>[#<display>[#<view>[#<look>,<look>...]]]";

/// Parses a tone map name as the CLI and `render.still` accept it: a built-in name, `ocio:` followed by a config path
/// and optionally `#display`, `#view` and `#look,look` (empty parts take the config's defaults), or the JSON object
/// form `{"ocio": {"config", "display", "view", "looks"}}`.
pub fn parse_tone_map(s: &str) -> Result<ToneMap> {
    if s.trim_start().starts_with('{') {
        let v: Value = serde_json::from_str(s).map_err(|e| EngineError::args(format!("tone map: not JSON: {e}")))?;
        return tone_map_value(&v);
    }
    if let Some(rest) = s.strip_prefix("ocio:") {
        let mut parts = rest.splitn(4, '#');
        let config = parts.next().unwrap_or_default();
        let display = parts.next().unwrap_or_default();
        let view = parts.next().unwrap_or_default();
        let looks: Vec<&str> = parts.next().map(|l| l.split(',').map(str::trim).filter(|l| !l.is_empty()).collect()).unwrap_or_default();
        return tone_map_value(&json!({"ocio": {"config": config, "display": display, "view": view, "looks": looks}}));
    }
    Ok(match s {
        "neutral" | "pbr_neutral" => ToneMap::Neutral,
        "agx" => ToneMap::Agx,
        "aces" => ToneMap::Aces,
        "srgb" | "standard" | "clamp" => ToneMap::Srgb,
        "raw" | "linear" => ToneMap::Raw,
        other => return Err(EngineError::args(format!("unknown tone map \"{other}\" (neutral, agx, aces, srgb, raw or {OCIO_TONE_MAP_FORM})"))),
    })
}

/// A `tone_map` argument: a string `parse_tone_map` reads or the `{"ocio": {...}}` object `image.set` takes.
pub fn tone_map_value(v: &Value) -> Result<ToneMap> {
    let t = match v {
        Value::String(s) => return parse_tone_map(s),
        Value::Object(_) => serde_json::from_value::<ToneMap>(v.clone()).map_err(|e| EngineError::args(format!("tone map: {e}")))?,
        _ => return Err(EngineError::args("tone_map must be a name or an {\"ocio\": {...}} object")),
    };
    if let ToneMap::Ocio(o) = t {
        if o.spec().config.trim().is_empty() {
            return Err(EngineError::args(format!("an OpenColorIO tone map must name a config file ({OCIO_TONE_MAP_FORM})")));
        }
    }
    Ok(t)
}

fn still_options(args: &Value) -> Result<StillOptions> {
    Ok(StillOptions {
        path: PathBuf::from(get_str(args, "path").ok_or_else(|| EngineError::args("render.still needs path"))?),
        format: get_str(args, "format").map(str::to_string),
        width: get_u32(args, "width")?,
        height: get_u32(args, "height")?,
        samples: get_u32(args, "samples")?,
        seed: get_u32(args, "seed")?,
        threads: get_u32(args, "threads")?.map(|t| t as usize),
        denoise: get_bool(args, "denoise"),
        exposure: get_f32(args, "exposure")?,
        tone_map: args.get("tone_map").filter(|v| !v.is_null()).map(tone_map_value).transpose()?,
        transparent: get_bool(args, "transparent").unwrap_or(false),
    })
}

/// Camera position and target that fit every visible part, keeping the active camera's direction.
pub(crate) fn frame_values(doc: &Document, margin: f32) -> Result<Value> {
    let snap = fsh_scene::flatten(doc);
    if snap.bounds.is_empty() || snap.instances.is_empty() {
        return Err(EngineError::state("nothing visible to frame"));
    }
    let cam = doc.active_camera();
    let centre = snap.bounds.centroid();
    let radius = (snap.bounds.diagonal().length() * 0.5).max(1.0e-3);
    let dir = (cam.position - cam.target).try_normalize().unwrap_or(Vec3::new(0.45, 0.35, 0.82).normalize());
    let aspect = doc.render_settings().aspect();
    let half = 0.5 * cam.horizontal_fov().min(cam.vertical_fov(aspect));
    let dist = radius * margin / half.sin().max(1.0e-3);
    let position = centre + dir * dist;
    Ok(json!({"position": vec3_json(position), "target": vec3_json(centre)}))
}
