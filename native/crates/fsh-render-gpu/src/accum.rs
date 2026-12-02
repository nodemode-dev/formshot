use std::future::Future;
use std::pin::Pin;
use std::sync::{Arc, Mutex};
use std::task::{Context, Poll, Waker};

use fsh_core::{Rgb, Vec3};
use fsh_render_cpu::{PixelMean, PixelSums};

use crate::context::GpuContext;
use crate::error::{GpuError, Result};
use crate::layout::{AccumPixel, Band, BAND_STRIDE, B_ACCUM, B_BAND, WORKGROUP_Y};

/// Accumulated sums read back from the device, row-major, in fsh-render-cpu's `PixelSums` form.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct GpuFramebuffer {
    width: u32,
    height: u32,
    pixels: Vec<PixelSums>,
}

fn sums(p: &AccumPixel) -> PixelSums {
    PixelSums {
        radiance: Rgb::from_array(p.radiance),
        alpha: p.alpha,
        lum_sq: p.lum_sq,
        albedo: Rgb::from_array(p.albedo),
        normal: Vec3::from_array(p.normal),
        depth: p.depth,
        hits: p.hits,
        count: p.count,
        retired: false,
        instance: u32::MAX,
    }
}

fn mean_of(p: &PixelSums) -> PixelMean {
    if p.count == 0 {
        return PixelMean::default();
    }
    let n = p.count as f32;
    let radiance = p.radiance / n;
    let l = radiance.luminance();
    let variance = ((p.lum_sq / n - l * l).max(0.0)) / n;
    let (albedo, normal, depth) = if p.hits > 0 {
        let k = p.hits as f32;
        (p.albedo / k, p.normal.normalize_or(Vec3::ZERO), p.depth / k)
    } else {
        (Rgb::BLACK, Vec3::ZERO, 0.0)
    };
    PixelMean { radiance, alpha: p.alpha / n, variance, albedo, normal, depth, hit_fraction: p.hits as f32 / n, count: p.count }
}

impl GpuFramebuffer {
    /// Width in pixels.
    pub fn width(&self) -> u32 {
        self.width
    }

    /// Height in pixels.
    pub fn height(&self) -> u32 {
        self.height
    }

    /// Row-major sums.
    pub fn pixels(&self) -> &[PixelSums] {
        &self.pixels
    }

    /// Raw sums at (x, y), row 0 at the top.
    pub fn sums(&self, x: u32, y: u32) -> Option<&PixelSums> {
        if x < self.width && y < self.height {
            self.pixels.get((y * self.width + x) as usize)
        } else {
            None
        }
    }

    /// Means at (x, y), computed as fsh-render-cpu computes them.
    pub fn mean(&self, x: u32, y: u32) -> PixelMean {
        self.sums(x, y).map(mean_of).unwrap_or_default()
    }

    /// Row-major means of every pixel.
    pub fn means(&self) -> Vec<PixelMean> {
        self.pixels.iter().map(mean_of).collect()
    }

    /// Smallest per-pixel sample count.
    pub fn min_samples(&self) -> u32 {
        self.pixels.iter().map(|p| p.count).min().unwrap_or(0)
    }
}

/// Layout of bind group 1 (film): the band uniform and the accumulation range of that band.
pub fn film_layout_entries() -> Vec<wgpu::BindGroupLayoutEntry> {
    vec![
        wgpu::BindGroupLayoutEntry {
            binding: B_BAND,
            visibility: wgpu::ShaderStages::COMPUTE,
            ty: wgpu::BindingType::Buffer {
                ty: wgpu::BufferBindingType::Uniform,
                has_dynamic_offset: false,
                min_binding_size: wgpu::BufferSize::new(std::mem::size_of::<Band>() as u64),
            },
            count: None,
        },
        wgpu::BindGroupLayoutEntry {
            binding: B_ACCUM,
            visibility: wgpu::ShaderStages::COMPUTE,
            ty: wgpu::BindingType::Buffer {
                ty: wgpu::BufferBindingType::Storage { read_only: false },
                has_dynamic_offset: false,
                min_binding_size: wgpu::BufferSize::new(std::mem::size_of::<AccumPixel>() as u64),
            },
            count: None,
        },
    ]
}

fn gcd(a: u64, b: u64) -> u64 {
    if b == 0 {
        a
    } else {
        gcd(b, a % b)
    }
}

