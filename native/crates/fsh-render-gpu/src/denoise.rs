use std::sync::{Arc, Mutex};

use fsh_denoise::{DenoiseOptions, Quality};

use crate::accum::Accumulator;
use crate::context::GpuContext;
use crate::error::{GpuError, Result};
use crate::layout::{WORKGROUP_X, WORKGROUP_Y};

/// The WGSL port of fsh-denoise: one module, one entry point per pass.
pub const DENOISE_SOURCE: &str = include_str!("shaders/denoise.wgsl");

const SLOT: u64 = 256;
const SLOTS: usize = 5;

#[repr(C)]
#[derive(Clone, Copy, Debug, Default, bytemuck::Pod, bytemuck::Zeroable)]
struct DnParams {
    width: u32,
    height: u32,
    step: u32,
    records: u32,
    wide: u32,
    use_depth: u32,
    pad0: u32,
    pad1: u32,
    sigma_l: f32,
    sigma_a: f32,
    sigma_z: f32,
    firefly: f32,
    z_lo: f32,
    z_hi: f32,
    strength: f32,
    pad2: f32,
}

/// fsh-denoise's parameters of one quality for a picture size, as its specification lists them.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct DenoiseTable {
    /// 5 x 5 taps per level when true, 3 x 3 otherwise.
    pub wide: bool,
    /// A-trous levels (step 2^k).
    pub levels: u32,
    /// Luminance edge-stopping scale.
    pub sigma_l: f32,
    /// Albedo edge-stopping scale.
    pub sigma_a: f32,
    /// Depth edge-stopping scale.
    pub sigma_z: f32,
    /// Firefly clamp factor, 0 for off.
    pub firefly: f32,
    /// Final pass z ramp start; equal to `z_hi` turns the pass off.
    pub z_lo: f32,
    /// Final pass z ramp end.
    pub z_hi: f32,
    /// The depth guide is used.
    pub use_depth: bool,
    /// Coverage filter levels.
    pub alpha_levels: u32,
}

impl DenoiseTable {
    /// The table of `quality` for a `width` x `height` picture (High adds a fifth level from a 720 pixel short side).
    pub fn of(quality: Quality, width: u32, height: u32) -> Self {
        let five = width.min(height) >= 720;
        let base = DenoiseTable {
            wide: true,
            levels: 4,
            sigma_l: 4.0,
            sigma_a: 0.5,
            sigma_z: 2.0,
            firefly: 2.0,
            z_lo: 2.0,
            z_hi: 4.0,
            use_depth: true,
            alpha_levels: 3,
        };
        match quality {
            Quality::Fast => DenoiseTable { wide: false, levels: 3, firefly: 0.0, z_lo: 0.0, z_hi: 0.0, use_depth: false, alpha_levels: 2, ..base },
            Quality::Balanced => base,
            Quality::High => DenoiseTable { levels: if five { 5 } else { 4 }, ..base },
        }
    }
}

/// What one run on the device gave: denoised radiance and coverage at film size, row-major, and the film's ray count.
#[derive(Clone, Debug)]
pub struct DeviceDenoise {
    /// Linear radiance in rgb, coverage (denoised when asked) in a.
    pub pixels: Vec<[f32; 4]>,
    /// Rays traced into the film (the same sum a readback gives).
    pub rays: u64,
    /// The guides were prefiltered (some sampled pixel had fewer than 4 samples).
    pub noisy: bool,
    /// Wall time from submit to the mapped result, in seconds.
    pub seconds: f64,
}

struct Planes {
    width: u32,
    height: u32,
    guide_a: wgpu::Buffer,
    guide_n: wgpu::Buffer,
    extra: wgpu::Buffer,
    work: [wgpu::Buffer; 2],
    light: wgpu::Buffer,
    flags: wgpu::Buffer,
    uniform: wgpu::Buffer,
    staging: wgpu::Buffer,
}

impl Planes {
    fn new(device: &wgpu::Device, width: u32, height: u32) -> Self {
        let bytes = width as u64 * height as u64 * 16;
        let plane = |label| {
            device.create_buffer(&wgpu::BufferDescriptor {
                label: Some(label),
                size: bytes,
                usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            })
        };
        Planes {
            width,
            height,
            guide_a: plane("denoise albedo"),
            guide_n: plane("denoise normal"),
            extra: plane("denoise extra"),
            work: [plane("denoise work a"), plane("denoise work b")],
            light: plane("denoise light"),
            flags: device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("denoise flags"),
                size: 16,
                usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            }),
            uniform: device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("denoise params"),
                size: SLOT * SLOTS as u64,
                usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            }),
            staging: device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("denoise readback"),
                size: bytes + 16,
                usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            }),
        }
    }

    fn bytes(&self) -> u64 {
        self.guide_a.size() * 6 + self.flags.size() + self.uniform.size() + self.staging.size()
    }
}

