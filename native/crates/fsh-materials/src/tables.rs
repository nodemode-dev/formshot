use std::sync::OnceLock;

use fsh_core::math::TWO_PI;
use fsh_core::sampling::uniform_hemisphere;
use fsh_core::{Vec2, Vec3};

use crate::fresnel::{dielectric, reflect, refract};
use crate::ggx::Ggx;
use crate::lobes::{sheen_eval, SHEEN_R_MIN};

const NM: usize = 32;
const NR: usize = 32;
const NX: usize = 16;
const NS: usize = 16;
const XMAX: f32 = 0.6;
const COND_GRID: usize = 32;
const DIEL_GRID: usize = 16;
const SHEEN_GRID: usize = 32;
const AVG_STEPS: usize = 256;

pub(crate) struct Tables {
    cond: Vec<f32>,
    cond_avg: Vec<f32>,
    diel: Vec<[f32; 2]>,
    sheen: Vec<f32>,
}

static TABLES: OnceLock<Tables> = OnceLock::new();

/// Builds the energy-compensation tables now instead of at the first shading call.
pub fn warm_up() {
    let _ = tables();
}

pub(crate) fn tables() -> &'static Tables {
    TABLES.get_or_init(build)
}

/// The precomputed energy-compensation tables as plain data, built on first use.
///
/// Every axis is uniform on [0, 1] and looked up with clamped linear interpolation between neighbouring entries:
/// `mu` (cosine to the normal) has `mu_count` entries at `j / (mu_count - 1)`; roughness rows are indexed by
/// `sqrt(alpha)` at `i / (roughness_count - 1)`; dielectric eta steps are indexed by `x / eta_x_max` at
/// `k / (eta_count - 1)`, with `x = (eta - 1) / (eta + 1)` on side 0 (eta >= 1) and `(1 - eta) / (1 + eta)` on side 1;
/// sheen rows are indexed by the fuzz roughness at `i / (sheen_count - 1)`.
#[derive(Clone, Copy, Debug)]
pub struct EnergyTables {
    /// Entries along the cosine axis of every table.
    pub mu_count: usize,
    /// Roughness rows of the conductor and dielectric tables.
    pub roughness_count: usize,
    /// Eta steps per side of the dielectric table.
    pub eta_count: usize,
    /// Roughness rows of the sheen table.
    pub sheen_count: usize,
    /// Largest `x = |eta - 1| / (eta + 1)` covered by the dielectric table.
    pub eta_x_max: f32,
    /// Smallest fuzz roughness the sheen lobe uses.
    pub sheen_r_min: f32,
    /// GGX directional albedo with a white Fresnel, `[roughness][mu]`.
    pub cond: &'static [f32],
    /// Cosine-weighted average of each `cond` row, `[roughness]`.
    pub cond_avg: &'static [f32],
    /// Dielectric reflection and transmission albedo, `[side][eta][roughness][mu]` pairs `[E_R, E_T]`.
    pub diel: &'static [[f32; 2]],
    /// Sheen directional albedo, `[fuzz roughness][mu]`.
    pub sheen: &'static [f32],
}

/// Builds (once) and returns the energy-compensation tables used by `Bsdf`, for upload to other engines.
pub fn energy_tables() -> EnergyTables {
    let t = tables();
    EnergyTables {
        mu_count: NM,
        roughness_count: NR,
        eta_count: NX,
        sheen_count: NS,
        eta_x_max: XMAX,
        sheen_r_min: SHEEN_R_MIN,
        cond: &t.cond,
        cond_avg: &t.cond_avg,
        diel: &t.diel,
        sheen: &t.sheen,
    }
}

fn mu_at(j: usize) -> f32 {
    (j as f32 / (NM - 1) as f32).max(1e-3)
}

fn alpha_at(i: usize) -> f32 {
    let r = i as f32 / (NR - 1) as f32;
    r * r
}

fn eta_at(side: usize, k: usize) -> f32 {
    let x = XMAX * k as f32 / (NX - 1) as f32;
    let e = (1.0 + x) / (1.0 - x);
    if side == 0 {
        e
    } else {
        1.0 / e
    }
}

fn integrate_ggx(alpha: f32, mu: f32, eta: Option<f32>, n: usize) -> [f32; 2] {
    let g = Ggx::iso(alpha);
    let wo = Vec3::new((1.0 - mu * mu).max(0.0).sqrt(), 0.0, mu);
    let g1o = g.g1(wo);
    if g1o <= 0.0 {
        return [0.0, 0.0];
    }
    let mut er = 0.0f64;
    let mut et = 0.0f64;
    for a in 0..n {
        for b in 0..n {
            let u = Vec2::new((a as f32 + 0.5) / n as f32, (b as f32 + 0.5) / n as f32);
            let m = g.sample_visible(wo, u);
            let c = wo.dot(m);
            if c <= 0.0 {
                continue;
            }
            let f = match eta {
                Some(e) => dielectric(c, e),
                None => 1.0,
            };
            let wi = reflect(wo, m);
            if wi.z > 0.0 {
                er += (f * g.g2(wo, wi) / g1o) as f64;
            }
            if let Some(e) = eta {
                if f < 1.0 {
                    if let Some(wt) = refract(wo, m, e) {
                        if wt.z < 0.0 {
                            et += ((1.0 - f) * g.g2(wo, wt) / g1o) as f64;
                        }
                    }
                }
            }
        }
    }
    let inv = 1.0 / (n * n) as f64;
    [(er * inv) as f32, (et * inv) as f32]
}

