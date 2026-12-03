use fsh_render_gpu::layout::{B_ACCUM, B_BAND, WORKGROUP_X, WORKGROUP_Y};
use fsh_render_gpu::{Accumulator, GpuContext};
use fsh_scene::{ImageStyle, ToneMap};

const SHADER: &str = include_str!("present.wgsl");

#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct DisplayUniform {
    gain: f32,
    tone: u32,
    transparent: u32,
    premultiply: u32,
}

fn tone_index(t: ToneMap) -> u32 {
    match t {
        ToneMap::Neutral | ToneMap::Ocio(_) => 0,
        ToneMap::Agx => 1,
        ToneMap::Aces => 2,
        ToneMap::Srgb => 3,
        ToneMap::Raw => 4,
    }
}

pub struct Present {
    resolve: wgpu::ComputePipeline,
    resolve_layout: wgpu::BindGroupLayout,
    blit: wgpu::RenderPipeline,
    blit_layout: wgpu::BindGroupLayout,
    uniform: wgpu::Buffer,
    sampler: wgpu::Sampler,
    picture: Option<(u32, u32, wgpu::BindGroup, wgpu::BindGroup, wgpu::Texture)>,
    premultiply: bool,
}

impl Present {
    pub fn new(ctx: &GpuContext, accum: &Accumulator, format: wgpu::TextureFormat, premultiply: bool) -> Self {
        let device = ctx.device();
        let text = SHADER.replace("B_BAND", &B_BAND.to_string()).replace("B_ACCUM", &B_ACCUM.to_string());
        let module = device.create_shader_module(wgpu::ShaderModuleDescriptor { label: Some("present"), source: wgpu::ShaderSource::Wgsl(text.into()) });
        let resolve_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("present resolve"),
            entries: &[
                wgpu::BindGroupLayoutEntry {
                    binding: 0,
                    visibility: wgpu::ShaderStages::COMPUTE,
                    ty: wgpu::BindingType::Buffer { ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: false, min_binding_size: None },
                    count: None,
                },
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
        let uniform = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("present display"),
            size: std::mem::size_of::<DisplayUniform>() as u64,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let sampler = device.create_sampler(&wgpu::SamplerDescriptor {
            label: Some("present"),
            mag_filter: wgpu::FilterMode::Linear,
            min_filter: wgpu::FilterMode::Linear,
            ..Default::default()
        });
        Self { resolve, resolve_layout, blit, blit_layout, uniform, sampler, picture: None, premultiply }
    }

    fn groups(&mut self, ctx: &GpuContext, width: u32, height: u32) -> (&wgpu::BindGroup, &wgpu::BindGroup) {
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
            let resolve = device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("present resolve"),
                layout: &self.resolve_layout,
                entries: &[
                    wgpu::BindGroupEntry { binding: 0, resource: self.uniform.as_entire_binding() },
                    wgpu::BindGroupEntry { binding: 1, resource: wgpu::BindingResource::TextureView(&view) },
                ],
            });
            let blit = device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: Some("present blit"),
                layout: &self.blit_layout,
                entries: &[
                    wgpu::BindGroupEntry { binding: 2, resource: wgpu::BindingResource::TextureView(&view) },
                    wgpu::BindGroupEntry { binding: 3, resource: wgpu::BindingResource::Sampler(&self.sampler) },
                ],
            });
            self.picture = Some((width, height, resolve, blit, texture));
        }
        let (_, _, r, b, _) = self.picture.as_ref().expect("picture groups were just made");
        (r, b)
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
        let gain = if style.exposure.is_finite() { 2.0f32.powf(style.exposure.clamp(-20.0, 20.0)) } else { 1.0 };
        let u = DisplayUniform { gain, tone: tone_index(style.tone_map), transparent: transparent as u32, premultiply: self.premultiply as u32 };
        ctx.queue().write_buffer(&self.uniform, 0, bytemuck::bytes_of(&u));
        let resolve = self.resolve.clone();
        let blit = self.blit.clone();
        let (rg, bg) = self.groups(ctx, accum.width(), accum.height());
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("present resolve"), timestamp_writes: None });
            pass.set_pipeline(&resolve);
            pass.set_bind_group(0, rg, &[]);
            for (b, g) in accum.bands().iter().zip(accum.groups()) {
                pass.set_bind_group(1, g, &[]);
                pass.dispatch_workgroups(b.width.div_ceil(WORKGROUP_X), b.rows.div_ceil(WORKGROUP_Y), 1);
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
        pass.set_bind_group(0, bg, &[]);
        pass.draw(0..3, 0..1);
    }
}
