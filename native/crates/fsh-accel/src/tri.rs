use fsh_core::Vec3;

use crate::build::Node;

/// Area of the triangle `a b c` (zero for degenerate or non-finite input).
#[inline]
pub fn triangle_area(a: Vec3, b: Vec3, c: Vec3) -> f32 {
    let s = 0.5 * (b - a).cross(c - a).length();
    if s.is_finite() {
        s
    } else {
        0.0
    }
}

#[derive(Clone, Copy)]
pub(crate) struct RayPre {
    pub org: Vec3,
    pub inv: Vec3,
    rx: Vec3,
    ry: Vec3,
    rz: Vec3,
}

#[inline]
fn unit(axis: usize, s: f32) -> Vec3 {
    match axis {
        0 => Vec3::new(s, 0.0, 0.0),
        1 => Vec3::new(0.0, s, 0.0),
        _ => Vec3::new(0.0, 0.0, s),
    }
}

#[inline]
fn comp(v: Vec3, axis: usize) -> f32 {
    match axis {
        0 => v.x,
        1 => v.y,
        _ => v.z,
    }
}

impl RayPre {
    #[inline]
    pub fn new(org: Vec3, dir: Vec3) -> Self {
        let kz = dir.max_dimension();
        let mut kx = if kz == 2 { 0 } else { kz + 1 };
        let mut ky = if kx == 2 { 0 } else { kx + 1 };
        let dz = comp(dir, kz);
        if dz < 0.0 {
            std::mem::swap(&mut kx, &mut ky);
        }
        let sx = comp(dir, kx) / dz;
        let sy = comp(dir, ky) / dz;
        let sz = 1.0 / dz;
        Self {
            org,
            inv: dir.recip(),
            rx: unit(kx, 1.0) + unit(kz, -sx),
            ry: unit(ky, 1.0) + unit(kz, -sy),
            rz: unit(kz, sz),
        }
    }

    #[inline(always)]
    pub fn slab(&self, n: &Node, tmin: f32, tmax: f32) -> f32 {
        let x0 = (n.min[0] - self.org.x) * self.inv.x;
        let x1 = (n.max[0] - self.org.x) * self.inv.x;
        let y0 = (n.min[1] - self.org.y) * self.inv.y;
        let y1 = (n.max[1] - self.org.y) * self.inv.y;
        let z0 = (n.min[2] - self.org.z) * self.inv.z;
        let z1 = (n.max[2] - self.org.z) * self.inv.z;
        let near = fmax(fmax(fmax(fmin(x0, x1), fmin(y0, y1)), fmin(z0, z1)), tmin);
        let far = fmin(fmin(fmin(fmax(x0, x1), fmax(y0, y1)), fmax(z0, z1)) * ROBUST, tmax);
        if near <= far {
            near
        } else {
            f32::INFINITY
        }
    }

    #[inline(always)]
    pub fn triangle(&self, t: &[Vec3; 3], tmin: f32, tmax: f32) -> Option<(f32, f32, f32)> {
        let a = t[0] - self.org;
        let b = t[1] - self.org;
        let c = t[2] - self.org;
        let ax = a.dot(self.rx);
        let ay = a.dot(self.ry);
        let bx = b.dot(self.rx);
        let by = b.dot(self.ry);
        let cx = c.dot(self.rx);
        let cy = c.dot(self.ry);
        let mut u = cx * by - cy * bx;
        let mut v = ax * cy - ay * cx;
        let mut w = bx * ay - by * ax;
        if u == 0.0 || v == 0.0 || w == 0.0 {
            let (ax, ay, bx, by, cx, cy) = (ax as f64, ay as f64, bx as f64, by as f64, cx as f64, cy as f64);
            u = (cx * by - cy * bx) as f32;
            v = (ax * cy - ay * cx) as f32;
            w = (bx * ay - by * ax) as f32;
        }
        if (u < 0.0 || v < 0.0 || w < 0.0) && (u > 0.0 || v > 0.0 || w > 0.0) {
            return None;
        }
        let det = u + v + w;
        if det == 0.0 {
            return None;
        }
        let tt = u * a.dot(self.rz) + v * b.dot(self.rz) + w * c.dot(self.rz);
        let rcp = 1.0 / det;
        let th = tt * rcp;
        if th > tmin && th < tmax {
            Some((th, v * rcp, w * rcp))
        } else {
            None
        }
    }
}

#[inline(always)]
fn fmin(a: f32, b: f32) -> f32 {
    if a < b {
        a
    } else {
        b
    }
}

#[inline(always)]
fn fmax(a: f32, b: f32) -> f32 {
    if a > b {
        a
    } else {
        b
    }
}

const ROBUST: f32 =1.0 + 2.0 * GAMMA3;
const GAMMA3: f32 = 3.0 * f32::EPSILON * 0.5 / (1.0 - 3.0 * f32::EPSILON * 0.5);
