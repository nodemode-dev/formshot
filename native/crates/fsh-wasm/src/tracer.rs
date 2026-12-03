use std::sync::atomic::AtomicBool;
use std::sync::Arc;

use fsh_render_gpu::{Accumulator, Changes, GpuContext, GpuRenderer, Refusals, RendererOptions, Result};
use fsh_scene::fsh_materials::TextureSet;
use fsh_scene::{RenderCamera, RenderSnapshot};

pub struct Tracer {
    r: GpuRenderer,
    width: u32,
    height: u32,
    textures: Option<TextureSet>,
    camera: RenderCamera,
}

fn sized(snapshot: &RenderSnapshot, width: u32, height: u32) -> Arc<RenderSnapshot> {
    let mut s = snapshot.clone();
    s.render.width = width;
    s.render.height = height;
    Arc::new(s)
}

impl Tracer {
    pub async fn new(ctx: Arc<GpuContext>, snapshot: &RenderSnapshot, width: u32, height: u32) -> Result<Self> {
        let r = GpuRenderer::with_context(ctx, sized(snapshot, width, height), RendererOptions::default()).await?;
        Ok(Self { r, width, height, textures: None, camera: snapshot.camera })
    }

    pub fn set_textures(&mut self, set: TextureSet) -> Result<bool> {
        self.textures = Some(set.clone());
        let _ = self.r.set_textures(Some(set));
        Ok(true)
    }

    pub fn set_environment_image(&mut self, image: Option<fsh_render_cpu::EnvImage>) {
        let _ = self.r.set_environment_image(image);
    }

    pub fn set_ies(&mut self, tables: Vec<Arc<fsh_scene::lighting::IesTable>>) {
        let _ = self.r.set_ies(tables);
    }

    pub fn update_display(&mut self, style: fsh_scene::ImageStyle) {
        self.r.update_display(style);
    }

    pub fn display_style(&self) -> &fsh_scene::ImageStyle {
        self.r.display_style()
    }

    pub fn textures(&self) -> Option<&TextureSet> {
        self.textures.as_ref()
    }

    pub fn set_scene(&mut self, snapshot: &RenderSnapshot) -> Result<Changes> {
        let c = self.r.set_snapshot(sized(snapshot, self.width, self.height))?;
        self.camera = snapshot.camera;
        Ok(c)
    }

    pub fn set_camera(&mut self, camera: &RenderCamera) {
        self.r.update_camera(camera);
        self.camera = *camera;
    }

    pub fn camera(&self) -> &RenderCamera {
        &self.camera
    }

    pub fn resize(&mut self, width: u32, height: u32) -> Result<()> {
        if width == self.width && height == self.height {
            return Ok(());
        }
        self.r.set_resolution(width, height)?;
        self.width = width;
        self.height = height;
        Ok(())
    }

    pub fn set_scale(&mut self, scale: f32) -> Result<()> {
        self.r.set_resolution_scale(scale)
    }

    pub fn submit(&mut self, samples: u32) -> Result<()> {
        self.r.submit(samples, &AtomicBool::new(false)).map(|_| ())
    }

    pub fn requested(&self) -> u32 {
        self.r.stats().requested
    }

    pub fn accum(&self) -> &Accumulator {
        self.r.accumulator()
    }

    pub fn refusals(&self) -> &Refusals {
        self.r.refusals()
    }

    pub fn snapshot(&self) -> &Arc<RenderSnapshot> {
        self.r.snapshot()
    }

    pub fn kernel(&self) -> (&str, u64, usize) {
        let (entry, hash, lines, _) = self.r.kernel_info();
        (entry, hash, lines)
    }

    pub fn film_size(&self) -> (u32, u32) {
        self.r.film_size()
    }

    pub fn device_bytes(&self) -> u64 {
        self.r.device_bytes()
    }
}
