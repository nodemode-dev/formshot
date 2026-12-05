use super::{output, BatchState, BatchStatus, JobState, JobStatus, Submit, WorkerInfo, WorkerState};
use crate::bundle::Bundle;
use crate::msg::{JobSpec, Message};
use crate::token::Token;
use crate::wire::{Connection, Incoming, Outgoing, Receiver, Sender};
use crate::{FarmError, Result, PROTOCOL};
use std::collections::HashSet;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Condvar, Mutex, MutexGuard};
use std::time::{Duration, Instant};

/// Tries a job gets before a dropping worker fails it.
pub const MAX_ATTEMPTS: u32 = 3;
const CONNECT_TIMEOUT: Duration = Duration::from_secs(5);
const HELLO_TIMEOUT: Duration = Duration::from_secs(10);
/// A worker with jobs that says nothing this long (no `working`, no result) is taken as gone.
const SILENCE: Duration = Duration::from_secs(30);
const BACKOFF_MAX: u64 = 30;
const TICK: Duration = Duration::from_millis(500);

pub(super) struct Shared {
    st: Mutex<St>,
    wake: Condvar,
    home: PathBuf,
    keep: bool,
    spool: PathBuf,
}

#[derive(Default)]
struct St {
    workers: Vec<W>,
    batches: Vec<B>,
    next_worker: u64,
    next_job: u64,
    next_batch: u64,
    stop: bool,
}

struct W {
    wid: u64,
    info: WorkerInfo,
    gen: u64,
    live: bool,
    tx: Option<Arc<Mutex<Sender>>>,
    active: Vec<u64>,
    sent: HashSet<String>,
    bundles_in_flight: u32,
    heard: Instant,
}

struct B {
    id: u64,
    label: String,
    folder: PathBuf,
    bundle: Bundle,
    jobs: Vec<J>,
    cancelled: bool,
}

struct J {
    status: JobStatus,
    spec: JobSpec,
}

fn terminal(s: JobState) -> bool {
    matches!(s, JobState::Done | JobState::Failed | JobState::Cancelled)
}

impl B {
    fn status(&self) -> BatchStatus {
        let state = if self.cancelled {
            BatchState::Cancelled
        } else if self.jobs.iter().any(|j| !terminal(j.status.state)) {
            BatchState::Running
        } else if self.jobs.iter().any(|j| j.status.state == JobState::Failed) {
            BatchState::Failed
        } else {
            BatchState::Done
        };
        BatchStatus { id: self.id, label: self.label.clone(), state, folder: self.folder.clone(), jobs: self.jobs.iter().map(|j| j.status.clone()).collect() }
    }
}

impl W {
    fn slots(&self) -> usize {
        (if self.info.slots > 0 { self.info.slots } else { self.info.cores }).max(1) as usize
    }

    fn snapshot(&self) -> WorkerInfo {
        let mut i = self.info.clone();
        i.jobs = self.active.clone();
        i
    }

    fn settle(&mut self) {
        if self.live {
            self.info.state = if self.active.len() >= self.slots() { WorkerState::Busy } else { WorkerState::Ready };
        }
    }
}

impl St {
    fn worker(&mut self, wid: u64) -> Option<&mut W> {
        self.workers.iter_mut().find(|w| w.wid == wid)
    }

    fn job(&mut self, id: u64) -> Option<(&mut B, usize)> {
        self.batches.iter_mut().find_map(|b| b.jobs.iter().position(|j| j.status.id == id).map(move |k| (b, k)))
    }

    fn next_queued(&mut self) -> Option<(usize, usize)> {
        self.batches.iter().enumerate().find_map(|(bi, b)| b.jobs.iter().position(|j| j.status.state == JobState::Queued).map(|k| (bi, k)))
    }