/// The denoiser on the device: separate compute pipelines over the film's accumulation buffer, planes kept between
/// runs for one film size.
pub struct GpuDenoiser {
    layout: wgpu::BindGroupLayout,
    unpack: wgpu::ComputePipeline,
    prefilter: wgpu::ComputePipeline,
    prepare: wgpu::ComputePipeline,
    firefly: wgpu::ComputePipeline,
    level: wgpu::ComputePipeline,
    refine: wgpu::ComputePipeline,
    output: wgpu::ComputePipeline,
    alpha_variance: wgpu::ComputePipeline,
    alpha_level: wgpu::ComputePipeline,
    alpha_output: wgpu::ComputePipeline,
    planes: Option<Planes>,
}

fn storage(binding: u32, read_only: bool, min: u64) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer {
            ty: wgpu::BufferBindingType::Storage { read_only },
            has_dynamic_offset: false,
            min_binding_size: wgpu::BufferSize::new(min),
        },
        count: None,
    }
}

fn whole(b: &wgpu::Buffer) -> wgpu::BindingResource<'_> {
    wgpu::BindingResource::Buffer(wgpu::BufferBinding { buffer: b, offset: 0, size: None })
}

/// True when the film can be denoised on the device: its accumulation buffer is one band (one storage binding).
pub fn fits(accum: &Accumulator) -> bool {
    accum.bands().len() == 1
}

