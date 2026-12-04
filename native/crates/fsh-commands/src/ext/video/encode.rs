//! Encoding frames on disk into a movie by running ffmpeg as a separate program: the frames are linked into a
//! numbered staging folder, ffmpeg writes `<movie>.part`, and the part file is renamed only when ffmpeg succeeds.

use super::encoders::{self, Settings};
use super::{find, probe};
use std::io::{BufRead, BufReader, Read};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::Arc;
use std::time::Duration;

/// A finished movie.
#[derive(Clone, Debug)]
pub(crate) struct Encoded {
    pub path: PathBuf,
    pub bytes: u64,
    pub encoder: String,
    pub codec: &'static str,
    pub ffmpeg: PathBuf,
    pub source: &'static str,
    pub version: String,
    pub frames: usize,
    pub tried: Vec<String>,
}

/// Why an encode stopped.
#[derive(Debug)]
pub(crate) enum Stop {
    Cancelled,
    Failed(String, &'static str),
}

const TAIL: usize = 600;

/// Advice when no ffmpeg is found.
pub(crate) const MISSING: &str = "ffmpeg was not found: set FORMSHOT_FFMPEG to an ffmpeg program, download the Form family's build through the FormShot service (POST /api/video/ffmpeg/fetch), or install ffmpeg on the PATH";

fn part_path(p: &Path) -> PathBuf {
    let mut s = p.as_os_str().to_owned();
    s.push(".part");
    PathBuf::from(s)
}

/// `path`, or `<stem>_2.<ext>`, `_3`, ... when it (or its part file) is taken and not to be overwritten.
pub(crate) fn free_path(path: &Path, overwrite: bool) -> PathBuf {
    if overwrite || !(path.exists() || part_path(path).exists()) {
        return path.to_path_buf();
    }
    let stem = path.file_stem().and_then(|s| s.to_str()).unwrap_or("movie").to_string();
    let ext = path.extension().and_then(|s| s.to_str()).unwrap_or("").to_string();
    let folder = path.parent().map(Path::to_path_buf).unwrap_or_default();
    (2..)
        .map(|k| folder.join(format!("{stem}_{k}.{ext}")))
        .find(|p| !(p.exists() || part_path(p).exists()))
        .unwrap_or_else(|| path.to_path_buf())
}

/// The width and height of a PNG file, read from its header.
pub(crate) fn png_size(path: &Path) -> Option<(u32, u32)> {
    let mut head = [0u8; 24];
    std::fs::File::open(path).ok()?.read_exact(&mut head).ok()?;
    if &head[..8] != b"\x89PNG\r\n\x1a\n" || &head[12..16] != b"IHDR" {
        return None;
    }
    let be = |i: usize| u32::from_be_bytes([head[i], head[i + 1], head[i + 2], head[i + 3]]);
    Some((be(16), be(20)))
}

fn frame_extension(frames: &[PathBuf]) -> Result<String, Stop> {
    let ext = |p: &PathBuf| p.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default();
    let first = frames.first().map(ext).ok_or_else(|| Stop::Failed("there are no frames to encode".into(), "no_frames"))?;
    if !["png", "jpg", "jpeg", "tif", "tiff"].contains(&first.as_str()) {
        return Err(Stop::Failed(format!("frames must be png, jpeg or tiff files, not .{first}"), "invalid_arguments"));
    }
    if let Some(odd) = frames.iter().find(|p| ext(p) != first) {
        return Err(Stop::Failed(format!("every frame must be a .{first} file; {} is not", odd.display()), "invalid_arguments"));
    }
    Ok(first)
}

/// Links (or copies) the frames into `dir` as f000001.<ext>, f000002.<ext>, ... so ffmpeg reads one numbered sequence.
fn stage(frames: &[PathBuf], dir: &Path, ext: &str, cancel: &AtomicBool) -> Result<(), Stop> {
    let _ = std::fs::remove_dir_all(dir);
    std::fs::create_dir_all(dir).map_err(|e| Stop::Failed(format!("cannot make {}: {e}", dir.display()), "write_failed"))?;
    for (i, f) in frames.iter().enumerate() {
        if cancel.load(Ordering::SeqCst) {
            return Err(Stop::Cancelled);
        }
        if !f.is_file() {
            return Err(Stop::Failed(format!("frame {} is missing", f.display()), "no_frames"));
        }
        let to = dir.join(format!("f{:06}.{ext}", i + 1));
        if std::fs::hard_link(f, &to).is_err() {
            std::fs::copy(f, &to).map_err(|e| Stop::Failed(format!("cannot copy {} for ffmpeg: {e}", f.display()), "write_failed"))?;
        }
    }
    Ok(())
}

enum Outcome {
    Done,
    Cancelled,
    Failed(String),
}

fn run_ffmpeg(program: &Path, args: &[String], total: usize, cancel: &AtomicBool, progress: &mut dyn FnMut(f32)) -> Outcome {
    let mut child = match Command::new(program).args(args).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::piped()).spawn() {
        Ok(c) => c,
        Err(e) => return Outcome::Failed(format!("{} could not be started: {e}", program.display())),
    };
    let frame = Arc::new(AtomicU64::new(0));
    let seen = Arc::clone(&frame);
    let out = child.stdout.take();
    let reader = std::thread::spawn(move || {
        if let Some(o) = out {
            for line in BufReader::new(o).lines().map_while(Result::ok) {
                if let Some(n) = line.strip_prefix("frame=").and_then(|v| v.trim().parse::<u64>().ok()) {
                    seen.store(n, Ordering::SeqCst);
                }
            }
        }
    });
    let mut err = child.stderr.take();
    let err_reader = std::thread::spawn(move || {
        let mut s = String::new();
        if let Some(e) = err.as_mut() {
            let _ = e.read_to_string(&mut s);
        }
        s
    });
    let status = loop {
        if cancel.load(Ordering::SeqCst) {
            let _ = child.kill();
            let _ = child.wait();
            let _ = reader.join();
            let _ = err_reader.join();
            return Outcome::Cancelled;
        }
        match child.try_wait() {
            Ok(Some(s)) => break s,
            Ok(None) => {
                progress((frame.load(Ordering::SeqCst) as f32 / total.max(1) as f32).min(1.0));
                std::thread::sleep(Duration::from_millis(50));
            }
            Err(e) => {
                let _ = child.kill();
                return Outcome::Failed(format!("ffmpeg could not be waited for: {e}"));
            }
        }
    };
    let _ = reader.join();
    let messages = err_reader.join().unwrap_or_default();
    if status.success() {
        Outcome::Done
    } else {
        let code = status.code().map(|c| format!("exit code {c}")).unwrap_or_else(|| "a signal".into());
        let tail = probe::tail(&messages, TAIL);
        Outcome::Failed(if tail.is_empty() { format!("ffmpeg stopped with {code}") } else { format!("ffmpeg stopped with {code}: {tail}") })
    }
}

