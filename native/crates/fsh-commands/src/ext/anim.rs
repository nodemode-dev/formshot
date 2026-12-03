//! Animation: the engine's current time, playback and frame sequences (0.9.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::Result;
use serde_json::Value;

pub(super) static COMMANDS: &[ExtCommand] = &[];

pub(super) fn dispatch(_engine: &Engine, _st: &mut State, _name: &str, _args: &Value) -> Option<Result<Value>> {
    None
}

const SEQUENCE_NAME: &str = "{project}_{camera}_{frame}";

fn render_schema() -> Value {
    let mut s = super::output::add_schema();
    if let Some(p) = s["properties"].as_object_mut() {
        p.remove("frame");
        p.remove("project");
        p["name"]["description"] = serde_json::json!(format!("File name template of each frame (tokens as render.queue_add; {{frame}} is the frame number, 4 digits); default {SEQUENCE_NAME}"));
        p.insert("frames".into(), serde_json::json!({"type": "array", "items": {"type": "integer", "minimum": 1}, "minItems": 2, "maxItems": 2, "description": "[first, last] frame numbers to render, 1 being the animation's start; the whole range when absent"}));
        p.insert("step".into(), serde_json::json!({"type": "integer", "minimum": 1, "default": 1, "description": "Render every step-th frame of the range"}));
        p.insert("video".into(), serde_json::json!({"type": "object", "properties": {
            "format": {"type": "string", "enum": ["mp4", "webm", "mov", "gif"], "description": "mp4 (H.264, or MPEG-4 Part 2 without an H.264 encoder), webm (VP9), mov (ProRes 422; 4444 with a transparent background) or gif"},
            "fps": {"type": "number", "exclusiveMinimum": 0, "maximum": 240, "description": "Frames per second; the animation's when absent (divided by step)"},
            "quality": {"type": "integer", "minimum": 1, "maximum": 100, "default": super::video::QUALITY, "description": "1 (smallest file) to 100 (best picture)"},
            "keep_frames": {"type": "boolean", "default": false, "description": "Keep the frame files after the movie is written"},
            "name": {"type": "string", "description": "Movie file name without extension; default <project>_<camera>"},
            "folder": {"type": "string", "description": "Absolute folder of the movie; the frames' folder when absent"}
        }, "required": ["format"], "additionalProperties": false, "description": "Encode a movie with ffmpeg after the last frame is written (a movie job queued after the frame jobs)"}));
    }
    s
}

/// anim.render's catalogue entry; the video group lists it and answers it.
pub(super) const RENDER: ExtCommand = ExtCommand {
    name: "anim.render",
    description: "Render frames of the animation through the render queue, one job per frame (each with its own progress and cancel), named {project}_{camera}_{frame} by default with 4-digit frame numbers; with video, a movie job after the frames encodes them with ffmpeg into mp4, webm, mov or gif and reports the encoder, the movie's path and any ffmpeg error. Takes every render.queue_add argument but frame and project.",
    level: fsh_scene::ChangeLevel::None,
    mutates: false,
    read_only: false,
    schema: render_schema,
};

fn sequence_range(args: &Value, count: usize) -> Result<(usize, usize, usize)> {
    let bad = |m: String| crate::error::EngineError::args(m);
    let (first, last) = match args.get("frames") {
        None | Some(Value::Null) => (1, count),
        Some(Value::Array(a)) if a.len() == 2 => {
            let n = |v: &Value| v.as_u64().filter(|n| *n >= 1).map(|n| n as usize).ok_or_else(|| bad("frames holds two frame numbers of 1 or more".into()));
            (n(&a[0])?, n(&a[1])?)
        }
        Some(_) => return Err(bad("frames must be [first, last]".into())),
    };
    if first > last || last > count {
        return Err(bad(format!("frames [{first}, {last}] is outside the animation's frames 1 to {count}")));
    }
    let step = crate::util::get_u32(args, "step")?.unwrap_or(1);
    if step == 0 {
        return Err(bad("step must be 1 or more".into()));
    }
    Ok((first, last, step as usize))
}

