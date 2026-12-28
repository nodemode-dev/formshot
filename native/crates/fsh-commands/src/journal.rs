use fsh_format::{Preserved, Project, Session};
use fsh_scene::{Editor, Outcome};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

const SNAPSHOT_EVERY: u64 = 100;
const REPLACED_MARK: &str = "replaced";
const REPLACED_KEPT: usize = 5;

fn drop_oldest_replaced(root: &Path) {
    let Ok(entries) = std::fs::read_dir(root) else { return };
    let mut marked: Vec<PathBuf> = entries.flatten().map(|e| e.path()).filter(|p| p.join(REPLACED_MARK).is_file()).collect();
    marked.sort();
    let extra = marked.len().saturating_sub(REPLACED_KEPT);
    for dir in marked.into_iter().take(extra) {
        let _ = std::fs::remove_dir_all(dir);
    }
}

/// The session's crash journal: an fsh-format `Session` under `root`, fed after every successful history change.
/// A write failure stops journalling for the rest of the document and is reported, never raised.
pub(crate) struct CrashJournal {
    root: PathBuf,
    pub(crate) session: Option<Session>,
    error: Option<String>,
    last_snapshot: u64,
}

impl CrashJournal {
    pub(crate) fn start(root: PathBuf, editor: &Editor, kept: &Project, project: Option<&Path>) -> Self {
        let mut j = Self { root, session: None, error: None, last_snapshot: 0 };
        j.open(editor, kept, project);
        j
    }

    fn open(&mut self, editor: &Editor, kept: &Project, project: Option<&Path>) {
        let base = Project {
            document: editor.document().clone(),
            textures: kept.textures.clone(),
            preserved: Preserved { sources: kept.preserved.sources.clone(), ..Default::default() },
            ..Default::default()
        };
        match Session::start(&self.root, &base, project) {
            Ok(s) => {
                self.session = Some(s);
                self.error = None;
            }
            Err(e) => {
                self.session = None;
                self.error = Some(e.to_string());
            }
        }
        self.last_snapshot = 0;
    }

    /// Ends the current session cleanly and starts a new one on the editor's document (new, open, save, recover).
    pub(crate) fn restart(&mut self, editor: &Editor, kept: &Project, project: Option<&Path>) {
        if let Some(s) = self.session.take() {
            let _ = s.close();
        }
        self.open(editor, kept, project);
    }

    /// Leaves the current session on disk, recoverable, when its unsaved document is replaced.
    pub(crate) fn keep_aside(&mut self) {
        let Some(s) = self.session.take() else { return };
        let marked = std::fs::write(s.dir().join(REPLACED_MARK), b"");
        drop(s);
        if marked.is_ok() {
            drop_oldest_replaced(&self.root);
        }
    }

    /// Copies newly kept CAD sources into the session folder so a recovery restores them.
    pub(crate) fn keep_sources(&mut self, sources: &BTreeMap<String, Vec<u8>>) {
        let Some(s) = self.session.as_mut() else { return };
        if let Err(e) = s.keep_sources(sources) {
            self.error = Some(format!("a kept source could not be copied into the crash journal: {e}"));
        }
    }

    pub(crate) fn root(&self) -> &Path {
        &self.root
    }

    pub(crate) fn dir(&self) -> Option<&Path> {
        self.session.as_ref().map(Session::dir)
    }

    pub(crate) fn error(&self) -> Option<&str> {
        self.error.as_deref()
    }

    fn done(&mut self, result: fsh_format::Result<()>, editor: &Editor) {
        if let Err(e) = result {
            self.error = Some(format!("the crash journal stopped: {e}"));
            self.session = None;
            return;
        }
        let Some(s) = self.session.as_mut() else { return };
        if s.entry_count() >= self.last_snapshot + SNAPSHOT_EVERY {
            match s.snapshot(editor.document()) {
                Ok(_) => self.last_snapshot = s.entry_count(),
                Err(e) => self.error = Some(format!("a journal snapshot failed: {e}")),
            }
        } else if s.entry_count() < self.last_snapshot {
            self.last_snapshot = 0;
        }
    }

    /// After a successful execute, dispatch, undo, redo or abandon.
    pub(crate) fn record(&mut self, out: &Outcome, editor: &Editor) {
        let Some(s) = self.session.as_mut() else { return };
        let r = s.record(out, editor);
        self.done(r, editor);
    }

    /// After `Editor::begin_group`.
    pub(crate) fn begin(&mut self, label: &str, editor: &Editor) {
        let Some(s) = self.session.as_mut() else { return };
        let r = s.record_begin(label);
        self.done(r, editor);
    }

    /// After a successful `Editor::end_group`.
    pub(crate) fn end(&mut self, editor: &Editor) {
        let Some(s) = self.session.as_mut() else { return };
        let r = s.record_end(editor);
        self.done(r, editor);
    }

    /// After `Editor::barrier`.
    pub(crate) fn barrier(&mut self, editor: &Editor) {
        let Some(s) = self.session.as_mut() else { return };
        let r = s.record_barrier();
        self.done(r, editor);
    }

    /// Ends the session cleanly, deleting its directory.
    pub(crate) fn close(mut self) {
        if let Some(s) = self.session.take() {
            let _ = s.close();
        }
    }
}
