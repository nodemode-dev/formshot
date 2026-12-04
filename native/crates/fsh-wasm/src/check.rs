//! The window's self-check: one small view of the scene traced by the WebGPU kernel and by the CPU specification
//! in the same WebAssembly module, compared. A graphics stack that disagrees is not trusted to draw the viewport.

use std::sync::atomic::AtomicBool;
use std::sync::Arc;

use fsh_render_cpu::{EnvImage, Execution, PixelMean, Renderer};
use fsh_render_gpu::{GpuContext, GpuRenderer, RendererOptions};
use fsh_scene::fsh_materials::TextureSet;
use fsh_scene::{EnvironmentSource, RenderLightShape, RenderSnapshot};
use serde_json::json;
use wasm_bindgen::prelude::*;

use crate::session::Scene;

/// Seed both tracers use for the check, so their sample sequences are the same.
pub const CHECK_SEED: u32 = 0x5eed_0c4e;

/// Relative mean absolute difference (over the CPU picture's mean) above which the GPU picture is a mismatch.
pub const CHECK_TOLERANCE: f64 = 0.02;

/// A pixel is an outlier when a channel differs by more than `OUTLIER_ABS + OUTLIER_REL` x the CPU value.
const OUTLIER_ABS: f64 = 0.01;
const OUTLIER_REL: f64 = 0.1;

/// Share of outlier pixels above which the GPU picture is a mismatch.
pub const OUTLIER_SHARE: f64 = 0.03;

fn sized(s: &RenderSnapshot, width: u32, height: u32, samples: u32) -> Arc<RenderSnapshot> {
    let mut c = s.clone();
    c.render.width = width.clamp(4, 256);
    c.render.height = height.clamp(4, 256);
    c.render.samples = samples.max(1);
    c.render.seed = CHECK_SEED;
    Arc::new(c)
}

/// Samples per dispatch the check submits: one first (with the centre sample, as the viewport's first pass), then
/// passes of `per` like a fast device's viewport.
pub fn schedule(samples: u32, per: u32) -> Vec<u32> {
    let mut out = vec![1];
    let mut left = samples.max(1) - 1;
    while left > 0 {
        let n = left.min(per.max(1));
        out.push(n);
        left -= n;
    }
    out
}

/// What makes scenes differ for the kernel: material lobes, light shapes, environment kind, ground, textures.
pub fn scene_class(s: &RenderSnapshot) -> String {
    let mut bits: Vec<&str> = Vec::new();
    let any = |f: &dyn Fn(&fsh_scene::SurfaceParams) -> bool| s.materials.iter().any(|m| f(&m.params));
    let solid = |p: &fsh_scene::SurfaceParams| p.transmission_weight > 0.0 && !p.geometry_thin_walled;
    let flags: [(&str, bool); 18] = [
        ("medium", any(&|p| solid(p) && p.transmission_depth > 0.0)),
        ("nested", any(&|p| solid(p) && p.medium_priority > 0)),
        ("metal", any(&|p| p.base_metalness > 0.0)),
        ("glass", any(&|p| p.transmission_weight > 0.0)),
        ("disp", any(&|p| p.transmission_dispersion_scale > 0.0)),
        ("sss", any(&|p| p.subsurface_weight > 0.0)),
        ("coat", any(&|p| p.coat_weight > 0.0)),
        ("fuzz", any(&|p| p.fuzz_weight > 0.0)),
        ("film", any(&|p| p.thin_film_weight > 0.0)),
        ("emit", any(&|p| p.emission_luminance > 0.0)),
        ("mirror", any(&|p| p.specular_roughness < 0.05)),
        ("program", s.materials.iter().any(|m| !m.program.is_constant())),
        ("texture", !s.textures.is_empty()),
        ("catcher", s.ground.shadow_catcher),
        ("motion", s.has_motion()),
        ("spectral", s.render.transport.spectral.enabled),
        ("cut", fsh_render_gpu::geo::usable_cutaways(s).next().is_some()),
        ("round", fsh_render_cpu::edges::rounded_material(s).is_some()),
    ];
    for (name, on) in flags {
        if on {
            bits.push(name);
        }
    }
    for l in &s.lights {
        bits.push(match l.shape {
            RenderLightShape::Rect { .. } => "rect",
            RenderLightShape::Disc { .. } => "disc",
            RenderLightShape::Sphere { .. } => "sphere",
            RenderLightShape::Spot { .. } => "spot",
            RenderLightShape::Sun { .. } => "sun",
        });
    }
    bits.push(match s.environment.source {
        EnvironmentSource::Sky { .. } => "sky",
        EnvironmentSource::Hdri { .. } => "hdri",
        EnvironmentSource::Studio => "studio",
        _ => "uniform",
    });
    bits.sort_unstable();
    bits.dedup();
    bits.join("+")
}

fn rgb(m: &[PixelMean]) -> Vec<f32> {
    m.iter().flat_map(|p| [p.radiance.r, p.radiance.g, p.radiance.b]).collect()
}

