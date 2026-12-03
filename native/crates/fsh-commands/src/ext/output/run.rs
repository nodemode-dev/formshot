//! The queue's thread: renders one job after another and writes its files.

use super::denoise::final_beauty;
use super::files::{self, Context, Stopped};
use super::naming;
use super::queue::{lock, next, Job, JobState, Shared, Spec};
use super::renderer::{Inputs, JobRenderer};
use super::spec::{self, Prepared, Source};
use crate::clock::Moment;
use fsh_render_cpu::{PassBuffer, PixelMean};
use std::collections::BTreeMap;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;

enum Stop {
    Cancelled,
    Failed(String, &'static str),
}

fn update(shared: &Shared, id: u64, f: impl FnOnce(&mut Job)) {
    let mut q = lock(shared);
    if let Some(j) = q.job_mut(id) {
        f(j);
    }
    q.touch();
}

pub(crate) fn worker(shared: Arc<Shared>) {
    while let Some((id, spec, cancel)) = next(&shared) {
        let out = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| execute(&shared, id, &spec, &cancel)))
            .unwrap_or_else(|_| Err(Stop::Failed("the job stopped after an internal error".into(), "internal")));
        let mut q = lock(&shared);
        let remove = if let Some(j) = q.job_mut(id) {
            j.finished_ms = Some(naming::now_ms());
            match out {
                Ok(()) => {
                    j.state = JobState::Done;
                    j.progress = 1.0;
                }
                Err(Stop::Cancelled) => j.state = JobState::Cancelled,
                Err(Stop::Failed(m, code)) => {
                    j.state = JobState::Failed;
                    j.error = Some((m, code.to_string()));
                }
            }
            j.remove_when_stopped
        } else {
            false
        };
        if remove {
            q.jobs.retain(|j| j.id != id);
        }
        q.touch();
    }
}

fn stopped(cancel: &AtomicBool) -> Result<(), Stop> {
    if cancel.load(Ordering::SeqCst) {
        Err(Stop::Cancelled)
    } else {
        Ok(())
    }
}

/// Renders the film to `target` samples and reads it back: means and the asked passes.
fn film(shared: &Shared, id: u64, r: &mut JobRenderer, target: u32, cancel: &AtomicBool, t0: Moment) -> Result<(Vec<PixelMean>, Vec<PassBuffer>), String> {
    while r.samples() < target {
        if cancel.load(Ordering::SeqCst) {
            return Ok((Vec::new(), Vec::new()));
        }
        let done = r.samples();
        let n = (target - done).min(if done < 4 { 1 } else { 8 });
        r.render_pass(n, cancel)?;
        let s = r.samples().min(target);
        update(shared, id, |j| {
            j.samples_done = s;
            j.seconds = t0.elapsed().as_secs_f64();
            j.progress = 0.95 * s as f32 / target.max(1) as f32;
        });
    }
    Ok((r.means()?, r.pass_buffers()?))
}

