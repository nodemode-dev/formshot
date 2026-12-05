use std::fmt;

/// Why a farm operation failed; `code()` is stable, `Display` is a sentence for people. No variant ever holds the token.
#[derive(Debug)]
pub enum FarmError {
    /// A socket or file operation failed.
    Io(std::io::Error),
    /// The handshake failed: a wrong token, a reflected or replayed handshake, or a peer that is not a FormShot farm end.
    Handshake(String),
    /// A record or message broke the wire rules (bad tag, counter, size, kind or JSON).
    Protocol(String),
    /// A bundle could not be packed, read or unpacked.
    Bundle(String),
    /// The farm token is missing, unreadable or has unsafe permissions.
    Token(String),
    /// A worker could not render a job; `code` is the engine's error code when it has one.
    Render { code: String, message: String },
    /// The arguments do not fit (an address, a frame range, a name template).
    Invalid(String),
    /// The operation was cancelled.
    Cancelled,
    /// Not built yet (seam).
    Unsupported(&'static str),
}

impl FarmError {
    /// Stable snake_case code.
    pub fn code(&self) -> &str {
        match self {
            FarmError::Io(_) => "farm_io",
            FarmError::Handshake(_) => "farm_handshake",
            FarmError::Protocol(_) => "farm_protocol",
            FarmError::Bundle(_) => "farm_bundle",
            FarmError::Token(_) => "farm_token",
            FarmError::Render { code, .. } => code,
            FarmError::Invalid(_) => "invalid_arguments",
            FarmError::Cancelled => "cancelled",
            FarmError::Unsupported(_) => "unsupported",
        }
    }
}

impl fmt::Display for FarmError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            FarmError::Io(e) => write!(f, "{e}"),
            FarmError::Handshake(m) | FarmError::Protocol(m) | FarmError::Bundle(m) | FarmError::Token(m) | FarmError::Invalid(m) => {
                f.write_str(m)
            }
            FarmError::Render { message, .. } => f.write_str(message),
            FarmError::Cancelled => f.write_str("cancelled"),
            FarmError::Unsupported(what) => write!(f, "{what} is not built yet"),
        }
    }
}

impl std::error::Error for FarmError {}

impl From<std::io::Error> for FarmError {
    fn from(e: std::io::Error) -> Self {
        FarmError::Io(e)
    }
}

pub type Result<T> = std::result::Result<T, FarmError>;
