//! Append-only JSONL command journal and its replay through the fsh-scene command bus.

use crate::error::{FormatError, Result};
use crate::json::to_canonical;
use crate::project::fingerprint;
use fsh_scene::{Command, Document, Editor, History};
use serde_json::{Map, Value};
use std::path::Path;

/// Value of the header line's `format` field.
pub const JOURNAL_FORMAT: &str = "formshot.journal";
/// Journal layout version.
pub const JOURNAL_VERSION: u64 = 1;

/// First line of a journal: which document the lines continue from.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct JournalHeader {
    /// File name (inside the session directory) of the origin document.
    pub origin: String,
    /// `fingerprint()` of the origin document.
    pub fingerprint: u64,
}

/// One journal line after the header.
#[derive(Clone, Debug, PartialEq)]
pub enum JournalEntry {
    /// A resolved command, by catalogue name, and whether it merged into the previous history entry.
    Command { command: Box<Command>, merged: bool },
    /// `Editor::undo`.
    Undo,
    /// `Editor::redo`.
    Redo,
    /// `Editor::begin_group`.
    Begin { label: String },
    /// `Editor::end_group`.
    End,
    /// `Editor::abandon_group`.
    Abandon,
    /// `Editor::barrier` (ends merging).
    Barrier,
    /// A background snapshot in `slot` holds the state after the first `at` entries.
    Cut { slot: usize, at: u64, fingerprint: u64 },
}

fn obj(t: &str) -> Map<String, Value> {
    let mut m = Map::new();
    m.insert("t".into(), Value::from(t));
    m
}

fn hex(v: u64) -> Value {
    Value::from(format!("{v:016x}"))
}

/// The header as one line (no newline).
pub fn header_line(h: &JournalHeader) -> String {
    let mut m = obj("origin");
    m.insert("format".into(), Value::from(JOURNAL_FORMAT));
    m.insert("version".into(), Value::from(JOURNAL_VERSION));
    m.insert("origin".into(), Value::from(h.origin.clone()));
    m.insert("fingerprint".into(), hex(h.fingerprint));
    to_canonical(&Value::Object(m), false)
}

/// An entry as one line (no newline).
pub fn entry_line(e: &JournalEntry) -> String {
    let m = match e {
        JournalEntry::Command { command, merged } => {
            let mut m = obj("cmd");
            let v = command.to_json();
            m.insert("name".into(), Value::from(command.name()));
            m.insert("args".into(), v.get("args").cloned().unwrap_or(Value::Null));
            m.insert("merged".into(), Value::from(*merged));
            m
        }
        JournalEntry::Undo => obj("undo"),
        JournalEntry::Redo => obj("redo"),
        JournalEntry::Begin { label } => {
            let mut m = obj("begin");
            m.insert("label".into(), Value::from(label.clone()));
            m
        }
        JournalEntry::End => obj("end"),
        JournalEntry::Abandon => obj("abandon"),
        JournalEntry::Barrier => obj("barrier"),
        JournalEntry::Cut { slot, at, fingerprint } => {
            let mut m = obj("cut");
            m.insert("slot".into(), Value::from(*slot as u64));
            m.insert("at".into(), Value::from(*at));
            m.insert("fingerprint".into(), hex(*fingerprint));
            m
        }
    };
    to_canonical(&Value::Object(m), false)
}

fn parse_hex(v: Option<&Value>) -> Option<u64> {
    v.and_then(Value::as_str).filter(|s| s.len() == 16).and_then(|s| u64::from_str_radix(s, 16).ok())
}

fn parse_entry(line: usize, v: &Value) -> Result<JournalEntry> {
    let t = v.get("t").and_then(Value::as_str).ok_or_else(|| FormatError::journal(line, "has no \"t\" field"))?;
    Ok(match t {
        "cmd" => {
            let name = v.get("name").and_then(Value::as_str).ok_or_else(|| FormatError::journal(line, "command has no name"))?;
            let command = Command::from_name_args(name, v.get("args").cloned().unwrap_or(Value::Null))
                .map_err(|e| FormatError::journal(line, e.to_string()))?;
            JournalEntry::Command {
                command: Box::new(command),
                merged: v.get("merged").and_then(Value::as_bool).unwrap_or(false),
            }
        }
        "undo" => JournalEntry::Undo,
        "redo" => JournalEntry::Redo,
        "begin" => JournalEntry::Begin { label: v.get("label").and_then(Value::as_str).unwrap_or("").to_string() },
        "end" => JournalEntry::End,
        "abandon" => JournalEntry::Abandon,
        "barrier" => JournalEntry::Barrier,
        "cut" => JournalEntry::Cut {
            slot: v
                .get("slot")
                .and_then(Value::as_u64)
                .filter(|s| (*s as usize) < crate::session::SNAPSHOT_SLOTS)
                .ok_or_else(|| FormatError::journal(line, "cut has no valid slot"))? as usize,
            at: v.get("at").and_then(Value::as_u64).ok_or_else(|| FormatError::journal(line, "cut has no position"))?,
            fingerprint: parse_hex(v.get("fingerprint")).ok_or_else(|| FormatError::journal(line, "cut has no fingerprint"))?,
        },
        other => return Err(FormatError::journal(line, format!("unknown line type {other:?}"))),
    })
}

