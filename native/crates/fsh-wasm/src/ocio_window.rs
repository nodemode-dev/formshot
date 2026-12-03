#![cfg_attr(not(target_arch = "wasm32"), allow(dead_code))]

use std::collections::BTreeMap;
use std::path::Path;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Arc, Mutex};

use fsh_ocio::Config;
use fsh_render_cpu::{ocio_forget, ocio_processor, set_ocio_backend, OcioBackend, OcioConfigInfo, OcioDisplay, OcioProcessor};
use fsh_scene::ToneMap;
use serde_json::{json, Value};

/// Grid points per axis of the baked display table.
pub const LUT_SIZE: u32 = 65;
/// Shaper: u = (log2(max(x, 0) + SHAPER_OFFSET) - log2(SHAPER_OFFSET)) / (log2(SHAPER_TOP + SHAPER_OFFSET) - log2(SHAPER_OFFSET)).
pub const SHAPER_OFFSET: f64 = 1.0 / 1024.0;
pub const SHAPER_TOP: f64 = 128.0;

static CONFIGS: Mutex<BTreeMap<String, Config>> = Mutex::new(BTreeMap::new());
static GENERATION: AtomicU64 = AtomicU64::new(1);
type Memo = Option<((u32, u64), Option<Arc<Baked>>)>;
static BAKED: Mutex<Memo> = Mutex::new(None);

/// A display transform baked for the GPU: `size`^3 RGB triples (red fastest) over the log shaper.
pub struct Baked {
    pub size: u32,
    pub data: Vec<f32>,
    pub key: (u32, u64),
}

impl Baked {
    /// The shader's shaper constants: offset, log2 of the offset, 1 / log2 range, grid size.
    pub fn shaper(&self) -> [f32; 4] {
        let (lo, hi) = (SHAPER_OFFSET.log2(), (SHAPER_TOP + SHAPER_OFFSET).log2());
        [SHAPER_OFFSET as f32, lo as f32, (1.0 / (hi - lo)) as f32, self.size as f32]
    }
}

fn changed() {
    GENERATION.fetch_add(1, Ordering::AcqRel);
    ocio_forget();
}

fn configs() -> std::sync::MutexGuard<'static, BTreeMap<String, Config>> {
    CONFIGS.lock().unwrap_or_else(|e| e.into_inner())
}

fn with_config<T>(path: &Path, f: impl FnOnce(&Config) -> Result<T, String>) -> Result<T, String> {
    let key = path.to_string_lossy().to_string();
    if let Some(c) = configs().get(&key) {
        return f(c);
    }
    let c = Config::from_file(path).map_err(|e| format!("the window holds no OpenColorIO config at {key} ({e}); hand its text to the session"))?;
    f(&c)
}

struct WindowOcio;

impl OcioBackend for WindowOcio {
    fn info(&self, path: &Path) -> Result<OcioConfigInfo, String> {
        with_config(path, |c| {
            Ok(OcioConfigInfo {
                displays: c.displays().into_iter().map(|d| OcioDisplay { views: c.views(&d), default_view: c.default_view(&d), name: d }).collect(),
                default_display: c.default_display(),
                looks: c.looks(),
                colour_spaces: c.colour_spaces(),
                scene_linear_ap1: c.scene_linear_ap1(),
            })
        })
    }

    fn processor(&self, path: &Path, display: &str, view: &str, looks: &[String]) -> Result<Arc<dyn OcioProcessor>, String> {
        with_config(path, |c| {
            let src = c.scene_linear_ap1().ok_or("the config names no ACEScg colour space")?;
            let d = if display.is_empty() { c.default_display().ok_or("the config has no display")? } else { display.to_string() };
            let v = if view.is_empty() { c.default_view(&d).ok_or("the display has no view")? } else { view.to_string() };
            let p: Arc<dyn OcioProcessor> = Arc::new(c.processor(&src, &d, &v, looks).map_err(|e| e.to_string())?);
            Ok(p)
        })
    }
}