    /// A job taken back from its worker: queued again while it has tries left (`count` false gives the try back),
    /// failed after that; a cancelled or finished job stays as it is.
    fn requeue(&mut self, id: u64, why: &str, count: bool) {
        if let Some((b, k)) = self.job(id) {
            let j = &mut b.jobs[k].status;
            if terminal(j.state) {
                return;
            }
            if !count {
                j.attempts = j.attempts.saturating_sub(1);
            }
            if j.attempts >= MAX_ATTEMPTS {
                j.state = JobState::Failed;
                j.error = Some(format!("{why} (tried {} times)", j.attempts));
            } else {
                j.state = JobState::Queued;
                j.error = Some(why.to_string());
            }
            j.worker = None;
            j.progress = 0.0;
        }
    }

    /// Ends one connection of a worker: its jobs go back to the queue and its threads stop at their next step.
    fn drop_connection(&mut self, wid: u64, gen: u64, why: &str) {
        let Some(w) = self.worker(wid) else { return };
        if w.gen != gen || !w.live {
            return;
        }
        w.live = false;
        w.info.state = WorkerState::Connecting;
        w.info.error = Some(why.to_string());
        w.bundles_in_flight = 0;
        if let Some(tx) = w.tx.take() {
            if let Ok(t) = tx.try_lock() {
                t.shutdown();
            }
        }
        let active = std::mem::take(&mut w.active);
        for id in active {
            self.requeue(id, why, true);
        }
    }
}

impl Shared {
    pub(super) fn new(home: PathBuf, keep: bool) -> Arc<Shared> {
        static N: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
        let n = N.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
        let spool = std::env::temp_dir().join(format!("formshot-farm-{}-{n}", std::process::id()));
        let shared = Arc::new(Shared { st: Mutex::new(St { next_job: 1, next_batch: 1, ..St::default() }), wake: Condvar::new(), home, keep, spool });
        if keep {
            for a in load_kept(&shared.home) {
                let _ = shared.add_worker(&a, false);
            }
        }
        shared
    }

