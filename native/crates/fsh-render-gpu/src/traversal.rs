use fsh_render_cpu::Stats;

/// Environment variable that forces the traversal for testing: `software`, `hardware` or `auto`. It wins over
/// `RendererOptions::traversal`.
pub const TRAVERSAL_ENV: &str = "FORMSHOT_GPU_TRAVERSAL";

/// Which traversal a renderer is asked to use.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub enum TraversalMode {
    /// Hardware ray queries when the adapter offers them and the scene's structures build, else the software BVH.
    #[default]
    Auto,
    /// Always the software BVH traversal.
    Software,
    /// Hardware ray queries; falls back to software with a note when they are missing or the structures fail.
    Hardware,
}

impl TraversalMode {
    /// Parses `auto`, `software` or `hardware` (case ignored).
    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_ascii_lowercase().as_str() {
            "auto" | "automatic" => Some(Self::Auto),
            "software" | "sw" | "bvh" => Some(Self::Software),
            "hardware" | "hw" | "rayquery" | "ray_query" => Some(Self::Hardware),
            _ => None,
        }
    }

    /// Lower-case name.
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Auto => "auto",
            Self::Software => "software",
            Self::Hardware => "hardware",
        }
    }

    /// The mode in force for an option value: `TRAVERSAL_ENV` when it is set to a known value, else the option. Returns
    /// the mode, where it came from (`environment`, `option` or `automatic`) and a note when the variable was ignored.
    pub fn resolve(option: Self) -> (Self, &'static str, Option<String>) {
        let from = if option == Self::Auto { "automatic" } else { "option" };
        match std::env::var(TRAVERSAL_ENV) {
            Ok(v) if v.trim().is_empty() => (option, from, None),
            Ok(v) => match Self::parse(&v) {
                Some(m) => (m, "environment", None),
                None => (option, from, Some(format!("{TRAVERSAL_ENV}={v} is not software, hardware or auto and was ignored"))),
            },
            Err(_) => (option, from, None),
        }
    }
}

/// The traversal a kernel runs.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub enum Traversal {
    /// The flattened two-level BVH in storage buffers.
    #[default]
    Software,
    /// Ray queries against hardware acceleration structures.
    Hardware,
}

impl Traversal {
    /// Lower-case name.
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Software => "software",
            Self::Hardware => "hardware",
        }
    }
}

/// Which traversal a renderer runs and why, for the engine to show.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct TraversalReport {
    /// What was asked for.
    pub requested: TraversalMode,
    /// Where the request came from: `automatic`, `option` or `environment`.
    pub source: &'static str,
    /// What runs.
    pub active: Traversal,
    /// One sentence on why.
    pub reason: String,
    /// True when hardware traversal was wanted (asked for, or automatic on an adapter with ray queries) but the
    /// software traversal runs; `reason` says what failed.
    pub fallback: bool,
    /// The acceleration structures, while hardware traversal runs.
    pub accel: Option<AccelReport>,
}

/// The renderer's statistics with the traversal in use.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct GpuStats {
    /// The statistics shared with the CPU engine.
    pub base: Stats,
    /// Traversal in use.
    pub traversal: Traversal,
    /// Why that traversal.
    pub traversal_reason: String,
    /// The acceleration structures, while hardware traversal runs.
    pub accel: Option<AccelReport>,
}

/// What the hardware acceleration structures hold and what their last update did.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct AccelReport {
    /// Bottom-level structures (one per unique non-empty mesh).
    pub meshes: u32,
    /// Instances in the top-level structure.
    pub instances: u32,
    /// Bottom-level structures built by the last update.
    pub blas_built: u32,
    /// Bottom-level structures kept from earlier updates by the last update.
    pub blas_reused: u32,
    /// The last update rebuilt the top level only (transforms, masks or tints changed).
    pub top_only: bool,
    /// Updates since the structures were first built (the first build counts).
    pub updates: u32,
    /// Top-level rebuilds without any bottom-level build since the first build.
    pub top_updates: u32,
    /// Wall time of the last update, recording to completion on the device, in seconds.
    pub seconds: f64,
}
