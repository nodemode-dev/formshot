use std::sync::Arc;

use fsh_accel::{Hit, Instance, MeshBvh, Scene};
use fsh_core::{Transform, Vec3};
use fsh_materials::{Bsdf, SurfaceInputs};
use fsh_scene::{Mesh, RayVisibility, RenderSnapshot, SurfaceParams, SCENE_UNITS_PER_NIT};
use rayon::prelude::*;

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
        emission: p.emission_color * (p.emission_luminance * SCENE_UNITS_PER_NIT),
        opacity: p.geometry_opacity,
        thin_walled: p.geometry_thin_walled,
    }
    .sanitized()
}

fn instance_inputs(snap: &RenderSnapshot, idx: usize) -> SurfaceInputs {
    let Some(inst) = snap.instances.get(idx) else { return SurfaceInputs::default().sanitized() };
    let params = snap
        .materials
        .get(inst.material.index())
        .or_else(|| snap.materials.get(snap.default_material.index()))
        .map(|m| m.params)
        .unwrap_or_default();
    surface_inputs(&params, inst.tint)
}

#[derive(Clone)]
pub(crate) struct CachedMesh {
    key: usize,
    pub mesh: Arc<Mesh>,
    bvh: Arc<MeshBvh>,
}

pub(crate) struct InstanceData {
    pub mesh: usize,
    pub inputs: SurfaceInputs,
    pub eta: f32,
    pub transform: Transform,
    pub rays: u8,
}

pub(crate) struct Geometry {
    pub scene: Scene,
    pub meshes: Vec<CachedMesh>,
    pub instances: Vec<InstanceData>,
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
                eta: Bsdf::relative_ior(&inputs, 1.0),
                transform: inst.transform,
                rays: inst.rays,
            });
            let Some(cm) = meshes.get(mi) else { continue };
            let Ok(a) = Instance::new(cm.bvh.clone(), inst.transform, idx as u32, accel_mask(inst.rays)) else { continue };
            accel.push(a);
        }
        let scene = Scene::new(accel)?;
        Ok(Self { scene, meshes, instances })
    }

    /// True when `snap` has the same meshes and instance layout, so only materials may differ.
    pub(crate) fn same_layout(&self, snap: &RenderSnapshot) -> bool {
        self.meshes.len() == snap.meshes.len()
            && self.meshes.iter().zip(&snap.meshes).all(|(c, m)| Arc::ptr_eq(&c.mesh, m))
            && self.instances.len() == snap.instances.len()
            && self
                .instances
                .iter()
                .zip(&snap.instances)
                .all(|(a, b)| a.mesh == b.mesh.index() && a.transform == b.transform && a.rays == b.rays)
    }

    /// Re-reads every instance's material from `snap` (same layout), keeping the acceleration structures.
    pub(crate) fn refresh_materials(&mut self, snap: &RenderSnapshot) {
        for (idx, inst) in self.instances.iter_mut().enumerate() {
            inst.inputs = instance_inputs(snap, idx);
            inst.eta = Bsdf::relative_ior(&inst.inputs, 1.0);
        }
    }

    pub(crate) fn surface(&self, hit: &Hit) -> Option<SurfacePoint> {
        let corners = self.scene.hit_corners(hit)?;
        let p = hit.point_from_corners(&corners);
        let ng = hit.ng;
        self.instances.get(hit.instance_id as usize)?;
        let ns = self.shading_normal(hit.instance_id, hit.prim, hit.u, hit.v).unwrap_or(ng);
        Some(SurfacePoint { p, ng, ns })
    }

    /// Interpolated world shading normal of (snapshot instance, triangle) at barycentrics of corners 1 and 2.
    pub(crate) fn shading_normal(&self, instance: u32, prim: u32, b1: f32, b2: f32) -> Option<Vec3> {
        let inst = self.instances.get(instance as usize)?;
        let mesh = &self.meshes.get(inst.mesh)?.mesh;
        if !mesh.has_normals() {
            return None;
        }
        let base = prim as usize * 3;
        let (a, b, c) = (*mesh.indices.get(base)?, *mesh.indices.get(base + 1)?, *mesh.indices.get(base + 2)?);
        let (na, nb, nc) = (*mesh.normals.get(a as usize)?, *mesh.normals.get(b as usize)?, *mesh.normals.get(c as usize)?);
        let n = inst.transform.normal(na * (1.0 - b1 - b2) + nb * b1 + nc * b2).try_normalize()?;
        n.is_finite().then_some(n)
    }
}
