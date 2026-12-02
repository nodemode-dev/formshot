use fsh_core::math::{INV_PI, PI};
use fsh_core::{Rgb, Vec3};

const FON_C1: f32 = 0.5 - 2.0 / (3.0 * PI);
const FON_C2: f32 = 2.0 / 3.0 - 28.0 / (15.0 * PI);
const EON_EPS: f32 = 1e-7;
pub(crate) const SHEEN_R_MIN: f32 = 0.07;

pub(crate) fn fon_albedo(mu: f32, sigma: f32) -> f32 {
    let mu = mu.clamp(1e-4, 1.0);
    let a = 1.0 / (1.0 + FON_C1 * sigma);
    let b = sigma * a;
    let si = (1.0 - mu * mu).max(0.0).sqrt();
    let g = si * (mu.acos() - si * mu) + (2.0 / 3.0) * ((si / mu) * (1.0 - si * si * si) - si);
    a + b * INV_PI * g
}

fn fon_average(sigma: f32) -> f32 {
    (1.0 + FON_C2 * sigma) / (1.0 + FON_C1 * sigma)
}

fn eon_rho_ms(rho: Rgb, avg: f32) -> Rgb {
    (rho * rho * avg) / (Rgb::WHITE - rho * (1.0 - avg)).max(Rgb::splat(1e-6))
}

pub(crate) fn eon_eval(rho: Rgb, sigma: f32, wo: Vec3, wi: Vec3) -> Rgb {
    let (mo, mi) = (wo.z, wi.z);
    if mo <= 0.0 || mi <= 0.0 {
        return Rgb::BLACK;
    }
    let s = wi.dot(wo) - mi * mo;
    let s_over_t = if s > 0.0 { s / mi.max(mo) } else { s };
    let a = 1.0 / (1.0 + FON_C1 * sigma);
    let ss = rho * (INV_PI * a * (1.0 + sigma * s_over_t)).max(0.0);
    let avg = fon_average(sigma);
    let k = (1.0 - fon_albedo(mo, sigma)).max(EON_EPS) * (1.0 - fon_albedo(mi, sigma)).max(EON_EPS)
        / (1.0 - avg).max(EON_EPS);
    (ss + eon_rho_ms(rho, avg) * (INV_PI * k)) * mi
}

pub(crate) fn eon_albedo(rho: Rgb, sigma: f32, mu: f32) -> Rgb {
    let e = fon_albedo(mu, sigma);
    rho * e + eon_rho_ms(rho, fon_average(sigma)) * (1.0 - e).max(0.0)
}

pub(crate) fn sheen_eval(r: f32, wo: Vec3, wi: Vec3) -> f32 {
    if wo.z <= 0.0 || wi.z <= 0.0 {
        return 0.0;
    }
    let h = match (wo + wi).try_normalize() {
        Some(h) => h,
        None => return 0.0,
    };
    let inv = 1.0 / r.max(SHEEN_R_MIN);
    let sin2 = (1.0 - h.z * h.z).max(0.0);
    let d = (2.0 + inv) * sin2.powf(0.5 * inv) * (0.5 * INV_PI);
    let v = 1.0 / (4.0 * (wi.z + wo.z - wi.z * wo.z)).max(1e-6);
    d * v * wi.z
}
