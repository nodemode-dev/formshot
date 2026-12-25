//! What a queued job asks for: its scene, camera, settings and output, read from render.queue_add's arguments.
#![cfg_attr(target_arch = "wasm32", allow(dead_code))]

use super::naming;
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_f32, get_str, get_u32};
use fsh_format::Project;
use fsh_io::write::{
    Alpha, Depth, ExrCompression, ExrOptions, JpegOptions, PngOptions, Precision, PsdCompression, PsdOptions, TiffCompression, TiffOptions,
    TiffSample, WriteOptions,
};
use fsh_render_cpu::{EnvImage, STUDIO_PATH};
use fsh_scene::fsh_materials::TextureSet;
use fsh_scene::lighting::IesTable;
use fsh_scene::{BackgroundMode, Document, Editor, EnvironmentSource, RenderSnapshot};
use serde_json::{json, Map, Value};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;

const MAX_SIDE: u32 = 16384;
const MAX_SAMPLES: u32 = 1 << 20;

/// Settings a job changes on its scene; `None` keeps the document's.
#[derive(Clone, Debug, Default)]
pub(crate) struct Overrides {
    pub width: Option<u32>,
    pub height: Option<u32>,
    pub samples: Option<u32>,
    pub seed: Option<u32>,
    pub passes: Option<Value>,
    pub ao_distance: Option<f32>,
    pub denoise: Option<bool>,
    pub transparent: Option<bool>,
}

/// Where the files go and how they are encoded.
#[derive(Clone, Debug)]
pub(crate) struct Output {
    pub options: WriteOptions,
    pub alpha: Option<bool>,
    pub overwrite: bool,
    pub folder: PathBuf,
    pub name: String,
    pub frame: u32,
    pub tokens: BTreeMap<&'static str, String>,
    /// Measurements drawn into the beauty: world-space shapes as `ext::measure::drawing` makes them.
    pub measure: Option<String>,
}

/// A scene ready to render: snapshot with the job's camera and settings, its pictures, and what the list shows.
#[derive(Clone)]
pub(crate) struct Prepared {
    pub snapshot: Arc<RenderSnapshot>,
    pub env: Option<EnvImage>,
    pub textures: Option<TextureSet>,
    pub ies: Vec<Arc<IesTable>>,
    pub samples: u32,
    pub denoise: bool,
    pub camera_index: usize,
    pub camera_name: String,
    pub title: String,
    pub warnings: Vec<String>,
}

/// The scene of a job: taken from the current document when it was queued, or read from a project when it starts.
#[derive(Clone)]
pub(crate) enum Source {
    Ready(Box<Prepared>),
    Project(PathBuf),
}

fn bad(m: impl Into<String>) -> EngineError {
    EngineError::args(m.into())
}

pub(crate) fn format_name(o: &WriteOptions) -> &'static str {
    match o {
        WriteOptions::Png(_) => "png",
        WriteOptions::Jpeg(_) => "jpeg",
        WriteOptions::Tiff(_) => "tiff",
        WriteOptions::Exr(_) => "exr",
        WriteOptions::Psd(_) => "psd",
    }
}

fn depth(args: &Value) -> Result<Depth> {
    match get_u32(args, "depth")? {
        None | Some(8) => Ok(Depth::Eight),
        Some(16) => Ok(Depth::Sixteen),
        Some(d) => Err(bad(format!("depth must be 8 or 16, got {d}"))),
    }
}

fn compression<'a>(args: &'a Value, allowed: &[&str], format: &str) -> Result<Option<&'a str>> {
    match get_str(args, "compression") {
        None => Ok(None),
        Some(c) if allowed.contains(&c) => Ok(Some(c)),
        Some(c) => Err(bad(format!("compression \"{c}\" is not one of {} for {format}", allowed.join(", ")))),
    }
}

