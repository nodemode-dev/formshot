use core::ops::BitOr;

use fsh_core::math::{INV_PI, ONE_MINUS_EPSILON};
use fsh_core::sampling::{cosine_hemisphere, uniform_hemisphere, uniform_hemisphere_pdf};
use fsh_core::{lerp, Frame, Rgb, Vec2, Vec3};

use crate::film::{film_conductor, film_dielectric, gulbrandsen, FilmLayer};
use crate::fresnel::{dielectric, eta_from_weight, reflect, refract, F82};
use crate::ggx::Ggx;
use crate::inputs::SurfaceInputs;
use crate::lobes::{eon_albedo, eon_eval, sheen_eval};
use crate::optics::Optics;
use crate::tables::tables;

/// World-space frame at a hit point; normals need not be unit or agree in sign.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct ShadingFrame {
    /// Interpolated or mapped shading normal.
    pub shading_normal: Vec3,
    /// True surface normal, pointing to the front (exterior) side.
    pub geometric_normal: Vec3,
    /// Tangent that orients anisotropy (any vector; zero picks an arbitrary one).
    pub tangent: Vec3,
}

/// Kind of lobe a sample came from.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub struct LobeFlags(pub u8);

impl LobeFlags {
    /// No flags.
    pub const NONE: Self = Self(0);
    /// Direction on the same side as the viewer.
    pub const REFLECTION: Self = Self(1);
    /// Direction through the surface.
    pub const TRANSMISSION: Self = Self(2);
    /// Diffuse lobe.
    pub const DIFFUSE: Self = Self(4);
    /// Rough microfacet or sheen lobe.
    pub const GLOSSY: Self = Self(8);
    /// Delta lobe: the pdf is a discrete probability and the sample must not be MIS-weighted.
    pub const SPECULAR: Self = Self(16);

    /// True when every bit of `o` is set.
    pub const fn contains(self, o: Self) -> bool {
        self.0 & o.0 == o.0
    }

    /// True for a delta sample.
    pub const fn is_specular(self) -> bool {
        self.0 & Self::SPECULAR.0 != 0
    }
}

impl BitOr for LobeFlags {
    type Output = Self;
    fn bitor(self, o: Self) -> Self {
        Self(self.0 | o.0)
    }
}

/// One sampled incident direction.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct BsdfSample {
    /// Incident (light-side) direction, world space, unit.
    pub wi: Vec3,
    /// BSDF value times the cosine (for delta samples `weight * pdf`).
    pub value: Rgb,
    /// `value / pdf`, the path throughput multiplier.
    pub weight: Rgb,
    /// Solid-angle pdf summed over all non-delta lobes, or the lobe probability for delta samples.
    pub pdf: f32,
    /// Lobe kind and side.
    pub flags: LobeFlags,
    /// Relative ior crossed (ior on the `wi` side over the `wo` side); 1 for reflection and thin walls.
    pub eta: f32,
}

const N: usize = 6;
const FUZZ: usize = 0;
const COAT: usize = 1;
const METAL: usize = 2;
const SPEC_R: usize = 3;
const SPEC_T: usize = 4;
const DIFFUSE: usize = 5;
const BEND: f32 = 0.01;
const FILM_QUAD: [Vec2; 4] =
    [Vec2::new(0.25, 0.25), Vec2::new(0.75, 0.25), Vec2::new(0.25, 0.75), Vec2::new(0.75, 0.75)];
const ETA_PASS: f32 = 1e-3;

/// The layered surface BSDF at one shading point. Directions point away from the surface.
#[derive(Clone, Copy, Debug)]
pub struct Bsdf {
    ns: Vec3,
    ng: Vec3,
    tangent: Vec3,
    rho: Rgb,
    sigma: f32,
    metalness: f32,
    spec_weight: f32,
    spec_color: Rgb,
    spec: Ggx,
    spec_delta: bool,
    eta_front: f32,
    eta_trans: f32,
    eta_back: f32,
    trans_weight: f32,
    trans_color: Rgb,
    thin: bool,
    coat_weight: f32,
    coat_color: Rgb,
    coat: Ggx,
    coat_delta: bool,
    coat_eta: f32,
    fuzz_weight: f32,
    fuzz_color: Rgb,
    fuzz_r: f32,
    f82: F82,
    f_ms: Rgb,
    e_avg: f32,
    emission: Rgb,
    opacity: f32,
    film: FilmLayer,
}

