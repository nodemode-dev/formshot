use std::sync::Arc;

use fsh_render_cpu::IntegratorSettings;
use fsh_render_gpu::layout::{WORKGROUP_X, WORKGROUP_Y};
use fsh_render_gpu::{Accumulator, Changes, GpuContext, GpuError, GpuScene, Kernel, LimitsReport, Refusals, Result, KERNEL_ENTRY};
use fsh_scene::{RenderCamera, RenderSnapshot};

pub struct Tracer {
    ctx: Arc<GpuContext>,
    scene: GpuScene,
    accum: Accumulator,
    kernel: Kernel,
    refusals: Refusals,
    settings: IntegratorSettings,
    camera: RenderCamera,
    width: u32,
    height: u32,
    passes_total: u32,
    pub samples: u32,
}

fn sized(snapshot: &RenderSnapshot, width: u32, height: u32) -> Arc<RenderSnapshot> {
    let mut s = snapshot.clone();
    s.render.width = width;
    s.render.height = height;
    Arc::new(s)
}

fn check(ctx: &GpuContext, snapshot: &RenderSnapshot) -> Result<Refusals> {
    let limits = LimitsReport::from(&ctx.limits());
    let refusals = Refusals::check(snapshot, Some(&limits));
    let blocking = refusals.blocking();
    if !blocking.is_empty() {
        return Err(GpuError::Refused(blocking));
    }
    Ok(refusals)
}

impl Tracer {
    pub async fn new(ctx: Arc<GpuContext>, snapshot: &RenderSnapshot, width: u32, height: u32) -> Result<Self> {
        ctx.check()?;
        let snap = sized(snapshot, width, height);
        let mut refusals = check(&ctx, &snap)?;
        fsh_core::sampler::warm_up();
        let settings = IntegratorSettings { max_bounces: snap.render.max_bounces, seed: snap.render.seed, ..Default::default() };
        let camera = snap.camera;
        let scene = GpuScene::new(ctx.clone(), snap, None, settings)?;
        if let Some(r) = Refusals::stack(scene.host().bvh.stack_bound) {
            refusals.list.push(r);
        }
        let accum = Accumulator::new(&ctx, width, height)?;
        let kernel = Kernel::build(&ctx, KERNEL_ENTRY, &[scene.layout(), accum.layout()], None, None).await?;
        ctx.check()?;
        Ok(Self { ctx, scene, accum, kernel, refusals, settings, camera, width, height, passes_total: 0, samples: 0 })
    }

    pub fn set_scene(&mut self, snapshot: &RenderSnapshot) -> Result<Changes> {
        let snap = sized(snapshot, self.width, self.height);
        let mut refusals = check(&self.ctx, &snap)?;
        self.settings.max_bounces = snap.render.max_bounces;
        self.settings.seed = snap.render.seed;
        self.camera = snap.camera;
        let changes = self.scene.update(snap)?;
        self.scene.set_settings(self.settings);
        if let Some(r) = Refusals::stack(self.scene.host().bvh.stack_bound) {
            refusals.list.push(r);
        }
        self.refusals = refusals;
        self.reset();
        Ok(changes)
    }

    pub fn set_camera(&mut self, camera: &RenderCamera) {
        self.camera = *camera;
        self.scene.update_camera(camera, self.width, self.height);
        self.reset();
    }

    pub fn resize(&mut self, width: u32, height: u32) -> Result<()> {
        if width == self.width && height == self.height {
            return Ok(());
        }
        self.accum = Accumulator::new(&self.ctx, width, height)?;
        self.width = width;
        self.height = height;
        let cam = self.camera;
        self.scene.update_camera(&cam, width, height);
        self.reset();
        Ok(())
    }

    pub fn reset(&mut self) {
        let mut enc = self.ctx.device().create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("viewport reset") });
        self.accum.reset(&mut enc);
        self.ctx.queue().submit([enc.finish()]);
        self.samples = 0;
    }

    pub fn encode_pass(&mut self, enc: &mut wgpu::CommandEncoder, samples: u32) {
        self.scene.write_pass(samples, self.passes_total);
        {
            let mut pass = enc.begin_compute_pass(&wgpu::ComputePassDescriptor { label: Some("viewport pass"), timestamp_writes: None });
            pass.set_pipeline(&self.kernel.pipeline);
            pass.set_bind_group(0, self.scene.group(), &[]);
            for (b, g) in self.accum.bands().iter().zip(self.accum.groups()) {
                pass.set_bind_group(1, g, &[]);
                pass.dispatch_workgroups(b.width.div_ceil(WORKGROUP_X), b.rows.div_ceil(WORKGROUP_Y), 1);
            }
        }
        self.passes_total = self.passes_total.wrapping_add(1);
        self.samples += samples;
    }

    pub fn accum(&self) -> &Accumulator {
        &self.accum
    }

    pub fn refusals(&self) -> &Refusals {
        &self.refusals
    }

    pub fn snapshot(&self) -> &Arc<RenderSnapshot> {
        self.scene.snapshot()
    }

    pub fn kernel(&self) -> (&str, u64) {
        (&self.kernel.entry, self.kernel.hash)
    }

    pub fn size(&self) -> (u32, u32) {
        (self.width, self.height)
    }

    pub fn device_bytes(&self) -> u64 {
        self.scene.device_bytes() + self.accum.device_bytes()
    }
}
