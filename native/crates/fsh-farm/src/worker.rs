//! The worker (contract D): accepts dispatchers, fetches bundles it lacks, and renders jobs through a
//! `JobRunner` the caller supplies (fsh-cli supplies one over the engine, so this crate needs no engine).

use crate::bundle::Cache;
use crate::msg::{JobSpec, Message};
use crate::token::Token;
use crate::wire::{Arrived, Connection, Incoming, Outgoing, Receiver, Sender};
use crate::{FarmError, Result, PROTOCOL};
use std::collections::{HashMap, HashSet, VecDeque};
use std::net::{Shutdown, TcpListener, TcpStream};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicU64, AtomicUsize, Ordering};
use std::sync::{Arc, Condvar, Mutex, MutexGuard};
use std::thread::{Scope, ScopedJoinHandle};
use std::time::{Duration, Instant};

#[derive(Clone, Debug)]
pub struct WorkerOptions {
    /// Address to listen on; 127.0.0.1 unless the person gave another.
    pub bind: String,
    pub port: u16,
    /// Shown to dispatchers; the host name when empty.
    pub name: String,
    /// Jobs rendered at once (each with its own engine session).
    pub slots: u32,
    /// CPU threads per job, 0 for every core.
    pub threads: u32,
    /// "cpu", "gpu" or "auto"; a job's own device wins.
    pub device: String,
    pub cache: Cache,
    /// Folder for payloads as they arrive and pictures as they are written.
    pub spool: PathBuf,
    /// Exit after the first dispatcher leaves.
    pub once: bool,
}

/// What a finished job made.
#[derive(Clone, Debug, PartialEq)]
pub struct Rendered {
    pub width: u32,
    pub height: u32,
    pub seconds: f64,
}

/// One job as the worker hands it to its runner.
#[derive(Clone, Copy, Debug)]
pub struct Job<'a> {
    /// The project unpacked in the cache.
    pub project: &'a Path,
    pub spec: &'a JobSpec,
    /// The spec's device, else the worker's.
    pub device: &'a str,
    /// CPU threads, 0 for every core.
    pub threads: u32,
    /// Where the picture goes; its extension is the spec's format.
    pub out: &'a Path,
}

/// Renders one job. Implemented by fsh-cli over an engine session per call.
pub trait JobRunner: Send + Sync {
    /// CPU cores and device names, for `hello`.
    fn describe(&self) -> (u32, Vec<String>);

