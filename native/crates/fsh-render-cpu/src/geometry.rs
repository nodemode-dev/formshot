use std::sync::Arc;

use fsh_accel::{Hit, Instance, MeshBvh, Scene};
use fsh_core::{orthonormal_basis, MotionPath, Rgb, Transform, Vec2, Vec3};
use fsh_materials::{Bsdf, HitContext, Optics, Program, SurfaceInputs, TextureSet, MAX_UV_SETS};
use fsh_scene::{Mesh, RayVisibility, RenderSnapshot, SurfaceParams, SCENE_UNITS_PER_NIT};
use rayon::prelude::*;

use crate::cutaway::{is_cap, CutScene};
use crate::error::Result;

pub(crate) const M_CAMERA: u32 = 1;
pub(crate) const M_SHADOW: u32 = 2;
pub(crate) const M_DIFFUSE: u32 = 4;
pub(crate) const M_GLOSSY: u32 = 8;
pub(crate) const M_TRANSMISSION: u32 = 16;

fn accel_mask(rays: u8) -> u32 {
    let mut m = 0;
    if rays & RayVisibility::CAMERA != 0 {
        m |= M_CAMERA;
    }
    if rays & RayVisibility::SHADOW != 0 {
        m |= M_SHADOW;
    }
    if rays & RayVisibility::DIFFUSE != 0 {
        m |= M_DIFFUSE;
    }
    if rays & RayVisibility::GLOSSY != 0 {
        m |= M_GLOSSY;
    }
    if rays & RayVisibility::TRANSMISSION != 0 {
        m |= M_TRANSMISSION;
    }
    m
}

/// Converts document surface parameters to evaluated BSDF inputs (emission in scene units).
pub fn surface_inputs(p: &SurfaceParams, tint: Option<fsh_core::Rgb>) -> SurfaceInputs {
    SurfaceInputs {
        base_weight: p.base_weight,
        base_color: tint.unwrap_or(p.base_color),
        base_metalness: p.base_metalness,
        base_diffuse_roughness: p.base_diffuse_roughness,
        specular_weight: p.specular_weight,
        specular_color: p.specular_color,
        specular_roughness: p.specular_roughness,
        specular_ior: p.specular_ior,
        specular_anisotropy: p.specular_roughness_anisotropy,
        transmission_weight: p.transmission_weight,
        transmission_color: p.transmission_color,
        coat_weight: p.coat_weight,
        coat_color: p.coat_color,
        coat_roughness: p.coat_roughness,
        coat_ior: p.coat_ior,
        fuzz_weight: p.fuzz_weight,
        fuzz_color: p.fuzz_color,
        fuzz_roughness: p.fuzz_roughness,
        subsurface_weight: p.subsurface_weight,
        subsurface_color: p.subsurface_color,
        subsurface_radius_scale: p.subsurface_radius_scale,
        emission: p.emission_color * (p.emission_luminance * SCENE_UNITS_PER_NIT),
        opacity: p.geometry_opacity,
        thin_walled: p.geometry_thin_walled,
    }
    .sanitized()
}

/// Constant inputs of an instance: its material program's `base` block (sanitised parameters, emission in scene
/// units), then the part tint replacing `base_color` and sanitised again, as the GPU builds them.
fn instance_inputs(snap: &RenderSnapshot, idx: usize) -> SurfaceInputs {
    let Some(inst) = snap.instances.get(idx) else { return SurfaceInputs::default().sanitized() };
    let material = snap.materials.get(inst.material.index()).or_else(|| snap.materials.get(snap.default_material.index()));
    let Some(m) = material else { return surface_inputs(&SurfaceParams::default(), inst.tint) };
    let mut inputs = m.program.base;
    if let Some(t) = inst.tint {
        inputs.base_color = t;
        inputs = inputs.sanitized();
    }
    inputs
}

