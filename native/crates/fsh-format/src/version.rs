use crate::error::{FormatError, Result};
use core::fmt;
use serde_json::Value;
use std::collections::BTreeMap;

/// A semantic version `major.minor.patch`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Version {
    /// Incompatible layout changes.
    pub major: u32,
    /// Additive changes older readers may ignore.
    pub minor: u32,
    /// Fixes that change nothing in the layout.
    pub patch: u32,
}

impl Version {
    /// Builds a version.
    pub const fn new(major: u32, minor: u32, patch: u32) -> Self {
        Self { major, minor, patch }
    }

    /// Parses `major.minor.patch` (pre-release and build suffixes are refused).
    pub fn parse(s: &str) -> Option<Self> {
        let mut it = s.split('.');
        let mut part = || -> Option<u32> {
            let p = it.next()?;
            if p.is_empty() || p.len() > 9 || !p.bytes().all(|b| b.is_ascii_digit()) {
                return None;
            }
            p.parse().ok()
        };
        let v = Self::new(part()?, part()?, part()?);
        if it.next().is_some() {
            return None;
        }
        Some(v)
    }
}

impl fmt::Display for Version {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}.{}.{}", self.major, self.minor, self.patch)
    }
}

/// The project container version this build writes.
pub const FORMAT_VERSION: Version = Version::new(1, 0, 0);

/// The JSON members a migration may rewrite before the document is built.
#[derive(Debug)]
pub struct MigrationInput<'a> {
    /// `manifest.json`.
    pub manifest: &'a mut Value,
    /// `scene.json`.
    pub scene: &'a mut Value,
    /// Material members by key.
    pub materials: &'a mut BTreeMap<u64, Value>,
}

/// One step that upgrades files written with minor version `from_minor` (and older) of the current major;
/// `from_minor` is always below the current minor.
#[derive(Clone, Copy, Debug)]
pub struct Migration {
    /// Files whose minor version is at most this run the step.
    pub from_minor: u32,
    /// Shown in the load report.
    pub describe: &'static str,
    /// The rewrite.
    pub apply: fn(&mut MigrationInput<'_>) -> core::result::Result<(), String>,
}

/// Migrations for the current major, oldest first. Version 1.0.0 is the first layout, so none exist yet.
pub const MIGRATIONS: &[Migration] = &[];

/// Decides whether a file version is readable and runs the migrations it needs; returns their descriptions.
pub(crate) fn admit(found: Version, input: &mut MigrationInput<'_>) -> Result<Vec<String>> {
    if found.major != FORMAT_VERSION.major {
        return Err(FormatError::UnsupportedVersion { found: found.to_string(), supported: FORMAT_VERSION.to_string() });
    }
    let mut done = Vec::new();
    for m in MIGRATIONS.iter().filter(|m| found.minor <= m.from_minor) {
        (m.apply)(input).map_err(|e| FormatError::Document(format!("migration \"{}\" failed: {e}", m.describe)))?;
        done.push(m.describe.to_string());
    }
    Ok(done)
}
