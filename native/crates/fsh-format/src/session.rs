//! Crash journal sessions: lock file, origin document, JSONL journal, rotating snapshots and recovery.

use crate::error::{FormatError, Result};
use crate::journal::{apply_entries, entry_line, header_line, replay_editor, Journal, JournalEntry, JournalHeader};
use crate::json::to_canonical;
use crate::project::{atomic_write, check_source_member, decode, encode, fingerprint, Project, SaveOptions, SOURCES_PREFIX};
use fsh_scene::{Document, Editor, Outcome};
use std::collections::{BTreeMap, BTreeSet};
use serde_json::{Map, Value};
use std::fs::{File, OpenOptions, TryLockError};
use std::io::Write;
use std::path::{Path, PathBuf};
use crate::platform::{need_file_system, now_ms, process_id};
use std::sync::atomic::{AtomicU64, Ordering};

/// Number of rotating background snapshot slots.
pub const SNAPSHOT_SLOTS: usize = 4;
/// Journal lines longer than this are not written; the session rebases on a snapshot instead.
pub const DEFAULT_LARGE_LINE_BYTES: usize = 8 << 20;
/// Lock file held for the life of a session.
pub const LOCK_FILE: &str = "session.lock";
/// Session metadata file.
pub const META_FILE: &str = "session.json";
/// Journal file.
pub const JOURNAL_FILE: &str = "journal.jsonl";

static SESSION_COUNTER: AtomicU64 = AtomicU64::new(0);

fn session_opts() -> SaveOptions {
    SaveOptions { app_version: "session".into() }
}

fn snapshot_name(slot: usize) -> String {
    format!("snapshot-{slot}.fshot")
}

fn origin_name(generation: u64) -> String {
    format!("origin-{generation}.fshot")
}

fn origin_generation(name: &str) -> Option<u64> {
    name.strip_prefix("origin-")?.strip_suffix(".fshot")?.parse().ok()
}

#[derive(Debug, Default)]
struct Shadow {
    depth: usize,
    redo: usize,
    marks: Vec<usize>,
    labels: Vec<String>,
    steps: usize,
    pre_origin: bool,
    chain_in_journal: bool,
}

/// A live editing session writing a crash journal into its own directory.
#[derive(Debug)]
pub struct Session {
    dir: PathBuf,
    lock: File,
    journal: File,
    entries: u64,
    generation: u64,
    next_slot: usize,
    large_line_bytes: usize,
    shadow: Shadow,
    textures: BTreeMap<String, Vec<u8>>,
    sources: BTreeSet<String>,
}

/// A snapshot prepared on the editing thread and written by `run` on any thread.
#[derive(Debug)]
pub struct SnapshotJob {
    path: PathBuf,
    doc: Document,
    textures: BTreeMap<String, Vec<u8>>,
    slot: usize,
    at: u64,
}

/// A written snapshot, to hand back to `Session::commit_snapshot`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct SnapshotDone {
    /// Slot written.
    pub slot: usize,
    /// Journal entries the snapshot includes.
    pub at: u64,
    /// Fingerprint of the snapshot document.
    pub fingerprint: u64,
}

impl SnapshotJob {
    /// Writes the snapshot file atomically.
    pub fn run(self) -> Result<SnapshotDone> {
        let fp = fingerprint(&self.doc)?;
        let project = Project { document: self.doc, textures: self.textures, ..Default::default() };
        atomic_write(&self.path, &encode(&project, &session_opts(), false)?)?;
        Ok(SnapshotDone { slot: self.slot, at: self.at, fingerprint: fp })
    }
}