fn instance_program(snap: &RenderSnapshot, idx: usize) -> Option<Arc<Program>> {
    let inst = snap.instances.get(idx)?;
    let m = snap.materials.get(inst.material.index()).or_else(|| snap.materials.get(snap.default_material.index()))?;
    let coloured = snap.meshes.get(inst.mesh.index()).is_some_and(|mesh| vertex_coloured(mesh));
    (coloured || !m.program.is_constant()).then(|| Arc::clone(&m.program))
}

fn vertex_coloured(mesh: &Mesh) -> bool {
    !mesh.colours.is_empty() && mesh.colours.len() == mesh.positions.len() && !mesh.is_strands()
}

/// The vertex colour at a hit (linear sRGB, interpolated), when the mesh carries one per vertex.
fn vertex_colour(mesh: &Mesh, prim: u32, w: [f32; 3]) -> Option<[f32; 3]> {
    if !vertex_coloured(mesh) {
        return None;
    }
    let base = prim as usize * 3;
    let c = [mesh.indices.get(base)?, mesh.indices.get(base + 1)?, mesh.indices.get(base + 2)?].map(|&i| mesh.colours.get(i as usize).copied());
    let [a, b, d] = [c[0]?, c[1]?, c[2]?];
    let v = lerp3([a, b, d], w);
    let out = [v.x, v.y, v.z];
    out.iter().all(|x| x.is_finite()).then(|| out.map(|x| x.max(0.0)))
}

fn lerp3<T: Copy + std::ops::Mul<f32, Output = T> + std::ops::Add<Output = T>>(c: [T; 3], w: [f32; 3]) -> T {
    c[0] * w[0] + c[1] * w[1] + c[2] * w[2]
}

fn unit(v: Vec3) -> Option<Vec3> {
    v.try_normalize().filter(|n| n.is_finite())
}

/// dP/du and dP/dv of a triangle from its corners and uvs; `None` when the uv mapping is degenerate.
fn uv_derivatives(p: [Vec3; 3], uv: [Vec2; 3]) -> Option<(Vec3, Vec3)> {
    let (dp1, dp2) = (p[1] - p[0], p[2] - p[0]);
    let (d1, d2) = (uv[1] - uv[0], uv[2] - uv[0]);
    let det = d1.x * d2.y - d1.y * d2.x;
    if !det.is_finite() || det.abs() < 1.0e-12 {
        return None;
    }
    let inv = 1.0 / det;
    let dpdu = (dp1 * d2.y - dp2 * d1.y) * inv;
    let dpdv = (dp2 * d1.x - dp1 * d2.x) * inv;
    (dpdu.is_finite() && dpdv.is_finite()).then_some((dpdu, dpdv))
}

#[derive(Clone)]
pub(crate) struct CachedMesh {
    key: usize,
    pub mesh: Arc<Mesh>,
    bvh: Arc<MeshBvh>,
}

/// Thin film and dispersion of document surface parameters.
pub fn surface_optics(p: &SurfaceParams) -> Optics {
    Optics::new(
        p.thin_film_weight,
        p.thin_film_thickness,
        p.thin_film_ior,
        p.transmission_dispersion_scale,
        p.transmission_dispersion_abbe_number,
    )
}

fn instance_optics(snap: &RenderSnapshot, idx: usize) -> Optics {
    let Some(inst) = snap.instances.get(idx) else { return Optics::NONE };
    snap.materials
        .get(inst.material.index())
        .or_else(|| snap.materials.get(snap.default_material.index()))
        .map_or(Optics::NONE, |m| surface_optics(&m.params))
}

pub(crate) struct InstanceData {
    pub mesh: usize,
    pub inputs: SurfaceInputs,
    pub optics: Optics,
    pub eta: f32,
    pub transform: Transform,
    pub rays: u8,
    pub program: Option<Arc<Program>>,
    pub tint: Option<Rgb>,
    pub medium: crate::media::Medium,
    pub edges: crate::edges::EdgeRounding,
    pub motion: Option<MotionPath>,
}

/// Inputs of one shading point from a material program.
pub(crate) struct Shading {
    pub inputs: SurfaceInputs,
    pub ns: Vec3,
    pub eta: f32,
}

