use crate::command::{ChangeLevel, Command, MergeKey};
use crate::tx::UndoRecord;

#[derive(Clone, Debug)]
pub(crate) struct Step {
    pub(crate) command: Command,
    pub(crate) undo: UndoRecord,
    pub(crate) level: ChangeLevel,
}

#[derive(Clone, Debug)]
pub(crate) struct Entry {
    pub(crate) label: String,
    pub(crate) steps: Vec<Step>,
    pub(crate) merge: Option<MergeKey>,
    pub(crate) serial: u64,
}

impl Entry {
    pub(crate) fn level(&self) -> ChangeLevel {
        self.steps.iter().map(|s| s.level).max().unwrap_or_default()
    }
}

/// Undo and redo stacks with merging, nested groups and change counters. Not part of the document.
#[derive(Clone, Debug)]
pub struct History {
    pub(crate) entries: Vec<Entry>,
    pub(crate) cursor: usize,
    pub(crate) open: Option<Entry>,
    pub(crate) marks: Vec<usize>,
    pub(crate) merge_open: bool,
    pub(crate) changes: u64,
    pub(crate) saved_serial: u64,
    pub(crate) limit: usize,
}

impl Default for History {
    fn default() -> Self {
        Self::new()
    }
}

impl History {
    /// Empty history keeping up to 1000 steps.
    pub fn new() -> Self {
        Self {
            entries: Vec::new(),
            cursor: 0,
            open: None,
            marks: Vec::new(),
            merge_open: false,
            changes: 0,
            saved_serial: 0,
            limit: 1000,
        }
    }

    /// Changes the number of entries kept (at least 1); the oldest are dropped first.
    pub fn set_limit(&mut self, limit: usize) {
        self.limit = limit.max(1);
        self.trim();
    }

    /// Number of entries that can be undone.
    pub fn depth(&self) -> usize {
        self.cursor
    }

    /// Number of entries that can be redone.
    pub fn redo_depth(&self) -> usize {
        self.entries.len() - self.cursor
    }

    /// True when undo is possible.
    pub fn can_undo(&self) -> bool {
        self.open.is_none() && self.cursor > 0
    }

    /// True when redo is possible.
    pub fn can_redo(&self) -> bool {
        self.open.is_none() && self.cursor < self.entries.len()
    }

    /// Label of the entry undo would revert.
    pub fn undo_label(&self) -> Option<&str> {
        self.cursor.checked_sub(1).and_then(|i| self.entries.get(i)).map(|e| e.label.as_str())
    }

    /// Label of the entry redo would repeat.
    pub fn redo_label(&self) -> Option<&str> {
        self.entries.get(self.cursor).map(|e| e.label.as_str())
    }

    /// Labels of the undoable entries, oldest first.
    pub fn labels(&self) -> Vec<&str> {
        self.entries[..self.cursor].iter().map(|e| e.label.as_str()).collect()
    }

    /// Nesting depth of open groups.
    pub fn group_depth(&self) -> usize {
        self.marks.len()
    }

    /// Counter raised by every apply, undo, redo and abandon; never reset.
    pub fn change_counter(&self) -> u64 {
        self.changes
    }

    /// True when the document differs from the last `mark_saved` state.
    pub fn is_dirty(&self) -> bool {
        self.state_serial() != self.saved_serial || self.open.as_ref().is_some_and(|e| !e.steps.is_empty())
    }

    /// Records the current state as saved.
    pub fn mark_saved(&mut self) {
        self.saved_serial = self.state_serial();
    }

    /// Stops the next edit from merging into the previous one (end of a drag, a committed field).
    pub fn barrier(&mut self) {
        self.merge_open = false;
    }

    fn state_serial(&self) -> u64 {
        self.cursor.checked_sub(1).and_then(|i| self.entries.get(i)).map(|e| e.serial).unwrap_or(0)
    }

    fn trim(&mut self) {
        if self.entries.len() > self.limit {
            let drop = self.entries.len() - self.limit;
            let drop = drop.min(self.cursor);
            self.entries.drain(..drop);
            self.cursor -= drop;
        }
    }

    pub(crate) fn push(&mut self, step: Step, merge: Option<MergeKey>) -> bool {
        self.changes += 1;
        let serial = self.changes;
        if let Some(open) = self.open.as_mut() {
            open.steps.push(step);
            open.serial = serial;
            return false;
        }
        self.entries.truncate(self.cursor);
        if let Some(k) = merge {
            if self.merge_open {
                if let Some(last) = self.entries.last_mut() {
                    if last.merge == Some(k) && last.steps.len() == 1 {
                        let s = &mut last.steps[0];
                        s.command = step.command;
                        s.level = s.level.max(step.level);
                        last.serial = serial;
                        return true;
                    }
                }
            }
        }
        let label = step.command.name().to_string();
        self.entries.push(Entry { label, steps: vec![step], merge, serial });
        self.cursor = self.entries.len();
        self.merge_open = merge.is_some();
        self.trim();
        false
    }

    pub(crate) fn begin_group(&mut self, label: &str) {
        self.merge_open = false;
        if self.open.is_none() {
            self.open = Some(Entry { label: label.to_string(), steps: Vec::new(), merge: None, serial: self.changes });
        }
        let at = self.open.as_ref().map(|e| e.steps.len()).unwrap_or(0);
        self.marks.push(at);
    }

    pub(crate) fn commit_open(&mut self) {
        if let Some(entry) = self.open.take() {
            if !entry.steps.is_empty() {
                self.entries.truncate(self.cursor);
                self.entries.push(entry);
                self.cursor = self.entries.len();
                self.trim();
            }
        }
    }
}
