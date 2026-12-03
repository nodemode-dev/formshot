use fsh_core::math::{smoothstep as smoothstep_f, INV_4PI, PI};
use fsh_core::{Rgb, Vec3};
use fsh_scene::Sky;

use crate::hosek::PhysicalSky;

const RAYLEIGH_TAU: [f32; 3] = [0.045, 0.098, 0.236];
const MIE_ALBEDO: f32 = 0.6;
const MIE_G: f32 = 0.76;
const MULTIPLE_SCATTER_GAIN: f32 = 1.8;
const TOP_IRRADIANCE: f32 = 5.0;

pub(crate) fn sun_direction(elevation: f32, azimuth: f32) -> Vec3 {
    let (se, ce) = elevation.sin_cos();
    let (sa, ca) = azimuth.sin_cos();
    Vec3::new(sa * ce, se, -ca * ce).normalize_or(Vec3::Y)
}

fn air_mass(cos_zenith: f32) -> f32 {
    let c = cos_zenith.clamp(0.0, 1.0);
    let z = c.acos().to_degrees().min(90.0);
    1.0 / (c + 0.50572 * (96.07995 - z).powf(-1.6364))
}

fn hg(cos: f32, g: f32) -> f32 {
    let d = (1.0 + g * g - 2.0 * g * cos).max(1.0e-6);
    (1.0 - g * g) * INV_4PI / (d * d.sqrt())
}

/// The sky a `Sky` asks for: the simple model or the physical one.
pub(crate) enum SkyModel {
    Simple(SimpleSky),
    Physical(Box<PhysicalSky>),
}

impl SkyModel {
    pub(crate) fn new(sky: &Sky) -> Self {
        if sky.is_physical() {
            Self::Physical(Box::new(PhysicalSky::new(sky)))
        } else {
            Self::Simple(SimpleSky::new(sky))
        }
    }

    /// Radiance (ACEScg) toward local direction `d`, without the sun disc.
    pub(crate) fn radiance(&self, d: Vec3) -> Rgb {
        match self {
            Self::Simple(m) => m.radiance(d),
            Self::Physical(m) => m.radiance(d),
        }
    }

    /// Direction toward the sun (local frame) and its irradiance in ACEScg.
    pub(crate) fn sun(&self, sky: &Sky) -> (Vec3, Rgb) {
        match self {
            Self::Simple(m) => m.sun(sky),
            Self::Physical(m) => m.sun(),
        }
    }

    /// True when the sun disc is limb-darkened.
    pub(crate) fn limb_darkened(&self) -> bool {
        matches!(self, Self::Physical(_))
    }
}

/// Single-scattering daylight sky with a multiple-scatter gain, evaluated in the environment's local frame.
pub(crate) struct SimpleSky {
    sun: Vec3,
    tau_r: [f32; 3],
    tau_m: f32,
    sun_trans: [f32; 3],
    ground: [f32; 3],
    ground_albedo: f32,
    sun_up: f32,
}

impl SimpleSky {
    pub(crate) fn new(sky: &Sky) -> Self {
        let sun = sun_direction(sky.sun_elevation, sky.sun_azimuth);
        let tau_m = (sky.turbidity.clamp(1.0, 10.0) - 1.0) * RAYLEIGH_TAU[1];
        let ms = air_mass(sun.y);
        let mut sun_trans = [0.0; 3];
        for (c, t) in sun_trans.iter_mut().enumerate() {
            *t = (-(RAYLEIGH_TAU[c] + tau_m) * ms).exp();
        }
        let sun_up = smoothstep_f(-0.03, 0.02, sun.y);
        let mut m = Self {
            sun,
            tau_r: RAYLEIGH_TAU,
            tau_m,
            sun_trans,
            ground: [0.0; 3],
            ground_albedo: sky.ground_albedo.clamp(0.0, 1.0),
            sun_up,
        };
        m.ground = m.horizontal_irradiance(sky);
        m
    }

    fn sky_srgb(&self, d: Vec3) -> [f32; 3] {
        let y = d.y.max(0.0);
        let cos_g = d.dot(self.sun).clamp(-1.0, 1.0);
        let pr = 3.0 / (16.0 * PI) * (1.0 + cos_g * cos_g);
        let pm = hg(cos_g, MIE_G);
        let mv = air_mass(y);
        let mut out = [0.0; 3];
        for (c, o) in out.iter_mut().enumerate() {
            let tm = self.tau_m * MIE_ALBEDO;
            let tau = self.tau_r[c] + self.tau_m;
            let scatter = (pr * self.tau_r[c] + pm * tm) / tau.max(1.0e-6);
            let path = 1.0 - (-tau * mv).exp();
            *o = TOP_IRRADIANCE * MULTIPLE_SCATTER_GAIN * scatter * path * self.sun_trans[c] * self.sun_up;
        }
        out
    }

