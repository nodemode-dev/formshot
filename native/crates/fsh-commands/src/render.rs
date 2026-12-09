use crate::clock::Moment;
use crate::device::{self, Failed, PreviewRenderer};
use crate::error::{EngineError, Result};
use fsh_render_cpu::{EnvImage, Image};
use fsh_scene::fsh_materials::TextureSet;
use fsh_scene::lighting::IesTable;
use fsh_scene::RenderSnapshot;
use std::collections::VecDeque;
use std::sync::atomic::{AtomicBool, AtomicU64, AtomicUsize, Ordering};
use std::sync::{Arc, Condvar, Mutex, MutexGuard};
use std::thread::JoinHandle;
use std::time::Duration;

const PASS_SECONDS: f64 = 0.35;
const MAX_PASS_SAMPLES: u32 = 16;

/// A renderer to create on the render thread: the device asked for and the scene to give it.
#[derive(Clone)]
pub struct Build {
    pub device: String,
    pub snapshot: Arc<RenderSnapshot>,
    pub env: Option<EnvImage>,
    pub env_key: String,
    pub textures: Option<TextureSet>,
    pub ies: Vec<Arc<IesTable>>,
    gen: u64,
}

impl Build {
    /// A request for `device` with this scene.
    pub fn new(device: &str, snapshot: Arc<RenderSnapshot>, env: Option<EnvImage>, env_key: String) -> Self {
        Self { device: device.to_string(), snapshot, env, env_key, textures: None, ies: Vec::new(), gen: 0 }
    }

    /// The same request with the pixels of the snapshot's textures.
    pub fn with_textures(mut self, textures: Option<TextureSet>) -> Self {
        self.textures = textures;
        self
    }

    /// The same request with the IES tables of the snapshot's lamps (`RenderLighting::ies` order).
    pub fn with_ies(mut self, tables: Vec<Arc<IesTable>>) -> Self {
        self.ies = tables;
        self
    }
}

type Job = Box<dyn FnOnce(&mut Failed) + Send>;

/// Where the background render stands.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum RenderState {
    /// No renderer yet.
    Idle,
    /// Passes are being added.
    Running,
    /// The sample target is reached.
    Converged,
    /// Stopped by render.stop (samples kept).
    Stopped,
}

impl RenderState {
    /// Wire name.
    pub fn as_str(self) -> &'static str {
        match self {
            RenderState::Idle => "idle",
            RenderState::Running => "running",
            RenderState::Converged => "converged",
            RenderState::Stopped => "stopped",
        }
    }
}

/// Counters read from the renderer when it was free.
#[derive(Clone, Copy, Debug)]
pub struct Live {
    pub samples: u32,
    pub width: u32,
    pub height: u32,
    pub rays: u64,
    pub seconds: f64,
    pub passes: u32,
    pub min_samples: u32,
    pub max_samples: u32,
    pub converged: f32,
}

/// What render.status reports.
#[derive(Clone, Copy, Debug)]
pub struct Status {
    pub state: RenderState,
    pub samples: u32,
    pub target: u32,
    pub width: u32,
    pub height: u32,
    pub live: Option<Live>,
    pub moving: bool,
    pub settling: bool,
    pub scale: f32,
    pub budget: f64,
    pub adaptive: bool,
    pub preparing: bool,
    pub job: u64,
}

impl Status {
    /// `moving` while the camera moves and for the settle time after, `refining` while passes are added, `settled`
    /// otherwise.
    pub fn regime(&self) -> &'static str {
        if self.moving || self.settling {
            "moving"
        } else if self.state == RenderState::Running {
            "refining"
        } else {
            "settled"
        }
    }
}

/// A developed frame kept for render.frame and export, with the render job it belongs to.
#[derive(Clone)]
pub struct Frame {
    pub image: Arc<Image>,
    pub samples: u32,
    pub serial: u64,
    pub job: u64,
}

struct Ctl {
    running: bool,
    converged: bool,
    quit: bool,
    target: u32,
    unit: f64,
    moving: bool,
    scale: f32,
    move_scale: f32,
    settle_until: Option<Moment>,
    ladder: usize,
    ladder_floor: f32,
    budget: f64,
    adaptive: bool,
}

