use std::sync::Arc;

use fsh_accel::{GpuBvh, GpuInstanceGeometry, GpuNode, Instance as AccelInstance, MeshBvh, Scene};
use fsh_core::Rgb;
use fsh_materials::{SurfaceInputs, TextureSet};
use fsh_render_cpu::{surface_inputs, EnvImage, IntegratorSettings, PixelFilter};
use fsh_scene::{BackgroundMode, Mesh, Projection, RayVisibility, RenderCamera, RenderSnapshot, SurfaceParams};

use crate::bsdf_tables::BsdfTables;
use crate::emissive::EmissiveTable;
use crate::env::{build_environment, EnvTables};
use crate::error::Result;
use crate::layout::{
    vertex_stride, BvhNode, Frame, Instance, Light, Material, Sobol, Triangle, Vertex, BG_COLOUR, BG_ENVIRONMENT,
    BG_TRANSPARENT, COUNT_MASK, FILTER_BOX, FILTER_GAUSSIAN, FILTER_TENT, INST_NORMALS, INST_TANGENTS, INST_TINT,
    INST_UV_SHIFT, MAT_PROGRAM, MAX_GPU_UV_SETS, MESH_BASE_LIMIT, MESH_BASE_SHIFT, M_CAMERA, M_DIFFUSE, M_GLOSSY, M_SHADOW,
    M_TRANSMISSION, NONE, PROJ_ORTHOGRAPHIC, PROJ_PERSPECTIVE,
};
use crate::layout::{PROJ_CYLINDRICAL, PROJ_EQUIRECTANGULAR, PROJ_FISHEYE_EQUIDISTANT, PROJ_FISHEYE_EQUISOLID, PROJ_SHIFTED};
use crate::lights::{lamp_sources, LampSpec, LightTable};
use fsh_scene::lighting::IesTable;
use fsh_scene::{FisheyeCrop, FisheyeMapping};
use crate::refusals::program_refusal;
use crate::texpack;

/// A snapshot turned into the exact records the device receives, with nothing uploaded yet.
#[derive(Clone)]
pub struct HostScene {
    /// The flat BVH as fsh-accel exported it.
    pub bvh: GpuBvh,
    /// The CPU two-level scene the export came from.
    pub accel: Scene,
    /// Snapshot meshes with their trees, by snapshot mesh index (`None` where no BVH was needed).
    pub meshes: Vec<Option<(Arc<Mesh>, Arc<MeshBvh>)>>,
    /// Snapshot instance index of each accelerated instance.
    pub instance_ids: Vec<u32>,
    /// Upload records.
    pub nodes: Vec<BvhNode>,
    /// Every mesh root carries its first triangle slot in `info >> 8` (false when some slot needs more than 24 bits;
    /// hardware traversal is then unavailable).
    pub mesh_bases: bool,
    /// Upload records.
    pub triangles: Vec<Triangle>,
    /// Upload records: vertex attribute slots (normals, uv sets, tangents) of every exported mesh that has any.
    pub vertices: Vec<Vertex>,
    /// First slot of each exported mesh (`bvh.meshes` order), `NONE` when it carries no attribute.
    pub vertex_bases: Vec<u32>,
    /// Instance flag bits (`INST_NORMALS`, uv count, `INST_TANGENTS`) of each exported mesh's slots.
    pub vertex_flags: Vec<u32>,
    /// Per exported mesh: uv sets and tangents are packed because an instance of it runs a material program.
    pub attributes: Vec<bool>,
    /// Upload records.
    pub instances: Vec<Instance>,
    /// Snapshot materials, then the built-in default, then the ground.
    pub materials: Vec<Material>,
    /// Lamps and selection.
    pub lights: LightTable,
    /// The procedural sky's sun, kept for light-only updates.
    pub sun: Option<LampSpec>,
    /// Environment tables.
    pub env: EnvTables,
    /// Emissive triangles sampled as lights.
    pub emissive: EmissiveTable,
    /// Samples emissive triangles as lights (the integrator setting of the same name).
    pub emissive_lights: bool,
    /// The `tables` buffer: environment, then BSDF tables when present, then the texture block, then the program
    /// blobs, then the emissive block.
    pub tables: Vec<f32>,
    /// Floats of `tables` before the emissive block (the part a light-only update keeps).
    pub tables_fixed: usize,
    /// Float offset where the texture block starts (the end of the environment and BSDF tables).
    pub textures_start: usize,
    /// Float offset where the program blobs start (the end of the texture block).
    pub programs_start: usize,
    /// Float offset of the texture directory, `NONE` without textures.
    pub texture_dir: u32,
    /// Pixels of the snapshot's textures, in `RenderSnapshot::textures` order.
    pub textures: Option<TextureSet>,
    /// Float offsets of the BSDF energy tables in `tables`: conductor, conductor average, dielectric, sheen.
    pub bsdf_offsets: [u32; 4],
    /// Float offset of the emissive block, `NONE` without one.
    pub emissive_offset: u32,
    /// IES tables in `RenderLighting::ies` order (a missing one stands as the uniform table).
    pub ies: Vec<Arc<IesTable>>,
    /// Float offset of the lighting block after the emissive block, `NONE` when the lighting is neutral.
    pub lighting_offset: u32,
    /// The transport block after the lighting block (motion keys), absent when nothing moves.
    pub transport: crate::transport::TransportBlock,
    /// The geometry block (cutaways and rounded edges) after the transport block, offset `NONE` when the scene has
    /// neither.
    pub geo: crate::geo::GeoBlock,
    /// The fibre block (curve trees, fibre looks, roots and strand colours) after the geometry block, offset `NONE`
    /// when the scene has no fibres.
    pub fibres: crate::fibres::FibreBlock,
    /// Depth of the deepest curve tree the fibre block was built from (0 without fibres).
    pub fibre_depth: u32,
    /// Sobol direction numbers.
    pub sobol: Sobol,
    /// The frame uniform.
    pub frame: Frame,
}

