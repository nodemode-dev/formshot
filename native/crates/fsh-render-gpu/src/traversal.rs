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