impl Session {
    /// Starts a session under `root` (one subdirectory per session) for a project opened from `project` (if any).
    pub fn start(root: &Path, base: &Project, project: Option<&Path>) -> Result<Session> {
        need_file_system(root)?;
        std::fs::create_dir_all(root).map_err(|e| FormatError::io(root, e))?;
        let started = now_ms();
        let id = format!("{started:013}-{}-{}", process_id(), SESSION_COUNTER.fetch_add(1, Ordering::Relaxed));
        let dir = root.join(&id);
        std::fs::create_dir(&dir).map_err(|e| FormatError::io(&dir, e))?;
        let lock_path = dir.join(LOCK_FILE);
        let mut lock = OpenOptions::new().read(true).write(true).create_new(true).open(&lock_path).map_err(|e| FormatError::io(&lock_path, e))?;
        lock.try_lock().map_err(|e| FormatError::Session(format!("cannot lock {}: {e}", lock_path.display())))?;
        let _ = writeln!(lock, "{}", process_id());
        let mut meta = Map::new();
        meta.insert("id".into(), Value::from(id));
        meta.insert("app_version".into(), Value::from(fsh_core::ENGINE_VERSION));
        meta.insert("project".into(), project.map(|p| Value::from(p.display().to_string())).unwrap_or(Value::Null));
        meta.insert("started_ms".into(), Value::from(started));
        meta.insert("pid".into(), Value::from(process_id()));
        atomic_write(&dir.join(META_FILE), to_canonical(&Value::Object(meta), true).as_bytes())?;
        let jpath = dir.join(JOURNAL_FILE);
        let mut s = Session {
            dir,
            lock,
            journal: File::create(&jpath).map_err(|e| FormatError::io(&jpath, e))?,
            entries: 0,
            generation: 0,
            next_slot: 0,
            large_line_bytes: DEFAULT_LARGE_LINE_BYTES,
            shadow: Shadow::default(),
            textures: base.textures.clone(),
            sources: BTreeSet::new(),
        };
        s.write_origin(&base.document, 0)?;
        s.keep_sources(&base.preserved.sources)?;
        Ok(s)
    }

    /// Copies kept CAD sources (`sources/<hash>.<ext>` members) into the session folder once each, so recovery
    /// gives them back; call after keeping a source. Names and contents are checked like a project's members.
    pub fn keep_sources(&mut self, sources: &BTreeMap<String, Vec<u8>>) -> Result<()> {
        for (name, bytes) in sources {
            if self.sources.contains(name) {
                continue;
            }
            check_source_member(name, bytes).map_err(|r| FormatError::member(name, r))?;
            let path = self.dir.join(name);
            if let Some(parent) = path.parent() {
                std::fs::create_dir_all(parent).map_err(|e| FormatError::io(parent, e))?;
            }
            atomic_write(&path, bytes)?;
            self.sources.insert(name.clone());
        }
        Ok(())
    }

    /// Replaces the embedded textures that later origins and snapshots carry (call after embedding a texture).
    pub fn set_textures(&mut self, textures: &BTreeMap<String, Vec<u8>>) {
        self.textures = textures.clone();
    }

    /// The session directory.
    pub fn dir(&self) -> &Path {
        &self.dir
    }

    /// Number of entries in the current journal.
    pub fn entry_count(&self) -> u64 {
        self.entries
    }

    /// Changes the line length above which a command is recorded as a snapshot instead of a journal line.
    pub fn set_large_line_bytes(&mut self, bytes: usize) {
        self.large_line_bytes = bytes.max(1024);
    }

    fn write_origin(&mut self, doc: &Document, generation: u64) -> Result<()> {
        let fp = fingerprint(doc)?;
        let project = Project { document: doc.clone(), textures: self.textures.clone(), ..Default::default() };
        let name = origin_name(generation);
        atomic_write(&self.dir.join(&name), &encode(&project, &session_opts(), false)?)?;
        let open_groups = self.shadow.labels.clone();
        let mut text = header_line(&JournalHeader { origin: name, fingerprint: fp });
        text.push('\n');
        for label in &open_groups {
            text.push_str(&entry_line(&JournalEntry::Begin { label: label.clone() }));
            text.push('\n');
        }
        let jpath = self.dir.join(JOURNAL_FILE);
        atomic_write(&jpath, text.as_bytes())?;
        self.journal = OpenOptions::new().append(true).open(&jpath).map_err(|e| FormatError::io(&jpath, e))?;
        if generation > 0 {
            let _ = std::fs::remove_file(self.dir.join(origin_name(self.generation)));
        }
        self.generation = generation;
        self.entries = open_groups.len() as u64;
        self.shadow = Shadow {
            marks: vec![0; open_groups.len()],
            pre_origin: !open_groups.is_empty(),
            labels: open_groups,
            ..Default::default()
        };
        Ok(())
    }

