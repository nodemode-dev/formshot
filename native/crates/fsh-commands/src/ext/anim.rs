//! Animation: the engine's current time, playback and frame sequences (0.9.0).

use super::ExtCommand;
use crate::engine::{Engine, State};
use crate::error::{EngineError, Result};
use crate::util::{get_f32, num};
use fsh_scene::animation::{frame_times, sample_target, schema::target_schema, KeyValue, Target, ValueKind};
use fsh_scene::ChangeLevel;
use serde_json::{json, Value};

/// Most times one `anim.sample` answers.
const MAX_SAMPLES: usize = 10_000;

fn seek_args() -> Value {
    json!({"type": "object", "properties": {
        "time": {"anyOf": [{"type": "number"}, {"type": "null"}], "description": "Seconds; null shows the stored values again"},
        "frame": {"type": "integer", "minimum": 0, "description": "Frame number counted from the timeline's start (instead of time)"}
    }, "additionalProperties": false})
}

fn no_args() -> Value {
    json!({"type": "object", "properties": {}, "additionalProperties": false})
}

fn sample_args() -> Value {
    json!({"type": "object", "properties": {
        "target": target_schema(),
        "times": {"type": "array", "items": {"type": "number"}, "maxItems": MAX_SAMPLES, "description": "Seconds; every frame of the timeline when absent"}
    }, "required": ["target"], "additionalProperties": false})
}

pub(super) static COMMANDS: &[ExtCommand] = &[
    ExtCommand {
        name: "anim.seek",
        description: "Show the animation at a time (seconds) or a frame number: the viewport restarts at that time and renders use it; time null shows the document's stored values again. The document does not change.",
        level: ChangeLevel::Full,
        mutates: false,
        read_only: false,
        schema: seek_args,
    },
    ExtCommand {
        name: "anim.status",
        description: "The animation's timeline and the time shown: time and frame, start, end, fps, frame count, each track with its target, key times, values and interpolations and the key sitting at the time shown (key_at_time), and the rigs (each with id, kind, name, start, end, node or camera and its other fields; rig_count counts them).",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: no_args,
    },
    ExtCommand {
        name: "anim.sample",
        description: "Values of one target over a list of times (every frame when times is absent), as the renderer would see them, with the times of its keys; rotations also as Euler degrees. For drawing curves in a timeline.",
        level: ChangeLevel::None,
        mutates: false,
        read_only: true,
        schema: sample_args,
    },
];

pub(super) fn dispatch(engine: &Engine, st: &mut State, name: &str, args: &Value) -> Option<Result<Value>> {
    match name {
        "anim.seek" => Some(seek(engine, st, args)),
        "anim.status" => Some(Ok(status(st))),
        "anim.sample" => Some(sample(st, args)),
        _ => None,
    }
}

fn seek(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    let a = &st.editor.document().data().animation;
    let t = match (args.get("frame").filter(|v| !v.is_null()), get_f32(args, "time")?) {
        (Some(f), _) => {
            let f = f.as_f64().filter(|f| *f >= 0.0 && f.is_finite()).ok_or_else(|| EngineError::args("frame must be a frame number of 0 or more"))?;
            Some(a.frame_time(f as f32))
        }
        (None, Some(t)) if t.is_finite() => Some(t),
        (None, Some(_)) => return Err(EngineError::args("time must be a finite number of seconds")),
        (None, None) => None,
    };
    let mut reply = engine.time_changed(st, t);
    reply["time"] = st.editor.time().map(num).unwrap_or(Value::Null);
    reply["frame"] = frame_of(st);
    Ok(reply)
}

fn frame_of(st: &State) -> Value {
    let a = &st.editor.document().data().animation;
    match st.editor.time() {
        Some(t) => json!(((t - a.start) * a.rate()).round() as i64),
        None => Value::Null,
    }
}

fn value_json(v: &KeyValue) -> Value {
    match v.0.as_slice() {
        [x] => num(*x),
        xs => Value::Array(xs.iter().map(|x| num(*x)).collect()),
    }
}

