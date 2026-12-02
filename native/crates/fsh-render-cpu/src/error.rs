use core::fmt;

/// Everything the CPU renderer can refuse.
#[derive(Debug)]
pub enum RenderError {
    /// Acceleration structure build failed.
    Accel(fsh_accel::AccelError),
    /// Width or height is zero or too large.
    InvalidResolution { width: u32, height: u32 },
    /// Environment image size does not match its pixel count, or is empty.
    InvalidEnvironmentImage { width: u32, height: u32, pixels: usize },
    /// The local thread pool could not be created.
    ThreadPool(String),
}

impl fmt::Display for RenderError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Accel(e) => write!(f, "acceleration structure: {e}"),
            Self::InvalidResolution { width, height } => write!(f, "invalid resolution {width} x {height}"),
            Self::InvalidEnvironmentImage { width, height, pixels } => {
                write!(f, "environment image {width} x {height} does not match {pixels} pixels")
            }
            Self::ThreadPool(e) => write!(f, "thread pool: {e}"),
        }
    }
}

impl std::error::Error for RenderError {}

impl From<fsh_accel::AccelError> for RenderError {
    fn from(e: fsh_accel::AccelError) -> Self {
        Self::Accel(e)
    }
}

impl RenderError {
    /// Stable snake_case code.
    pub fn code(&self) -> &'static str {
        match self {
            Self::Accel(_) => "accel",
            Self::InvalidResolution { .. } => "invalid_resolution",
            Self::InvalidEnvironmentImage { .. } => "invalid_environment_image",
            Self::ThreadPool(_) => "thread_pool",
        }
    }
}

/// Result with `RenderError`.
pub type Result<T> = core::result::Result<T, RenderError>;
