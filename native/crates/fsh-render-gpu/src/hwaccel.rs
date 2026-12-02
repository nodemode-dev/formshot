use std::sync::Arc;

use fsh_accel::MeshBvh;

use crate::context::GpuContext;
use crate::host::HostScene;
use crate::layout::{B_TLAS, HW_BIND_GROUPS, HW_CUSTOM_LIMIT, INST_IN_TREE, MESH_BASE_LIMIT, NONE};
use crate::scene::GpuScene;
use crate::traversal::AccelReport;

/// Bytes between two corners in the triangle buffer when it serves as a bottom-level vertex input.
const VERTEX_STRIDE: u64 = 16;
/// Ray-query instance masks hold 8 bits; every visibility bit fits.
const MASK_BITS: u32 = 0xff;

/// Layout of bind group 2 for the hardware traversal kernel: the top-level acceleration structure.
pub fn hw_layout_entries() -> Vec<wgpu::BindGroupLayoutEntry> {
    vec![wgpu::BindGroupLayoutEntry {
        binding: B_TLAS,
        visibility: wgpu::ShaderStages::COMPUTE,
        ty: wgpu::BindingType::AccelerationStructure { vertex_return: false },
        count: None,
    }]
}

/// Hardware acceleration structures over the uploaded scene: one bottom level per unique mesh read from the triangle
/// buffer, one top level over the instances with their transforms, visibility masks and instance indices.
pub struct HwAccel {
    ctx: Arc<GpuContext>,
    blas: Vec<Option<(Arc<MeshBvh>, wgpu::Blas)>>,
    tlas: wgpu::Tlas,
    capacity: u32,
    layout: wgpu::BindGroupLayout,
    group: wgpu::BindGroup,
    report: AccelReport,
}

fn transform(world: &[[f32; 4]; 3]) -> [f32; 12] {
    let mut t = [0.0; 12];
    for (r, row) in world.iter().enumerate() {
        t[r * 4..r * 4 + 4].copy_from_slice(row);
    }
    t
}

fn tree_instances(host: &HostScene) -> Vec<u32> {
    host.instances
        .iter()
        .enumerate()
        .filter(|(_, r)| r.flags & INST_IN_TREE != 0 && r.root != NONE)
        .map(|(i, _)| i as u32)
        .collect()
}

fn size_of(tri_count: u32) -> wgpu::BlasTriangleGeometrySizeDescriptor {
    wgpu::BlasTriangleGeometrySizeDescriptor {
        vertex_format: wgpu::VertexFormat::Float32x3,
        vertex_count: tri_count * 3,
        index_format: None,
        index_count: None,
        flags: wgpu::AccelerationStructureGeometryFlags::OPAQUE,
    }
}

impl HwAccel {
    /// Why hardware traversal cannot serve this device and scene, or `None` when it can be tried.
    pub fn unavailable(ctx: &GpuContext, host: &HostScene) -> Option<String> {
        if !ctx.has_ray_query() {
            return Some("the adapter offers no ray queries".into());
        }
        let l = ctx.limits();
        if l.max_bind_groups < HW_BIND_GROUPS {
            return Some(format!("the device binds {} groups, the hardware kernel needs {HW_BIND_GROUPS}", l.max_bind_groups));
        }
        if l.max_acceleration_structures_per_shader_stage < 1 {
            return Some("the device binds no acceleration structure in a compute stage".into());
        }
        if !host.mesh_bases {
            return Some(format!("a mesh starts past triangle slot {}, which an acceleration-structure hit cannot address", MESH_BASE_LIMIT - 1));
        }
        let n = tree_instances(host).len() as u64;
        if n >= HW_CUSTOM_LIMIT as u64 || n > l.max_tlas_instance_count as u64 {
            return Some(format!("{n} instances exceed the top-level limit of {}", l.max_tlas_instance_count.min(HW_CUSTOM_LIMIT - 1)));
        }
        if let Some(m) = host.bvh.meshes.iter().find(|m| m.tri_count as u64 > l.max_blas_primitive_count as u64) {
            return Some(format!("a mesh of {} triangles exceeds the bottom-level limit of {}", m.tri_count, l.max_blas_primitive_count));
        }
        None
    }

