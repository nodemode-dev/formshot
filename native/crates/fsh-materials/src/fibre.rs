use fsh_core::math::{INV_2PI, ONE_MINUS_EPSILON, TWO_PI};
use fsh_core::{orthonormal_basis, Rgb, Vec2, Vec3};

use crate::bsdf::{BsdfSample, LobeFlags};
use crate::fibre_lobes::{ap, azimuthal_scale, mp, np, phi, sample_trimmed_logistic, sigma_a_from_colour, variances, P_MAX};

/// Index of refraction of fibre material (keratin and most polymer fibres are near 1.55).
pub const FIBRE_IOR: f32 = 1.55;
/// Tilt of the cuticle scales in radians (2 degrees), which shifts the R, TT and TRT highlights apart.
pub const FIBRE_SCALE_TILT: f32 = 2.0 * std::f32::consts::PI / 180.0;

/// Settings of one fibre's scattering.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct FibreInputs {
    /// Colour the fibre should read as; mapped to absorption.
    pub colour: Rgb,
    /// Longitudinal roughness, 0..1.
    pub roughness: f32,
    /// Azimuthal roughness, 0..1.
    pub radial_roughness: f32,
}

/// The fibre BSDF of Chiang, Bitterli, Tappan and Burley (2016) at one hit: R, TT and TRT lobes and a residual, each a
/// longitudinal lobe (d'Eon et al. 2011) times an azimuthal trimmed logistic times Fresnel and absorption attenuation.
/// `eval` returns the scattering function itself (it already carries the cosine), so the integrand is `f * L`;
/// without absorption the lobes integrate to one over the sphere (energy conserving, no gain).
#[derive(Clone, Copy, Debug)]
pub struct FibreBsdf {
    tangent: Vec3,
    normal: Vec3,
    colour: Rgb,
    sigma_a: Rgb,
    v: [f32; P_MAX + 1],
    s: f32,
    sin2k: [f32; 3],
    cos2k: [f32; 3],
}

struct Local {
    x: Vec3,
    y: Vec3,
    z: Vec3,
    sin_o: f32,
    cos_o: f32,
    phi_o: f32,
    gamma_o: f32,
    gamma_t: f32,
    a: [Rgb; P_MAX + 1],
}

impl FibreBsdf {
    /// A fibre with world `tangent` (root to tip) hit where the outward normal from its axis is `normal`.
    pub fn new(inputs: &FibreInputs, tangent: Vec3, normal: Vec3) -> Self {
        let v = variances(inputs.roughness);
        let mut sin2k = [0.0f32; 3];
        let mut cos2k = [0.0f32; 3];
        sin2k[0] = FIBRE_SCALE_TILT.sin();
        cos2k[0] = (1.0 - sin2k[0] * sin2k[0]).max(0.0).sqrt();
        for i in 1..3 {
            sin2k[i] = 2.0 * cos2k[i - 1] * sin2k[i - 1];
            cos2k[i] = cos2k[i - 1] * cos2k[i - 1] - sin2k[i - 1] * sin2k[i - 1];
        }
        let colour = inputs.colour.clamp(0.0, 1.0);
        Self {
            tangent: tangent.normalize_or(Vec3::Y),
            normal: normal.normalize_or(Vec3::Z),
            colour,
            sigma_a: sigma_a_from_colour(colour, inputs.radial_roughness),
            v,
            s: azimuthal_scale(inputs.radial_roughness),
            sin2k,
            cos2k,
        }
    }

    fn local(&self, wo: Vec3) -> Option<Local> {
        let x = self.tangent;
        let z = (wo - x * x.dot(wo)).try_normalize().filter(|v| v.is_finite()).unwrap_or_else(|| orthonormal_basis(x).0);
        let y = z.cross(x);
        let sin_o = wo.dot(x).clamp(-1.0, 1.0);
        let cos_o = (1.0 - sin_o * sin_o).max(0.0).sqrt();
        let phi_o = wo.dot(z).atan2(wo.dot(y));
        let h = self.normal.dot(y).clamp(-ONE_MINUS_EPSILON, ONE_MINUS_EPSILON);
        let gamma_o = h.asin();
        let eta = FIBRE_IOR;
        let sin_t = sin_o / eta;
        let cos_t = (1.0 - sin_t * sin_t).max(0.0).sqrt();
        let etap = (eta * eta - sin_o * sin_o).max(0.0).sqrt() / cos_o.max(1.0e-6);
        let sin_gt = (h / etap).clamp(-1.0, 1.0);
        let cos_gt = (1.0 - sin_gt * sin_gt).max(0.0).sqrt();
        let gamma_t = sin_gt.asin();
        let path = 2.0 * cos_gt / cos_t.max(1.0e-6);
        let t = (self.sigma_a * -path).map(f32::exp);
        let a = ap(cos_o, eta, h, t);
        if !(sin_o.is_finite() && phi_o.is_finite() && gamma_o.is_finite()) {
            return None;
        }
        Some(Local { x, y, z, sin_o, cos_o, phi_o, gamma_o, gamma_t, a })
    }