fn accel_mask(rays: u8) -> u32 {
    let mut m = 0;
    for (bit, out) in [
        (RayVisibility::CAMERA, M_CAMERA),
        (RayVisibility::SHADOW, M_SHADOW),
        (RayVisibility::DIFFUSE, M_DIFFUSE),
        (RayVisibility::GLOSSY, M_GLOSSY),
        (RayVisibility::TRANSMISSION, M_TRANSMISSION),
    ] {
        if rays & bit != 0 {
            m |= out;
        }
    }
    m
}

/// The Sobol direction numbers of fsh-core: dimension `d`, bit `b` at flat index `d * 32 + b`.
pub fn sobol_table() -> Sobol {
    let mut s = Sobol { v: [[0; 4]; 512] };
    for d in 0..64u32 {
        for b in 0..32u32 {
            let i = (d * 32 + b) as usize;
            s.v[i / 4][i % 4] = fsh_core::sampler::sobol_raw(1u32 << b, d);
        }
    }
    s
}

/// One material record from sanitized surface inputs and the eta its BSDF is built with.
pub fn material_record(s: &SurfaceInputs, eta: f32) -> Material {
    Material {
        base_color: s.base_color.to_array(),
        base_weight: s.base_weight,
        specular_color: s.specular_color.to_array(),
        base_metalness: s.base_metalness,
        transmission_color: s.transmission_color.to_array(),
        base_diffuse_roughness: s.base_diffuse_roughness,
        coat_color: s.coat_color.to_array(),
        specular_weight: s.specular_weight,
        fuzz_color: s.fuzz_color.to_array(),
        specular_roughness: s.specular_roughness,
        emission: s.emission.to_array(),
        specular_ior: s.specular_ior,
        specular_anisotropy: s.specular_anisotropy,
        transmission_weight: s.transmission_weight,
        coat_weight: s.coat_weight,
        coat_roughness: s.coat_roughness,
        coat_ior: s.coat_ior,
        fuzz_weight: s.fuzz_weight,
        fuzz_roughness: s.fuzz_roughness,
        opacity: s.opacity,
        thin_walled: s.thin_walled as u32,
        eta,
        program: NONE,
        flags: 0,
        ..Material::default()
    }
}