/// Resolution asked of the renderer while the camera moves, before a pass has been timed.
pub const MOVING_SCALE: f32 = 0.5;

/// Time the moving resolution is kept after the camera stops, before refining starts.
pub const SETTLE: Duration = Duration::from_millis(150);

/// Long side, in pixels, under which interaction passes never go.
const FLOOR_SIDE: f32 = 480.0;

/// Scales of the refining ladder below full size.
const LADDER: [f32; 2] = [0.25, 0.5];

/// Relative change of the measured moving scale needed before it is applied (a change of scale clears the film).
const HYSTERESIS: f32 = 0.2;

/// Interaction pass time aimed at, in seconds (the balanced viewport quality).
pub const DEFAULT_BUDGET: f64 = 0.033;

type Slot = Option<Box<dyn PreviewRenderer>>;

struct Shared {
    renderer: Mutex<Slot>,
    engine: Mutex<Option<(String, String)>>,
    present: AtomicBool,
    interrupt: AtomicBool,
    pending: AtomicUsize,
    ctl: Mutex<Ctl>,
    wake: Condvar,
    frame: Mutex<Option<Frame>>,
    serial: AtomicUsize,
    job: AtomicU64,
    error: Mutex<Option<String>>,
    build: Mutex<Option<Build>>,
    building: AtomicBool,
    jobs: Mutex<VecDeque<Job>>,
    failed: Mutex<Failed>,
    note: Mutex<Option<String>>,
    live: Mutex<Option<Live>>,
    region: Mutex<Option<[f32; 4]>>,
    region_note: Mutex<Option<String>>,
    ies: Mutex<Vec<Arc<IesTable>>>,
    threads: usize,
}

fn lock<T>(m: &Mutex<T>) -> MutexGuard<'_, T> {
    m.lock().unwrap_or_else(|p| p.into_inner())
}

/// Owns a renderer and, when threaded, the worker thread that adds progressive passes to it.
pub struct RenderControl {
    shared: Arc<Shared>,
    worker: Option<JoinHandle<()>>,
    threaded: bool,
}

/// Exclusive access to the renderer while the worker is held off; dropping it lets the worker continue.
pub struct Held<'a> {
    control: &'a RenderControl,
    guard: Option<MutexGuard<'a, Slot>>,
}

impl Held<'_> {
    /// The renderer, if one exists.
    pub fn renderer(&mut self) -> Option<&mut (dyn PreviewRenderer + 'static)> {
        self.guard.as_mut().and_then(|g| g.as_deref_mut())
    }

    /// Installs or removes the renderer.
    pub fn set(&mut self, r: Slot) {
        if let Some(g) = self.guard.as_mut() {
            install(&self.control.shared, g, r);
        }
    }

    /// Gives the renderer the IES tables of its snapshot's lamps and keeps them for a CPU fallback; false when there
    /// is no renderer.
    pub fn set_ies(&mut self, tables: Vec<Arc<IesTable>>) -> bool {
        let Some(r) = self.renderer() else { return false };
        r.set_ies(tables.clone());
        *lock(&self.control.shared.ies) = tables;
        true
    }

    /// Marks the accumulation as restarted so the worker runs again (if started) and re-develops.
    pub fn restarted(&mut self) {
        let mut c = lock(&self.control.shared.ctl);
        c.converged = false;
    }

    /// `restarted` after a reset of the whole film: a new render job starts (status and frame stop showing the old
    /// one) and outside interaction the refining ladder starts over.
    pub fn restarted_full(&mut self) {
        if let Some(g) = self.guard.as_ref() {
            new_job(&self.control.shared, g);
        }
        let mut c = lock(&self.control.shared.ctl);
        c.converged = false;
        if !c.moving && c.settle_until.is_none() {
            c.ladder = 0;
            c.ladder_floor = 0.0;
        }
    }

    /// Re-develops the current samples into the kept frame (display changes).
    pub fn redevelop(&mut self) {
        let s = &self.control.shared;
        if let Some(g) = self.guard.as_mut() {
            develop_or_fall_back(s, g);
        }
    }
}

