use std::f64::consts::PI;

use fsh_core::{Rgb, Vec3};
use fsh_scene::{Sky, SCENE_UNITS_PER_NIT};

use crate::hosek_data::{LIMB, SKY_CONFIG, SKY_RADIANCE, SOLAR};

const BANDS: usize = 11;
const FIRST_BAND_NM: f64 = 320.0;
const BAND_STEP_NM: f64 = 40.0;
const LUMINOUS_EFFICACY: f64 = 683.0;
const MODEL_SUN_RADIUS: f64 = 0.51 * PI / 180.0 * 0.5;
const SOLAR_PIECES: usize = 45;
const SOLAR_ORDER: usize = 4;
const XYZ_TO_ACESCG: [[f64; 3]; 3] = [
    [1.641_023_379_7, -0.324_803_294_2, -0.236_424_695_2],
    [-0.663_662_858_7, 1.615_331_591_7, 0.016_756_347_7],
    [0.011_721_894_3, -0.008_284_442_0, 0.988_394_858_5],
];
const TWILIGHT_DEG: [f64; 2] = [-6.0, -12.0];
const TWILIGHT_LUX: [f64; 2] = [2.75, 0.008];
const NIGHT_DEG: f64 = -18.0;
const OZONE_CROSS_SECTION: [f64; BANDS] =
    [0.0, 0.0, 1.2e-23, 1.12e-22, 6.84e-22, 1.82e-21, 3.94e-21, 5.11e-21, 2.96e-21, 1.36e-21, 6.1e-22];
const OZONE_COLUMN: f64 = 300.0 * 2.687e16;
const TWILIGHT_OZONE_AIR_MASS: f64 = 40.0;
const DOME_ROWS: usize = 64;
const DOME_COLS: usize = 192;

/// Limb darkening of the sun disc per ACEScg channel: polynomials in mu (the cosine at the solar surface),
/// normalised to a disc mean of 1. Neckel and Labs coefficients of the model's 11 bands, weighted by the
/// model's extraterrestrial solar spectrum and projected through the CIE 1931 observer to ACEScg.
pub const SUN_LIMB: [[f32; 6]; 3] = [
    [0.367_276_97, 1.639_410_6, -2.113_332_5, 2.700_450_2, -1.937_169_4, 0.566_971_8],
    [0.323_865_95, 1.659_805_3, -1.872_926_6, 2.205_946_7, -1.480_433_8, 0.410_059_3],
    [0.229_788_75, 1.641_028_8, -1.322_827_9, 1.432_487_6, -0.913_690_87, 0.242_111_06],
];

/// Relative radiance of a limb-darkened sun disc toward a direction whose squared sine to the disc centre is
/// `sin2`, for a disc whose half angle has squared sine `sin2_half`; the disc mean is 1 in every channel.
pub fn sun_limb(sin2: f32, sin2_half: f32) -> Rgb {
    let x = (sin2 / sin2_half.max(1.0e-20)).min(1.0);
    let mu = (1.0 - x).max(0.0).sqrt();
    let p = |c: &[f32; 6]| ((((c[5] * mu + c[4]) * mu + c[3]) * mu + c[2]) * mu + c[1]) * mu + c[0];
    Rgb::new(p(&SUN_LIMB[0]), p(&SUN_LIMB[1]), p(&SUN_LIMB[2]))
}

fn gauss(x: f64, mu: f64, s1: f64, s2: f64) -> f64 {
    let t = (x - mu) / if x < mu { s1 } else { s2 };
    (-0.5 * t * t).exp()
}

fn cie_1931(l: f64) -> [f64; 3] {
    [
        1.056 * gauss(l, 599.8, 37.9, 31.0) + 0.362 * gauss(l, 442.0, 16.0, 26.7) - 0.065 * gauss(l, 501.1, 20.4, 26.2),
        0.821 * gauss(l, 568.8, 46.9, 40.5) + 0.286 * gauss(l, 530.9, 16.3, 31.1),
        1.217 * gauss(l, 437.0, 11.8, 36.0) + 0.681 * gauss(l, 459.0, 26.0, 13.8),
    ]
}

