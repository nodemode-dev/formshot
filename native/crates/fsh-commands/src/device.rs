use crate::error::Result;
use crate::gpu;
use fsh_denoise::DenoiseOptions;
use fsh_render_cpu::{AdaptiveSettings, EnvImage, Image, PassReport, Renderer, Stats};
use fsh_scene::{ImageStyle, RenderCamera, RenderSnapshot};
use std::collections::BTreeMap;
use std::sync::atomic::AtomicBool;
use std::sync::Arc;

/// Devices that failed or were lost in this engine session, with why; they are not retried.
pub(crate) type Failed = BTreeMap<String, String>;

/// Error code of a GPU renderer that refuses its current scene (the scene, not the device, is the reason).
pub(crate) const REFUSED: &str = "gpu_refused";

/// A progressive preview renderer the background worker drives. The CPU path tracer implements it now; the GPU
/// tracer from fsh-render-gpu implements it next, and `create` and `devices` are the only places that list engines.
pub(crate) trait PreviewRenderer: Send {
    /// Device id as `render.devices` lists it.
    fn device(&self) -> &str;
    /// Graphics or compute backend name.
    fn backend(&self) -> &str;
    /// Replaces the scene; resets accumulation.
    fn set_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<()>;
    /// Applies a region-level change (materials, part colours): clears only the pixels it can show when the engine
    /// can, otherwise takes the snapshot with a full reset.
    fn update_region(&mut self, snapshot: &Arc<RenderSnapshot>) -> Result<RegionReset>;
    /// Turns adaptive sampling on or off (the worker turns it on for refining at full resolution only).
    fn set_adaptive(&mut self, on: bool);
    /// Limits passes and convergence statistics to a rectangle given as fractions of the image (x, y, width,
    /// height), or lifts the limit with `None`; keeps samples. An engine that cannot says why.
    fn set_region(&mut self, rect: Option<[f32; 4]>) -> std::result::Result<(), String>;
    /// Moves the camera; resets accumulation.
    fn update_camera(&mut self, camera: &RenderCamera);
    /// Changes exposure and tone map; keeps samples.
    fn update_display(&mut self, style: ImageStyle);
    /// Supplies HDRI pixels; resets accumulation.
    fn set_environment_image(&mut self, image: Option<EnvImage>);
    /// Supplies the decoded pixels of the textures the snapshot's material programs sample, in
    /// `RenderSnapshot::textures` order (`None` or a missing image samples the fallbacks); resets accumulation.
    fn set_textures(&mut self, textures: Option<fsh_scene::fsh_materials::TextureSet>) {
        let _ = textures;
    }
    /// Supplies the IES tables of the snapshot's lamps in `RenderLighting::ies` order; resets accumulation.
    fn set_ies(&mut self, tables: Vec<Arc<fsh_scene::lighting::IesTable>>) {
        let _ = tables;
    }
    /// Asks for passes at a fraction of the full resolution (1 is full); returns the scale the engine uses.
    fn set_resolution_scale(&mut self, scale: f32) -> f32;
    /// Adds `samples` to every pixel unless `cancel` is raised between tiles. An error from a GPU engine means the
    /// worker must fall back to the CPU with `inputs()`.
    fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> Result<PassReport>;
    /// Develops the accumulated samples, optionally denoised with these options (quality and strength).
    fn develop(&mut self, denoise: Option<DenoiseOptions>) -> Result<Image>;
    /// Running totals since the last reset.
    fn stats(&self) -> Stats;
    /// Full image width.
    fn width(&self) -> u32;
    /// Full image height.
    fn height(&self) -> u32;
    /// The scene this renderer was last given (snapshot with the current camera and display, environment pixels),
    /// for a CPU fallback; engines that never fall back give `None`.
    fn inputs(&self) -> Option<(Arc<RenderSnapshot>, Option<EnvImage>)> {
        None
    }
    /// The texture pixels this renderer was last given, for the same CPU fallback.
    fn fallback_textures(&self) -> Option<fsh_scene::fsh_materials::TextureSet> {
        None
    }
}

/// What a region-level update cleared.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) enum RegionReset {
    /// Only these film pixels (none when the changed parts show nowhere), out of `total`.
    Region { rect: Option<fsh_render_cpu::PixelRect>, cleared: u64, total: u64 },
    /// Everything.
    Full,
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
pub(crate) const NO_GPU: &str = "this build or machine has no usable GPU adapter; the CPU path tracer renders";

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

/// Every engine this build can offer, the CPU first; devices in `failed` are listed unavailable with the reason.
pub(crate) fn devices(threads: usize, failed: &Failed) -> Vec<DeviceInfo> {
    let mut all = vec![cpu_device(threads)];
    all.extend(gpu::devices(failed));
    all
}

/// The device id `gpu` stands for: the best available adapter, if any.
pub(crate) fn preferred_gpu(failed: &Failed) -> Option<String> {
    gpu::preferred(failed)
}