/// Starts a new render job: frames and counters of earlier jobs are no longer reported; the counters become those
/// of `g` as it is now (just reset).
fn new_job(shared: &Shared, g: &Slot) {
    shared.job.fetch_add(1, Ordering::SeqCst);
    *lock(&shared.live) = g.as_deref().map(live_of);
}

fn install(shared: &Shared, g: &mut Slot, r: Slot) {
    {
        let mut c = lock(&shared.ctl);
        c.scale = 1.0;
        c.unit = 0.0;
        c.move_scale = 0.0;
        c.ladder = 0;
        c.ladder_floor = 0.0;
    }
    shared.present.store(r.is_some(), Ordering::SeqCst);
    *lock(&shared.engine) = r.as_deref().map(|r| (r.device().to_string(), r.backend().to_string()));
    *g = r;
    apply_region(shared, g);
    new_job(shared, g);
}

/// Gives the installed renderer the session's render region and keeps why it could not take it.
fn apply_region(shared: &Shared, g: &mut Slot) {
    let region = *lock(&shared.region);
    let note = match g.as_deref_mut() {
        Some(r) => r.set_region(region).err().map(|e| format!("{e} ({})", r.device())),
        None => None,
    };
    *lock(&shared.region_note) = note;
}

/// Replaces a failed GPU renderer by the CPU path tracer on the same scene, remembering a device failure for the
/// session. Returns false when no CPU renderer could be made either.
fn fall_back(shared: &Shared, g: &mut Slot, e: EngineError) -> bool {
    let Some(r) = g.as_deref() else { return false };
    let id = r.device().to_string();
    let inputs = r.inputs();
    let textures = r.fallback_textures();
    let note = device::failure_note(&id, &e, &mut lock(&shared.failed));
    let mut cpu = inputs.and_then(|(snap, env)| device::cpu(snap, env, shared.threads).ok());
    if let Some(c) = cpu.as_mut().filter(|_| textures.is_some()) {
        c.set_textures(textures);
    }
    let ies = lock(&shared.ies).clone();
    if let Some(c) = cpu.as_mut().filter(|_| !ies.is_empty()) {
        c.set_ies(ies);
    }
    let ok = cpu.is_some();
    *lock(&shared.note) = Some(note);
    if ok {
        install(shared, g, cpu);
        lock(&shared.ctl).converged = false;
    } else {
        *lock(&shared.error) = Some(format!("{e}; the CPU path tracer could not take over"));
        install(shared, g, None);
    }
    ok
}

fn develop_or_fall_back(shared: &Shared, g: &mut Slot) {
    let Some(r) = g.as_deref_mut() else { return };
    match store_frame(shared, r) {
        Ok(()) => {}
        Err(e) if r.inputs().is_some() => {
            if fall_back(shared, g, e) {
                if let Some(r) = g.as_deref_mut() {
                    let _ = store_frame(shared, r);
                }
            }
        }
        Err(e) => *lock(&shared.error) = Some(e.to_string()),
    }
}

impl Drop for Held<'_> {
    fn drop(&mut self) {
        self.guard = None;
        let s = &self.control.shared;
        if s.pending.fetch_sub(1, Ordering::SeqCst) == 1 {
            s.interrupt.store(false, Ordering::SeqCst);
        }
        let _c = lock(&s.ctl);
        s.wake.notify_all();
    }
}

fn live_of(r: &dyn PreviewRenderer) -> Live {
    let st = r.stats();
    Live {
        samples: st.samples,
        width: r.width(),
        height: r.height(),
        rays: st.rays,
        seconds: st.seconds,
        passes: st.passes,
        min_samples: st.min_samples,
        max_samples: st.max_samples,
        converged: st.converged,
    }
}

fn store_frame(shared: &Shared, r: &mut dyn PreviewRenderer) -> Result<()> {
    let image = r.develop(None)?;
    let serial = shared.serial.fetch_add(1, Ordering::SeqCst) as u64 + 1;
    let job = shared.job.load(Ordering::SeqCst);
    *lock(&shared.frame) = Some(Frame { image: Arc::new(image), samples: r.stats().samples, serial, job });
    *lock(&shared.live) = Some(live_of(r));
    Ok(())
}