/// Makes configs handed over by the window (and, where a filesystem exists, config files) the develop step's
/// OpenColorIO backend.
pub fn install() {
    set_ocio_backend(Some(Arc::new(WindowOcio)));
}

/// What a config offers and the files it may read, as JSON.
pub fn describe(path: &str) -> Result<Value, String> {
    with_config(Path::new(path), |c| {
        Ok(json!({
            "path": path,
            "name": c.name(),
            "displays": c.displays().into_iter().map(|d| json!({"name": d, "views": c.views(&d), "default_view": c.default_view(&d)})).collect::<Vec<_>>(),
            "default_display": c.default_display(),
            "looks": c.looks(),
            "scene_linear_ap1": c.scene_linear_ap1(),
            "files": c.file_candidates(),
        }))
    })
}

/// Keeps the text of the config that lives at `path` (its folder resolves relative file names).
pub fn put_config(path: &str, text: &str) -> Result<Value, String> {
    let dir = Path::new(path).parent().map(Path::to_path_buf).unwrap_or_default();
    let c = Config::from_text(text, &dir).map_err(|e| e.to_string())?;
    configs().insert(path.to_string(), c);
    changed();
    describe(path)
}

/// Gives the config at `path` the bytes of a file it reads: `file` is one of the listed candidate paths or a path
/// relative to the config's folder.
pub fn put_file(path: &str, file: &str, bytes: &[u8]) -> Result<(), String> {
    let mut all = configs();
    let c = all.get_mut(path).ok_or_else(|| format!("the window holds no OpenColorIO config at {path}"))?;
    if c.file_candidates().iter().any(|f| f == file) || Path::new(file).is_absolute() {
        c.add_file_at(file, bytes);
    } else {
        c.add_file(file, bytes);
    }
    drop(all);
    changed();
    Ok(())
}

/// Forgets the config at `path`; true when it was held.
pub fn forget(path: &str) -> bool {
    let held = configs().remove(path).is_some();
    changed();
    held
}

/// Whether the window holds the text of the config at `path`.
pub fn holds(path: &str) -> bool {
    configs().contains_key(path)
}

/// The baked table of an OpenColorIO choice, built from the same processor the CPU develop uses and kept until the
/// choice or a config changes; `None` when there is no processor (the display shows PBR Neutral then, as develop does).
pub fn baked(tone: ToneMap) -> Option<Arc<Baked>> {
    let ToneMap::Ocio(view) = tone else { return None };
    let key = (view.id(), GENERATION.load(Ordering::Acquire));
    let mut memo = BAKED.lock().unwrap_or_else(|e| e.into_inner());
    if let Some((k, b)) = memo.as_ref() {
        if *k == key {
            return b.clone();
        }
    }
    let b = ocio_processor(tone).ok().map(|p| Arc::new(bake(p.as_ref(), LUT_SIZE, key)));
    *memo = Some((key, b.clone()));
    b
}

/// Samples `p` on the shaper grid.
pub fn bake(p: &dyn OcioProcessor, size: u32, key: (u32, u64)) -> Baked {
    let n = size as usize;
    let (lo, hi) = (SHAPER_OFFSET.log2(), (SHAPER_TOP + SHAPER_OFFSET).log2());
    let axis: Vec<f32> = (0..n).map(|i| ((lo + (hi - lo) * i as f64 / (n - 1) as f64).exp2() - SHAPER_OFFSET).max(0.0) as f32).collect();
    let mut data = Vec::with_capacity(n * n * n * 3);
    let mut row = vec![[0.0f32; 3]; n];
    for b in 0..n {
        for g in 0..n {
            for (r, c) in row.iter_mut().enumerate() {
                *c = [axis[r], axis[g], axis[b]];
            }
            p.apply(&mut row);
            for c in &row {
                data.extend(c.iter().map(|v| if v.is_finite() { *v } else { 0.0 }));
            }
        }
    }
    Baked { size, data, key }
}
