use core::fmt;

use crate::refusals::Refusal;

/// Everything the GPU engine can refuse or fail with.
#[derive(Debug)]
pub enum GpuError {
    /// No adapter was found, or none was usable; each entry names an adapter and why it was refused.
    NoAdapter(Vec<String>),
    /// The device could not be opened.
    Device(String),
    /// The device was lost; results after this point are discarded.
    DeviceLost(String),
    /// The snapshot uses something the GPU path does not run, or does not fit the device.
    Refused(Vec<Refusal>),
    /// Building the acceleration structures failed.
    Accel(fsh_accel::AccelError),
    /// A shader source could not be assembled or compiled.
    Shader(String),
    /// Reading results back from the device failed.
    Readback(String),
    /// Width or height is zero or above the limit.
    InvalidResolution { width: u32, height: u32 },
}

impl fmt::Display for GpuError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::NoAdapter(r) if r.is_empty() => write!(f, "no GPU adapter was found"),
            Self::NoAdapter(r) => write!(f, "no usable GPU adapter: {}", r.join("; ")),
            Self::Device(e) => write!(f, "the GPU device could not be opened: {e}"),
            Self::DeviceLost(e) => write!(f, "the GPU device was lost: {e}"),
            Self::Refused(r) => {
                let list: Vec<String> = r.iter().map(|x| x.to_string()).collect();
                write!(f, "the GPU engine refuses this scene: {}", list.join("; "))
            }
            Self::Accel(e) => write!(f, "acceleration structure: {e}"),
            Self::Shader(e) => write!(f, "shader: {e}"),
            Self::Readback(e) => write!(f, "readback: {e}"),
            Self::InvalidResolution { width, height } => write!(f, "invalid resolution {width} x {height}"),
        }
    }
}

impl std::error::Error for GpuError {}

impl From<fsh_accel::AccelError> for GpuError {
    fn from(e: fsh_accel::AccelError) -> Self {
        Self::Accel(e)
    }
}

impl GpuError {
    /// Stable snake_case code.
    pub fn code(&self) -> &'static str {
        match self {
            Self::NoAdapter(_) => "no_adapter",
            Self::Device(_) => "device",
            Self::DeviceLost(_) => "device_lost",
            Self::Refused(_) => "refused",
            Self::Accel(_) => "accel",
            Self::Shader(_) => "shader",
            Self::Readback(_) => "readback",
            Self::InvalidResolution { .. } => "invalid_resolution",
        }
    }
}

/// Result with `GpuError`.
pub type Result<T> = core::result::Result<T, GpuError>;