/// A parsed journal.
#[derive(Clone, Debug, PartialEq)]
pub struct Journal {
    /// Origin header.
    pub header: JournalHeader,
    /// Entries in order (file line `i + 2` holds entry `i`).
    pub entries: Vec<JournalEntry>,
    /// True when the last line was cut short by a crash and was dropped.
    pub torn_tail: bool,
}

impl Journal {
    /// Parses journal bytes; a final line without a newline (a torn write) is dropped, any other bad line is an error.
    pub fn parse(bytes: &[u8]) -> Result<Journal> {
        let mut lines: Vec<&[u8]> = bytes.split(|b| *b == b'\n').collect();
        let torn_tail = !lines.last().is_none_or(|l| l.is_empty());
        lines.pop();
        let mut it = lines.into_iter().enumerate();
        let (_, first) = it.next().ok_or_else(|| FormatError::journal(1, "the journal has no header line"))?;
        let hv: Value = std::str::from_utf8(first)
            .ok()
            .and_then(|s| serde_json::from_str(s).ok())
            .ok_or_else(|| FormatError::journal(1, "header is not JSON"))?;
        if hv.get("t").and_then(Value::as_str) != Some("origin")
            || hv.get("format").and_then(Value::as_str) != Some(JOURNAL_FORMAT)
        {
            return Err(FormatError::journal(1, "is not a FormShot journal header"));
        }
        let ver = hv.get("version").and_then(Value::as_u64).unwrap_or(0);
        if ver != JOURNAL_VERSION {
            return Err(FormatError::journal(1, format!("journal version {ver} is not supported (this build reads {JOURNAL_VERSION})")));
        }
        let origin = hv
            .get("origin")
            .and_then(Value::as_str)
            .filter(|o| crate::zip::check_member_name(o).is_ok() && !o.contains('/'))
            .ok_or_else(|| FormatError::journal(1, "header has no valid origin file name"))?
            .to_string();
        let fp = parse_hex(hv.get("fingerprint")).ok_or_else(|| FormatError::journal(1, "header has no fingerprint"))?;
        let mut entries = Vec::new();
        for (i, l) in it {
            let line = i + 1;
            if l.is_empty() {
                continue;
            }
            let text = std::str::from_utf8(l).map_err(|_| FormatError::journal(line, "is not UTF-8"))?;
            let v: Value = serde_json::from_str(text).map_err(|e| FormatError::journal(line, format!("is not JSON ({e})")))?;
            entries.push(parse_entry(line, &v)?);
        }
        Ok(Journal { header: JournalHeader { origin, fingerprint: fp }, entries, torn_tail })
    }

    /// Reads and parses a journal file.
    pub fn read(path: &Path) -> Result<Journal> {
        let bytes = std::fs::read(path).map_err(|e| FormatError::io(path, e))?;
        Self::parse(&bytes)
    }

    /// Number of command entries.
    pub fn command_count(&self) -> usize {
        self.entries.iter().filter(|e| matches!(e, JournalEntry::Command { .. })).count()
    }
}

pub(crate) fn apply_entries(editor: &mut Editor, entries: &[JournalEntry], first_line: usize) -> Result<()> {
    for (i, e) in entries.iter().enumerate() {
        let line = first_line + i;
        let err = |e: fsh_scene::SceneError| FormatError::journal(line, e.to_string());
        match e {
            JournalEntry::Command { command, merged } => {
                let out = editor.execute((**command).clone()).map_err(err)?;
                if out.merged != *merged {
                    return Err(FormatError::journal(
                        line,
                        format!("{} merged={} on replay but merged={} when recorded", command.name(), out.merged, merged),
                    ));
                }
            }
            JournalEntry::Undo => {
                editor.undo().map_err(err)?;
            }
            JournalEntry::Redo => {
                editor.redo().map_err(err)?;
            }
            JournalEntry::Begin { label } => editor.begin_group(label),
            JournalEntry::End => editor.end_group().map_err(err)?,
            JournalEntry::Abandon => {
                editor.abandon_group().map_err(err)?;
            }
            JournalEntry::Barrier => editor.barrier(),
            JournalEntry::Cut { .. } => {}
        }
    }
    Ok(())
}

/// Replays every entry onto the origin document through the command bus, rebuilding the visible state and the undo
/// stack; refuses a base whose fingerprint differs from the header's. Open groups stay open.
pub fn replay_editor(journal: &Journal, base: Document) -> Result<Editor> {
    let fp = fingerprint(&base)?;
    if fp != journal.header.fingerprint {
        return Err(FormatError::journal(
            1,
            format!("the base document (fingerprint {fp:016x}) is not the journal origin ({:016x})", journal.header.fingerprint),
        ));
    }
    let mut editor = Editor::new(base);
    apply_entries(&mut editor, &journal.entries, 2)?;
    Ok(editor)
}

/// `replay_editor`, returning the document and its history.
pub fn replay(journal: &Journal, base: Document) -> Result<(Document, History)> {
    let editor = replay_editor(journal, base)?;
    let history = editor.history().clone();
    Ok((editor.into_document(), history))
}
