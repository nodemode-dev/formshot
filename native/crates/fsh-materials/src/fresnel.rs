use fsh_core::{Rgb, Vec3};

pub(crate) fn dielectric(cos_i: f32, eta: f32) -> f32 {
    let ci = cos_i.clamp(0.0, 1.0);
    let s2t = (1.0 - ci * ci) / (eta * eta);
    if s2t >= 1.0 {
        return 1.0;
    }
    let ct = (1.0 - s2t).max(0.0).sqrt();
    let rs = (ci - eta * ct) / (ci + eta * ct);
    let rp = (eta * ci - ct) / (eta * ci + ct);
    let f = 0.5 * (rs * rs + rp * rp);
    if f.is_finite() {
        f.clamp(0.0, 1.0)
    } else {
        1.0
    }
}

pub(crate) fn refract(wo: Vec3, n: Vec3, eta: f32) -> Option<Vec3> {
    let ci = wo.dot(n);
    let s2t = (1.0 - ci * ci).max(0.0) / (eta * eta);
    if s2t >= 1.0 {
        return None;
    }
    let ct = (1.0 - s2t).sqrt();
    (-wo / eta + n * (ci / eta - ct)).try_normalize()
}

pub(crate) fn reflect(wo: Vec3, n: Vec3) -> Vec3 {
    n * (2.0 * wo.dot(n)) - wo
}

pub(crate) fn eta_from_weight(eta: f32, weight: f32) -> f32 {
    if (eta - 1.0).abs() < 1e-6 {
        return 1.0;
    }
    let e = if eta >= 1.0 { eta } else { 1.0 / eta };
    let r = (e - 1.0) / (e + 1.0);
    let s = (r * r * weight).clamp(0.0, 0.36).sqrt();
    let e2 = ((1.0 + s) / (1.0 - s)).clamp(1.0, 4.0);
    if eta >= 1.0 {
        e2
    } else {
        1.0 / e2
    }
}

const MU_BAR: f32 = 1.0 / 7.0;

#[derive(Clone, Copy, Debug)]
pub(crate) struct F82 {
    pub f0: Rgb,
    pub b: Rgb,
}

impl F82 {
    pub fn new(f0: Rgb, tint: Rgb) -> Self {
        let fs = f0 + (Rgb::WHITE - f0) * (1.0 - MU_BAR).powi(5);
        let b = fs * (Rgb::WHITE - tint) / (MU_BAR * (1.0 - MU_BAR).powi(6));
        Self { f0, b }
    }

    pub fn eval(&self, mu: f32) -> Rgb {
        let mu = mu.clamp(0.0, 1.0);
        let m = 1.0 - mu;
        let m5 = m * m * m * m * m;
        (self.f0 + (Rgb::WHITE - self.f0) * m5 - self.b * (mu * m5 * m)).clamp(0.0, 1.0)
    }

    pub fn average(&self) -> Rgb {
        (self.f0 + (Rgb::WHITE - self.f0) * (1.0 / 21.0) - self.b * (1.0 / 126.0)).clamp(0.0, 1.0)
    }
}
