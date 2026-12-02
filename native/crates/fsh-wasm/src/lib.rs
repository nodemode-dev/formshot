//! WebAssembly binding (wasm-bindgen): `catalogue()` and `Session.dispatch(name, args_json)`. The renderer runs on the
//! calling thread here: progressive passes happen inside `render.status` and `render.frame` calls.

use fsh_commands::{Engine, EngineOptions};
use wasm_bindgen::prelude::*;

/// Every command the engine knows, as a JSON string.
#[wasm_bindgen]
pub fn catalogue() -> String {
    fsh_commands::catalogue()
}

/// One engine session without worker threads.
#[wasm_bindgen]
pub struct Session {
    engine: Engine,
}

#[wasm_bindgen]
impl Session {
    /// A session with the empty studio document.
    #[wasm_bindgen(constructor)]
    pub fn new() -> Session {
        Session { engine: Engine::with_options(EngineOptions { threaded: false, threads: 1 }) }
    }

    /// Runs a command; returns the JSON reply or throws the engine's message.
    pub fn dispatch(&self, name: &str, args_json: &str) -> Result<String, JsError> {
        self.engine.dispatch(name, args_json).map_err(|e| JsError::new(&e.to_string()))
    }
}

impl Default for Session {
    fn default() -> Self {
        Self::new()
    }
}
