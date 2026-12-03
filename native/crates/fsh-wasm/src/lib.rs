//! WebAssembly binding (wasm-bindgen): the engine session (document, commands, undo) and the WebGPU viewport that
//! draws it into a canvas through fsh-render-gpu.

#[cfg(target_arch = "wasm32")]
mod check;
#[cfg(target_arch = "wasm32")]
mod look;
mod mirror;
mod ocio_window;
#[cfg(target_arch = "wasm32")]
mod present;
mod session;
mod textures;
#[cfg(target_arch = "wasm32")]
mod tracer;
#[cfg(target_arch = "wasm32")]
mod viewport;

pub use session::{decode_texture, Scene, Session};
#[cfg(target_arch = "wasm32")]
pub use check::{scene_check_class, CpuCheck};
#[cfg(target_arch = "wasm32")]
pub use viewport::{create_viewport, scene_refusals, GpuViewport};
use wasm_bindgen::prelude::*;

#[wasm_bindgen]
extern "C" {
    #[wasm_bindgen(js_namespace = console, js_name = error)]
    fn console_error(text: &str);
    #[cfg(target_arch = "wasm32")]
    #[wasm_bindgen(js_namespace = performance, js_name = now)]
    fn performance_now() -> f64;
}

#[cfg(target_arch = "wasm32")]
fn host_seconds() -> f64 {
    performance_now() / 1000.0
}

/// Gives the engine the host's monotonic clock (wasm32 has no `Instant`); a no-op natively.
pub(crate) fn install_clock() {
    #[cfg(target_arch = "wasm32")]
    fsh_commands::set_clock(host_seconds);
}

/// Sends Rust panics to the browser console before the module traps.
#[wasm_bindgen(start)]
pub fn start() {
    std::panic::set_hook(Box::new(|info| console_error(&format!("fsh-wasm panicked: {info}"))));
}

/// Every command the engine knows, as a JSON string.
#[wasm_bindgen]
pub fn catalogue() -> String {
    fsh_commands::catalogue()
}

/// Engine version.
#[wasm_bindgen]
pub fn version() -> String {
    fsh_commands::VERSION.to_string()
}