/// Material records: every snapshot material (its compiled program's constant block), then the built-in default
/// (`len - 2`), then the ground (`len - 1`). Program offsets are filled by `append_programs`.
pub fn build_materials(snap: &RenderSnapshot) -> Vec<Material> {
    let mut out: Vec<Material> = snap
        .materials
        .iter()
        .map(|m| {
            let s = m.program.base;
            let mut r = material_record(&s, fsh_materials::Bsdf::relative_ior(&s, 1.0));
            r.set_optics(&fsh_render_cpu::surface_optics(&m.params));
            crate::media::set_medium(&mut r, &m.params);
            r
        })
        .collect();
    let d = surface_inputs(&SurfaceParams::default(), None);
    out.push(material_record(&d, fsh_materials::Bsdf::relative_ior(&d, 1.0)));
    let g = &snap.ground;
    let ground = SurfaceInputs {
        base_color: Rgb::WHITE,
        base_metalness: 1.0,
        specular_color: Rgb::WHITE,
        specular_roughness: g.roughness.clamp(0.0, 1.0),
        ..SurfaceInputs::default()
    }
    .sanitized();
    out.push(material_record(&ground, 1.5));
    out
}

/// Appends the `encode_f32()` blob of every snapshot material whose program varies and runs on the GPU to `tables`,
/// pointing its record's `program` at it and setting `MAT_PROGRAM`; materials sharing one program share one blob.
/// Programs the GPU cannot run (`program_refusal`) keep their constant block; `Refusals::check` reports them.
pub fn append_programs(snap: &RenderSnapshot, materials: &mut [Material], tables: &mut Vec<f32>) {
    let mut done: Vec<(*const fsh_materials::Program, u32)> = Vec::new();
    for (rec, m) in materials.iter_mut().zip(&snap.materials) {
        rec.program = NONE;
        rec.flags &= !MAT_PROGRAM;
        if m.program.is_constant() || program_refusal(&m.program).is_some() {
            continue;
        }
        let key = Arc::as_ptr(&m.program);
        let at = match done.iter().find(|(k, _)| *k == key) {
            Some(&(_, at)) => at,
            None => {
                let at = tables.len() as u32;
                tables.extend(m.program.encode_f32());
                done.push((key, at));
                at
            }
        };
        rec.program = at;
        rec.flags |= MAT_PROGRAM;
    }
}

fn material_index(snap: &RenderSnapshot, inst: &fsh_scene::Instance) -> u32 {
    let n = snap.materials.len();
    if inst.material.index() < n {
        inst.material.index() as u32
    } else if snap.default_material.index() < n {
        snap.default_material.index() as u32
    } else {
        n as u32
    }
}

fn node_record(n: &GpuNode) -> BvhNode {
    BvhNode { min: n.min, data: n.data, max: n.max, info: n.meta }
}

/// Writes each mesh's first triangle slot into the upper 24 bits of its root node's `info` (unused below the top
/// level), so a hardware hit's primitive index maps back to a slot; returns false when a slot does not fit 24 bits.
fn mark_mesh_bases(nodes: &mut [BvhNode], bvh: &GpuBvh) -> bool {
    let mut ok = true;
    for m in &bvh.meshes {
        if m.node_count == 0 {
            continue;
        }
        if m.tri_base >= MESH_BASE_LIMIT {
            ok = false;
            continue;
        }
        if let Some(n) = nodes.get_mut(m.node_base as usize) {
            n.info = (n.info & COUNT_MASK) | (m.tri_base << MESH_BASE_SHIFT);
        }
    }
    ok
}

fn runs_program(snap: &RenderSnapshot, inst: &fsh_scene::Instance) -> bool {
    snap.materials.get(material_index(snap, inst) as usize).is_some_and(|m| !m.program.is_constant())
}

/// Per exported mesh (`bvh.meshes` order): true when some instance placing it wears a material that runs a program,
/// so its uv sets and tangents are worth packing.
pub fn mesh_attributes(snap: &RenderSnapshot, meshes: usize, geo: &[GpuInstanceGeometry], ids: &[u32]) -> Vec<bool> {
    let mut out = vec![false; meshes];
    for (g, &id) in geo.iter().zip(ids) {
        if let (Some(o), Some(src)) = (out.get_mut(g.mesh as usize), snap.instances.get(id as usize)) {
            *o |= runs_program(snap, src);
        }
    }
    out
}

