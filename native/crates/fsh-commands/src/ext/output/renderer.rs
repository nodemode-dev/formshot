//! The renderer of one queued job: the CPU path tracer or a GPU tracer of its own, beside the viewport's.

use crate::device::{self, Failed};
use fsh_render_cpu::{EnvImage, PassBuffer, PixelMean, Renderer};
use fsh_render_gpu::{ContextOptions, GpuContext, GpuError, GpuRenderer, RendererOptions};
use fsh_scene::fsh_materials::TextureSet;
use fsh_scene::lighting::IesTable;
use fsh_scene::RenderSnapshot;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::atomic::AtomicBool;
use std::sync::Arc;

/// What a job renders with, and what it needs to start over on the CPU.
pub(crate) struct Inputs {
    pub snapshot: Arc<RenderSnapshot>,
    pub env: Option<EnvImage>,
    pub textures: Option<TextureSet>,
    pub ies: Vec<Arc<IesTable>>,
    pub threads: usize,
}

pub(crate) enum JobRenderer {
    Cpu(Box<Renderer>),
    Gpu { r: Box<GpuRenderer>, id: String, backend: String },
}

fn gpu_error(e: GpuError) -> String {
    match e {
        GpuError::Refused(list) => format!("the GPU engine refuses this scene: {}", list.iter().map(|r| r.message.clone()).collect::<Vec<_>>().join("; ")),
        e => e.to_string(),
    }
}

impl JobRenderer {
    /// The CPU path tracer on the job's scene.
    pub(crate) fn cpu(inputs: &Inputs) -> Result<Self, String> {
        let mut r = Renderer::with_threads(Arc::clone(&inputs.snapshot), inputs.threads).map_err(|e| e.to_string())?;
        r.set_clock(crate::clock::source());
        if inputs.env.is_some() {
            r.set_environment_image(inputs.env.clone());
        }
        if inputs.textures.is_some() {
            r.set_textures(inputs.textures.clone());
        }
        if !inputs.ies.is_empty() {
            r.set_ies(inputs.ies.clone());
        }
        Ok(JobRenderer::Cpu(Box::new(r)))
    }

    /// A renderer for `device` (`cpu`, `gpu` or `gpu:<n>`); a GPU that is unknown, failed earlier, refuses the scene
    /// or cannot open gives the CPU path tracer and the reason.
    pub(crate) fn open(device_id: &str, inputs: &Inputs, failed: &Failed) -> Result<(Self, Option<String>), String> {
        if device_id == device::CPU {
            return Ok((Self::cpu(inputs)?, None));
        }
        let id = if device_id == "gpu" { device::preferred_gpu(failed) } else { Some(device_id.to_string()) };
        let Some(id) = id else {
            return Ok((Self::cpu(inputs)?, Some(device::fallback_note(device_id, "there is no usable GPU adapter"))));
        };
        match Self::gpu(&id, inputs, failed) {
            Ok(r) => Ok((r, None)),
            Err(why) => Ok((Self::cpu(inputs)?, Some(device::fallback_note(&id, &why)))),
        }
    }

    fn gpu(id: &str, inputs: &Inputs, failed: &Failed) -> Result<Self, String> {
        if let Some(why) = failed.get(id) {
            return Err(format!("it failed earlier in this session: {why}"));
        }
        let index: usize = id.strip_prefix("gpu:").and_then(|n| n.parse().ok()).ok_or_else(|| format!("{id} is not a device id"))?;
        if let Some(why) = device::refusal(id, &inputs.snapshot) {
            return Err(format!("the GPU engine refuses this scene: {why}"));
        }
        let made = catch_unwind(AssertUnwindSafe(|| -> Result<GpuRenderer, GpuError> {
            let ctx = Arc::new(GpuContext::open_index(&ContextOptions::default(), Some(index))?);
            let mut r = pollster::block_on(GpuRenderer::with_context(ctx, Arc::clone(&inputs.snapshot), RendererOptions::default()))?;
            if inputs.env.is_some() {
                r.set_environment_image(inputs.env.clone());
            }
            if inputs.textures.is_some() {
                r.set_textures(inputs.textures.clone());
            }
            if !inputs.ies.is_empty() {
                r.set_ies(inputs.ies.clone());
            }
            r.context().check()?;
            Ok(r)
        }));
        let r = match made {
            Ok(Ok(r)) => r,
            Ok(Err(e)) => return Err(gpu_error(e)),
            Err(_) => return Err("the GPU driver stopped with an internal error".into()),
        };
        let blocking = r.refusals().blocking();
        if !blocking.is_empty() {
            return Err(gpu_error(GpuError::Refused(blocking)));
        }
        let backend = r.context().report().backend.clone();
        Ok(JobRenderer::Gpu { r: Box::new(r), id: id.to_string(), backend })
    }

    pub(crate) fn device(&self) -> &str {
        match self {
            JobRenderer::Cpu(_) => device::CPU,
            JobRenderer::Gpu { id, .. } => id,
        }
    }

    pub(crate) fn backend(&self) -> &str {
        match self {
            JobRenderer::Cpu(_) => "cpu",
            JobRenderer::Gpu { backend, .. } => backend,
        }
    }

    pub(crate) fn is_gpu(&self) -> bool {
        matches!(self, JobRenderer::Gpu { .. })
    }

    /// Samples every pixel has.
    pub(crate) fn samples(&self) -> u32 {
        match self {
            JobRenderer::Cpu(r) => r.stats().samples,
            JobRenderer::Gpu { r, .. } => r.stats().samples,
        }
    }

    pub(crate) fn film_size(&self) -> (u32, u32) {
        match self {
            JobRenderer::Cpu(r) => r.film_size(),
            JobRenderer::Gpu { r, .. } => r.film_size(),
        }
    }

    fn guarded<T>(r: &mut GpuRenderer, f: impl FnOnce(&mut GpuRenderer) -> Result<T, GpuError>) -> Result<T, String> {
        let out = match catch_unwind(AssertUnwindSafe(|| f(r))) {
            Ok(v) => v.map_err(gpu_error),
            Err(_) => Err("the GPU driver stopped with an internal error".to_string()),
        };
        let errors = r.context().take_errors();
        match out {
            Ok(_) if !errors.is_empty() => Err(errors.join("; ")),
            other => other,
        }
    }

    /// Adds `samples` to every pixel unless `cancel` is raised; an error is the GPU failing.
    pub(crate) fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> Result<bool, String> {
        match self {
            JobRenderer::Cpu(r) => Ok(r.render_pass(samples, cancel).complete),
            JobRenderer::Gpu { r, .. } => Self::guarded(r, |r| r.render_pass(samples, cancel)).map(|p| p.complete),
        }
    }

    /// Film means (beauty, coverage and the denoiser guides).
    pub(crate) fn means(&mut self) -> Result<Vec<PixelMean>, String> {
        match self {
            JobRenderer::Cpu(r) => Ok(r.means()),
            JobRenderer::Gpu { r, .. } => Self::guarded(r, |r| r.means()),
        }
    }

    /// The raw pass buffers the snapshot asked for, in `PassKind::ALL` order.
    pub(crate) fn pass_buffers(&mut self) -> Result<Vec<PassBuffer>, String> {
        match self {
            JobRenderer::Cpu(r) => Ok(r.pass_buffers()),
            JobRenderer::Gpu { r, .. } => Self::guarded(r, |r| r.pass_buffers()),
        }
    }
}