    fn lock(&self) -> MutexGuard<'_, St> {
        self.st.lock().unwrap_or_else(|e| e.into_inner())
    }

    pub(super) fn workers(&self) -> Vec<WorkerInfo> {
        self.lock().workers.iter().map(W::snapshot).collect()
    }

    pub(super) fn add_worker(self: &Arc<Self>, address: &str, save: bool) -> Result<WorkerInfo> {
        let address = super::parse_address(address)?;
        let mut st = self.lock();
        if let Some(w) = st.workers.iter().find(|w| w.info.address == address) {
            return Ok(w.snapshot());
        }
        st.next_worker += 1;
        let wid = st.next_worker;
        let info = WorkerInfo {
            address: address.clone(),
            name: String::new(),
            version: String::new(),
            state: WorkerState::Connecting,
            cores: 0,
            slots: 0,
            devices: Vec::new(),
            jobs: Vec::new(),
            error: None,
        };
        st.workers.push(W { wid, info: info.clone(), gen: 0, live: false, tx: None, active: Vec::new(), sent: HashSet::new(), bundles_in_flight: 0, heard: Instant::now() });
        if save {
            self.save(&st)?;
        }
        drop(st);
        let me = Arc::clone(self);
        std::thread::Builder::new().name(format!("farm worker {address}")).spawn(move || worker_loop(me, wid, address))?;
        Ok(info)
    }

    pub(super) fn remove_worker(&self, address: &str) -> Result<bool> {
        let address = super::parse_address(address)?;
        let mut st = self.lock();
        let Some(i) = st.workers.iter().position(|w| w.info.address == address) else { return Ok(false) };
        let w = st.workers.remove(i);
        for id in &w.active {
            st.requeue(*id, "its worker was removed", false);
        }
        if let Some(tx) = &w.tx {
            if let Ok(mut t) = tx.try_lock() {
                let _ = t.send(&Message::Bye { reason: Some("removed from the farm".into()) }, Outgoing::None);
                t.shutdown();
            }
        }
        if self.keep {
            self.save(&st)?;
        }
        self.wake.notify_all();
        Ok(true)
    }

    fn save(&self, st: &St) -> Result<()> {
        if !self.keep {
            return Ok(());
        }
        let list: Vec<&str> = st.workers.iter().map(|w| w.info.address.as_str()).collect();
        let dir = crate::token::folder(&self.home);
        make_private_dir(&dir)?;
        let tmp = dir.join("workers.json.part");
        std::fs::write(&tmp, serde_json::to_vec_pretty(&serde_json::json!({"workers": list})).unwrap_or_default())?;
        std::fs::rename(&tmp, dir.join("workers.json"))?;
        Ok(())
    }

    pub(super) fn submit(&self, submit: Submit) -> Result<u64> {
        if submit.jobs.is_empty() {
            return Err(FarmError::Invalid("a batch needs at least one job".into()));
        }
        let mut seen = HashSet::new();
        for j in &submit.jobs {
            if j.name.is_empty() || j.name.contains(['/', '\\']) || j.name == "." || j.name == ".." {
                return Err(FarmError::Invalid(format!("\"{}\" is not a file name without a folder", j.name)));
            }
            if !seen.insert(j.name.as_str()) {
                return Err(FarmError::Invalid(format!("two jobs of the batch are both named \"{}\"", j.name)));
            }
        }
        if !submit.bundle.path.is_file() {
            return Err(FarmError::Bundle(format!("the bundle {} is not there", submit.bundle.path.display())));
        }
        std::fs::create_dir_all(&submit.folder)?;
        let folder = std::path::absolute(&submit.folder)?;
        let mut st = self.lock();
        let id = st.next_batch;
        st.next_batch += 1;
        let mut jobs = Vec::new();
        for spec in submit.jobs {
            if submit.skip_existing && output::target(&folder, &spec.name, spec.format).exists() {
                continue;
            }
            let jid = st.next_job;
            st.next_job += 1;
            let status = JobStatus { id: jid, name: spec.name.clone(), state: JobState::Queued, worker: None, progress: 0.0, attempts: 0, file: None, error: None, seconds: None };
            jobs.push(J { status, spec });
        }
        st.batches.push(B { id, label: submit.label, folder, bundle: submit.bundle, jobs, cancelled: false });
        self.wake.notify_all();
        Ok(id)
    }

    pub(super) fn batches(&self) -> Vec<BatchStatus> {
        self.lock().batches.iter().map(B::status).collect()
    }

    pub(super) fn batch(&self, id: u64) -> Option<BatchStatus> {
        self.lock().batches.iter().find(|b| b.id == id).map(B::status)
    }

    pub(super) fn cancel(&self, id: u64) -> Result<bool> {
        let mut st = self.lock();
        let Some(bi) = st.batches.iter().position(|b| b.id == id) else {
            return Err(FarmError::Invalid(format!("there is no batch {id}")));
        };
        let was = st.batches[bi].status().state == BatchState::Running;
        st.batches[bi].cancelled = true;
        let mut tell: Vec<(String, u64)> = Vec::new();
        for j in &mut st.batches[bi].jobs {
            match j.status.state {
                JobState::Queued => j.status.state = JobState::Cancelled,
                JobState::Sending | JobState::Rendering => {
                    j.status.state = JobState::Cancelled;
                    if let Some(w) = &j.status.worker {
                        tell.push((w.clone(), j.status.id));
                    }
                }
                _ => {}
            }
        }
        let sends: Vec<(Arc<Mutex<Sender>>, u64)> =
            tell.into_iter().filter_map(|(a, job)| st.workers.iter().find(|w| w.info.address == a).and_then(|w| w.tx.clone()).map(|tx| (tx, job))).collect();
        drop(st);
        for (tx, job) in sends {
            let mut t = tx.lock().unwrap_or_else(|e| e.into_inner());
            let _ = t.send(&Message::Cancel { job }, Outgoing::None);
        }
        self.wake.notify_all();
        Ok(was)
    }

    pub(super) fn shutdown(&self) {
        let mut st = self.lock();
        st.stop = true;
        for w in &mut st.workers {
            if let Some(tx) = w.tx.take() {
                if let Ok(mut t) = tx.try_lock() {
                    let _ = t.send(&Message::Bye { reason: Some("the dispatcher is closing".into()) }, Outgoing::None);
                    t.shutdown();
                }
            }
            w.live = false;
        }
        self.wake.notify_all();
        drop(st);
        let _ = std::fs::remove_dir_all(&self.spool);
    }

    /// Waits up to `d`; true when the worker is gone or the farm is stopping.
    fn pause(&self, wid: u64, d: Duration) -> bool {
        let end = Instant::now() + d;
        let mut st = self.lock();
        loop {
            if st.stop || !st.workers.iter().any(|w| w.wid == wid) {
                return true;
            }
            let now = Instant::now();
            if now >= end {
                return false;
            }
            st = self.wake.wait_timeout(st, end - now).unwrap_or_else(|e| e.into_inner()).0;
        }
    }
}

