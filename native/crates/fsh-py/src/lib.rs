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
        /// A session; `journal` (or $FORMSHOT_JOURNAL_DIR) is the folder its crash journal is kept under, as the
        /// formshot-engine dispatch process keeps it.
        #[new]
        #[pyo3(signature = (journal=None))]
        fn new(journal: Option<String>) -> Self {
            let engine = Engine::new();
            let root = journal.filter(|j| !j.is_empty()).or_else(|| std::env::var("FORMSHOT_JOURNAL_DIR").ok().filter(|v| !v.is_empty()));
            if let Some(root) = root {
                if let Err(e) = engine.set_journal_root(Some(root.into())) {
                    eprintln!("fsh_py: {e}");
                }
            }
            Session { engine }
        }

        /// Starts the crash journal under `root` (None stops and deletes it); returns the session folder.
        #[pyo3(signature = (root=None))]
        fn set_journal_root(&self, py: Python<'_>, root: Option<String>) -> PyResult<Option<String>> {
            let engine = &self.engine;
            py.allow_threads(|| engine.set_journal_root(root.map(Into::into)))
                .map(|d| d.map(|p| p.to_string_lossy().into_owned()))
                .map_err(|e| PyRuntimeError::new_err(e.to_string()))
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