fn execute(shared: &Shared, id: u64, spec: &Spec, cancel: &AtomicBool) -> Result<(), Stop> {
    if let Some(movie) = super::queue::movie_of(shared, id) {
        return movie_job(shared, id, &movie, cancel);
    }
    let p: Prepared = match &spec.source {
        Source::Ready(p) => (**p).clone(),
        Source::Project(path) => spec::from_project(path, &spec.pick, &spec.overrides).map_err(|e| Stop::Failed(e.to_string(), e.code()))?,
    };
    let (w, h) = (p.snapshot.render.width, p.snapshot.render.height);
    update(shared, id, |j| {
        j.width = w;
        j.height = h;
        j.samples = p.samples;
        j.title = p.title.clone();
        j.camera_index = p.camera_index;
        j.camera_name = p.camera_name.clone();
        j.denoise = p.denoise;
        j.passes = p.snapshot.render.passes.iter().map(|k| k.name().to_string()).collect();
        j.transparent = p.snapshot.environment.background == fsh_scene::BackgroundMode::Transparent;
        for w in &p.warnings {
            if !j.warnings.contains(w) {
                j.warnings.push(w.clone());
            }
        }
    });
    stopped(cancel)?;
    let inputs = Inputs { snapshot: Arc::clone(&p.snapshot), env: p.env.clone(), textures: p.textures.clone(), threads: spec.threads };
    let (mut r, mut note) = JobRenderer::open(&spec.device, &inputs, &spec.failed).map_err(|e| Stop::Failed(e, "render_failed"))?;
    let shown = |r: &JobRenderer, note: &Option<String>| {
        let (d, b, n) = (r.device().to_string(), r.backend().to_string(), note.clone());
        update(shared, id, |j| {
            j.drew = Some(d);
            j.backend = Some(b);
            j.note = n;
        });
    };
    shown(&r, &note);
    let t0 = Moment::now();
    let (means, passes) = match film(shared, id, &mut r, p.samples, cancel, t0) {
        Ok(f) => f,
        Err(e) if r.is_gpu() => {
            stopped(cancel)?;
            note = Some(crate::device::fallback_note(r.device(), &e));
            r = JobRenderer::cpu(&inputs).map_err(|e| Stop::Failed(e, "render_failed"))?;
            shown(&r, &note);
            film(shared, id, &mut r, p.samples, cancel, t0).map_err(|e| Stop::Failed(e, "render_failed"))?
        }
        Err(e) => return Err(Stop::Failed(e, "render_failed")),
    };
    stopped(cancel)?;
    let (fw, fh) = r.film_size();
    if (fw, fh) != (w, h) || means.len() != w as usize * h as usize {
        return Err(Stop::Failed(format!("the film is {fw}x{fh}, the picture {w}x{h}"), "render_failed"));
    }
    update(shared, id, |j| {
        j.state = JobState::Writing;
        j.progress = 0.95;
    });
    let beauty = final_beauty(&p.snapshot, &means, w, h, r.samples(), p.denoise);
    let mut beauty = beauty;
    crate::ext::measure::draw_into(spec.output.tokens.get("measure").map(String::as_str), &p.snapshot, &mut beauty.radiance, &mut beauty.alpha, w, h);
    drop(means);
    let samples = r.samples();
    drop(r);
    let route = beauty.route.as_ref().map(|r| r.json());
    update(shared, id, |j| j.denoiser = route);
    stopped(cancel)?;
    let (date, time) = naming::date_time_utc();
    let mut tokens: BTreeMap<&'static str, String> = BTreeMap::new();
    tokens.insert("project", naming::safe(&p.title));
    tokens.insert("camera", naming::safe(&p.camera_name));
    tokens.insert("date", date);
    tokens.insert("time", time);
    tokens.insert("frame", format!("{:04}", spec.output.frame));
    tokens.insert("job", id.to_string());
    tokens.insert("width", w.to_string());
    tokens.insert("height", h.to_string());
    tokens.insert("samples", p.samples.to_string());
    for (k, v) in &spec.output.tokens {
        tokens.entry(k).or_insert_with(|| naming::safe(v));
    }
    let cx = Context { snapshot: &p.snapshot, output: &spec.output, tokens, samples, camera: p.camera_name.clone(), title: p.title.clone() };
    let planned = files::plan(&cx, &beauty, &passes, w, h).map_err(|e| Stop::Failed(e, "write_failed"))?;
    drop(passes);
    let paths = files::name_files(&cx, &planned);
    let sizes = files::write_all(&planned, &paths, &spec.output.options, cancel, &mut |done, total| {
        update(shared, id, |j| j.progress = 0.95 + 0.05 * done as f32 / total.max(1) as f32);
    })
    .map_err(|s| match s {
        Stopped::Cancelled => Stop::Cancelled,
        Stopped::Failed(m) => Stop::Failed(m, "write_failed"),
    })?;
    let written: Vec<(String, String, u64)> =
        planned.iter().zip(&paths).zip(sizes).map(|((pl, path), b)| (pl.pass.clone(), path.to_string_lossy().into_owned(), b)).collect();
    update(shared, id, |j| j.files = written);
    Ok(())
}

