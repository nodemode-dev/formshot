use std::future::Future;
use std::pin::Pin;
use std::sync::atomic::{AtomicU32, AtomicU64, Ordering};
use std::sync::{Arc, Mutex};
use std::task::{Context, Poll, Waker};

use fsh_render_gpu::{ContextOptions, GpuContext, RefusalKind};
use fsh_scene::BackgroundMode;
use serde_json::{json, Value};
use wasm_bindgen::prelude::*;
use web_sys::HtmlCanvasElement;

use crate::present::Present;
use crate::session::Scene;
use crate::textures::Ident;
use crate::tracer::Tracer;

const MOVING_SCALE: f32 = 0.5;
const PASS_BUDGET_MS: f64 = 40.0;
const MAX_SPP_PER_PASS: u32 = 16;

fn err(e: impl std::fmt::Display) -> JsError {
    JsError::new(&e.to_string())
}

fn now_ms() -> f64 {
    crate::host_seconds() * 1000.0
}

/// The path tracer drawing into a canvas through WebGPU: progressive passes scheduled by `frame()` (call it from
/// `requestAnimationFrame`), presented with the display transform on the device.
#[wasm_bindgen]
pub struct GpuViewport {
    ctx: Arc<GpuContext>,
    surface: wgpu::Surface<'static>,
    config: wgpu::SurfaceConfiguration,
    tracer: Tracer,
    present: Present,
    max_side: u32,
    canvas_size: (u32, u32),
    moving: bool,
    stopped: bool,
    needs_present: bool,
    in_flight: Arc<AtomicU32>,
    done_at: Arc<AtomicU64>,
    submitted_at: f64,
    timed: bool,
    pass_ms: f64,
    spp: u32,
    fixed_spp: u32,
    target: u32,
    frames: u64,
    passes: u64,
    error: Option<String>,
    revision: u64,
    texture_tag: Vec<(Ident, u64)>,
    textures_wired: bool,
    environment: Option<String>,
    ies_tag: Vec<(String, bool)>,
    kept: u64,
}

type MapResult = std::result::Result<(), String>;

#[derive(Default)]
struct MappedState {
    done: Option<MapResult>,
    waker: Option<Waker>,
}

struct Mapped(Arc<Mutex<MappedState>>);

impl Mapped {
    fn pair() -> (Mapped, Mapped) {
        let s = Arc::new(Mutex::new(MappedState::default()));
        (Mapped(s.clone()), Mapped(s))
    }

    fn set(&self, r: MapResult) {
        if let Ok(mut g) = self.0.lock() {
            g.done = Some(r);
            if let Some(w) = g.waker.take() {
                w.wake();
            }
        }
    }
}

impl Future for Mapped {
    type Output = MapResult;

