use fsh_core::math::PI;
use fsh_core::sampler::hash3;
use fsh_core::{Rgb, Vec3};

/// Smallest cosine between a photon's surface normal and the gather point's for the photon to count.
const NORMAL_AGREE: f32 = 0.7;
/// Most hash buckets of one map.
const MAX_BUCKETS: usize = 1 << 22;

/// One stored photon in 32 bytes: where it landed, the geometric normal there and the direction it came from (unit,
/// away from the surface on its side), both as octahedral codes of 16 bits per axis, and its power in ACEScg
/// (already divided by the photons emitted).
#[derive(Clone, Copy, Debug, Default)]
pub(crate) struct Photon {
    pub p: Vec3,
    ng: u32,
    wi: u32,
    pub power: Rgb,
}

fn oct_encode(v: Vec3) -> u32 {
    let l1 = v.x.abs() + v.y.abs() + v.z.abs();
    if l1.is_nan() || l1 <= 0.0 {
        return oct_encode(Vec3::Z);
    }
    let (mut x, mut y) = (v.x / l1, v.y / l1);
    if v.z < 0.0 {
        let (ox, oy) = (x, y);
        x = (1.0 - oy.abs()) * ox.signum();
        y = (1.0 - ox.abs()) * oy.signum();
    }
    let q = |a: f32| ((a.clamp(-1.0, 1.0) * 0.5 + 0.5) * 65535.0).round() as u32;
    q(x) | (q(y) << 16)
}

fn oct_decode(c: u32) -> Vec3 {
    let x = (c & 0xffff) as f32 / 65535.0 * 2.0 - 1.0;
    let y = (c >> 16) as f32 / 65535.0 * 2.0 - 1.0;
    let z = 1.0 - x.abs() - y.abs();
    let t = (-z).max(0.0);
    let x = if x >= 0.0 { x - t } else { x + t };
    let y = if y >= 0.0 { y - t } else { y + t };
    Vec3::new(x, y, z).normalize_or(Vec3::Z)
}

impl Photon {
    /// A photon at `p` on a surface of geometric normal `ng`, come from unit direction `wi`, carrying `power`.
    pub(crate) fn new(p: Vec3, ng: Vec3, wi: Vec3, power: Rgb) -> Self {
        Self { p, ng: oct_encode(ng), wi: oct_encode(wi), power }
    }

    /// The direction the photon came from.
    pub(crate) fn wi(&self) -> Vec3 {
        oct_decode(self.wi)
    }
}

/// The photons of one pass in a hashed uniform grid of cells twice the gather radius wide, sorted by bucket, so a
/// gather visits at most eight buckets.
#[derive(Clone, Debug, Default)]
pub(crate) struct PhotonMap {
    photons: Vec<Photon>,
    start: Vec<u32>,
    mask: usize,
    inv_cell: f32,
    radius: f32,
    r2: f32,
    inv_area: f32,
}

fn cell(p: Vec3, inv_cell: f32) -> [i32; 3] {
    [(p.x * inv_cell).floor() as i32, (p.y * inv_cell).floor() as i32, (p.z * inv_cell).floor() as i32]
}

fn bucket(c: [i32; 3], mask: usize) -> usize {
    hash3(c[0] as u32, c[1] as u32, c[2] as u32) as usize & mask
}

impl PhotonMap {
    /// Sorts `photons` into the grid for gathers of `radius`; the order within a bucket is the order given.
    pub(crate) fn build(photons: Vec<Photon>, radius: f32) -> Self {
        let n = photons.len();
        let size = (n.max(1) * 2).next_power_of_two().min(MAX_BUCKETS);
        let mask = size - 1;
        let radius = if radius.is_finite() && radius > 0.0 { radius } else { 1.0e-3 };
        let inv_cell = 0.5 / radius;
        let keys: Vec<usize> = photons.iter().map(|p| bucket(cell(p.p, inv_cell), mask)).collect();
        let mut start = vec![0u32; size + 1];
        for &k in &keys {
            start[k + 1] += 1;
        }
        for i in 0..size {
            start[i + 1] += start[i];
        }
        let mut fill: Vec<u32> = start[..size].to_vec();
        let mut sorted = vec![Photon::default(); n];
        for (ph, &k) in photons.into_iter().zip(&keys) {
            sorted[fill[k] as usize] = ph;
            fill[k] += 1;
        }
        Self { photons: sorted, start, mask, inv_cell, radius, r2: radius * radius, inv_area: 1.0 / (PI * radius * radius) }
    }

    /// Photons stored.
    pub(crate) fn len(&self) -> usize {
        self.photons.len()
    }

    /// `1 / (pi r^2)`: what the sum over the photons of a gather is multiplied by.
    pub(crate) fn inv_area(&self) -> f32 {
        self.inv_area
    }

    /// Calls `f` for every photon within the radius of `x` whose surface normal agrees with `n`, in stored order.
    pub(crate) fn for_each(&self, x: Vec3, n: Vec3, mut f: impl FnMut(&Photon)) {
        if self.photons.is_empty() {
            return;
        }
        let r = Vec3::splat(self.radius);
        let lo = cell(x - r, self.inv_cell);
        let hi = cell(x + r, self.inv_cell);
        let mut buckets = [0usize; 8];
        let mut k = 0;
        for cx in lo[0]..=hi[0].min(lo[0].saturating_add(1)) {
            for cy in lo[1]..=hi[1].min(lo[1].saturating_add(1)) {
                for cz in lo[2]..=hi[2].min(lo[2].saturating_add(1)) {
                    buckets[k] = bucket([cx, cy, cz], self.mask);
                    k += 1;
                }
            }
        }
        let used = &mut buckets[..k];
        used.sort_unstable();
        let mut last = usize::MAX;
        for &b in used.iter() {
            if b == last {
                continue;
            }
            last = b;
            let (s, e) = (self.start[b] as usize, self.start[b + 1] as usize);
            for ph in &self.photons[s..e] {
                if (ph.p - x).length_squared() <= self.r2 && oct_decode(ph.ng).dot(n) >= NORMAL_AGREE {
                    f(ph);
                }
            }
        }
    }
}