/// anim.render: one queued job per frame (through `queue_documents`, the frame's document evaluated from the
/// animation), then, with `video`, one movie job that encodes the frames' beauty files once they are all written.
pub(super) fn render_sequence(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    use super::video::{self, Movie, MovieFrames};
    let doc = st.editor.document().clone();
    let (fps, times, evaluate) = video::timeline(&doc);
    let (first, last, step) = sequence_range(args, times.len())?;
    let mut q = args.clone();
    let o = q.as_object_mut().ok_or_else(|| crate::error::EngineError::args("anim.render takes an object of arguments"))?;
    let movie = o.remove("video").filter(|v| !v.is_null());
    for k in ["frames", "step", "frame", "project"] {
        o.remove(k);
    }
    o.entry("name").or_insert_with(|| serde_json::json!(SEQUENCE_NAME));
    let format = match &movie {
        Some(m) => {
            let f = video::format_of(m, None)?;
            if !matches!(crate::util::get_str(&q, "format").unwrap_or("png"), "png" | "jpeg" | "jpg") {
                return Err(crate::error::EngineError::args("a movie is made from png or jpeg frames: leave format out or set png or jpeg"));
            }
            if crate::util::get_str(&q, "camera") == Some("all") {
                return Err(crate::error::EngineError::args("a movie shows one camera: pick one instead of all"));
            }
            Some(f)
        }
        None => None,
    };
    let label = crate::util::get_str(args, "label").filter(|l| !l.is_empty()).unwrap_or("Sequence").to_string();
    let mut ids: Vec<u64> = Vec::new();
    for f in (first..=last).step_by(step) {
        q["frame"] = serde_json::json!(f);
        let item = super::output::Queued { doc: evaluate(&doc, times[f - 1]), label: format!("{label} frame {f:04}"), tokens: Default::default() };
        let r = super::output::queue_documents(engine, st, &q, vec![item])?;
        ids.extend(r["ids"].as_array().into_iter().flatten().filter_map(Value::as_u64));
    }
    let mut answer = serde_json::json!({"ok": true, "change": "none", "frames": ids.len(), "range": [first, last], "step": step, "fps": fps, "ids": ids});
    if let (Some(m), Some(format)) = (movie, format) {
        let mut settings = video::settings(&m, format, fps / step as f32)?;
        settings.alpha = crate::util::get_bool(&m, "alpha").or(crate::util::get_bool(&q, "transparent")).unwrap_or(false) && format == video::Format::Mov;
        let first_job = ids.first().map(|id| engine.queue().job(*id)).transpose()?.unwrap_or(Value::Null);
        let folder = match crate::util::get_str(&m, "folder").filter(|f| !f.trim().is_empty()) {
            Some(f) if std::path::Path::new(f).is_absolute() => std::path::PathBuf::from(f),
            Some(f) => return Err(crate::error::EngineError::args(format!("video.folder \"{f}\" must be an absolute path"))),
            None => std::path::PathBuf::from(crate::util::get_str(&q, "folder").unwrap_or_default()),
        };
        let stem = match crate::util::get_str(&m, "name").filter(|n| !n.trim().is_empty()) {
            Some(n) if n.contains('/') || n.contains('\\') || n.contains("..") => return Err(crate::error::EngineError::args(format!("video.name \"{n}\" must be a file name"))),
            Some(n) => n.to_string(),
            None => format!("{}_{}", video::safe_name(first_job["source"]["title"].as_str().unwrap_or("movie")), video::safe_name(first_job["camera"]["name"].as_str().unwrap_or("camera"))),
        };
        let path = video::with_extension(&folder.join(stem), format);
        let movie = Movie {
            frames: MovieFrames::Jobs(ids.clone()),
            path: path.clone(),
            overwrite: crate::util::get_bool(&q, "overwrite").unwrap_or(false),
            settings,
            keep_frames: crate::util::get_bool(&m, "keep_frames").unwrap_or(false),
        };
        let id = engine.queue().push_movie(movie, &format!("{label} movie"))?;
        answer["movie"] = serde_json::json!({"id": id, "path": path.to_string_lossy(), "format": format.name(), "fps": settings.fps, "quality": settings.quality});
    }
    answer["queue"] = engine.queue().list();
    Ok(answer)
}