/// Creates the requested renderer on this (the render) thread and installs it. A request that changed while the
/// renderer was being made is applied to it when it names the same device, or left for the next round.
fn build_step(shared: &Shared) {
    let Some(req) = lock(&shared.build).clone() else {
        shared.building.store(false, Ordering::SeqCst);
        return;
    };
    let mut failed = lock(&shared.failed).clone();
    let opened = device::open(&req.device, Arc::clone(&req.snapshot), req.env.clone(), shared.threads, &mut failed);
    lock(&shared.failed).extend(failed);
    let mut g = lock(&shared.renderer);
    let mut b = lock(&shared.build);
    let opened = match opened {
        Ok(o) => o,
        Err(e) => {
            *lock(&shared.error) = Some(format!("the renderer could not be made: {e}"));
            if b.as_ref().is_some_and(|n| n.gen == req.gen) {
                *b = None;
            }
            shared.building.store(b.is_some(), Ordering::SeqCst);
            return;
        }
    };
    let mut r = opened.renderer;
    let textures = match b.as_ref() {
        Some(n) if n.device == req.device => n.textures.clone(),
        _ => req.textures.clone(),
    };
    if textures.is_some() {
        r.set_textures(textures);
    }
    let ies = match b.as_ref() {
        Some(n) if n.device == req.device => n.ies.clone(),
        _ => req.ies.clone(),
    };
    if !ies.is_empty() {
        r.set_ies(ies.clone());
    }
    *lock(&shared.ies) = ies;
    match b.as_ref() {
        Some(n) if n.gen == req.gen => *b = None,
        Some(n) if n.device == req.device => {
            if n.env_key != req.env_key {
                r.set_environment_image(n.env.clone());
            }
            if let Err(e) = r.set_snapshot(Arc::clone(&n.snapshot)) {
                *lock(&shared.error) = Some(e.to_string());
            }
            *b = None;
        }
        _ => {}
    }
    shared.building.store(b.is_some(), Ordering::SeqCst);
    drop(b);
    *lock(&shared.note) = opened.note;
    *lock(&shared.error) = None;
    install(shared, &mut g, Some(r));
    lock(&shared.ctl).converged = false;
}

fn run_jobs(shared: &Shared) {
    loop {
        let Some(job) = lock(&shared.jobs).pop_front() else { return };
        let mut failed = lock(&shared.failed);
        let _ = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| job(&mut failed)));
    }
}

fn pass_size(done: u32, target: u32, seconds_per_sample: f64, mode: Mode) -> u32 {
    let left = target.saturating_sub(done).max(1);
    if done < 2 || mode != Mode::Full {
        return 1;
    }
    let by_time = if seconds_per_sample > 0.0 { (PASS_SECONDS / seconds_per_sample).floor() as u32 } else { 1 };
    by_time.clamp(1, MAX_PASS_SAMPLES).min(left)
}

/// What the next pass is for: following a moving camera, climbing the refining ladder, or refining at full size.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Mode {
    Moving,
    Ladder,
    Full,
}

/// Smallest resolution scale whose long side still has `FLOOR_SIDE` pixels (1 for smaller images).
fn floor_scale(width: u32, height: u32) -> f32 {
    let long = width.max(height) as f32;
    if long <= FLOOR_SIDE {
        1.0
    } else {
        (FLOOR_SIDE / long).max(fsh_render_cpu::MIN_RESOLUTION_SCALE)
    }
}

fn tick(c: &mut Ctl, now: Moment) {
    if c.settle_until.is_some_and(|t| now >= t) {
        c.settle_until = None;
        c.converged = false;
    }
}

