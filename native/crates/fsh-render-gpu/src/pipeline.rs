use std::path::{Path, PathBuf};

use crate::context::GpuContext;
use crate::error::{GpuError, Result};
use crate::shaders::{assemble_variant, assemble_with, shader_hash, source, variant_name};

/// What happened with the driver pipeline cache for one kernel.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum CacheStatus {
    /// No cache was used, with the reason.
    Off(String),
    /// No cache file existed; one was written after compiling.
    Cold { file: PathBuf, written: usize },
    /// A cache file was loaded and passed to the driver.
    Warm { file: PathBuf, loaded: usize },
}

/// One compiled compute kernel.
pub struct Kernel {
    /// The pipeline.
    pub pipeline: wgpu::ComputePipeline,
    /// Entry file it was assembled from.
    pub entry: String,
    /// FNV-1a hash of the assembled WGSL.
    pub hash: u64,
    /// Lines of assembled WGSL.
    pub lines: usize,
    /// Driver cache outcome.
    pub cache: CacheStatus,
}

/// File name of the cached pipeline for an adapter, driver and shader: `None` where wgpu keeps no driver cache.
pub fn cache_file(info: &wgpu::AdapterInfo, hash: u64) -> Option<String> {
    let key = wgpu::util::pipeline_cache_key(info)?;
    let driver = fsh_core::sampler::hash_bytes(format!("{}|{}", info.driver, info.driver_info).as_bytes());
    Some(format!("{key}_{driver:016x}_{hash:016x}.bin"))
}

fn write_atomic(path: &Path, data: &[u8]) -> std::io::Result<()> {
    if let Some(dir) = path.parent() {
        std::fs::create_dir_all(dir)?;
    }
    let tmp = path.with_extension("tmp");
    std::fs::write(&tmp, data)?;
    std::fs::rename(&tmp, path)
}

/// Pipeline-overridable constant values of one specialisation, by WGSL name.
pub type Constants = Vec<(&'static str, f64)>;

fn constants_key(constants: &[(&'static str, f64)]) -> String {
    constants.iter().map(|(k, v)| format!("{k}={v}")).collect::<Vec<_>>().join(";")
}

impl Kernel {
    /// Assembles `entry`, compiles it against bind group `layouts` (0, 1, ...) with pipeline-overridable
    /// `constants` and checks for validation errors.
    /// With `cache_dir` on a device that has a driver pipeline cache, loads and saves the cache keyed by adapter,
    /// driver, shader hash and constants.
    /// With `shader_dir`, files are read from that folder first and fall back to the embedded copies.
    pub async fn build(
        ctx: &GpuContext,
        entry: &str,
        layouts: &[&wgpu::BindGroupLayout],
        constants: &[(&'static str, f64)],
        cache_dir: Option<&Path>,
        shader_dir: Option<&Path>,
    ) -> Result<Self> {
        Self::build_variant(ctx, entry, layouts, constants, cache_dir, shader_dir, false).await
    }

    /// `build` for the software (`hardware` false) or the hardware traversal variant: the hardware variant reads
    /// `trace_hw.wgsl` wherever a module includes `trace.wgsl` and needs the acceleration-structure layout as group 2.
    pub async fn build_variant(
        ctx: &GpuContext,
        entry: &str,
        layouts: &[&wgpu::BindGroupLayout],
        constants: &[(&'static str, f64)],
        cache_dir: Option<&Path>,
        shader_dir: Option<&Path>,
        hardware: bool,
    ) -> Result<Self> {
        let text = match shader_dir {
            Some(dir) => assemble_with(entry, &|n| {
                let n = variant_name(n, hardware);
                std::fs::read_to_string(dir.join(n)).ok().or_else(|| source(n).map(str::to_owned))
            })?,
            None => assemble_variant(entry, hardware)?,
        };
        let hash = shader_hash(&text) ^ fsh_core::sampler::hash_bytes(constants_key(constants).as_bytes()).rotate_left(1);
        let device = ctx.device();
        let mut status = CacheStatus::Off("no cache folder given".into());
        let mut file = None;
        let mut loaded = None;
        if let Some(dir) = cache_dir {
            if !ctx.has_pipeline_cache() {
                status = CacheStatus::Off("the device has no driver pipeline cache".into());
            } else if let Some(name) = cache_file(&ctx.adapter().get_info(), hash) {
                let path = dir.join(name);
                loaded = std::fs::read(&path).ok();
                file = Some(path);
            } else {
                status = CacheStatus::Off("wgpu keeps no cache key for this backend".into());
            }
        }
        let cache = file.as_ref().map(|_| unsafe {
            device.create_pipeline_cache(&wgpu::PipelineCacheDescriptor { label: Some(entry), data: loaded.as_deref(), fallback: true })
        });
        let scope = device.push_error_scope(wgpu::ErrorFilter::Validation);
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor { label: Some(entry), source: wgpu::ShaderSource::Wgsl(text.as_str().into()) });
        let groups: Vec<Option<&wgpu::BindGroupLayout>> = layouts.iter().map(|l| Some(*l)).collect();
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor { label: Some(entry), bind_group_layouts: &groups, immediate_size: 0 });
        let pipeline = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some(entry),
            layout: Some(&layout),
            module: &module,
            entry_point: Some("main"),
            compilation_options: wgpu::PipelineCompilationOptions { constants, ..Default::default() },
            cache: cache.as_ref(),
        });
        if let Some(e) = scope.pop().await {
            return Err(GpuError::Shader(format!("{entry}: {e}")));
        }
        if let (Some(path), Some(c)) = (file, cache.as_ref()) {
            status = match (&loaded, c.get_data()) {
                (Some(l), _) => CacheStatus::Warm { file: path, loaded: l.len() },
                (None, Some(data)) => match write_atomic(&path, &data) {
                    Ok(()) => CacheStatus::Cold { file: path, written: data.len() },
                    Err(e) => CacheStatus::Off(format!("could not write {}: {e}", path.display())),
                },
                (None, None) => CacheStatus::Off("the driver returned no cache data".into()),
            };
        }
        Ok(Self { pipeline, entry: entry.into(), hash, lines: text.lines().count(), cache: status })
    }
}