/// Rows per band so that each band's accumulation range fits one storage binding, starts on the device's offset
/// alignment and stays within the workgroup-count limit.
pub fn rows_per_band(width: u32, height: u32, max_binding: u64, offset_align: u64, max_groups: u32) -> Option<u32> {
    let row = width as u64 * std::mem::size_of::<AccumPixel>() as u64;
    if row == 0 || row > max_binding {
        return None;
    }
    let step = (offset_align.max(1) / gcd(offset_align.max(1), row)).max(1);
    let limit = (max_binding / row).min(max_groups as u64 * WORKGROUP_Y as u64);
    if limit >= height as u64 {
        return Some(height);
    }
    let rows = limit - limit % step;
    (rows > 0).then_some(rows as u32)
}

/// The accumulation buffer on the device, split into bands of rows, each with its own bind group.
pub struct Accumulator {
    width: u32,
    height: u32,
    buffer: wgpu::Buffer,
    bands: Vec<Band>,
    band_buffer: wgpu::Buffer,
    layout: wgpu::BindGroupLayout,
    groups: Vec<wgpu::BindGroup>,
}

impl Accumulator {
    /// Allocates a zeroed accumulator for `width` by `height`.
    pub fn new(ctx: &GpuContext, width: u32, height: u32) -> Result<Self> {
        let l = ctx.limits();
        let row = width as u64 * std::mem::size_of::<AccumPixel>() as u64;
        let total = row * height as u64;
        if width == 0 || height == 0 || total > l.max_buffer_size {
            return Err(GpuError::InvalidResolution { width, height });
        }
        let rows = rows_per_band(
            width,
            height,
            l.max_storage_buffer_binding_size,
            l.min_storage_buffer_offset_alignment as u64,
            l.max_compute_workgroups_per_dimension,
        )
        .ok_or(GpuError::InvalidResolution { width, height })?;
        let device = ctx.device();
        let buffer = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("accum"),
            size: total,
            usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_SRC | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let mut bands = Vec::new();
        let mut y0 = 0;
        while y0 < height {
            let r = rows.min(height - y0);
            bands.push(Band { y0, rows: r, width, first_pixel: y0 * width, row_step: 1, ..Band::default() });
            y0 += r;
        }
        let band_buffer = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("bands"),
            size: BAND_STRIDE * bands.len() as u64,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        for (k, b) in bands.iter().enumerate() {
            ctx.queue().write_buffer(&band_buffer, BAND_STRIDE * k as u64, bytemuck::bytes_of(b));
        }
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor { label: Some("film"), entries: &film_layout_entries() });
        let groups = bands
            .iter()
            .enumerate()
            .map(|(k, b)| {
                device.create_bind_group(&wgpu::BindGroupDescriptor {
                    label: Some("film band"),
                    layout: &layout,
                    entries: &[
                        wgpu::BindGroupEntry {
                            binding: B_BAND,
                            resource: wgpu::BindingResource::Buffer(wgpu::BufferBinding {
                                buffer: &band_buffer,
                                offset: BAND_STRIDE * k as u64,
                                size: wgpu::BufferSize::new(std::mem::size_of::<Band>() as u64),
                            }),
                        },
                        wgpu::BindGroupEntry {
                            binding: B_ACCUM,
                            resource: wgpu::BindingResource::Buffer(wgpu::BufferBinding {
                                buffer: &buffer,
                                offset: b.y0 as u64 * row,
                                size: wgpu::BufferSize::new(b.rows as u64 * row),
                            }),
                        },
                    ],
                })
            })
            .collect();
        let acc = Self { width, height, buffer, bands, band_buffer, layout, groups };
        let mut enc = device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("accum clear") });
        acc.reset(&mut enc);
        ctx.queue().submit([enc.finish()]);
        Ok(acc)
    }

    /// Records a clear of every sum.
    pub fn reset(&self, encoder: &mut wgpu::CommandEncoder) {
        encoder.clear_buffer(&self.buffer, 0, None);
    }

    /// Width.
    pub fn width(&self) -> u32 {
        self.width
    }

    /// Height.
    pub fn height(&self) -> u32 {
        self.height
    }

    /// The bands, top to bottom.
    pub fn bands(&self) -> &[Band] {
        &self.bands
    }

    /// Bind group 1 of each band.
    pub fn groups(&self) -> &[wgpu::BindGroup] {
        &self.groups
    }

    /// Bind group 1 layout.
    pub fn layout(&self) -> &wgpu::BindGroupLayout {
        &self.layout
    }

    /// Bytes held on the device.
    pub fn device_bytes(&self) -> u64 {
        self.buffer.size() + self.band_buffer.size()
    }

    fn staging(&self, ctx: &GpuContext) -> (wgpu::Buffer, u64) {
        let row = self.width as u64 * std::mem::size_of::<AccumPixel>() as u64;
        let most = self.bands.iter().map(|b| b.rows).max().unwrap_or(0) as u64 * row;
        let buf = ctx.device().create_buffer(&wgpu::BufferDescriptor {
            label: Some("accum readback"),
            size: most.max(4),
            usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        (buf, row)
    }

    fn copy_band(&self, ctx: &GpuContext, staging: &wgpu::Buffer, row: u64, b: &Band) -> u64 {
        let bytes = b.rows as u64 * row;
        let mut enc = ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("accum readback") });
        enc.copy_buffer_to_buffer(&self.buffer, b.y0 as u64 * row, staging, 0, bytes);
        ctx.queue().submit([enc.finish()]);
        bytes
    }

    fn take(staging: &wgpu::Buffer, bytes: u64, out: &mut Vec<PixelSums>) -> Result<()> {
        {
            let view = staging.slice(..bytes).get_mapped_range().map_err(|e| GpuError::Readback(format!("{e:?}")))?;
            let px: &[AccumPixel] = bytemuck::cast_slice(&view);
            out.extend(px.iter().map(sums));
        }
        staging.unmap();
        Ok(())
    }

    /// Copies every sum back, band by band; blocks until the device is done.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn read(&self, ctx: &GpuContext) -> Result<GpuFramebuffer> {
        let (staging, row) = self.staging(ctx);
        let mut pixels = Vec::with_capacity(self.width as usize * self.height as usize);
        for b in &self.bands {
            let bytes = self.copy_band(ctx, &staging, row, b);
            let state = Arc::new(Mutex::new(None));
            let s = state.clone();
            staging.slice(..bytes).map_async(wgpu::MapMode::Read, move |r| {
                if let Ok(mut g) = s.lock() {
                    *g = Some(r.map_err(|e| e.to_string()));
                }
            });
            ctx.device().poll(wgpu::PollType::wait_indefinitely()).map_err(|e| GpuError::Readback(e.to_string()))?;
            ctx.check()?;
            match state.lock().ok().and_then(|g| g.clone()) {
                Some(Ok(())) => Self::take(&staging, bytes, &mut pixels)?,
                Some(Err(e)) => return Err(GpuError::Readback(e)),
                None => return Err(GpuError::Readback("the mapping did not complete".into())),
            }
        }
        Ok(GpuFramebuffer { width: self.width, height: self.height, pixels })
    }

    /// Copies every sum back, band by band, without blocking the thread (the way to read back on WebAssembly).
    pub async fn read_async(&self, ctx: &GpuContext) -> Result<GpuFramebuffer> {
        let (staging, row) = self.staging(ctx);
        let mut pixels = Vec::with_capacity(self.width as usize * self.height as usize);
        for b in &self.bands {
            let bytes = self.copy_band(ctx, &staging, row, b);
            let map = MapFuture::new(&staging, bytes);
            #[cfg(not(target_arch = "wasm32"))]
            ctx.device().poll(wgpu::PollType::wait_indefinitely()).map_err(|e| GpuError::Readback(e.to_string()))?;
            map.await.map_err(GpuError::Readback)?;
            ctx.check()?;
            Self::take(&staging, bytes, &mut pixels)?;
        }
        Ok(GpuFramebuffer { width: self.width, height: self.height, pixels })
    }
}

#[derive(Default)]
struct MapState {
    done: Option<std::result::Result<(), String>>,
    waker: Option<Waker>,
}

struct MapFuture {
    state: Arc<Mutex<MapState>>,
}

impl MapFuture {
    fn new(buffer: &wgpu::Buffer, bytes: u64) -> Self {
        let state = Arc::new(Mutex::new(MapState::default()));
        let s = state.clone();
        buffer.slice(..bytes).map_async(wgpu::MapMode::Read, move |r| {
            if let Ok(mut g) = s.lock() {
                g.done = Some(r.map_err(|e| e.to_string()));
                if let Some(w) = g.waker.take() {
                    w.wake();
                }
            }
        });
        Self { state }
    }
}

impl Future for MapFuture {
    type Output = std::result::Result<(), String>;

    fn poll(self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Self::Output> {
        let Ok(mut g) = self.state.lock() else {
            return Poll::Ready(Err("map state poisoned".into()));
        };
        match g.done.take() {
            Some(r) => Poll::Ready(r),
            None => {
                g.waker = Some(cx.waker().clone());
                Poll::Pending
            }
        }
    }
}