fn band_weights() -> [[f64; 3]; BANDS] {
    let mut xyz = [[0.0f64; 3]; BANDS];
    let step = 0.5;
    let n = ((BAND_STEP_NM * (BANDS - 1) as f64) / step) as usize;
    for i in 0..n {
        let l = FIRST_BAND_NM + (i as f64 + 0.5) * step;
        let c = cie_1931(l);
        let f = (l - FIRST_BAND_NM) / BAND_STEP_NM;
        let k = (f.floor() as usize).min(BANDS - 2);
        let t = f - k as f64;
        for (band, w) in [(k, 1.0 - t), (k + 1, t)] {
            for ch in 0..3 {
                xyz[band][ch] += w * c[ch] * step;
            }
        }
    }
    let scale = LUMINOUS_EFFICACY * SCENE_UNITS_PER_NIT as f64;
    let mut out = [[0.0f64; 3]; BANDS];
    for (o, v) in out.iter_mut().zip(xyz.iter()) {
        for (r, row) in XYZ_TO_ACESCG.iter().enumerate() {
            o[r] = (row[0] * v[0] + row[1] * v[1] + row[2] * v[2]) * scale;
        }
    }
    out
}

fn bernstein5(t: f64) -> [f64; 6] {
    let s = 1.0 - t;
    [s.powi(5), 5.0 * s.powi(4) * t, 10.0 * s.powi(3) * t * t, 10.0 * s * s * t.powi(3), 5.0 * s * t.powi(4), t.powi(5)]
}

fn cook<const N: usize>(data: &[f32], turbidity: f64, albedo: f64, elevation: f64) -> [f64; N] {
    let b = bernstein5((elevation / (PI * 0.5)).clamp(0.0, 1.0).cbrt());
    let t_int = (turbidity.floor() as usize).clamp(1, 10);
    let t_rem = (turbidity - t_int as f64).clamp(0.0, 1.0);
    let mut out = [0.0f64; N];
    let mut add = |albedo_index: usize, turb_index: usize, w: f64| {
        if w == 0.0 {
            return;
        }
        let base = albedo_index * N * 6 * 10 + turb_index * N * 6;
        for (i, o) in out.iter_mut().enumerate() {
            let mut v = 0.0;
            for (k, bk) in b.iter().enumerate() {
                v += bk * data[base + k * N + i] as f64;
            }
            *o += w * v;
        }
    };
    add(0, t_int - 1, (1.0 - albedo) * (1.0 - t_rem));
    add(1, t_int - 1, albedo * (1.0 - t_rem));
    if t_int < 10 {
        add(0, t_int, (1.0 - albedo) * t_rem);
        add(1, t_int, albedo * t_rem);
    }
    out
}

fn solar_band(band: usize, turb_index: usize, elevation: f64) -> f64 {
    let pos = (((2.0 * elevation / PI).cbrt() * SOLAR_PIECES as f64) as usize).min(SOLAR_PIECES - 1);
    let break_x = (pos as f64 / SOLAR_PIECES as f64).powi(3) * (PI * 0.5);
    let last = SOLAR_ORDER * SOLAR_PIECES * turb_index + SOLAR_ORDER * (pos + 1) - 1;
    let x = elevation - break_x;
    let mut x_exp = 1.0;
    let mut res = 0.0;
    for i in 0..SOLAR_ORDER {
        res += x_exp * SOLAR[band][last - i] as f64;
        x_exp *= x;
    }
    res
}

fn disc_above_horizon(elevation: f64, radius: f64) -> f64 {
    let x = (elevation / radius).clamp(-1.0, 1.0);
    if x.is_nan() {
        return 0.0;
    }
    1.0 - (x.acos() - x * (1.0 - x * x).sqrt()) / PI
}

fn twilight_fade(elevation: f64, horizon_lux: f64) -> f64 {
    let deg = elevation.to_degrees();
    if deg >= 0.0 {
        return 1.0;
    }
    if deg < NIGHT_DEG || horizon_lux.is_nan() || horizon_lux <= 0.0 {
        return 0.0;
    }
    let civil = (TWILIGHT_LUX[0] / horizon_lux).log10().min(0.0);
    let nautical = (TWILIGHT_LUX[1] / horizon_lux).log10().min(civil);
    let slope = (nautical - civil) / (TWILIGHT_DEG[1] - TWILIGHT_DEG[0]);
    let decades = if deg >= TWILIGHT_DEG[0] { civil * deg / TWILIGHT_DEG[0] } else { civil + slope * (deg - TWILIGHT_DEG[0]) };
    10f64.powf(decades)
}