/// The beauty files of the frame jobs, in order, and every file they wrote; a frame job that did not finish stops
/// the movie (cancelled with it, or failed with its reason).
fn movie_frames(shared: &Shared, ids: &[u64], s: &mut crate::ext::video::Settings) -> Result<(Vec<std::path::PathBuf>, Vec<String>), Stop> {
    let q = lock(shared);
    let mut beauty = Vec::with_capacity(ids.len());
    let mut all = Vec::new();
    for id in ids {
        let j = q.jobs.iter().find(|j| j.id == *id).ok_or_else(|| Stop::Failed(format!("frame job {id} was removed from the queue, so the movie cannot be made"), "frames_missing"))?;
        match j.state {
            JobState::Done => {}
            JobState::Cancelled => return Err(Stop::Cancelled),
            JobState::Failed => {
                let why = j.error.as_ref().map(|(m, _)| m.as_str()).unwrap_or("it failed");
                return Err(Stop::Failed(format!("frame job {id} failed ({why}), so the movie was not made"), "frames_missing"));
            }
            other => {
                return Err(Stop::Failed(format!("frame job {id} is {} when the movie job started; keep the movie job after its frames", other.as_str()), "frames_missing"))
            }
        }
        let file = j.files.iter().find(|f| f.0 == "beauty").or(j.files.first()).ok_or_else(|| Stop::Failed(format!("frame job {id} wrote no file"), "frames_missing"))?;
        beauty.push(std::path::PathBuf::from(&file.1));
        all.extend(j.files.iter().map(|f| f.1.clone()));
        if s.width == 0 {
            s.width = j.width;
            s.height = j.height;
        }
    }
    Ok((beauty, all))
}

/// A movie job: ffmpeg encodes the frames into `<movie>.part`, renamed when it finishes; the job lists the movie as
/// its one file, the encoder as its backend and the encode in its note, and drops the frames unless they are kept.
fn movie_job(shared: &Shared, id: u64, movie: &crate::ext::video::Movie, cancel: &AtomicBool) -> Result<(), Stop> {
    use crate::ext::video::{encode, MovieFrames};
    let t0 = Moment::now();
    let mut s = movie.settings;
    let (frames, written) = match &movie.frames {
        MovieFrames::Files(f) => (f.clone(), Vec::new()),
        MovieFrames::Jobs(ids) => movie_frames(shared, ids, &mut s)?,
    };
    if s.width == 0 {
        (s.width, s.height) = frames.first().and_then(|f| encode::png_size(f)).unwrap_or((0, 0));
    }
    let path = encode::free_path(&movie.path, movie.overwrite);
    let out = encode::encode(&frames, &path, s, cancel, &mut |f| {
        update(shared, id, |j| {
            j.progress = 0.99 * f;
            j.seconds = t0.elapsed().as_secs_f64();
        })
    });
    lock(shared).movies.remove(&id);
    let e = out.map_err(|e| match e {
        encode::Stop::Cancelled => Stop::Cancelled,
        encode::Stop::Failed(m, code) => Stop::Failed(m, code),
    })?;
    let (w, h) = s.format.size(s.width, s.height);
    let mut note = format!(
        "{} ({}) in {}, {} frames at {} fps, {}; ffmpeg {} ({}, found through {})",
        e.codec,
        e.encoder,
        s.format.name(),
        e.frames,
        crate::ext::video::encoders::rate(s.fps),
        if w > 0 { format!("{w}x{h}") } else { "size unknown".into() },
        e.version,
        e.ffmpeg.display(),
        e.source
    );
    for t in &e.tried {
        note.push_str(&format!("; {t}"));
    }
    if !movie.keep_frames {
        for f in &written {
            let _ = std::fs::remove_file(f);
        }
        if let Some(dir) = frames.first().and_then(|f| f.parent()).filter(|d| Some(*d) != e.path.parent()) {
            let _ = std::fs::remove_dir(dir);
        }
    }
    update(shared, id, |j| {
        j.backend = Some(e.encoder.clone());
        j.note = Some(note);
        j.width = w;
        j.height = h;
        j.seconds = t0.elapsed().as_secs_f64();
        j.files = vec![("movie".into(), e.path.to_string_lossy().into_owned(), e.bytes)];
    });
    Ok(())
}
