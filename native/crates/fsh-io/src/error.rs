use fsh_scene::SceneError;
use std::fmt;

/// Everything that can go wrong while reading or writing models and pictures.
#[derive(Debug)]
pub enum IoError {
    /// The operating system refused a read or write.
    Io(String),
    /// Neither the extension nor the content names a known format.
    UnknownFormat(String),
    /// The file uses a feature this reader does not support.
    Unsupported(String),
    /// The file is damaged or does not follow its format.
    Malformed(String),
    /// The data is well formed but not usable (NaN values, indices out of range).
    InvalidData(String),
    /// A file the model refers to could not be found or read.
    MissingSibling(String),
    /// A referenced file lies outside the model's own folder.
    OutsideFolder(String),
    /// The watch's cancel flag was raised.
    Cancelled,
    /// The scene layer refused the result.
    Scene(SceneError),
}

impl IoError {
    /// Stable snake_case code for scripting and the UI.
    pub fn code(&self) -> &'static str {
        match self {
            IoError::Io(_) => "io",
            IoError::UnknownFormat(_) => "unknown_format",
            IoError::Unsupported(_) => "unsupported",
            IoError::Malformed(_) => "malformed",
            IoError::InvalidData(_) => "invalid_data",
            IoError::MissingSibling(_) => "missing_sibling",
            IoError::OutsideFolder(_) => "outside_folder",
            IoError::Cancelled => "cancelled",
            IoError::Scene(_) => "scene",
        }
    }
}

impl fmt::Display for IoError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            IoError::Io(s) => write!(f, "could not read or write the file: {s}"),
            IoError::UnknownFormat(s) => write!(f, "unknown file format: {s}"),
            IoError::Unsupported(s) => write!(f, "not supported: {s}"),
            IoError::Malformed(s) => write!(f, "the file is damaged: {s}"),
            IoError::InvalidData(s) => write!(f, "invalid data: {s}"),
            IoError::MissingSibling(s) => write!(f, "a referenced file is missing: {s}"),
            IoError::OutsideFolder(s) => write!(f, "refused a file outside the model's folder: {s}"),
            IoError::Cancelled => write!(f, "cancelled"),
            IoError::Scene(e) => write!(f, "{e}"),
        }
    }
}

impl std::error::Error for IoError {}

impl From<std::io::Error> for IoError {
    fn from(e: std::io::Error) -> Self {
        IoError::Io(e.to_string())
    }
}

impl From<SceneError> for IoError {
    fn from(e: SceneError) -> Self {
        IoError::Scene(e)
    }
}

/// Result with an [`IoError`].
pub type Result<T> = std::result::Result<T, IoError>;

pub(crate) fn malformed<T>(msg: impl Into<String>) -> Result<T> {
    Err(IoError::Malformed(msg.into()))
}
