/// A monotonic clock in seconds; only differences are used.
pub type Clock = fn() -> f64;

#[cfg(not(target_arch = "wasm32"))]
fn system_seconds() -> f64 {
    use std::sync::OnceLock;
    use std::time::Instant;
    static START: OnceLock<Instant> = OnceLock::new();
    START.get_or_init(Instant::now).elapsed().as_secs_f64()
}

#[cfg(target_arch = "wasm32")]
fn system_seconds() -> f64 {
    0.0
}

/// The platform clock: `Instant` natively; on wasm32 a clock that reads 0 until the host installs one with `Renderer::set_clock`.
pub fn default_clock() -> Clock {
    system_seconds
}