    fn poll(self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<MapResult> {
        let Ok(mut g) = self.0.lock() else { return Poll::Ready(Err("the map state was poisoned".into())) };
        match g.done.take() {
            Some(r) => Poll::Ready(r),
            None => {
                g.waker = Some(cx.waker().clone());
                Poll::Pending
            }
        }
    }
}

fn refusal_list(r: &fsh_render_gpu::Refusals) -> String {
    Value::Array(
        r.list
            .iter()
            .map(|r| json!({"kind": if r.kind == RefusalKind::Limit { "limit" } else { "feature" }, "code": r.code, "message": r.message}))
            .collect(),
    )
    .to_string()
}

/// What the GPU path refuses for `scene` before any device is opened (features only; limits need the device), as a
/// JSON array of {kind, code, message}.
#[wasm_bindgen]
pub fn scene_refusals(scene: &Scene) -> String {
    refusal_list(&fsh_render_gpu::Refusals::check(&scene.snapshot, None))
}

fn render_size(w: u32, h: u32, max_side: u32, scale: f32) -> (u32, u32) {
    let (w, h) = (w.max(1) as f32, h.max(1) as f32);
    let fit = (max_side as f32 / w.max(h)).min(1.0) * scale;
    (((w * fit).round() as u32).max(1), ((h * fit).round() as u32).max(1))
}

/// Opens WebGPU on `canvas`, uploads `scene` and returns a viewport. `max_side` caps the rendered size in pixels
/// (the canvas is filled by the blit).
#[allow(clippy::arc_with_non_send_sync)]
#[wasm_bindgen]
pub async fn create_viewport(canvas: HtmlCanvasElement, scene: Scene, max_side: u32) -> Result<GpuViewport, JsError> {
    let mut desc = wgpu::InstanceDescriptor::new_without_display_handle();
    desc.backends = wgpu::Backends::BROWSER_WEBGPU;
    let instance = wgpu::Instance::new(desc);
    let (cw, ch) = (canvas.width().max(1), canvas.height().max(1));
    let surface = instance.create_surface(wgpu::SurfaceTarget::Canvas(canvas)).map_err(err)?;
    let ctx = Arc::new(GpuContext::request(&ContextOptions { allow_software: true, ray_query: false, prefer: None, backends: None }).await.map_err(err)?);
    let caps = surface.get_capabilities(ctx.adapter());
    let format = caps
        .formats
        .iter()
        .copied()
        .find(|f| !f.is_srgb() && matches!(f, wgpu::TextureFormat::Bgra8Unorm | wgpu::TextureFormat::Rgba8Unorm))
        .or_else(|| caps.formats.first().map(|f| f.remove_srgb_suffix()))
        .ok_or_else(|| err("the canvas offers no texture format"))?;
    let premultiply = caps.alpha_modes.contains(&wgpu::CompositeAlphaMode::PreMultiplied);
    let mut config = surface.get_default_config(ctx.adapter(), cw, ch).ok_or_else(|| err("the canvas cannot be configured for this adapter"))?;
    config.format = format;
    config.usage = wgpu::TextureUsages::RENDER_ATTACHMENT;
    config.alpha_mode = if premultiply { wgpu::CompositeAlphaMode::PreMultiplied } else { wgpu::CompositeAlphaMode::Opaque };
    config.view_formats = vec![];
    surface.configure(ctx.device(), &config);
    let max_side = max_side.clamp(64, 8192);
    let (w, h) = render_size(cw, ch, max_side, 1.0);
    let mut tracer = Tracer::new(ctx.clone(), &scene.snapshot, w, h).await.map_err(err)?;
    let texture_tag = scene.textures.tag.clone();
    let textures_wired = if texture_tag.is_empty() { false } else { tracer.set_textures(scene.textures.set).map_err(err)? };
    let environment = scene.environment.as_ref().map(|(p, _)| p.clone());
    if let Some((_, img)) = &scene.environment {
        tracer.set_environment_image(Some((**img).clone()));
    }
    if !scene.ies.is_empty() {
        tracer.set_ies(scene.ies.clone());
    }
    let ies_tag = scene.ies_tag.clone();
    let present = Present::new(&ctx, tracer.accum(), format, premultiply);
    let target = scene.snapshot.render.samples.max(1);
    Ok(GpuViewport {
        ctx,
        surface,
        config,
        tracer,
        present,
        max_side,
        canvas_size: (cw, ch),
        moving: false,
        stopped: false,
        needs_present: true,
        in_flight: Arc::new(AtomicU32::new(0)),
        done_at: Arc::new(AtomicU64::new(0)),
        submitted_at: 0.0,
        timed: true,
        pass_ms: 0.0,
        spp: 1,
        fixed_spp: 0,
        target,
        frames: 0,
        passes: 0,
        error: None,
        revision: scene.revision,
        texture_tag,
        textures_wired,
        environment,
        ies_tag,
        kept: 0,
    })
}

impl GpuViewport {
    fn scale(&self) -> f32 {
        if self.moving {
            MOVING_SCALE
        } else {
            1.0
        }
    }

    fn fit(&mut self) -> Result<(), JsError> {
        let (w, h) = render_size(self.canvas_size.0, self.canvas_size.1, self.max_side, 1.0);
        self.tracer.resize(w, h).map_err(err)?;
        let scale = self.scale();
        self.tracer.set_scale(scale).map_err(err)?;
        self.needs_present = true;
        Ok(())
    }

    fn fail(&mut self, message: String) -> JsError {
        self.error = Some(message.clone());
        JsError::new(&message)
    }

    fn health(&mut self) -> Result<(), JsError> {
        if let Some(lost) = self.ctx.lost() {
            return Err(self.fail(format!("the GPU device was lost: {lost}")));
        }
        if let Some(e) = self.ctx.take_errors().into_iter().next() {
            return Err(self.fail(format!("the GPU reported an error: {e}")));
        }
        Ok(())
    }