impl GpuDenoiser {
    /// Compiles the pipelines (blocks until the driver has checked them).
    pub fn new(ctx: &GpuContext) -> Result<Self> {
        let device = ctx.device();
        let scope = device.push_error_scope(wgpu::ErrorFilter::Validation);
        let mut entries = vec![wgpu::BindGroupLayoutEntry {
            binding: 0,
            visibility: wgpu::ShaderStages::COMPUTE,
            ty: wgpu::BindingType::Buffer {
                ty: wgpu::BufferBindingType::Uniform,
                has_dynamic_offset: true,
                min_binding_size: wgpu::BufferSize::new(std::mem::size_of::<DnParams>() as u64),
            },
            count: None,
        }];
        entries.push(storage(1, true, 64));
        for b in 2..=7 {
            entries.push(storage(b, false, 16));
        }
        entries.push(storage(8, false, 16));
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor { label: Some("denoise"), entries: &entries });
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor { label: Some("denoise.wgsl"), source: wgpu::ShaderSource::Wgsl(DENOISE_SOURCE.into()) });
        let pl = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor { label: Some("denoise"), bind_group_layouts: &[Some(&layout)], immediate_size: 0 });
        let make = |entry: &str| {
            device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                label: Some(entry),
                layout: Some(&pl),
                module: &module,
                entry_point: Some(entry),
                compilation_options: wgpu::PipelineCompilationOptions::default(),
                cache: None,
            })
        };
        let d = GpuDenoiser {
            unpack: make("unpack"),
            prefilter: make("prefilter"),
            prepare: make("prepare"),
            firefly: make("firefly"),
            level: make("level"),
            refine: make("refine"),
            output: make("output"),
            alpha_variance: make("alpha_variance"),
            alpha_level: make("alpha_level"),
            alpha_output: make("alpha_output"),
            layout,
            planes: None,
        };
        if let Some(e) = pollster::block_on(scope.pop()) {
            return Err(GpuError::Shader(format!("denoise.wgsl: {e}")));
        }
        Ok(d)
    }

    /// Bytes the planes hold on the device (0 before the first run).
    pub fn device_bytes(&self) -> u64 {
        self.planes.as_ref().map_or(0, Planes::bytes)
    }

    /// Denoises the film in `accum` with `options` on the device, the coverage too when `alpha`; `None` when the film
    /// is split into bands (the caller then denoises on the CPU). Blocks until the result is read back.
    pub fn run(&mut self, ctx: &GpuContext, accum: &Accumulator, options: &DenoiseOptions, alpha: bool) -> Result<Option<DeviceDenoise>> {
        if !fits(accum) {
            return Ok(None);
        }
        let strength = if options.strength.is_finite() { options.strength.clamp(0.0, 1.0) } else { 0.0 };
        let (w, h) = (accum.width(), accum.height());
        let n = w as u64 * h as u64;
        if n == 0 || strength <= 0.0 {
            return Ok(None);
        }
        let device = ctx.device();
        if self.planes.as_ref().is_none_or(|p| (p.width, p.height) != (w, h)) {
            self.planes = None;
            self.planes = Some(Planes::new(device, w, h));
        }
        let Some(p) = self.planes.as_ref() else { return Ok(None) };
        let t = DenoiseTable::of(options.quality, w, h);
        let mut slots = vec![0u8; (SLOT * SLOTS as u64) as usize];
        for k in 0..SLOTS {
            let prm = DnParams {
                width: w,
                height: h,
                step: 1 << k,
                records: accum.records(),
                wide: t.wide as u32,
                use_depth: t.use_depth as u32,
                sigma_l: t.sigma_l,
                sigma_a: t.sigma_a,
                sigma_z: t.sigma_z,
                firefly: t.firefly,
                z_lo: t.z_lo,
                z_hi: t.z_hi,
                strength,
                ..DnParams::default()
            };
            let at = k * SLOT as usize;
            slots[at..at + std::mem::size_of::<DnParams>()].copy_from_slice(bytemuck::bytes_of(&prm));
        }
        ctx.queue().write_buffer(&p.uniform, 0, &slots);
        let group = |cur: usize| {
            device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("denoise"),
                layout: &self.layout,
                entries: &[
                    wgpu::BindGroupEntry {
                        binding: 0,
                        resource: wgpu::BindingResource::Buffer(wgpu::BufferBinding {
                            buffer: &p.uniform,
                            offset: 0,
                            size: wgpu::BufferSize::new(std::mem::size_of::<DnParams>() as u64),
                        }),
                    },
                    wgpu::BindGroupEntry { binding: 1, resource: whole(&accum.buffer) },
                    wgpu::BindGroupEntry { binding: 2, resource: whole(&p.guide_a) },
                    wgpu::BindGroupEntry { binding: 3, resource: whole(&p.guide_n) },
                    wgpu::BindGroupEntry { binding: 4, resource: whole(&p.extra) },
                    wgpu::BindGroupEntry { binding: 5, resource: whole(&p.work[cur]) },
                    wgpu::BindGroupEntry { binding: 6, resource: whole(&p.work[1 - cur]) },
                    wgpu::BindGroupEntry { binding: 7, resource: whole(&p.light) },
                    wgpu::BindGroupEntry { binding: 8, resource: whole(&p.flags) },
                ],
            })
        };
        let groups = [group(0), group(1)];
        let gx = w.div_ceil(WORKGROUP_X);
        let gy = h.div_ceil(WORKGROUP_Y);
        let mut enc = device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("denoise") });
        let run = |enc: &mut wgpu::CommandEncoder, pipe: &wgpu::ComputePipeline, cur: usize, slot: usize| {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("denoise"), timestamp_writes: None });
            pass.set_pipeline(pipe);
            pass.set_bind_group(0, &groups[cur], &[(slot as u64 * SLOT) as u32]);
            pass.dispatch_workgroups(gx, gy, 1);
        };
        let bytes = n * 16;
        enc.clear_buffer(&p.flags, 0, None);
        run(&mut enc, &self.unpack, 0, 0);
        if alpha {
            run(&mut enc, &self.alpha_variance, 1, 0);
            let mut cur = 0;
            for k in 0..t.alpha_levels as usize {
                run(&mut enc, &self.alpha_level, cur, k);
                cur = 1 - cur;
            }
            run(&mut enc, &self.alpha_output, cur, 0);
        }
        run(&mut enc, &self.prefilter, 0, 0);
        enc.copy_buffer_to_buffer(&p.work[0], 0, &p.guide_a, 0, bytes);
        enc.copy_buffer_to_buffer(&p.work[1], 0, &p.guide_n, 0, bytes);
        run(&mut enc, &self.prepare, 0, 0);
        run(&mut enc, &self.firefly, 0, 0);
        enc.copy_buffer_to_buffer(&p.light, 0, &p.work[0], 0, bytes);
        let mut cur = 0;
        for k in 0..t.levels as usize {
            run(&mut enc, &self.level, cur, k);
            cur = 1 - cur;
        }
        if t.z_hi > t.z_lo {
            run(&mut enc, &self.refine, cur, 0);
            cur = 1 - cur;
        }
        run(&mut enc, &self.output, cur, 0);
        enc.copy_buffer_to_buffer(&p.work[1 - cur], 0, &p.staging, 0, bytes);
        enc.copy_buffer_to_buffer(&p.flags, 0, &p.staging, bytes, 16);
        let t0 = std::time::Instant::now();
        ctx.queue().submit([enc.finish()]);
        let state = Arc::new(Mutex::new(None));
        let s = state.clone();
        p.staging.slice(..).map_async(wgpu::MapMode::Read, move |r| {
            if let Ok(mut g) = s.lock() {
                *g = Some(r.map_err(|e| e.to_string()));
            }
        });
        device.poll(wgpu::PollType::wait_indefinitely()).map_err(|e| GpuError::Readback(e.to_string()))?;
        ctx.check()?;
        match state.lock().ok().and_then(|g| g.clone()) {
            Some(Ok(())) => {}
            Some(Err(e)) => return Err(GpuError::Readback(e)),
            None => return Err(GpuError::Readback("the mapping did not complete".into())),
        }
        let out = {
            let view = p.staging.slice(..).get_mapped_range().map_err(|e| GpuError::Readback(format!("{e:?}")))?;
            let pixels: Vec<[f32; 4]> = bytemuck::cast_slice::<u8, [f32; 4]>(&view[..bytes as usize]).to_vec();
            let flags: &[u32] = bytemuck::cast_slice(&view[bytes as usize..bytes as usize + 16]);
            DeviceDenoise {
                pixels,
                rays: flags[1] as u64 | (flags[2] as u64) << 32,
                noisy: flags[0] >= 0xffff_fffc,
                seconds: t0.elapsed().as_secs_f64(),
            }
        };
        p.staging.unmap();
        Ok(Some(out))
    }
}
