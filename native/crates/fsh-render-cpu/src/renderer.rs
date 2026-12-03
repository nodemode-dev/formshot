use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;

use fsh_core::{Rgb, Vec2, Vec3};
use fsh_materials::{SurfaceInputs, TextureSet};
use fsh_scene::{BackgroundMode, EnvironmentSource, ImageStyle, PassKind, Passes, RenderCamera, RenderSnapshot, DEFAULT_AO_DISTANCE};
use rayon::prelude::*;

use crate::camera::CameraModel;
use crate::clock::{default_clock, Clock};
use crate::denoise::{denoise_alpha, denoise_options};
use fsh_denoise::DenoiseOptions;
use crate::develop::{develop, upscale, Image, Upscale};
use crate::env::{EnvImage, EnvMap};
use crate::error::{RenderError, Result};
use crate::film::{
    develop_pass, instance_rect, AdaptiveSettings, Framebuffer, PassBuffer, PassLayout, PixelMean, PixelRect, PixelSums, CRYPTO_SLOTS,
    PASS_CRYPTO_FLOATS, PASS_GROUP_CRYPTO_MATERIAL, PASS_GROUP_CRYPTO_OBJECT, PASS_GROUP_DATA, PASS_GROUP_LIGHT, PD_AO, PD_BARY, PD_DEPTH,
    PD_INSTANCE, PD_POSITION, PD_ROUGHNESS, PD_SHADOW, PD_VERTS, TILE,
};
use crate::geometry::Geometry;
use crate::integrator::{Ctx, GroundCtx, IntegratorSettings, PassSample};
use crate::emissive::EmissiveSet;
use crate::lamp_extras::LampTables;
use crate::lights::{Lamp, LightSet};
use fsh_scene::lighting::IesTable;
use crate::spec::{CameraTable, EnvTable, LightTable, ENV_TABLE_SIZE, UNIFORM_ENV_TABLE_SIZE};
use crate::sky::{studio_radiance, SkyModel};
use crate::spectral::{Blackbody, LampSpectrum, SpectralScene};

#[path = "caustics/pass.rs"]
mod caustic_pass;

/// Environment path that selects the built-in studio sweep.
pub const STUDIO_PATH: &str = "builtin:studio";
const ENV_W: usize = ENV_TABLE_SIZE.0 as usize;
const ENV_H: usize = ENV_TABLE_SIZE.1 as usize;
const MAX_SIDE: u32 = 16384;

/// Running totals.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Stats {
    /// Progress in samples per pixel: the smallest count with adaptive sampling off; with it on, `requested`
    /// (retired pixels stop below it, revived ones may lag).
    pub samples: u32,
    /// Smallest per-pixel sample count over all pixels.
    pub min_samples: u32,
    /// Largest per-pixel sample count.
    pub max_samples: u32,
    /// Fraction of pixels retired by adaptive sampling (0 with it off).
    pub converged: f32,
    /// Samples asked of every active pixel by the complete passes since the reset.
    pub requested: u32,
    /// Rays traced since the last reset (camera, bounce and shadow).
    pub rays: u64,
    /// Seconds spent in `render_pass` since the last reset.
    pub seconds: f64,
    /// Passes run since the last reset.
    pub passes: u32,
    /// Photon passes run since the last reset (one before each sample pass with caustics on).
    pub photon_passes: u32,
    /// Photons stored by those passes.
    pub photons: u64,
}

/// What one `render_pass` did.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct PassReport {
    /// Samples asked of every pixel.
    pub samples: u32,
    /// False when the cancel flag stopped some tiles.
    pub complete: bool,
    /// Rays traced in this pass.
    pub rays: u64,
    /// Wall time in seconds.
    pub seconds: f64,
}

/// Where passes, builds and the denoiser run; the pictures are bit-identical either way.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Execution {
    /// A local rayon pool of this many workers (0 picks the core count).
    Pooled(usize),
    /// The calling thread only: no pool is built and this crate makes no rayon call.
    Inline,
}

impl Default for Execution {
    fn default() -> Self {
        if cfg!(target_arch = "wasm32") {
            Self::Inline
        } else {
            Self::Pooled(0)
        }
    }
}

impl Execution {
    fn resolved(self) -> Self {
        if cfg!(target_arch = "wasm32") {
            Self::Inline
        } else {
            self
        }
    }
}

enum Exec {
    Pool(rayon::ThreadPool),
    Inline,
}

impl Exec {
    fn new(e: Execution) -> Result<Self> {
        match e.resolved() {
            Execution::Pooled(n) => Ok(Self::Pool(make_pool(n)?)),
            Execution::Inline => Ok(Self::Inline),
        }
    }

