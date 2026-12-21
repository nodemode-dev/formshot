use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;

use fsh_render_cpu::{
    scaled_size, AdaptiveSettings, EnvImage, IntegratorSettings, PassReport, PixelMean, PixelRect, Stats, Upscale,
    MIN_RESOLUTION_SCALE,
};
use fsh_render_cpu::PassLayout;
use fsh_denoise::DenoiseOptions;
use fsh_scene::{ImageStyle, PassKind, Passes, RenderCamera, RenderSnapshot, DEFAULT_AO_DISTANCE};

use crate::accum::{accumulation_fits, Accumulator, GpuFramebuffer};
use crate::context::GpuContext;
use crate::error::{GpuError, Result};
use crate::host::HostScene;
use crate::layout::{INST_NORMALS, LIGHT_EMISSIVE, MAT_PROGRAM, WORKGROUP_X, WORKGROUP_Y};
use crate::pipeline::{CacheStatus, Constants, Kernel};
use crate::refusals::{Refusal, RefusalKind, Refusals};
use crate::scene::{Changes, GpuScene, TEXTURE_MEMORY};
use fsh_materials::TextureSet;
use crate::traversal::{GpuStats, Traversal, TraversalMode, TraversalReport};

/// Entry file of the path tracing megakernel `render_pass` dispatches.
pub const KERNEL_ENTRY: &str = "kernel.wgsl";
/// Entry file of the adaptive sampling kernel that retires and revives pixels after each pass.
pub const ADAPTIVE_ENTRY: &str = "adaptive.wgsl";
/// Wall time one dispatch aims for, in seconds (short enough for interaction and display watchdogs).
pub const DEFAULT_TIME_BUDGET: f64 = 0.1;
/// Rows one sample is split into while the cost per pixel is still unknown.
#[cfg(not(target_arch = "wasm32"))]
const PROBE_INTERLEAVE: u32 = 16;

/// Scene features the megakernel is specialised for through pipeline-overridable constants: code for a feature that is
/// off is removed when the pipeline is built. Only a material edit that starts using a program or a medium changes
/// these (and compiles a kernel once); adaptive
/// sampling is a run-time frame flag (`FRAME_ADAPTIVE`), so turning it on or off never recompiles either.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Features {
    /// Analytic lamps (snapshot lights or the sky's sun) exist: `USE_LAMPS`.
    pub lamps: bool,
    /// The ground shadow catcher is on: `USE_CATCHER`.
    pub catcher: bool,
    /// Some mesh has authored normals: `USE_NORMALS`.
    pub normals: bool,
    /// Some material runs a program (textures, procedurals, graphs, labels): `USE_PROGRAMS`. The interpreter is
    /// compiled out otherwise, so a material that starts running a program in a scene without one compiles a kernel.
    pub programs: bool,
    /// Render passes are asked for: `USE_PASSES`. The pass code is compiled out of beauty-only kernels, so asking
    /// for passes (or for none again) compiles a kernel once.
    pub passes: bool,
    /// The snapshot has a lighting block (lamp spread, softness, IES or links, pins, dome or pictures):
    /// `USE_LIGHTING`.
    pub lighting: bool,
    /// Some material puts a medium, nesting or a subsurface walk into the scene: `USE_MEDIA`. Like programs, a
    /// material edit that starts using media compiles a kernel once.
    pub media: bool,
    /// Parts or the camera move within the shutter (the transport block holds motion keys): `USE_MOTION`.
    pub motion: bool,
    /// Spectral rendering is on (the transport block holds the spectral tables): `USE_SPECTRAL`.
    pub spectral: bool,
    /// The snapshot has a cutaway the GPU draws: `USE_CUTAWAYS`.
    pub cutaways: bool,
    /// Some part wears a material that rounds edges: `USE_EDGES`.
    pub edges: bool,
    /// The scene has grown fibres or authored strands in the fibre block: `USE_FIBRES`.
    pub fibres: bool,
}

impl Features {
    /// Every feature on: the kernel that runs any scene.
    pub const ALL: Self = Self {
        lamps: true,
        catcher: true,
        normals: true,
        programs: true,
        passes: true,
        lighting: true,
        media: true,
        motion: true,
        spectral: true,
        cutaways: true,
        edges: true,
        fibres: true,
    };

    /// Every feature off; as `RendererOptions::features` it asks for exactly the scene's own variant.
    pub const NONE: Self = Self {
        lamps: false,
        catcher: false,
        normals: false,
        programs: false,
        passes: false,
        lighting: false,
        media: false,
        motion: false,
        spectral: false,
        cutaways: false,
        edges: false,
        fibres: false,
    };

    /// The features a host scene uses.
    pub fn of(host: &HostScene, snapshot: &RenderSnapshot) -> Self {
        Self {
            lamps: host.lights.records.iter().any(|r| r.kind != LIGHT_EMISSIVE),
            catcher: snapshot.ground.shadow_catcher,
            normals: host.vertex_flags.iter().any(|f| f & INST_NORMALS != 0),
            programs: host.materials.iter().any(|m| m.flags & MAT_PROGRAM != 0),
            passes: !snapshot.render.passes.is_empty(),
            lighting: host.lighting_offset != crate::layout::NONE,
            media: crate::media::uses_media(&host.materials, &host.instances),
            motion: host.transport.moves(),
            spectral: host.transport.spectral,
            cutaways: host.geo.offset != crate::layout::NONE && host.geo.cuts > 0,
            edges: host.geo.offset != crate::layout::NONE && host.geo.edges,
            fibres: host.fibres.offset != crate::layout::NONE,
        }
    }

    /// True when a kernel built for `self` renders a scene that uses `need` (every feature `need` has is on).
    pub fn covers(&self, need: &Features) -> bool {
        (self.lamps || !need.lamps)
            && (self.catcher || !need.catcher)
            && (self.normals || !need.normals)
            && (self.programs || !need.programs)
            && (self.passes || !need.passes)
            && (self.lighting || !need.lighting)
            && (self.media || !need.media)
            && (self.motion || !need.motion)
            && (self.spectral || !need.spectral)
            && (self.cutaways || !need.cutaways)
            && (self.edges || !need.edges)
            && (self.fibres || !need.fibres)
    }

    /// The features on in either.
    pub fn union(&self, other: &Features) -> Self {
        Self {
            lamps: self.lamps || other.lamps,
            catcher: self.catcher || other.catcher,
            normals: self.normals || other.normals,
            programs: self.programs || other.programs,
            passes: self.passes || other.passes,
            lighting: self.lighting || other.lighting,
            media: self.media || other.media,
            motion: self.motion || other.motion,
            spectral: self.spectral || other.spectral,
            cutaways: self.cutaways || other.cutaways,
            edges: self.edges || other.edges,
            fibres: self.fibres || other.fibres,
        }
    }

