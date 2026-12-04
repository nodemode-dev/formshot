use std::collections::HashMap;

use fsh_core::sampler::DIM_WAVELENGTH;
use fsh_core::{PixelSampler, Rgb};
use fsh_materials::SurfaceInputs;

use fsh_scene::RenderSnapshot;

use super::media::MediumSpectra;
use super::{reflectance, uplift_lookup, Blackbody, Emitter, Sigmoid, Wavelengths};
use crate::geometry::Geometry;
use crate::integrator::Ctx;
use crate::lights::{LightChoice, Shape};
use crate::media::Medium;

/// The spectra of every colour of a shading point's inputs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct InputSpectra {
    base: Sigmoid,
    specular: Sigmoid,
    transmission: Sigmoid,
    coat: Sigmoid,
    fuzz: Sigmoid,
    emission: Emitter,
}

fn arr(c: Rgb) -> [f32; 3] {
    [c.r, c.g, c.b]
}

impl InputSpectra {
    /// Solved (`solve`, for constant inputs) or looked up in the table (for inputs a program made).
    fn of(i: &SurfaceInputs, solve: bool) -> Self {
        let r = |c: Rgb| if solve { reflectance(arr(c)) } else { uplift_lookup(arr(c)) };
        Self {
            base: r(i.base_color),
            specular: r(i.specular_color),
            transmission: r(i.transmission_color),
            coat: r(i.coat_color),
            fuzz: r(i.fuzz_color),
            emission: if solve { Emitter::solve(i.emission) } else { Emitter::lookup(i.emission) },
        }
    }

    fn apply(&self, wl: &Wavelengths, i: &mut SurfaceInputs) {
        i.base_color = wl.reflectance(&self.base);
        i.specular_color = wl.reflectance(&self.specular);
        i.transmission_color = wl.reflectance(&self.transmission);
        i.coat_color = wl.reflectance(&self.coat);
        i.fuzz_color = wl.reflectance(&self.fuzz);
        i.emission = wl.emitter(&self.emission);
    }
}

/// What a lamp emits in spectral mode, at luminance 1: the exact blackbody of a Kelvin light, else the uplift of its
/// colour as an emitter; `Unset` (RGB mode, nothing solved) uplifts each radiance from the table.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) enum LampSpectrum {
    Unset,
    Blackbody(Blackbody),
    Emitter(Emitter),
}

impl LampSpectrum {
    /// The spectrum of a lamp of emission `e` (any luminance).
    pub(crate) fn of(e: Rgb) -> Self {
        if let Some(b) = Blackbody::detect(e) {
            return Self::Blackbody(b);
        }
        let y = e.luminance();
        Self::Emitter(if y > 0.0 && y.is_finite() { Emitter::solve(e / y) } else { Emitter::BLACK })
    }
}

/// The spectral state of a renderer, built with its snapshot: the solved uplift of the colours of every instance
/// without a material program (shared between instances of equal colours), and of every instance's media.
pub(crate) struct SpectralScene {
    inputs: Vec<Option<InputSpectra>>,
    media: Vec<Option<MediumSpectra>>,
}

impl SpectralScene {
    pub(crate) fn build(geo: &Geometry, snap: &RenderSnapshot) -> Self {
        let media = geo
            .instances
            .iter()
            .enumerate()
            .map(|(i, inst)| {
                let k = snap.instances.get(i).map_or(snap.default_material.index(), |s| s.material.index());
                let m = snap.materials.get(k).or_else(|| snap.materials.get(snap.default_material.index()))?;
                MediumSpectra::of(&m.params, &inst.medium)
            })
            .collect();
        let mut memo: HashMap<[u32; 18], InputSpectra> = HashMap::new();
        let inputs = geo
            .instances
            .iter()
            .map(|inst| {
                if inst.program.is_some() {
                    return None;
                }
                let i = &inst.inputs;
                let cs = [i.base_color, i.specular_color, i.transmission_color, i.coat_color, i.fuzz_color, i.emission];
                let mut key = [0u32; 18];
                for (k, c) in cs.iter().enumerate() {
                    key[3 * k..3 * k + 3].copy_from_slice(&arr(*c).map(f32::to_bits));
                }
                Some(*memo.entry(key).or_insert_with(|| InputSpectra::of(i, true)))
            })
            .collect();
        Self { inputs, media }
    }
}