    fn run<R: Send>(&self, f: impl FnOnce(bool) -> R + Send) -> R {
        match self {
            Self::Pool(p) => p.install(|| f(true)),
            Self::Inline => f(false),
        }
    }
}

/// The CPU path tracer: owns acceleration structures, light tables and the framebuffer for one snapshot.
pub struct Renderer {
    snapshot: Arc<RenderSnapshot>,
    geometry: Geometry,
    lights: LightSet,
    env: EnvMap,
    env_image: Option<EnvImage>,
    textures: TextureSet,
    ies: Vec<Arc<IesTable>>,
    sun: Option<Lamp>,
    camera: CameraModel,
    style: ImageStyle,
    settings: IntegratorSettings,
    adaptive: AdaptiveSettings,
    scale: f32,
    upscale: Upscale,
    width: u32,
    height: u32,
    film: Framebuffer,
    exec: Exec,
    execution: Execution,
    clock: Clock,
    stats: Stats,
    passes: Passes,
    ao_distance: f32,
    spectral: Option<SpectralScene>,
    caustics: caustic_pass::PhotonPasses,
}

fn make_pool(threads: usize) -> Result<rayon::ThreadPool> {
    rayon::ThreadPoolBuilder::new().num_threads(threads).build().map_err(|e| RenderError::ThreadPool(e.to_string()))
}

/// Smallest resolution scale accepted.
pub const MIN_RESOLUTION_SCALE: f32 = 1.0 / 16.0;

/// Film size for an output of `width` x `height` at resolution `scale` (clamped to [1/16, 1]): each side
/// `max(1, round(side * scale))`.
pub fn scaled_size(width: u32, height: u32, scale: f32) -> (u32, u32) {
    let s = if scale.is_finite() { scale.clamp(MIN_RESOLUTION_SCALE, 1.0) } else { 1.0 };
    if s >= 1.0 {
        return (width, height);
    }
    let f = |v: u32| ((v as f32 * s).round() as u32).clamp(1, v.max(1));
    (f(width), f(height))
}

fn check_size(width: u32, height: u32) -> Result<()> {
    if width == 0 || height == 0 || width > MAX_SIDE || height > MAX_SIDE {
        return Err(RenderError::InvalidResolution { width, height });
    }
    Ok(())
}

fn crypto_add(slots: &mut [f32], id: f32) {
    for j in 0..CRYPTO_SLOTS {
        if slots[2 * j] == id {
            slots[2 * j + 1] += 1.0;
            return;
        }
        if slots[2 * j] == 0.0 {
            slots[2 * j] = id;
            slots[2 * j + 1] = 1.0;
            return;
        }
    }
}

fn accumulate_passes(l: &PassLayout, e: &mut [f32], a: &PassSample, first: bool, snap: &RenderSnapshot) {
    if l.has(PASS_GROUP_LIGHT) {
        for (k, c) in a.light.iter().enumerate() {
            let o = l.light + 3 * k;
            e[o] += c.r;
            e[o + 1] += c.g;
            e[o + 2] += c.b;
        }
    }
    if l.has(PASS_GROUP_DATA) {
        let d = l.data;
        e[d + PD_AO] += a.ao;
        e[d + PD_SHADOW] += a.shadow;
        if first {
            e[d + PD_DEPTH] = a.depth;
            e[d + PD_ROUGHNESS] = a.roughness;
            e[d + PD_POSITION..d + PD_POSITION + 3].copy_from_slice(&[a.position.x, a.position.y, a.position.z]);
            e[d + PD_INSTANCE] = a.instance as f32;
            e[d + PD_VERTS..d + PD_VERTS + 3].copy_from_slice(&[a.verts[0] as f32, a.verts[1] as f32, a.verts[2] as f32]);
            e[d + PD_BARY..d + PD_BARY + 2].copy_from_slice(&a.bary);
        }
    }
    if a.instance > 0 {
        if l.has(PASS_GROUP_CRYPTO_OBJECT) {
            crypto_add(&mut e[l.crypto_object..l.crypto_object + PASS_CRYPTO_FLOATS], a.instance as f32);
        }
        if l.has(PASS_GROUP_CRYPTO_MATERIAL) {
            if let Some(i) = snap.instances.get(a.instance as usize - 1) {
                crypto_add(&mut e[l.crypto_material..l.crypto_material + PASS_CRYPTO_FLOATS], (i.material.index() + 1) as f32);
            }
        }
    }
}

