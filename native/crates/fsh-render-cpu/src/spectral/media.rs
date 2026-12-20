//! Media in spectral mode: the coefficients of a part's interior and subsurface medium at the path's wavelengths,
//! from the uplifted colours of its material, so a tinted solid absorbs and scatters each wavelength by its own
//! amount instead of by the red, green and blue values of the working space.

use fsh_core::Rgb;
use fsh_materials::medium::{subsurface_medium, transmission_medium, MediumCoefficients};
use fsh_scene::SurfaceParams;

use super::{reflectance, Emitter, Sigmoid, Wavelengths, LAMBDA_MAX, LAMBDA_MIN};
use crate::media::Medium;

/// Step in nanometres of the scan that finds an interior's grey shift.
const SHIFT_STEP: f32 = 5.0;

/// A transmissive solid's interior: the transmission colour reached at `depth` as a reflectance spectrum, the scatter
/// colour as an unbounded spectrum (`Emitter` shape and scale, without the illuminant), and the grey added to the
/// absorption so that no wavelength's absorption is negative (OpenPBR's shift, over the whole visible range).
#[derive(Clone, Copy, Debug, PartialEq)]
struct Interior {
    transmission: Sigmoid,
    scatter: Emitter,
    depth: f32,
    shift: f32,
    g: f32,
}

/// A subsurface medium: the subsurface colour as a reflectance spectrum and the radius scale as an unbounded one.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Walk {
    colour: Sigmoid,
    scale: Emitter,
    radius: f32,
    g: f32,
}

/// The spectra of one part's media.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct MediumSpectra {
    interior: Option<Interior>,
    walk: Option<Walk>,
}

fn arr(c: Rgb) -> [f32; 3] {
    [c.r, c.g, c.b]
}

fn unbounded(wl: &Wavelengths, e: &Emitter) -> Rgb {
    wl.reflectance(&e.sigmoid) * e.scale
}

fn extinction(t: Rgb, depth: f32, g: f32) -> Rgb {
    transmission_medium(t, depth, Rgb::BLACK, g).map_or(Rgb::BLACK, |c| c.sigma_a)
}

fn scattering(s: Rgb, depth: f32, g: f32) -> Rgb {
    transmission_medium(Rgb::WHITE, depth, s, g).map_or(Rgb::BLACK, |c| c.sigma_s)
}

impl Interior {
    fn new(p: &SurfaceParams) -> Self {
        let transmission = reflectance(arr(p.transmission_color));
        let scatter = Emitter::solve(p.transmission_scatter);
        let (depth, g) = (p.transmission_depth, p.transmission_scatter_anisotropy);
        let mut low = 0.0f32;
        let mut lambda = LAMBDA_MIN;
        while lambda <= LAMBDA_MAX {
            let t = Rgb::splat(transmission.eval(lambda));
            let s = Rgb::splat(scatter.sigmoid.eval(lambda) * scatter.scale);
            low = low.min(extinction(t, depth, g).r - scattering(s, depth, g).r);
            lambda += SHIFT_STEP;
        }
        Self { transmission, scatter, depth, shift: -low, g }
    }

    fn at(&self, wl: &Wavelengths) -> MediumCoefficients {
        let sigma_t = extinction(wl.reflectance(&self.transmission), self.depth, self.g);
        let sigma_s = scattering(unbounded(wl, &self.scatter), self.depth, self.g);
        let sigma_a = (sigma_t - sigma_s + Rgb::splat(self.shift)).non_negative();
        MediumCoefficients { sigma_a, sigma_s, g: self.g.clamp(-1.0, 1.0) }
    }
}

impl Walk {
    fn at(&self, wl: &Wavelengths) -> MediumCoefficients {
        subsurface_medium(wl.reflectance(&self.colour), self.radius, unbounded(wl, &self.scale), self.g)
    }
}

/// The coefficients of a walk whose colour and radius scale a shading point evaluated, at the path's wavelengths.
pub(crate) fn walk_at(wl: &Wavelengths, colour: Rgb, radius: f32, scale: Rgb, g: f32) -> MediumCoefficients {
    Walk { colour: reflectance(arr(colour)), scale: Emitter::solve(scale), radius, g }.at(wl)
}

impl MediumSpectra {
    /// The spectra of the media `m` (made from `p` by `Medium::of`); `None` when the part has none.
    pub(crate) fn of(p: &SurfaceParams, m: &Medium) -> Option<Self> {
        let interior = m.interior.map(|_| Interior::new(p));
        let walk = m.subsurface.map(|_| Walk {
            colour: reflectance(arr(p.subsurface_color)),
            scale: Emitter::solve(p.subsurface_radius_scale),
            radius: p.subsurface_radius,
            g: p.subsurface_scatter_anisotropy,
        });
        (interior.is_some() || walk.is_some()).then_some(Self { interior, walk })
    }

    /// `m` with its coefficients at the path's wavelengths.
    pub(crate) fn at(&self, wl: &Wavelengths, m: &Medium) -> Medium {
        let mut out = *m;
        if let (Some(i), Some(_)) = (&self.interior, m.interior) {
            out.interior = Some(i.at(wl));
        }
        if let (Some(w), Some(s)) = (&self.walk, out.subsurface.as_mut()) {
            s.coefficients = w.at(wl);
        }
        out
    }
}