/// Packs one mesh's vertex attribute slots; returns the instance flag bits that describe them (0: none packed). Uv
/// sets are packed as the mesh stores them (v pointing up, as the importers write them and the CPU reads them).
fn pack_vertices(m: &Mesh, attributes: bool, out: &mut Vec<Vertex>) -> u32 {
    let n = m.positions.len();
    let normals = m.has_normals() && m.normals.len() == n;
    let uv_sets = if attributes { m.uvs.iter().take(MAX_GPU_UV_SETS as usize).take_while(|s| s.len() == n).count() } else { 0 };
    let tangents = attributes && !m.tangents.is_empty() && m.tangents.len() == n;
    if !normals && uv_sets == 0 && !tangents {
        return 0;
    }
    out.reserve(n * vertex_stride(normals, uv_sets as u32, tangents) as usize);
    for i in 0..n {
        if normals {
            let v = m.normals[i];
            out.push(Vertex { v: [v.x, v.y, v.z, 0.0] });
        }
        for pair in (0..uv_sets).step_by(2) {
            let a = m.uvs[pair][i];
            let b = if pair + 1 < uv_sets { m.uvs[pair + 1][i] } else { fsh_core::Vec2::ZERO };
            out.push(Vertex { v: [a.x, a.y, b.x, b.y] });
        }
        if tangents {
            let t = m.tangents[i];
            out.push(Vertex { v: [t.x, t.y, t.z, t.w] });
        }
    }
    let mut flags = (uv_sets as u32) << INST_UV_SHIFT;
    if normals {
        flags |= INST_NORMALS;
    }
    if tangents {
        flags |= INST_TANGENTS;
    }
    flags
}

/// Instance records joining the exported geometry with materials, tints and vertex attribute offsets.
fn instance_records(snap: &RenderSnapshot, bvh: &GpuBvh, ids: &[u32], vertex_bases: &[u32], vertex_flags: &[u32]) -> Vec<Instance> {
    bvh.instances
        .iter()
        .zip(ids)
        .map(|(g, &id)| {
            let src = &snap.instances[id as usize];
            let mut flags = g.flags | vertex_flags[g.mesh as usize];
            if crate::transport::instance_moves(snap, id) {
                flags |= crate::layout::INST_MOVING;
            }
            let mut tint = [0.0; 3];
            if let Some(t) = src.tint {
                flags |= INST_TINT;
                tint = SurfaceInputs { base_color: t, ..SurfaceInputs::default() }.sanitized().base_color.to_array();
            }
            Instance {
                world: g.world,
                inv: g.inv,
                tint,
                material: material_index(snap, src),
                root: g.root,
                vertex_base: vertex_bases[g.mesh as usize],
                mask: g.mask,
                flags,
            }
        })
        .collect()
}

fn mesh_for<'a>(meshes: &'a [Option<(Arc<Mesh>, Arc<MeshBvh>)>], bvh: &Arc<MeshBvh>) -> Option<&'a Arc<Mesh>> {
    meshes.iter().flatten().find(|(_, b)| Arc::ptr_eq(b, bvh)).map(|(m, _)| m)
}