fn rotate_to_world(d: Vec3, rotation: f32) -> Vec3 {
    let (s, c) = if rotation.is_finite() { rotation.sin_cos() } else { (0.0, 1.0) };
    Vec3::new(c * d.x + s * d.z, d.y, -s * d.x + c * d.z)
}

fn build_environment(snap: &RenderSnapshot, image: Option<&EnvImage>, par: bool) -> (EnvMap, Option<Lamp>) {
    let e = &snap.environment;
    let scale = e.brightness;
    let rot = e.rotation;
    let (mut env, sun) = match &e.source {
        EnvironmentSource::Sky { sky } => {
            let model = SkyModel::new(sky);
            let env = EnvMap::from_fn(ENV_W, ENV_H, scale, rot, par, |d| model.radiance(d));
            let (dir, irr) = model.sun(sky);
            let irr = irr * scale.max(0.0);
            let sun = (irr.luminance() > 0.0 && sky.sun_size > 0.0 && irr.is_finite())
                .then(|| Lamp::sky_sun(rotate_to_world(dir, rot), sky.sun_size, irr, model.limb_darkened()));
            (env, sun)
        }
        EnvironmentSource::Hdri { path } => match image {
            Some(img) if path != STUDIO_PATH => (EnvMap::from_image(img, scale, rot), None),
            _ => (EnvMap::from_fn(ENV_W, ENV_H, scale, rot, par, studio_radiance), None),
        },
        EnvironmentSource::Studio => (EnvMap::from_fn(ENV_W, ENV_H, scale, rot, par, studio_radiance), None),
        EnvironmentSource::Uniform { colour } => {
            let c = *colour;
            let (w, h) = if snap.lighting.pins.is_empty() { UNIFORM_ENV_TABLE_SIZE } else { ENV_TABLE_SIZE };
            (EnvMap::from_fn(w as usize, h as usize, scale, rot, par, move |_| c), None)
        }
    };
    env.paint(&snap.lighting.pins);
    (env, sun)
}

fn build_lights(snap: &RenderSnapshot, geo: &Geometry, emissive: bool, env: &EnvMap, sun: Option<Lamp>, ies: &[Arc<IesTable>]) -> LightSet {
    let (mut lamps, mut kelvins): (Vec<Lamp>, Vec<Option<f32>>) = snap.lights.iter().filter_map(|l| Lamp::from_render(l).map(|m| (m, l.kelvin))).unzip();
    if let Some(s) = sun {
        lamps.push(s);
        kelvins.push(None);
    }
    if snap.render.transport.spectral.enabled {
        for (l, k) in lamps.iter_mut().zip(kelvins) {
            l.spectrum = match k {
                Some(k) => LampSpectrum::Blackbody(Blackbody::new(k)),
                None => LampSpectrum::of(l.emission),
            };
        }
    }
    let (centre, radius) = if snap.bounds.is_empty() || !snap.bounds.min.is_finite() || !snap.bounds.max.is_finite() {
        (Vec3::ZERO, 1.0)
    } else {
        (snap.bounds.centroid(), (snap.bounds.diagonal().length() * 0.5).max(1.0e-3))
    };
    let env_power = (!env.is_black()).then(|| env.power());
    let tris = if emissive { EmissiveSet::build(geo, centre, radius) } else { EmissiveSet::default() };
    LightSet::new(lamps, tris, env_power, centre, radius, LampTables::new(ies.to_vec(), snap.lighting.links.clone()))
}

impl Renderer {
    /// Builds a renderer with the default execution: every available core, or inline on wasm32.
    pub fn new(snapshot: Arc<RenderSnapshot>) -> Result<Self> {
        Self::with_execution(snapshot, Execution::default())
    }

    /// Builds a renderer on a local pool of `threads` workers (0 picks the core count); inline on wasm32.
    pub fn with_threads(snapshot: Arc<RenderSnapshot>, threads: usize) -> Result<Self> {
        Self::with_execution(snapshot, Execution::Pooled(threads))
    }

