use std::ops::Deref;
use std::sync::{Arc, Mutex, OnceLock, Weak};

use fsh_accel::{CurveBvh, FibreLayer, FibreScene, Hit, Scene};
use fsh_core::{Rgb, Vec3};
use fsh_materials::{FibreBsdf, FibreInputs, SurfaceInputs};
use fsh_scene::fibres::FibreCurves;
use fsh_scene::RenderSnapshot;

use crate::error::Result;
use crate::geometry::SurfacePoint;

/// How the fibres of one instance scatter.
#[derive(Clone, Copy, Debug)]
pub(crate) struct FibreLook {
    own: Option<Rgb>,
    roughness: f32,
    radial_roughness: f32,
}

struct Layer {
    instance_id: u32,
    curves: Arc<FibreCurves>,
    look: FibreLook,
}

/// What a fibre hit needs for shading: the fibre's frame and look, and an authored strand's colour there.
#[derive(Clone, Copy, Debug)]
pub(crate) struct FibreShading {
    tangent: Vec3,
    normal: Vec3,
    look: FibreLook,
    strand: Option<Rgb>,
}

impl FibreShading {
    /// The fibre BSDF; the colour is the material's own fibre colour when it gives one, else an authored strand's
    /// colour at the hit, else the material's base colour at the root (program and part tint applied).
    pub(crate) fn bsdf(&self, inputs: &SurfaceInputs) -> FibreBsdf {
        let colour = self.look.own.or(self.strand).unwrap_or(inputs.base_color);
        let fi = FibreInputs { colour, roughness: self.look.roughness, radial_roughness: self.look.radial_roughness };
        FibreBsdf::new(&fi, self.tangent, self.normal)
    }
}

/// The CPU tracer's scene: instances and their fibres, with each fibre's root and look.
pub(crate) struct FibredScene {
    accel: FibreScene,
    layers: Vec<Layer>,
}

impl Deref for FibredScene {
    type Target = FibreScene;
    fn deref(&self) -> &FibreScene {
        &self.accel
    }
}

type BvhCache = Mutex<Vec<(Weak<FibreCurves>, Arc<CurveBvh>)>>;

fn bvh_cache() -> &'static BvhCache {
    static CACHE: OnceLock<BvhCache> = OnceLock::new();
    CACHE.get_or_init(|| Mutex::new(Vec::new()))
}

fn curve_bvh(curves: &Arc<FibreCurves>) -> Result<Arc<CurveBvh>> {
    if let Ok(mut c) = bvh_cache().lock() {
        c.retain(|(w, _)| w.strong_count() > 0);
        if let Some((_, b)) = c.iter().find(|(w, _)| w.upgrade().is_some_and(|a| Arc::ptr_eq(&a, curves))) {
            return Ok(Arc::clone(b));
        }
    }
    let per = curves.segments as usize + 1;
    let bvh = Arc::new(CurveBvh::from_polylines_with(&curves.points, per, |k, j| curves.point_radius(k, j as u32))?);
    if let Ok(mut c) = bvh_cache().lock() {
        c.push((Arc::downgrade(curves), Arc::clone(&bvh)));
    }
    Ok(bvh)
}

impl FibredScene {
    /// Places the snapshot's fibres on `scene` (whose instance ids are snapshot instance indices).
    pub(crate) fn build(snap: &RenderSnapshot, scene: Scene) -> Result<Self> {
        if snap.fibres.is_empty() {
            return Ok(Self { accel: FibreScene::plain(scene), layers: Vec::new() });
        }
        let mut accel_layers = Vec::with_capacity(snap.fibres.len());
        let mut layers = Vec::with_capacity(snap.fibres.len());
        for f in &snap.fibres {
            let Some(inst) = snap.instances.get(f.instance as usize) else { continue };
            let m = snap.materials.get(inst.material.index()).or_else(|| snap.materials.get(snap.default_material.index()));
            let Some(m) = m else { continue };
            let p = &m.params;
            let look = FibreLook {
                own: p.fibre_own_color.then_some(p.fibre_color),
                roughness: p.fibre_roughness,
                radial_roughness: p.fibre_radial_roughness,
            };
            accel_layers.push(FibreLayer { instance_id: f.instance, curves: curve_bvh(&f.curves)?, segments_per_fibre: f.curves.segments.max(1) });
            layers.push(Layer { instance_id: f.instance, curves: Arc::clone(&f.curves), look });
        }
        Ok(Self { accel: FibreScene::new(scene, accel_layers)?, layers })
    }

    /// The surface point of a fibre hit (`None` for surface hits).
    pub(crate) fn surface(&self, hit: &Hit) -> Option<SurfacePoint> {
        let fh = self.accel.fibre_hit(hit)?;
        Some(SurfacePoint { p: fh.point, ng: fh.normal, ns: fh.normal })
    }

    /// For a fibre hit, the hit moved to its fibre's root on the part's surface (triangle and barycentrics, so
    /// materials, textures and passes read the part there) and the fibre's shading; other hits pass unchanged.
    pub(crate) fn fibre_root(&self, hit: Hit) -> (Hit, Option<FibreShading>) {
        let Some(fh) = self.accel.fibre_hit(&hit) else { return (hit, None) };
        let Some(layer) = self.layers.iter().find(|l| l.instance_id == hit.instance_id) else { return (hit, None) };
        let k = fh.segment % layer.curves.segments.max(1);
        let strand = layer.curves.colour_at(fh.fibre as usize, k, fh.along_segment);
        let shading = FibreShading { tangent: fh.tangent, normal: fh.normal, look: layer.look, strand };
        match layer.curves.roots.get(fh.fibre as usize) {
            Some(root) => (Hit { prim: root.prim, u: root.b1, v: root.b2, ..hit }, Some(shading)),
            None if layer.curves.roots.is_empty() => (hit, Some(shading)),
            None => (hit, None),
        }
    }
}