fn diel_chunk(ci: usize, chunk: &mut [[f32; 2]]) {
    let eta = eta_at(ci / NX, ci % NX);
    for i in 0..NR {
        for j in 0..NM {
            chunk[i * NM + j] = integrate_ggx(alpha_at(i), mu_at(j), Some(eta), DIEL_GRID);
        }
    }
}

#[cfg(target_arch = "wasm32")]
fn fill_diel(diel: &mut [[f32; 2]]) {
    for (ci, chunk) in diel.chunks_mut(NR * NM).enumerate() {
        diel_chunk(ci, chunk);
    }
}

#[cfg(not(target_arch = "wasm32"))]
type DielGroup<'a> = Vec<(usize, &'a mut [[f32; 2]])>;

#[cfg(not(target_arch = "wasm32"))]
fn fill_diel(diel: &mut [[f32; 2]]) {
    let workers = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(1).clamp(1, 8);
    let mut groups: Vec<DielGroup<'_>> = (0..workers).map(|_| Vec::new()).collect();
    for (ci, chunk) in diel.chunks_mut(NR * NM).enumerate() {
        groups[ci % workers].push((ci, chunk));
    }
    std::thread::scope(|scope| {
        for group in groups {
            scope.spawn(move || {
                for (ci, chunk) in group {
                    diel_chunk(ci, chunk);
                }
            });
        }
    });
}

fn build() -> Tables {
    let mut cond = vec![0.0f32; NR * NM];
    for i in 0..NR {
        for j in 0..NM {
            cond[i * NM + j] = integrate_ggx(alpha_at(i), mu_at(j), None, COND_GRID)[0];
        }
    }
    let mut cond_avg = vec![0.0f32; NR];
    for (i, avg) in cond_avg.iter_mut().enumerate() {
        let mut s = 0.0f64;
        for k in 0..AVG_STEPS {
            let mu = (k as f32 + 0.5) / AVG_STEPS as f32;
            s += (2.0 * mu * lerp_row(&cond[i * NM..(i + 1) * NM], mu)) as f64;
        }
        *avg = (s / AVG_STEPS as f64) as f32;
    }
    let mut diel = vec![[0.0f32; 2]; 2 * NX * NR * NM];
    fill_diel(&mut diel);
    let mut sheen = vec![0.0f32; NS * NM];
    for i in 0..NS {
        let r = (i as f32 / (NS - 1) as f32).max(SHEEN_R_MIN);
        for j in 0..NM {
            let mu = mu_at(j);
            let wo = Vec3::new((1.0 - mu * mu).max(0.0).sqrt(), 0.0, mu);
            let mut s = 0.0f64;
            for a in 0..SHEEN_GRID {
                for b in 0..SHEEN_GRID {
                    let u = Vec2::new(
                        (a as f32 + 0.5) / SHEEN_GRID as f32,
                        (b as f32 + 0.5) / SHEEN_GRID as f32,
                    );
                    s += (sheen_eval(r, wo, uniform_hemisphere(u)) * TWO_PI) as f64;
                }
            }
            sheen[i * NM + j] = (s / (SHEEN_GRID * SHEEN_GRID) as f64) as f32;
        }
    }
    Tables { cond, cond_avg, diel, sheen }
}

fn coord(v: f32, n: usize) -> (usize, usize, f32) {
    let f = if v.is_finite() { v.clamp(0.0, 1.0) } else { 0.0 } * (n - 1) as f32;
    let i = (f as usize).min(n - 2);
    (i, i + 1, f - i as f32)
}

fn lerp_row(row: &[f32], mu: f32) -> f32 {
    let (a, b, t) = coord(mu, NM);
    row[a] + (row[b] - row[a]) * t
}

impl Tables {
    pub fn cond(&self, mu: f32, alpha: f32) -> f32 {
        let (r0, r1, tr) = coord(alpha.max(0.0).sqrt(), NR);
        let a = lerp_row(&self.cond[r0 * NM..(r0 + 1) * NM], mu);
        let b = lerp_row(&self.cond[r1 * NM..(r1 + 1) * NM], mu);
        a + (b - a) * tr
    }

    pub fn cond_avg(&self, alpha: f32) -> f32 {
        let (r0, r1, tr) = coord(alpha.max(0.0).sqrt(), NR);
        self.cond_avg[r0] + (self.cond_avg[r1] - self.cond_avg[r0]) * tr
    }

    pub fn diel(&self, mu: f32, alpha: f32, eta: f32) -> (f32, f32) {
        let (side, x) = if eta >= 1.0 { (0, (eta - 1.0) / (eta + 1.0)) } else { (1, (1.0 - eta) / (1.0 + eta)) };
        let (k0, k1, tk) = coord(x / XMAX, NX);
        let (r0, r1, tr) = coord(alpha.max(0.0).sqrt(), NR);
        let (m0, m1, tm) = coord(mu, NM);
        let at = |k: usize, i: usize| {
            let base = ((side * NX + k) * NR + i) * NM;
            let a = self.diel[base + m0];
            let b = self.diel[base + m1];
            [a[0] + (b[0] - a[0]) * tm, a[1] + (b[1] - a[1]) * tm]
        };
        let mix = |p: [f32; 2], q: [f32; 2], t: f32| [p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t];
        let v = mix(mix(at(k0, r0), at(k0, r1), tr), mix(at(k1, r0), at(k1, r1), tr), tk);
        (v[0].max(0.0), v[1].max(0.0))
    }

    pub fn sheen(&self, mu: f32, r: f32) -> f32 {
        let (r0, r1, tr) = coord(r, NS);
        let a = lerp_row(&self.sheen[r0 * NM..(r0 + 1) * NM], mu);
        let b = lerp_row(&self.sheen[r1 * NM..(r1 + 1) * NM], mu);
        a + (b - a) * tr
    }
}