#[derive(Clone, Copy)]
struct Ctx {
    frame: Frame,
    ng: Vec3,
    wo: Vec3,
    eta: f32,
    eta_r: f32,
    film_n2: f32,
    r_opaque: f32,
    r_trans: f32,
    front: bool,
    w: [Rgb; N],
    a: [Rgb; N],
    sel: [f32; N],
    delta: [bool; N],
    e_o: f32,
    ms_p: f32,
    above: Rgb,
}

fn pick(sel: &[f32; N], u: f32) -> Option<(usize, f32)> {
    let u = if u.is_finite() { u.clamp(0.0, ONE_MINUS_EPSILON) } else { 0.0 };
    let mut acc = 0.0;
    let mut last = None;
    for (i, &p) in sel.iter().enumerate() {
        if p <= 0.0 {
            continue;
        }
        last = Some(i);
        if u < acc + p {
            return Some((i, ((u - acc) / p).clamp(0.0, ONE_MINUS_EPSILON)));
        }
        acc += p;
    }
    last.map(|i| (i, ONE_MINUS_EPSILON))
}

fn spec_fresnel(c: &Ctx, cos: f32) -> f32 {
    let mut f = c.r_trans * dielectric(cos, c.eta);
    if c.r_opaque > 0.0 {
        f += c.r_opaque * dielectric(cos, c.eta_r);
    }
    f
}

fn unit2(u: Vec2) -> Vec2 {
    let f = |v: f32| if v.is_finite() { v.clamp(0.0, ONE_MINUS_EPSILON) } else { 0.5 };
    Vec2::new(f(u.x), f(u.y))
}

impl Bsdf {
    /// Relative ior to pass to `new` for a surface whose front side faces a medium of `exterior_ior`.
    pub fn relative_ior(inputs: &SurfaceInputs, exterior_ior: f32) -> f32 {
        let ext = if exterior_ior.is_finite() && exterior_ior > 0.0 { exterior_ior } else { 1.0 };
        inputs.sanitized().specular_ior / ext
    }

    /// Builds the BSDF; `eta` is the base interface ior relative to the front-side medium (specular_ior / exterior ior).
    pub fn new(inputs: &SurfaceInputs, frame: &ShadingFrame, eta: f32) -> Self {
        let s = inputs.sanitized();
        let ng = frame.geometric_normal.normalize_or(Vec3::Z);
        let mut ns = frame.shading_normal.normalize_or(ng);
        if ns.dot(ng) < 0.0 {
            ns = -ns;
        }
        let tangent = if frame.tangent.is_finite() { frame.tangent } else { Vec3::ZERO };
        let eta = if eta.is_finite() && eta > 0.0 { eta.clamp(0.25, 4.0) } else { s.specular_ior };
        let exterior = s.specular_ior / eta;
        let cw = s.coat_weight;
        let rb = s.specular_roughness;
        let rb = if cw > 0.0 {
            let rc = s.coat_roughness;
            lerp(rb, (rb.powi(4) + 2.0 * rc.powi(4)).powf(0.25).min(1.0), cw)
        } else {
            rb
        };
        let (spec, spec_delta) = Ggx::from_roughness(rb, s.specular_anisotropy);
        let (coat, coat_delta) = Ggx::from_roughness(s.coat_roughness, 0.0);
        let mut under = (s.specular_ior / lerp(exterior, s.coat_ior, cw)).clamp(0.25, 4.0);
        if cw > 0.0 && under < 1.0 && eta >= 1.0 {
            under = 1.0 / under;
        }
        let eta_front = eta_from_weight(under, s.specular_weight);
        let eta_trans = eta_from_weight(eta, s.specular_weight);
        let eta_back = 1.0 / eta_trans;
        let coat_eta = (s.coat_ior / exterior).clamp(0.25, 4.0);
        let rho = s.base_color * s.base_weight;
        let f82 = F82::new(rho, s.specular_color);
        let e_avg = if spec_delta { 1.0 } else { tables().cond_avg(spec.alpha_eff()) };
        let fa = f82.average();
        let f_ms = (fa * fa * e_avg) / (Rgb::WHITE - fa * (1.0 - e_avg)).max(Rgb::splat(1e-6));
        Self {
            ns,
            ng,
            tangent,
            rho,
            sigma: s.base_diffuse_roughness,
            metalness: s.base_metalness,
            spec_weight: s.specular_weight,
            spec_color: s.specular_color,
            spec,
            spec_delta,
            eta_front,
            eta_trans,
            eta_back,
            trans_weight: s.transmission_weight,
            trans_color: s.transmission_color,
            thin: s.thin_walled,
            coat_weight: cw,
            coat_color: s.coat_color,
            coat,
            coat_delta,
            coat_eta,
            fuzz_weight: s.fuzz_weight,
            fuzz_color: s.fuzz_color,
            fuzz_r: s.fuzz_roughness,
            f82,
            f_ms,
            e_avg,
            emission: s.emission,
            opacity: s.opacity,
            film: FilmLayer::NONE,
        }
    }

