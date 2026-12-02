use fsh_core::math::{PI, TWO_PI};
use fsh_core::{Vec2, Vec3};

pub(crate) const ALPHA_DELTA: f32 = 1e-3;
const ALPHA_MIN: f32 = 1e-4;

#[derive(Clone, Copy, Debug)]
pub(crate) struct Ggx {
    pub ax: f32,
    pub ay: f32,
}

impl Ggx {
    pub fn iso(alpha: f32) -> Self {
        let a = alpha.max(ALPHA_MIN);
        Self { ax: a, ay: a }
    }

    pub fn from_roughness(roughness: f32, anisotropy: f32) -> (Self, bool) {
        let a2 = roughness * roughness;
        let k = 1.0 - anisotropy;
        let at = (a2 * (2.0 / (1.0 + k * k)).sqrt()).min(1.0);
        let ab = k * at;
        let delta = at.max(ab) < ALPHA_DELTA;
        (Self { ax: at.max(ALPHA_MIN), ay: ab.max(ALPHA_MIN) }, delta)
    }

    pub fn alpha_eff(&self) -> f32 {
        (0.5 * (self.ax * self.ax + self.ay * self.ay)).sqrt()
    }

    pub fn d(&self, m: Vec3) -> f32 {
        if m.z <= 0.0 {
            return 0.0;
        }
        let x = m.x / self.ax;
        let y = m.y / self.ay;
        let k = x * x + y * y + m.z * m.z;
        1.0 / (PI * self.ax * self.ay * k * k)
    }

    pub fn lambda(&self, w: Vec3) -> f32 {
        let z2 = w.z * w.z;
        if z2 < 1e-14 {
            return 1e7;
        }
        let t = (self.ax * self.ax * w.x * w.x + self.ay * self.ay * w.y * w.y) / z2;
        0.5 * t / ((1.0 + t).sqrt() + 1.0)
    }

    pub fn g1(&self, w: Vec3) -> f32 {
        1.0 / (1.0 + self.lambda(w))
    }

    pub fn g2(&self, wo: Vec3, wi: Vec3) -> f32 {
        1.0 / (1.0 + self.lambda(wo) + self.lambda(wi))
    }

    pub fn sample_visible(&self, wo: Vec3, u: Vec2) -> Vec3 {
        let vh = Vec3::new(self.ax * wo.x, self.ay * wo.y, wo.z.max(0.0)).normalize_or(Vec3::Z);
        let l2 = vh.x * vh.x + vh.y * vh.y;
        let t1 = if l2 > 1e-14 { Vec3::new(-vh.y, vh.x, 0.0) / l2.sqrt() } else { Vec3::X };
        let t2 = vh.cross(t1);
        let r = u.x.clamp(0.0, 1.0).sqrt();
        let phi = TWO_PI * u.y;
        let p1 = r * phi.cos();
        let mut p2 = r * phi.sin();
        let s = 0.5 * (1.0 + vh.z);
        p2 = (1.0 - s) * (1.0 - p1 * p1).max(0.0).sqrt() + s * p2;
        let nh = t1 * p1 + t2 * p2 + vh * (1.0 - p1 * p1 - p2 * p2).max(0.0).sqrt();
        Vec3::new(self.ax * nh.x, self.ay * nh.y, nh.z.max(1e-7)).normalize_or(Vec3::Z)
    }

    pub fn reflection(&self, wo: Vec3, wi: Vec3) -> Option<(f32, f32, f32)> {
        if wo.z <= 0.0 || wi.z <= 0.0 {
            return None;
        }
        let h = (wo + wi).try_normalize()?;
        let c = wo.dot(h);
        if c <= 0.0 {
            return None;
        }
        let d = self.d(h);
        let core = d * self.g2(wo, wi) / (4.0 * wo.z);
        let pdf = self.g1(wo) * d / (4.0 * wo.z);
        if core.is_finite() && pdf.is_finite() {
            Some((core, pdf, c))
        } else {
            None
        }
    }

    pub fn transmission(&self, wo: Vec3, wi: Vec3, eta: f32) -> Option<(f32, f32, f32)> {
        if wo.z <= 0.0 || wi.z >= 0.0 {
            return None;
        }
        let m = (wo + wi * eta).try_normalize()?;
        let m = if m.z < 0.0 { -m } else { m };
        let co = wo.dot(m);
        let ci = wi.dot(m);
        if co <= 0.0 || ci >= 0.0 {
            return None;
        }
        let s = ci + co / eta;
        let denom = s * s;
        if denom < 1e-12 {
            return None;
        }
        let d = self.d(m);
        let core = d * self.g2(wo, wi) * (-ci) * co / (wo.z * denom);
        let pdf = self.g1(wo) / wo.z * d * co * (-ci) / denom;
        if core.is_finite() && pdf.is_finite() {
            Some((core, pdf, co))
        } else {
            None
        }
    }
}
