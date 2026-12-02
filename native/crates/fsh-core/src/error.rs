use core::fmt;

/// Errors raised by fsh-core.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum CoreError {
    /// A matrix or transform has no inverse.
    SingularMatrix,
    /// A geometric construction had no defined result.
    Degenerate(&'static str),
    /// A length unit name was not recognised.
    UnknownUnit(String),
    /// A document key string did not parse.
    ParseKey(String),
    /// A colour string did not parse.
    ParseColor(String),
}

impl fmt::Display for CoreError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::SingularMatrix => write!(f, "matrix is singular"),
            Self::Degenerate(what) => write!(f, "degenerate input: {what}"),
            Self::UnknownUnit(s) => write!(f, "unknown length unit: {s:?}"),
            Self::ParseKey(s) => write!(f, "invalid key: {s:?}"),
            Self::ParseColor(s) => write!(f, "invalid colour: {s:?}"),
        }
    }
}

impl std::error::Error for CoreError {}

/// Result with `CoreError`.
pub type Result<T> = core::result::Result<T, CoreError>;