    /// As `new`, with the thin film of `optics` on the specular base (the dispersion of `optics` is the renderer's job).
    pub fn new_optics(inputs: &SurfaceInputs, optics: &Optics, frame: &ShadingFrame, eta: f32) -> Self {
        let mut b = Self::new(inputs, frame, eta);
        if !optics.has_film() {
            return b;
        }
        let s = inputs.sanitized();
        let eta = if eta.is_finite() && eta > 0.0 { eta.clamp(0.25, 4.0) } else { s.specular_ior };
        let exterior = s.specular_ior / eta;
        let above = lerp(exterior, s.coat_ior, s.coat_weight);
        let mut metal_n = Rgb::WHITE;
        let mut metal_k = Rgb::BLACK;
        for c in 0..3 {
            let (n, k) = gulbrandsen(b.rho[c], b.spec_color[c]);
            metal_n[c] = n / above;
            metal_k[c] = k / above;
        }
        b.film = FilmLayer {
            weight: optics.film_weight,
            d: optics.film_thickness,
            n2_front: optics.film_ior / above,
            n2_ext: optics.film_ior / exterior,
            metal_n,
            metal_k,
        };
        b
    }

    fn film_on(&self) -> bool {
        self.film.weight > 0.0
    }

    fn diel_film(&self, c: &Ctx, cos: f32, eta: f32) -> Rgb {
        let f = dielectric(cos, eta);
        let a = film_dielectric(cos, c.film_n2, eta, self.film.d);
        Rgb::gray(f) + (a - Rgb::gray(f)) * self.film.weight
    }

    fn spec_fresnel_rgb(&self, c: &Ctx, cos: f32) -> Rgb {
        if !self.film_on() {
            return Rgb::gray(spec_fresnel(c, cos));
        }
        let mut f = self.diel_film(c, cos, c.eta) * c.r_trans;
        if c.r_opaque > 0.0 {
            f += self.diel_film(c, cos, c.eta_r) * c.r_opaque;
        }
        f
    }

    fn trans_fresnel(&self, c: &Ctx, cos: f32) -> Rgb {
        if !self.film_on() {
            return Rgb::gray(1.0 - dielectric(cos, c.eta));
        }
        (Rgb::WHITE - self.diel_film(c, cos, c.eta)).non_negative()
    }

    fn metal_fresnel(&self, c: &Ctx, cos: f32) -> Rgb {
        let f = self.f82.eval(cos);
        if !self.film_on() {
            return f;
        }
        let fl = &self.film;
        let a = film_conductor(cos, c.film_n2, fl.metal_n, fl.metal_k, fl.d);
        f + (a - f) * fl.weight
    }

    fn film_delta(&self, c: &Ctx, mu: f32, eta: f32) -> Rgb {
        let delta = |cos: f32| self.diel_film(c, cos, eta) - Rgb::gray(dielectric(cos, eta));
        if self.spec_delta {
            return delta(mu);
        }
        let e1 = tables().cond(mu, self.spec.alpha_eff()).clamp(0.0, 1.0);
        let mut sum = Rgb::BLACK;
        for u in FILM_QUAD {
            sum += delta(c.wo.dot(self.spec.sample_visible(c.wo, u)).clamp(0.0, 1.0));
        }
        sum * (0.25 * e1)
    }

    /// Geometric opacity for stochastic pass-through.
    pub fn opacity(&self) -> f32 {
        self.opacity
    }

    /// True when every lobe is a delta lobe, so light sampling can be skipped.
    pub fn is_delta_only(&self) -> bool {
        let diffuse = (1.0 - self.metalness) * (1.0 - self.trans_weight) * self.rho.max_element() > 0.0;
        let rough_spec = !self.spec_delta;
        let rough_coat = self.coat_weight > 0.0 && !self.coat_delta;
        !(self.fuzz_weight > 0.0 || diffuse || rough_spec || rough_coat)
    }

