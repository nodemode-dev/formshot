//! Video: finding ffmpeg and encoding rendered frames into a movie (0.9.0). ffmpeg is run as a separate program,
//! never linked; the engine never downloads it (the service does, on request).
#![cfg_attr(target_arch = "wasm32", allow(dead_code))]

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_bool, get_f32, get_str, get_u32};
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};
use std::path::{Path, PathBuf};

pub(crate) mod encoders;
#[cfg(not(target_arch = "wasm32"))]
pub(crate) mod encode;
#[cfg(not(target_arch = "wasm32"))]
mod find;
#[cfg(not(target_arch = "wasm32"))]
mod probe;

pub(crate) use encoders::{Format, Settings};

const NO_FFMPEG: &str = "movies are encoded by ffmpeg in the desktop app and the service's engine (this build cannot run programs)";

/// Default quality of a movie, 1 to 100.
pub(crate) const QUALITY: u32 = 80;

/// The frames a movie job encodes: the beauty files of render jobs before it, or files already on disk.
#[derive(Clone, Debug)]
pub(crate) enum MovieFrames {
    Jobs(Vec<u64>),
    Files(Vec<PathBuf>),
}

/// A movie job of the render queue: encoded after its frames are written.
#[derive(Clone, Debug)]
pub(crate) struct Movie {
    pub frames: MovieFrames,
    pub path: PathBuf,
    pub overwrite: bool,
    pub settings: Settings,
    pub keep_frames: bool,
}

/// The document at one time of its animation.
pub(crate) type Evaluate = fn(&fsh_scene::Document, f32) -> fsh_scene::Document;

fn unchanged(doc: &fsh_scene::Document, _time: f32) -> fsh_scene::Document {
    doc.clone()
}

/// The animation as frame sequences see it: frames per second, one time per frame (seconds, both ends included)
/// and the function that applies the animation at a time. Until fsh_scene::animation's `frame_times` and
/// `evaluate` are connected here, this is one frame at 24 fps of the document unchanged.
pub(crate) fn timeline(doc: &fsh_scene::Document) -> (f32, Vec<f32>, Evaluate) {
    let _ = doc;
    (24.0, vec![0.0], unchanged)
}

/// A value made safe for a file name.
pub(crate) fn safe_name(v: &str) -> String {
    let s: String = v.chars().map(|c| if c.is_alphanumeric() || matches!(c, ' ' | '-' | '_' | '.' | '(' | ')') { c } else { '_' }).collect();
    let s = s.trim().trim_matches('.').to_string();
    if s.is_empty() {
        "movie".into()
    } else {
        s
    }
}

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn quality_schema() -> Value {
    json!({"type": "integer", "minimum": 1, "maximum": 100, "default": QUALITY, "description": "1 (smallest file) to 100 (best picture); maps to each encoder's own scale"})
}

fn format_schema() -> Value {
    json!({"type": "string", "enum": ["mp4", "webm", "mov", "gif"], "description": "mp4: H.264 (a hardware encoder, else libx264 when this ffmpeg has it, else MPEG-4 Part 2); webm: VP9; mov: ProRes 422 (4444 with alpha); gif: palette GIF"})
}