    /// The override constants of this specialisation.
    pub fn constants(&self) -> Constants {
        let b = |v: bool| if v { 1.0 } else { 0.0 };
        vec![
            ("USE_LAMPS", b(self.lamps)),
            ("USE_CATCHER", b(self.catcher)),
            ("USE_NORMALS", b(self.normals)),
            ("USE_PROGRAMS", b(self.programs)),
            ("USE_PASSES", b(self.passes)),
            ("USE_LIGHTING", b(self.lighting)),
            ("USE_MEDIA", b(self.media)),
            ("USE_MOTION", b(self.motion)),
            ("USE_SPECTRAL", b(self.spectral)),
            ("USE_CUTAWAYS", b(self.cutaways)),
            ("USE_EDGES", b(self.edges)),
            ("USE_FIBRES", b(self.fibres)),
        ]
    }
}

/// How to build a GPU renderer.
#[derive(Clone, Debug, Default)]
pub struct RendererOptions {
    /// Folder for the driver pipeline cache (native, Vulkan); `None` turns the cache off.
    pub cache_dir: Option<PathBuf>,
    /// Kernel entry file; `None` uses `KERNEL_ENTRY`.
    pub kernel: Option<String>,
    /// Folder of WGSL files read before the embedded copies (native development); `None` uses the embedded files.
    pub shader_dir: Option<PathBuf>,
    /// Traversal to use; the environment variable `FORMSHOT_GPU_TRAVERSAL` wins over it when set.
    pub traversal: TraversalMode,
    /// Kernel variant compiled when the renderer is built, widened to cover the scene: `None` compiles the scene's
    /// own variant natively and every feature on WebAssembly (where later scene changes cannot compile without
    /// `specialise_async`); `Some(Features::NONE)` asks for the scene's own variant everywhere.
    pub features: Option<Features>,
}

/// The GPU path tracer for one snapshot, with the CPU renderer's shape: snapshot in, passes of samples, sums out.
#[cfg_attr(target_arch = "wasm32", allow(dead_code))]
pub struct GpuRenderer {
    ctx: Arc<GpuContext>,
    scene: GpuScene,
    accum: Accumulator,
    kernels: Vec<(Features, Traversal, Kernel)>,
    features: Features,
    traversal: TraversalReport,
    #[cfg(not(target_arch = "wasm32"))]
    hw: Option<crate::hwaccel::HwAccel>,
    hw_refused: Option<String>,
    adaptive_kernel: Kernel,
    opts: RendererOptions,
    refusals: Refusals,
    style: ImageStyle,
    settings: IntegratorSettings,
    camera: RenderCamera,
    adaptive: AdaptiveSettings,
    scale: f32,
    upscale: Upscale,
    width: u32,
    height: u32,
    stats: Stats,
    passes_total: u32,
    film: Option<GpuFramebuffer>,
    pixel_cost: f64,
    budget: f64,
    region: Option<PixelRect>,
    rebase: bool,
    passes: Passes,
    ao_distance: f32,
    #[cfg(not(target_arch = "wasm32"))]
    denoiser: Option<crate::denoise::GpuDenoiser>,
    denoise_note: Option<String>,
}

/// Refusal code of a pass set whose accumulation records do not fit the device's buffer or binding limits.
pub const PASS_MEMORY: &str = "pass_memory";

fn ao_for(passes: Passes, distance: f32) -> f32 {
    if passes.contains(PassKind::AmbientOcclusion) {
        distance
    } else {
        0.0
    }
}

fn pass_refusal(ctx: &GpuContext, width: u32, height: u32, passes: Passes) -> Option<Refusal> {
    let (bytes, fits) = accumulation_fits(ctx, width, height, &PassLayout::new(passes));
    (!fits).then(|| Refusal {
        kind: RefusalKind::Limit,
        code: PASS_MEMORY,
        message: format!(
            "{} passes on a {width} x {height} film need {bytes} bytes of accumulation, more than the device holds or binds",
            passes.len()
        ),
    })
}

/// Kernels kept compiled per renderer, most recent first.
const KERNEL_SLOTS: usize = 4;

fn settings_for(snapshot: &RenderSnapshot) -> IntegratorSettings {
    IntegratorSettings { max_bounces: snapshot.render.max_bounces, seed: snapshot.render.seed, ..Default::default() }
}

fn one_line(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ")
}

fn check_side(width: u32, height: u32) -> Result<()> {
    if width == 0 || height == 0 || width > crate::refusals::MAX_SIDE || height > crate::refusals::MAX_SIDE {
        return Err(GpuError::InvalidResolution { width, height });
    }
    Ok(())
}

/// Develops film means (film size `fw` x `fh`) to an output image of `w` x `h`: optional denoise at film size on the
/// CPU (the coverage too when `transparent`), then the upscale filter, then the display transform, exactly as
/// fsh-render-cpu's `Renderer::develop` (usable on WebAssembly after `framebuffer_async`).
#[allow(clippy::too_many_arguments)]
pub fn develop_means(
    means: &[PixelMean],
    fw: u32,
    fh: u32,
    w: u32,
    h: u32,
    style: &ImageStyle,
    transparent: bool,
    denoise: Option<DenoiseOptions>,
    upscale: Upscale,
) -> fsh_render_cpu::Image {
    let (radiance, alpha): (Vec<fsh_core::Rgb>, Vec<f32>) = match denoise {
        Some(o) if o.strength > 0.0 => {
            let par = !cfg!(target_arch = "wasm32");
            let radiance = fsh_render_cpu::denoise_options(means, fw, fh, &o, par);
            let alpha = if transparent { fsh_render_cpu::denoise_alpha(means, fw, fh, &o, par) } else { means.iter().map(|m| m.alpha).collect() };
            (radiance, alpha)
        }
        _ => (means.iter().map(|m| m.radiance).collect(), means.iter().map(|m| m.alpha).collect()),
    };
    develop_planes(&radiance, &alpha, fw, fh, w, h, style, transparent, upscale)
}