    /// Emitted radiance toward `wo`, attenuated by coat and fuzz; front side only unless thin-walled.
    pub fn emission(&self, wo: Vec3) -> Rgb {
        if self.emission.is_black() {
            return Rgb::BLACK;
        }
        match self.prepare(wo) {
            Some(c) if c.front || self.thin => self.emission * c.above,
            _ => Rgb::BLACK,
        }
    }

    /// Directional albedo toward `wo` (energy, colour included), for denoiser guides.
    pub fn albedo(&self, wo: Vec3) -> Rgb {
        match self.prepare(wo) {
            Some(c) => {
                let mut s = Rgb::BLACK;
                for i in 0..N {
                    s += c.w[i] * c.a[i];
                }
                s.non_negative()
            }
            None => Rgb::BLACK,
        }
    }

    /// BSDF times the cosine at `wi`, and the pdf of sampling `wi`, over all non-delta lobes.
    pub fn eval(&self, wo: Vec3, wi: Vec3) -> (Rgb, f32) {
        match self.prepare(wo) {
            Some(c) => self.eval_ctx(&c, wi),
            None => (Rgb::BLACK, 0.0),
        }
    }

    /// Pdf of sampling `wi` given `wo`, summed over all non-delta lobes with their selection probabilities.
    pub fn pdf(&self, wo: Vec3, wi: Vec3) -> f32 {
        self.eval(wo, wi).1
    }

    /// Samples an incident direction: `u_lobe` picks the lobe, `u` the direction.
    #[allow(clippy::neg_cmp_op_on_partial_ord)]
    pub fn sample(&self, wo: Vec3, u_lobe: f32, u: Vec2) -> Option<BsdfSample> {
        let c = self.prepare(wo)?;
        let (i, ur) = pick(&c.sel, u_lobe)?;
        let u = unit2(u);
        if c.delta[i] {
            let (wl, f, trans) = self.sample_delta(&c, i)?;
            let wi = c.frame.to_world(wl).try_normalize()?;
            let side = c.ng.dot(wi);
            if (trans && side >= 0.0) || (!trans && side <= 0.0) {
                return None;
            }
            let p = c.sel[i];
            let weight = c.w[i] * f / p;
            if !weight.is_finite() || weight.is_black() {
                return None;
            }
            let side_flag = if trans { LobeFlags::TRANSMISSION } else { LobeFlags::REFLECTION };
            let eta = if trans && !self.thin { c.eta } else { 1.0 };
            return Some(BsdfSample {
                wi,
                value: weight * p,
                weight,
                pdf: p,
                flags: LobeFlags::SPECULAR | side_flag,
                eta,
            });
        }
        let wl = self.sample_lobe(&c, i, ur, u)?;
        let tir_ok = i == SPEC_T && !self.thin && wl.z > 0.0;
        if !tir_ok && ((i == SPEC_T && !(wl.z < 0.0)) || (i != SPEC_T && !(wl.z > 0.0))) {
            return None;
        }
        let wi = c.frame.to_world(wl).try_normalize()?;
        let (value, pdf) = self.eval_ctx(&c, wi);
        if !(pdf > 0.0) || !pdf.is_finite() || !value.is_finite() || value.is_black() {
            return None;
        }
        let trans = c.ng.dot(wi) < 0.0;
        let kind = if i == DIFFUSE { LobeFlags::DIFFUSE } else { LobeFlags::GLOSSY };
        let side_flag = if trans { LobeFlags::TRANSMISSION } else { LobeFlags::REFLECTION };
        let eta = if trans && !self.thin { c.eta } else { 1.0 };
        Some(BsdfSample { wi, value, weight: value / pdf, pdf, flags: kind | side_flag, eta })
    }

    fn diel(&self, mu: f32, g: &Ggx, eta: f32) -> (f32, f32) {
        tables().diel(mu, g.alpha_eff(), eta)
    }