/// Chooses the mode and resolution scale of the next pass. Moving passes aim at `budget` seconds from the measured
/// cost of a full-size sample (cost grows with the square of the scale); the ladder steps up from where the moving
/// passes left off and is skipped when a full-size pass already fits the budget.
fn plan(c: &mut Ctl, width: u32, height: u32) -> (Mode, f32) {
    let floor = floor_scale(width, height);
    if c.moving || c.settle_until.is_some() {
        let aim = if c.unit > 0.0 { (c.budget / c.unit).sqrt() as f32 } else { MOVING_SCALE };
        let aim = aim.clamp(floor, 1.0);
        if c.move_scale <= 0.0 || (aim - c.move_scale).abs() > HYSTERESIS * c.move_scale {
            c.move_scale = aim;
        }
        return (Mode::Moving, c.move_scale.clamp(floor, 1.0));
    }
    let fits = c.unit > 0.0 && c.unit <= c.budget;
    while c.ladder < LADDER.len() {
        let s = LADDER[c.ladder].max(floor);
        if s >= 1.0 || fits || s <= c.ladder_floor {
            c.ladder += 1;
            continue;
        }
        return (Mode::Ladder, s);
    }
    (Mode::Full, 1.0)
}

fn step(shared: &Shared) -> bool {
    let mut g = lock(&shared.renderer);
    let Some(r) = g.as_deref_mut() else {
        lock(&shared.ctl).converged = true;
        return false;
    };
    let (target, unit, adaptive, mode, want) = {
        let mut c = lock(&shared.ctl);
        tick(&mut c, Moment::now());
        if !c.running || c.converged {
            return false;
        }
        let (mode, want) = plan(&mut c, r.width(), r.height());
        (c.target, c.unit, c.adaptive, mode, want)
    };
    r.set_adaptive(adaptive && mode == Mode::Full);
    let used = r.set_resolution_scale(want);
    lock(&shared.ctl).scale = used;
    let done = r.stats().samples;
    if done >= target && mode != Mode::Ladder {
        develop_or_fall_back(shared, &mut g);
        lock(&shared.ctl).converged = true;
        return false;
    }
    let n = pass_size(done, target, unit, mode);
    let report = match r.render_pass(n, &shared.interrupt) {
        Ok(rep) => rep,
        Err(e) => return fall_back(shared, &mut g, e),
    };
    {
        let mut c = lock(&shared.ctl);
        if report.complete && n > 0 && report.seconds > 0.0 {
            let x = report.seconds / (n as f64 * (used as f64).powi(2));
            c.unit = if c.unit > 0.0 { 0.5 * (c.unit + x) } else { x };
        }
        if mode == Mode::Ladder && report.complete {
            c.ladder += 1;
        }
    }
    develop_or_fall_back(shared, &mut g);
    let mut c = lock(&shared.ctl);
    if mode == Mode::Full && report.complete && g.as_deref().is_some_and(|r| r.stats().samples >= c.target) {
        c.converged = true;
        return false;
    }
    true
}

fn worker(shared: Arc<Shared>) {
    loop {
        {
            let mut c = lock(&shared.ctl);
            loop {
                tick(&mut c, Moment::now());
                let idle = !c.running || c.converged || shared.pending.load(Ordering::SeqCst) > 0;
                if c.quit || !lock(&shared.jobs).is_empty() || shared.building.load(Ordering::SeqCst) || !idle {
                    break;
                }
                c = match c.settle_until {
                    Some(t) => shared.wake.wait_timeout(c, t.saturating_duration_since(Moment::now())).map(|r| r.0).unwrap_or_else(|p| p.into_inner().0),
                    None => shared.wake.wait(c).unwrap_or_else(|p| p.into_inner()),
                };
            }
            if c.quit {
                return;
            }
        }
        run_jobs(&shared);
        if shared.building.load(Ordering::SeqCst) {
            let built = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| build_step(&shared)));
            if built.is_err() {
                *lock(&shared.error) = Some("the renderer could not be made after an internal error".into());
                *lock(&shared.build) = None;
                shared.building.store(false, Ordering::SeqCst);
            }
            continue;
        }
        let ok = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| step(&shared)));
        if ok.is_err() {
            *lock(&shared.error) = Some("the renderer stopped after an internal error".into());
            let mut c = lock(&shared.ctl);
            c.running = false;
        }
    }
}

