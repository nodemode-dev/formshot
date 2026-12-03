use crate::command::{ChangeLevel, Command};
use crate::document::Document;
use crate::error::{Result, SceneError};
use crate::history::{History, Step};
use crate::selection::Selection;
use crate::snapshot::{flatten, RenderSnapshot};
use crate::tx::Tx;
use serde_json::Value;
use std::sync::Arc;

/// Result of an apply, undo, redo or abandon.
#[derive(Clone, Debug, PartialEq)]
pub struct Outcome {
    /// Command name, or history.undo / history.redo / history.abandon.
    pub name: String,
    /// What the renderer must invalidate.
    pub level: ChangeLevel,
    /// Raw keys created by the command (node ids first; for camera.add, the new index).
    pub created: Vec<u64>,
    /// True when the command merged into the previous history entry.
    pub merged: bool,
    /// The resolved command as stored in history (journal this, not the input).
    pub command: Option<Command>,
}

/// The command bus: owns the document, its history and the selection. The only way to change a document.
#[derive(Clone, Debug, Default)]
pub struct Editor {
    doc: Document,
    history: History,
    selection: Selection,
    time: Option<f32>,
}

impl Editor {
    /// Bus over a document with empty history.
    pub fn new(doc: Document) -> Self {
        Self { doc, history: History::new(), selection: Selection::new(), time: None }
    }

    /// Bus over a document with an existing history (journal replay, recovery); the selection starts empty.
    pub fn from_parts(doc: Document, history: History) -> Self {
        Self { doc, history, selection: Selection::new(), time: None }
    }

    /// The document.
    pub fn document(&self) -> &Document {
        &self.doc
    }

    /// The history.
    pub fn history(&self) -> &History {
        &self.history
    }

    /// History settings and save marks.
    pub fn history_mut(&mut self) -> &mut History {
        &mut self.history
    }

    /// The selection.
    pub fn selection(&self) -> &Selection {
        &self.selection
    }

    /// The selection, for picking.
    pub fn selection_mut(&mut self) -> (&mut Selection, &Document) {
        (&mut self.selection, &self.doc)
    }

    /// Replaces the document (open or new), clearing history and selection.
    pub fn replace_document(&mut self, doc: Document) {
        self.doc = doc;
        self.history = History::new();
        self.selection.clear();
    }

    /// Consumes the bus, returning the document.
    pub fn into_document(self) -> Document {
        self.doc
    }

    /// Immutable render view of the current document, evaluated at the editor's time when one is set and the
    /// document moves.
    pub fn snapshot(&self) -> Arc<RenderSnapshot> {
        match self.time {
            Some(t) if self.doc.d.animation.moves() => {
                let doc = &self.doc;
                crate::motion::flatten_frame(&|s| crate::animation::evaluate(doc, s), t, doc.d.animation.rate(), &doc.d.render.motion_blur)
            }
            _ => flatten(&self.doc),
        }
    }

    /// Sets the time, in seconds, the snapshot shows; `None` shows the stored values. The document is not changed.
    pub fn set_time(&mut self, t: Option<f32>) {
        self.time = t.filter(|t| t.is_finite());
    }

    /// The time the snapshot shows.
    pub fn time(&self) -> Option<f32> {
        self.time
    }