    #[allow(clippy::neg_cmp_op_on_partial_ord)]
    fn prepare(&self, wo_w: Vec3) -> Option<Ctx> {
        let wo_w = wo_w.try_normalize()?;
        let side = self.ng.dot(wo_w);
        if !(side.abs() > 1e-9) {
            return None;
        }
        let front = side > 0.0;
        let interior = !front && self.trans_weight > 0.0 && !self.thin;
        let (ng, mut ns) = if front { (self.ng, self.ns) } else { (-self.ng, -self.ns) };
        let cn = ns.dot(wo_w);
        if cn < BEND {
            ns = (ns + wo_w * (BEND - cn)).normalize_or(ng);
        }
        let frame = Frame::from_normal_tangent(ns, self.tangent);
        let wl = frame.to_local(wo_w);
        let wo = Vec3::new(wl.x, wl.y, wl.z.max(1e-4)).normalize_or(Vec3::Z);
        let mu = wo.z;
        let t = tables();
        let mut c = Ctx {
            frame,
            ng,
            wo,
            eta: 1.0,
            eta_r: 1.0,
            film_n2: if interior { self.film.n2_ext * self.eta_back } else { self.film.n2_front },
            r_opaque: 0.0,
            r_trans: 0.0,
            front,
            w: [Rgb::BLACK; N],
            a: [Rgb::BLACK; N],
            sel: [0.0; N],
            delta: [false; N],
            e_o: 1.0,
            ms_p: 0.0,
            above: Rgb::WHITE,
        };
        c.delta[COAT] = self.coat_delta;
        c.delta[METAL] = self.spec_delta;
        c.delta[SPEC_R] = self.spec_delta;
        if interior {
            c.eta = self.eta_back;
            c.eta_r = self.eta_back;
            c.delta[SPEC_T] = self.spec_delta || (c.eta - 1.0).abs() < ETA_PASS;
            let (er, et) = self.interface_albedo(&c, mu);
            let norm = 1.0 / (er + et).max(1e-4);
            c.r_trans = norm;
            c.w[SPEC_R] = Rgb::WHITE;
            c.a[SPEC_R] = Rgb::gray(er * norm);
            c.w[SPEC_T] = Rgb::gray(norm);
            c.a[SPEC_T] = Rgb::gray(et);
            if self.film_on() {
                let dt = self.film_delta(&c, mu, c.eta);
                c.a[SPEC_R] = ((Rgb::gray(er) + dt) * norm).non_negative();
                c.a[SPEC_T] = (Rgb::gray(et) - dt).non_negative();
            }
            c.above = Rgb::BLACK;
        } else {
            c.eta = self.eta_trans;
            c.eta_r = self.eta_front;
            c.delta[SPEC_T] = self.spec_delta || (!self.thin && (c.eta - 1.0).abs() < ETA_PASS);
            let mut fuzz_a = 1.0;
            if self.fuzz_weight > 0.0 {
                let e = t.sheen(mu, self.fuzz_r).clamp(0.0, 1.0);
                c.w[FUZZ] = self.fuzz_color * self.fuzz_weight;
                c.a[FUZZ] = Rgb::gray(e);
                fuzz_a = 1.0 - self.fuzz_weight * e;
            }
            let mut coat_a = Rgb::WHITE;
            let cw = self.coat_weight;
            if cw > 0.0 {
                let e = if self.coat_delta {
                    dielectric(mu, self.coat_eta)
                } else {
                    self.diel(mu, &self.coat, self.coat_eta).0
                };
                c.w[COAT] = Rgb::gray(fuzz_a * cw);
                c.a[COAT] = Rgb::gray(e);
                coat_a = Rgb::gray(1.0 - cw) + self.coat_color * (cw * (1.0 - e).max(0.0));
            }
            let above = coat_a * fuzz_a;
            c.above = above;
            if self.metalness > 0.0 {
                let e = if self.spec_delta { 1.0 } else { t.cond(mu, self.spec.alpha_eff()).clamp(0.0, 1.0) };
                c.e_o = e;
                c.ms_p = if self.spec_delta || 1.0 - self.e_avg < 1e-4 { 0.0 } else { 1.0 - e };
                c.w[METAL] = above * (self.metalness * self.spec_weight);
                c.a[METAL] = self.metal_fresnel(&c, mu) * e + self.f_ms * (1.0 - e);
            }
            let dw = above * (1.0 - self.metalness);
            if dw.max_element() > 0.0 {
                let tw = self.trans_weight;
                let (er, et) = self.interface_albedo(&c, mu);
                let norm = if self.thin && !self.spec_delta {
                    1.0 / t.cond(mu, self.spec.alpha_eff()).max(1e-4)
                } else {
                    1.0 / (er + et).max(1e-4)
                };
                let erf = if c.eta_r == c.eta {
                    er
                } else if self.spec_delta {
                    dielectric(mu, c.eta_r)
                } else {
                    self.diel(mu, &self.spec, c.eta_r).0
                };
                c.r_opaque = 1.0 - tw;
                c.r_trans = tw * norm;
                c.w[SPEC_R] = dw * self.spec_color;
                c.a[SPEC_R] = Rgb::gray(c.r_opaque * erf + c.r_trans * er);
                c.w[SPEC_T] = dw * self.trans_color * (tw * norm);
                c.a[SPEC_T] = Rgb::gray(et);
                c.w[DIFFUSE] = dw * ((1.0 - tw) * (1.0 - erf).max(0.0));
                c.a[DIFFUSE] = eon_albedo(self.rho, self.sigma, mu);
                if self.film_on() {
                    let dt = self.film_delta(&c, mu, c.eta);
                    let d_o = if c.eta_r == c.eta { dt } else { self.film_delta(&c, mu, c.eta_r) };
                    let rf = Rgb::gray(erf) + d_o;
                    c.a[SPEC_R] = ((rf * c.r_opaque) + (Rgb::gray(er) + dt) * c.r_trans).non_negative();
                    c.a[SPEC_T] = (Rgb::gray(et) - dt).non_negative();
                    c.w[DIFFUSE] = dw * ((Rgb::WHITE - rf).non_negative() * (1.0 - tw));
                }
            }
        }
        let mut total = 0.0;
        for i in 0..N {
            let l = (c.w[i] * c.a[i]).luminance();
            c.sel[i] = if l.is_finite() && l > 0.0 { l } else { 0.0 };
            total += c.sel[i];
        }
        if total > 0.0 && total.is_finite() {
            for s in c.sel.iter_mut() {
                *s /= total;
            }
        } else {
            c.sel = [0.0; N];
        }
        Some(c)
    }