fn encode_schema() -> Value {
    json!({"type": "object", "properties": {
        "frames": {"type": "object", "properties": {
            "folder": {"type": "string", "description": "Absolute folder holding the frames"},
            "pattern": {"type": "string", "description": "File names of the frames with {frame} for the frame number (digits) or * for any text, e.g. shot_{frame}.png; matching files are taken in frame-number order"}
        }, "required": ["folder", "pattern"], "additionalProperties": false},
        "out": {"type": "string", "description": "Absolute path of the movie; its extension picks the format when format is absent"},
        "format": format_schema(),
        "fps": {"type": "number", "exclusiveMinimum": 0, "maximum": 240, "default": 24, "description": "Frames per second"},
        "quality": quality_schema(),
        "alpha": {"type": "boolean", "description": "Keep the frames' alpha (mov writes ProRes 4444; other formats have none)"},
        "overwrite": {"type": "boolean", "description": "Replace an existing movie; otherwise _2, _3, ... is added"},
        "label": {"type": "string", "description": "Free text shown in the queue list"}
    }, "required": ["frames", "out"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    super::anim::RENDER,
    ExtCommand {
        name: "video.ffmpeg",
        description: "The ffmpeg program movies are encoded with: whether one is found and where (FORMSHOT_FFMPEG, the Form family's shared install folder, or the PATH), its version, which of FormShot's encoders it lists, the encoder each movie format would use, and the licence of the build. The engine never downloads ffmpeg; the service fetches the family's LGPL build on request.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "video.encode",
        description: "Queue a movie (mp4, webm, mov or gif) encoded by ffmpeg from frames already on disk (a folder and a file name pattern). The job runs in the render queue: render.queue_list shows its progress, the encoder used, the movie's path and any ffmpeg error; a cancelled job leaves no movie.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: false,
        schema: encode_schema,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    Some(match name {
        "anim.render" => super::anim::render_sequence(engine, st, args),
        "video.ffmpeg" => ffmpeg_status(),
        "video.encode" => encode_files(engine, args),
        _ => return None,
    })
}

/// The movie settings shared by video.encode and anim.render's `video` argument.
pub(crate) fn settings(args: &Value, format: Format, default_fps: f32) -> Result<Settings> {
    let fps = get_f32(args, "fps")?.unwrap_or(default_fps);
    if !(fps > 0.0 && fps <= 240.0) {
        return Err(EngineError::args(format!("fps must be above 0 and at most 240, got {fps}")));
    }
    let quality = get_u32(args, "quality")?.unwrap_or(QUALITY);
    if !(1..=100).contains(&quality) {
        return Err(EngineError::args(format!("quality must be 1 to 100, got {quality}")));
    }
    Ok(Settings { format, fps, quality, width: 0, height: 0, alpha: get_bool(args, "alpha").unwrap_or(false) })
}

/// The format named by `format`, else by the extension of `path`.
pub(crate) fn format_of(args: &Value, path: Option<&Path>) -> Result<Format> {
    match get_str(args, "format") {
        Some(f) => Format::parse(f).ok_or_else(|| EngineError::args(format!("format \"{f}\" is not one of mp4, webm, mov, gif"))),
        None => path
            .and_then(|p| p.extension())
            .and_then(|e| e.to_str())
            .and_then(Format::parse)
            .ok_or_else(|| EngineError::args("give format (mp4, webm, mov or gif) or a movie path ending in .mp4, .webm, .mov or .gif")),
    }
}

/// The movie's path with the format's extension.
pub(crate) fn with_extension(path: &Path, format: Format) -> PathBuf {
    match path.extension().and_then(|e| e.to_str()).and_then(Format::parse) {
        Some(f) if f == format => path.to_path_buf(),
        _ => {
            let mut s = path.as_os_str().to_owned();
            s.push(".");
            s.push(format.name());
            PathBuf::from(s)
        }
    }
}

fn frame_number(middle: &str, digits: bool) -> Option<u64> {
    if digits && !middle.chars().all(|c| c.is_ascii_digit()) {
        return None;
    }
    let d: String = middle.chars().filter(char::is_ascii_digit).collect();
    d.parse().ok().or(if digits { None } else { Some(u64::MAX) })
}

/// The files of `folder` matching `pattern` (one `{frame}` or `*`), in frame-number order, then by name.
fn list_frames(folder: &Path, pattern: &str) -> Result<Vec<PathBuf>> {
    let (split, digits) = match (pattern.find("{frame}"), pattern.find('*')) {
        (Some(i), None) => ((&pattern[..i], &pattern[i + 7..]), true),
        (None, Some(i)) => ((&pattern[..i], &pattern[i + 1..]), false),
        _ => return Err(EngineError::args(format!("pattern \"{pattern}\" needs exactly one {{frame}} or one *"))),
    };
    if pattern.contains('/') || pattern.contains('\\') || split.1.contains('*') || split.1.contains("{frame}") {
        return Err(EngineError::args(format!("pattern \"{pattern}\" must be a file name with one {{frame}} or one *")));
    }
    let entries = std::fs::read_dir(folder).map_err(|e| EngineError::File(format!("cannot read the folder {}: {e}", folder.display())))?;
    let mut found: Vec<(u64, String, PathBuf)> = entries
        .flatten()
        .filter_map(|e| {
            let name = e.file_name().to_str()?.to_string();
            let middle = name.strip_prefix(split.0)?.strip_suffix(split.1)?;
            if middle.is_empty() || !e.path().is_file() {
                return None;
            }
            Some((frame_number(middle, digits)?, name, e.path()))
        })
        .collect();
    found.sort();
    if found.is_empty() {
        return Err(EngineError::File(format!("no file in {} matches \"{pattern}\"", folder.display())));
    }
    Ok(found.into_iter().map(|(_, _, p)| p).collect())
}

fn encode_files(engine: &Engine, args: &Value) -> Result<Value> {
    if cfg!(target_arch = "wasm32") {
        return Err(EngineError::Render { code: "unsupported", message: NO_FFMPEG.into() });
    }
    let frames = args.get("frames").ok_or_else(|| EngineError::args("video.encode needs frames {folder, pattern}"))?;
    let folder = get_str(frames, "folder").filter(|f| !f.trim().is_empty()).ok_or_else(|| EngineError::args("frames needs folder"))?;
    let pattern = get_str(frames, "pattern").filter(|f| !f.trim().is_empty()).ok_or_else(|| EngineError::args("frames needs pattern"))?;
    let out = get_str(args, "out").filter(|f| !f.trim().is_empty()).ok_or_else(|| EngineError::args("video.encode needs out (the movie's absolute path)"))?;
    let (folder, out) = (PathBuf::from(folder), PathBuf::from(out));
    if !folder.is_absolute() || !out.is_absolute() {
        return Err(EngineError::args("frames.folder and out must be absolute paths"));
    }
    let format = format_of(args, Some(&out))?;
    let settings = settings(args, format, 24.0)?;
    let files = list_frames(&folder, pattern)?;
    let movie = Movie {
        frames: MovieFrames::Files(files),
        path: with_extension(&out, format),
        overwrite: get_bool(args, "overwrite").unwrap_or(false),
        settings,
        keep_frames: true,
    };
    let id = engine.queue().push_movie(movie, get_str(args, "label").unwrap_or(""))?;
    Ok(json!({"ok": true, "change": "none", "ids": [id], "job": engine.queue().job(id)?, "queue": engine.queue().list()}))
}

#[cfg(not(target_arch = "wasm32"))]
fn ffmpeg_status() -> Result<Value> {
    let (found, notes) = find::find();
    let family = json!({
        "release": find::RELEASE,
        "triple": find::triple(),
        "folder": find::family_folder().map(|f| f.to_string_lossy().into_owned()),
        "licence": "LGPL-2.1-or-later (built with --disable-gpl --disable-nonfree; libvpx and libopus BSD-3-Clause); no libx264, so MP4 uses a hardware H.264 encoder or MPEG-4 Part 2",
        "source": format!("published with the release ffmpeg-{} of nodemode-dev/formai-binaries", find::RELEASE),
    });
    let Some(f) = found else {
        return Ok(json!({"found": false, "reason": encode::MISSING, "notes": notes, "family": family, "env": find::ENV}));
    };
    let p = match probe::probe(&f.path) {
        Ok(p) => p,
        Err(e) => {
            return Ok(json!({"found": false, "path": f.path.to_string_lossy(), "source": f.source, "reason": e, "notes": notes, "family": family, "env": find::ENV}))
        }
    };
    let ours: serde_json::Map<String, Value> = encoders::OURS.iter().map(|e| (e.to_string(), json!(p.has(e)))).collect();
    let listed = |e: &str| p.has(e);
    let mut works = |e: &str| p.hardware_works(&f.path, e);
    let formats: serde_json::Map<String, Value> = Format::ALL
        .iter()
        .map(|fmt| {
            let list = encoders::candidates(*fmt, &listed, &mut works);
            let v = match list.first() {
                Some(e) => json!({"encoder": e, "codec": encoders::codec(e, false), "hardware": encoders::hardware(e), "fallbacks": &list[1..]}),
                None => json!({"encoder": null, "reason": format!("this ffmpeg lacks {}", encoders::needs(*fmt))}),
            };
            (fmt.name().to_string(), v)
        })
        .collect();
    let gpl = p.configuration.contains("--enable-gpl");
    let licence = if f.source == "family" {
        format!("the Form family's LGPL-2.1-or-later build (formai-binaries ffmpeg-{}), run as a separate program; its exact source is published with that release", f.release.as_deref().unwrap_or(find::RELEASE))
    } else if gpl {
        "this ffmpeg was built with --enable-gpl, so it is GPL; FormShot only runs it as a separate program and never ships it".to_string()
    } else {
        "this ffmpeg is the user's own; FormShot only runs it as a separate program and never ships it".to_string()
    };
    Ok(json!({
        "found": true,
        "path": f.path.to_string_lossy(),
        "source": f.source,
        "release": f.release,
        "version": p.version,
        "gpl": gpl,
        "encoders": ours,
        "formats": formats,
        "licence": licence,
        "notes": notes,
        "family": family,
        "env": find::ENV,
    }))
}

#[cfg(target_arch = "wasm32")]
fn ffmpeg_status() -> Result<Value> {
    Err(EngineError::Render { code: "unsupported", message: NO_FFMPEG.into() })
}