/// The write options of `format` with the job's choices over the defaults.
pub(crate) fn write_options(args: &Value) -> Result<WriteOptions> {
    let format = get_str(args, "format").unwrap_or("png").to_ascii_lowercase();
    Ok(match format.as_str() {
        "png" => WriteOptions::Png(PngOptions { depth: depth(args)?, ..Default::default() }),
        "jpeg" | "jpg" => {
            let q = get_u32(args, "quality")?.unwrap_or(90);
            if !(1..=100).contains(&q) {
                return Err(bad(format!("quality must be 1 to 100, got {q}")));
            }
            WriteOptions::Jpeg(JpegOptions { quality: q as u8, ..Default::default() })
        }
        "tiff" | "tif" => {
            let float = get_bool(args, "float").unwrap_or(false);
            let sample = match (float, depth(args)?) {
                (true, _) => TiffSample::F32,
                (false, Depth::Sixteen) => TiffSample::U16,
                (false, Depth::Eight) => TiffSample::U8,
            };
            let compression = match compression(args, &["none", "deflate"], "tiff")? {
                Some("none") => TiffCompression::None,
                _ => TiffCompression::Deflate,
            };
            let alpha = if float { Alpha::Premultiplied } else { Alpha::Straight };
            WriteOptions::Tiff(TiffOptions { sample, compression, alpha, ..Default::default() })
        }
        "exr" => {
            let compression = match compression(args, &["none", "zips", "zip", "piz"], "exr")? {
                Some("none") => ExrCompression::None,
                Some("zips") => ExrCompression::Zips,
                Some("piz") => ExrCompression::Piz,
                _ => ExrCompression::Zip,
            };
            let precision = match get_str(args, "precision") {
                None | Some("half") => Precision::Half,
                Some("float") => Precision::Float,
                Some(p) => return Err(bad(format!("precision must be half or float, got \"{p}\""))),
            };
            WriteOptions::Exr(ExrOptions { precision, compression, alpha: Alpha::Premultiplied, ..Default::default() })
        }
        "psd" => {
            let compression = match compression(args, &["raw", "rle", "zip"], "psd")? {
                Some("raw") => PsdCompression::Raw,
                Some("rle") => PsdCompression::Rle,
                _ => PsdCompression::Zip,
            };
            WriteOptions::Psd(PsdOptions { depth: depth(args)?, compression, ..Default::default() })
        }
        other => return Err(bad(format!("format \"{other}\" is not one of exr, psd, png, jpeg, tiff"))),
    })
}

/// The output part of render.queue_add's arguments.
pub(crate) fn output(args: &Value) -> Result<Output> {
    let folder = get_str(args, "folder").filter(|f| !f.trim().is_empty()).ok_or_else(|| bad("render.queue_add needs folder (an absolute folder path)"))?;
    let folder = PathBuf::from(folder);
    if !folder.is_absolute() {
        return Err(bad(format!("folder \"{}\" must be an absolute path", folder.display())));
    }
    let name = get_str(args, "name").unwrap_or(naming::DEFAULT_NAME).to_string();
    naming::check(&name).map_err(bad)?;
    Ok(Output {
        options: write_options(args)?,
        alpha: get_bool(args, "alpha"),
        overwrite: get_bool(args, "overwrite").unwrap_or(false),
        folder,
        name,
        frame: get_u32(args, "frame")?.unwrap_or(1),
        tokens: BTreeMap::new(),
        measure: None,
    })
}

/// The scene settings of render.queue_add's arguments.
pub(crate) fn overrides(args: &Value) -> Result<Overrides> {
    let side = |k: &str| -> Result<Option<u32>> {
        match get_u32(args, k)? {
            Some(v) if v == 0 || v > MAX_SIDE => Err(bad(format!("{k} must be 1 to {MAX_SIDE}, got {v}"))),
            v => Ok(v),
        }
    };
    let samples = match get_u32(args, "samples")? {
        Some(s) if s == 0 || s > MAX_SAMPLES => return Err(bad(format!("samples must be 1 to {MAX_SAMPLES}, got {s}"))),
        s => s,
    };
    let passes = match args.get("passes") {
        None | Some(Value::Null) => None,
        Some(v) => {
            serde_json::from_value::<fsh_scene::Passes>(v.clone()).map_err(|e| bad(format!("passes: {e}")))?;
            Some(v.clone())
        }
    };
    Ok(Overrides {
        width: side("width")?,
        height: side("height")?,
        samples,
        seed: get_u32(args, "seed")?,
        passes,
        ao_distance: get_f32(args, "ao_distance")?,
        denoise: get_bool(args, "denoise"),
        transparent: get_bool(args, "transparent"),
    })
}

/// Which camera, as asked.
#[derive(Clone, Debug)]
pub(crate) enum Pick {
    Active,
    All,
    Index(usize),
    Name(String),
}

pub(crate) fn pick(args: &Value) -> Result<Pick> {
    Ok(match args.get("camera") {
        None | Some(Value::Null) => Pick::Active,
        Some(Value::Number(n)) => Pick::Index(n.as_u64().ok_or_else(|| bad("camera index must be 0 or more"))? as usize),
        Some(Value::String(s)) if s == "active" => Pick::Active,
        Some(Value::String(s)) if s == "all" => Pick::All,
        Some(Value::String(s)) => Pick::Name(s.clone()),
        Some(_) => return Err(bad("camera must be an index, a camera name, \"active\" or \"all\"")),
    })
}