/// What the GPU engine would refuse in `snapshot` on device `id`, as one sentence; `None` when it would render.
pub(crate) fn refusal(id: &str, snapshot: &RenderSnapshot) -> Option<String> {
    gpu::refusal(id, snapshot)
}

/// A renderer opened for a device, and why it is not the device asked for when it fell back.
pub(crate) struct Opened {
    pub renderer: Box<dyn PreviewRenderer>,
    pub note: Option<String>,
}

/// Opens a renderer for `id` (call this on the render thread only: a GPU device is created here). A GPU that refuses
/// the scene, cannot open or fails falls back to the CPU with a note; device failures are added to `failed`.
pub(crate) fn open(id: &str, snapshot: Arc<RenderSnapshot>, env: Option<EnvImage>, threads: usize, failed: &mut Failed) -> Result<Opened> {
    if id != CPU {
        match gpu::open(id, Arc::clone(&snapshot), env.clone(), failed) {
            Ok(renderer) => return Ok(Opened { renderer, note: None }),
            Err(note) => {
                let renderer = cpu(snapshot, env, threads)?;
                return Ok(Opened { renderer, note: Some(note) });
            }
        }
    }
    Ok(Opened { renderer: cpu(snapshot, env, threads)?, note: None })
}

/// The note of an engine without render regions.
pub(crate) const NO_REGION: &str = "render regions are not supported on this device yet";

/// Output pixels covered by a region given as fractions of a `width` x `height` image (at least one pixel).
#[cfg(not(target_arch = "wasm32"))]
pub(crate) fn region_pixels(rect: [f32; 4], width: u32, height: u32) -> fsh_render_cpu::PixelRect {
    let [x, y, w, h] = rect;
    let edge = |v: f32, full: u32, up: bool| {
        let p = v.clamp(0.0, 1.0) as f64 * full as f64;
        (if up { p.ceil() } else { p.floor() }) as u32
    };
    let x0 = edge(x, width, false).min(width.saturating_sub(1));
    let y0 = edge(y, height, false).min(height.saturating_sub(1));
    let x1 = edge(x + w, width, true).clamp(x0 + 1, width.max(1));
    let y1 = edge(y + h, height, true).clamp(y0 + 1, height.max(1));
    fsh_render_cpu::PixelRect { x0, y0, x1, y1 }
}

/// The CPU path tracer as a preview renderer.
pub(crate) fn cpu(snapshot: Arc<RenderSnapshot>, env: Option<EnvImage>, threads: usize) -> Result<Box<dyn PreviewRenderer>> {
    let mut r = Renderer::with_threads(snapshot, threads)?;
    r.set_clock(crate::clock::source());
    if env.is_some() {
        r.set_environment_image(env);
    }
    Ok(Box::new(CpuPreview { r, base: 0 }))
}

/// The note a fallback carries: what was asked, why it could not render, and that the CPU renders instead.
pub(crate) fn fallback_note(id: &str, why: &str) -> String {
    format!("{id} could not render ({why}); the CPU path tracer renders instead")
}

/// The note for a renderer that failed while rendering; device failures (not scene refusals) go into `failed`.
pub(crate) fn failure_note(id: &str, e: &crate::error::EngineError, failed: &mut Failed) -> String {
    if e.code() == REFUSED {
        return fallback_note(id, &format!("the GPU engine refuses this scene: {e}"));
    }
    failed.insert(id.to_string(), e.to_string());
    fallback_note(id, &e.to_string())
}

struct CpuPreview {
    r: Renderer,
    base: u32,
}

/// Film pixels added around the changed parts' rectangle, for their soft edges and nearby reflections.
pub(crate) const REGION_PAD: u32 = 6;

fn emits(m: Option<&fsh_scene::RenderMaterial>) -> bool {
    m.is_some_and(|m| m.params.emission_luminance > 0.0)
}

/// Snapshot instance indices whose material or part colour changed, when nothing else did; `None` when the change
/// reaches further (lights, environment, ground, geometry or its motion keys, an emitting material) and the whole
/// film must reset. A material added or removed (applying a preset makes one) is not by itself a reason: parts
/// whose material index moved count as changed.
pub(crate) fn changed_instances(old: &RenderSnapshot, new: &RenderSnapshot) -> Option<Vec<u32>> {
    if old.lights != new.lights
        || old.environment != new.environment
        || old.ground != new.ground
        || old.render != new.render
        || old.cutaways != new.cutaways
        || old.materials.get(old.default_material.index()) != new.materials.get(new.default_material.index())
        || old.instances.len() != new.instances.len()
    {
        return None;
    }
    let mut out = Vec::new();
    for (i, (a, b)) in old.instances.iter().zip(&new.instances).enumerate() {
        if a.mesh != b.mesh || a.transform != b.transform || a.motion != b.motion || a.rays != b.rays || a.flips_winding != b.flips_winding {
            return None;
        }
        let (ma, mb) = (old.materials.get(a.material.index()), new.materials.get(b.material.index()));
        if a.tint != b.tint || a.material != b.material || ma != mb {
            if emits(ma) || emits(mb) {
                return None;
            }
            out.push(i as u32);
        }
    }
    Some(out)
}