impl Ctx<'_> {
    /// The path's wavelengths in spectral mode, from `DIM_WAVELENGTH`.
    pub(crate) fn wavelengths(&self, sp: &PixelSampler) -> Option<Wavelengths> {
        self.spectral.map(|_| Wavelengths::sample(sp.get_1d(DIM_WAVELENGTH)))
    }

    /// `base`, the media of instance `instance`, with their coefficients at the path's wavelengths; unchanged in RGB
    /// mode.
    pub(crate) fn path_medium(&self, wl: Option<&Wavelengths>, instance: u32, base: &Medium) -> Medium {
        let spectra = self.spectral.and_then(|s| s.media.get(instance as usize).copied().flatten());
        match (wl, spectra) {
            (Some(w), Some(m)) => m.at(w, base),
            _ => *base,
        }
    }

    /// Replaces the colours of a shading point's inputs by their values at the path's wavelengths: the solved spectra
    /// of `instance`, or the table's uplift of the inputs for an index without them (`u32::MAX` for a cutaway cap in
    /// a flat colour, whose inputs are not the part's).
    pub(crate) fn spectral_inputs(&self, wl: &Wavelengths, instance: u32, inputs: &mut SurfaceInputs) {
        let solved = self.spectral.and_then(|s| s.inputs.get(instance as usize).copied().flatten());
        solved.unwrap_or_else(|| InputSpectra::of(inputs, false)).apply(wl, inputs);
    }

    /// An emitted ACEScg radiance (environment, background, backplate, emissive triangle) at the path's wavelengths;
    /// unchanged in RGB mode.
    pub(crate) fn spectral_emitted(wl: Option<&Wavelengths>, c: Rgb) -> Rgb {
        match wl {
            Some(w) => w.emitter(&Emitter::lookup(c)),
            None => c,
        }
    }

    /// Lamp `i`'s radiance `le` at the path's wavelengths; unchanged in RGB mode.
    pub(crate) fn spectral_lamp(&self, wl: Option<&Wavelengths>, i: usize, le: Rgb) -> Rgb {
        let Some(w) = wl else { return le };
        let lamp = self.lights.lamps.get(i);
        if lamp.is_some_and(|l| matches!(l.shape, Shape::Sun { limb, .. } if limb > 0.0)) {
            return w.emitter(&Emitter::lookup(le));
        }
        match lamp.map(|l| l.spectrum) {
            Some(LampSpectrum::Blackbody(b)) => w.blackbody(&b, le.luminance()),
            Some(LampSpectrum::Emitter(e)) => w.emitter(&e) * le.luminance(),
            Some(LampSpectrum::Unset) | None => w.emitter(&Emitter::lookup(le)),
        }
    }

    /// A light sample's radiance at the path's wavelengths; unchanged in RGB mode. An emissive triangle of a constant
    /// material takes the emission spectrum its instance's hits use, scaled to the sample's luminance.
    pub(crate) fn spectral_light(&self, wl: Option<&Wavelengths>, choice: LightChoice, li: Rgb) -> Rgb {
        match choice {
            LightChoice::Lamp(i) => self.spectral_lamp(wl, i, li),
            LightChoice::Emissive(k) => {
                let Some(w) = wl else { return li };
                let instance = self.lights.emissive.tris.get(k).map(|t| t.instance as usize);
                let solved = instance.and_then(|i| Some((self.spectral?.inputs.get(i).copied().flatten()?, self.geo.instances.get(i)?)));
                match solved {
                    Some((s, inst)) if inst.inputs.emission.luminance() > 0.0 => {
                        w.emitter(&s.emission) * (li.luminance() / inst.inputs.emission.luminance())
                    }
                    _ => Self::spectral_emitted(wl, li),
                }
            }
            LightChoice::Env => Self::spectral_emitted(wl, li),
        }
    }
}
