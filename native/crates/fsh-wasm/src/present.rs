use fsh_render_gpu::layout::{B_ACCUM, B_BAND, WORKGROUP_X, WORKGROUP_Y};
use fsh_render_gpu::{Accumulator, GpuContext};
use fsh_scene::{ImageStyle, ToneMap};

use crate::look::{plan, tone_code, Look, Spaces, Stage, Step};
use crate::ocio_window;

const SHADER: &str = include_str!("present.wgsl");
const DEVELOP: &str = include_str!("develop.wgsl");
const EFFECTS: &str = include_str!("effects.wgsl");

/// The film's `Band` and `AccumPixel` declarations, taken from fsh-render-gpu's own bindings so the present step
/// always reads the accumulation layout the tracer writes.
fn film_structs() -> String {
    let src = fsh_render_gpu::shaders::source("bindings.wgsl").unwrap_or_default();
    ["struct Band {", "struct AccumPixel {"]
        .iter()
        .filter_map(|head| {
            let start = src.find(head)?;
            let end = start + src[start..].find("\n}")? + 2;
            Some(&src[start..end])
        })
        .collect::<Vec<_>>()
        .join("\n\n")
}

const STEP_STRIDE: u64 = 512;
const VEC4: u64 = 16;

fn storage(binding: u32, read_only: bool) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer { ty: wgpu::BufferBindingType::Storage { read_only }, has_dynamic_offset: false, min_binding_size: None },
        count: None,
    }
}

fn uniform(binding: u32, dynamic: bool) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer { ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: dynamic, min_binding_size: None },
        count: None,
    }
}

/// Working buffers of the develop dispatches, grown on demand: two image planes, a full-size temporary, the pyramid
/// with the bloom sums, the baked OpenColorIO table and the step parameters.
struct Work {
    img: wgpu::Buffer,
    tmp: wgpu::Buffer,
    pyr: wgpu::Buffer,
    lut: wgpu::Buffer,
    steps: wgpu::Buffer,
}

fn buffer(device: &wgpu::Device, label: &str, size: u64, usage: wgpu::BufferUsages) -> wgpu::Buffer {
    device.create_buffer(&wgpu::BufferDescriptor { label: Some(label), size: size.max(VEC4), usage: usage | wgpu::BufferUsages::COPY_DST, mapped_at_creation: false })
}

pub struct Present {
    resolve: wgpu::ComputePipeline,
    resolve_layout: wgpu::BindGroupLayout,
    stages: Vec<(Stage, wgpu::ComputePipeline)>,
    blit: wgpu::RenderPipeline,
    blit_layout: wgpu::BindGroupLayout,
    uniform: wgpu::Buffer,
    spaces: wgpu::Buffer,
    sampler: wgpu::Sampler,
    picture: Option<(u32, u32, wgpu::BindGroup, wgpu::TextureView, wgpu::Texture)>,
    work: Option<Work>,
    group: Option<wgpu::BindGroup>,
    lut_key: Option<(u32, u64)>,
    written: Option<(Look, Vec<u8>)>,
    premultiply: bool,
}

