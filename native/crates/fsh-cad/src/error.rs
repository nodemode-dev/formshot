use fsh_io::IoError;
use std::fmt;

/// Everything that can go wrong between FormShot and the CAD worker.
#[derive(Debug, Clone, PartialEq)]
pub enum CadError {
    /// No worker program was found; the text says where FormShot looked.
    Missing(String),
    /// The worker could not be started.
    Start(String),
    /// The worker stopped while FormShot waited for an answer.
    Exited(String),
    /// The worker did not answer in time and was stopped.
    Timeout(String),
    /// The worker answered with something that is not the protocol.
    Protocol(String),
    /// The worker reported an error for a request.
    Worker(String),
    /// The file could not be used (wrong extension, unreadable, no geometry).
    File(String),
    /// The watch's cancel flag was raised; the worker was stopped.
    Cancelled,
}

impl CadError {
    /// Stable snake_case code for scripting and the UI.
    pub fn code(&self) -> &'static str {
        match self {
            CadError::Missing(_) => "cad_worker_missing",
            CadError::Start(_) => "cad_worker_start",
            CadError::Exited(_) => "cad_worker_exited",
            CadError::Timeout(_) => "cad_worker_timeout",
            CadError::Protocol(_) => "cad_worker_protocol",
            CadError::Worker(_) => "cad_worker_error",
            CadError::File(_) => "cad_file",
            CadError::Cancelled => "cancelled",
        }
    }
}

impl fmt::Display for CadError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            CadError::Missing(s) => write!(f, "the CAD worker is not installed: {s}"),
            CadError::Start(s) => write!(f, "the CAD worker could not be started: {s}"),
            CadError::Exited(s) => write!(f, "the CAD worker stopped: {s}"),
            CadError::Timeout(s) => write!(f, "the CAD worker did not answer in time: {s}"),
            CadError::Protocol(s) => write!(f, "the CAD worker answered outside its protocol: {s}"),
            CadError::Worker(s) => write!(f, "the CAD worker reported: {s}"),
            CadError::File(s) => write!(f, "{s}"),
            CadError::Cancelled => write!(f, "cancelled"),
        }
    }
}

impl std::error::Error for CadError {}

impl From<CadError> for IoError {
    fn from(e: CadError) -> Self {
        match e {
            CadError::Cancelled => IoError::Cancelled,
            CadError::Missing(_) => IoError::Unsupported(e.to_string()),
            CadError::File(s) => IoError::InvalidData(s),
            CadError::Worker(_) => IoError::Malformed(e.to_string()),
            other => IoError::Io(other.to_string()),
        }
    }
}

/// Result with a [`CadError`].
pub type Result<T> = std::result::Result<T, CadError>;
