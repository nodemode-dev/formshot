use core::fmt;
use fsh_scene::SceneError;

/// Errors raised while saving, loading, journalling or recovering.
#[derive(Clone, Debug, PartialEq)]
pub enum FormatError {
    /// A file system operation failed.
    Io { path: String, message: String },
    /// The bytes are not a ZIP archive.
    NotZip(String),
    /// The ZIP structure is damaged or uses a feature FormShot does not accept.
    Container(String),
    /// One archive member is missing, damaged or inconsistent.
    Member { member: String, reason: String },
    /// The file was written by a format version this build cannot read.
    UnsupportedVersion { found: String, supported: String },
    /// The document inside is inconsistent.
    Document(String),
    /// A journal line is damaged or cannot be replayed.
    Journal { line: usize, reason: String },
    /// A session directory, lock or snapshot problem.
    Session(String),
}

impl FormatError {
    /// Stable machine code for the error kind.
    pub fn code(&self) -> &'static str {
        match self {
            Self::Io { .. } => "io",
            Self::NotZip(_) => "not_zip",
            Self::Container(_) => "container",
            Self::Member { .. } => "member",
            Self::UnsupportedVersion { .. } => "unsupported_version",
            Self::Document(_) => "document",
            Self::Journal { .. } => "journal",
            Self::Session(_) => "session",
        }
    }

    pub(crate) fn io(path: &std::path::Path, e: std::io::Error) -> Self {
        Self::Io { path: path.display().to_string(), message: e.to_string() }
    }

    pub(crate) fn member(member: &str, reason: impl Into<String>) -> Self {
        Self::Member { member: member.to_string(), reason: reason.into() }
    }

    pub(crate) fn container(reason: impl Into<String>) -> Self {
        Self::Container(reason.into())
    }

    pub(crate) fn journal(line: usize, reason: impl Into<String>) -> Self {
        Self::Journal { line, reason: reason.into() }
    }
}

impl fmt::Display for FormatError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Io { path, message } => write!(f, "{path}: {message}"),
            Self::NotZip(r) => write!(f, "not a FormShot project (not a ZIP archive): {r}"),
            Self::Container(r) => write!(f, "damaged project archive: {r}"),
            Self::Member { member, reason } => write!(f, "project member {member}: {reason}"),
            Self::UnsupportedVersion { found, supported } => write!(
                f,
                "the project uses format version {found}, which this FormShot cannot read (it reads {supported})"
            ),
            Self::Document(r) => write!(f, "the project's document is inconsistent: {r}"),
            Self::Journal { line, reason } => write!(f, "journal line {line}: {reason}"),
            Self::Session(r) => write!(f, "session: {r}"),
        }
    }
}

impl std::error::Error for FormatError {}

impl From<SceneError> for FormatError {
    fn from(e: SceneError) -> Self {
        Self::Document(e.to_string())
    }
}

/// Result with `FormatError`.
pub type Result<T> = core::result::Result<T, FormatError>;