    /// Restarts the journal from the editor's current document (used for very large edits and history jumps the
    /// journal cannot express). Undo steps before this point are not recoverable after a crash.
    pub fn rebase(&mut self, editor: &Editor) -> Result<()> {
        let depth = editor.history().group_depth();
        self.shadow.labels.resize(depth, "group".into());
        self.write_origin(editor.document(), self.generation + 1)
    }

    fn append(&mut self, line: &str) -> Result<()> {
        let path = self.dir.join(JOURNAL_FILE);
        let mut buf = Vec::with_capacity(line.len() + 1);
        buf.extend_from_slice(line.as_bytes());
        buf.push(b'\n');
        self.journal.write_all(&buf).map_err(|e| FormatError::io(&path, e))?;
        self.journal.flush().map_err(|e| FormatError::io(&path, e))?;
        self.entries += 1;
        Ok(())
    }

    fn commit_group_entry(&mut self, editor: &Editor) {
        if self.shadow.steps > 0 {
            self.shadow.depth = (self.shadow.depth + 1).min(editor.history().depth());
            self.shadow.redo = 0;
        }
        self.shadow.steps = 0;
    }

    /// Records the outcome of a successful `execute`, `dispatch`, `undo`, `redo` or `abandon_group` (call it after).
    pub fn record(&mut self, outcome: &Outcome, editor: &Editor) -> Result<()> {
        match outcome.name.as_str() {
            "history.undo" => {
                if self.shadow.depth == 0 {
                    return self.rebase(editor);
                }
                self.append(&entry_line(&JournalEntry::Undo))?;
                self.shadow.depth -= 1;
                self.shadow.redo = (self.shadow.redo + 1).min(editor.history().redo_depth());
                self.shadow.chain_in_journal = false;
                Ok(())
            }
            "history.redo" => {
                if self.shadow.redo == 0 {
                    return self.rebase(editor);
                }
                self.append(&entry_line(&JournalEntry::Redo))?;
                self.shadow.redo -= 1;
                self.shadow.depth = (self.shadow.depth + 1).min(editor.history().depth());
                self.shadow.chain_in_journal = false;
                Ok(())
            }
            "history.abandon" => {
                if self.shadow.pre_origin || self.shadow.marks.is_empty() {
                    self.shadow.labels.truncate(editor.history().group_depth());
                    return self.rebase(editor);
                }
                self.append(&entry_line(&JournalEntry::Abandon))?;
                self.shadow.labels.pop();
                self.shadow.steps = self.shadow.marks.pop().unwrap_or(0);
                if self.shadow.marks.is_empty() {
                    self.commit_group_entry(editor);
                }
                self.shadow.chain_in_journal = false;
                Ok(())
            }
            _ => {
                let command = outcome
                    .command
                    .clone()
                    .ok_or_else(|| FormatError::Session(format!("outcome {} carries no command", outcome.name)))?;
                if outcome.merged && !self.shadow.chain_in_journal {
                    return self.rebase(editor);
                }
                let line = entry_line(&JournalEntry::Command { command: Box::new(command), merged: outcome.merged });
                if line.len() > self.large_line_bytes {
                    return self.rebase(editor);
                }
                self.append(&line)?;
                if !outcome.merged {
                    if editor.history().group_depth() > 0 {
                        self.shadow.steps += 1;
                    } else {
                        self.shadow.depth = (self.shadow.depth + 1).min(editor.history().depth());
                        self.shadow.redo = 0;
                    }
                }
                self.shadow.chain_in_journal = true;
                Ok(())
            }
        }
    }