#[allow(clippy::too_many_arguments)]
fn develop_planes(
    radiance: &[fsh_core::Rgb],
    alpha: &[f32],
    fw: u32,
    fh: u32,
    w: u32,
    h: u32,
    style: &ImageStyle,
    transparent: bool,
    upscale: Upscale,
) -> fsh_render_cpu::Image {
    if (fw, fh) == (w, h) {
        return fsh_render_cpu::develop(radiance, alpha, w, h, style, transparent);
    }
    let (radiance, alpha) = fsh_render_cpu::upscale(radiance, alpha, fw, fh, w, h, upscale);
    fsh_render_cpu::develop(&radiance, &alpha, w, h, style, transparent)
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
        let scene = GpuScene::new(ctx.clone(), snapshot.clone(), None, settings)?;
        if let Some(r) = Refusals::stack(scene.host().bvh.stack_bound.max(scene.host().fibre_depth)) {
            refusals.list.push(r);
        }
        let blocking = refusals.blocking();
        if !blocking.is_empty() {
            return Err(GpuError::Refused(blocking));
        }
        let (passes, ao_distance) = (snapshot.render.passes, snapshot.render.ao_distance);
        if let Some(r) = pass_refusal(&ctx, width, height, passes) {
            return Err(GpuError::Refused(vec![r]));
        }
        let accum = Accumulator::with_passes(&ctx, width, height, PassLayout::new(passes), ao_for(passes, ao_distance))?;
        let adaptive = AdaptiveSettings::default();
        let features = Features::of(scene.host(), &snapshot);
        let layouts = [scene.layout(), accum.layout()];
        let (cache, dir) = (opts.cache_dir.as_deref(), opts.shader_dir.as_deref());
        let adaptive_kernel = Kernel::build(&ctx, ADAPTIVE_ENTRY, &layouts, &[], cache, dir).await?;
        let mut r = Self {
            ctx,
            scene,
            accum,
            kernels: Vec::new(),
            features,
            traversal: TraversalReport::default(),
            #[cfg(not(target_arch = "wasm32"))]
            hw: None,
            hw_refused: None,
            adaptive_kernel,
            opts,
            refusals,
            style,
            settings,
            camera: snapshot.camera,
            adaptive,
            scale: 1.0,
            upscale: Upscale::Bilinear,
            width,
            height,
            stats: Stats::default(),
            passes_total: 0,
            film: None,
            pixel_cost: 0.0,
            budget: DEFAULT_TIME_BUDGET,
            region: None,
            rebase: false,
            passes,
            ao_distance,
            #[cfg(not(target_arch = "wasm32"))]
            denoiser: None,
            denoise_note: None,
        };
        r.settle_traversal(None);
        let variant = match r.opts.features {
            Some(f) => f.union(&features),
            None if cfg!(target_arch = "wasm32") => Features::ALL,
            None => features,
        };
        let kernel = match r.compile(variant, r.traversal.active).await {
            Ok(k) => k,
            Err(e) if r.traversal.active == Traversal::Hardware => {
                r.fall_back(format!("the hardware kernel did not compile ({e})"));
                r.compile(variant, Traversal::Software).await?
            }
            Err(e) => return Err(e),
        };
        r.kernels.push((variant, r.traversal.active, kernel));
        r.ctx.check()?;
        Ok(r)
    }

    /// The compiled kernel for the current scene: its own variant, else one whose features cover it.
    fn kernel_entry(&self) -> Option<&(Features, Traversal, Kernel)> {
        let t = self.traversal.active;
        let same = |f: &Features, tt: &Traversal| *tt == t && *f == self.features;
        let covering = |f: &Features, tt: &Traversal| *tt == t && f.covers(&self.features);
        self.kernels.iter().find(|(f, tt, _)| same(f, tt)).or_else(|| self.kernels.iter().find(|(f, tt, _)| covering(f, tt)))
    }

    fn kernel(&self) -> Option<&Kernel> {
        self.kernel_entry().map(|(_, _, k)| k)
    }

    fn ready(&self) -> Result<()> {
        match self.kernel() {
            Some(_) => Ok(()),
            None => Err(GpuError::Shader(format!(
                "no compiled kernel covers this scene ({:?}); call specialise_async before rendering",
                self.features
            ))),
        }
    }

    /// True when the kernel for the current scene's own features is not compiled yet (WebAssembly compiles it only
    /// through `specialise_async`; until then a kernel with more features on renders, or rendering fails with a
    /// `Shader` error when none covers the scene).
    pub fn needs_specialise(&self) -> bool {
        let t = self.traversal.active;
        !self.kernels.iter().any(|(f, tt, _)| *tt == t && *f == self.features)
    }

    /// Compiles the kernel for the current scene's own features without blocking the thread (any target) and makes
    /// it current; returns whether a compile happened. A hardware kernel that does not compile falls back to the
    /// software traversal as `specialise` does.
    pub async fn specialise_async(&mut self) -> Result<bool> {
        let want = Features { passes: !self.passes.is_empty(), ..Features::of(self.scene.host(), self.scene.snapshot()) };
        self.features = want;
        let active = self.traversal.active;
        if let Some(i) = self.kernels.iter().position(|(f, t, _)| *f == want && *t == active) {
            let k = self.kernels.remove(i);
            self.kernels.insert(0, k);
            return Ok(false);
        }
        let k = match self.compile(want, active).await {
            Ok(k) => k,
            Err(e) if active == Traversal::Hardware => {
                self.fall_back(format!("the hardware kernel did not compile ({e})"));
                self.compile(want, Traversal::Software).await?
            }
            Err(e) => return Err(e),
        };
        self.kernels.insert(0, (want, self.traversal.active, k));
        self.kernels.truncate(KERNEL_SLOTS);
        Ok(true)
    }

    /// Compiles the megakernel for `features` in the `traversal` variant against the current bind group layouts.
    #[cfg_attr(target_arch = "wasm32", allow(unused_variables))]
    async fn compile(&self, features: Features, traversal: Traversal) -> Result<Kernel> {
        let entry = self.opts.kernel.as_deref().unwrap_or(KERNEL_ENTRY);
        let (cache, dir) = (self.opts.cache_dir.as_deref(), self.opts.shader_dir.as_deref());
        let constants = features.constants();
        #[cfg(not(target_arch = "wasm32"))]
        if traversal == Traversal::Hardware {
            let hw = self.hw.as_ref().ok_or_else(|| GpuError::Shader("no acceleration structures for the hardware kernel".into()))?;
            let layouts = [self.scene.layout(), self.accum.layout(), hw.layout()];
            return Kernel::build_variant(&self.ctx, entry, &layouts, &constants, cache, dir, true).await;
        }
        let layouts = [self.scene.layout(), self.accum.layout()];
        Kernel::build_variant(&self.ctx, entry, &layouts, &constants, cache, dir, false).await
    }

    /// Makes sure the kernel for the current scene features and traversal is compiled (native: compiles now when
    /// needed, falling back to the software traversal when the hardware kernel does not compile; WebAssembly cannot
    /// block, so it keeps rendering with a covering kernel until `specialise_async` runs).
    fn specialise(&mut self) -> Result<()> {
        let want = Features { passes: !self.passes.is_empty(), ..Features::of(self.scene.host(), self.scene.snapshot()) };
        self.features = want;
        let active = self.traversal.active;
        if let Some(i) = self.kernels.iter().position(|(f, t, _)| *f == want && *t == active) {
            let k = self.kernels.remove(i);
            self.kernels.insert(0, k);
            return Ok(());
        }
        #[cfg(not(target_arch = "wasm32"))]
        {
            let k = match pollster::block_on(self.compile(want, active)) {
                Ok(k) => k,
                Err(e) if active == Traversal::Hardware => {
                    self.fall_back(format!("the hardware kernel did not compile ({e})"));
                    return self.specialise();
                }
                Err(e) => return Err(e),
            };
            self.kernels.insert(0, (want, active, k));
            self.kernels.truncate(KERNEL_SLOTS);
        }
        Ok(())
    }

    /// Decides the traversal for the uploaded scene and brings the hardware structures up to date: nothing to do when
    /// `changes` touched neither geometry nor instances, the top level only when instances alone changed, new bottom
    /// levels for changed meshes when geometry changed, everything when `changes` is `None`. Any failure turns the
    /// software traversal on with a note in the report; it is never an error.
    #[cfg(not(target_arch = "wasm32"))]
    fn settle_traversal(&mut self, changes: Option<Changes>) {
        let (mode, source, note) = TraversalMode::resolve(self.opts.traversal);
        let by = match source {
            "environment" => format!("by {}", crate::traversal::TRAVERSAL_ENV),
            _ => "by the renderer option".to_string(),
        };
        let offered = self.ctx.has_ray_query();
        let want = match mode {
            TraversalMode::Software => false,
            TraversalMode::Hardware => true,
            TraversalMode::Auto => offered,
        };
        let mut report = TraversalReport { requested: mode, source, ..TraversalReport::default() };
        if let (true, Some(why)) = (want, self.hw_refused.clone()) {
            self.hw = None;
            report.fallback = true;
            report.reason = format!("hardware traversal unavailable: {why}; the software traversal runs");
        } else if want && self.scene.host().transport.instances {
            self.hw = None;
            report.fallback = true;
            report.reason = "hardware traversal unavailable: parts move within the shutter and ray-query structures hold \
                             still instances; the software traversal runs"
                .to_string();
        } else if !want {
            self.hw = None;
            report.reason = match mode {
                TraversalMode::Software => format!("software traversal asked for {by}"),
                _ => "the adapter offers no ray queries".to_string(),
            };
        } else {
            let built = match (self.hw.as_mut(), changes) {
                (Some(_), Some(c)) if !c.geometry && !c.instances => Ok(()),
                (Some(hw), Some(c)) => hw.rebuild(&self.scene, !c.geometry),
                _ => crate::hwaccel::HwAccel::new(self.ctx.clone(), &self.scene).map(|h| self.hw = Some(h)),
            };
            match built {
                Ok(()) => {
                    let a = self.hw.as_ref().map(|h| h.report().clone()).unwrap_or_default();
                    report.active = Traversal::Hardware;
                    let why = match mode {
                        TraversalMode::Hardware => format!("hardware traversal asked for {by}"),
                        _ => "the adapter offers ray queries".to_string(),
                    };
                    report.reason = format!("{why}; acceleration structures hold {} meshes and {} instances", a.meshes, a.instances);
                    report.accel = Some(a);
                }
                Err(e) => {
                    self.hw = None;
                    report.fallback = true;
                    report.reason = format!("hardware traversal unavailable: {}; the software traversal runs", one_line(&e));
                }
            }
        }
        if let Some(n) = note {
            report.reason = format!("{}; {n}", report.reason);
        }
        self.scene.set_hw_tlas(report.active == Traversal::Hardware);
        self.traversal = report;
    }

    #[cfg(target_arch = "wasm32")]
    fn settle_traversal(&mut self, _changes: Option<Changes>) {
        let (mode, source, _) = TraversalMode::resolve(self.opts.traversal);
        self.traversal = TraversalReport {
            requested: mode,
            source,
            active: Traversal::Software,
            reason: "WebAssembly builds trace with the software traversal: WebGPU offers no ray queries".into(),
            fallback: mode == TraversalMode::Hardware,
            accel: None,
        };
    }

    /// Drops the hardware structures and runs the software traversal from now on, with `why` in the report.
    fn fall_back(&mut self, why: String) {
        #[cfg(not(target_arch = "wasm32"))]
        {
            self.hw = None;
        }
        let why = one_line(&why);
        self.hw_refused = Some(why.clone());
        self.scene.set_hw_tlas(false);
        let t = &mut self.traversal;
        t.active = Traversal::Software;
        t.fallback = true;
        t.accel = None;
        t.reason = format!("hardware traversal unavailable: {why}; the software traversal runs");
    }

    fn film_aspect(&self) -> f32 {
        self.width.max(1) as f32 / self.height.max(1) as f32
    }

    fn adaptive_refusal(&self) -> Option<Refusal> {
        (self.adaptive.enabled && self.accum.bands().len() > 1).then(|| Refusal {
            kind: RefusalKind::Feature,
            code: "adaptive_bands",
            message: format!(
                "adaptive sampling on a film split into {} bands is not ported: neighbours across band edges are not seen",
                self.accum.bands().len()
            ),
        })
    }

    fn refresh_refusals(&mut self) {
        self.refusals.list.retain(|r| r.code != "adaptive_bands");
        if let Some(r) = self.adaptive_refusal() {
            self.refusals.list.push(r);
        }
    }

    /// Moves to a new snapshot, uploading only what changed; resets accumulation unless nothing but the display changed.
    pub fn set_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<Changes> {
        let changes = self.apply_snapshot(snapshot)?;
        self.reset();
        Ok(changes)
    }

    /// Moves to a snapshot that differs from the current one only in the materials or part colours of `instances`
    /// (snapshot indices; same meshes, placement, lights, environment and render settings), clearing accumulation
    /// only over the film rectangle those parts covered, grown by `pad` pixels. Returns the cleared rectangle, `None`
    /// when no pixel showed them. A scene that moves within the shutter is reset whole, as on the CPU engine: a moving
    /// part's streak reaches beyond the pixels its first hit at the shutter's middle covers.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn update_region(&mut self, snapshot: Arc<RenderSnapshot>, instances: &[u32], pad: u32) -> Result<Option<PixelRect>> {
        let moving = self.scene.snapshot().has_motion() || snapshot.has_motion();
        let rect = if instances.is_empty() || moving { None } else { self.instances_rect(instances)? };
        let (fw, fh) = self.film_size();
        self.apply_snapshot(snapshot)?;
        if moving || self.film_size() != (fw, fh) {
            self.reset();
            return Ok(Some(PixelRect { x0: 0, y0: 0, x1: fw, y1: fh }));
        }
        let rect = rect.map(|q| q.padded(pad, fw, fh));
        if let Some(q) = rect {
            self.reset_region(q);
        }
        Ok(rect)
    }

    fn apply_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<Changes> {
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
        self.camera = snapshot.camera;
        let changes = self.scene.update(snapshot)?;
        self.scene.set_settings(self.settings);
        self.settle_traversal(Some(changes));
        if let Some(r) = Refusals::stack(self.scene.host().bvh.stack_bound.max(self.scene.host().fibre_depth)) {
            refusals.list.push(r);
        }
        refusals.list.extend(self.refusals.list.iter().filter(|r| r.code == TEXTURE_MEMORY).cloned());
        self.refusals = refusals;
        let blocking = self.refusals.blocking();
        if !blocking.is_empty() {
            return Err(GpuError::Refused(blocking));
        }
        if w != self.width || h != self.height {
            check_side(w, h)?;
            self.width = w;
            self.height = h;
        }
        let (passes, ao) = (self.scene.snapshot().render.passes, self.scene.snapshot().render.ao_distance);
        if passes != self.passes || ao != self.ao_distance {
            self.set_passes(passes, ao)?;
        }
        self.refit_film()?;
        self.specialise()?;
        self.refresh_refusals();
        Ok(changes)
    }

    /// Asks for `passes` beside the beauty (empty for the beauty alone) with ambient occlusion rays of `ao_distance`
    /// metres: reallocates the film with the pass records and resets. A set whose records would not fit the device is
    /// refused with Limit code `pass_memory` (kept in `refusals()`), and the renderer keeps its current passes.
    pub fn set_passes(&mut self, passes: Passes, ao_distance: f32) -> Result<()> {
        let ao = if ao_distance.is_finite() && ao_distance > 0.0 { ao_distance } else { DEFAULT_AO_DISTANCE };
        self.refusals.list.retain(|r| r.code != PASS_MEMORY);
        let (fw, fh) = scaled_size(self.width, self.height, self.scale);
        if let Some(r) = pass_refusal(&self.ctx, fw, fh, passes) {
            self.refusals.list.push(r.clone());
            return Err(GpuError::Refused(vec![r]));
        }
        self.accum = Accumulator::with_passes(&self.ctx, fw, fh, PassLayout::new(passes), ao_for(passes, ao))?;
        self.passes = passes;
        self.ao_distance = ao;
        self.refresh_refusals();
        self.reset();
        self.specialise()
    }

    /// Passes asked for.
    pub fn passes(&self) -> Passes {
        self.passes
    }

    /// Every asked pass at film size in `PassKind::ALL` order, read back from the device (blocks; native); the same
    /// shapes as the CPU renderer's `pass_buffers`.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn pass_buffers(&mut self) -> Result<Vec<fsh_render_cpu::PassBuffer>> {
        let snap = self.scene.snapshot().clone();
        Ok(self.framebuffer()?.pass_buffers(&snap))
    }

    /// Every asked pass at film size developed for viewing with the display style (`develop_pass`), in
    /// `PassKind::ALL` order (blocks; native); the same images as the CPU renderer's `developed_passes`.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn developed_passes(&mut self) -> Result<Vec<(PassKind, fsh_render_cpu::Image)>> {
        let style = self.style;
        Ok(self.pass_buffers()?.iter().map(|b| (b.kind, fsh_render_cpu::develop_pass(b, &style))).collect())
    }

    /// One asked pass at film size, `None` when it was not asked for (blocks; native).
    #[cfg(not(target_arch = "wasm32"))]
    pub fn pass_buffer(&mut self, kind: PassKind) -> Result<Option<fsh_render_cpu::PassBuffer>> {
        Ok(self.pass_buffers()?.into_iter().find(|b| b.kind == kind))
    }

    /// Supplies the pixels of an image environment; rebuilds its tables and resets. An image whose tables would not fit
    /// one storage binding is refused (code `environment_size`), keeping the current environment.
    pub fn set_environment_image(&mut self, image: Option<EnvImage>) -> Changes {
        self.refusals.list.retain(|r| r.code != "environment_size");
        if let Some(img) = &image {
            let floats = img.width as u64 * img.height as u64 * 5 + img.height as u64 * 2 + 1;
            let bytes = (floats + self.scene.host().tables.len() as u64) * 4;
            let bind = self.ctx.limits().max_storage_buffer_binding_size;
            if bytes > bind {
                self.refusals.list.push(Refusal {
                    kind: RefusalKind::Limit,
                    code: "environment_size",
                    message: format!("a {} x {} environment needs {bytes} bytes of tables, the device binds at most {bind}", img.width, img.height),
                });
                return Changes::default();
            }
        }
        let c = self.scene.set_environment_image(image);
        let _ = self.specialise();
        self.reset();
        c
    }

    /// Supplies the pixels of the textures the snapshot's material programs sample (`RenderSnapshot::textures` order,
    /// as the engine's texture loader builds them for the CPU renderer), or clears them with `None` (every lookup then
    /// gives its fallback); resets accumulation. A set whose texels do not fit the `tables` binding with the lighting
    /// tables and programs is refused (Limit code `texture_memory` in `refusals()`), keeping the current pixels.
    pub fn set_textures(&mut self, textures: Option<TextureSet>) -> Changes {
        self.refusals.list.retain(|r| r.code != TEXTURE_MEMORY);
        match self.scene.set_textures(textures) {
            Ok(c) => {
                self.reset();
                c
            }
            Err(GpuError::Refused(list)) => {
                self.refusals.list.extend(list);
                Changes::default()
            }
            Err(e) => {
                self.refusals.list.push(Refusal { kind: RefusalKind::Limit, code: TEXTURE_MEMORY, message: e.to_string() });
                Changes::default()
            }
        }
    }

    /// Supplies the IES tables of the snapshot's lamps (`RenderLighting::ies` order, as the engine loads them for the
    /// CPU renderer; a missing one stands as the uniform table); resets accumulation. Tables that do not fit the
    /// `tables` binding are refused (Limit code `texture_memory`), keeping the current ones.
    pub fn set_ies(&mut self, tables: Vec<Arc<fsh_scene::lighting::IesTable>>) -> Changes {
        self.refusals.list.retain(|r| r.code != TEXTURE_MEMORY);
        match self.scene.set_ies(tables) {
            Ok(c) => {
                let _ = self.specialise();
                self.reset();
                c
            }
            Err(GpuError::Refused(list)) => {
                self.refusals.list.extend(list);
                Changes::default()
            }
            Err(e) => {
                self.refusals.list.push(Refusal { kind: RefusalKind::Limit, code: TEXTURE_MEMORY, message: e.to_string() });
                Changes::default()
            }
        }
    }

    /// Moves the camera: writes only the camera block of the frame uniform (`FRAME_CAMERA_BYTES`, 108 bytes, lens
    /// settings included); resets accumulation.
    pub fn update_camera(&mut self, camera: &RenderCamera) -> Changes {
        self.camera = *camera;
        let aspect = self.film_aspect();
        let c = self.scene.update_camera_block(camera, aspect);
        if c.bytes > crate::layout::FRAME_CAMERA_BYTES {
            let _ = self.specialise();
        }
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

    /// Changes adaptive sampling; keeps the samples and re-decides on the device which pixels are retired. Never
    /// recompiles: the megakernel reads adaptive sampling from a frame flag.
    pub fn set_adaptive(&mut self, adaptive: AdaptiveSettings) -> Result<()> {
        self.adaptive = adaptive;
        self.scene.set_adaptive_flag(adaptive.enabled);
        self.refresh_refusals();
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("retire") });
        self.encode_retire(&mut enc);
        self.ctx.queue().submit([enc.finish()]);
        self.film = None;
        Ok(())
    }

    /// Adaptive sampling settings.
    pub fn adaptive(&self) -> &AdaptiveSettings {
        &self.adaptive
    }

    fn refit_film(&mut self) -> Result<bool> {
        let (fw, fh) = scaled_size(self.width, self.height, self.scale);
        let changed = fw != self.accum.width() || fh != self.accum.height();
        if changed {
            let layout = PassLayout::new(self.passes);
            self.accum = Accumulator::with_passes(&self.ctx, fw, fh, layout, ao_for(self.passes, self.ao_distance))?;
        }
        let cam = self.camera;
        let aspect = self.film_aspect();
        self.scene.update_camera(&cam, fw, fh, aspect);
        let region = self.film_region();
        self.scene.set_region(region);
        Ok(changed)
    }

    /// Limits later passes and the convergence statistics (`min_samples`, `max_samples`, `converged`, and `samples`
    /// outside adaptive sampling) to `rect` in output image pixels, clipped to the image; `None` lifts the limit.
    /// Every sum is kept; pixels outside keep their samples and are still developed. The pass count behind
    /// `samples` restarts from the fewest samples in the new area at the next readback.
    pub fn set_region(&mut self, rect: Option<PixelRect>) {
        let rect = rect.filter(|r| r.x1 > r.x0 && r.y1 > r.y0);
        if rect == self.region {
            return;
        }
        self.region = rect;
        let region = self.film_region();
        self.scene.set_region(region);
        self.film = None;
        self.rebase = true;
    }

    /// The render region in output image pixels, if one is set.
    pub fn region(&self) -> Option<PixelRect> {
        self.region
    }

    /// The render region in film pixels (scaled with the resolution scale, at least one pixel), clipped to the film.
    pub fn film_region(&self) -> Option<PixelRect> {
        let r = self.region?;
        let (fw, fh) = (self.accum.width(), self.accum.height());
        let map = |v: u32, film: u32, full: u32, up: bool| {
            let x = v as f64 * film as f64 / full.max(1) as f64;
            (if up { x.ceil() } else { x.floor() }).clamp(0.0, film as f64) as u32
        };
        let x0 = map(r.x0, fw, self.width, false).min(fw.saturating_sub(1));
        let y0 = map(r.y0, fh, self.height, false).min(fh.saturating_sub(1));
        let x1 = map(r.x1, fw, self.width, true).max(x0 + 1).min(fw);
        let y1 = map(r.y1, fh, self.height, true).max(y0 + 1).min(fh);
        Some(PixelRect { x0, y0, x1, y1 })
    }

    /// Changes the image size; reallocates the film and resets.
    pub fn set_resolution(&mut self, width: u32, height: u32) -> Result<()> {
        check_side(width, height)?;
        self.width = width;
        self.height = height;
        self.refit_film()?;
        self.refresh_refusals();
        self.reset();
        Ok(())
    }

    /// Renders later passes at `scale` (clamped to [1/16, 1]) of the output size, enlarged by `develop`; a change of
    /// film size resets accumulation, the scene stays uploaded.
    pub fn set_resolution_scale(&mut self, scale: f32) -> Result<()> {
        let s = if scale.is_finite() { scale.clamp(MIN_RESOLUTION_SCALE, 1.0) } else { 1.0 };
        if s == self.scale {
            return Ok(());
        }
        self.scale = s;
        if self.refit_film()? {
            self.refresh_refusals();
            self.reset();
        }
        Ok(())
    }

    /// Resolution scale in force.
    pub fn resolution_scale(&self) -> f32 {
        self.scale
    }

    /// How `develop` enlarges a scaled film to the output size.
    pub fn set_upscale(&mut self, upscale: Upscale) {
        self.upscale = upscale;
    }

    /// Upscale filter in force.
    pub fn upscale(&self) -> Upscale {
        self.upscale
    }

    /// Film size in pixels (the output size scaled by the resolution scale).
    pub fn film_size(&self) -> (u32, u32) {
        (self.accum.width(), self.accum.height())
    }

    /// Wall time one dispatch aims for, in seconds.
    pub fn set_time_budget(&mut self, seconds: f64) {
        self.budget = if seconds.is_finite() && seconds > 0.0 { seconds } else { DEFAULT_TIME_BUDGET };
    }

    /// Clears the film and statistics.
    pub fn reset(&mut self) {
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("reset") });
        self.accum.reset(&mut enc);
        self.ctx.queue().submit([enc.finish()]);
        self.stats = Stats::default();
        self.film = None;
    }

    /// Clears accumulation inside `rect` (film pixels) only; pixels outside keep every bit. Adaptive retirement is
    /// re-decided on the device.
    pub fn reset_region(&mut self, rect: PixelRect) {
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("reset region") });
        self.accum.clear_region(&mut enc, rect);
        self.encode_retire(&mut enc);
        self.ctx.queue().submit([enc.finish()]);
        self.film = None;
    }

    /// Records one megakernel dispatch over every band: `samples` samples on rows `phase, phase + step, ...` of each
    /// band. Returns the pixel samples asked for. The band words must have been written for this submission.
    fn encode_dispatch(&self, enc: &mut wgpu::CommandEncoder, samples: u32, step: u32, phase: u32) -> u64 {
        let mut work = 0u64;
        let Some(kernel) = self.kernel() else { return 0 };
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("pass"), timestamp_writes: None });
        pass.set_pipeline(&kernel.pipeline);
        pass.set_bind_group(0, self.scene.group(), &[]);
        #[cfg(not(target_arch = "wasm32"))]
        if let (Traversal::Hardware, Some(hw)) = (self.traversal.active, self.hw.as_ref()) {
            pass.set_bind_group(crate::layout::GROUP_HW, hw.group(), &[]);
        }
        for (b, g) in self.accum.bands().iter().zip(self.accum.groups()) {
            if phase >= b.rows {
                continue;
            }
            let rows = (b.rows - phase).div_ceil(step.max(1));
            pass.set_bind_group(1, g, &[]);
            pass.dispatch_workgroups(b.width.div_ceil(WORKGROUP_X), rows.div_ceil(WORKGROUP_Y), 1);
            work += b.width as u64 * rows as u64 * samples as u64;
        }
        work
    }

    /// Records the adaptive kernel over every band (retire and revive, or clear the flags when adaptive sampling is
    /// off). Writes the band words, so it must not share a submission with an interleaved dispatch.
    fn encode_retire(&mut self, enc: &mut wgpu::CommandEncoder) {
        let a = self.adaptive;
        self.accum.write_bands(&self.ctx, 1, 0, Some(&a));
        let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("retire"), timestamp_writes: None });
        pass.set_pipeline(&self.adaptive_kernel.pipeline);
        pass.set_bind_group(0, self.scene.group(), &[]);
        for (b, g) in self.accum.bands().iter().zip(self.accum.groups()) {
            pass.set_bind_group(1, g, &[]);
            pass.dispatch_workgroups(b.width.div_ceil(WORKGROUP_X), b.rows.div_ceil(WORKGROUP_Y), 1);
        }
    }

    fn submit_dispatch(&mut self, samples: u32, step: u32, phase: u32) -> u64 {
        self.scene.write_pass(samples, self.passes_total);
        self.accum.write_bands(&self.ctx, step, phase, None);
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("pass") });
        let work = self.encode_dispatch(&mut enc, samples, step, phase);
        self.ctx.queue().submit([enc.finish()]);
        self.passes_total = self.passes_total.wrapping_add(1);
        self.film = None;
        work
    }

    fn submit_retire(&mut self) {
        if !self.adaptive.enabled {
            return;
        }
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("retire") });
        self.encode_retire(&mut enc);
        self.ctx.queue().submit([enc.finish()]);
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn wait(&self) -> Result<()> {
        self.ctx.device().poll(wgpu::PollType::wait_indefinitely()).map_err(|e| GpuError::DeviceLost(e.to_string()))?;
        self.ctx.check()
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn timed_dispatch(&mut self, samples: u32, step: u32, phase: u32) -> Result<()> {
        let t = std::time::Instant::now();
        let work = self.submit_dispatch(samples, step, phase);
        self.wait()?;
        let s = t.elapsed().as_secs_f64();
        if work > 0 {
            let c = s / work as f64;
            self.pixel_cost = if self.pixel_cost > 0.0 { 0.5 * (self.pixel_cost + c) } else { c };
        }
        Ok(())
    }

    /// Adds `samples` samples to every pixel and waits for the device (native). Work is cut into dispatches of about
    /// the time budget: several samples per dispatch when a full-frame sample is quick, otherwise one sample split over
    /// interleaved rows. `cancel` is checked between dispatches; a cancelled pass leaves some pixels a sample ahead.
    /// Fails once the device is lost; results after that point are discarded.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> Result<PassReport> {
        self.ctx.check()?;
        self.ready()?;
        let start = std::time::Instant::now();
        let (fw, fh) = self.film_size();
        let pixels = fw as f64 * fh as f64;
        let mut done = 0u32;
        let mut complete = true;
        'pass: while done < samples {
            if cancel.load(Ordering::Relaxed) {
                complete = false;
                break;
            }
            let full = self.pixel_cost * pixels;
            if full > 0.0 && full <= self.budget {
                let k = ((self.budget / full).floor() as u32).clamp(1, samples - done);
                self.timed_dispatch(k, 1, 0)?;
                done += k;
                continue;
            }
            let rows = self.accum.bands().iter().map(|b| b.rows).max().unwrap_or(1).max(1);
            let step = if full > 0.0 { (full / self.budget).ceil().min(rows as f64) as u32 } else { PROBE_INTERLEAVE.min(rows) };
            for phase in 0..step.max(1) {
                if cancel.load(Ordering::Relaxed) {
                    complete = false;
                    break 'pass;
                }
                self.timed_dispatch(1, step, phase)?;
            }
            done += 1;
        }
        self.submit_retire();
        self.wait()?;
        Ok(self.account(samples, complete, start.elapsed().as_secs_f64()))
    }

    /// `set_resolution_scale(scale)` then `render_pass(samples)`: the interaction regime calls this with 1 sample and a
    /// reduced scale while the camera moves, and with scale 1 once it settles.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn render_pass_scaled(&mut self, samples: u32, scale: f32, cancel: &AtomicBool) -> Result<PassReport> {
        self.set_resolution_scale(scale)?;
        self.render_pass(samples, cancel)
    }

    /// Submits `samples` samples on every pixel in one dispatch without waiting (WebAssembly, or a native caller that
    /// reads back later); keep `samples` small enough for the platform's dispatch time limit.
    pub fn submit(&mut self, samples: u32, cancel: &AtomicBool) -> Result<PassReport> {
        self.ctx.check()?;
        self.ready()?;
        if cancel.load(Ordering::Relaxed) {
            return Ok(self.account(samples, false, 0.0));
        }
        self.submit_dispatch(samples, 1, 0);
        self.submit_retire();
        Ok(self.account(samples, true, 0.0))
    }

    fn account(&mut self, samples: u32, complete: bool, seconds: f64) -> PassReport {
        self.stats.seconds += seconds;
        self.stats.passes += 1;
        if complete {
            self.stats.requested = self.stats.requested.saturating_add(samples);
        }
        self.stats.samples = self.stats.requested;
        PassReport { samples, complete, rays: 0, seconds }
    }

    fn take_film(&mut self, mut f: GpuFramebuffer) {
        f.finish(&self.scene.host().instance_ids, self.adaptive.enabled);
        self.stats.rays = f.rays();
        let (total, min, max, retired) = match self.film_region() {
            None => (f.width() as usize * f.height() as usize, f.min_samples(), f.max_samples(), f.retired()),
            Some(r) => {
                let w = f.width() as usize;
                let inside = f.pixels().iter().enumerate().filter(|(i, _)| {
                    let (x, y) = ((i % w) as u32, (i / w) as u32);
                    x >= r.x0 && x < r.x1 && y >= r.y0 && y < r.y1
                });
                let (mut n, mut lo, mut hi, mut ret) = (0usize, u32::MAX, 0u32, 0usize);
                for (_, p) in inside {
                    n += 1;
                    lo = lo.min(p.count);
                    hi = hi.max(p.count);
                    ret += usize::from(p.retired);
                }
                (n, if n == 0 { 0 } else { lo }, hi, ret)
            }
        };
        let total = total.max(1);
        if std::mem::take(&mut self.rebase) {
            self.stats.requested = min;
        }
        self.stats.min_samples = min;
        self.stats.max_samples = max;
        self.stats.converged = if self.adaptive.enabled { retired as f32 / total as f32 } else { 0.0 };
        self.stats.samples = if self.adaptive.enabled { self.stats.requested } else { self.stats.min_samples };
        self.film = Some(f);
    }

    /// The accumulated sums, read back once per pass and cached (blocks; native). Instance ids are snapshot indices;
    /// statistics are refreshed from the sums (rays, sample counts, converged share).
    #[cfg(not(target_arch = "wasm32"))]
    pub fn framebuffer(&mut self) -> Result<&GpuFramebuffer> {
        if self.film.is_none() {
            let f = self.accum.read(&self.ctx)?;
            self.take_film(f);
        }
        self.film.as_ref().ok_or_else(|| GpuError::Readback("no film".into()))
    }

    /// The accumulated sums without blocking the thread.
    pub async fn framebuffer_async(&mut self) -> Result<&GpuFramebuffer> {
        if self.film.is_none() {
            let f = self.accum.read_async(&self.ctx).await?;
            self.take_film(f);
        }
        self.film.as_ref().ok_or_else(|| GpuError::Readback("no film".into()))
    }

    /// Row-major means of every film pixel, with the denoiser guides (albedo, normal, depth) the card accumulated.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn means(&mut self) -> Result<Vec<PixelMean>> {
        Ok(self.framebuffer()?.means())
    }

    /// Row-major first-hit instance ids of the film (snapshot indices, `NO_INSTANCE` for none).
    #[cfg(not(target_arch = "wasm32"))]
    pub fn instance_ids(&mut self) -> Result<Vec<u32>> {
        Ok(self.framebuffer()?.instance_ids())
    }

    /// Film rectangle covered by the given snapshot instance indices in the first-hit id buffer.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn instances_rect(&mut self, instances: &[u32]) -> Result<Option<PixelRect>> {
        let w = self.film_size().0;
        Ok(fsh_render_cpu::instance_rect(&self.framebuffer()?.instance_ids(), w, instances))
    }

    /// Denoised copy of the mean radiance at film size with `options`, on the device when the film is one band,
    /// otherwise on the CPU from the read-back means.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn denoised(&mut self, options: &DenoiseOptions) -> Result<Vec<fsh_core::Rgb>> {
        if let Some(d) = self.denoise_on_device(options, false)? {
            return Ok(d.pixels.iter().map(|p| fsh_core::Rgb::new(p[0], p[1], p[2])).collect());
        }
        let (w, h) = self.film_size();
        let means = self.framebuffer()?.means();
        Ok(fsh_render_cpu::denoise_options(&means, w, h, options, true))
    }

    /// Denoises the film where it lives with the WGSL port of fsh-denoise (the coverage too when `alpha`) and reads
    /// back only the result: radiance and coverage at film size. `None` when the film is split into bands or the
    /// strength is not above 0; the caller then denoises on the CPU. Pipelines are compiled on the first call.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn denoise_on_device(&mut self, options: &DenoiseOptions, alpha: bool) -> Result<Option<crate::denoise::DeviceDenoise>> {
        if !crate::denoise::fits(&self.accum) || options.strength.is_nan() || options.strength <= 0.0 {
            return Ok(None);
        }
        if self.denoiser.is_none() {
            self.denoiser = Some(crate::denoise::GpuDenoiser::new(&self.ctx)?);
        }
        let Some(d) = self.denoiser.as_mut() else { return Ok(None) };
        let out = d.run(&self.ctx, &self.accum, options, alpha)?;
        if let Some(o) = &out {
            self.stats.rays = o.rays;
        }
        Ok(out)
    }

    /// Develops the current accumulation at the output size with the display style, optionally denoised (at film
    /// size on the device, guided by the card's albedo, normal, variance and depth; the coverage too on a transparent
    /// background), then enlarged with the upscale filter, as fsh-render-cpu does. A film split into bands is read
    /// back and denoised on the CPU.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn develop(&mut self, denoise: Option<DenoiseOptions>) -> Result<fsh_render_cpu::Image> {
        let (w, h, style) = (self.width, self.height, self.style);
        let (fw, fh) = self.film_size();
        let transparent = self.scene.snapshot().environment.background == fsh_scene::BackgroundMode::Transparent;
        if let Some(o) = denoise.filter(|o| o.strength > 0.0) {
            match self.denoise_on_device(&o, transparent) {
                Ok(Some(d)) => {
                    self.denoise_note = None;
                    let radiance: Vec<fsh_core::Rgb> = d.pixels.iter().map(|p| fsh_core::Rgb::new(p[0], p[1], p[2])).collect();
                    let alpha: Vec<f32> = d.pixels.iter().map(|p| p[3]).collect();
                    return Ok(develop_planes(&radiance, &alpha, fw, fh, w, h, &style, transparent, self.upscale));
                }
                Ok(None) => {}
                Err(e @ GpuError::DeviceLost(_)) => return Err(e),
                Err(e) => {
                    self.denoiser = None;
                    self.denoise_note = Some(format!("the device denoiser failed ({}); the CPU denoiser ran", one_line(&e.to_string())));
                }
            }
        }
        let means = self.framebuffer()?.means();
        Ok(develop_means(&means, fw, fh, w, h, &style, transparent, denoise, self.upscale))
    }

    /// Why the last denoised develop ran on the CPU instead of the device, when it did because the device denoiser
    /// failed (a film split into bands is not a failure and leaves no note).
    pub fn denoise_note(&self) -> Option<&str> {
        self.denoise_note.as_deref()
    }

    /// The film on the device (accumulation buffer, bands and their bind groups), for presenting it without readback.
    pub fn accumulator(&self) -> &Accumulator {
        &self.accum
    }

    /// Whether the device was lost, with the reason; every call after that fails with `GpuError::DeviceLost`.
    pub fn device_lost(&self) -> Option<String> {
        self.ctx.lost()
    }

    /// What this snapshot asks of the GPU path that it does not do yet, or that does not fit.
    pub fn refusals(&self) -> &Refusals {
        &self.refusals
    }

    /// Statistics since the last reset (`samples` is exact after a readback, otherwise the count of complete passes).
    pub fn stats(&self) -> Stats {
        self.stats
    }

    /// `stats()` with the traversal in use and why, for the engine's status line.
    pub fn statistics(&self) -> GpuStats {
        let t = &self.traversal;
        GpuStats { base: self.stats, traversal: t.active, traversal_reason: t.reason.clone(), accel: t.accel.clone() }
    }

    /// Which traversal runs (software BVH or hardware ray queries), what was asked for and why.
    pub fn traversal(&self) -> &TraversalReport {
        &self.traversal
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
        let k = self.kernel().unwrap_or_else(|| &self.kernels[0].2);
        (&k.entry, k.hash, k.lines, &k.cache)
    }

    /// The features the current scene uses.
    pub fn features(&self) -> Features {
        self.features
    }

    /// The features of the kernel that renders the current scene (`None` when no compiled kernel covers it).
    pub fn kernel_features(&self) -> Option<Features> {
        self.kernel_entry().map(|(f, _, _)| *f)
    }

    /// Bytes held on the device by the scene, the film and the denoiser's planes (none before the first denoise).
    pub fn device_bytes(&self) -> u64 {
        #[cfg(not(target_arch = "wasm32"))]
        let planes = self.denoiser.as_ref().map_or(0, |d| d.device_bytes());
        #[cfg(target_arch = "wasm32")]
        let planes = 0;
        self.scene.device_bytes() + self.accum.device_bytes() + planes
    }
}