impl HostScene {
    /// Builds everything for a snapshot; mesh trees of `previous` are reused where the mesh `Arc` is unchanged.
    pub fn build(
        snap: &RenderSnapshot,
        image: Option<&EnvImage>,
        textures: Option<&TextureSet>,
        settings: &IntegratorSettings,
        previous: Option<&HostScene>,
    ) -> Result<Self> {
        let mut meshes: Vec<Option<(Arc<Mesh>, Arc<MeshBvh>)>> = vec![None; snap.meshes.len()];
        for inst in &snap.instances {
            let k = inst.mesh.index();
            if k >= snap.meshes.len() || meshes[k].is_some() {
                continue;
            }
            let mesh = snap.meshes[k].clone();
            let reuse = previous.and_then(|p| p.meshes.iter().flatten().find(|(m, _)| Arc::ptr_eq(m, &mesh)).map(|(_, b)| b.clone()));
            let bvh = match reuse {
                Some(b) => b,
                None => Arc::new(MeshBvh::build(&mesh.positions, &mesh.indices)?),
            };
            meshes[k] = Some((mesh, bvh));
        }
        let (accel, instance_ids) = Self::accel_scene(snap, &meshes)?;
        let bvh = accel.gpu_export(|b, prim| {
            let k = prim as usize * 3;
            match mesh_for(&meshes, b) {
                Some(m) if k + 2 < m.indices.len() => [m.indices[k], m.indices[k + 1], m.indices[k + 2]],
                _ => [0, 0, 0],
            }
        })?;
        let attributes = mesh_attributes(snap, bvh.meshes.len(), &bvh.instances, &instance_ids);
        let mut vertices = Vec::new();
        let mut vertex_bases = Vec::with_capacity(bvh.meshes.len());
        let mut vertex_flags = Vec::with_capacity(bvh.meshes.len());
        for (r, &want) in bvh.meshes.iter().zip(&attributes) {
            let start = vertices.len() as u32;
            let flags = mesh_for(&meshes, &r.bvh).map_or(0, |m| pack_vertices(m, want, &mut vertices));
            vertex_bases.push(if flags == 0 { NONE } else { start });
            vertex_flags.push(flags);
        }
        let mut nodes: Vec<BvhNode> = bvh.nodes.iter().map(node_record).collect();
        let mesh_bases = mark_mesh_bases(&mut nodes, &bvh);
        let triangles = bvh
            .triangles
            .iter()
            .map(|t| Triangle { c0: t.c0, i0: t.w0, c1: t.c1, i1: t.w1, c2: t.c2, i2: t.w2 })
            .collect();
        let instances = instance_records(snap, &bvh, &instance_ids, &vertex_bases, &vertex_flags);
        let materials = build_materials(snap);
        let (env, sun, tables, bsdf_offsets) = Self::environment(snap, image);
        let tables_fixed = tables.len();
        let mut s = Self {
            bvh,
            accel,
            meshes,
            instance_ids,
            nodes,
            mesh_bases,
            triangles,
            vertices,
            vertex_bases,
            vertex_flags,
            attributes,
            instances,
            materials,
            lights: LightTable::default(),
            sun,
            env,
            emissive: EmissiveTable::default(),
            emissive_lights: settings.emissive_lights,
            tables,
            tables_fixed,
            textures_start: tables_fixed,
            programs_start: tables_fixed,
            texture_dir: NONE,
            textures: textures.cloned(),
            bsdf_offsets,
            emissive_offset: NONE,
            ies: previous.map(|p| p.ies.clone()).unwrap_or_default(),
            lighting_offset: NONE,
            transport: crate::transport::TransportBlock::default(),
            geo: previous.map(|p| p.geo.clone()).unwrap_or_default(),
            fibres: previous.map(|p| p.fibres.clone()).unwrap_or_default(),
            fibre_depth: 0,
            sobol: sobol_table(),
            frame: Frame::default(),
        };
        s.material_tail(snap);
        s.relight(snap);
        s.frame = s.make_frame(snap, settings);
        Ok(s)
    }

    /// Rebuilds the emissive table and the light table from the current geometry and environment, and rewrites the
    /// emissive tail of `tables`.
    pub fn relight(&mut self, snap: &RenderSnapshot) {
        let (centre, radius) = LightTable::bounds_sphere(snap);
        self.emissive = EmissiveTable::build(snap, &self.accel, &self.bvh, centre, radius, self.emissive_lights);
        let group = (!self.emissive.is_empty()).then_some(self.emissive.importance);
        self.lights = LightTable::build(snap, &self.env, self.sun, group, &self.ies);
        self.tables.truncate(self.tables_fixed);
        self.emissive_offset = if self.emissive.is_empty() { NONE } else { self.emissive.append(&mut self.tables, &self.bvh) };
        let sources = lamp_sources(snap, self.lights.records.len());
        self.lighting_offset = crate::lighting::append(snap, &sources, &self.instance_ids, &self.ies, &mut self.tables);
        self.transport = crate::transport::append(snap, &self.instance_ids, &snap.camera.motion, &self.lights.records, &mut self.tables);
        self.geo.append(snap, &self.accel, &self.instance_ids, self.materials.len(), &mut self.tables);
        self.fibre_depth = self.fibres.append(snap, &self.accel, &self.bvh, &self.instance_ids, &mut self.tables);
    }