fn cpu_region_update(r: &mut Renderer, snapshot: &Arc<RenderSnapshot>) -> Result<RegionReset> {
    let Some(ids) = changed_instances(r.snapshot(), snapshot) else {
        r.set_snapshot(Arc::clone(snapshot))?;
        return Ok(RegionReset::Full);
    };
    if !r.update_materials(Arc::clone(snapshot))? {
        return Ok(RegionReset::Full);
    }
    let (fw, fh) = r.film_size();
    let rect = if ids.is_empty() { None } else { r.instances_rect(&ids).map(|q| q.padded(REGION_PAD, fw, fh)) };
    if let Some(q) = rect {
        r.reset_region(q);
    }
    let cleared = rect.map(|q| (q.x1 - q.x0) as u64 * (q.y1 - q.y0) as u64).unwrap_or(0);
    Ok(RegionReset::Region { rect, cleared, total: fw as u64 * fh as u64 })
}

fn cpu_resolution_scale(r: &mut Renderer, scale: f32) -> f32 {
    r.set_resolution_scale(scale);
    r.resolution_scale()
}

impl PreviewRenderer for CpuPreview {
    fn device(&self) -> &str {
        CPU
    }

    fn backend(&self) -> &str {
        "cpu"
    }

    fn set_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<()> {
        self.base = 0;
        self.r.set_snapshot(snapshot).map_err(Into::into)
    }

    fn update_region(&mut self, snapshot: &Arc<RenderSnapshot>) -> Result<RegionReset> {
        let reset = cpu_region_update(&mut self.r, snapshot)?;
        self.base = match reset {
            RegionReset::Region { rect: Some(_), .. } => self.r.stats().requested,
            RegionReset::Region { rect: None, .. } => self.base,
            RegionReset::Full => 0,
        };
        Ok(reset)
    }

    fn set_adaptive(&mut self, on: bool) {
        if self.r.adaptive().enabled != on {
            self.r.set_adaptive(AdaptiveSettings { enabled: on, ..AdaptiveSettings::default() });
        }
    }

    fn set_region(&mut self, rect: Option<[f32; 4]>) -> std::result::Result<(), String> {
        match rect {
            None => Ok(()),
            Some(_) => Err(NO_REGION.into()),
        }
    }

    fn update_camera(&mut self, camera: &RenderCamera) {
        self.base = 0;
        self.r.update_camera(camera);
    }

    fn update_display(&mut self, style: ImageStyle) {
        self.r.update_display(style);
    }

    fn set_environment_image(&mut self, image: Option<EnvImage>) {
        self.base = 0;
        self.r.set_environment_image(image);
    }

    fn set_textures(&mut self, textures: Option<fsh_scene::fsh_materials::TextureSet>) {
        self.base = 0;
        self.r.set_textures(textures);
    }

    fn set_ies(&mut self, tables: Vec<Arc<fsh_scene::lighting::IesTable>>) {
        self.base = 0;
        self.r.set_ies(tables);
    }

    fn set_resolution_scale(&mut self, scale: f32) -> f32 {
        let before = self.r.film_size();
        let s = cpu_resolution_scale(&mut self.r, scale);
        if self.r.film_size() != before {
            self.base = 0;
        }
        s
    }

    fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> Result<PassReport> {
        Ok(self.r.render_pass(samples, cancel))
    }

    fn develop(&mut self, denoise: Option<DenoiseOptions>) -> Result<Image> {
        if let Some(options) = denoise.filter(|o| o.strength > 0.0) {
            let r = &self.r;
            let routed = crate::ext::denoise::develop_routed(r.snapshot(), options, || {
                Ok(crate::ext::denoise::Film {
                    means: r.means(),
                    film: r.film_size(),
                    output: (r.width(), r.height()),
                    style: *r.display_style(),
                    transparent: r.snapshot().environment.background == fsh_scene::BackgroundMode::Transparent,
                    upscale: r.upscale(),
                    samples: r.stats().samples,
                })
            });
            if let Some(image) = routed {
                return Ok(image);
            }
        }
        Ok(self.r.develop(denoise))
    }

    fn stats(&self) -> Stats {
        let mut s = self.r.stats();
        if self.r.adaptive().enabled && self.base > 0 {
            s.samples = s.requested.saturating_sub(self.base);
        }
        s
    }

    fn width(&self) -> u32 {
        self.r.width()
    }

    fn height(&self) -> u32 {
        self.r.height()
    }
}
