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