    /// Replaces the IES tables (`RenderLighting::ies` order) and rebuilds the light table and the lighting block.
    pub fn set_ies(&mut self, snap: &RenderSnapshot, tables: Vec<Arc<IesTable>>) {
        self.ies = tables;
        self.relight(snap);
    }

    fn accel_scene(snap: &RenderSnapshot, meshes: &[Option<(Arc<Mesh>, Arc<MeshBvh>)>]) -> Result<(Scene, Vec<u32>)> {
        let mut accel = Vec::with_capacity(snap.instances.len());
        let mut ids = Vec::with_capacity(snap.instances.len());
        for (idx, inst) in snap.instances.iter().enumerate() {
            let Some(Some((_, bvh))) = meshes.get(inst.mesh.index()) else { continue };
            let Ok(a) = AccelInstance::with_motion(bvh.clone(), inst.transform, &inst.motion, idx as u32, accel_mask(inst.rays)) else { continue };
            accel.push(a);
            ids.push(idx as u32);
        }
        Ok((Scene::new(accel)?, ids))
    }

    fn environment(snap: &RenderSnapshot, image: Option<&EnvImage>) -> (EnvTables, Option<LampSpec>, Vec<f32>, [u32; 4]) {
        let (env, sun) = build_environment(snap, image);
        let bsdf = BsdfTables::build();
        let mut tables = Vec::with_capacity(env.float_len() + bsdf.len());
        env.append(&mut tables);
        let offsets = bsdf.append_to(&mut tables);
        (env, sun, tables, offsets)
    }

    /// Light records, never empty (a zeroed record stands in when there is no lamp).
    pub fn light_records(&self) -> Vec<Light> {
        if self.lights.records.is_empty() {
            vec![Light::default()]
        } else {
            self.lights.records.clone()
        }
    }

    /// Redoes instance records and the top level after transforms, masks, tints or material choices changed; returns
    /// false when the change needs a full geometry rebuild (meshes or the set of placed instances changed).
    pub fn update_instances(&mut self, snap: &RenderSnapshot) -> Result<bool> {
        let (accel, ids) = Self::accel_scene(snap, &self.meshes)?;
        if ids != self.instance_ids || accel.top_node_count() > self.bvh.top_capacity as usize {
            return Ok(false);
        }
        let Ok((top, geo)) = accel.gpu_export_top(&self.bvh.meshes) else { return Ok(false) };
        if mesh_attributes(snap, self.bvh.meshes.len(), &geo, &ids) != self.attributes {
            return Ok(false);
        }
        for (i, n) in top.iter().enumerate() {
            self.nodes[i] = node_record(n);
        }
        for n in self.nodes.iter_mut().take(self.bvh.top_capacity as usize).skip(top.len()) {
            *n = BvhNode::default();
        }
        self.bvh.top_count = top.len() as u32;
        self.bvh.nodes[..top.len()].copy_from_slice(&top);
        self.bvh.instances = geo;
        self.instances = instance_records(snap, &self.bvh, &ids, &self.vertex_bases, &self.vertex_flags);
        self.accel = accel;
        Ok(true)
    }

    /// True when the snapshot wants the same meshes' uv sets and tangents packed as this scene has (a material that
    /// starts or stops running a program can change that, and then the vertex slots must be rebuilt).
    pub fn attributes_match(&self, snap: &RenderSnapshot) -> bool {
        mesh_attributes(snap, self.bvh.meshes.len(), &self.bvh.instances, &self.instance_ids) == self.attributes
    }

    /// Rewrites everything after the environment and BSDF tables up to the emissive block: the texture block, then
    /// the program blobs (material records get their program offsets).
    fn material_tail(&mut self, snap: &RenderSnapshot) {
        self.tables.truncate(self.textures_start);
        self.texture_dir = texpack::append(self.textures.as_ref(), &mut self.tables);
        self.programs_start = self.tables.len();
        self.programs(snap);
    }

