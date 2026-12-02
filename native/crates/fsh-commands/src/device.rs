use crate::error::Result;
use fsh_render_cpu::{EnvImage, Image, PassReport, Renderer, Stats};
use fsh_scene::{ImageStyle, RenderCamera, RenderSnapshot};
use std::sync::atomic::AtomicBool;
use std::sync::Arc;

/// A progressive preview renderer the background worker drives. The CPU path tracer implements it now; the GPU
/// tracer from fsh-render-gpu implements it next, and `create` and `devices` are the only places that list engines.
pub(crate) trait PreviewRenderer: Send {
    /// Device id as `render.devices` lists it.
    fn device(&self) -> &str;
    /// Graphics or compute backend name.
    fn backend(&self) -> &str;
    /// Replaces the scene; resets accumulation.
    fn set_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<()>;
    /// Applies a region-level change (materials, lights, part colours) without a full reset when the engine can;
    /// false means nothing was done and the caller must use `set_snapshot`.
    fn update_region(&mut self, snapshot: &Arc<RenderSnapshot>) -> bool;
    /// Moves the camera; resets accumulation.
    fn update_camera(&mut self, camera: &RenderCamera);
    /// Changes exposure and tone map; keeps samples.
    fn update_display(&mut self, style: ImageStyle);
    /// Supplies HDRI pixels; resets accumulation.
    fn set_environment_image(&mut self, image: Option<EnvImage>);
    /// Asks for passes at a fraction of the full resolution (1 is full); returns the scale the engine uses.
    fn set_resolution_scale(&mut self, scale: f32) -> f32;
    /// Adds `samples` to every pixel unless `cancel` is raised between tiles.
    fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> PassReport;
    /// Develops the accumulated samples, optionally denoised.
    fn develop(&self, denoise: Option<f32>) -> Image;
    /// Running totals since the last reset.
    fn stats(&self) -> Stats;
    /// Full image width.
    fn width(&self) -> u32;
    /// Full image height.
    fn height(&self) -> u32;
}

/// One entry of `render.devices`.
#[derive(Clone, Debug)]
pub(crate) struct DeviceInfo {
    pub id: String,
    pub name: String,
    pub kind: &'static str,
    pub backend: String,
    pub ray_query: bool,
    pub available: bool,
    pub reason: Option<String>,
}

impl DeviceInfo {
    pub(crate) fn json(&self) -> serde_json::Value {
        let mut v = serde_json::json!({
            "id": self.id, "name": self.name, "kind": self.kind, "backend": self.backend,
            "ray_query": self.ray_query, "available": self.available,
        });
        if let Some(r) = &self.reason {
            v["reason"] = serde_json::json!(r);
        }
        v
    }
}

pub(crate) const CPU: &str = "cpu";
pub(crate) const GPU_NOT_YET: &str = "the GPU path tracer arrives in the next step of this version; the CPU path tracer renders until then";

pub(crate) fn cpu_device(threads: usize) -> DeviceInfo {
    let cores = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(1);
    let used = if threads == 0 { cores } else { threads };
    DeviceInfo {
        id: CPU.into(),
        name: format!("CPU path tracer ({used} of {cores} threads)"),
        kind: "cpu",
        backend: "cpu".into(),
        ray_query: false,
        available: true,
        reason: None,
    }
}

fn gpu_devices() -> Vec<DeviceInfo> {
    Vec::new()
}

/// Every engine this build can offer, the CPU first.
pub(crate) fn devices(threads: usize) -> Vec<DeviceInfo> {
    let mut all = vec![cpu_device(threads)];
    all.extend(gpu_devices());
    all
}

/// A preview renderer for a device id; `None` when this build cannot make one for it.
pub(crate) fn create(id: &str, snapshot: Arc<RenderSnapshot>, threads: usize) -> Option<Result<Box<dyn PreviewRenderer>>> {
    match id {
        CPU => Some(Renderer::with_threads(snapshot, threads).map(|r| Box::new(CpuPreview { r }) as Box<dyn PreviewRenderer>).map_err(Into::into)),
        _ => None,
    }
}

struct CpuPreview {
    r: Renderer,
}

fn cpu_region_update(r: &mut Renderer, snapshot: &Arc<RenderSnapshot>) -> bool {
    let _ = (r, snapshot);
    false
}

fn cpu_resolution_scale(r: &mut Renderer, scale: f32) -> f32 {
    let _ = (r, scale);
    1.0
}

impl PreviewRenderer for CpuPreview {
    fn device(&self) -> &str {
        CPU
    }

    fn backend(&self) -> &str {
        "cpu"
    }

    fn set_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<()> {
        self.r.set_snapshot(snapshot).map_err(Into::into)
    }

    fn update_region(&mut self, snapshot: &Arc<RenderSnapshot>) -> bool {
        cpu_region_update(&mut self.r, snapshot)
    }

    fn update_camera(&mut self, camera: &RenderCamera) {
        self.r.update_camera(camera);
    }

    fn update_display(&mut self, style: ImageStyle) {
        self.r.update_display(style);
    }

    fn set_environment_image(&mut self, image: Option<EnvImage>) {
        self.r.set_environment_image(image);
    }

    fn set_resolution_scale(&mut self, scale: f32) -> f32 {
        cpu_resolution_scale(&mut self.r, scale)
    }

    fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> PassReport {
        self.r.render_pass(samples, cancel)
    }

    fn develop(&self, denoise: Option<f32>) -> Image {
        self.r.develop(denoise)
    }

    fn stats(&self) -> Stats {
        self.r.stats()
    }

    fn width(&self) -> u32 {
        self.r.width()
    }

    fn height(&self) -> u32 {
        self.r.height()
    }
}
