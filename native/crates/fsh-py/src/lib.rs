//! Python binding `fsh_py` (built with maturin and the `python` feature): `catalogue()` and `Session().dispatch(name, args_json)`.
//! Without the feature the crate is empty, so the workspace builds on machines without Python.

#[cfg(feature = "python")]
mod binding {
    use fsh_commands::Engine;
    use pyo3::exceptions::PyRuntimeError;
    use pyo3::prelude::*;

    /// Every command the engine knows, as a JSON string.
    #[pyfunction]
    fn catalogue() -> String {
        fsh_commands::catalogue()
    }

    /// One engine session: document, history, selection and a background renderer.
    #[pyclass(module = "fsh_py", frozen)]
    struct Session {
        engine: Engine,
    }

    #[pymethods]
    impl Session {
        #[new]
        fn new() -> Self {
            Session { engine: Engine::new() }
        }

        /// Runs a command; returns the JSON reply, raises RuntimeError with the engine's message on refusal.
        fn dispatch(&self, py: Python<'_>, name: &str, args_json: &str) -> PyResult<String> {
            let engine = &self.engine;
            py.allow_threads(|| engine.dispatch(name, args_json)).map_err(|e| PyRuntimeError::new_err(e.to_string()))
        }
    }

    #[pymodule]
    fn fsh_py(m: &Bound<'_, PyModule>) -> PyResult<()> {
        m.add_function(wrap_pyfunction!(catalogue, m)?)?;
        m.add_class::<Session>()?;
        m.add("__version__", fsh_commands::VERSION)?;
        Ok(())
    }
}