    fn programs(&mut self, snap: &RenderSnapshot) {
        self.tables.truncate(self.programs_start);
        append_programs(snap, &mut self.materials, &mut self.tables);
        self.tables_fixed = self.tables.len();
    }

    /// Redoes material records and program blobs (the caller relights: emission may have changed, and writes
    /// `tables` from `programs_start`).
    pub fn update_materials(&mut self, snap: &RenderSnapshot) {
        self.materials = build_materials(snap);
        self.programs(snap);
    }

    /// Replaces the texture pixels: rewrites the texture block, the program blobs and the emissive block (the caller
    /// writes `tables` from `textures_start` and the material records, whose program offsets moved).
    pub fn set_textures(&mut self, snap: &RenderSnapshot, textures: Option<TextureSet>) {
        self.textures = textures;
        self.material_tail(snap);
        self.relight(snap);
    }

    /// Floats `tables` would need with `textures` in place of the current pixels.
    pub fn tables_len_with(&self, textures: Option<&TextureSet>) -> usize {
        let block = self.programs_start - self.textures_start;
        self.tables.len() - block + texpack::block_len(textures)
    }

    /// Redoes the environment tables, everything after them (textures, programs: material records get new program
    /// offsets), the emissive table and the light table.
    pub fn update_lighting(&mut self, snap: &RenderSnapshot, image: Option<&EnvImage>) {
        let (env, sun, tables, bsdf_offsets) = Self::environment(snap, image);
        self.env = env;
        self.sun = sun;
        self.bsdf_offsets = bsdf_offsets;
        self.textures_start = tables.len();
        self.tables = tables;
        self.material_tail(snap);
        self.relight(snap);
    }

    /// Redoes the emissive and light tables (lights, bounds, instances or materials changed; environment unchanged).
    pub fn update_lights(&mut self, snap: &RenderSnapshot) {
        self.relight(snap);
    }

    /// Turns emissive light sampling on or off; returns true when the tables changed.
    pub fn set_emissive_lights(&mut self, snap: &RenderSnapshot, on: bool) -> bool {
        if self.emissive_lights == on {
            return false;
        }
        self.emissive_lights = on;
        self.relight(snap);
        true
    }

    /// The frame uniform for this scene.
    pub fn make_frame(&self, snap: &RenderSnapshot, settings: &IntegratorSettings) -> Frame {
        let mut f = Frame::default();
        set_camera(&mut f, &snap.camera, snap.render.width, snap.render.height);
        set_settings(&mut f, settings);
        f.width = snap.render.width;
        f.height = snap.render.height;
        self.scene_fields(&mut f, snap);
        f
    }

    /// Writes every frame field that comes from the scene (background, ground, environment, lights, counts, table
    /// offsets), leaving camera, film size and settings as they are.
    pub fn scene_fields(&self, f: &mut Frame, snap: &RenderSnapshot) {
        f.background = match snap.environment.background {
            BackgroundMode::Environment => BG_ENVIRONMENT,
            BackgroundMode::Colour => BG_COLOUR,
            BackgroundMode::Transparent => BG_TRANSPARENT,
        };
        f.background_colour = snap.environment.background_colour.to_array();
        let g = &snap.ground;
        f.ground_on = g.shadow_catcher as u32;
        f.ground_height = g.height;
        f.ground_reflection = g.reflection.clamp(0.0, 1.0);
        f.ground_material = self.materials.len() as u32 - 1;
        let e = &self.env;
        f.env_w = e.w as u32;
        f.env_h = e.h as u32;
        f.env_total = e.total;
        f.env_scale = e.scale;
        f.env_cos_r = e.cos_r;
        f.env_sin_r = e.sin_r;
        f.env_black = e.is_black() as u32;
        let pixels = 0u32;
        let func = pixels + 3 * e.pixels.len() as u32;
        let cond = func + e.func.len() as u32;
        f.env_pixels = pixels;
        f.env_func = func;
        f.env_cond = cond;
        f.env_marg = cond + e.cond.len() as u32;
        f.emissive = self.emissive_offset;
        f.light_count = self.lights.records.len() as u32;
        f.env_prob = self.lights.env_prob;
        f.lamp_total = self.lights.lamp_total;
        f.instance_count = self.instances.len() as u32;
        f.material_count = self.materials.len() as u32;
        f.top_count = self.bvh.top_count;
        f.node_count = self.nodes.len() as u32;
        f.triangle_count = self.triangles.len() as u32;
        f.stack_bound = self.bvh.stack_bound;
        f.textures = self.texture_dir;
        f.lighting = self.lighting_offset;
        f.transport = self.transport.offset;
        f.geometry = self.geo.offset;
        f.fibres = self.fibres.offset;
        BsdfTables::set_frame(self.bsdf_offsets, f);
    }
}