/// Encodes `frames` (in order) into the movie `out` with the best encoder this ffmpeg has for the format, trying the
/// next one when a hardware encoder fails. Nothing is left under `out` unless ffmpeg finished.
pub(crate) fn encode(frames: &[PathBuf], out: &Path, s: Settings, cancel: &AtomicBool, progress: &mut dyn FnMut(f32)) -> Result<Encoded, Stop> {
    let ext = frame_extension(frames)?;
    let (found, notes) = find::find();
    let found = found.ok_or_else(|| {
        let mut m = MISSING.to_string();
        for n in notes {
            m.push_str("; ");
            m.push_str(&n);
        }
        Stop::Failed(m, "ffmpeg_missing")
    })?;
    let p = probe::probe(&found.path).map_err(|e| Stop::Failed(e, "ffmpeg_failed"))?;
    let listed = |e: &str| p.has(e);
    let mut works = |e: &str| p.hardware_works(&found.path, e);
    let list = encoders::candidates(s.format, &listed, &mut works);
    if list.is_empty() {
        return Err(Stop::Failed(format!("{} has no encoder for {}: it needs {}", found.path.display(), s.format.name(), encoders::needs(s.format)), "encoder_missing"));
    }
    let folder = out.parent().ok_or_else(|| Stop::Failed(format!("{} has no folder", out.display()), "invalid_arguments"))?;
    std::fs::create_dir_all(folder).map_err(|e| Stop::Failed(format!("cannot make the folder {}: {e}", folder.display()), "write_failed"))?;
    let stem = out.file_name().and_then(|n| n.to_str()).unwrap_or("movie");
    let staging = folder.join(format!(".{stem}.frames.part"));
    let result = stage(frames, &staging, &ext, cancel).and_then(|()| run_all(&found, &p.version, &list, frames.len(), &staging, &ext, out, s, cancel, progress));
    let _ = std::fs::remove_dir_all(&staging);
    result
}

#[allow(clippy::too_many_arguments)]
fn run_all(
    found: &find::Found,
    version: &str,
    list: &[&'static str],
    total: usize,
    staging: &Path,
    ext: &str,
    out: &Path,
    s: Settings,
    cancel: &AtomicBool,
    progress: &mut dyn FnMut(f32),
) -> Result<Encoded, Stop> {
    let part = part_path(out);
    let rate = encoders::rate(s.fps);
    let input = staging.join(format!("f%06d.{ext}"));
    let mut tried = Vec::new();
    for (k, encoder) in list.iter().enumerate() {
        let mut args: Vec<String> = ["-hide_banner", "-nostdin", "-loglevel", "error", "-y"].map(String::from).to_vec();
        if encoders::hardware(encoder) {
            args.extend(encoders::device_args(encoder));
        }
        args.extend(["-framerate", &rate, "-start_number", "1", "-i"].map(String::from));
        args.push(input.to_string_lossy().into_owned());
        args.extend(encoders::output_args(encoder, &s));
        args.extend(["-r", &rate, "-an", "-progress", "pipe:1", "-nostats", "-f", s.format.name()].map(String::from));
        args.push(part.to_string_lossy().into_owned());
        match run_ffmpeg(&found.path, &args, total, cancel, progress) {
            Outcome::Done => {
                let bytes = std::fs::metadata(&part).map(|m| m.len()).unwrap_or(0);
                if let Err(e) = std::fs::rename(&part, out) {
                    let _ = std::fs::remove_file(&part);
                    return Err(Stop::Failed(format!("cannot rename {} to {}: {e}", part.display(), out.display()), "write_failed"));
                }
                return Ok(Encoded {
                    path: out.to_path_buf(),
                    bytes,
                    encoder: encoder.to_string(),
                    codec: encoders::codec(encoder, s.alpha),
                    ffmpeg: found.path.clone(),
                    source: found.source,
                    version: version.to_string(),
                    frames: total,
                    tried,
                });
            }
            Outcome::Cancelled => {
                let _ = std::fs::remove_file(&part);
                return Err(Stop::Cancelled);
            }
            Outcome::Failed(m) => {
                let _ = std::fs::remove_file(&part);
                if encoders::hardware(encoder) && k + 1 < list.len() {
                    tried.push(format!("{encoder}: {m}"));
                    continue;
                }
                return Err(Stop::Failed(format!("{encoder}: {m}"), "encode_failed"));
            }
        }
    }
    Err(Stop::Failed("no encoder finished".into(), "encode_failed"))
}