    fn settle_timing(&mut self) {
        if self.timed {
            return;
        }
        let done = f64::from_bits(self.done_at.load(Ordering::Acquire));
        if done <= 0.0 {
            return;
        }
        self.timed = true;
        let ms = (done - self.submitted_at).max(0.1);
        self.pass_ms = ms;
        if !self.moving {
            let per = ms / self.spp as f64;
            self.spp = ((PASS_BUDGET_MS / per).floor() as u32).clamp(1, MAX_SPP_PER_PASS);
        }
    }
}

#[wasm_bindgen]
impl GpuViewport {
    /// One animation frame: when the device is idle, adds a pass of samples and presents the accumulation. Returns true
    /// when it submitted work. Throws when the device was lost or reported an error.
    pub fn frame(&mut self) -> Result<bool, JsError> {
        if self.stopped {
            return Ok(false);
        }
        self.health()?;
        if self.in_flight.load(Ordering::Acquire) > 0 {
            return Ok(false);
        }
        self.settle_timing();
        let more = self.moving || self.tracer.requested() < self.target;
        if !more && !self.needs_present {
            return Ok(false);
        }
        let texture = match self.surface.get_current_texture() {
            wgpu::CurrentSurfaceTexture::Success(t) | wgpu::CurrentSurfaceTexture::Suboptimal(t) => t,
            wgpu::CurrentSurfaceTexture::Outdated | wgpu::CurrentSurfaceTexture::Lost => {
                self.surface.configure(self.ctx.device(), &self.config);
                return Ok(false);
            }
            wgpu::CurrentSurfaceTexture::Timeout | wgpu::CurrentSurfaceTexture::Occluded => return Ok(false),
            other => return Err(self.fail(format!("the canvas gave no texture: {other:?}"))),
        };
        if more {
            let want = if self.fixed_spp > 0 { self.fixed_spp } else { self.spp };
            let n = if self.moving { 1 } else { want.min(self.target.saturating_sub(self.tracer.requested())).max(1) };
            self.spp = n.max(1);
            if let Err(e) = self.tracer.submit(n) {
                return Err(self.fail(e.to_string()));
            }
            self.passes += 1;
        }
        let view = texture.texture.create_view(&wgpu::TextureViewDescriptor::default());
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("viewport frame") });
        let transparent = self.tracer.snapshot().environment.background == BackgroundMode::Transparent;
        let style = *self.tracer.display_style();
        self.present.encode(&self.ctx, &mut enc, self.tracer.accum(), &style, transparent, &view);
        self.in_flight.fetch_add(1, Ordering::AcqRel);
        self.ctx.queue().submit([enc.finish()]);
        self.submitted_at = now_ms();
        self.timed = !more;
        self.done_at.store(0, Ordering::Release);
        let flight = self.in_flight.clone();
        let done = self.done_at.clone();
        self.ctx.queue().on_submitted_work_done(move || {
            done.store(now_ms().to_bits(), Ordering::Release);
            flight.fetch_sub(1, Ordering::AcqRel);
        });
        self.ctx.queue().present(texture);
        self.frames += 1;
        self.needs_present = false;
        Ok(true)
    }

    /// Moves to a new render view of the document (partial uploads; accumulation restarts). A view that differs only
    /// in the image style keeps the samples and presents them with the new style (`display: true` in the answer).
    pub fn set_scene(&mut self, scene: Scene) -> Result<String, JsError> {
        let same_inputs = scene.textures.tag == self.texture_tag
            && scene.environment.as_ref().map(|(p, _)| p) == self.environment.as_ref()
            && scene.ies_tag == self.ies_tag;
        if same_inputs && crate::session::display_only(self.tracer.snapshot(), &scene.snapshot, self.tracer.camera()) {
            self.tracer.update_display(scene.snapshot.image);
            self.target = scene.snapshot.render.samples.max(1);
            self.revision = scene.revision;
            self.needs_present = true;
            self.kept += 1;
            return Ok(json!({"display": true, "frame": false, "geometry": false, "instances": false, "materials": false, "lights": false, "environment": false, "textures": false, "ies": false, "bytes": 0}).to_string());
        }
        let textures = scene.textures.tag != self.texture_tag;
        if textures {
            self.texture_tag = scene.textures.tag;
            self.textures_wired = self.tracer.set_textures(scene.textures.set).map_err(|e| self.fail(e.to_string()))?;
        }
        let environment = scene.environment.as_ref().map(|(p, _)| p.clone());
        if environment != self.environment {
            self.tracer.set_environment_image(scene.environment.as_ref().map(|(_, img)| (**img).clone()));
            self.environment = environment;
        }
        let c = self.tracer.set_scene(&scene.snapshot).map_err(|e| self.fail(e.to_string()))?;
        let ies = scene.ies_tag != self.ies_tag;
        if ies {
            self.tracer.set_ies(scene.ies);
            self.ies_tag = scene.ies_tag;
        }
        self.target = scene.snapshot.render.samples.max(1);
        self.revision = scene.revision;
        self.needs_present = true;
        Ok(json!({"frame": c.frame, "geometry": c.geometry, "instances": c.instances, "materials": c.materials, "lights": c.lights || ies, "environment": c.environment, "textures": textures, "ies": ies, "bytes": c.bytes}).to_string())
    }

    /// Takes only the camera of a render view (one uniform write; accumulation restarts).
    pub fn set_camera(&mut self, scene: Scene) {
        self.tracer.set_camera(&scene.snapshot.camera);
        self.needs_present = true;
    }

    /// Camera moving (1 sample per pass at half resolution) or still.
    pub fn interaction(&mut self, active: bool) -> Result<(), JsError> {
        if active == self.moving {
            return Ok(());
        }
        self.moving = active;
        self.spp = 1;
        self.fit()
    }

    /// The canvas changed size (device pixels): reconfigures the surface and the film.
    pub fn resize(&mut self, width: u32, height: u32) -> Result<(), JsError> {
        let (w, h) = (width.max(1), height.max(1));
        if (w, h) == self.canvas_size {
            return Ok(());
        }
        self.canvas_size = (w, h);
        self.config.width = w;
        self.config.height = h;
        self.surface.configure(self.ctx.device(), &self.config);
        self.fit()
    }

    /// Reads the last presented picture back (display-encoded RGBA8, rows top to bottom) without blocking: resolves to
    /// a Uint8Array of width x height x 4 bytes, the size given by `picture_size()`. For saving the view; frames never
    /// need it.
    pub fn read_picture(&self) -> js_sys::Promise {
        let Some((texture, w, h)) = self.present.picture() else {
            return js_sys::Promise::reject(&JsValue::from_str("nothing has been presented yet"));
        };
        let device = self.ctx.device().clone();
        let queue = self.ctx.queue().clone();
        wasm_bindgen_futures::future_to_promise(async move {
            let row = (w * 4).div_ceil(wgpu::COPY_BYTES_PER_ROW_ALIGNMENT) * wgpu::COPY_BYTES_PER_ROW_ALIGNMENT;
            let buffer = device.create_buffer(&wgpu::BufferDescriptor {
                label: Some("viewport picture"),
                size: row as u64 * h as u64,
                usage: wgpu::BufferUsages::MAP_READ | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            });
            let mut enc = device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("viewport picture") });
            enc.copy_texture_to_buffer(
                wgpu::TexelCopyTextureInfo { texture: &texture, mip_level: 0, origin: wgpu::Origin3d::ZERO, aspect: wgpu::TextureAspect::All },
                wgpu::TexelCopyBufferInfo { buffer: &buffer, layout: wgpu::TexelCopyBufferLayout { offset: 0, bytes_per_row: Some(row), rows_per_image: Some(h) } },
                wgpu::Extent3d { width: w, height: h, depth_or_array_layers: 1 },
            );
            queue.submit([enc.finish()]);
            let (tx, rx) = Mapped::pair();
            buffer.slice(..).map_async(wgpu::MapMode::Read, move |r| tx.set(r.map_err(|e| e.to_string())));
            rx.await.map_err(|e| JsValue::from_str(&e))?;
            let mut out = Vec::with_capacity((w * h * 4) as usize);
            {
                let view = buffer.slice(..).get_mapped_range().map_err(|e| JsValue::from_str(&format!("{e:?}")))?;
                for y in 0..h as usize {
                    let start = y * row as usize;
                    out.extend_from_slice(&view[start..start + w as usize * 4]);
                }
            }
            buffer.unmap();
            Ok(js_sys::Uint8Array::from(out.as_slice()).into())
        })
    }

    /// Width and height of the picture `read_picture` returns.
    pub fn picture_size(&self) -> Vec<u32> {
        self.present.picture().map_or_else(Vec::new, |(_, w, h)| vec![w, h])
    }

    /// Samples per pixel to stop at (the document's sample count by default).
    pub fn set_target(&mut self, samples: u32) {
        self.target = samples.max(1);
    }

    /// Samples every still pass adds (clamped to 1..=16); 0 returns to the timed choice.
    pub fn set_pass_samples(&mut self, samples: u32) {
        self.fixed_spp = if samples == 0 { 0 } else { samples.clamp(1, MAX_SPP_PER_PASS) };
    }

    /// The GPU half of the self-check: traces `scene` at `width` x `height` with `samples` per pixel and the check
    /// seed on this viewport's device, in a pass of 1 and then passes of 16 like a fast device's viewport. Resolves
    /// to a Float32Array of row-major RGB means; rejects with the reason when the device errs or drops samples.
    pub fn self_check(&self, scene: &Scene, width: u32, height: u32, samples: u32) -> js_sys::Promise {
        let ctx = self.ctx.clone();
        let snapshot = scene.snapshot.clone();
        let textures = (!scene.textures.tag.is_empty()).then(|| scene.textures.set.clone());
        let environment = scene.environment.as_ref().map(|(_, img)| (**img).clone());
        wasm_bindgen_futures::future_to_promise(async move {
            let means = crate::check::gpu_means(ctx, &snapshot, textures, environment, (width, height, samples, MAX_SPP_PER_PASS))
                .await
                .map_err(|e| JsValue::from_str(&e))?;
            Ok(js_sys::Float32Array::from(means.as_slice()).into())
        })
    }

    /// Stops scheduling passes; the last picture stays on the canvas.
    pub fn stop(&mut self) {
        self.stopped = true;
    }

    /// Starts scheduling passes again.
    pub fn resume(&mut self) {
        self.stopped = false;
        self.needs_present = true;
    }

    /// What the feature or limit checks refuse for the current scene, as a JSON array of {kind, code, message}.
    pub fn refusals(&self) -> String {
        refusal_list(self.tracer.refusals())
    }

    /// Samples, regime, backend, adapter and frame counters as JSON.
    pub fn status(&self) -> String {
        let a = self.ctx.report();
        let (w, h) = self.tracer.film_size();
        let (entry, hash, lines) = self.tracer.kernel();
        let regime = if self.moving {
            "moving"
        } else if self.tracer.requested() >= self.target {
            "settled"
        } else {
            "refining"
        };
        json!({
            "samples": self.tracer.requested(),
            "target": self.target,
            "regime": regime,
            "backend": "WebGPU",
            "adapter": a.name,
            "adapter_backend": a.backend,
            "device_type": a.device_type,
            "driver": a.driver,
            "driver_info": a.driver_info,
            "width": w,
            "height": h,
            "canvas": [self.canvas_size.0, self.canvas_size.1],
            "resolution_scale": self.scale(),
            "frames": self.frames,
            "passes": self.passes,
            "spp_per_pass": self.spp,
            "last_pass_ms": self.pass_ms,
            "in_flight": self.in_flight.load(Ordering::Acquire),
            "kernel": entry,
            "kernel_hash": format!("{hash:016x}"),
            "kernel_lines": lines,
            "device_bytes": self.tracer.device_bytes(),
            "textures": self.tracer.textures().map_or(0, |s| s.images.len()),
            "textures_ready": self.tracer.textures().map_or(0, |s| s.images.iter().filter(|i| i.is_some()).count()),
            "textures_wired": self.textures_wired,
            "ies": self.ies_tag.len(),
            "ies_ready": self.ies_tag.iter().filter(|(_, ready)| *ready).count(),
            "display_kept": self.kept,
            "format": format!("{:?}", self.config.format),
            "alpha_mode": format!("{:?}", self.config.alpha_mode),
            "stopped": self.stopped,
            "revision": self.revision,
            "error": self.error,
        })
        .to_string()
    }
}