fn euler_deg(v: &KeyValue) -> Value {
    let [x, y, z, w] = v.0.as_slice() else { return Value::Null };
    let (x, y, z, w) = (*x, *y, *z, *w);
    let r20 = 2.0 * (x * z - w * y);
    let r21 = 2.0 * (y * z + w * x);
    let r22 = 1.0 - 2.0 * (x * x + y * y);
    let r10 = 2.0 * (x * y + w * z);
    let r00 = 1.0 - 2.0 * (y * y + z * z);
    let ry = (-r20).clamp(-1.0, 1.0).asin();
    if r20.abs() > 0.999_999 {
        let r01 = 2.0 * (x * y - w * z);
        let r11 = 1.0 - 2.0 * (x * x + z * z);
        return json!([0.0, num(ry.to_degrees()), num((-r01).atan2(r11).to_degrees())]);
    }
    json!([num(r21.atan2(r22).to_degrees()), num(ry.to_degrees()), num(r10.atan2(r00).to_degrees())])
}

fn status(st: &State) -> Value {
    let doc = st.editor.document();
    let a = &doc.data().animation;
    let half = 0.5 / a.rate();
    let now = st.editor.time();
    let tracks: Vec<Value> = a
        .tracks
        .iter()
        .map(|t| {
            let keys: Vec<Value> = t
                .keys
                .iter()
                .map(|k| json!({"id": k.id, "time": num(k.time), "value": value_json(&k.value), "interpolation": k.interpolation}))
                .collect();
            json!({
                "id": t.id,
                "target": t.target,
                "label": t.target.label(),
                "kind": t.target.kind().ok(),
                "valid": t.target.check(doc.data()).is_ok(),
                "times": t.keys.iter().map(|k| num(k.time)).collect::<Vec<_>>(),
                "key_at_time": now.and_then(|n| t.keys.iter().find(|k| (k.time - n).abs() <= half)).map(|k| k.id.clone()),
                "keys": keys,
            })
        })
        .collect();
    json!({
        "time": st.editor.time().map(num).unwrap_or(Value::Null),
        "frame": frame_of(st),
        "start": num(a.start),
        "end": num(a.end),
        "fps": num(a.fps),
        "frames": a.frame_count(),
        "duration": num(a.end - a.start),
        "moves": a.moves(),
        "tracks": tracks,
        "rigs": a.rigs.iter().map(rig_json).collect::<Vec<_>>(),
        "rig_count": a.rigs.len(),
    })
}

/// A rig as `anim.add_rig` takes it (id, kind and every field set), with the fields a timeline draws always
/// present: `name`, `start`, `end`, and `node` (turntables; null for the whole product) or `camera` (orbits and
/// camera paths).
fn rig_json(r: &fsh_scene::animation::rigs::Rig) -> Value {
    let mut v = serde_json::to_value(r).unwrap_or(Value::Null);
    if let Some(o) = v.as_object_mut() {
        o.entry("name").or_insert(Value::String(String::new()));
        if o.get("kind").and_then(Value::as_str) == Some("turntable") {
            o.entry("node").or_insert(Value::Null);
        }
    }
    v
}

fn sample(st: &State, args: &Value) -> Result<Value> {
    const FORMS: &str = "{\"kind\":\"transform\",\"node\":id,\"field\":\"translation|rotation|scale\"}, {\"kind\":\"camera\",\"camera\":index,\"field\":...}, {\"kind\":\"material\",\"material\":key,\"param\":name}, {\"kind\":\"light\",\"node\":id,\"field\":...} or {\"kind\":\"visibility\",\"node\":id}";
    let given = args.get("target").filter(|v| !v.is_null()).ok_or_else(|| EngineError::args(format!("anim.sample needs a target, one of {FORMS}")))?;
    if !given.is_object() || given.get("kind").and_then(Value::as_str).is_none() {
        return Err(EngineError::args(format!("anim.sample target must be an object with a kind, one of {FORMS}")));
    }
    let target: Target = serde_json::from_value(given.clone()).map_err(|e| EngineError::args(format!("anim.sample target does not fit its kind ({e}); the forms are {FORMS}")))?;
    let doc = st.editor.document();
    let times: Vec<f32> = match args.get("times") {
        None | Some(Value::Null) => frame_times(doc),
        Some(Value::Array(a)) => a
            .iter()
            .map(|v| v.as_f64().map(|f| f as f32).filter(|f| f.is_finite()))
            .collect::<Option<Vec<f32>>>()
            .ok_or_else(|| EngineError::args("times must be a list of numbers"))?,
        Some(_) => return Err(EngineError::args("times must be a list of numbers")),
    };
    if times.len() > MAX_SAMPLES {
        return Err(EngineError::args(format!("anim.sample answers at most {MAX_SAMPLES} times")));
    }
    let kind = target.kind()?;
    let mut values = Vec::with_capacity(times.len());
    let mut euler = Vec::new();
    for t in &times {
        let v = sample_target(doc, &target, *t)?;
        if kind == ValueKind::Rotation {
            euler.push(euler_deg(&v));
        }
        values.push(value_json(&v));
    }
    let a = &doc.data().animation;
    let mut reply = json!({
        "target": target,
        "label": target.label(),
        "kind": kind,
        "keyed": a.track_for(&target).is_some(),
        "key_times": a.track_for(&target).map(|t| t.keys.iter().map(|k| num(k.time)).collect::<Vec<_>>()).unwrap_or_default(),
        "times": times.iter().map(|t| num(*t)).collect::<Vec<_>>(),
        "values": values,
    });
    if kind == ValueKind::Rotation {
        reply["euler_deg"] = Value::Array(euler);
    }
    Ok(reply)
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
    if first > last {
        return Err(bad(format!("frames [{first}, {last}] starts after it ends; give the first frame, then the last")));
    }
    if last > count {
        return Err(bad(format!("frames [{first}, {last}] is outside the animation's frames 1 to {count}")));
    }
    let step = crate::util::get_u32(args, "step")?.unwrap_or(1);
    if step == 0 {
        return Err(bad("step must be 1 or more".into()));
    }
    Ok((first, last, step as usize))
}