impl RenderControl {
    /// A control with a worker thread (threaded) or one that renders inside `pump` calls (single-threaded hosts);
    /// `threads` is the CPU worker count of renderers it makes (0 for every core).
    pub fn new(threaded: bool, threads: usize) -> Self {
        let shared = Arc::new(Shared {
            renderer: Mutex::new(None),
            engine: Mutex::new(None),
            present: AtomicBool::new(false),
            interrupt: AtomicBool::new(false),
            pending: AtomicUsize::new(0),
            ctl: Mutex::new(Ctl {
                running: false,
                converged: false,
                quit: false,
                target: 64,
                unit: 0.0,
                moving: false,
                scale: 1.0,
                move_scale: 0.0,
                settle_until: None,
                ladder: 0,
                ladder_floor: 0.0,
                budget: DEFAULT_BUDGET,
                adaptive: false,
            }),
            wake: Condvar::new(),
            frame: Mutex::new(None),
            serial: AtomicUsize::new(0),
            job: AtomicU64::new(0),
            error: Mutex::new(None),
            build: Mutex::new(None),
            building: AtomicBool::new(false),
            jobs: Mutex::new(VecDeque::new()),
            failed: Mutex::new(Failed::new()),
            note: Mutex::new(None),
            live: Mutex::new(None),
            region: Mutex::new(None),
            region_note: Mutex::new(None),
            ies: Mutex::new(Vec::new()),
            threads,
        });
        let worker = if threaded {
            let s = Arc::clone(&shared);
            std::thread::Builder::new().name("fsh-render".into()).spawn(move || worker(s)).ok()
        } else {
            None
        };
        let threaded = worker.is_some();
        Self { shared, worker, threaded }
    }