    fn tilted(&self, p: usize, sin_o: f32, cos_o: f32) -> (f32, f32) {
        let (s, c) = match p {
            0 => (sin_o * self.cos2k[1] - cos_o * self.sin2k[1], cos_o * self.cos2k[1] + sin_o * self.sin2k[1]),
            1 => (sin_o * self.cos2k[0] + cos_o * self.sin2k[0], cos_o * self.cos2k[0] - sin_o * self.sin2k[0]),
            2 => (sin_o * self.cos2k[2] + cos_o * self.sin2k[2], cos_o * self.cos2k[2] - sin_o * self.sin2k[2]),
            _ => (sin_o, cos_o),
        };
        (s, c.abs())
    }

    fn lobe_pdf(l: &Local) -> [f32; P_MAX + 1] {
        let w: [f32; P_MAX + 1] = l.a.map(|a| a.luminance().max(0.0));
        let sum: f32 = w.iter().sum();
        if sum > 0.0 && sum.is_finite() {
            w.map(|x| x / sum)
        } else {
            [1.0, 0.0, 0.0, 0.0]
        }
    }

    fn eval_local(&self, l: &Local, wi: Vec3) -> (Rgb, f32) {
        let sin_i = wi.dot(l.x).clamp(-1.0, 1.0);
        let cos_i = (1.0 - sin_i * sin_i).max(0.0).sqrt();
        let phi_i = wi.dot(l.z).atan2(wi.dot(l.y));
        let dphi = phi_i - l.phi_o;
        let sel = Self::lobe_pdf(l);
        let mut f = Rgb::BLACK;
        let mut pdf = 0.0f32;
        for (p, (a, w)) in l.a.iter().zip(sel).take(P_MAX).enumerate() {
            let (so, co) = self.tilted(p, l.sin_o, l.cos_o);
            let m = mp(cos_i, co, sin_i, so, self.v[p]);
            let n = np(dphi, p, self.s, l.gamma_o, l.gamma_t);
            f += *a * (m * n);
            pdf += w * m * n;
        }
        let m = mp(cos_i, l.cos_o, sin_i, l.sin_o, self.v[P_MAX]);
        f += l.a[P_MAX] * (m * INV_2PI);
        pdf += sel[P_MAX] * m * INV_2PI;
        (f.non_negative(), pdf.max(0.0))
    }

    /// Scattering toward `wo` from `wi` (the cosine included) and the pdf of sampling `wi`.
    pub fn eval(&self, wo: Vec3, wi: Vec3) -> (Rgb, f32) {
        match self.local(wo) {
            Some(l) => self.eval_local(&l, wi),
            None => (Rgb::BLACK, 0.0),
        }
    }

    /// Samples an incident direction: `u_lobe` picks the scattering order (and is reused, rescaled, for the azimuth),
    /// `u` samples the longitudinal angle. Every sample is a glossy reflection with relative ior 1.
    pub fn sample(&self, wo: Vec3, u_lobe: f32, u: Vec2) -> Option<BsdfSample> {
        let l = self.local(wo)?;
        let sel = Self::lobe_pdf(&l);
        let mut ul = if u_lobe.is_finite() { u_lobe.clamp(0.0, ONE_MINUS_EPSILON) } else { 0.0 };
        let mut p = P_MAX;
        for (i, &w) in sel.iter().enumerate().take(P_MAX) {
            if ul < w {
                p = i;
                ul /= w;
                break;
            }
            ul -= w;
        }
        if p == P_MAX {
            ul = if sel[P_MAX] > 0.0 { (ul / sel[P_MAX]).clamp(0.0, ONE_MINUS_EPSILON) } else { 0.5 };
        }
        let (so, co) = self.tilted(p, l.sin_o, l.cos_o);
        let v = self.v[p];
        let u1 = u.x.clamp(1.0e-5, 1.0);
        let cos_theta = 1.0 + v * (u1 + (1.0 - u1) * (-2.0 / v).exp()).ln();
        let sin_theta = (1.0 - cos_theta * cos_theta).max(0.0).sqrt();
        let cos_phi = (TWO_PI * u.y).cos();
        let sin_i = (-cos_theta * so + sin_theta * cos_phi * co).clamp(-1.0, 1.0);
        let cos_i = (1.0 - sin_i * sin_i).max(0.0).sqrt();
        let dphi = if p < P_MAX {
            phi(p, l.gamma_o, l.gamma_t) + sample_trimmed_logistic(ul, self.s, -std::f32::consts::PI, std::f32::consts::PI)
        } else {
            TWO_PI * ul
        };
        let phi_i = l.phi_o + dphi;
        let wi = (l.x * sin_i + l.y * (cos_i * phi_i.cos()) + l.z * (cos_i * phi_i.sin())).try_normalize()?;
        let (value, pdf) = self.eval_local(&l, wi);
        if pdf.is_nan() || pdf <= 0.0 || !pdf.is_finite() {
            return None;
        }
        let weight = value * (1.0 / pdf);
        if !weight.is_finite() || weight.is_black() {
            return None;
        }
        Some(BsdfSample { wi, value, weight, pdf, flags: LobeFlags::GLOSSY | LobeFlags::REFLECTION, eta: 1.0 })
    }

    /// The colour the fibre is meant to read as, for denoiser guides.
    pub fn albedo(&self) -> Rgb {
        self.colour
    }
}