    /// Records `Editor::begin_group` (call it after).
    pub fn record_begin(&mut self, label: &str) -> Result<()> {
        self.append(&entry_line(&JournalEntry::Begin { label: label.to_string() }))?;
        self.shadow.marks.push(self.shadow.steps);
        self.shadow.labels.push(label.to_string());
        self.shadow.chain_in_journal = false;
        Ok(())
    }

    /// Records a successful `Editor::end_group` (call it after).
    pub fn record_end(&mut self, editor: &Editor) -> Result<()> {
        if self.shadow.pre_origin && self.shadow.marks.len() <= 1 {
            self.shadow.labels.truncate(editor.history().group_depth());
            return self.rebase(editor);
        }
        self.append(&entry_line(&JournalEntry::End))?;
        self.shadow.marks.pop();
        self.shadow.labels.pop();
        if self.shadow.marks.is_empty() {
            self.commit_group_entry(editor);
        }
        self.shadow.chain_in_journal = false;
        Ok(())
    }

    /// Records `Editor::barrier`.
    pub fn record_barrier(&mut self) -> Result<()> {
        self.shadow.chain_in_journal = false;
        self.append(&entry_line(&JournalEntry::Barrier))
    }

    /// Picks the next rotating slot and captures the document; run the job on any thread, then commit it.
    pub fn prepare_snapshot(&mut self, doc: &Document) -> SnapshotJob {
        let slot = self.next_slot;
        self.next_slot = (self.next_slot + 1) % SNAPSHOT_SLOTS;
        SnapshotJob {
            path: self.dir.join(snapshot_name(slot)),
            doc: doc.clone(),
            textures: self.textures.clone(),
            slot,
            at: self.entries,
        }
    }

    /// Appends the cut marker for a written snapshot.
    pub fn commit_snapshot(&mut self, done: SnapshotDone) -> Result<()> {
        self.append(&entry_line(&JournalEntry::Cut { slot: done.slot, at: done.at, fingerprint: done.fingerprint }))
    }

    /// Writes a snapshot synchronously and appends its cut marker.
    pub fn snapshot(&mut self, doc: &Document) -> Result<SnapshotDone> {
        let done = self.prepare_snapshot(doc).run()?;
        self.commit_snapshot(done)?;
        Ok(done)
    }

    /// Ends the session cleanly: releases the lock and deletes the session directory.
    pub fn close(self) -> Result<()> {
        let Session { dir, lock, journal, .. } = self;
        drop(journal);
        drop(lock);
        std::fs::remove_dir_all(&dir).map_err(|e| FormatError::io(&dir, e))
    }
}

/// How a crashed session was rebuilt.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum RecoveryStrategy {
    /// Origin document plus every journal entry: exact state and undo stack.
    Journal { entries: usize },
    /// A snapshot plus the entries after its cut (undo stack starts at the snapshot).
    SnapshotAndJournal { slot: usize, entries: usize },
    /// The newest readable snapshot alone.
    Snapshot { slot: usize },
}

/// A rebuilt session.
#[derive(Debug)]
pub struct Recovered {
    /// Command bus holding the recovered document and history.
    pub editor: Editor,
    /// What was used.
    pub strategy: RecoveryStrategy,
    /// Readable notes (torn tail, closed groups, fallbacks and why).
    pub notes: Vec<String>,
    /// Embedded textures found in the session's origin and snapshot files.
    pub textures: BTreeMap<String, Vec<u8>>,
    /// Kept CAD sources (`sources/<hash>.<ext>` members) the session copied, ready for `Preserved::sources`.
    pub sources: BTreeMap<String, Vec<u8>>,
}

/// A crashed session found by `recover`; holds its lock until dropped, recovered from or discarded.
#[derive(Debug)]
pub struct RecoverableSession {
    /// Session directory.
    pub dir: PathBuf,
    /// Session id.
    pub id: String,
    /// Project path the session was editing, if it had one.
    pub project: Option<String>,
    /// App version that wrote it.
    pub app_version: String,
    /// Start time, ms since the Unix epoch.
    pub started_ms: u64,
    /// Last journal write, ms since the Unix epoch.
    pub modified_ms: u64,
    /// Number of journalled commands.
    pub commands: usize,
    /// Why the journal could not be read, if it could not.
    pub journal_error: Option<String>,
    lock: File,
}

