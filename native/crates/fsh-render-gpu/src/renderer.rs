use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;

use fsh_render_cpu::{EnvImage, IntegratorSettings, PassReport, Stats};
use fsh_scene::{ImageStyle, RenderCamera, RenderSnapshot};

use crate::accum::{Accumulator, GpuFramebuffer};
use crate::context::GpuContext;
use crate::error::{GpuError, Result};
use crate::layout::{WORKGROUP_X, WORKGROUP_Y};
use crate::pipeline::{CacheStatus, Kernel};
use crate::refusals::Refusals;
use crate::scene::{Changes, GpuScene};

/// Entry file of the kernel `render_pass` dispatches until the integrator lands.
pub const KERNEL_ENTRY: &str = "plumbing.wgsl";

/// How to build a GPU renderer.
#[derive(Clone, Debug, Default)]
pub struct RendererOptions {
    /// Folder for the driver pipeline cache (native, Vulkan); `None` turns the cache off.
    pub cache_dir: Option<PathBuf>,
    /// Kernel entry file; `None` uses `KERNEL_ENTRY`.
    pub kernel: Option<String>,
    /// Folder of WGSL files read before the embedded copies (native development); `None` uses the embedded files.
    pub shader_dir: Option<PathBuf>,
}

/// The GPU path tracer for one snapshot, with the CPU renderer's shape: snapshot in, passes of samples, sums out.
pub struct GpuRenderer {
    ctx: Arc<GpuContext>,
    scene: GpuScene,
    accum: Accumulator,
    kernel: Kernel,
    refusals: Refusals,
    style: ImageStyle,
    settings: IntegratorSettings,
    width: u32,
    height: u32,
    stats: Stats,
    passes_total: u32,
    film: Option<GpuFramebuffer>,
}

fn settings_for(snapshot: &RenderSnapshot) -> IntegratorSettings {
    IntegratorSettings { max_bounces: snapshot.render.max_bounces, seed: snapshot.render.seed, ..Default::default() }
}

impl GpuRenderer {
    /// Opens the preferred adapter and builds a renderer (blocks; native only).
    #[cfg(not(target_arch = "wasm32"))]
    pub fn new(snapshot: Arc<RenderSnapshot>) -> Result<Self> {
        let ctx = Arc::new(GpuContext::new(&crate::context::ContextOptions::default())?);
        pollster::block_on(Self::with_context(ctx, snapshot, RendererOptions::default()))
    }

    /// Asks the platform for its preferred adapter and builds a renderer without blocking (WebAssembly).
    #[allow(clippy::arc_with_non_send_sync)]
    pub async fn request(snapshot: Arc<RenderSnapshot>, opts: RendererOptions) -> Result<Self> {
        let ctx = Arc::new(GpuContext::request(&crate::context::ContextOptions::default()).await?);
        Self::with_context(ctx, snapshot, opts).await
    }

    /// Builds a renderer on an opened context. Refusals of kind `Limit` stop it before anything is uploaded; feature
    /// refusals are kept in `refusals()` for the caller to act on.
    pub async fn with_context(ctx: Arc<GpuContext>, snapshot: Arc<RenderSnapshot>, opts: RendererOptions) -> Result<Self> {
        ctx.check()?;
        let limits = crate::context::LimitsReport::from(&ctx.limits());
        let mut refusals = Refusals::check(&snapshot, Some(&limits));
        let blocking = refusals.blocking();
        if !blocking.is_empty() {
            return Err(GpuError::Refused(blocking));
        }
        fsh_core::sampler::warm_up();
        let settings = settings_for(&snapshot);
        let (width, height) = (snapshot.render.width, snapshot.render.height);
        let style = snapshot.image;
        let scene = GpuScene::new(ctx.clone(), snapshot, None, settings)?;
        if let Some(r) = Refusals::stack(scene.host().bvh.stack_bound) {
            refusals.list.push(r);
        }
        let accum = Accumulator::new(&ctx, width, height)?;
        let entry = opts.kernel.as_deref().unwrap_or(KERNEL_ENTRY);
        let kernel =
            Kernel::build(&ctx, entry, &[scene.layout(), accum.layout()], opts.cache_dir.as_deref(), opts.shader_dir.as_deref()).await?;
        ctx.check()?;
        Ok(Self { ctx, scene, accum, kernel, refusals, style, settings, width, height, stats: Stats::default(), passes_total: 0, film: None })
    }