fn load_kept(home: &Path) -> Vec<String> {
    let path = crate::token::folder(home).join("workers.json");
    let Ok(bytes) = std::fs::read(path) else { return Vec::new() };
    let v: serde_json::Value = serde_json::from_slice(&bytes).unwrap_or_default();
    v["workers"].as_array().into_iter().flatten().filter_map(|a| a.as_str()).filter_map(|a| super::parse_address(a).ok()).collect()
}

pub(super) fn make_private_dir(dir: &Path) -> Result<()> {
    if dir.is_dir() {
        return Ok(());
    }
    let mut b = std::fs::DirBuilder::new();
    b.recursive(true);
    #[cfg(unix)]
    {
        use std::os::unix::fs::DirBuilderExt;
        b.mode(0o700);
    }
    b.create(dir)?;
    Ok(())
}

fn own_hello() -> Message {
    let name = ["HOSTNAME", "COMPUTERNAME"].iter().find_map(|k| std::env::var(k).ok().filter(|v| !v.is_empty())).unwrap_or_else(|| "dispatcher".into());
    Message::Hello { name, version: env!("CARGO_PKG_VERSION").into(), protocol: PROTOCOL, cores: 0, slots: 0, devices: Vec::new(), busy: 0 }
}

/// A worker's hello, as `connect` answers it.
pub(super) struct Hello {
    pub name: String,
    pub version: String,
    pub cores: u32,
    pub slots: u32,
    pub devices: Vec<String>,
    pub busy: u32,
}

/// Connects, shakes hands, and trades hellos; a worker of another protocol is refused.
pub(super) fn connect(address: &str, token: &Token, spool: &Path, timeout: Duration) -> Result<(Sender, Receiver, Hello)> {
    make_private_dir(spool)?;
    let conn = Connection::connect(address, token, timeout)?;
    let (mut tx, mut rx) = conn.split(spool)?;
    let ready = (|| -> Result<Hello> {
        tx.send(&own_hello(), Outgoing::None)?;
        rx.set_timeout(Some(HELLO_TIMEOUT))?;
        let first = rx.recv()?;
        rx.set_timeout(None)?;
        match first.message {
            Message::Hello { protocol, .. } if protocol != PROTOCOL => {
                let _ = tx.send(&Message::Bye { reason: Some(format!("this dispatcher speaks farm protocol {PROTOCOL}")) }, Outgoing::None);
                Err(FarmError::Protocol(format!("the worker speaks farm protocol {protocol}, this build speaks {PROTOCOL}")))
            }
            Message::Hello { name, version, cores, slots, devices, busy, .. } => Ok(Hello { name, version, cores, slots, devices, busy }),
            Message::Bye { reason } => Err(FarmError::Protocol(format!("the worker said goodbye: {}", reason.unwrap_or_else(|| "no reason given".into())))),
            other => Err(FarmError::Protocol(format!("the worker began with {} instead of hello", other.kind()))),
        }
    })();
    match ready {
        Ok(h) => Ok((tx, rx, h)),
        Err(e) => {
            tx.shutdown();
            Err(e)
        }
    }
}

