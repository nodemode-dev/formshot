use fsh_scene::ToneMap;
use std::collections::HashMap;
use std::path::Path;
use std::sync::{Arc, Mutex, RwLock};

/// A display transform from an OpenColorIO config: ACEScg in, display-encoded values out, in place.
pub trait OcioProcessor: Send + Sync {
    /// Transforms every colour.
    fn apply(&self, rgb: &mut [[f32; 3]]);
}

/// One display of a config with its views.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct OcioDisplay {
    /// Display name.
    pub name: String,
    /// View names.
    pub views: Vec<String>,
    /// The display's default view.
    pub default_view: Option<String>,
}

/// What a config offers.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct OcioConfigInfo {
    /// Displays in config order.
    pub displays: Vec<OcioDisplay>,
    /// Default display.
    pub default_display: Option<String>,
    /// Look names.
    pub looks: Vec<String>,
    /// Colour space names.
    pub colour_spaces: Vec<String>,
    /// The config's ACEScg space, the source of every display transform.
    pub scene_linear_ap1: Option<String>,
}

/// Reads configs and builds processors: fsh-ocio's `Config` behind this adapter, or a stand-in.
pub trait OcioBackend: Send + Sync {
    /// Displays, views, looks and spaces of the config at `config`.
    fn info(&self, config: &Path) -> Result<OcioConfigInfo, String>;
    /// A processor from the config's ACEScg space to `display` and `view` (the defaults when empty) through `looks`.
    fn processor(&self, config: &Path, display: &str, view: &str, looks: &[String]) -> Result<Arc<dyn OcioProcessor>, String>;
}

/// Answer of the adapter while no backend is installed.
pub const NO_OCIO: &str = "OpenColorIO configs need fsh-ocio, which is not linked into this build yet";

type Cache = HashMap<u32, Arc<dyn OcioProcessor>>;

static BACKEND: RwLock<Option<Arc<dyn OcioBackend>>> = RwLock::new(None);
static CACHE: Mutex<Option<Cache>> = Mutex::new(None);

/// Installs the backend that reads OpenColorIO configs and forgets every cached processor.
pub fn set_ocio_backend(backend: Option<Arc<dyn OcioBackend>>) {
    *BACKEND.write().unwrap_or_else(|e| e.into_inner()) = backend;
    ocio_forget();
}

/// Forgets cached processors (after a config file changed).
pub fn ocio_forget() {
    *CACHE.lock().unwrap_or_else(|e| e.into_inner()) = None;
}

/// Whether a backend is installed.
pub fn ocio_available() -> bool {
    BACKEND.read().unwrap_or_else(|e| e.into_inner()).is_some()
}

fn backend() ->Result<Arc<dyn OcioBackend>, String> {
    BACKEND.read().unwrap_or_else(|e| e.into_inner()).clone().ok_or_else(|| NO_OCIO.to_string())
}

/// Displays, views and looks of a config.
pub fn ocio_info(config: &Path) -> Result<OcioConfigInfo, String> {
    backend()?.info(config)
}

/// Why the processor of `display` and `view` (the config's defaults when empty) through `looks` cannot be built, or
/// `None` when it can. Nothing is cached: for listing which views of a config can be shown.
pub fn ocio_refusal(config: &Path, display: &str, view: &str, looks: &[String]) -> Option<String> {
    match backend() {
        Ok(b) => b.processor(config, display, view, looks).err(),
        Err(e) => Some(e),
    }
}

/// The processor of an OpenColorIO display transform choice (`ToneMap::Ocio`), built once per choice and cached.
pub fn ocio_processor(tone: ToneMap) -> Result<Arc<dyn OcioProcessor>, String> {
    let ToneMap::Ocio(view) = tone else {
        return Err(format!("{} is not an OpenColorIO display transform", tone.name()));
    };
    if let Some(p) = CACHE.lock().unwrap_or_else(|e| e.into_inner()).as_ref().and_then(|c| c.get(&view.id())) {
        return Ok(p.clone());
    }
    let spec = view.spec();
    let p = backend()?.processor(Path::new(&spec.config), &spec.display, &spec.view, &spec.looks)?;
    CACHE.lock().unwrap_or_else(|e| e.into_inner()).get_or_insert_with(HashMap::new).insert(view.id(), p.clone());
    Ok(p)
}