    /// Builds a renderer with the given execution (always inline on wasm32).
    pub fn with_execution(snapshot: Arc<RenderSnapshot>, execution: Execution) -> Result<Self> {
        let execution = execution.resolved();
        let exec = Exec::new(execution)?;
        let width = snapshot.render.width;
        let height = snapshot.render.height;
        check_size(width, height)?;
        fsh_core::sampler::warm_up();
        let (geometry, env, sun) = exec.run(|par| -> Result<_> {
            fsh_materials::warm_up();
            let g = Geometry::build(&snapshot, None, par)?;
            let (env, sun) = build_environment(&snapshot, None, par);
            Ok((g, env, sun))
        })?;
        let settings = IntegratorSettings { max_bounces: snapshot.render.max_bounces, seed: snapshot.render.seed, ..Default::default() };
        let lights = build_lights(&snapshot, &geometry, settings.emissive_lights, &env, sun, &[]);
        let spectral = snapshot.render.transport.spectral.enabled.then(|| SpectralScene::build(&geometry, &snapshot));
        Ok(Self {
            spectral,
            camera: CameraModel::new(&snapshot.camera, width, height),
            style: snapshot.image,
            film: Framebuffer::with_passes(width, height, PassLayout::new(snapshot.render.passes)),
            passes: snapshot.render.passes,
            ao_distance: snapshot.render.ao_distance,
            snapshot,
            geometry,
            lights,
            env,
            env_image: None,
            textures: TextureSet::default(),
            ies: Vec::new(),
            sun,
            settings,
            adaptive: AdaptiveSettings::default(),
            scale: 1.0,
            upscale: Upscale::Bilinear,
            width,
            height,
            exec,
            execution,
            clock: default_clock(),
            stats: Stats::default(),
            caustics: Default::default(),
        })
    }

    /// Replaces the snapshot, reusing mesh BVHs whose mesh `Arc` is unchanged; resets accumulation.
    pub fn set_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<()> {
        let geometry = self.exec.run(|par| Geometry::build(&snapshot, Some(&self.geometry), par))?;
        let (env, sun) = self.exec.run(|par| build_environment(&snapshot, self.env_image.as_ref(), par));
        self.lights = build_lights(&snapshot, &geometry, self.settings.emissive_lights, &env, sun, &self.ies);
        self.env = env;
        self.sun = sun;
        self.spectral = snapshot.render.transport.spectral.enabled.then(|| SpectralScene::build(&geometry, &snapshot));
        self.geometry = geometry;
        self.style = snapshot.image;
        self.settings.max_bounces = snapshot.render.max_bounces;
        self.settings.seed = snapshot.render.seed;
        if snapshot.render.width != self.width || snapshot.render.height != self.height {
            check_size(snapshot.render.width, snapshot.render.height)?;
            self.width = snapshot.render.width;
            self.height = snapshot.render.height;
        }
        self.camera = self.camera_for(&snapshot.camera);
        self.refit_film();
        if snapshot.render.passes != self.passes || snapshot.render.ao_distance != self.ao_distance {
            self.set_passes(snapshot.render.passes, snapshot.render.ao_distance);
        }
        self.snapshot = snapshot;
        self.reset();
        Ok(())
    }

    /// Supplies the pixels for an `Hdri` environment (loaded by the caller); rebuilds the sampling table and resets.
    pub fn set_environment_image(&mut self, image: Option<EnvImage>) {
        self.env_image = image;
        let (env, sun) = self.exec.run(|par| build_environment(&self.snapshot, self.env_image.as_ref(), par));
        self.lights = build_lights(&self.snapshot, &self.geometry, self.settings.emissive_lights, &env, sun, &self.ies);
        self.env = env;
        self.sun = sun;
        self.reset();
    }

    /// Supplies the pixels of the snapshot's textures (`RenderSnapshot::textures` order; `None` or a missing image
    /// samples the program's fallback); resets accumulation.
    pub fn set_textures(&mut self, textures: Option<TextureSet>) {
        self.textures = textures.unwrap_or_default();
        self.rebuild_lights();
        self.reset();
    }

    /// The texture pixels in use.
    pub fn textures(&self) -> &TextureSet {
        &self.textures
    }

    fn rebuild_lights(&mut self) {
        self.lights = build_lights(&self.snapshot, &self.geometry, self.settings.emissive_lights, &self.env, self.sun, &self.ies);
    }

    /// Supplies the IES tables of the snapshot's lamps in `RenderLighting::ies` order (a missing one stands as
    /// `IesTable::uniform()`); rebuilds the light table and resets accumulation.
    pub fn set_ies(&mut self, tables: Vec<Arc<IesTable>>) {
        self.ies = tables;
        self.rebuild_lights();
        self.reset();
    }

    /// Moves the camera without rebuilding anything; resets accumulation.
    pub fn update_camera(&mut self, camera: &RenderCamera) {
        self.camera = self.camera_for(camera);
        self.reset();
    }

    /// Changes exposure and tone map; keeps every sample.
    pub fn update_display(&mut self, style: ImageStyle) {
        self.style = style;
    }

