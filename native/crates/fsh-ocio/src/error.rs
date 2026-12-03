use core::fmt;

/// Errors raised while reading a configuration or building a processor.
#[derive(Clone, Debug, PartialEq)]
pub enum OcioError {
    /// The YAML text did not parse; `line` counts from 1.
    Yaml { line: usize, message: String },
    /// The configuration parsed as YAML but is not a valid OpenColorIO configuration.
    Config { line: usize, message: String },
    /// A colour space, role or alias name that the configuration does not define.
    UnknownColourSpace(String),
    /// A display the configuration does not define.
    UnknownDisplay(String),
    /// A view the display does not offer.
    UnknownView { display: String, view: String },
    /// A look the configuration does not define.
    UnknownLook(String),
    /// A view transform the configuration does not define.
    UnknownViewTransform(String),
    /// A transform, style or option this evaluator refuses, with the reason.
    Unsupported(String),
    /// A LUT or other file that could not be found, read or parsed.
    File { path: String, message: String },
    /// A chain of colour space references that loops back on itself.
    Cycle(String),
}

impl fmt::Display for OcioError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Yaml { line, message } => write!(f, "YAML error on line {line}: {message}"),
            Self::Config { line, message } if *line > 0 => write!(f, "config error on line {line}: {message}"),
            Self::Config { message, .. } => write!(f, "config error: {message}"),
            Self::UnknownColourSpace(s) => write!(f, "unknown colour space: {s:?}"),
            Self::UnknownDisplay(s) => write!(f, "unknown display: {s:?}"),
            Self::UnknownView { display, view } => write!(f, "display {display:?} has no view {view:?}"),
            Self::UnknownLook(s) => write!(f, "unknown look: {s:?}"),
            Self::UnknownViewTransform(s) => write!(f, "unknown view transform: {s:?}"),
            Self::Unsupported(s) => write!(f, "unsupported: {s}"),
            Self::File { path, message } => write!(f, "{path}: {message}"),
            Self::Cycle(s) => write!(f, "colour space references loop through {s:?}"),
        }
    }
}

impl std::error::Error for OcioError {}

/// Result with `OcioError`.
pub type Result<T> = core::result::Result<T, OcioError>;

pub(crate) fn config_err<T>(line: usize, message: impl Into<String>) -> Result<T> {
    Err(OcioError::Config { line, message: message.into() })
}