    /// The document as the snapshot shows it: evaluated at the editor's time when one is set and it moves.
    pub fn evaluated(&self) -> std::borrow::Cow<'_, Document> {
        match self.time {
            Some(t) if self.doc.d.animation.moves() => std::borrow::Cow::Owned(crate::animation::evaluate(&self.doc, t)),
            _ => std::borrow::Cow::Borrowed(&self.doc),
        }
    }

    /// Validates, resolves and applies a command, recording it in history.
    pub fn execute(&mut self, mut cmd: Command) -> Result<Outcome> {
        cmd.resolve(&mut self.doc)?;
        let mut tx = Tx::new(&mut self.doc);
        let applied = match cmd.apply(&mut tx) {
            Ok(a) => a,
            Err(e) => {
                tx.rollback();
                return Err(e);
            }
        };
        let undo = tx.finish();
        let merge = cmd.merge_key();
        let name = cmd.name().to_string();
        let merged = self.history.push(Step { command: cmd.clone(), undo, level: applied.level }, merge);
        self.selection.prune(&self.doc);
        Ok(Outcome { name, level: applied.level, created: applied.created, merged, command: Some(cmd) })
    }

    /// Parses and executes a command by name.
    pub fn dispatch(&mut self, name: &str, args: Value) -> Result<Outcome> {
        self.execute(Command::from_name_args(name, args)?)
    }

    /// Reverts the last entry.
    pub fn undo(&mut self) -> Result<Outcome> {
        if self.history.open.is_some() {
            return Err(SceneError::GroupOpen);
        }
        if self.history.cursor == 0 {
            return Err(SceneError::NothingToUndo);
        }
        self.history.cursor -= 1;
        let entry = &mut self.history.entries[self.history.cursor];
        for step in entry.steps.iter_mut().rev() {
            self.doc.restore(std::mem::take(&mut step.undo));
        }
        let level = entry.level();
        self.history.changes += 1;
        self.history.merge_open = false;
        self.selection.prune(&self.doc);
        Ok(Outcome { name: "history.undo".into(), level, created: Vec::new(), merged: false, command: None })
    }

    /// Repeats the next entry, recreating the same ids.
    pub fn redo(&mut self) -> Result<Outcome> {
        if self.history.open.is_some() {
            return Err(SceneError::GroupOpen);
        }
        if self.history.cursor >= self.history.entries.len() {
            return Err(SceneError::NothingToRedo);
        }
        let entry = &mut self.history.entries[self.history.cursor];
        let mut done = 0;
        let mut failure = None;
        for step in entry.steps.iter_mut() {
            let mut tx = Tx::new(&mut self.doc);
            match step.command.apply(&mut tx) {
                Ok(_) => {
                    step.undo = tx.finish();
                    done += 1;
                }
                Err(e) => {
                    tx.rollback();
                    failure = Some(e);
                    break;
                }
            }
        }
        if let Some(e) = failure {
            for step in entry.steps[..done].iter_mut().rev() {
                self.doc.restore(std::mem::take(&mut step.undo));
            }
            return Err(e);
        }
        let level = entry.level();
        self.history.cursor += 1;
        self.history.changes += 1;
        self.history.merge_open = false;
        self.selection.prune(&self.doc);
        Ok(Outcome { name: "history.redo".into(), level, created: Vec::new(), merged: false, command: None })
    }

    /// Opens a (possibly nested) group; everything until the matching `end_group` undoes as one step.
    pub fn begin_group(&mut self, label: &str) {
        self.history.begin_group(label);
    }

    /// Closes the innermost group; closing the outermost commits it as one entry.
    pub fn end_group(&mut self) -> Result<()> {
        if self.history.marks.pop().is_none() {
            return Err(SceneError::NoOpenGroup);
        }
        if self.history.marks.is_empty() {
            self.history.commit_open();
        }
        self.history.merge_open = false;
        Ok(())
    }

    /// Reverts everything since the innermost group began and closes it; nothing of it reaches redo.
    pub fn abandon_group(&mut self) -> Result<Outcome> {
        let mark = self.history.marks.pop().ok_or(SceneError::NoOpenGroup)?;
        let mut level = ChangeLevel::None;
        if let Some(open) = self.history.open.as_mut() {
            let tail: Vec<Step> = open.steps.drain(mark.min(open.steps.len())..).collect();
            for step in tail.into_iter().rev() {
                level = level.max(step.level);
                self.doc.restore(step.undo);
            }
        }
        if self.history.marks.is_empty() {
            self.history.commit_open();
        }
        self.history.changes += 1;
        self.history.merge_open = false;
        self.selection.prune(&self.doc);
        Ok(Outcome { name: "history.abandon".into(), level, created: Vec::new(), merged: false, command: None })
    }

    /// Ends merging of continuous edits (call when a drag ends or a field is committed).
    pub fn barrier(&mut self) {
        self.history.barrier();
    }
}