    /// Changes integrator settings; resets accumulation.
    pub fn set_settings(&mut self, settings: IntegratorSettings) {
        let relight = settings.emissive_lights != self.settings.emissive_lights;
        self.settings = settings;
        if relight {
            self.rebuild_lights();
        }
        self.reset();
    }

    /// Changes adaptive sampling; keeps the samples and re-decides which pixels are retired.
    pub fn set_adaptive(&mut self, adaptive: AdaptiveSettings) {
        self.adaptive = adaptive;
        self.refresh_progress();
    }

    /// Adaptive sampling settings.
    pub fn adaptive(&self) -> &AdaptiveSettings {
        &self.adaptive
    }

    fn refresh_progress(&mut self) {
        let retired = self.film.update_adaptive(&self.adaptive);
        let total = (self.film.width() as usize * self.film.height() as usize).max(1);
        self.stats.converged = retired as f32 / total as f32;
        self.stats.min_samples = self.film.min_samples();
        self.stats.max_samples = self.film.max_samples();
        self.stats.samples = if self.adaptive.enabled { self.stats.requested } else { self.stats.min_samples };
    }

    /// Changes the image size; resets accumulation.
    pub fn set_resolution(&mut self, width: u32, height: u32) -> Result<()> {
        check_size(width, height)?;
        self.width = width;
        self.height = height;
        let cam = *self.camera.camera();
        self.camera = self.camera_for(&cam);
        self.refit_film();
        self.reset();
        Ok(())
    }

    /// Renders later passes at `scale` (clamped to [1/16, 1]) of the output size, upscaled by `develop`; a change of
    /// film size resets accumulation, the acceleration structures and lights are kept.
    pub fn set_resolution_scale(&mut self, scale: f32) {
        let s = if scale.is_finite() { scale.clamp(MIN_RESOLUTION_SCALE, 1.0) } else { 1.0 };
        if s == self.scale {
            return;
        }
        self.scale = s;
        let cam = *self.camera.camera();
        self.camera = self.camera_for(&cam);
        if self.refit_film() {
            self.reset();
        }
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
        (self.film.width(), self.film.height())
    }

    /// Plain copy of the environment sampling table in use.
    pub fn environment_table(&self) -> EnvTable {
        self.env.export()
    }

    /// Plain copy of the light-selection table, lamps and emissive triangles in use.
    pub fn light_table(&self) -> LightTable {
        self.lights.export()
    }

    /// Plain copy of the camera model for the current film size.
    pub fn camera_table(&self) -> CameraTable {
        self.camera.export()
    }

    fn camera_for(&self, cam: &RenderCamera) -> CameraModel {
        let (fw, fh) = scaled_size(self.width, self.height, self.scale);
        CameraModel::with_aspect(cam, fw, fh, self.width.max(1) as f32 / self.height.max(1) as f32)
    }

    fn refit_film(&mut self) -> bool {
        let (fw, fh) = scaled_size(self.width, self.height, self.scale);
        if self.film.width() == fw && self.film.height() == fh {
            return false;
        }
        self.film = Framebuffer::with_passes(fw, fh, PassLayout::new(self.passes));
        true
    }

    /// Rebuilds the local pool with `threads` workers (0 picks the core count); output does not depend on it.
    pub fn set_threads(&mut self, threads: usize) -> Result<()> {
        self.set_execution(Execution::Pooled(threads))
    }

    /// Switches between a pool and the inline path (inline stays on wasm32); output does not depend on it.
    pub fn set_execution(&mut self, execution: Execution) -> Result<()> {
        let execution = execution.resolved();
        self.exec = Exec::new(execution)?;
        self.execution = execution;
        Ok(())
    }

    /// Execution in force.
    pub fn execution(&self) -> Execution {
        self.execution
    }

    /// Replaces the clock used for timings (a wasm32 host passes one backed by `performance.now()`).
    pub fn set_clock(&mut self, clock: Clock) {
        self.clock = clock;
    }

    /// Worker count asked for (0 means the core count, 1 when inline).
    pub fn threads(&self) -> usize {
        match self.execution {
            Execution::Pooled(n) => n,
            Execution::Inline => 1,
        }
    }

    /// Clears the framebuffer and statistics.
    pub fn reset(&mut self) {
        self.film.clear();
        self.stats = Stats::default();
    }

    /// Clears accumulation inside `rect` (film pixels) only; pixels outside keep every bit, and timings are kept.
    pub fn reset_region(&mut self, rect: PixelRect) {
        self.film.clear_region(rect);
        self.refresh_progress();
    }

    /// Row-major first-hit instance ids of the film (snapshot instance indices, `NO_INSTANCE` for none).
    pub fn instance_ids(&self) -> Vec<u32> {
        self.film.instance_ids()
    }