fn connect_kept(shared: &Shared, address: &str) -> Result<(Sender, Receiver, Hello)> {
    let token = Token::load(&shared.home)?
        .ok_or_else(|| FarmError::Token("there is no farm token on this machine: create one (farm token create) or import the farm's (farm token import FILE)".into()))?;
    connect(address, &token, &shared.spool, CONNECT_TIMEOUT)
}

fn worker_loop(shared: Arc<Shared>, wid: u64, address: String) {
    let mut backoff = 1u64;
    loop {
        {
            let mut st = shared.lock();
            if st.stop {
                return;
            }
            let Some(w) = st.worker(wid) else { return };
            if w.info.state != WorkerState::Unreachable && w.info.state != WorkerState::Refused {
                w.info.state = WorkerState::Connecting;
            }
        }
        match connect_kept(&shared, &address) {
            Ok((tx, rx, hello)) => {
                backoff = 1;
                let tx = Arc::new(Mutex::new(tx));
                let gen = {
                    let mut st = shared.lock();
                    let stopping = st.stop;
                    let Some(w) = st.worker(wid).filter(|_| !stopping) else {
                        drop(st);
                        farewell(&tx, "the dispatcher is closing");
                        return;
                    };
                    w.gen += 1;
                    w.live = true;
                    w.tx = Some(Arc::clone(&tx));
                    w.sent.clear();
                    w.active.clear();
                    w.bundles_in_flight = 0;
                    w.heard = Instant::now();
                    w.info.name = hello.name;
                    w.info.version = hello.version;
                    w.info.cores = hello.cores;
                    w.info.slots = hello.slots;
                    w.info.devices = hello.devices;
                    w.info.error = (hello.busy > 0).then(|| format!("also rendering {} jobs for another dispatcher", hello.busy));
                    w.settle();
                    shared.wake.notify_all();
                    w.gen
                };
                let me = Arc::clone(&shared);
                let spawned = std::thread::Builder::new().name(format!("farm receive {address}")).spawn(move || receive(me, wid, gen, rx));
                if spawned.is_err() {
                    shared.lock().drop_connection(wid, gen, "no thread could be started for the connection");
                } else if serve(&shared, wid, gen, &tx) {
                    farewell(&tx, "the dispatcher is closing");
                    return;
                }
                if shared.pause(wid, Duration::from_secs(1)) {
                    return;
                }
            }
            Err(e) => {
                let refused = matches!(e, FarmError::Handshake(_) | FarmError::Protocol(_) | FarmError::Token(_));
                {
                    let mut st = shared.lock();
                    let Some(w) = st.worker(wid) else { return };
                    w.info.state = if refused { WorkerState::Refused } else { WorkerState::Unreachable };
                    w.info.error = Some(format!("{e}; trying again in {backoff} s"));
                }
                if shared.pause(wid, Duration::from_secs(backoff)) {
                    return;
                }
                backoff = (backoff * 2).min(BACKOFF_MAX);
            }
        }
    }
}

fn farewell(tx: &Arc<Mutex<Sender>>, why: &str) {
    if let Ok(mut t) = tx.try_lock() {
        let _ = t.send(&Message::Bye { reason: Some(why.into()) }, Outgoing::None);
        t.shutdown();
    }
}