/// anim.render: one queued job per frame (through `queue_documents`, the document at the frame's time, blurred over
/// the shutter when motion blur is on), then, with `video`, one movie job that encodes the frames' beauty files once
/// they are all written.
pub(super) fn render_sequence(engine: &Engine, st: &mut State, args: &Value) -> Result<Value> {
    use super::video::{self, Movie, MovieFrames};
    let doc = st.editor.document().clone();
    let (fps, times, _) = video::timeline(&doc);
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
    let planned = match (&movie, format) {
        (Some(m), Some(format)) => {
            let mut settings = video::settings(m, format, fps / step as f32)?;
            let see_through = doc.environment().background == fsh_scene::BackgroundMode::Transparent;
            settings.alpha = crate::util::get_bool(m, "alpha").or(crate::util::get_bool(&q, "transparent")).unwrap_or(see_through) && format == video::Format::Mov;
            let folder = match crate::util::get_str(m, "folder").filter(|f| !f.trim().is_empty()) {
                Some(f) if std::path::Path::new(f).is_absolute() => std::path::PathBuf::from(f),
                Some(f) => return Err(crate::error::EngineError::args(format!("video.folder \"{f}\" must be an absolute path"))),
                None => std::path::PathBuf::from(crate::util::get_str(&q, "folder").unwrap_or_default()),
            };
            let name = match crate::util::get_str(m, "name").filter(|n| !n.trim().is_empty()) {
                Some(n) if n.contains('/') || n.contains('\\') || n.contains("..") => return Err(crate::error::EngineError::args(format!("video.name \"{n}\" must be a file name"))),
                n => n.map(str::to_string),
            };
            Some((format, settings, folder, name))
        }
        _ => None,
    };
    let mut ids: Vec<u64> = Vec::new();
    for f in (first..=last).step_by(step) {
        q["frame"] = serde_json::json!(f);
        let item = super::output::Queued { doc: doc.clone(), label: format!("{label} frame {f:04}"), tokens: Default::default(), time: Some(times[f - 1]), measure: None };
        let r = super::output::queue_frame(engine, st, &q, item)?;
        ids.extend(r["ids"].as_array().into_iter().flatten().filter_map(Value::as_u64));
    }
    let mut answer = serde_json::json!({"ok": true, "change": "none", "frames": ids.len(), "range": [first, last], "step": step, "fps": fps, "ids": ids});
    if let (Some(m), Some((format, settings, folder, name))) = (movie, planned) {
        let first_job = ids.first().map(|id| engine.queue().job(*id)).transpose()?.unwrap_or(Value::Null);
        let stem = name.unwrap_or_else(|| format!("{}_{}", video::safe_name(first_job["source"]["title"].as_str().unwrap_or("movie")), video::safe_name(first_job["camera"]["name"].as_str().unwrap_or("camera"))));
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
