use std::sync::Arc;

use bytemuck::Pod;
use fsh_materials::TextureSet;
use fsh_render_cpu::{EnvImage, IntegratorSettings};
use fsh_scene::{RenderCamera, RenderSnapshot};

use crate::context::GpuContext;
use crate::error::{GpuError, Result};
use crate::host::{set_camera_film, set_settings, HostScene};
use crate::layout::{
    BvhNode, Frame, Instance, Triangle, Vertex, B_FRAME, B_INSTANCES, B_LIGHTS, B_MATERIALS, B_NODES, B_SOBOL, B_TABLES,
    B_TRIS, B_VERTS, FRAME_ADAPTIVE, FRAME_CAMERA_BYTES, FRAME_HW_TLAS, FRAME_REGION, FRAME_SAMPLES_OFFSET, NONE,
};

const RUN_FLAGS: u32 = FRAME_ADAPTIVE | FRAME_REGION;
use crate::refusals::{Refusal, RefusalKind};

/// What one update sent to the device.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Changes {
    /// Frame uniform rewritten (always, it is 272 bytes).
    pub frame: bool,
    /// Every geometry buffer rebuilt (meshes or the set of placed instances changed).
    pub geometry: bool,
    /// Top-level nodes and instance records rewritten.
    pub instances: bool,
    /// Material records rewritten.
    pub materials: bool,
    /// Light records rewritten.
    pub lights: bool,
    /// Environment tables rebuilt and rewritten.
    pub environment: bool,
    /// Bind group 0 was recreated because a buffer grew.
    pub rebound: bool,
    /// Bytes written to the device.
    pub bytes: u64,
}

struct Slot {
    buffer: wgpu::Buffer,
    size: u64,
}

/// Refusal code of a texture set that does not fit the `tables` binding with everything else in it.
pub const TEXTURE_MEMORY: &str = "texture_memory";

fn texture_refusal(bytes: u64, bind: u64) -> Refusal {
    Refusal {
        kind: RefusalKind::Limit,
        code: TEXTURE_MEMORY,
        message: format!("textures, programs and lighting tables need {bytes} bytes, the device binds at most {bind}"),
    }
}

fn padded<T: Pod + Default>(v: &[T]) -> Vec<u8> {
    if v.is_empty() {
        bytemuck::bytes_of(&T::default()).to_vec()
    } else {
        bytemuck::cast_slice(v).to_vec()
    }
}

fn storage_entry(binding: u32) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer { ty: wgpu::BufferBindingType::Storage { read_only: true }, has_dynamic_offset: false, min_binding_size: None },
        count: None,
    }
}

fn uniform_entry(binding: u32, size: u64) -> wgpu::BindGroupLayoutEntry {
    wgpu::BindGroupLayoutEntry {
        binding,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::Buffer { ty: wgpu::BufferBindingType::Uniform, has_dynamic_offset: false, min_binding_size: wgpu::BufferSize::new(size) },
        count: None,
    }
}

/// Layout of bind group 0 (scene), shared by every kernel.
pub fn scene_layout_entries() -> Vec<wgpu::BindGroupLayoutEntry> {
    vec![
        uniform_entry(B_FRAME, std::mem::size_of::<Frame>() as u64),
        uniform_entry(B_SOBOL, std::mem::size_of::<crate::layout::Sobol>() as u64),
        storage_entry(B_NODES),
        storage_entry(B_TRIS),
        storage_entry(B_VERTS),
        storage_entry(B_INSTANCES),
        storage_entry(B_MATERIALS),
        storage_entry(B_LIGHTS),
        storage_entry(B_TABLES),
    ]
}

/// The scene on the device: buffers of group 0 and the host records they came from.
pub struct GpuScene {
    ctx: Arc<GpuContext>,
    host: HostScene,
    snapshot: Arc<RenderSnapshot>,
    image: Option<EnvImage>,
    settings: IntegratorSettings,
    frame: wgpu::Buffer,
    sobol: wgpu::Buffer,
    slots: [Slot; 7],
    layout: wgpu::BindGroupLayout,
    group: wgpu::BindGroup,
    revision: u32,
    hw_tlas: bool,
    run_flags: u32,
    region: [u32; 4],
}