/// Hosek and Wilkie's clear-sky model with their solar radiance function, evaluated spectrally in 11 bands
/// (320 to 720 nm) and integrated through the CIE 1931 observer to ACEScg scene units (nits times
/// `SCENE_UNITS_PER_NIT`). Directions are in the environment's local frame, +Y up.
#[derive(Clone, Debug)]
pub struct PhysicalSky {
    configs: [[f64; 9]; BANDS],
    radiances: [f64; BANDS],
    weights: [[f64; 3]; BANDS],
    sun_dir: [f64; 3],
    sun: Vec3,
    fade: f64,
    ground: Rgb,
    sun_normal: Rgb,
    sky_horizontal: Rgb,
}

impl PhysicalSky {
    /// Builds the model for `sky` (turbidity 1..10, ground albedo 0..1, sun elevation in radians; below the
    /// horizon the sky of elevation 0 fades through twilight and is black below -18 degrees).
    pub fn new(sky: &Sky) -> Self {
        let elevation = if sky.sun_elevation.is_finite() { (sky.sun_elevation as f64).clamp(-PI * 0.5, PI * 0.5) } else { 0.0 };
        let azimuth = if sky.sun_azimuth.is_finite() { sky.sun_azimuth as f64 } else { 0.0 };
        let turbidity = if sky.turbidity.is_finite() { (sky.turbidity as f64).clamp(1.0, 10.0) } else { 1.0 };
        let albedo = if sky.ground_albedo.is_finite() { (sky.ground_albedo as f64).clamp(0.0, 1.0) } else { 0.0 };
        let h = elevation.max(0.0);
        let mut configs = [[0.0f64; 9]; BANDS];
        let mut radiances = [0.0f64; BANDS];
        for k in 0..BANDS {
            configs[k] = cook::<9>(&SKY_CONFIG[k], turbidity, albedo, h);
            radiances[k] = cook::<1>(&SKY_RADIANCE[k], turbidity, albedo, h)[0];
        }
        let mut weights = band_weights();
        if elevation < 0.0 {
            let air_mass = TWILIGHT_OZONE_AIR_MASS * (elevation.to_degrees() / TWILIGHT_DEG[0]).min(1.0);
            for (w, sigma) in weights.iter_mut().zip(OZONE_CROSS_SECTION.iter()) {
                let t = (-sigma * OZONE_COLUMN * air_mass).exp();
                for c in w.iter_mut() {
                    *c *= t;
                }
            }
        }
        let (sa, ca) = azimuth.sin_cos();
        let (sh, ch) = h.sin_cos();
        let sun_dir = [sa * ch, sh, -ca * ch];
        let (se, ce) = elevation.sin_cos();
        let sun = Vec3::new((sa * ce) as f32, se as f32, (-ca * ce) as f32).normalize_or(Vec3::Y);
        let mut m = Self {
            configs,
            radiances,
            weights,
            sun_dir,
            sun,
            fade: 1.0,
            ground: Rgb::BLACK,
            sun_normal: Rgb::BLACK,
            sky_horizontal: Rgb::BLACK,
        };
        if elevation < 0.0 {
            let horizon_lux = m.dome_irradiance().luminance() as f64 / SCENE_UNITS_PER_NIT as f64;
            m.fade = twilight_fade(elevation, horizon_lux);
        }
        let visible = disc_above_horizon(elevation, (sky.sun_size.max(1.0e-4) as f64) * 0.5);
        if visible > 0.0 {
            m.sun_normal = m.solar_irradiance(turbidity, elevation.max(0.0)) * (sky.sun_intensity.max(0.0) * visible as f32);
        }
        m.sky_horizontal = m.dome_irradiance();
        let e = m.sky_horizontal + m.sun_normal * (elevation.max(0.0).sin() as f32);
        m.ground = e * (albedo / PI) as f32;
        m
    }

    fn solar_irradiance(&self, turbidity: f64, elevation: f64) -> Rgb {
        let mut turb_low = turbidity.floor() as usize - 1;
        let mut turb_frac = turbidity - (turb_low + 1) as f64;
        if turb_low >= 9 {
            turb_low = 8;
            turb_frac = 1.0;
        }
        let solid = 2.0 * PI * (1.0 - MODEL_SUN_RADIUS.cos());
        let mut c = [0.0f64; 3];
        for (k, (limb, w)) in LIMB.iter().zip(self.weights.iter()).enumerate() {
            let d = (1.0 - turb_frac) * solar_band(k, turb_low, elevation) + turb_frac * solar_band(k, turb_low + 1, elevation);
            let mean: f64 = limb.iter().enumerate().map(|(i, a)| 2.0 * *a as f64 / (i as f64 + 2.0)).sum();
            let e = d.max(0.0) * mean * solid;
            for (v, wc) in c.iter_mut().zip(w.iter()) {
                *v += wc * e;
            }
        }
        Rgb::new(c[0] as f32, c[1] as f32, c[2] as f32)
    }