fn mtime_ms(p: &Path) -> u64 {
    std::fs::metadata(p)
        .and_then(|m| m.modified())
        .ok()
        .and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok())
        .map(|d| d.as_millis() as u64)
        .unwrap_or(0)
}

fn load_doc(path: &Path) -> Result<Document> {
    let bytes = std::fs::read(path).map_err(|e| FormatError::io(path, e))?;
    Ok(decode(&bytes, false)?.0.document)
}

fn close_groups(editor: &mut Editor, notes: &mut Vec<String>) {
    let open = editor.history().group_depth();
    if open > 0 {
        while editor.end_group().is_ok() {}
        notes.push(format!("closed {open} history group(s) left open by the crash"));
    }
}

impl RecoverableSession {
    /// Rebuilds the session: origin plus journal, else the newest matching snapshot plus later entries, else the
    /// newest readable snapshot.
    pub fn recover(&self) -> Result<Recovered> {
        let mut notes = Vec::new();
        let (editor, strategy) = self.rebuild(&mut notes)?;
        let mut textures = BTreeMap::new();
        let mut files: Vec<PathBuf> = (0..SNAPSHOT_SLOTS).map(|s| self.dir.join(snapshot_name(s))).collect();
        if let Ok(rd) = std::fs::read_dir(&self.dir) {
            files.extend(rd.flatten().map(|e| e.path()).filter(|p| {
                p.file_name().and_then(|n| n.to_str()).is_some_and(|n| origin_generation(n).is_some())
            }));
        }
        for f in files {
            if let Ok((p, _)) = std::fs::read(&f).map_err(|e| FormatError::io(&f, e)).and_then(|b| decode(&b, false)) {
                textures.extend(p.textures);
            }
        }
        let mut sources = BTreeMap::new();
        if let Ok(rd) = std::fs::read_dir(self.dir.join(SOURCES_PREFIX.trim_end_matches('/'))) {
            for ent in rd.flatten() {
                let name = format!("{SOURCES_PREFIX}{}", ent.file_name().to_string_lossy());
                match std::fs::read(ent.path()).map_err(|e| e.to_string()).and_then(|b| check_source_member(&name, &b).map(|_| b)) {
                    Ok(bytes) => {
                        sources.insert(name, bytes);
                    }
                    Err(e) => notes.push(format!("the kept source {name} was left out: {e}")),
                }
            }
        }
        Ok(Recovered { editor, strategy, notes, textures, sources })
    }