const S_NODES: usize = 0;
const S_TRIS: usize = 1;
const S_INSTANCES: usize = 3;
const S_MATERIALS: usize = 4;
const S_LIGHTS: usize = 5;
const S_TABLES: usize = 6;
const SLOT_BINDINGS: [u32; 7] = [B_NODES, B_TRIS, B_VERTS, B_INSTANCES, B_MATERIALS, B_LIGHTS, B_TABLES];
const SLOT_NAMES: [&str; 7] = ["nodes", "triangles", "vertices", "instances", "materials", "lights", "tables"];

fn slot_usage(ctx: &GpuContext, i: usize) -> wgpu::BufferUsages {
    if i == S_TRIS && ctx.has_ray_query() {
        wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::BLAS_INPUT
    } else {
        wgpu::BufferUsages::STORAGE
    }
}

fn slot_bytes(h: &HostScene) -> [Vec<u8>; 7] {
    [
        padded::<BvhNode>(&h.nodes),
        padded::<Triangle>(&h.triangles),
        padded::<Vertex>(&h.vertices),
        padded::<Instance>(&h.instances),
        padded(&h.materials),
        padded(&h.light_records()),
        padded(&h.tables),
    ]
}

impl GpuScene {
    /// Builds the host records and uploads everything; refuses when a buffer exceeds the device's binding limit.
    pub fn new(ctx: Arc<GpuContext>, snapshot: Arc<RenderSnapshot>, image: Option<EnvImage>, settings: IntegratorSettings) -> Result<Self> {
        let host = HostScene::build(&snapshot, image.as_ref(), None, &settings, None)?;
        let bytes = slot_bytes(&host);
        Self::check_sizes(&ctx, &bytes, false)?;
        let device = ctx.device();
        let mk = |label: &str, data: &[u8], usage: wgpu::BufferUsages| {
            let buffer = device.create_buffer(&wgpu::BufferDescriptor { label: Some(label), size: data.len() as u64, usage: usage | wgpu::BufferUsages::COPY_DST, mapped_at_creation: false });
            ctx.queue().write_buffer(&buffer, 0, data);
            buffer
        };
        let frame = mk("frame", bytemuck::bytes_of(&host.frame), wgpu::BufferUsages::UNIFORM);
        let sobol = mk("sobol", bytemuck::bytes_of(&host.sobol), wgpu::BufferUsages::UNIFORM);
        let slots = std::array::from_fn(|i| Slot { size: bytes[i].len() as u64, buffer: mk(SLOT_NAMES[i], &bytes[i], slot_usage(&ctx, i)) });
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor { label: Some("scene"), entries: &scene_layout_entries() });
        let group = Self::bind(device, &layout, &frame, &sobol, &slots);
        Ok(Self { ctx, host, snapshot, image, settings, frame, sobol, slots, layout, group, revision: 0, hw_tlas: false, run_flags: 0, region: [0; 4] })
    }

    fn check_sizes(ctx: &GpuContext, bytes: &[Vec<u8>; 7], textures: bool) -> Result<()> {
        let bind = ctx.limits().max_storage_buffer_binding_size;
        let over: Vec<Refusal> = bytes
            .iter()
            .zip(SLOT_NAMES)
            .filter(|(b, _)| b.len() as u64 > bind)
            .map(|(b, name)| match name {
                "tables" if textures => texture_refusal(b.len() as u64, bind),
                _ => Refusal {
                    kind: RefusalKind::Limit,
                    code: name,
                    message: format!("{name} need {} bytes, the device binds at most {bind}", b.len()),
                },
            })
            .collect();
        if over.is_empty() {
            Ok(())
        } else {
            Err(GpuError::Refused(over))
        }
    }

    fn bind(device: &wgpu::Device, layout: &wgpu::BindGroupLayout, frame: &wgpu::Buffer, sobol: &wgpu::Buffer, slots: &[Slot; 7]) -> wgpu::BindGroup {
        let mut entries = vec![
            wgpu::BindGroupEntry { binding: B_FRAME, resource: frame.as_entire_binding() },
            wgpu::BindGroupEntry { binding: B_SOBOL, resource: sobol.as_entire_binding() },
        ];
        for (s, b) in slots.iter().zip(SLOT_BINDINGS) {
            entries.push(wgpu::BindGroupEntry { binding: b, resource: s.buffer.as_entire_binding() });
        }
        device.create_bind_group(&wgpu::BindGroupDescriptor { label: Some("scene"), layout, entries: &entries })
    }

    fn write_slot(&mut self, i: usize, data: &[u8], changes: &mut Changes) {
        if data.len() as u64 <= self.slots[i].size {
            self.ctx.queue().write_buffer(&self.slots[i].buffer, 0, data);
        } else {
            let buffer = self.ctx.device().create_buffer(&wgpu::BufferDescriptor {
                label: Some(SLOT_NAMES[i]),
                size: data.len() as u64,
                usage: slot_usage(&self.ctx, i) | wgpu::BufferUsages::COPY_DST,
                mapped_at_creation: false,
            });
            self.ctx.queue().write_buffer(&buffer, 0, data);
            self.slots[i] = Slot { buffer, size: data.len() as u64 };
            changes.rebound = true;
        }
        changes.bytes += data.len() as u64;
    }

    fn write_frame(&mut self, changes: &mut Changes) {
        self.revision = self.revision.wrapping_add(1);
        self.host.frame.revision = self.revision;
        if self.hw_tlas {
            self.host.frame.flags |= FRAME_HW_TLAS;
        } else {
            self.host.frame.flags &= !FRAME_HW_TLAS;
        }
        self.host.frame.flags = (self.host.frame.flags & !RUN_FLAGS) | self.run_flags;
        let f = &mut self.host.frame;
        [f.region_x0, f.region_y0, f.region_x1, f.region_y1] = self.region;
        self.ctx.queue().write_buffer(&self.frame, 0, bytemuck::bytes_of(&self.host.frame));
        changes.frame = true;
        changes.bytes += std::mem::size_of::<Frame>() as u64;
    }

    fn finish(&mut self, changes: &mut Changes) {
        if changes.rebound {
            self.group = Self::bind(self.ctx.device(), &self.layout, &self.frame, &self.sobol, &self.slots);
        }
    }

    fn write_tables_from(&mut self, from: usize, changes: &mut Changes) {
        let total = (self.host.tables.len().max(1) * 4) as u64;
        if total <= self.slots[S_TABLES].size && from < self.host.tables.len() {
            let tail = bytemuck::cast_slice(&self.host.tables[from..]).to_vec();
            self.ctx.queue().write_buffer(&self.slots[S_TABLES].buffer, (from * 4) as u64, &tail);
            changes.bytes += tail.len() as u64;
        } else if total > self.slots[S_TABLES].size {
            let t = padded(&self.host.tables);
            self.write_slot(S_TABLES, &t, changes);
        }
    }

    fn write_tables_tail(&mut self, changes: &mut Changes) {
        self.write_tables_from(self.host.tables_fixed, changes);
    }

    fn write_materials(&mut self, changes: &mut Changes) {
        let m = padded(&self.host.materials);
        self.write_slot(S_MATERIALS, &m, changes);
        changes.materials = true;
    }

    fn upload_all(&mut self, changes: &mut Changes) -> Result<()> {
        let bytes = slot_bytes(&self.host);
        Self::check_sizes(&self.ctx, &bytes, self.host.texture_dir != NONE || self.host.lighting_offset != NONE)?;
        for (i, b) in bytes.iter().enumerate() {
            self.write_slot(i, b, changes);
        }
        changes.geometry = true;
        changes.instances = true;
        changes.materials = true;
        changes.lights = true;
        Ok(())
    }

    /// Moves to a new snapshot, re-uploading only what differs: instances alone (transforms, masks, tints,
    /// material choices), materials alone, lights alone, the environment, or every geometry buffer.
    pub fn update(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<Changes> {
        let mut c = Changes::default();
        let old = self.snapshot.clone();
        let geometry_same = old.meshes.len() == snapshot.meshes.len()
            && old.meshes.iter().zip(&snapshot.meshes).all(|(a, b)| Arc::ptr_eq(a, b))
            && old.instances.len() == snapshot.instances.len()
            && old.instances.iter().zip(&snapshot.instances).all(|(a, b)| a.mesh == b.mesh);
        let instances_same = geometry_same && old.instances == snapshot.instances;
        let materials_same =
            old.materials == snapshot.materials && old.default_material == snapshot.default_material && old.ground.roughness == snapshot.ground.roughness;
        let env_same = old.environment == snapshot.environment;
        let lights_same =
            old.lights == snapshot.lights && old.bounds == snapshot.bounds && old.lighting == snapshot.lighting && old.cutaways == snapshot.cutaways;
        let mut full = !geometry_same;
        if !full && !instances_same {
            full = !self.host.update_instances(&snapshot)?;
            if !full {
                let top = self.host.bvh.top_capacity as usize;
                let nodes = bytemuck::cast_slice(&self.host.nodes[..top]).to_vec();
                self.ctx.queue().write_buffer(&self.slots[S_NODES].buffer, 0, &nodes);
                c.bytes += nodes.len() as u64;
                let inst = padded(&self.host.instances);
                self.write_slot(S_INSTANCES, &inst, &mut c);
                c.instances = true;
            }
        }
        if !full && !materials_same && !self.host.attributes_match(&snapshot) {
            full = true;
        }
        if full {
            let textures = self.host.textures.clone();
            self.host = HostScene::build(&snapshot, self.image.as_ref(), textures.as_ref(), &self.settings, Some(&self.host))?;
            self.upload_all(&mut c)?;
            c.environment = true;
        } else {
            let mut tables_from = None;
            if !materials_same {
                self.host.update_materials(&snapshot);
                self.write_materials(&mut c);
                tables_from = Some(self.host.programs_start);
            }
            let relight = !lights_same
                || !materials_same
                || !instances_same
                || old.camera.motion != snapshot.camera.motion
                || old.render.transport.spectral != snapshot.render.transport.spectral;
            if !env_same {
                self.host.update_lighting(&snapshot, self.image.as_ref());
                let t = padded(&self.host.tables);
                self.write_slot(S_TABLES, &t, &mut c);
                self.write_materials(&mut c);
                c.environment = true;
            } else if relight {
                self.host.update_lights(&snapshot);
                let from = tables_from.unwrap_or(self.host.tables_fixed);
                self.write_tables_from(from, &mut c);
            }
            if !env_same || relight {
                let l = padded(&self.host.light_records());
                self.write_slot(S_LIGHTS, &l, &mut c);
                c.lights = true;
            }
        }
        self.host.frame = self.host.make_frame(&snapshot, &self.settings);
        self.snapshot = snapshot;
        self.write_frame(&mut c);
        self.finish(&mut c);
        Ok(c)
    }

    /// Supplies (or clears) the pixels of an image environment; rebuilds the tables and lights.
    pub fn set_environment_image(&mut self, image: Option<EnvImage>) -> Changes {
        let mut c = Changes::default();
        self.image = image;
        self.host.update_lighting(&self.snapshot, self.image.as_ref());
        let t = padded(&self.host.tables);
        self.write_slot(S_TABLES, &t, &mut c);
        self.write_materials(&mut c);
        let l = padded(&self.host.light_records());
        self.write_slot(S_LIGHTS, &l, &mut c);
        c.environment = true;
        c.lights = true;
        let mut f = self.host.frame;
        self.host.scene_fields(&mut f, &self.snapshot);
        self.host.frame = f;
        self.write_frame(&mut c);
        self.finish(&mut c);
        c
    }

    /// Supplies (or clears) the texture pixels the snapshot's programs sample, in `RenderSnapshot::textures` order:
    /// rewrites `tables` from the texture block on, the material records (their program offsets move) and the
    /// lights. Refuses with `texture_memory`, keeping the current pixels, when `tables` would not fit one binding.
    pub fn set_textures(&mut self, textures: Option<TextureSet>) -> Result<Changes> {
        let bind = self.ctx.limits().max_storage_buffer_binding_size;
        let bytes = (self.host.tables_len_with(textures.as_ref()).max(1) * 4) as u64;
        if bytes > bind {
            return Err(GpuError::Refused(vec![texture_refusal(bytes, bind)]));
        }
        let mut c = Changes::default();
        self.host.set_textures(&self.snapshot, textures);
        let from = self.host.textures_start;
        self.write_tables_from(from, &mut c);
        self.write_materials(&mut c);
        let l = padded(&self.host.light_records());
        self.write_slot(S_LIGHTS, &l, &mut c);
        c.lights = true;
        let mut f = self.host.frame;
        self.host.scene_fields(&mut f, &self.snapshot);
        self.host.frame = f;
        self.write_frame(&mut c);
        self.finish(&mut c);
        Ok(c)
    }

    /// Supplies the IES tables of the snapshot's lamps (`RenderLighting::ies` order): rebuilds the light table and the
    /// lighting block. Refuses with `texture_memory`, keeping the current tables, when `tables` would not fit one
    /// binding.
    pub fn set_ies(&mut self, tables: Vec<std::sync::Arc<fsh_scene::lighting::IesTable>>) -> Result<Changes> {
        let bind = self.ctx.limits().max_storage_buffer_binding_size;
        let old = std::mem::replace(&mut self.host.ies, tables.clone());
        self.host.set_ies(&self.snapshot, tables);
        let bytes = (self.host.tables.len().max(1) * 4) as u64;
        if bytes > bind {
            self.host.set_ies(&self.snapshot, old);
            return Err(GpuError::Refused(vec![texture_refusal(bytes, bind)]));
        }
        let mut c = Changes::default();
        self.write_tables_tail(&mut c);
        let l = padded(&self.host.light_records());
        self.write_slot(S_LIGHTS, &l, &mut c);
        c.lights = true;
        let mut f = self.host.frame;
        self.host.scene_fields(&mut f, &self.snapshot);
        self.host.frame = f;
        self.write_frame(&mut c);
        self.finish(&mut c);
        Ok(c)
    }

    /// Sets the camera and the film size (`width` x `height` film pixels framing the output `aspect`) and rewrites the
    /// whole frame uniform.
    pub fn update_camera(&mut self, camera: &RenderCamera, width: u32, height: u32, aspect: f32) -> Changes {
        let mut c = Changes::default();
        set_camera_film(&mut self.host.frame, camera, width, height, aspect);
        self.host.frame.width = width;
        self.host.frame.height = height;
        self.write_frame(&mut c);
        c
    }

    /// Moves the camera on an unchanged film: writes only the camera block at the start of the frame uniform.
    pub fn update_camera_block(&mut self, camera: &RenderCamera, aspect: f32) -> Changes {
        if camera.motion != self.host.transport.camera {
            return self.update_camera_motion(camera, aspect);
        }
        let f = &mut self.host.frame;
        let (w, h) = (f.width, f.height);
        set_camera_film(f, camera, w, h, aspect);
        let bytes = &bytemuck::bytes_of(&self.host.frame)[..FRAME_CAMERA_BYTES as usize];
        self.ctx.queue().write_buffer(&self.frame, 0, bytes);
        Changes { frame: true, bytes: FRAME_CAMERA_BYTES, ..Changes::default() }
    }

    /// A camera move that changes the camera's motion keys: rebuilds the transport block at the end of `tables` and
    /// rewrites the whole frame uniform.
    fn update_camera_motion(&mut self, camera: &RenderCamera, aspect: f32) -> Changes {
        let mut c = Changes::default();
        let t = self.host.transport.offset;
        let from = if t == NONE { self.host.tables.len() } else { t as usize };
        self.host.tables.truncate(from);
        let h = &mut self.host;
        h.transport = crate::transport::append(&self.snapshot, &h.instance_ids, &camera.motion, &h.lights.records, &mut h.tables);
        self.write_tables_from(from, &mut c);
        self.host.frame.transport = self.host.transport.offset;
        let (w, h) = (self.host.frame.width, self.host.frame.height);
        set_camera_film(&mut self.host.frame, camera, w, h, aspect);
        self.write_frame(&mut c);
        self.finish(&mut c);
        c
    }

    /// Rewrites only the integrator fields of the frame uniform.
    pub fn set_settings(&mut self, settings: IntegratorSettings) -> Changes {
        let mut c = Changes::default();
        self.settings = settings;
        if self.host.set_emissive_lights(&self.snapshot, settings.emissive_lights) {
            self.write_tables_tail(&mut c);
            let l = padded(&self.host.light_records());
            self.write_slot(S_LIGHTS, &l, &mut c);
            c.lights = true;
            let mut f = self.host.frame;
            self.host.scene_fields(&mut f, &self.snapshot);
            self.host.frame = f;
            self.finish(&mut c);
        }
        set_settings(&mut self.host.frame, &settings);
        self.write_frame(&mut c);
        c
    }

    /// Writes the per-pass words of the frame uniform (samples this pass, pass index).
    pub fn write_pass(&mut self, samples: u32, pass_index: u32) {
        self.host.frame.samples = samples;
        self.host.frame.pass_index = pass_index;
        self.ctx.queue().write_buffer(&self.frame, FRAME_SAMPLES_OFFSET, bytemuck::cast_slice(&[samples, pass_index]));
    }

    /// Host records as uploaded.
    pub fn host(&self) -> &HostScene {
        &self.host
    }

    /// Current snapshot.
    pub fn snapshot(&self) -> &Arc<RenderSnapshot> {
        &self.snapshot
    }

    /// Marks the frame as traced through a top-level acceleration structure in group 2 (`FRAME_HW_TLAS`) or not, and
    /// rewrites the frame when that changes.
    pub fn set_hw_tlas(&mut self, on: bool) -> Changes {
        let mut c = Changes::default();
        if self.hw_tlas != on {
            self.hw_tlas = on;
            self.write_frame(&mut c);
        }
        c
    }

    /// Sets or clears `FRAME_ADAPTIVE` (the megakernel skips retired pixels) and rewrites the frame when it changes.
    pub fn set_adaptive_flag(&mut self, on: bool) -> Changes {
        self.set_run_flag(FRAME_ADAPTIVE, on)
    }

    /// Limits passes to the film pixels of `rect` (`FRAME_REGION`), or lifts the limit with `None`; rewrites the frame
    /// when anything changes.
    pub fn set_region(&mut self, rect: Option<fsh_render_cpu::PixelRect>) -> Changes {
        let region = rect.map_or([0; 4], |r| [r.x0, r.y0, r.x1, r.y1]);
        let flags = if rect.is_some() { self.run_flags | FRAME_REGION } else { self.run_flags & !FRAME_REGION };
        let mut c = Changes::default();
        if region != self.region || flags != self.run_flags {
            self.region = region;
            self.run_flags = flags;
            self.write_frame(&mut c);
        }
        c
    }

    fn set_run_flag(&mut self, flag: u32, on: bool) -> Changes {
        let mut c = Changes::default();
        let want = if on { self.run_flags | flag } else { self.run_flags & !flag };
        if want != self.run_flags {
            self.run_flags = want;
            self.write_frame(&mut c);
        }
        c
    }

    /// The triangle buffer (group 0 binding 3); with ray queries on it is also the vertex input of every bottom-level
    /// structure (Float32x3 at stride 16, three vertices per slot).
    pub fn triangle_buffer(&self) -> &wgpu::Buffer {
        &self.slots[S_TRIS].buffer
    }

    /// Bind group 0 layout.
    pub fn layout(&self) -> &wgpu::BindGroupLayout {
        &self.layout
    }

    /// Bind group 0.
    pub fn group(&self) -> &wgpu::BindGroup {
        &self.group
    }

    /// Bytes held on the device by group 0.
    pub fn device_bytes(&self) -> u64 {
        self.slots.iter().map(|s| s.size).sum::<u64>() + (std::mem::size_of::<Frame>() + std::mem::size_of::<crate::layout::Sobol>()) as u64
    }
}