    /// Moves to a new snapshot, uploading only what changed; resets accumulation unless nothing but the display changed.
    pub fn set_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<Changes> {
        let limits = crate::context::LimitsReport::from(&self.ctx.limits());
        let mut refusals = Refusals::check(&snapshot, Some(&limits));
        let blocking = refusals.blocking();
        if !blocking.is_empty() {
            return Err(GpuError::Refused(blocking));
        }
        self.style = snapshot.image;
        self.settings.max_bounces = snapshot.render.max_bounces;
        self.settings.seed = snapshot.render.seed;
        let (w, h) = (snapshot.render.width, snapshot.render.height);
        let changes = self.scene.update(snapshot)?;
        self.scene.set_settings(self.settings);
        if let Some(r) = Refusals::stack(self.scene.host().bvh.stack_bound) {
            refusals.list.push(r);
        }
        self.refusals = refusals;
        if w != self.width || h != self.height {
            self.resize(w, h)?;
        }
        self.reset();
        Ok(changes)
    }

    /// Supplies the pixels of an image environment; rebuilds its tables and resets.
    pub fn set_environment_image(&mut self, image: Option<EnvImage>) -> Changes {
        let c = self.scene.set_environment_image(image);
        self.reset();
        c
    }

    /// Moves the camera (one 272-byte write); resets accumulation.
    pub fn update_camera(&mut self, camera: &RenderCamera) -> Changes {
        let c = self.scene.update_camera(camera, self.width, self.height);
        self.reset();
        c
    }

    /// Changes exposure and tone map; keeps every sample.
    pub fn update_display(&mut self, style: ImageStyle) {
        self.style = style;
    }

    /// Changes integrator settings; resets accumulation.
    pub fn set_settings(&mut self, settings: IntegratorSettings) -> Changes {
        self.settings = settings;
        let c = self.scene.set_settings(settings);
        self.reset();
        c
    }

    fn resize(&mut self, width: u32, height: u32) -> Result<()> {
        if width == 0 || height == 0 || width > crate::refusals::MAX_SIDE || height > crate::refusals::MAX_SIDE {
            return Err(GpuError::InvalidResolution { width, height });
        }
        self.accum = Accumulator::new(&self.ctx, width, height)?;
        self.width = width;
        self.height = height;
        Ok(())
    }

    /// Changes the image size; reallocates the film and resets.
    pub fn set_resolution(&mut self, width: u32, height: u32) -> Result<()> {
        self.resize(width, height)?;
        let cam = self.scene.snapshot().camera;
        self.scene.update_camera(&cam, width, height);
        self.reset();
        Ok(())
    }