    fn rebuild(&self, notes: &mut Vec<String>) -> Result<(Editor, RecoveryStrategy)> {
        let journal = Journal::read(&self.dir.join(JOURNAL_FILE));
        if let Ok(j) = &journal {
            if j.torn_tail {
                notes.push("dropped a final journal line cut short by the crash".into());
            }
            match load_doc(&self.dir.join(&j.header.origin)).and_then(|base| replay_editor(j, base)) {
                Ok(mut editor) => {
                    close_groups(&mut editor, notes);
                    return Ok((editor, RecoveryStrategy::Journal { entries: j.entries.len() }));
                }
                Err(e) => notes.push(format!("full replay failed: {e}")),
            }
            for (i, e) in j.entries.iter().enumerate().rev() {
                let JournalEntry::Cut { slot, at, fingerprint: fp } = e else { continue };
                let Ok(doc) = load_doc(&self.dir.join(snapshot_name(*slot))) else { continue };
                if fingerprint(&doc).ok() != Some(*fp) {
                    continue;
                }
                let from = (*at as usize).min(j.entries.len());
                let mut editor = Editor::new(doc.clone());
                match apply_entries(&mut editor, &j.entries[from..], from + 2) {
                    Ok(()) => {
                        close_groups(&mut editor, notes);
                        let entries = j.entries.len() - from;
                        return Ok((editor, RecoveryStrategy::SnapshotAndJournal { slot: *slot, entries }));
                    }
                    Err(err) => {
                        notes.push(format!("replay after the cut on line {} failed: {err}", i + 2));
                        return Ok((Editor::new(doc), RecoveryStrategy::Snapshot { slot: *slot }));
                    }
                }
            }
        } else if let Err(e) = &journal {
            notes.push(format!("journal unreadable: {e}"));
        }
        let mut slots: Vec<(u64, usize)> = (0..SNAPSHOT_SLOTS)
            .map(|s| (mtime_ms(&self.dir.join(snapshot_name(s))), s))
            .filter(|(t, _)| *t > 0)
            .collect();
        slots.sort();
        for (_, slot) in slots.into_iter().rev() {
            match load_doc(&self.dir.join(snapshot_name(slot))) {
                Ok(doc) => return Ok((Editor::new(doc), RecoveryStrategy::Snapshot { slot })),
                Err(e) => notes.push(format!("snapshot {slot} unreadable: {e}")),
            }
        }
        Err(FormatError::Session(format!("nothing recoverable in {}: {}", self.dir.display(), notes.join("; "))))
    }

    /// Deletes the session directory (journal, origin and every snapshot).
    pub fn discard(self) -> Result<()> {
        let RecoverableSession { dir, lock, .. } = self;
        drop(lock);
        std::fs::remove_dir_all(&dir).map_err(|e| FormatError::io(&dir, e))
    }
}

/// Lists crashed sessions under `root` that hold content, newest first. Live sessions (lock held) are skipped and
/// crashed sessions with nothing to recover are deleted silently.
pub fn recover(root: &Path) -> Result<Vec<RecoverableSession>> {
    need_file_system(root)?;
    let rd = match std::fs::read_dir(root) {
        Ok(rd) => rd,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(Vec::new()),
        Err(e) => return Err(FormatError::io(root, e)),
    };
    let mut out = Vec::new();
    for ent in rd.flatten() {
        let dir = ent.path();
        if !dir.is_dir() || !dir.join(META_FILE).is_file() {
            continue;
        }
        let Ok(lock) = OpenOptions::new().read(true).write(true).open(dir.join(LOCK_FILE)) else { continue };
        match lock.try_lock() {
            Ok(()) => {}
            Err(TryLockError::WouldBlock) => continue,
            Err(TryLockError::Error(_)) => continue,
        }
        let meta: Value = std::fs::read(dir.join(META_FILE))
            .ok()
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or(Value::Null);
        let jpath = dir.join(JOURNAL_FILE);
        let journal = Journal::read(&jpath);
        let (commands, journal_error, empty) = match &journal {
            Ok(j) => (
                j.command_count(),
                None,
                j.command_count() == 0
                    && origin_generation(&j.header.origin) == Some(0)
                    && !j.entries.iter().any(|e| matches!(e, JournalEntry::Cut { .. })),
            ),
            Err(e) => (0, Some(e.to_string()), false),
        };
        if empty {
            drop(lock);
            let _ = std::fs::remove_dir_all(&dir);
            continue;
        }
        out.push(RecoverableSession {
            id: meta.get("id").and_then(Value::as_str).map(String::from).unwrap_or_else(|| ent.file_name().to_string_lossy().into_owned()),
            project: meta.get("project").and_then(Value::as_str).map(String::from),
            app_version: meta.get("app_version").and_then(Value::as_str).unwrap_or("unknown").to_string(),
            started_ms: meta.get("started_ms").and_then(Value::as_u64).unwrap_or(0),
            modified_ms: mtime_ms(&jpath),
            commands,
            journal_error,
            dir,
            lock,
        });
    }
    out.sort_by(|a, b| b.modified_ms.cmp(&a.modified_ms).then_with(|| b.id.cmp(&a.id)));
    Ok(out)
}
