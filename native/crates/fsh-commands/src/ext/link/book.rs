//! What the engine remembers about each link between calls, per engine session: the client, the last applied
//! transaction and the timing that turns a stream of camera moves into one undo step. The document keeps the rest.

use crate::engine::Engine;
use std::collections::BTreeMap;
use std::sync::{Mutex, MutexGuard};
use std::time::Instant;

#[derive(Default, Clone)]
pub(super) struct Link {
    pub client: String,
    pub protocol: u64,
    pub hello: bool,
    pub last_txn: Option<u64>,
    pub syncs: u64,
    pub last_sync: Option<Instant>,
    pub last_camera: Option<Instant>,
    pub policy: super::wire::Policy,
}

type Book = BTreeMap<(usize, String), Link>;

static BOOK: Mutex<Book> = Mutex::new(BTreeMap::new());

fn book() -> MutexGuard<'static, Book> {
    BOOK.lock().unwrap_or_else(|e| e.into_inner())
}

fn session(engine: &Engine) -> usize {
    engine as *const Engine as usize
}

pub(super) fn get(engine: &Engine, source: &str) -> Option<Link> {
    book().get(&(session(engine), source.to_string())).cloned()
}

pub(super) fn update<T>(engine: &Engine, source: &str, f: impl FnOnce(&mut Link) -> T) -> T {
    let mut b = book();
    f(b.entry((session(engine), source.to_string())).or_default())
}

pub(super) fn forget(engine: &Engine, source: &str) -> bool {
    book().remove(&(session(engine), source.to_string())).is_some()
}

pub(super) fn sources(engine: &Engine) -> Vec<(String, Link)> {
    let s = session(engine);
    book().iter().filter(|((e, _), _)| *e == s).map(|((_, k), v)| (k.clone(), v.clone())).collect()
}

/// True when another link moved a camera after this one did, so its next move starts a new undo step.
pub(super) fn camera_taken(engine: &Engine, source: &str, since: Instant) -> bool {
    let s = session(engine);
    book().iter().any(|((e, k), v)| *e == s && k != source && v.last_camera.is_some_and(|t| t > since))
}