/// Hands queued jobs to one connection while it lives. True when the worker was removed or the farm stops.
fn serve(shared: &Shared, wid: u64, gen: u64, tx: &Arc<Mutex<Sender>>) -> bool {
    loop {
        let mut sends: Vec<Message> = Vec::new();
        {
            let mut st = shared.lock();
            if st.stop {
                return true;
            }
            let Some(wi) = st.workers.iter().position(|w| w.wid == wid) else { return true };
            let (live, quiet) = {
                let w = &st.workers[wi];
                (w.live && w.gen == gen, !w.active.is_empty() && w.bundles_in_flight == 0 && w.heard.elapsed() > SILENCE)
            };
            if !live {
                return false;
            }
            if quiet {
                st.drop_connection(wid, gen, &format!("the worker said nothing for {} s", SILENCE.as_secs()));
                shared.wake.notify_all();
                return false;
            }
            while st.workers[wi].active.len() < st.workers[wi].slots() {
                let Some((bi, k)) = st.next_queued() else { break };
                let address = st.workers[wi].info.address.clone();
                let b = &mut st.batches[bi];
                let hash = b.bundle.hash.clone();
                let j = &mut b.jobs[k];
                j.status.state = JobState::Sending;
                j.status.attempts += 1;
                j.status.worker = Some(address);
                j.status.progress = 0.0;
                j.status.error = None;
                let jid = j.status.id;
                sends.push(Message::Render { job: jid, bundle: hash, spec: j.spec.clone() });
                let w = &mut st.workers[wi];
                w.active.push(jid);
                if w.active.len() == 1 {
                    w.heard = Instant::now();
                }
            }
            st.workers[wi].settle();
            if sends.is_empty() {
                let _ = shared.wake.wait_timeout(st, TICK);
                continue;
            }
        }
        for m in sends {
            let sent = tx.lock().unwrap_or_else(|e| e.into_inner()).send(&m, Outgoing::None);
            if let Err(e) = sent {
                shared.lock().drop_connection(wid, gen, &format!("a job could not be sent: {e}"));
                shared.wake.notify_all();
                return false;
            }
        }
    }
}

fn receive(shared: Arc<Shared>, wid: u64, gen: u64, mut rx: Receiver) {
    loop {
        match rx.recv() {
            Ok(inc) => {
                if !handle(&shared, wid, gen, inc) {
                    break;
                }
            }
            Err(e) => {
                shared.lock().drop_connection(wid, gen, &format!("the connection to the worker ended: {e}"));
                break;
            }
        }
        shared.wake.notify_all();
    }
    shared.wake.notify_all();
}

/// One message from a worker; false ends the connection.
fn handle(shared: &Arc<Shared>, wid: u64, gen: u64, inc: Incoming) -> bool {
    let Incoming { message, payload } = inc;
    let mut st = shared.lock();
    match st.worker(wid) {
        Some(w) if w.gen == gen && w.live => w.heard = Instant::now(),
        _ => {
            if let Some(p) = &payload {
                output::discard(p);
            }
            return false;
        }
    }
    match message {
        Message::Hello { .. } | Message::BundleHave { .. } => true,
        Message::Working { job, progress, .. } => {
            let mine = st.worker(wid).is_some_and(|w| w.active.contains(&job));
            if let Some((b, k)) = st.job(job).filter(|_| mine) {
                let j = &mut b.jobs[k].status;
                if matches!(j.state, JobState::Sending | JobState::Rendering) {
                    j.state = JobState::Rendering;
                    j.progress = progress.clamp(0.0, 1.0);
                }
            }
            true
        }
        Message::BundleNeed { hash } => {
            let Some(bundle) = st.batches.iter().find(|b| b.bundle.hash == hash).map(|b| b.bundle.clone()) else {
                let ids: Vec<u64> = st.worker(wid).map(|w| w.active.clone()).unwrap_or_default();
                for id in ids {
                    if let Some((b, k)) = st.job(id).filter(|(b, _)| b.bundle.hash == hash) {
                        let j = &mut b.jobs[k].status;
                        j.state = JobState::Failed;
                        j.error = Some("the worker asked for a bundle this dispatcher no longer has".into());
                    }
                }
                return true;
            };
            let Some(w) = st.worker(wid) else { return false };
            w.bundles_in_flight += 1;
            w.sent.insert(hash);
            let Some(tx) = w.tx.clone() else { return false };
            drop(st);
            let me = Arc::clone(shared);
            let spawned = std::thread::Builder::new().name("farm bundle".into()).spawn(move || send_bundle(me, wid, gen, tx, bundle));
            if spawned.is_err() {
                shared.lock().drop_connection(wid, gen, "no thread could be started to send the bundle");
                return false;
            }
            true
        }
        Message::Result { job, format, seconds, .. } => {
            let Some(arrived) = payload else {
                st.drop_connection(wid, gen, "the worker sent a result without its picture");
                return false;
            };
            let mine = st.worker(wid).is_some_and(|w| w.active.contains(&job));
            let place = st.job(job).filter(|_| mine).map(|(b, k)| (b.folder.clone(), b.jobs[k].spec.name.clone(), b.jobs[k].spec.format));
            let Some((folder, name, wanted)) = place else {
                output::discard(&arrived);
                return true;
            };
            if format != wanted {
                output::discard(&arrived);
                finish(&mut st, wid, job, Err(format!("the worker answered {} for a {} job", format.as_str(), wanted.as_str())), false);
                return true;
            }
            drop(st);
            let placed = output::place(&arrived, &folder, &name, format, job);
            let mut st = shared.lock();
            match placed {
                Ok(path) => finish(&mut st, wid, job, Ok((path, seconds)), false),
                Err(e) => finish(&mut st, wid, job, Err(format!("the picture could not be written: {e}")), true),
            }
            true
        }
        Message::Failed { job, message, code, retry } => {
            let why = if code.is_empty() || message.contains(&code) { message } else { format!("{message} ({code})") };
            finish(&mut st, wid, job, Err(why), retry);
            true
        }
        Message::Bye { reason } => {
            st.drop_connection(wid, gen, &format!("the worker said goodbye: {}", reason.unwrap_or_else(|| "no reason given".into())));
            false
        }
        other => {
            if let Some(p) = &payload {
                output::discard(p);
            }
            st.drop_connection(wid, gen, &format!("the worker sent {}, which only a dispatcher sends", other.kind()));
            false
        }
    }
}