    /// Opens the project, applies the spec's selectors and settings as the local command line does, and writes the
    /// picture. Calls `progress` with 0 to 1 and stops early, answering `FarmError::Cancelled`, once `cancel` is set.
    fn run(&self, job: &Job<'_>, progress: &mut dyn FnMut(f32), cancel: &AtomicBool) -> Result<Rendered>;
}

/// Listens and serves dispatchers until `stop` is set (or the first dispatcher leaves with `once`).
pub fn serve(options: &WorkerOptions, token: &Token, runner: Arc<dyn JobRunner>, stop: &AtomicBool) -> Result<()> {
    let listener = TcpListener::bind((options.bind.as_str(), options.port)).map_err(|e| {
        FarmError::Io(std::io::Error::new(e.kind(), format!("cannot listen on {}:{}: {e}", options.bind, options.port)))
    })?;
    listener.set_nonblocking(true)?;
    std::fs::create_dir_all(&options.spool)?;
    let (cores, devices) = runner.describe();
    let name = if options.name.trim().is_empty() { host_name() } else { options.name.trim().to_string() };
    let hub = Hub {
        options,
        runner,
        name,
        cores,
        devices,
        slots: options.slots.max(1),
        used: Mutex::new(Slots::default()),
        freed: Condvar::new(),
        unpacking: Mutex::new(()),
        links: Mutex::new(Vec::new()),
        next_link: AtomicU64::new(1),
        open: AtomicUsize::new(0),
        quit: AtomicBool::new(false),
        stop,
    };
    let shown = listener.local_addr().map(|a| a.to_string()).unwrap_or_else(|_| format!("{}:{}", options.bind, options.port));
    say(&format!(
        "{} listening on {shown}, {} job(s) at once, {} cores, devices {}, cache {}",
        hub.name,
        hub.slots,
        hub.cores,
        hub.devices.join(" "),
        options.cache.root.display()
    ));
    std::thread::scope(|s| {
        let listener = listener;
        let mut crowded: Option<Instant> = None;
        while !hub.stop.load(Ordering::SeqCst) && !hub.quit.load(Ordering::SeqCst) {
            match listener.accept() {
                Ok((stream, _)) => {
                    if hub.open.load(Ordering::SeqCst) >= MAX_CONNECTIONS {
                        if crowded.is_none_or(|t: Instant| t.elapsed() >= CROWD_NOTE) {
                            let from = stream.peer_addr().map(|a| a.to_string()).unwrap_or_default();
                            say(&format!("{MAX_CONNECTIONS} connections are open, so one from {from} was closed at once (said at most every 10 s)"));
                            crowded = Some(Instant::now());
                        }
                        let _ = stream.shutdown(Shutdown::Both);
                        continue;
                    }
                    hub.open.fetch_add(1, Ordering::SeqCst);
                    let hub = &hub;
                    s.spawn(move || {
                        hub.connection(stream, token, s);
                        hub.open.fetch_sub(1, Ordering::SeqCst);
                    });
                }
                Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => std::thread::sleep(POLL),
                Err(e) => {
                    say(&format!("a connection could not be accepted: {e}"));
                    std::thread::sleep(POLL);
                }
            }
        }
        drop(listener);
        hub.close_all();
    });
    say("stopped");
    Ok(())
}

const POLL: Duration = Duration::from_millis(100);
const BEAT: Duration = Duration::from_secs(1);
const MAX_CONNECTIONS: usize = 32;
const CROWD_NOTE: Duration = Duration::from_secs(10);
const GRACE: Duration = Duration::from_secs(10);
const MESSAGE_MAX: usize = 2000;

fn say(m: &str) {
    eprintln!("worker: {m}");
}

fn lock<T>(m: &Mutex<T>) -> MutexGuard<'_, T> {
    m.lock().unwrap_or_else(|p| p.into_inner())
}

fn host_name() -> String {
    let env = ["HOSTNAME", "COMPUTERNAME"].iter().find_map(|k| std::env::var(k).ok().filter(|v| !v.trim().is_empty()));
    env.or_else(|| std::fs::read_to_string("/etc/hostname").ok().map(|s| s.trim().to_string()).filter(|s| !s.is_empty()))
        .unwrap_or_else(|| "worker".into())
}

fn clip(m: &str) -> String {
    if m.len() <= MESSAGE_MAX {
        return m.to_string();
    }
    let mut end = MESSAGE_MAX;
    while !m.is_char_boundary(end) {
        end -= 1;
    }
    format!("{}...", &m[..end])
}

/// Whether another worker might render a job this one failed: not for the job's own faults, a render error or a cancel.
fn retryable(e: &FarmError) -> bool {
    match e {
        FarmError::Render { code, .. } => code == PANIC,
        FarmError::Invalid(_) | FarmError::Cancelled => false,
        _ => true,
    }
}

const PANIC: &str = "worker_panic";

struct Hub<'a> {
    options: &'a WorkerOptions,
    runner: Arc<dyn JobRunner>,
    name: String,
    cores: u32,
    devices: Vec<String>,
    slots: u32,
    used: Mutex<Slots>,
    freed: Condvar,
    unpacking: Mutex<()>,
    links: Mutex<Vec<Arc<Link>>>,
    next_link: AtomicU64,
    open: AtomicUsize,
    quit: AtomicBool,
    stop: &'a AtomicBool,
}

/// One dispatcher's connection.
struct Link {
    id: u64,
    peer: String,
    raw: TcpStream,
    sender: Mutex<Sender>,
    jobs: Mutex<HashMap<u64, Arc<Running>>>,
    waiting: Mutex<HashMap<String, Vec<(u64, JobSpec)>>>,
    bundles: Mutex<HashSet<String>>,
    closed: AtomicBool,
    stopping: AtomicBool,
}