    fn interface_albedo(&self, c: &Ctx, mu: f32) -> (f32, f32) {
        let eta = c.eta;
        if self.spec_delta {
            let f = dielectric(mu, eta);
            return (f, 1.0 - f);
        }
        let er = self.diel(mu, &self.spec, eta).0;
        if c.delta[SPEC_T] {
            return (er, (1.0 - er).max(0.0));
        }
        if self.thin {
            let e1 = tables().cond(mu, self.spec.alpha_eff());
            return (er, (e1 - er).max(0.0));
        }
        let (er, et) = self.diel(mu, &self.spec, eta);
        (er, et)
    }

    fn eval_ctx(&self, c: &Ctx, wi_w: Vec3) -> (Rgb, f32) {
        let wi_w = match wi_w.try_normalize() {
            Some(v) => v,
            None => return (Rgb::BLACK, 0.0),
        };
        let wi = c.frame.to_local(wi_w);
        let geo_refl = c.ng.dot(wi_w) > 0.0;
        let mut value = Rgb::BLACK;
        let mut pdf = 0.0;
        for i in 0..N {
            if c.delta[i] || c.sel[i] <= 0.0 {
                continue;
            }
            let ok = if i == SPEC_T { !geo_refl && wi.z < 0.0 } else { geo_refl && wi.z > 0.0 };
            if !ok {
                continue;
            }
            let (v, p) = self.eval_lobe(c, i, wi);
            value += c.w[i] * v;
            pdf += c.sel[i] * p;
        }
        if geo_refl && wi.z > 0.0 && !self.thin && !c.delta[SPEC_T] && c.sel[SPEC_T] > 0.0 {
            if let Some((_, p, ch)) = self.spec.reflection(c.wo, wi) {
                if (1.0 - ch * ch) >= c.eta * c.eta {
                    pdf += c.sel[SPEC_T] * p;
                }
            }
        }
        if value.is_finite() && pdf.is_finite() {
            (value.non_negative(), pdf.max(0.0))
        } else {
            (Rgb::BLACK, 0.0)
        }
    }

