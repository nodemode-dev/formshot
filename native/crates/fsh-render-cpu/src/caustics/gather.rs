use fsh_core::{Rgb, Vec3};
use fsh_materials::{Bsdf, Scatter, ShadingFrame, SurfaceInputs};

use super::{Class, PhotonMap};
use crate::geometry::InstanceData;
use crate::integrator::Ctx;
use crate::lights::LightSet;
use crate::media::Closure;
use crate::spectral::Wavelengths;

/// Smallest |cos| between a photon's direction and the shading normal at which its BSDF value is used.
const MIN_COS: f32 = 1.0e-3;

/// Where a camera path stands in caustic transport. After a diffuse vertex that gathered photons and was left by a
/// non-delta lobe the path is armed; each specular surface it then meets lengthens the chain. While armed with a
/// chain of one or more, light reached is light the photons already brought, so the path tracer drops it.
#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct CausticPath {
    gathered: bool,
    armed: bool,
    chain: u32,
}

impl CausticPath {
    /// True when light reached now came through specular surfaces only from a gathering vertex.
    pub(crate) fn drops(&self) -> bool {
        self.armed && self.chain > 0
    }

    /// `drops` for a hit on lamp `i`: only lamps that emit photons.
    pub(crate) fn drops_lamp(&self, lights: &LightSet, i: usize) -> bool {
        self.drops() && lights.lamp_prob(i) > 0.0
    }

    /// `drops` for a miss that sees the environment, when the environment emits photons.
    pub(crate) fn drops_env(&self, lights: &LightSet) -> bool {
        self.drops() && lights.env_prob() > 0.0
    }

    /// `drops` for emission at triangle `prim` of `instance`, when that triangle emits photons.
    pub(crate) fn drops_emissive(&self, lights: &LightSet, instance: u32, prim: u32) -> bool {
        self.drops() && lights.emissive_prob() > 0.0 && lights.emissive.index_of(instance, prim).is_some()
    }

    /// A scattering vertex of `class` (after emission there was counted, before light sampling).
    pub(crate) fn vertex(&mut self, class: Class) {
        match class {
            Class::Specular => {
                if self.armed {
                    self.chain += 1;
                }
            }
            Class::Diffuse => {
                self.gathered = true;
                self.armed = false;
                self.chain = 0;
            }
            Class::Neither => self.reset(),
        }
    }

    /// The lobe sampled at the vertex: `delta` for a delta lobe, `entry` for an entry into a subsurface walk.
    pub(crate) fn scattered(&mut self, delta: bool, entry: bool) {
        if self.gathered {
            self.armed = !delta && !entry;
            self.gathered = false;
            self.chain = 0;
        }
    }

    /// The path scattered in a medium: what follows is the path tracer's again.
    pub(crate) fn reset(&mut self) {
        *self = Self::default();
    }
}

impl Ctx<'_> {
    /// The caustic step at a scattering vertex of `class`: updates `path`, and at a diffuse vertex returns the photon
    /// density estimate toward `wo`, the sum over the photons in the disc of BSDF value times power over `pi r^2`,
    /// at the path's wavelengths. The BSDF is `closure` in RGB mode; in spectral mode it is rebuilt from `rgb` (the
    /// inputs before the uplift) because photons carry ACEScg power, and the ACEScg result is uplifted as an emitter.
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn caustic_vertex(
        &self,
        map: &PhotonMap,
        path: &mut CausticPath,
        class: Class,
        p: Vec3,
        ng: Vec3,
        wo: Vec3,
        closure: &Closure,
        rgb: Option<SurfaceInputs>,
        inst: &InstanceData,
        frame: &ShadingFrame,
        eta: f32,
        wl: Option<&Wavelengths>,
    ) -> Rgb {
        path.vertex(class);
        if class != Class::Diffuse || map.len() == 0 {
            return Rgb::BLACK;
        }
        let rebuilt;
        let bsdf = match rgb {
            Some(ri) => {
                rebuilt = match closure {
                    Closure::Surface(Scatter::Surface(_)) => Closure::Surface(Scatter::Surface(Bsdf::new_optics(&ri, &inst.optics, frame, eta))),
                    Closure::Subsurface { .. } => match inst.medium.subsurface {
                        Some(sss) => Closure::subsurface(&ri, &inst.optics, frame, eta, wo, &sss),
                        None => *closure,
                    },
                    _ => return Rgb::BLACK,
                };
                &rebuilt
            }
            None => closure,
        };
        let ns = frame.shading_normal;
        let mut sum = Rgb::BLACK;
        map.for_each(p, ng, |ph| {
            let wi = ph.wi();
            let cos = ns.dot(wi).abs();
            if cos < MIN_COS {
                return;
            }
            let (f, _) = bsdf.eval(wo, wi);
            sum += f * ph.power * (1.0 / cos);
        });
        let l = sum * map.inv_area();
        if !l.is_finite() || l.is_black() {
            return Rgb::BLACK;
        }
        Self::spectral_emitted(wl, l)
    }
}