    fn dome_irradiance(&self) -> Rgb {
        let mut e = [0.0f64; 3];
        for i in 0..DOME_ROWS {
            let u = (i as f64 + 0.5) / DOME_ROWS as f64;
            let ct = u.sqrt();
            let st = (1.0 - u).sqrt();
            for j in 0..DOME_COLS {
                let phi = (j as f64 + 0.5) / DOME_COLS as f64 * 2.0 * PI;
                let l = self.sky64([st * phi.cos(), ct, st * phi.sin()]);
                for c in 0..3 {
                    e[c] += l[c];
                }
            }
        }
        let k = PI / (DOME_ROWS * DOME_COLS) as f64;
        Rgb::new((e[0] * k) as f32, (e[1] * k) as f32, (e[2] * k) as f32)
    }

    fn sky64(&self, d: [f64; 3]) -> [f64; 3] {
        if self.fade <= 0.0 {
            return [0.0; 3];
        }
        let cos_t = d[1].max(0.0);
        let sqrt_cos_t = cos_t.sqrt();
        let cos_g = (d[0] * self.sun_dir[0] + d[1] * self.sun_dir[1] + d[2] * self.sun_dir[2]).clamp(-1.0, 1.0);
        let gamma = cos_g.acos();
        let cos2g = cos_g * cos_g;
        let mut out = [0.0f64; 3];
        for k in 0..BANDS {
            let c = &self.configs[k];
            let exp_m = (c[4] * gamma).exp();
            let b = 1.0 + c[8] * c[8] - 2.0 * c[8] * cos_g;
            let mie = (1.0 + cos2g) / (b * b.sqrt());
            let l = (1.0 + c[0] * (c[1] / (cos_t + 0.01)).exp())
                * (c[2] + c[3] * exp_m + c[5] * cos2g + c[6] * mie + c[7] * sqrt_cos_t)
                * self.radiances[k];
            for (o, w) in out.iter_mut().zip(self.weights[k].iter()) {
                *o += l * w;
            }
        }
        for o in out.iter_mut() {
            *o *= self.fade;
        }
        out
    }

    /// Radiance (ACEScg scene units) toward local direction `d`: the sky dome above the horizon, below it the
    /// ground of the sky's albedo lit by sky and sun. The sun disc is not included; see `sun`.
    pub fn radiance(&self, d: Vec3) -> Rgb {
        if d.y.is_nan() || d.y < 0.0 {
            return self.ground;
        }
        let l = self.sky64([d.x as f64, d.y as f64, d.z as f64]);
        Rgb::new(l[0] as f32, l[1] as f32, l[2] as f32).non_negative()
    }

    /// Direction toward the sun (local frame) and the solar irradiance on a surface facing it (ACEScg scene
    /// units, times `sun_intensity`); black when the sun is below the horizon.
    pub fn sun(&self) -> (Vec3, Rgb) {
        (self.sun, self.sun_normal)
    }

    /// Horizontal illuminance in lux from the sky dome and from the sun, for checks against measurements.
    pub fn horizontal_illuminance(&self) -> (f32, f32) {
        let sun = self.sun_normal.luminance() * self.sun.y.max(0.0);
        (self.sky_horizontal.luminance() / SCENE_UNITS_PER_NIT, sun / SCENE_UNITS_PER_NIT)
    }

    /// Exposure in stops (for `ImageStyle::exposure`) that makes a white horizontal diffuser under this sky
    /// and sun read 1; None for a black sky. A mid-grey then reads about 0.18.
    pub fn exposure(&self) -> Option<f32> {
        let (sky, sun) = self.horizontal_illuminance();
        let radiance = (sky + sun) * SCENE_UNITS_PER_NIT / std::f32::consts::PI;
        (radiance.is_finite() && radiance > 0.0).then(|| -radiance.log2())
    }
}