    /// Clears the film and statistics.
    pub fn reset(&mut self) {
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("reset") });
        self.accum.reset(&mut enc);
        self.ctx.queue().submit([enc.finish()]);
        self.stats = Stats::default();
        self.film = None;
    }

    fn submit_pass(&mut self, samples: u32, cancel: &AtomicBool) -> (u64, bool) {
        self.scene.write_pass(samples, self.passes_total);
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("pass") });
        let mut rays = 0u64;
        let mut complete = true;
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("pass"), timestamp_writes: None });
            pass.set_pipeline(&self.kernel.pipeline);
            pass.set_bind_group(0, self.scene.group(), &[]);
            for (b, g) in self.accum.bands().iter().zip(self.accum.groups()) {
                if cancel.load(Ordering::Relaxed) {
                    complete = false;
                    break;
                }
                pass.set_bind_group(1, g, &[]);
                pass.dispatch_workgroups(b.width.div_ceil(WORKGROUP_X), b.rows.div_ceil(WORKGROUP_Y), 1);
                rays += b.width as u64 * b.rows as u64 * samples as u64;
            }
        }
        self.ctx.queue().submit([enc.finish()]);
        self.passes_total = self.passes_total.wrapping_add(1);
        self.film = None;
        (rays, complete)
    }

    /// Adds `samples` samples to every pixel and waits for the device (native). Bands not started when `cancel` is
    /// set are skipped. Fails once the device is lost; results after that point are discarded.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> Result<PassReport> {
        self.ctx.check()?;
        let start = std::time::Instant::now();
        let (rays, complete) = self.submit_pass(samples, cancel);
        self.ctx.device().poll(wgpu::PollType::wait_indefinitely()).map_err(|e| GpuError::DeviceLost(e.to_string()))?;
        self.ctx.check()?;
        Ok(self.account(samples, rays, complete, start.elapsed().as_secs_f64()))
    }

    /// Submits a pass without waiting (WebAssembly, or a native caller that reads back later).
    pub fn submit(&mut self, samples: u32, cancel: &AtomicBool) -> Result<PassReport> {
        self.ctx.check()?;
        let (rays, complete) = self.submit_pass(samples, cancel);
        Ok(self.account(samples, rays, complete, 0.0))
    }

    fn account(&mut self, samples: u32, rays: u64, complete: bool, seconds: f64) -> PassReport {
        self.stats.rays += rays;
        self.stats.seconds += seconds;
        self.stats.passes += 1;
        if complete {
            self.stats.samples += samples;
        }
        PassReport { samples, complete, rays, seconds }
    }

    /// The accumulated sums, read back once per pass and cached (blocks; native).
    #[cfg(not(target_arch = "wasm32"))]
    pub fn framebuffer(&mut self) -> Result<&GpuFramebuffer> {
        if self.film.is_none() {
            let f = self.accum.read(&self.ctx)?;
            self.stats.samples = f.min_samples();
            self.film = Some(f);
        }
        self.film.as_ref().ok_or_else(|| GpuError::Readback("no film".into()))
    }

    /// The accumulated sums without blocking the thread.
    pub async fn framebuffer_async(&mut self) -> Result<&GpuFramebuffer> {
        if self.film.is_none() {
            let f = self.accum.read_async(&self.ctx).await?;
            self.stats.samples = f.min_samples();
            self.film = Some(f);
        }
        self.film.as_ref().ok_or_else(|| GpuError::Readback("no film".into()))
    }

    /// Develops the current accumulation with the display style, optionally denoised, through fsh-render-cpu's develop
    /// step (native).
    #[cfg(not(target_arch = "wasm32"))]
    pub fn develop(&mut self, denoise: Option<f32>) -> Result<fsh_render_cpu::Image> {
        let (w, h, style) = (self.width, self.height, self.style);
        let transparent = self.scene.snapshot().environment.background == fsh_scene::BackgroundMode::Transparent;
        let means = self.framebuffer()?.means();
        let alpha: Vec<f32> = means.iter().map(|m| m.alpha).collect();
        let radiance = match denoise {
            Some(s) if s > 0.0 => fsh_render_cpu::denoise(&means, w, h, s),
            _ => means.iter().map(|m| m.radiance).collect(),
        };
        Ok(fsh_render_cpu::develop(&radiance, &alpha, w, h, &style, transparent))
    }

    /// What this snapshot asks of the GPU path that it does not do yet, or that does not fit.
    pub fn refusals(&self) -> &Refusals {
        &self.refusals
    }

    /// Statistics since the last reset (`samples` is exact after a readback, otherwise the count of complete passes).
    pub fn stats(&self) -> Stats {
        self.stats
    }

    /// The device.
    pub fn context(&self) -> &Arc<GpuContext> {
        &self.ctx
    }

    /// The uploaded scene.
    pub fn scene(&self) -> &GpuScene {
        &self.scene
    }

    /// Current snapshot.
    pub fn snapshot(&self) -> &Arc<RenderSnapshot> {
        self.scene.snapshot()
    }

    /// Integrator settings.
    pub fn settings(&self) -> &IntegratorSettings {
        &self.settings
    }

    /// Display settings.
    pub fn display_style(&self) -> &ImageStyle {
        &self.style
    }

    /// Image width.
    pub fn width(&self) -> u32 {
        self.width
    }

    /// Image height.
    pub fn height(&self) -> u32 {
        self.height
    }

    /// The kernel's entry file, WGSL hash, assembled line count and cache outcome.
    pub fn kernel_info(&self) -> (&str, u64, usize, &CacheStatus) {
        (&self.kernel.entry, self.kernel.hash, self.kernel.lines, &self.kernel.cache)
    }

    /// Bytes held on the device by the scene and the film.
    pub fn device_bytes(&self) -> u64 {
        self.scene.device_bytes() + self.accum.device_bytes()
    }
}