pub(crate) struct Geometry {
    pub scene: CutScene,
    pub meshes: Vec<CachedMesh>,
    pub instances: Vec<InstanceData>,
    pub moving: bool,
}

pub(crate) struct SurfacePoint {
    pub p: Vec3,
    pub ng: Vec3,
    pub ns: Vec3,
}

impl Geometry {
    pub(crate) fn build(snap: &RenderSnapshot, previous: Option<&Geometry>, parallel: bool) -> Result<Self> {
        let jobs: Vec<(usize, Option<Arc<MeshBvh>>)> = snap
            .meshes
            .iter()
            .enumerate()
            .map(|(i, m)| {
                let key = Arc::as_ptr(m) as usize;
                let reuse = previous.and_then(|g| g.meshes.iter().find(|c| c.key == key && Arc::ptr_eq(&c.mesh, m)).map(|c| c.bvh.clone()));
                (i, reuse)
            })
            .collect();
        let one = |(i, reuse): (usize, Option<Arc<MeshBvh>>)| -> Result<CachedMesh> {
            let mesh = snap.meshes[i].clone();
            let bvh = match reuse {
                Some(b) => b,
                None => Arc::new(MeshBvh::build(&mesh.positions, &mesh.indices)?),
            };
            Ok(CachedMesh { key: Arc::as_ptr(&mesh) as usize, mesh, bvh })
        };
        let built: Vec<Result<CachedMesh>> =
            if parallel { jobs.into_par_iter().map(one).collect() } else { jobs.into_iter().map(one).collect() };
        let mut meshes = Vec::with_capacity(built.len());
        for b in built {
            meshes.push(b?);
        }
        let mut accel = Vec::with_capacity(snap.instances.len());
        let mut instances = Vec::with_capacity(snap.instances.len());
        for (idx, inst) in snap.instances.iter().enumerate() {
            let mi = inst.mesh.index();
            let inputs = instance_inputs(snap, idx);
            instances.push(InstanceData {
                mesh: mi,
                inputs,
                optics: instance_optics(snap, idx),
                eta: Bsdf::relative_ior(&inputs, 1.0),
                transform: inst.transform,
                rays: inst.rays,
                program: instance_program(snap, idx),
                tint: inst.tint,
                medium: crate::media::instance_medium(snap, idx),
                edges: crate::edges::EdgeRounding::instance(snap, idx),
                motion: MotionPath::new(&inst.motion),
            });
            let Some(cm) = meshes.get(mi) else { continue };
            let Ok(a) = Instance::with_motion(cm.bvh.clone(), inst.transform, &inst.motion, idx as u32, accel_mask(inst.rays)) else { continue };
            accel.push(a);
        }
        let fibred = crate::fibres::FibredScene::build(snap, Scene::new(accel)?)?;
        let scene = CutScene::new(fibred, snap, &meshes, previous.map(|g| &g.scene));
        let moving = instances.iter().any(|i| i.motion.is_some());
        Ok(Self { scene, meshes, instances, moving })
    }

    /// True when `snap` has the same meshes and instance layout, so only materials may differ. Never for a scene
    /// with moving parts: a material edit there resets the whole film, because a moving part's streak reaches
    /// beyond the pixels its first hit at the shutter's middle covers.
    pub(crate) fn same_layout(&self, snap: &RenderSnapshot) -> bool {
        !self.moving
            && snap.fibres.is_empty()
            && !self.scene.has_fibres()
            && self.meshes.len() == snap.meshes.len()
            && self.meshes.iter().zip(&snap.meshes).all(|(c, m)| Arc::ptr_eq(&c.mesh, m))
            && self.instances.len() == snap.instances.len()
            && self
                .instances
                .iter()
                .zip(&snap.instances)
                .all(|(a, b)| a.mesh == b.mesh.index() && a.transform == b.transform && a.rays == b.rays && a.motion_keys() == &b.motion[..])
            && self.scene.same_cuts(snap)
    }

