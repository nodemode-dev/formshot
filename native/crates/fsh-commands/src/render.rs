use crate::device::PreviewRenderer;
use crate::error::Result;
use fsh_render_cpu::Image;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::{Arc, Condvar, Mutex, MutexGuard};
use std::thread::JoinHandle;
use std::time::Instant;

const PASS_SECONDS: f64 = 0.35;
const MAX_PASS_SAMPLES: u32 = 16;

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
    pub scale: f32,
}

impl Status {
    /// `moving` while the camera moves, `refining` while passes are added, `settled` otherwise.
    pub fn regime(&self) -> &'static str {
        if self.moving {
            "moving"
        } else if self.state == RenderState::Running {
            "refining"
        } else {
            "settled"
        }
    }
}

/// A developed frame kept for render.frame and export.
#[derive(Clone)]
pub struct Frame {
    pub image: Arc<Image>,
    pub samples: u32,
    pub serial: u64,
}

struct Ctl {
    running: bool,
    converged: bool,
    quit: bool,
    target: u32,
    seconds_per_sample: f64,
    moving: bool,
    scale: f32,
}

/// Resolution asked of the renderer while the camera moves.
pub const MOVING_SCALE: f32 = 0.5;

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
    error: Mutex<Option<String>>,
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
    pub fn set(&mut self, mut r: Slot) {
        if let Some(g) = self.guard.as_mut() {
            let mut c = lock(&self.control.shared.ctl);
            let want = if c.moving { MOVING_SCALE } else { 1.0 };
            c.scale = r.as_deref_mut().map(|r| r.set_resolution_scale(want)).unwrap_or(1.0);
            drop(c);
            self.control.shared.present.store(r.is_some(), Ordering::SeqCst);
            *lock(&self.control.shared.engine) = r.as_deref().map(|r| (r.device().to_string(), r.backend().to_string()));
            **g = r;
        }
    }

    /// Marks the accumulation as restarted so the worker runs again (if started) and re-develops.
    pub fn restarted(&mut self) {
        let mut c = lock(&self.control.shared.ctl);
        c.converged = false;
    }

    /// Re-develops the current samples into the kept frame (display changes).
    pub fn redevelop(&mut self) {
        if let Some(r) = self.guard.as_ref().and_then(|g| g.as_deref()) {
            store_frame(&self.control.shared, r);
        }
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

fn store_frame(shared: &Shared, r: &dyn PreviewRenderer) {
    let image = r.develop(None);
    let serial = shared.serial.fetch_add(1, Ordering::SeqCst) as u64 + 1;
    *lock(&shared.frame) = Some(Frame { image: Arc::new(image), samples: r.stats().samples, serial });
}

fn pass_size(done: u32, target: u32, seconds_per_sample: f64, moving: bool) -> u32 {
    let left = target.saturating_sub(done).max(1);
    if done < 2 || moving {
        return 1;
    }
    let by_time = if seconds_per_sample > 0.0 { (PASS_SECONDS / seconds_per_sample).floor() as u32 } else { 1 };
    by_time.clamp(1, MAX_PASS_SAMPLES).min(left)
}

fn step(shared: &Shared) -> bool {
    let mut g = lock(&shared.renderer);
    let (target, sps, moving) = {
        let c = lock(&shared.ctl);
        if !c.running || c.converged {
            return false;
        }
        (c.target, c.seconds_per_sample, c.moving)
    };
    let Some(r) = g.as_deref_mut() else {
        drop(g);
        lock(&shared.ctl).converged = true;
        return false;
    };
    let done = r.stats().samples;
    if done >= target {
        store_frame(shared, r);
        drop(g);
        lock(&shared.ctl).converged = true;
        return false;
    }
    let n = pass_size(done, target, sps, moving);
    let t = Instant::now();
    let report = r.render_pass(n, &shared.interrupt);
    if report.complete && n > 0 {
        lock(&shared.ctl).seconds_per_sample = t.elapsed().as_secs_f64() / n as f64;
    }
    store_frame(shared, r);
    if r.stats().samples >= target {
        drop(g);
        lock(&shared.ctl).converged = true;
        return false;
    }
    true
}

fn worker(shared: Arc<Shared>) {
    loop {
        {
            let mut c = lock(&shared.ctl);
            while !c.quit && (!c.running || c.converged || shared.pending.load(Ordering::SeqCst) > 0) {
                c = shared.wake.wait(c).unwrap_or_else(|p| p.into_inner());
            }
            if c.quit {
                return;
            }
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
    /// A control with a worker thread (threaded) or one that renders inside `pump` calls (single-threaded hosts).
    pub fn new(threaded: bool) -> Self {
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
                seconds_per_sample: 0.0,
                moving: false,
                scale: 1.0,
            }),
            wake: Condvar::new(),
            frame: Mutex::new(None),
            serial: AtomicUsize::new(0),
            error: Mutex::new(None),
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
        let (running, converged, target, moving, scale) = {
            let c = lock(&self.shared.ctl);
            (c.running, c.converged, c.target, c.moving, c.scale)
        };
        let frame = lock(&self.shared.frame).clone();
        let live = self.try_stats();
        let has = frame.is_some() || live.is_some() || self.shared.pending.load(Ordering::SeqCst) > 0;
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
        Status { state, samples, target, width, height, live, moving, scale }
    }

    fn try_stats(&self) -> Option<Live> {
        let g = self.shared.renderer.try_lock().ok()?;
        let r = g.as_deref()?;
        let st = r.stats();
        Some(Live { samples: st.samples, width: r.width(), height: r.height(), rays: st.rays, seconds: st.seconds, passes: st.passes })
    }

    /// The latest developed frame.
    pub fn frame(&self) -> Option<Frame> {
        lock(&self.shared.frame).clone()
    }

    /// Forgets the kept frame (new document).
    pub fn clear_frame(&self) {
        *lock(&self.shared.frame) = None;
    }

    /// Enters or leaves the moving regime: 1-sample passes at the renderer's reduced resolution while active, the
    /// full resolution and normal pass sizes after. Returns the resolution scale now in use.
    pub fn set_interaction(&self, active: bool) -> f32 {
        let want = if active { MOVING_SCALE } else { 1.0 };
        let mut held = self.hold();
        let before = lock(&self.shared.ctl).scale;
        let scale = held.renderer().map(|r| r.set_resolution_scale(want)).unwrap_or(1.0);
        {
            let mut c = lock(&self.shared.ctl);
            c.moving = active;
            c.scale = scale;
        }
        if scale != before {
            held.restarted();
        }
        scale
    }

    /// Device id and backend of the installed renderer, if any (never waits for a pass).
    pub fn engine(&self) -> Option<(String, String)> {
        lock(&self.shared.engine).clone()
    }

    /// Last worker error, if any.
    pub fn error(&self) -> Option<String> {
        lock(&self.shared.error).clone()
    }

    /// Denoised development of the current samples (holds the worker off while it runs).
    pub fn denoised(&self) -> Result<Option<(Image, u32)>> {
        let mut held = self.hold();
        Ok(held.renderer().map(|r| (r.develop(Some(1.0)), r.stats().samples)))
    }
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
