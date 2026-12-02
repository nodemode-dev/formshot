//! WebAssembly binding (wasm-bindgen): the engine session (document, commands, undo) and the WebGPU viewport that
//! draws it into a canvas through fsh-render-gpu.

mod mirror;
#[cfg(target_arch = "wasm32")]
mod present;
mod session;
#[cfg(target_arch = "wasm32")]
mod tracer;
#[cfg(target_arch = "wasm32")]
mod viewport;

pub use session::{Scene, Session};
#[cfg(target_arch = "wasm32")]
pub use viewport::{create_viewport, scene_refusals, GpuViewport};
use wasm_bindgen::prelude::*;

#[wasm_bindgen]
extern "C" {
    #[wasm_bindgen(js_namespace = console, js_name = error)]
    fn console_error(text: &str);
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