    /// Re-reads every instance's material from `snap` (same layout), keeping the acceleration structures.
    pub(crate) fn refresh_materials(&mut self, snap: &RenderSnapshot) {
        for (idx, inst) in self.instances.iter_mut().enumerate() {
            inst.inputs = instance_inputs(snap, idx);
            inst.optics = instance_optics(snap, idx);
            inst.eta = Bsdf::relative_ior(&inst.inputs, 1.0);
            inst.program = instance_program(snap, idx);
            inst.tint = snap.instances.get(idx).and_then(|i| i.tint);
            inst.medium = crate::media::instance_medium(snap, idx);
            inst.edges = crate::edges::EdgeRounding::instance(snap, idx);
        }
    }

    /// Everything a material program reads at barycentrics (b1, b2) of (snapshot instance, triangle): world `p`,
    /// `ng` and `ns` as the hit found them, object position and normal, the mesh's uv sets as stored (v up),
    /// dP/du and dP/dv of uv set 0 (an orthonormal frame around the normal without uvs), the mesh tangent made
    /// orthogonal to `ns`, and the footprint width.
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn hit_context(&self, instance: u32, prim: u32, b1: f32, b2: f32, p: Vec3, ng: Vec3, ns: Vec3, footprint: f32, time: Option<f32>) -> Option<HitContext> {
        if is_cap(prim) {
            return self.cap_context(instance, p, ng, ns, footprint);
        }
        let inst = self.instances.get(instance as usize)?;
        let xf = inst.placed(time);
        let mesh = &self.meshes.get(inst.mesh)?.mesh;
        let base = prim as usize * 3;
        let idx = [*mesh.indices.get(base)? as usize, *mesh.indices.get(base + 1)? as usize, *mesh.indices.get(base + 2)? as usize];
        let w = [1.0 - b1 - b2, b1, b2];
        let pos = [*mesh.positions.get(idx[0])?, *mesh.positions.get(idx[1])?, *mesh.positions.get(idx[2])?];
        let p_object = lerp3(pos, w);
        let n_geo = unit((pos[1] - pos[0]).cross(pos[2] - pos[0])).unwrap_or(Vec3::Z);
        let n_object = if mesh.has_normals() {
            idx.iter().map(|&i| mesh.normals.get(i).copied()).collect::<Option<Vec<Vec3>>>().and_then(|n| unit(lerp3([n[0], n[1], n[2]], w)))
        } else {
            None
        }
        .unwrap_or(n_geo);
        let mut ctx = HitContext { p, p_object, ng, ns, n_object, footprint, ..HitContext::default() };
        let mut derivs = None;
        for (k, set) in mesh.uvs.iter().take(MAX_UV_SETS).enumerate() {
            if set.len() != mesh.positions.len() {
                break;
            }
            let c = idx.map(|i| set[i]);
            ctx.uv[k] = lerp3(c, w);
            ctx.uv_count = k as u32 + 1;
            if k == 0 {
                derivs = uv_derivatives(pos, c);
            }
        }
        match derivs {
            Some((du, dv)) => {
                ctx.dpdu_object = du;
                ctx.dpdv_object = dv;
                ctx.dpdu = xf.vector(du);
                ctx.dpdv = xf.vector(dv);
            }
            None => {
                (ctx.dpdu, ctx.dpdv) = orthonormal_basis(ns);
                (ctx.dpdu_object, ctx.dpdv_object) = orthonormal_basis(n_object);
            }
        }
        if mesh.tangents.len() == mesh.positions.len() {
            let t = lerp3(idx.map(|i| mesh.tangents[i]), w);
            let tw = xf.vector(Vec3::new(t.x, t.y, t.z));
            if let Some(tu) = unit(tw - ns * ns.dot(tw)) {
                let flip = if xf.swaps_handedness() { -1.0 } else { 1.0 };
                ctx.tangent = tu;
                ctx.tangent_sign = if t.w < 0.0 { -flip } else { flip };
            }
        }
        Some(ctx)
    }