    /// Holds the worker off (cancelling its pass between tiles) and gives exclusive access to the renderer.
    pub fn hold(&self) -> Held<'_> {
        let s = &self.shared;
        s.pending.fetch_add(1, Ordering::SeqCst);
        s.interrupt.store(true, Ordering::SeqCst);
        let guard = lock(&s.renderer);
        Held { control: self, guard: Some(guard) }
    }

    /// True when a renderer exists (never waits for a pass).
    pub fn has_renderer(&self) -> bool {
        self.shared.present.load(Ordering::SeqCst)
    }

    /// True while a renderer is being made on the render thread.
    pub fn building(&self) -> bool {
        self.shared.building.load(Ordering::SeqCst)
    }

    /// True when a renderer exists or is being made.
    pub fn active(&self) -> bool {
        self.has_renderer() || self.building()
    }

    /// Asks the render thread to make a renderer for `build` and install it in place of the current one. Only the
    /// render thread creates renderers, so a GPU device is never opened on the calling thread.
    pub fn request(&self, mut build: Build) {
        {
            let mut b = lock(&self.shared.build);
            build.gen = b.as_ref().map(|o| o.gen + 1).unwrap_or(1);
            *b = Some(build);
            self.shared.building.store(true, Ordering::SeqCst);
        }
        let _c = lock(&self.shared.ctl);
        self.shared.wake.notify_all();
    }

    /// Updates the scene of a request still waiting for the render thread; false when there is none.
    pub fn update_request(&self, snapshot: Arc<RenderSnapshot>, env: Option<(String, Option<EnvImage>)>) -> bool {
        let mut b = lock(&self.shared.build);
        let Some(req) = b.as_mut() else { return false };
        req.snapshot = snapshot;
        if let Some((key, img)) = env {
            req.env_key = key;
            req.env = img;
        }
        req.gen += 1;
        true
    }

    /// Replaces the texture pixels of a request still waiting for the render thread.
    pub fn update_request_textures(&self, textures: Option<TextureSet>) {
        if let Some(req) = lock(&self.shared.build).as_mut() {
            req.textures = textures;
        }
    }

    /// Replaces the IES tables of a request still waiting for the render thread.
    pub fn update_request_ies(&self, tables: Vec<Arc<IesTable>>) {
        if let Some(req) = lock(&self.shared.build).as_mut() {
            req.ies = tables;
        }
    }

    /// The device of the request waiting for the render thread, if any.
    pub fn requested_device(&self) -> Option<String> {
        lock(&self.shared.build).as_ref().map(|b| b.device.clone())
    }

    /// Runs `job` on the render thread (or right here without one), with the session's failed-device list. The
    /// background passes wait meanwhile.
    pub fn on_render_thread(&self, job: impl FnOnce(&mut Failed) + Send + 'static) {
        if !self.threaded {
            job(&mut lock(&self.shared.failed));
            return;
        }
        lock(&self.shared.jobs).push_back(Box::new(job));
        let _c = lock(&self.shared.ctl);
        self.shared.wake.notify_all();
    }

    /// True when passes run on a worker thread.
    pub fn threaded(&self) -> bool {
        self.threaded
    }

    /// Runs `f` with the failed-device list on the calling thread; for hosts without a worker, whose calling thread
    /// is the render thread.
    pub fn with_failed<R>(&self, f: impl FnOnce(&mut Failed) -> R) -> R {
        f(&mut lock(&self.shared.failed))
    }

    /// A copy of the session's failed-device list.
    pub fn failed(&self) -> Failed {
        lock(&self.shared.failed).clone()
    }

    /// Why the renderer in use is not the device asked for, if it fell back.
    pub fn note(&self) -> Option<String> {
        lock(&self.shared.note).clone()
    }

    /// Starts (or resumes) adding passes up to `target` samples.
    pub fn start(&self, target: u32) {
        let mut c = lock(&self.shared.ctl);
        c.running = true;
        c.target = target.max(1);
        c.converged = false;
        *lock(&self.shared.error) = None;
        self.shared.wake.notify_all();
    }

    /// Changes the sample target without restarting.
    pub fn set_target(&self, target: u32) {
        let mut c = lock(&self.shared.ctl);
        if c.target != target.max(1) {
            c.target = target.max(1);
            c.converged = false;
            self.shared.wake.notify_all();
        }
    }

    /// Stops adding passes; the current pass is cut short between tiles.
    pub fn stop(&self) {
        let mut c = lock(&self.shared.ctl);
        c.running = false;
        self.shared.interrupt.store(true, Ordering::SeqCst);
        drop(c);
        let _g = lock(&self.shared.renderer);
        if self.shared.pending.load(Ordering::SeqCst) == 0 {
            self.shared.interrupt.store(false, Ordering::SeqCst);
        }
    }

    /// Runs one pass on the calling thread when there is no worker (single-threaded hosts); no-op otherwise.
    pub fn pump(&self) {
        if self.threaded {
            return;
        }
        if self.building() {
            build_step(&self.shared);
        }
        let go = {
            let c = lock(&self.shared.ctl);
            c.running && !c.converged
        };
        if go {
            step(&self.shared);
        }
    }

    /// Where the render stands; never waits for a pass (counters come from the last frame while one runs).
    pub fn status(&self) -> Status {
        let (running, converged, target, moving, scale, settling, budget, adaptive) = {
            let c = lock(&self.shared.ctl);
            let settling = c.settle_until.is_some_and(|t| t > Moment::now());
            (c.running, c.converged, c.target, c.moving, c.scale, settling, c.budget, c.adaptive)
        };
        let preparing = self.building();
        let job = self.job();
        let frame = self.frame();
        let live = if preparing { None } else { self.try_stats() };
        let has = frame.is_some() || live.is_some() || preparing || self.shared.pending.load(Ordering::SeqCst) > 0;
        let samples = live.map(|s| s.samples).or(frame.as_ref().map(|f| f.samples)).unwrap_or(0);
        let (width, height) =
            live.map(|s| (s.width, s.height)).or(frame.as_ref().map(|f| (f.image.width, f.image.height))).unwrap_or((0, 0));
        let state = if converged && (running || samples >= target) {
            RenderState::Converged
        } else if running {
            RenderState::Running
        } else if has {
            RenderState::Stopped
        } else {
            RenderState::Idle
        };
        Status { state, samples, target, width, height, live, moving, settling, scale, budget, adaptive, preparing, job }
    }

    /// The current render job: it moves whenever the film restarts from nothing (a new renderer, an edit or camera
    /// move that resets every pixel, a changed preview size). Statistics and frames always belong to this job.
    pub fn job(&self) -> u64 {
        self.shared.job.load(Ordering::SeqCst)
    }

    fn try_stats(&self) -> Option<Live> {
        let Ok(g) = self.shared.renderer.try_lock() else {
            return *lock(&self.shared.live);
        };
        g.as_deref().map(live_of)
    }

    /// The latest developed frame of the current job; `None` until the job has developed one (and while a new
    /// renderer is being made).
    pub fn frame(&self) -> Option<Frame> {
        if self.building() {
            return None;
        }
        let job = self.job();
        lock(&self.shared.frame).clone().filter(|f| f.job == job)
    }

    /// Forgets the kept frame (new document).
    pub fn clear_frame(&self) {
        *lock(&self.shared.frame) = None;
    }

    /// Enters or leaves the moving regime: 1-sample passes at a reduced resolution chosen from measured pass times
    /// while active; after it ends the moving resolution is kept for `SETTLE`, then the refining ladder climbs to
    /// full size. Whichever renderer is installed follows it. Returns the resolution scale in use.
    pub fn set_interaction(&self, active: bool) -> f32 {
        let mut c = lock(&self.shared.ctl);
        if active {
            c.moving = true;
            c.settle_until = None;
        } else if c.moving {
            c.moving = false;
            c.settle_until = Some(Moment::now() + SETTLE);
            c.ladder = 0;
            c.ladder_floor = c.move_scale;
        }
        c.converged = false;
        self.shared.wake.notify_all();
        c.scale
    }

    /// Sets the interaction time budget in seconds and whether refining uses adaptive sampling; `None` keeps a value.
    pub fn set_viewport(&self, budget: Option<f64>, adaptive: Option<bool>) {
        let mut c = lock(&self.shared.ctl);
        if let Some(b) = budget.filter(|b| b.is_finite()) {
            c.budget = b.clamp(0.005, 1.0);
        }
        if let Some(a) = adaptive {
            if a != c.adaptive {
                c.adaptive = a;
                c.converged = false;
            }
        }
        self.shared.wake.notify_all();
    }

    /// Limits progressive passes and convergence statistics to a rectangle (fractions of the image: x, y, width,
    /// height) on every renderer of this session, or lifts the limit with `None`; samples are kept. Returns why the
    /// renderer in use cannot do it, if it cannot.
    pub fn set_region(&self, rect: Option<[f32; 4]>) -> Option<String> {
        *lock(&self.shared.region) = rect;
        let mut held = self.hold();
        if let Some(g) = held.guard.as_mut() {
            apply_region(&self.shared, g);
        }
        held.redevelop();
        drop(held);
        let note = lock(&self.shared.region_note).clone();
        let mut c = lock(&self.shared.ctl);
        c.converged = false;
        self.shared.wake.notify_all();
        note
    }

    /// The session's render region and why the renderer in use does not apply it, if it does not.
    pub fn region(&self) -> (Option<[f32; 4]>, Option<String>) {
        (*lock(&self.shared.region), lock(&self.shared.region_note).clone())
    }

    /// Device id and backend of the installed renderer, if any (never waits for a pass).
    pub fn engine(&self) -> Option<(String, String)> {
        lock(&self.shared.engine).clone()
    }

    /// Last worker error, if any.
    pub fn error(&self) -> Option<String> {
        lock(&self.shared.error).clone()
    }

    /// Denoised development of the current samples with `options` (holds the worker off while it runs).
    pub fn denoised(&self, options: fsh_denoise::DenoiseOptions) -> Result<Option<(Image, u32)>> {
        let mut held = self.hold();
        let Some(r) = held.renderer() else { return Ok(None) };
        let samples = r.stats().samples;
        Ok(Some((r.develop(Some(options))?, samples)))
    }
}

/// The denoise options of the viewport: the document's viewport quality and strength.
pub(crate) fn viewport_denoise(settings: &fsh_scene::RenderSettings) -> fsh_denoise::DenoiseOptions {
    let d = &settings.denoising;
    fsh_denoise::DenoiseOptions { quality: fsh_render_cpu::quality_of(d.quality_viewport), strength: d.strength }
}

impl Drop for RenderControl {
    fn drop(&mut self) {
        {
            let mut c = lock(&self.shared.ctl);
            c.quit = true;
            self.shared.interrupt.store(true, Ordering::SeqCst);
            self.shared.wake.notify_all();
        }
        if let Some(w) = self.worker.take() {
            let _ = w.join();
        }
    }
}