    fn horizontal_irradiance(&self, sky: &Sky) -> [f32; 3] {
        let mut e = [0.0f32; 3];
        let (nt, np) = (24usize, 48usize);
        for i in 0..nt {
            let ct = (i as f32 + 0.5) / nt as f32;
            let st = (1.0 - ct * ct).max(0.0).sqrt();
            for j in 0..np {
                let phi = (j as f32 + 0.5) / np as f32 * 2.0 * PI;
                let d = Vec3::new(st * phi.cos(), ct, st * phi.sin());
                let l = self.sky_srgb(d);
                let w = ct * (2.0 * PI / (nt * np) as f32);
                for c in 0..3 {
                    e[c] += l[c] * w;
                }
            }
        }
        let s = self.sun_irradiance_srgb(sky);
        for c in 0..3 {
            e[c] += s[c] * self.sun.y.max(0.0);
        }
        e
    }

    fn sun_irradiance_srgb(&self, sky: &Sky) -> [f32; 3] {
        let k = TOP_IRRADIANCE * sky.sun_intensity.max(0.0) * self.sun_up;
        [k * self.sun_trans[0], k * self.sun_trans[1], k * self.sun_trans[2]]
    }

    /// Radiance of the sky (ACEScg) toward local direction `d`; below the horizon a lit ground of the sky's albedo.
    pub(crate) fn radiance(&self, d: Vec3) -> Rgb {
        let ground = [
            self.ground[0] * self.ground_albedo / PI,
            self.ground[1] * self.ground_albedo / PI,
            self.ground[2] * self.ground_albedo / PI,
        ];
        let s = self.sky_srgb(Vec3::new(d.x, d.y.max(0.0), d.z));
        let t = 0.5 + 0.5 * if d.y >= 0.0 { smoothstep_f(0.0, 0.015, d.y) } else { -smoothstep_f(0.0, 0.015, -d.y) };
        let c = [ground[0] + (s[0] - ground[0]) * t, ground[1] + (s[1] - ground[1]) * t, ground[2] + (s[2] - ground[2]) * t];
        Rgb::from_linear_srgb(c).non_negative()
    }

    /// Sun direction (toward the sun, local frame) and its irradiance in ACEScg.
    pub(crate) fn sun(&self, sky: &Sky) -> (Vec3, Rgb) {
        (self.sun, Rgb::from_linear_srgb(self.sun_irradiance_srgb(sky)).non_negative())
    }
}

/// Neutral studio sweep: a soft grey gradient, a broad overhead softbox and a narrow side strip.
pub(crate) fn studio_radiance(d: Vec3) -> Rgb {
    let y = d.y.clamp(-1.0, 1.0);
    let wall = if y >= 0.0 { 0.62 + (0.36 - 0.62) * smoothstep_f(0.0, 1.0, y) } else { 0.58 + (0.46 - 0.58) * smoothstep_f(0.0, 1.0, -y) };
    let seam = 0.6 + (wall - 0.6) * smoothstep_f(0.0, 0.06, y.abs());
    let mut v = seam;
    v += 2.2 * softbox(d, Vec3::new(0.0, 0.86, 0.51), 0.62, 0.42, 0.22);
    v += 1.2 * softbox(d, Vec3::new(-0.93, 0.3, -0.2), 0.12, 0.55, 0.3);
    Rgb::gray(v)
}

fn softbox(d: Vec3, centre: Vec3, half_w: f32, half_h: f32, soft: f32) -> f32 {
    let n = centre.normalize_or(Vec3::Y);
    let c = d.dot(n);
    if c <= 0.0 {
        return 0.0;
    }
    let side = Vec3::Y.cross(n).normalize_or(Vec3::X);
    let up = n.cross(side);
    let a = (d.dot(side) / c).abs() / half_w.max(1.0e-4);
    let b = (d.dot(up) / c).abs() / half_h.max(1.0e-4);
    let m = |x: f32| 1.0 - smoothstep_f(1.0 - soft, 1.0 + soft, x);
    m(a) * m(b)
}