/// Writes the camera fields exactly as fsh-render-cpu's camera model derives them.
pub fn set_camera(f: &mut Frame, cam: &RenderCamera, width: u32, height: u32) {
    set_camera_film(f, cam, width, height, width.max(1) as f32 / height.max(1) as f32);
}

/// Writes the camera fields for a film of `width` x `height` pixels framing the picture aspect `aspect` (the output's,
/// when the film is scaled), as fsh-render-cpu's `CameraModel::with_aspect` does.
pub fn set_camera_film(f: &mut Frame, cam: &RenderCamera, width: u32, height: u32, aspect: f32) {
    let focal = cam.focal_length.max(1.0e-5);
    let tan_x = (cam.sensor_width.max(1.0e-5) / (2.0 * focal)).min(1.0e4);
    let half_h = cam.ortho_height.max(1.0e-6) * 0.5;
    f.cam_position = cam.position.to_array();
    f.cam_projection = match cam.projection {
        Projection::Perspective => PROJ_PERSPECTIVE,
        Projection::Orthographic => PROJ_ORTHOGRAPHIC,
        Projection::ShiftedPerspective => PROJ_SHIFTED,
        Projection::Fisheye => match cam.fisheye_mapping {
            FisheyeMapping::Equidistant => PROJ_FISHEYE_EQUIDISTANT,
            FisheyeMapping::Equisolid => PROJ_FISHEYE_EQUISOLID,
        },
        Projection::Equirectangular => PROJ_EQUIRECTANGULAR,
        Projection::Cylindrical => PROJ_CYLINDRICAL,
    };
    f.cam_shift_x = cam.shift_x;
    f.cam_shift_y = cam.shift_y;
    f.cam_aspect = aspect;
    f.cam_fish_fov = cam.fisheye_fov;
    f.cam_fish_edge = match cam.fisheye_crop {
        FisheyeCrop::Circular => 1.0,
        FisheyeCrop::FullFrame => (aspect * aspect + 1.0).sqrt(),
    };
    f.cam_blades = cam.aperture_blades;
    f.cam_blade_rot = cam.aperture_rotation;
    f.cam_squeeze = cam.anamorphic_squeeze;
    f.cam_right = cam.right.to_array();
    f.cam_up = cam.up.to_array();
    f.cam_forward = cam.forward.to_array();
    f.cam_tan_x = tan_x;
    f.cam_tan_y = tan_x / aspect;
    f.cam_aperture = cam.aperture_radius;
    f.cam_focus = cam.focus_distance.max(1.0e-4);
    f.cam_half_w = half_h * aspect;
    f.cam_half_h = half_h;
    f.film_w = width.max(1) as f32;
    f.film_h = height.max(1) as f32;
}

/// Writes the integrator settings.
pub fn set_settings(f: &mut Frame, s: &IntegratorSettings) {
    f.seed = s.seed;
    f.max_bounces = s.max_bounces;
    f.max_transmission = s.max_transmission_bounces;
    f.roulette_start = s.roulette_start;
    f.indirect_clamp = s.indirect_clamp;
    f.roughness_floor = s.roughness_floor;
    f.walk_steps = s.max_subsurface_steps;
    let (kind, param) = match s.pixel_filter {
        PixelFilter::Box => (FILTER_BOX, 0.0),
        PixelFilter::Tent { radius } => (FILTER_TENT, radius),
        PixelFilter::Gaussian { sigma } => (FILTER_GAUSSIAN, sigma),
    };
    f.filter_kind = kind;
    f.filter_param = param;
}
