//! Caustics by progressive photon mapping of caustic paths only (Hachisuka, Ogaki and Jensen, Progressive Photon
//! Mapping, 2008, with the global radius schedule of Knaus and Zwicker, Progressive Photon Mapping: A Probabilistic
//! Approach, 2011).
//!
//! Every surface hit is sorted into one of three classes by its inputs before regularisation. A specular surface has
//! no diffuse, fuzz or subsurface part, and its specular and coat roughness are at most `NEAR_SPECULAR` (glass,
//! liquids, polished metal). A diffuse surface is any other surface. Fibres and the exit of a subsurface walk are in
//! neither. Before each sample pass, photons leave the lights (picked by the path tracer's own selection table) toward
//! the bounding sphere of the specular parts, bounce through specular surfaces only, and are stored where they first
//! reach a diffuse surface after at least one specular bounce: the light paths L S+ D. Camera paths gather the stored
//! photons at every diffuse vertex (over the non-delta lobes there), and, from a vertex that gathered and left by a
//! non-delta lobe, stop counting light reached through one or more specular surfaces only (lamp and emissive hits,
//! environment misses and light sampling at those surfaces). So each light path is counted once, by the photons or by
//! the path tracer.

mod emit;
mod gather;
mod grid;
mod trace;

use fsh_materials::SurfaceInputs;

use crate::geometry::InstanceData;

pub(crate) use emit::Target;
pub(crate) use gather::CausticPath;
pub(crate) use grid::{Photon, PhotonMap};

/// Largest specular or coat roughness of a surface that still focuses light as a specular one.
pub(crate) const NEAR_SPECULAR: f32 = 0.1;

/// Photons traced by one task of a photon pass; fixed, so the stored order does not depend on the thread count.
pub(crate) const PHOTON_CHUNK: u32 = 4096;

/// Seed salt of photon samplers, so their streams never repeat a camera pixel's.
const PHOTON_SALT: u32 = 0x5f0c_a051;

/// Expected photons inside the first pass's gather disc when the radius is automatic.
const AUTO_PHOTONS_IN_DISC: f32 = 48.0;

/// What a surface hit is to caustic transport.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Class {
    /// Glass, liquids and polished metal: photons pass through or off it.
    Specular,
    /// Everything that reflects diffusely: photons are stored on it and camera paths gather there.
    Diffuse,
    /// Fibres and walk exits: no photon is stored and no gather happens.
    Neither,
}

/// True when the inputs have only delta or near-delta lobes.
pub(crate) fn specular_inputs(i: &SurfaceInputs) -> bool {
    let s = i.sanitized();
    let diffuse = (1.0 - s.base_metalness) * (1.0 - s.transmission_weight) * (s.base_color * s.base_weight).max_element() > 0.0;
    !diffuse
        && s.fuzz_weight <= 0.0
        && s.specular_roughness <= NEAR_SPECULAR
        && (s.coat_weight <= 0.0 || s.coat_roughness <= NEAR_SPECULAR)
}

impl Class {
    /// The class of a hit with shaded `inputs` on `inst`; `fibre` for a fibre hit, `exiting` for the end of a walk.
    pub(crate) fn of(inputs: &SurfaceInputs, inst: &InstanceData, fibre: bool, exiting: bool) -> Self {
        if fibre || exiting {
            return Self::Neither;
        }
        let subsurface = inst.medium.subsurface.is_some() && !inputs.thin_walled;
        if !subsurface && specular_inputs(inputs) {
            Self::Specular
        } else {
            Self::Diffuse
        }
    }
}

/// Gather radius of photon pass `pass` (1 for the first): `r_{i+1}^2 = r_i^2 (i + alpha) / (i + 1)` from `r1`.
pub(crate) fn pass_radius(r1: f32, alpha: f32, pass: u32) -> f32 {
    let a = alpha.clamp(0.0, 1.0) as f64;
    let mut r2 = (r1 as f64) * (r1 as f64);
    for i in 1..pass.max(1) {
        r2 *= (i as f64 + a) / (i as f64 + 1.0);
    }
    r2.sqrt() as f32
}

/// The first pass's radius when the document leaves it automatic: the radius of a disc on the target's cross
/// section that `AUTO_PHOTONS_IN_DISC` of `photons` would fall in.
pub(crate) fn auto_radius(target_radius: f32, photons: u32) -> f32 {
    target_radius * (AUTO_PHOTONS_IN_DISC / photons.max(1) as f32).sqrt()
}