/// Traces the check view on the window's GPU device in the given pass schedule; returns row-major RGB means.
/// Fails when the device reports an error or a pixel kept fewer samples than were submitted.
pub async fn gpu_means(
    ctx: Arc<GpuContext>,
    snapshot: &RenderSnapshot,
    textures: Option<TextureSet>,
    environment: Option<EnvImage>,
    (width, height, samples, per): (u32, u32, u32, u32),
) -> Result<Vec<f32>, String> {
    let snap = sized(snapshot, width, height, samples);
    let mut r = GpuRenderer::with_context(ctx.clone(), snap.clone(), RendererOptions::default()).await.map_err(|e| e.to_string())?;
    if textures.is_some() {
        r.set_textures(textures);
    }
    if environment.is_some() {
        r.set_environment_image(environment);
    }
    let cancel = AtomicBool::new(false);
    for n in schedule(snap.render.samples, per) {
        r.submit(n, &cancel).map_err(|e| e.to_string())?;
    }
    let film = r.framebuffer_async().await.map_err(|e| e.to_string())?;
    let (lo, hi) = (film.min_samples(), film.max_samples());
    let out = rgb(&film.means());
    if let Some(e) = ctx.take_errors().into_iter().next() {
        return Err(format!("the GPU reported an error: {e}"));
    }
    if lo != snap.render.samples || hi != snap.render.samples {
        return Err(format!("the GPU kept {lo} to {hi} of {} samples per pixel", snap.render.samples));
    }
    Ok(out)
}

/// The CPU half of the self-check: the specification tracer on the same small view, stepped a few samples at a
/// time so the window stays responsive.
#[wasm_bindgen]
pub struct CpuCheck {
    r: Renderer,
    target: u32,
    done: u32,
    width: u32,
    height: u32,
    seconds: f64,
}

#[wasm_bindgen]
impl CpuCheck {
    /// The check view of `scene` (`width` x `height`, `samples` per pixel, the check seed).
    #[wasm_bindgen(constructor)]
    pub fn new(scene: &Scene, width: u32, height: u32, samples: u32) -> Result<CpuCheck, JsError> {
        let snap = sized(&scene.snapshot, width, height, samples);
        let mut r = Renderer::with_execution(snap.clone(), Execution::Inline).map_err(|e| JsError::new(&e.to_string()))?;
        r.set_clock(crate::host_seconds);
        if !scene.textures.tag.is_empty() {
            r.set_textures(Some(scene.textures.set.clone()));
        }
        if let Some((_, img)) = &scene.environment {
            r.set_environment_image(Some((**img).clone()));
        }
        Ok(CpuCheck { r, target: snap.render.samples, done: 0, width: snap.render.width, height: snap.render.height, seconds: 0.0 })
    }

    /// Adds up to `samples` samples; returns the samples done so far.
    pub fn step(&mut self, samples: u32) -> u32 {
        let n = samples.max(1).min(self.target - self.done);
        if n > 0 {
            let t = crate::host_seconds();
            self.r.render_pass(n, &AtomicBool::new(false));
            self.seconds += crate::host_seconds() - t;
            self.done += n;
        }
        self.done
    }

    /// True once every sample is in.
    pub fn finished(&self) -> bool {
        self.done >= self.target
    }

    /// Seconds the CPU tracer has worked so far.
    pub fn seconds(&self) -> f64 {
        self.seconds
    }

    /// The CPU picture so far: row-major RGB means.
    pub fn means(&self) -> Vec<f32> {
        rgb(&self.r.means())
    }

    /// Compares the GPU's row-major RGB means with this picture: JSON {mad, mean, rel, worst, tolerance, ok, pixels}.
    pub fn compare(&self, gpu: &[f32]) -> String {
        let cpu = rgb(&self.r.means());
        verdict(&cpu, gpu, self.width, self.height)
    }
}

fn verdict(cpu: &[f32], gpu: &[f32], width: u32, height: u32) -> String {
    let n = cpu.len();
    if gpu.len() != n || n == 0 {
        return json!({"ok": false, "reason": "size", "pixels": n / 3, "gpu_values": gpu.len()}).to_string();
    }
    let mut diff = 0.0f64;
    let mut sum = 0.0f64;
    let mut worst = 0.0f64;
    let mut bad = 0usize;
    let mut outliers = 0usize;
    for (c, g) in cpu.chunks(3).zip(gpu.chunks(3)) {
        let mut off = false;
        for (c, g) in c.iter().zip(g) {
            let (c, g) = (*c as f64, *g as f64);
            if !g.is_finite() {
                bad += 1;
                off = true;
                continue;
            }
            let d = (g - c).abs();
            diff += d;
            sum += c.abs();
            worst = worst.max(d);
            off |= d > OUTLIER_ABS + OUTLIER_REL * c.abs();
        }
        outliers += off as usize;
    }
    let mad = diff / n as f64;
    let mean = sum / n as f64;
    let rel = mad / mean.max(1.0e-3);
    let pixels = n / 3;
    let outlier_share = outliers as f64 / pixels as f64;
    let ok = bad == 0 && rel <= CHECK_TOLERANCE && outlier_share <= OUTLIER_SHARE;
    json!({"ok": ok, "mad": mad, "mean": mean, "rel": rel, "worst": worst, "nonfinite": bad, "outliers": outlier_share,
        "tolerance": CHECK_TOLERANCE, "outlier_tolerance": OUTLIER_SHARE, "width": width, "height": height})
    .to_string()
}

/// The scene class the self-check remembers its verdict under.
#[wasm_bindgen]
pub fn scene_check_class(scene: &Scene) -> String {
    scene_class(&scene.snapshot)
}
