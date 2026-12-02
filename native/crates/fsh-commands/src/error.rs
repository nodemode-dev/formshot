use std::fmt;

/// Why a dispatch failed; `code()` is stable, `Display` is a sentence for people.
#[derive(Clone, Debug, PartialEq)]
pub enum EngineError {
    /// No command of that name (neither in the catalogue nor an alias).
    UnknownCommand(String),
    /// The arguments are not JSON, or do not fit the command.
    InvalidArguments(String),
    /// The document refused the command.
    Scene { code: &'static str, message: String },
    /// Reading or writing a model or picture failed.
    Io { code: &'static str, message: String },
    /// Loading or saving a project failed.
    Format { code: &'static str, message: String },
    /// The renderer could not be built or changed.
    Render { code: &'static str, message: String },
    /// The command needs something the session does not have (no document path, no frame yet).
    State(String),
    /// A file could not be read or written.
    File(String),
}

impl EngineError {
    /// Stable snake_case code.
    pub fn code(&self) -> &'static str {
        match self {
            EngineError::UnknownCommand(_) => "unknown_command",
            EngineError::InvalidArguments(_) => "invalid_arguments",
            EngineError::Scene { code, .. }
            | EngineError::Io { code, .. }
            | EngineError::Format { code, .. }
            | EngineError::Render { code, .. } => code,
            EngineError::State(_) => "invalid_state",
            EngineError::File(_) => "file",
        }
    }

    pub(crate) fn args(msg: impl Into<String>) -> Self {
        EngineError::InvalidArguments(msg.into())
    }

    pub(crate) fn state(msg: impl Into<String>) -> Self {
        EngineError::State(msg.into())
    }
}

impl fmt::Display for EngineError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            EngineError::UnknownCommand(n) => write!(f, "unknown command \"{n}\""),
            EngineError::InvalidArguments(m) | EngineError::State(m) | EngineError::File(m) => f.write_str(m),
            EngineError::Scene { message, .. }
            | EngineError::Io { message, .. }
            | EngineError::Format { message, .. }
            | EngineError::Render { message, .. } => f.write_str(message),
        }
    }
}

impl std::error::Error for EngineError {}

impl From<fsh_scene::SceneError> for EngineError {
    fn from(e: fsh_scene::SceneError) -> Self {
        match e {
            fsh_scene::SceneError::UnknownCommand(n) => EngineError::UnknownCommand(n),
            e => EngineError::Scene { code: e.code(), message: e.to_string() },
        }
    }
}

impl From<fsh_io::IoError> for EngineError {
    fn from(e: fsh_io::IoError) -> Self {
        EngineError::Io { code: e.code(), message: e.to_string() }
    }
}

impl From<fsh_format::FormatError> for EngineError {
    fn from(e: fsh_format::FormatError) -> Self {
        EngineError::Format { code: e.code(), message: e.to_string() }
    }
}

impl From<fsh_render_cpu::RenderError> for EngineError {
    fn from(e: fsh_render_cpu::RenderError) -> Self {
        EngineError::Render { code: e.code(), message: e.to_string() }
    }
}

impl From<fsh_core::CoreError> for EngineError {
    fn from(e: fsh_core::CoreError) -> Self {
        EngineError::InvalidArguments(e.to_string())
    }
}

/// Engine result.
pub type Result<T> = std::result::Result<T, EngineError>;
