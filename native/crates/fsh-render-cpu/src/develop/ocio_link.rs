use super::ocio::{set_ocio_backend, OcioBackend, OcioConfigInfo, OcioDisplay, OcioProcessor};
use std::path::Path;
use std::sync::Arc;

impl OcioProcessor for fsh_ocio::Processor {
    fn apply(&self, rgb: &mut [[f32; 3]]) {
        fsh_ocio::Processor::apply(self, rgb)
    }
}

struct FshOcio;

fn config(path: &Path) -> Result<fsh_ocio::Config, String> {
    fsh_ocio::Config::from_file(path).map_err(|e| e.to_string())
}

impl OcioBackend for FshOcio {
    fn info(&self, path: &Path) -> Result<OcioConfigInfo, String> {
        let c = config(path)?;
        Ok(OcioConfigInfo {
            displays: c.displays().into_iter().map(|d| OcioDisplay { views: c.views(&d), default_view: c.default_view(&d), name: d }).collect(),
            default_display: c.default_display(),
            looks: c.looks(),
            colour_spaces: c.colour_spaces(),
            scene_linear_ap1: c.scene_linear_ap1(),
        })
    }

    fn processor(&self, path: &Path, display: &str, view: &str, looks: &[String]) -> Result<Arc<dyn OcioProcessor>, String> {
        let c = config(path)?;
        let src = c.scene_linear_ap1().ok_or("the config names no ACEScg colour space")?;
        let d = if display.is_empty() { c.default_display().ok_or("the config has no display")? } else { display.to_string() };
        let v = if view.is_empty() { c.default_view(&d).ok_or("the display has no view")? } else { view.to_string() };
        Ok(Arc::new(c.processor(&src, &d, &v, looks).map_err(|e| e.to_string())?))
    }
}

/// Installs fsh-ocio as the OpenColorIO backend of the develop step.
pub fn install_ocio() {
    set_ocio_backend(Some(Arc::new(FshOcio)));
}
