use std::fmt;
use std::path::PathBuf;

/// Why Open Image Denoise could not be used; every failure of the library ends here, never in a panic.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum OidnError {
    /// No library was found in any of the searched places.
    Missing { searched: Vec<PathBuf> },
    /// The library was found but could not be loaded.
    Load { path: PathBuf, message: String },
    /// The library lacks a function FormShot needs.
    Symbol { name: String, message: String },
    /// The library answered an error code (OIDN's numbering) with its message.
    Library { code: i32, message: String },
    /// The input does not describe a picture the denoiser can take.
    Input(String),
}

impl OidnError {
    /// Short machine name of the kind of failure.
    pub fn code(&self) -> &'static str {
        match self {
            OidnError::Missing { .. } => "oidn_missing",
            OidnError::Load { .. } => "oidn_load",
            OidnError::Symbol { .. } => "oidn_symbol",
            OidnError::Library { code: 4, .. } => "oidn_out_of_memory",
            OidnError::Library { code: 5, .. } => "oidn_unsupported_hardware",
            OidnError::Library { .. } => "oidn_library",
            OidnError::Input(_) => "oidn_input",
        }
    }

    pub(crate) fn library(code: i32, message: impl Into<String>) -> Self {
        OidnError::Library { code, message: message.into() }
    }
}

fn code_name(code: i32) -> &'static str {
    match code {
        1 => "unknown error",
        2 => "invalid argument",
        3 => "invalid operation",
        4 => "out of memory",
        5 => "unsupported hardware",
        6 => "cancelled",
        _ => "error",
    }
}

impl fmt::Display for OidnError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            OidnError::Missing { searched } => {
                write!(f, "Open Image Denoise is not installed (./formshot oidn or POST /api/denoise/oidn/fetch installs it); searched ")?;
                let list: Vec<String> = searched.iter().map(|p| p.display().to_string()).collect();
                write!(f, "{}", if list.is_empty() { "nothing".to_string() } else { list.join(", ") })
            }
            OidnError::Load { path, message } => write!(f, "Open Image Denoise at {} could not be loaded: {message}", path.display()),
            OidnError::Symbol { name, message } => write!(f, "the Open Image Denoise library has no {name} ({message})"),
            OidnError::Library { code, message } => {
                if message.is_empty() {
                    write!(f, "Open Image Denoise failed: {}", code_name(*code))
                } else {
                    write!(f, "Open Image Denoise failed ({}): {message}", code_name(*code))
                }
            }
            OidnError::Input(m) => write!(f, "{m}"),
        }
    }
}

impl std::error::Error for OidnError {}

/// Result of every fallible call of this crate.
pub type Result<T> = std::result::Result<T, OidnError>;