    /// Film rectangle covered by the given snapshot instance indices in the first-hit id buffer.
    pub fn instances_rect(&self, instances: &[u32]) -> Option<PixelRect> {
        instance_rect(&self.film.instance_ids(), self.film.width(), instances)
    }

    /// Takes new materials from `snapshot` without touching acceleration structures or accumulation when its meshes,
    /// transforms and visibility match the current ones (returns true); otherwise falls back to `set_snapshot`.
    pub fn update_materials(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<bool> {
        if !self.geometry.same_layout(&snapshot) {
            self.set_snapshot(snapshot)?;
            return Ok(false);
        }
        self.geometry.refresh_materials(&snapshot);
        if self.spectral.is_some() {
            self.spectral = Some(SpectralScene::build(&self.geometry, &snapshot));
        }
        self.snapshot = snapshot;
        self.rebuild_lights();
        Ok(true)
    }

    /// Current snapshot.
    pub fn snapshot(&self) -> &Arc<RenderSnapshot> {
        &self.snapshot
    }

    /// Integrator settings.
    pub fn settings(&self) -> &IntegratorSettings {
        &self.settings
    }

    /// Display settings.
    pub fn display_style(&self) -> &ImageStyle {
        &self.style
    }

    /// Accumulated sums.
    pub fn framebuffer(&self) -> &Framebuffer {
        &self.film
    }

    /// Statistics since the last reset.
    pub fn stats(&self) -> Stats {
        self.stats
    }

    /// Image width.
    pub fn width(&self) -> u32 {
        self.width
    }

    /// Image height.
    pub fn height(&self) -> u32 {
        self.height
    }

    #[allow(clippy::too_many_arguments)]
    fn ctx<'a>(
        snapshot: &'a RenderSnapshot,
        geometry: &'a Geometry,
        lights: &'a LightSet,
        env: &'a EnvMap,
        camera: &'a CameraModel,
        settings: &'a IntegratorSettings,
        textures: &'a TextureSet,
        output: (u32, u32),
        spectral: Option<&'a SpectralScene>,
        caustics: Option<&'a crate::caustics::PhotonMap>,
    ) -> Ctx<'a> {
        let g = &snapshot.ground;
        let ground = g.shadow_catcher.then(|| GroundCtx {
            height: g.height,
            reflection: g.reflection.clamp(0.0, 1.0),
            inputs: SurfaceInputs {
                base_color: Rgb::WHITE,
                base_metalness: 1.0,
                specular_color: Rgb::WHITE,
                specular_roughness: g.roughness.clamp(0.0, 1.0),
                ..SurfaceInputs::default()
            }
            .sanitized(),
        });
        Ctx {
            geo: geometry,
            lights,
            env,
            cam: camera,
            settings,
            ground,
            background: snapshot.environment.background,
            background_colour: snapshot.environment.background_colour,
            textures,
            lighting: &snapshot.lighting,
            film: {
                let c = camera.export();
                Vec2::new(c.film_width, c.film_height)
            },
            output: Vec2::new(output.0.max(1) as f32, output.1.max(1) as f32),
            spectral,
            caustics,
        }
    }

    /// Adds `samples` samples to every pixel over 16 x 16 tiles; tiles not started when `cancel` is set are skipped.
    pub fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> PassReport {
        if let Some(r) = self.caustic_pass(samples, cancel) {
            return r;
        }
        if self.film.layout().stride > 0 {
            return self.render_pass_with_passes(samples, cancel);
        }
        let start = (self.clock)();
        let (w, h) = (self.film.width() as usize, self.film.height() as usize);
        let tiles_x = self.film.tiles_x();
        let output = (self.width, self.height);
        let ctx = Self::ctx(&self.snapshot, &self.geometry, &self.lights, &self.env, &self.camera, &self.settings, &self.textures, output, self.spectral.as_ref(), self.caustics.map());
        let film = &mut self.film;
        let kernel = |ti: usize, tile: &mut [PixelSums]| -> (u64, u32) {
            if cancel.load(Ordering::Relaxed) {
                return (0, 1);
            }
            let (tx, ty) = (ti % tiles_x, ti / tiles_x);
            let mut rays = 0u64;
            for ly in 0..TILE {
                let y = ty * TILE + ly;
                if y >= h {
                    break;
                }
                for lx in 0..TILE {
                    let x = tx * TILE + lx;
                    if x >= w {
                        break;
                    }
                    let px = &mut tile[ly * TILE + lx];
                    if px.retired {
                        continue;
                    }
                    if px.count == 0 && samples > 0 {
                        px.instance = ctx.centre_instance(x as u32, y as u32, &mut rays);
                    }
                    let pixel = (y * w + x) as u32;
                    for _ in 0..samples {
                        let o = ctx.sample(x as u32, y as u32, pixel, px.count, &mut rays, None);
                        px.radiance += o.radiance;
                        px.alpha += o.alpha;
                        let lum = o.radiance.luminance();
                        px.lum_sq += lum * lum;
                        if o.hit {
                            px.albedo += o.albedo;
                            px.normal += o.normal;
                            px.depth += o.depth;
                            px.hits += 1;
                        }
                        px.count += 1;
                    }
                }
            }
            (rays, 0)
        };
        let (rays, skipped) = self.exec.run(|parallel| {
            let pixels = film.pixels_mut();
            if parallel {
                pixels
                    .par_chunks_mut(TILE * TILE)
                    .enumerate()
                    .map(|(ti, tile)| kernel(ti, tile))
                    .reduce(|| (0, 0), |a, b| (a.0 + b.0, a.1 + b.1))
            } else {
                pixels.chunks_mut(TILE * TILE).enumerate().map(|(ti, tile)| kernel(ti, tile)).fold((0, 0), |a, b| (a.0 + b.0, a.1 + b.1))
            }
        });
        let seconds = ((self.clock)() - start).max(0.0);
        self.stats.rays += rays;
        self.stats.seconds += seconds;
        self.stats.passes += 1;
        if skipped == 0 {
            self.stats.requested = self.stats.requested.saturating_add(samples);
        }
        self.refresh_progress();
        PassReport { samples, complete: skipped == 0, rays, seconds }
    }

    fn render_pass_with_passes(&mut self, samples: u32, cancel: &AtomicBool) -> PassReport {
        let start = (self.clock)();
        let (w, h) = (self.film.width() as usize, self.film.height() as usize);
        let tiles_x = self.film.tiles_x();
        let layout = *self.film.layout();
        let ao = if self.passes.contains(PassKind::AmbientOcclusion) { self.ao_distance } else { 0.0 };
        let output = (self.width, self.height);
        let ctx = Self::ctx(&self.snapshot, &self.geometry, &self.lights, &self.env, &self.camera, &self.settings, &self.textures, output, self.spectral.as_ref(), self.caustics.map());
        let snap: &RenderSnapshot = &self.snapshot;
        let film = &mut self.film;
        let kernel = |ti: usize, tile: &mut [PixelSums], extra: &mut [f32]| -> (u64, u32) {
            if cancel.load(Ordering::Relaxed) {
                return (0, 1);
            }
            let (tx, ty) = (ti % tiles_x, ti / tiles_x);
            let mut rays = 0u64;
            for ly in 0..TILE {
                let y = ty * TILE + ly;
                if y >= h {
                    break;
                }
                for lx in 0..TILE {
                    let x = tx * TILE + lx;
                    if x >= w {
                        break;
                    }
                    let k = ly * TILE + lx;
                    let px = &mut tile[k];
                    if px.retired {
                        continue;
                    }
                    if px.count == 0 && samples > 0 {
                        px.instance = ctx.centre_instance(x as u32, y as u32, &mut rays);
                    }
                    let pixel = (y * w + x) as u32;
                    let ex = &mut extra[k * layout.stride..(k + 1) * layout.stride];
                    for _ in 0..samples {
                        let mut a = PassSample::new(ao);
                        let o = ctx.sample(x as u32, y as u32, pixel, px.count, &mut rays, Some(&mut a));
                        accumulate_passes(&layout, ex, &a, px.count == 0, snap);
                        px.radiance += o.radiance;
                        px.alpha += o.alpha;
                        let lum = o.radiance.luminance();
                        px.lum_sq += lum * lum;
                        if o.hit {
                            px.albedo += o.albedo;
                            px.normal += o.normal;
                            px.depth += o.depth;
                            px.hits += 1;
                        }
                        px.count += 1;
                    }
                }
            }
            (rays, 0)
        };
        let (rays, skipped) = self.exec.run(|parallel| {
            let (pixels, extra, stride) = film.split_mut();
            if parallel {
                pixels
                    .par_chunks_mut(TILE * TILE)
                    .zip(extra.par_chunks_mut(TILE * TILE * stride))
                    .enumerate()
                    .map(|(ti, (tile, ex))| kernel(ti, tile, ex))
                    .reduce(|| (0, 0), |a, b| (a.0 + b.0, a.1 + b.1))
            } else {
                pixels
                    .chunks_mut(TILE * TILE)
                    .zip(extra.chunks_mut(TILE * TILE * stride))
                    .enumerate()
                    .map(|(ti, (tile, ex))| kernel(ti, tile, ex))
                    .fold((0, 0), |a, b| (a.0 + b.0, a.1 + b.1))
            }
        });
        let seconds = ((self.clock)() - start).max(0.0);
        self.stats.rays += rays;
        self.stats.seconds += seconds;
        self.stats.passes += 1;
        if skipped == 0 {
            self.stats.requested = self.stats.requested.saturating_add(samples);
        }
        self.refresh_progress();
        PassReport { samples, complete: skipped == 0, rays, seconds }
    }

    /// Asks for `passes` beside the beauty (empty for the beauty alone) with ambient occlusion rays of `ao_distance`
    /// metres; resets accumulation. `set_snapshot` takes both from the snapshot's render settings.
    pub fn set_passes(&mut self, passes: Passes, ao_distance: f32) {
        self.passes = passes;
        self.ao_distance = if ao_distance.is_finite() && ao_distance > 0.0 { ao_distance } else { DEFAULT_AO_DISTANCE };
        if *self.film.layout() != PassLayout::new(passes) {
            self.film.set_layout(PassLayout::new(passes));
        }
        self.reset();
    }

    /// Passes asked for.
    pub fn passes(&self) -> Passes {
        self.passes
    }

    /// Every asked pass at film size, in `PassKind::ALL` order (empty for the beauty alone).
    pub fn pass_buffers(&self) -> Vec<PassBuffer> {
        self.film.pass_buffers(&self.snapshot)
    }

    /// Every asked pass at film size developed for viewing with the display style (`develop_pass`), in
    /// `PassKind::ALL` order.
    pub fn developed_passes(&self) -> Vec<(PassKind, Image)> {
        self.pass_buffers().iter().map(|b| (b.kind, develop_pass(b, &self.style))).collect()
    }

    /// One asked pass at film size, `None` when it was not asked for.
    pub fn pass_buffer(&self, kind: PassKind) -> Option<PassBuffer> {
        if !self.passes.contains(kind) {
            return None;
        }
        let layout = PassLayout { passes: Passes::of(&[kind]), ..*self.film.layout() };
        self.film.resolve(&layout, &self.snapshot).pop()
    }

    /// `set_resolution_scale(scale)` then `render_pass(samples)`: the interaction regime calls this with 1 sample
    /// and a reduced scale while the camera moves, and with scale 1 once it settles.
    pub fn render_pass_scaled(&mut self, samples: u32, scale: f32, cancel: &AtomicBool) -> PassReport {
        self.set_resolution_scale(scale);
        self.render_pass(samples, cancel)
    }

    /// Row-major means of every film pixel (film size, see `film_size`).
    pub fn means(&self) -> Vec<PixelMean> {
        self.film.means()
    }

    /// Denoised copy of the mean radiance (ACEScg) at film size with `options`; the framebuffer is not touched.
    pub fn denoised(&self, options: &DenoiseOptions) -> Vec<Rgb> {
        let means = self.film.means();
        let (w, h) = self.film_size();
        self.exec.run(|par| denoise_options(&means, w, h, options, par))
    }

    /// Develops the current accumulation at the output size with the display style, optionally denoised with
    /// `denoise` (quality and strength; the coverage too on a transparent background); a scaled film is denoised at
    /// film size, then enlarged with the upscale filter.
    pub fn develop(&self, denoise: Option<DenoiseOptions>) -> Image {
        let means = self.film.means();
        let (fw, fh) = self.film_size();
        let transparent = self.snapshot.environment.background == BackgroundMode::Transparent;
        let (radiance, alpha): (Vec<Rgb>, Vec<f32>) = match denoise {
            Some(o) if o.strength > 0.0 => self.exec.run(|par| {
                let radiance = denoise_options(&means, fw, fh, &o, par);
                let alpha = if transparent { denoise_alpha(&means, fw, fh, &o, par) } else { means.iter().map(|m| m.alpha).collect() };
                (radiance, alpha)
            }),
            _ => (means.iter().map(|m| m.radiance).collect(), means.iter().map(|m| m.alpha).collect()),
        };
        if (fw, fh) == (self.width, self.height) {
            return develop(&radiance, &alpha, self.width, self.height, &self.style, transparent);
        }
        let (radiance, alpha) = upscale(&radiance, &alpha, fw, fh, self.width, self.height, self.upscale);
        develop(&radiance, &alpha, self.width, self.height, &self.style, transparent)
    }
}