    /// Runs the material program of a non-constant instance at a surface point (then the part tint); `None` for
    /// constant materials, which keep `InstanceData::inputs`.
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn shade(
        &self,
        instance: u32,
        prim: u32,
        b1: f32,
        b2: f32,
        p: Vec3,
        ng: Vec3,
        ns: Vec3,
        footprint: f32,
        textures: &TextureSet,
    ) -> Option<Shading> {
        self.shade_at(instance, prim, b1, b2, p, ng, ns, footprint, textures, None)
    }

    /// `shade` for a hit at shutter time `time` (`None`: the still transform, as lights see a moving part).
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn shade_at(
        &self,
        instance: u32,
        prim: u32,
        b1: f32,
        b2: f32,
        p: Vec3,
        ng: Vec3,
        ns: Vec3,
        footprint: f32,
        textures: &TextureSet,
        time: Option<f32>,
    ) -> Option<Shading> {
        let program = self.instances.get(instance as usize)?.program.as_ref()?;
        let ctx = self.hit_context(instance, prim, b1, b2, p, ng, ns, footprint, time)?;
        let s = program.evaluate(&ctx, textures);
        let mut inputs = s.inputs;
        let inst = &self.instances[instance as usize];
        if let Some(c) = (!is_cap(prim)).then(|| self.meshes.get(inst.mesh)).flatten().and_then(|m| vertex_colour(&m.mesh, prim, [1.0 - b1 - b2, b1, b2])) {
            let b = inputs.base_color.to_linear_srgb();
            inputs.base_color = Rgb::from_linear_srgb([b[0] * c[0], b[1] * c[1], b[2] * c[2]]);
            inputs = inputs.sanitized();
        }
        if let Some(t) = inst.tint {
            inputs.base_color = t;
            inputs = inputs.sanitized();
        }
        Some(Shading { eta: Bsdf::relative_ior(&inputs, 1.0), inputs, ns: s.normal })
    }

    /// The surface a ray at shutter time `time` hit (moving parts are placed at that time; a cap is where the ray
    /// crossed the cutaway; fibres keep their still placement).
    pub(crate) fn surface(&self, hit: &Hit, time: f32) -> Option<SurfacePoint> {
        if let Some(cap) = self.cap_surface(hit) {
            return Some(cap);
        }
        if fsh_accel::FibreScene::is_fibre(hit) {
            return self.scene.surface(hit);
        }
        let corners = self.scene.hit_corners_at(hit, time)?;
        let p = hit.point_from_corners(&corners);
        let ng = hit.ng;
        self.instances.get(hit.instance_id as usize)?;
        let ns = self.shading_normal_at(hit.instance_id, hit.prim, hit.u, hit.v, Some(time)).unwrap_or(ng);
        Some(SurfacePoint { p, ng, ns })
    }

    /// Interpolated world shading normal of (snapshot instance, triangle) at barycentrics of corners 1 and 2.
    pub(crate) fn shading_normal(&self, instance: u32, prim: u32, b1: f32, b2: f32) -> Option<Vec3> {
        self.shading_normal_at(instance, prim, b1, b2, None)
    }

    /// `shading_normal` at shutter time `time` (`None`: the still transform).
    pub(crate) fn shading_normal_at(&self, instance: u32, prim: u32, b1: f32, b2: f32, time: Option<f32>) -> Option<Vec3> {
        let inst = self.instances.get(instance as usize)?;
        let mesh = &self.meshes.get(inst.mesh)?.mesh;
        if !mesh.has_normals() {
            return None;
        }
        let base = prim as usize * 3;
        let (a, b, c) = (*mesh.indices.get(base)?, *mesh.indices.get(base + 1)?, *mesh.indices.get(base + 2)?);
        let (na, nb, nc) = (*mesh.normals.get(a as usize)?, *mesh.normals.get(b as usize)?, *mesh.normals.get(c as usize)?);
        let n = inst.placed(time).normal(na * (1.0 - b1 - b2) + nb * b1 + nc * b2).try_normalize()?;
        n.is_finite().then_some(n)
    }
}