#[derive(Default)]
struct Slots {
    used: u32,
    next: u64,
    queue: VecDeque<u64>,
}

struct Running {
    bundle: String,
    ticket: u64,
    started: Instant,
    progress: AtomicU32,
    cancel: AtomicBool,
}

impl Link {
    fn send(&self, message: &Message) -> bool {
        let mut sender = lock(&self.sender);
        self.send_locked(&mut sender, message, Outgoing::None)
    }

    fn send_locked(&self, sender: &mut Sender, message: &Message, payload: Outgoing<'_>) -> bool {
        if self.closed.load(Ordering::SeqCst) {
            return false;
        }
        match sender.send(message, payload) {
            Ok(()) => true,
            Err(e) => {
                say(&format!("{}: sending {} failed: {e}", self.peer, message.kind()));
                self.close();
                false
            }
        }
    }

    fn close(&self) {
        self.closed.store(true, Ordering::SeqCst);
        for r in lock(&self.jobs).values() {
            r.cancel.store(true, Ordering::SeqCst);
        }
        let _ = self.raw.shutdown(Shutdown::Both);
    }

    fn busy(&self) -> usize {
        lock(&self.jobs).len() + lock(&self.waiting).values().map(Vec::len).sum::<usize>()
    }

    fn knows(&self, job: u64) -> bool {
        lock(&self.jobs).contains_key(&job) || lock(&self.waiting).values().flatten().any(|(j, _)| *j == job)
    }
}

impl<'a> Hub<'a> {
    fn hello(&self) -> Message {
        let busy = lock(&self.links).iter().map(|l| l.busy()).sum::<usize>();
        Message::Hello {
            name: self.name.clone(),
            version: env!("CARGO_PKG_VERSION").into(),
            protocol: PROTOCOL,
            cores: self.cores,
            slots: self.slots,
            devices: self.devices.clone(),
            busy: busy as u32,
        }
    }