/// A job's worker is done with it: placed, failed for good, or (with `retry`) back in the queue while tries are left.
fn finish(st: &mut St, wid: u64, job: u64, outcome: std::result::Result<(PathBuf, f64), String>, retry: bool) {
    let was_mine = match st.worker(wid) {
        Some(w) => {
            let had = w.active.contains(&job);
            w.active.retain(|j| *j != job);
            w.settle();
            had
        }
        None => false,
    };
    if !was_mine {
        return;
    }
    match outcome {
        Ok((path, seconds)) => {
            if let Some((b, k)) = st.job(job) {
                let j = &mut b.jobs[k].status;
                j.state = JobState::Done;
                j.progress = 1.0;
                j.file = Some(path);
                j.seconds = Some(seconds);
                j.error = None;
            }
        }
        Err(why) if retry => st.requeue(job, &why, true),
        Err(why) => {
            if let Some((b, k)) = st.job(job) {
                let j = &mut b.jobs[k].status;
                if !terminal(j.state) {
                    j.state = JobState::Failed;
                    j.error = Some(why);
                    j.worker = None;
                }
            }
        }
    }
}

fn send_bundle(shared: Arc<Shared>, wid: u64, gen: u64, tx: Arc<Mutex<Sender>>, bundle: Bundle) {
    let sent = {
        let mut t = tx.lock().unwrap_or_else(|e| e.into_inner());
        let r = t.send(&Message::Bundle { hash: bundle.hash.clone(), size: bundle.size }, Outgoing::File(&bundle.path));
        let mut st = shared.lock();
        let current = st.worker(wid).is_some_and(|w| w.gen == gen && w.live);
        if !current {
            t.shutdown();
        }
        drop(st);
        r
    };
    let mut st = shared.lock();
    match sent {
        Ok(()) => {
            if let Some(w) = st.worker(wid).filter(|w| w.gen == gen) {
                w.bundles_in_flight = w.bundles_in_flight.saturating_sub(1);
                w.heard = Instant::now();
            }
        }
        Err(e) => st.drop_connection(wid, gen, &format!("the bundle could not be sent: {e}")),
    }
    shared.wake.notify_all();
}