    fn eval_lobe(&self, c: &Ctx, i: usize, wi: Vec3) -> (Rgb, f32) {
        let wo = c.wo;
        let none = (Rgb::BLACK, 0.0);
        match i {
            FUZZ => (Rgb::gray(sheen_eval(self.fuzz_r, wo, wi)), uniform_hemisphere_pdf()),
            COAT => match self.coat.reflection(wo, wi) {
                Some((core, pdf, ch)) => (Rgb::gray(core * dielectric(ch, self.coat_eta)), pdf),
                None => none,
            },
            METAL => {
                let mut v = Rgb::BLACK;
                let mut p = 0.0;
                if let Some((core, pdf, ch)) = self.spec.reflection(wo, wi) {
                    v = self.metal_fresnel(c, ch) * core;
                    p = (1.0 - c.ms_p) * pdf;
                }
                if c.ms_p > 0.0 {
                    let ei = tables().cond(wi.z, self.spec.alpha_eff()).clamp(0.0, 1.0);
                    let k = (1.0 - c.e_o) * (1.0 - ei) * INV_PI / (1.0 - self.e_avg);
                    v += self.f_ms * (k * wi.z);
                    p += c.ms_p * wi.z * INV_PI;
                }
                (v, p)
            }
            SPEC_R => match self.spec.reflection(wo, wi) {
                Some((core, pdf, ch)) if self.film_on() => (self.spec_fresnel_rgb(c, ch) * core, pdf),
                Some((core, pdf, ch)) => (Rgb::gray(core * spec_fresnel(c, ch)), pdf),
                None => none,
            },
            SPEC_T => {
                if self.thin {
                    match self.spec.reflection(wo, Vec3::new(wi.x, wi.y, -wi.z)) {
                        Some((core, pdf, ch)) if self.film_on() => (self.trans_fresnel(c, ch) * core, pdf),
                        Some((core, pdf, ch)) => (Rgb::gray(core * (1.0 - dielectric(ch, c.eta))), pdf),
                        None => none,
                    }
                } else {
                    match self.spec.transmission(wo, wi, c.eta) {
                        Some((core, pdf, ch)) if self.film_on() => {
                            (self.trans_fresnel(c, ch) * (core / (c.eta * c.eta)), pdf)
                        }
                        Some((core, pdf, ch)) => {
                            let f = 1.0 - dielectric(ch, c.eta);
                            (Rgb::gray(core * f / (c.eta * c.eta)), pdf)
                        }
                        None => none,
                    }
                }
            }
            _ => (eon_eval(self.rho, self.sigma, wo, wi), wi.z.max(0.0) * INV_PI),
        }
    }

    fn sample_lobe(&self, c: &Ctx, i: usize, ur: f32, u: Vec2) -> Option<Vec3> {
        let wo = c.wo;
        match i {
            FUZZ => Some(uniform_hemisphere(u)),
            COAT => Some(reflect(wo, self.coat.sample_visible(wo, u))),
            METAL => {
                if ur < c.ms_p {
                    Some(cosine_hemisphere(u))
                } else {
                    Some(reflect(wo, self.spec.sample_visible(wo, u)))
                }
            }
            SPEC_R => Some(reflect(wo, self.spec.sample_visible(wo, u))),
            SPEC_T => {
                let m = self.spec.sample_visible(wo, u);
                if self.thin {
                    let r = reflect(wo, m);
                    Some(Vec3::new(r.x, r.y, -r.z))
                } else {
                    match refract(wo, m, c.eta) {
                        Some(w) if w.z < 0.0 => Some(w),
                        Some(_) => None,
                        None => Some(reflect(wo, m)).filter(|r| r.z > 0.0),
                    }
                }
            }
            _ => Some(cosine_hemisphere(u)),
        }
    }

    fn sample_delta(&self, c: &Ctx, i: usize) -> Option<(Vec3, Rgb, bool)> {
        let wo = c.wo;
        let mirror = Vec3::new(-wo.x, -wo.y, wo.z);
        match i {
            COAT => Some((mirror, Rgb::gray(dielectric(wo.z, self.coat_eta)), false)),
            METAL => Some((mirror, self.metal_fresnel(c, wo.z), false)),
            SPEC_R => Some((mirror, self.spec_fresnel_rgb(c, wo.z), false)),
            SPEC_T => {
                let f = 1.0 - dielectric(wo.z, c.eta);
                let fc = if self.film_on() { self.trans_fresnel(c, wo.z) } else { Rgb::gray(f) };
                if self.thin || (c.eta - 1.0).abs() < ETA_PASS {
                    Some((-wo, fc, true))
                } else {
                    let wt = refract(wo, Vec3::Z, c.eta)?;
                    let fc = if self.film_on() { fc / (c.eta * c.eta) } else { Rgb::gray(f / (c.eta * c.eta)) };
                    Some((wt, fc, true))
                }
            }
            _ => None,
        }
    }
}