/// The camera indices `pick` names in `doc`.
pub(crate) fn cameras(doc: &Document, pick: &Pick) -> Result<Vec<usize>> {
    let list = doc.cameras();
    Ok(match pick {
        Pick::Active => vec![doc.active_camera_index().min(list.len().saturating_sub(1))],
        Pick::All => (0..list.len()).collect(),
        Pick::Index(i) if *i < list.len() => vec![*i],
        Pick::Index(i) => return Err(bad(format!("there is no camera {i} (the document has {})", list.len()))),
        Pick::Name(n) => {
            let found = list.iter().position(|c| c.name == *n).or_else(|| list.iter().position(|c| c.name.eq_ignore_ascii_case(n)));
            vec![found.ok_or_else(|| {
                bad(format!("there is no camera named \"{n}\" (cameras: {})", list.iter().map(|c| c.name.as_str()).collect::<Vec<_>>().join(", ")))
            })?]
        }
    })
}

fn hdri(doc: &Document) -> Option<String> {
    match &doc.environment().source {
        EnvironmentSource::Hdri { path } if path != STUDIO_PATH => Some(path.clone()),
        _ => None,
    }
}

/// The environment picture of `doc`, from the project's embedded files or from disk.
pub(crate) fn environment(doc: &Document, project: &Project, warnings: &mut Vec<String>) -> Option<EnvImage> {
    let path = hdri(doc)?;
    let bytes = match path.strip_prefix(fsh_format::EMBED_SCHEME) {
        Some(_) => project.texture_bytes(&path).map(<[u8]>::to_vec).ok_or_else(|| format!("environment image {path} is not in the project")),
        None => std::fs::read(&path).map_err(|e| format!("cannot read environment image {path}: {e}")),
    };
    match bytes.and_then(|b| crate::textures::environment_image(&path, &b)) {
        Ok(img) => Some(img),
        Err(e) => {
            warnings.push(format!("{e}; the studio environment is used instead"));
            None
        }
    }
}

/// Applies the camera and the settings to a copy of `doc` and flattens it.
pub(crate) fn scene(doc: &Document, camera: usize, o: &Overrides) -> Result<(Arc<RenderSnapshot>, u32, bool, String)> {
    scene_at(doc, camera, o, None)
}

/// `scene` at an animation time (seconds): the document evaluated there, with motion blur when it is on.
pub(crate) fn scene_at(doc: &Document, camera: usize, o: &Overrides, time: Option<f32>) -> Result<(Arc<RenderSnapshot>, u32, bool, String)> {
    let mut ed = Editor::new(doc.clone());
    ed.set_time(time);
    if camera != doc.active_camera_index() {
        ed.dispatch("camera.set_active", json!({"index": camera}))?;
    }
    let mut values = Map::new();
    if let Some(w) = o.width {
        values.insert("width".into(), json!(w));
    }
    if let Some(h) = o.height {
        values.insert("height".into(), json!(h));
    }
    if let Some(s) = o.seed {
        values.insert("seed".into(), json!(s));
    }
    if let Some(p) = &o.passes {
        values.insert("passes".into(), p.clone());
    }
    if let Some(a) = o.ao_distance {
        values.insert("ao_distance".into(), json!(a));
    }
    if !values.is_empty() {
        ed.dispatch("render.set_settings", json!({"values": values}))?;
    }
    let rs = *ed.document().render_settings();
    let name = ed.document().active_camera().name.clone();
    let mut snap = (*ed.snapshot()).clone();
    if o.transparent == Some(true) {
        snap.environment.background = BackgroundMode::Transparent;
    }
    Ok((Arc::new(snap), o.samples.unwrap_or(rs.samples).max(1), o.denoise.unwrap_or(rs.denoise), name))
}

/// Reads a saved project and prepares camera `camera` of it with the job's settings (when the job starts).
pub(crate) fn from_project(path: &Path, camera: &Pick, o: &Overrides) -> Result<Prepared> {
    let (project, report) = fsh_format::load_file(path)?;
    let doc = &project.document;
    let index = *cameras(doc, camera)?.first().ok_or_else(|| bad("the project has no camera"))?;
    let (snapshot, samples, denoise, camera_name) = scene(doc, index, o)?;
    let mut warnings = report.warnings.clone();
    let env = environment(doc, &project, &mut warnings);
    let base = path.parent();
    let loaded = crate::textures::TextureCache::default().load(&snapshot.textures, &project, base);
    warnings.extend(loaded.warnings);
    let textures = (!loaded.set.images.is_empty()).then_some(loaded.set);
    let (ies, ies_warnings) = crate::ext::lighting::project_ies_tables(&project, base, &snapshot);
    warnings.extend(ies_warnings);
    let title = if doc.info().name.trim().is_empty() { crate::engine::title_from(path) } else { doc.info().name.clone() };
    Ok(Prepared { snapshot, env, textures, ies, samples, denoise, camera_index: index, camera_name, title, warnings })
}
