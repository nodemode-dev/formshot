use std::fmt;

/// Errors from building or editing acceleration structures.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum AccelError {
    /// Index buffer length is not a multiple of three.
    IndexCount(usize),
    /// More triangles or instances than a u32 index can address.
    TooLarge(usize),
    /// A transform or its inverse holds a non-finite entry.
    NonFiniteTransform,
    /// Instance index outside the scene.
    InstanceOutOfRange(usize),
}

/// Result with [`AccelError`].
pub type Result<T> = core::result::Result<T, AccelError>;

impl fmt::Display for AccelError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::IndexCount(n) => write!(f, "index count {n} is not a multiple of 3"),
            Self::TooLarge(n) => write!(f, "{n} elements exceed the u32 limit"),
            Self::NonFiniteTransform => write!(f, "transform has a non-finite entry"),
            Self::InstanceOutOfRange(i) => write!(f, "instance {i} is out of range"),
        }
    }
}

impl std::error::Error for AccelError {}