impl Present {
    pub fn new(ctx: &GpuContext, accum: &Accumulator, format: wgpu::TextureFormat, premultiply: bool) -> Self {
        let device = ctx.device();
        let text = [SHADER, DEVELOP, EFFECTS].join("\n").replace("FILM_STRUCTS", &film_structs()).replace("B_BAND", &B_BAND.to_string()).replace("B_ACCUM", &B_ACCUM.to_string());
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor { label: Some("present"), source: wgpu::ShaderSource::Wgsl(text.into()) });
        let resolve_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("present develop"),
            entries: &[
                uniform(0, false),
                uniform(4, false),
                uniform(5, true),
                storage(6, false),
                storage(7, false),
                storage(8, false),
                storage(9, true),
                wgpu::BindGroupLayoutEntry {
                    binding: 1,
                    visibility: wgpu::ShaderStages::COMPUTE,
                    ty: wgpu::BindingType::StorageTexture {
                        access: wgpu::StorageTextureAccess::WriteOnly,
                        format: wgpu::TextureFormat::Rgba8Unorm,
                        view_dimension: wgpu::TextureViewDimension::D2,
                    },
                    count: None,
                },
            ],
        });
        let resolve_pl = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("present resolve"),
            bind_group_layouts: &[Some(&resolve_layout), Some(accum.layout())],
            immediate_size: 0,
        });
        let resolve = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
            label: Some("present resolve"),
            layout: Some(&resolve_pl),
            module: &module,
            entry_point: Some("resolve"),
            compilation_options: Default::default(),
            cache: None,
        });
        let stage_pl = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("present develop"),
            bind_group_layouts: &[Some(&resolve_layout)],
            immediate_size: 0,
        });
        let stages = Stage::ALL
            .iter()
            .map(|s| {
                let p = device.create_compute_pipeline(&wgpu::ComputePipelineDescriptor {
                    label: Some(s.entry()),
                    layout: Some(&stage_pl),
                    module: &module,
                    entry_point: Some(s.entry()),
                    compilation_options: Default::default(),
                    cache: None,
                });
                (*s, p)
            })
            .collect();
        let blit_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("present blit"),
            entries: &[
                wgpu::BindGroupLayoutEntry {
                    binding: 2,
                    visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Texture {
                        sample_type: wgpu::TextureSampleType::Float { filterable: true },
                        view_dimension: wgpu::TextureViewDimension::D2,
                        multisampled: false,
                    },
                    count: None,
                },
                wgpu::BindGroupLayoutEntry {
                    binding: 3,
                    visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
                    count: None,
                },
            ],
        });
        let blit_pl = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: Some("present blit"),
            bind_group_layouts: &[Some(&blit_layout)],
            immediate_size: 0,
        });
        let blit = device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
            label: Some("present blit"),
            layout: Some(&blit_pl),
            vertex: wgpu::VertexState { module: &module, entry_point: Some("blit_vertex"), compilation_options: Default::default(), buffers: &[] },
            primitive: wgpu::PrimitiveState::default(),
            depth_stencil: None,
            multisample: wgpu::MultisampleState::default(),
            fragment: Some(wgpu::FragmentState {
                module: &module,
                entry_point: Some("blit_fragment"),
                compilation_options: Default::default(),
                targets: &[Some(wgpu::ColorTargetState { format, blend: None, write_mask: wgpu::ColorWrites::ALL })],
            }),
            multiview_mask: None,
            cache: None,
        });
        let uniform = buffer(device, "present look", std::mem::size_of::<Look>() as u64, wgpu::BufferUsages::UNIFORM);
        let spaces = buffer(device, "present spaces", std::mem::size_of::<Spaces>() as u64, wgpu::BufferUsages::UNIFORM);
        ctx.queue().write_buffer(&spaces, 0, bytemuck::bytes_of(&Spaces::new()));
        let sampler = device.create_sampler(&wgpu::SamplerDescriptor {
            label: Some("present"),
            mag_filter: wgpu::FilterMode::Linear,
            min_filter: wgpu::FilterMode::Linear,
            ..Default::default()
        });
        Self { resolve, resolve_layout, stages, blit, blit_layout, uniform, spaces, sampler, picture: None, work: None, group: None, lut_key: None, written: None, premultiply }
    }

    /// Grows the working buffers to hold `img` and `tmp` pixels, `pyr` pyramid elements, `lut` table floats and
    /// `steps` dispatches; a new buffer drops the bind group.
    fn reserve(&mut self, ctx: &GpuContext, img: u64, tmp: u64, pyr: u64, lut: u64, steps: u64) {
        let device = ctx.device();
        let s = wgpu::BufferUsages::STORAGE;
        let fits = |b: &wgpu::Buffer, n: u64| b.size() >= n.max(VEC4);
        let w = self.work.take();
        let keep = |old: Option<&wgpu::Buffer>, n: u64, label: &str, usage: wgpu::BufferUsages| match old {
            Some(b) if fits(b, n) => b.clone(),
            _ => buffer(device, label, n, usage),
        };
        let next = Work {
            img: keep(w.as_ref().map(|w| &w.img), img * VEC4, "present planes", s),
            tmp: keep(w.as_ref().map(|w| &w.tmp), tmp * VEC4, "present temporary", s),
            pyr: keep(w.as_ref().map(|w| &w.pyr), pyr * VEC4, "present pyramid", s),
            lut: keep(w.as_ref().map(|w| &w.lut), lut * 4, "present table", s),
            steps: keep(w.as_ref().map(|w| &w.steps), steps * STEP_STRIDE, "present steps", wgpu::BufferUsages::UNIFORM),
        };
        let same = w.as_ref().is_some_and(|o| o.img == next.img && o.tmp == next.tmp && o.pyr == next.pyr && o.lut == next.lut && o.steps == next.steps);
        if !same {
            self.group = None;
            if w.as_ref().is_some_and(|o| o.lut != next.lut) {
                self.lut_key = None;
            }
            if w.as_ref().is_none_or(|o| o.steps != next.steps) {
                self.written = None;
            }
        }
        self.work = Some(next);
    }

    fn develop_group(&mut self, ctx: &GpuContext) -> Option<wgpu::BindGroup> {
        if self.group.is_none() {
            let (work, (_, _, _, view, _)) = (self.work.as_ref()?, self.picture.as_ref()?);
            fn whole(b: &wgpu::Buffer) -> wgpu::BindingResource<'_> {
                b.as_entire_binding()
            }
            self.group = Some(ctx.device().create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("present develop"),
                layout: &self.resolve_layout,
                entries: &[
                    wgpu::BindGroupEntry { binding: 0, resource: whole(&self.uniform) },
                    wgpu::BindGroupEntry { binding: 1, resource: wgpu::BindingResource::TextureView(view) },
                    wgpu::BindGroupEntry { binding: 4, resource: whole(&self.spaces) },
                    wgpu::BindGroupEntry {
                        binding: 5,
                        resource: wgpu::BindingResource::Buffer(wgpu::BufferBinding {
                            buffer: &work.steps,
                            offset: 0,
                            size: wgpu::BufferSize::new(std::mem::size_of::<Step>() as u64),
                        }),
                    },
                    wgpu::BindGroupEntry { binding: 6, resource: whole(&work.img) },
                    wgpu::BindGroupEntry { binding: 7, resource: whole(&work.tmp) },
                    wgpu::BindGroupEntry { binding: 8, resource: whole(&work.pyr) },
                    wgpu::BindGroupEntry { binding: 9, resource: whole(&work.lut) },
                ],
            }));
        }
        self.group.clone()
    }

    fn groups(&mut self, ctx: &GpuContext, width: u32, height: u32) -> wgpu::BindGroup {
        if !matches!(&self.picture, Some((w, h, _, _, _)) if *w == width && *h == height) {
            let device = ctx.device();
            let texture = device.create_texture(&wgpu::TextureDescriptor {
                label: Some("present picture"),
                size: wgpu::Extent3d { width, height, depth_or_array_layers: 1 },
                mip_level_count: 1,
                sample_count: 1,
                dimension: wgpu::TextureDimension::D2,
                format: wgpu::TextureFormat::Rgba8Unorm,
                usage: wgpu::TextureUsages::STORAGE_BINDING | wgpu::TextureUsages::TEXTURE_BINDING | wgpu::TextureUsages::COPY_SRC,
                view_formats: &[],
            });
            let view = texture.create_view(&wgpu::TextureViewDescriptor::default());
            let blit = device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("present blit"),
                layout: &self.blit_layout,
                entries: &[
                    wgpu::BindGroupEntry { binding: 2, resource: wgpu::BindingResource::TextureView(&view) },
                    wgpu::BindGroupEntry { binding: 3, resource: wgpu::BindingResource::Sampler(&self.sampler) },
                ],
            });
            self.picture = Some((width, height, blit, view, texture));
            self.group = None;
        }
        let (_, _, b, _, _) = self.picture.as_ref().expect("picture groups were just made");
        b.clone()
    }

    /// The last resolved picture (display-encoded RGBA8) with its size.
    pub fn picture(&self) -> Option<(wgpu::Texture, u32, u32)> {
        self.picture.as_ref().map(|(w, h, _, _, t)| (t.clone(), *w, *h))
    }

    pub fn encode(
        &mut self,
        ctx: &GpuContext,
        enc: &mut wgpu::CommandEncoder,
        accum: &Accumulator,
        style: &ImageStyle,
        transparent: bool,
        target: &wgpu::TextureView,
    ) {
        let (w, h) = (accum.width(), accum.height());
        let baked = match style.tone_map {
            ToneMap::Ocio(_) => ocio_window::baked(style.tone_map),
            _ => None,
        };
        let mut look = Look::new(style, w, h, transparent, self.premultiply, tone_code(style.tone_map, baked.is_some()));
        let pixels = w as u64 * h as u64;
        if 2 * pixels * VEC4 > ctx.limits().max_storage_buffer_binding_size {
            look.effects = 0;
        }
        if let Some(b) = &baked {
            look.shaper = b.shaper();
        }
        let plan = plan(style, look.effects, w, h);
        let lut_len = baked.as_ref().map_or(0, |b| b.data.len() as u64);
        let tmp = if plan.tmp { pixels } else { 1 };
        self.reserve(ctx, plan.planes as u64 * pixels, tmp, plan.pyr as u64, lut_len, plan.dispatches.len() as u64);
        let blit = self.blit.clone();
        let bg = self.groups(ctx, w, h);
        let Some(group) = self.develop_group(ctx) else { return };
        let Some(work) = self.work.as_ref() else { return };
        if let Some(b) = baked.filter(|b| self.lut_key != Some(b.key)) {
            ctx.queue().write_buffer(&work.lut, 0, bytemuck::cast_slice(&b.data));
            self.lut_key = Some(b.key);
        }
        let mut steps = vec![0u8; plan.dispatches.len() * STEP_STRIDE as usize];
        for (i, d) in plan.dispatches.iter().enumerate() {
            let at = i * STEP_STRIDE as usize;
            steps[at..at + std::mem::size_of::<Step>()].copy_from_slice(bytemuck::bytes_of(&d.step));
        }
        let (look_same, steps_same) = self.written.as_ref().map_or((false, false), |(l, s)| (bytemuck::bytes_of(l) == bytemuck::bytes_of(&look), *s == steps));
        if !look_same {
            ctx.queue().write_buffer(&self.uniform, 0, bytemuck::bytes_of(&look));
        }
        if !steps_same {
            ctx.queue().write_buffer(&work.steps, 0, &steps);
        }
        self.written = Some((look, steps));
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("present develop"), timestamp_writes: None });
            pass.set_pipeline(&self.resolve);
            pass.set_bind_group(0, &group, &[0]);
            for (b, g) in accum.bands().iter().zip(accum.groups()) {
                pass.set_bind_group(1, g, &[]);
                pass.dispatch_workgroups(b.width.div_ceil(WORKGROUP_X), b.rows.div_ceil(WORKGROUP_Y), 1);
            }
            for (i, d) in plan.dispatches.iter().enumerate() {
                let Some((_, p)) = self.stages.iter().find(|(s, _)| *s == d.stage) else { continue };
                pass.set_pipeline(p);
                pass.set_bind_group(0, &group, &[(i as u64 * STEP_STRIDE) as u32]);
                pass.dispatch_workgroups(d.groups.0, d.groups.1, 1);
            }
        }
        let mut pass = enc.begin_render_pass(&wgpu::RenderPassDescriptor {
            label: Some("present blit"),
            color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                view: target,
                depth_slice: None,
                resolve_target: None,
                ops: wgpu::Operations { load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT), store: wgpu::StoreOp::Store },
            })],
            depth_stencil_attachment: None,
            timestamp_writes: None,
            occlusion_query_set: None,
            multiview_mask: None,
        });
        pass.set_pipeline(&blit);
        pass.set_bind_group(0, &bg, &[]);
        pass.draw(0..3, 0..1);
    }
}