    /// Builds every structure for the uploaded scene and waits for the device; the error text names what failed.
    pub fn new(ctx: Arc<GpuContext>, scene: &GpuScene) -> std::result::Result<Self, String> {
        if let Some(why) = Self::unavailable(&ctx, scene.host()) {
            return Err(why);
        }
        let device = ctx.device();
        let layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor { label: Some("tlas"), entries: &hw_layout_entries() });
        let capacity = (tree_instances(scene.host()).len() as u32).max(1);
        let tlas = Self::make_tlas(device, capacity);
        let group = Self::bind(device, &layout, &tlas);
        let mut s = Self { ctx, blas: Vec::new(), tlas, capacity, layout, group, report: AccelReport::default() };
        s.rebuild(scene, false)?;
        Ok(s)
    }

    fn make_tlas(device: &wgpu::Device, capacity: u32) -> wgpu::Tlas {
        device.create_tlas(&wgpu::CreateTlasDescriptor {
            label: Some("tlas"),
            max_instances: capacity,
            flags: wgpu::AccelerationStructureFlags::PREFER_FAST_TRACE | wgpu::AccelerationStructureFlags::ALLOW_UPDATE,
            update_mode: wgpu::AccelerationStructureUpdateMode::PreferUpdate,
        })
    }

    fn bind(device: &wgpu::Device, layout: &wgpu::BindGroupLayout, tlas: &wgpu::Tlas) -> wgpu::BindGroup {
        device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: Some("tlas"),
            layout,
            entries: &[wgpu::BindGroupEntry { binding: B_TLAS, resource: tlas.as_binding() }],
        })
    }

    /// Brings the structures up to date with the uploaded scene. With `top_only` (transforms, masks, tints or material
    /// choices changed, geometry did not) the bottom levels are kept and only the top level is rebuilt; otherwise
    /// each mesh whose tree is new gets a new bottom level and unchanged meshes keep theirs. Waits for the device.
    pub fn rebuild(&mut self, scene: &GpuScene, top_only: bool) -> std::result::Result<(), String> {
        let start = std::time::Instant::now();
        let host = scene.host();
        if let Some(why) = Self::unavailable(&self.ctx, host) {
            return Err(why);
        }
        let top_only = top_only && self.blas.len() == host.bvh.meshes.len();
        let device = self.ctx.device().clone();
        let oom = device.push_error_scope(wgpu::ErrorFilter::OutOfMemory);
        let validation = device.push_error_scope(wgpu::ErrorFilter::Validation);
        let mut fresh: Vec<usize> = Vec::new();
        let (mut built, mut reused) = (0u32, 0u32);
        if !top_only {
            let old = std::mem::take(&mut self.blas);
            for (k, m) in host.bvh.meshes.iter().enumerate() {
                let keep = old.iter().flatten().find(|(b, _)| Arc::ptr_eq(b, &m.bvh)).cloned();
                let entry = match keep {
                    Some(e) => {
                        reused += 1;
                        Some(e)
                    }
                    None if m.tri_count > 0 => {
                        let blas = device.create_blas(
                            &wgpu::CreateBlasDescriptor {
                                label: Some("blas"),
                                flags: wgpu::AccelerationStructureFlags::PREFER_FAST_TRACE,
                                update_mode: wgpu::AccelerationStructureUpdateMode::Build,
                            },
                            wgpu::BlasGeometrySizeDescriptors::Triangles { descriptors: vec![size_of(m.tri_count)] },
                        );
                        fresh.push(k);
                        built += 1;
                        Some((m.bvh.clone(), blas))
                    }
                    None => None,
                };
                self.blas.push(entry);
            }
        } else {
            reused = self.blas.iter().flatten().count() as u32;
        }
        let members = tree_instances(host);
        let need = (members.len() as u32).max(1);
        if need > self.capacity {
            self.capacity = need.next_power_of_two();
            self.tlas = Self::make_tlas(&device, self.capacity);
            self.group = Self::bind(&device, &self.layout, &self.tlas);
        }
        let mut placed = 0usize;
        for &i in &members {
            let rec = &host.instances[i as usize];
            let mesh = host.bvh.instances[i as usize].mesh as usize;
            let Some(Some((_, blas))) = self.blas.get(mesh) else { continue };
            self.tlas[placed] = Some(wgpu::TlasInstance::new(blas, transform(&rec.world), i, (rec.mask & MASK_BITS) as u8));
            placed += 1;
        }
        for k in placed..self.capacity as usize {
            self.tlas[k] = None;
        }
        let sizes: Vec<wgpu::BlasTriangleGeometrySizeDescriptor> = fresh.iter().map(|&k| size_of(host.bvh.meshes[k].tri_count)).collect();
        let tris = scene.triangle_buffer();
        let entries: Vec<wgpu::BlasBuildEntry> = fresh
            .iter()
            .zip(&sizes)
            .filter_map(|(&k, size)| {
                let (_, blas) = self.blas[k].as_ref()?;
                Some(wgpu::BlasBuildEntry {
                    blas,
                    geometry: wgpu::BlasGeometries::TriangleGeometries(vec![wgpu::BlasTriangleGeometry {
                        size,
                        vertex_buffer: tris,
                        first_vertex: host.bvh.meshes[k].tri_base * 3,
                        vertex_stride: VERTEX_STRIDE,
                        index_buffer: None,
                        first_index: None,
                        transform_buffer: None,
                        transform_buffer_offset: None,
                    }]),
                })
            })
            .collect();
        let mut enc = device.create_command_encoder(&wgpu::CommandEncoderDescriptor { label: Some("acceleration structures") });
        enc.build_acceleration_structures(entries.iter(), std::iter::once(&self.tlas));
        self.ctx.queue().submit([enc.finish()]);
        let waited = device.poll(wgpu::PollType::wait_indefinitely()).map_err(|e| e.to_string());
        let v = pollster::block_on(validation.pop());
        let o = pollster::block_on(oom.pop());
        if let Some(e) = v.or(o) {
            self.blas.clear();
            return Err(format!("the acceleration structures did not build: {e}"));
        }
        waited.map_err(|e| format!("the device stopped while building acceleration structures: {e}"))?;
        self.ctx.check().map_err(|e| e.to_string())?;
        let r = &mut self.report;
        r.meshes = self.blas.iter().flatten().count() as u32;
        r.instances = placed as u32;
        r.blas_built = built;
        r.blas_reused = reused;
        r.top_only = top_only;
        r.updates += 1;
        if top_only {
            r.top_updates += 1;
        }
        r.seconds = start.elapsed().as_secs_f64();
        Ok(())
    }

    /// Bind group 2 layout.
    pub fn layout(&self) -> &wgpu::BindGroupLayout {
        &self.layout
    }

    /// Bind group 2.
    pub fn group(&self) -> &wgpu::BindGroup {
        &self.group
    }

    /// What the structures hold and what the last update did.
    pub fn report(&self) -> &AccelReport {
        &self.report
    }
}