    fn connection<'s>(&'s self, stream: TcpStream, token: &'s Token, s: &'s Scope<'s, '_>) {
        let _ = stream.set_nonblocking(false);
        let peer = stream.peer_addr().map(|a| a.to_string()).unwrap_or_else(|_| "a dispatcher".into());
        let raw = match stream.try_clone() {
            Ok(r) => r,
            Err(e) => return say(&format!("{peer}: {e}")),
        };
        let conn = match Connection::accept(stream, token) {
            Ok(c) => c,
            Err(e) => return say(&format!("refused {peer}: {e}")),
        };
        let (sender, receiver) = match conn.split(&self.options.spool) {
            Ok(pair) => pair,
            Err(e) => return say(&format!("{peer}: {e}")),
        };
        let link = Arc::new(Link {
            id: self.next_link.fetch_add(1, Ordering::SeqCst),
            peer,
            raw,
            sender: Mutex::new(sender),
            jobs: Mutex::new(HashMap::new()),
            waiting: Mutex::new(HashMap::new()),
            bundles: Mutex::new(HashSet::new()),
            closed: AtomicBool::new(false),
            stopping: AtomicBool::new(false),
        });
        if self.quit.load(Ordering::SeqCst) {
            link.send(&Message::Bye { reason: Some("the worker is stopping".into()) });
            link.close();
            return;
        }
        lock(&self.links).push(Arc::clone(&link));
        let mut handles = Vec::new();
        let greeted = self.converse(&link, receiver, s, &mut handles);
        link.close();
        for h in handles {
            let _ = h.join();
        }
        lock(&link.waiting).clear();
        lock(&self.links).retain(|l| l.id != link.id);
        if greeted {
            say(&format!("{} left", link.peer));
            if self.options.once {
                self.quit.store(true, Ordering::SeqCst);
            }
        }
    }

    /// The conversation with one dispatcher; true once both sides said hello.
    fn converse<'s>(&'s self, link: &Arc<Link>, mut receiver: Receiver, s: &'s Scope<'s, '_>, handles: &mut Vec<ScopedJoinHandle<'s, ()>>) -> bool {
        if !link.send(&self.hello()) {
            return false;
        }
        let first = match receiver.recv() {
            Ok(i) => i,
            Err(e) => {
                say(&format!("{}: no hello: {e}", link.peer));
                return false;
            }
        };
        discard(first.payload);
        match first.message {
            Message::Hello { protocol, name, .. } if protocol == PROTOCOL => {
                say(&format!("a dispatcher named {} connected from {}", clip(&name), link.peer));
            }
            Message::Hello { protocol, .. } => {
                link.send(&Message::Bye { reason: Some(format!("this worker speaks farm protocol {PROTOCOL}, the dispatcher {protocol}")) });
                say(&format!("{}: refused, farm protocol {protocol}", link.peer));
                return false;
            }
            other => {
                link.send(&Message::Bye { reason: Some(format!("the first message must be hello, not {}", other.kind())) });
                return false;
            }
        }
        let beat = Arc::clone(link);
        s.spawn(move || heartbeat(&beat));
        loop {
            let incoming = match receiver.recv() {
                Ok(i) => i,
                Err(e) => {
                    if !link.closed.load(Ordering::SeqCst) {
                        say(&format!("{}: connection ended: {e}", link.peer));
                    }
                    break;
                }
            };
            handles.retain(|h| !h.is_finished());
            if !self.handle(link, incoming, s, handles) {
                break;
            }
        }
        true
    }

    /// One message from the dispatcher; false ends the conversation.
    fn handle<'s>(&'s self, link: &Arc<Link>, incoming: Incoming, s: &'s Scope<'s, '_>, handles: &mut Vec<ScopedJoinHandle<'s, ()>>) -> bool {
        match incoming.message {
            Message::Render { job, bundle, spec } => {
                discard(incoming.payload);
                if link.knows(job) {
                    return link.send(&failed(job, "the dispatcher sent this job id twice", "duplicate_job", false));
                }
                if link.stopping.load(Ordering::SeqCst) || self.quit.load(Ordering::SeqCst) {
                    return link.send(&failed(job, "the worker is stopping", "worker_stopped", true));
                }
                if let Some(project) = self.options.cache.project(&bundle) {
                    lock(&link.bundles).insert(bundle.clone());
                    if !link.send(&Message::BundleHave { hash: bundle.clone() }) {
                        return false;
                    }
                    self.start(link, (job, spec), (bundle, project), s, handles);
                    return true;
                }
                let first = {
                    let mut waiting = lock(&link.waiting);
                    let list = waiting.entry(bundle.clone()).or_default();
                    list.push((job, spec));
                    list.len() == 1
                };
                !first || link.send(&Message::BundleNeed { hash: bundle })
            }
            Message::Bundle { hash, .. } => {
                let Some(arrived) = incoming.payload else {
                    link.send(&Message::Bye { reason: Some("a bundle came without its bytes".into()) });
                    return false;
                };
                let unpacked = {
                    let _one = lock(&self.unpacking);
                    match self.options.cache.project(&hash) {
                        Some(p) => Ok(p),
                        None => self.options.cache.unpack(&hash, &arrived.path),
                    }
                };
                let _ = std::fs::remove_file(&arrived.path);
                let jobs = lock(&link.waiting).remove(&hash).unwrap_or_default();
                match unpacked {
                    Ok(project) => {
                        lock(&link.bundles).insert(hash.clone());
                        say(&format!("{}: bundle {} ready ({} bytes)", link.peer, &hash[..12.min(hash.len())], arrived.len));
                        if !link.send(&Message::BundleHave { hash: hash.clone() }) {
                            return false;
                        }
                        for job in jobs {
                            self.start(link, job, (hash.clone(), project.clone()), s, handles);
                        }
                        self.trim();
                        true
                    }
                    Err(e) => {
                        say(&format!("{}: bundle {} refused: {e}", link.peer, &hash[..12.min(hash.len())]));
                        jobs.into_iter().all(|(job, _)| link.send(&failed(job, &e.to_string(), e.code(), true)))
                    }
                }
            }
            Message::Cancel { job } => {
                if let Some(r) = lock(&link.jobs).get(&job) {
                    r.cancel.store(true, Ordering::SeqCst);
                    return true;
                }
                let mut gone = false;
                for list in lock(&link.waiting).values_mut() {
                    let before = list.len();
                    list.retain(|(j, _)| *j != job);
                    gone |= list.len() != before;
                }
                !gone || link.send(&failed(job, "cancelled", "cancelled", false))
            }
            Message::Bye { reason } => {
                discard(incoming.payload);
                if let Some(r) = reason {
                    say(&format!("{} said bye: {}", link.peer, clip(&r)));
                }
                false
            }
            other => {
                let kind = other.kind();
                discard(incoming.payload);
                say(&format!("{}: unexpected {kind}, closing", link.peer));
                link.send(&Message::Bye { reason: Some(format!("a worker does not take {kind}")) });
                false
            }
        }
    }

    fn start<'s>(
        &'s self,
        link: &Arc<Link>,
        (job, spec): (u64, JobSpec),
        (bundle, project): (String, PathBuf),
        s: &'s Scope<'s, '_>,
        handles: &mut Vec<ScopedJoinHandle<'s, ()>>,
    ) {
        let run = Arc::new(Running {
            bundle,
            ticket: self.ticket(),
            started: Instant::now(),
            progress: AtomicU32::new(0),
            cancel: AtomicBool::new(false),
        });
        lock(&link.jobs).insert(job, Arc::clone(&run));
        let link = Arc::clone(link);
        handles.push(s.spawn(move || self.render(&link, job, &spec, &project, &run)));
    }

    fn render(&self, link: &Link, job: u64, spec: &JobSpec, project: &Path, run: &Running) {
        let dir = self.options.spool.join(format!("job-{}-{job}", link.id));
        let outcome = if self.acquire(run.ticket, &run.cancel) {
            let r = self.render_in(&dir, spec, project, run);
            self.release();
            r
        } else {
            Err(FarmError::Cancelled)
        };
        let mut sender = lock(&link.sender);
        lock(&link.jobs).remove(&job);
        let cancelled = run.cancel.load(Ordering::SeqCst) || matches!(outcome, Err(FarmError::Cancelled));
        let stopping = link.stopping.load(Ordering::SeqCst);
        let label = format!("{}: job {job} \"{}\"", link.peer, clip(&spec.name));
        match outcome {
            Ok((r, out)) if !cancelled => {
                let message = Message::Result { job, format: spec.format, width: r.width, height: r.height, seconds: r.seconds };
                if link.send_locked(&mut sender, &message, Outgoing::File(&out)) {
                    say(&format!("{label} done, {}x{} in {:.2} s", r.width, r.height, r.seconds));
                }
            }
            _ if cancelled && stopping => {
                link.send_locked(&mut sender, &failed(job, "the worker stopped", "worker_stopped", true), Outgoing::None);
            }
            _ if cancelled => {
                if link.send_locked(&mut sender, &failed(job, "cancelled", "cancelled", false), Outgoing::None) {
                    say(&format!("{label} cancelled"));
                } else {
                    say(&format!("{label} stopped: the dispatcher left"));
                }
            }
            Err(e) => {
                say(&format!("{label} failed: {e}"));
                link.send_locked(&mut sender, &failed(job, &e.to_string(), e.code(), retryable(&e)), Outgoing::None);
            }
            Ok(_) => {}
        }
        drop(sender);
        let _ = std::fs::remove_dir_all(&dir);
    }

    fn render_in(&self, dir: &Path, spec: &JobSpec, project: &Path, run: &Running) -> Result<(Rendered, PathBuf)> {
        let _ = std::fs::remove_dir_all(dir);
        std::fs::create_dir_all(dir)?;
        let out = dir.join(format!("{}.{}", spec.name, spec.format.extension()));
        let device = spec.device.clone().unwrap_or_else(|| self.options.device.clone());
        let task = Job { project, spec, device: &device, threads: self.options.threads, out: &out };
        let mut progress = |p: f32| {
            if p.is_finite() {
                run.progress.store(p.clamp(0.0, 1.0).to_bits(), Ordering::SeqCst);
            }
        };
        let runner = Arc::clone(&self.runner);
        let r = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| runner.run(&task, &mut progress, &run.cancel)))
            .unwrap_or_else(|_| Err(FarmError::Render { code: PANIC.into(), message: "the render stopped unexpectedly on this worker".into() }))?;
        if !out.is_file() {
            return Err(FarmError::Render { code: "no_output".into(), message: "the render wrote no picture".into() });
        }
        Ok((r, out))
    }

    /// Waits for a free slot, first come first served across every dispatcher; false when cancelled meanwhile.
    fn ticket(&self) -> u64 {
        let mut slots = lock(&self.used);
        let ticket = slots.next;
        slots.next += 1;
        slots.queue.push_back(ticket);
        ticket
    }

    fn acquire(&self, ticket: u64, cancel: &AtomicBool) -> bool {
        let mut slots = lock(&self.used);
        while slots.used >= self.slots || slots.queue.front() != Some(&ticket) {
            if cancel.load(Ordering::SeqCst) {
                slots.queue.retain(|t| *t != ticket);
                self.freed.notify_all();
                return false;
            }
            slots = self.freed.wait_timeout(slots, POLL).map(|(g, _)| g).unwrap_or_else(|p| p.into_inner().0);
        }
        slots.queue.pop_front();
        slots.used += 1;
        self.freed.notify_all();
        true
    }

    fn release(&self) {
        let mut slots = lock(&self.used);
        slots.used = slots.used.saturating_sub(1);
        self.freed.notify_all();
    }

    fn trim(&self) {
        let mut keep: HashSet<String> = HashSet::new();
        for l in lock(&self.links).iter() {
            keep.extend(lock(&l.bundles).iter().cloned());
            keep.extend(lock(&l.jobs).values().map(|r| r.bundle.clone()));
        }
        let keep: Vec<&str> = keep.iter().map(String::as_str).collect();
        if let Err(e) = self.options.cache.trim(&keep) {
            say(&format!("the cache could not be trimmed: {e}"));
        }
    }

    /// Cancels every job (dispatchers are told to send them elsewhere), waits for them, says bye and closes.
    fn close_all(&self) {
        self.quit.store(true, Ordering::SeqCst);
        let links: Vec<Arc<Link>> = lock(&self.links).clone();
        for l in &links {
            l.stopping.store(true, Ordering::SeqCst);
            for r in lock(&l.jobs).values() {
                r.cancel.store(true, Ordering::SeqCst);
            }
            let waiting: Vec<u64> = lock(&l.waiting).drain().flat_map(|(_, v)| v.into_iter().map(|(j, _)| j)).collect();
            for job in waiting {
                l.send(&failed(job, "the worker stopped", "worker_stopped", true));
            }
        }
        let until = Instant::now() + GRACE;
        while Instant::now() < until && links.iter().any(|l| !lock(&l.jobs).is_empty()) {
            std::thread::sleep(POLL);
        }
        for l in &links {
            l.send(&Message::Bye { reason: Some("the worker is stopping".into()) });
            l.close();
        }
    }
}

fn failed(job: u64, message: &str, code: &str, retry: bool) -> Message {
    Message::Failed { job, message: clip(message), code: code.into(), retry }
}

/// Removes a payload nobody asked for.
fn discard(payload: Option<Arrived>) {
    if let Some(a) = payload {
        let _ = std::fs::remove_file(&a.path);
    }
}

/// `working` for every job of the link, once a second, until it closes.
fn heartbeat(link: &Link) {
    let mut next = Instant::now() + BEAT;
    while !link.closed.load(Ordering::SeqCst) {
        let now = Instant::now();
        if now < next {
            std::thread::sleep(POLL.min(next - now));
            continue;
        }
        next += BEAT;
        let mut sender = lock(&link.sender);
        let jobs: Vec<(u64, f32, f64)> = lock(&link.jobs)
            .iter()
            .map(|(id, r)| (*id, f32::from_bits(r.progress.load(Ordering::SeqCst)), r.started.elapsed().as_secs_f64()))
            .collect();
        for (job, progress, elapsed) in jobs {
            if !link.send_locked(&mut sender, &Message::Working { job, progress, elapsed }, Outgoing::None) {
                return;
            }
        }
    }
}
