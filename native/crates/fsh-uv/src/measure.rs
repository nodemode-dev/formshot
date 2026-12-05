use crate::charts::Charts;
use crate::layout::MeshView;
use crate::{tri_local, P2};

const STRETCH_CAP: f64 = 100.0;

/// Stretch and texel density of one UV set.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Measures {
    /// Per triangle: how far the UV map stretches or squashes it in its worst direction against the mesh's average
    /// density (1 is none), capped at 100.
    pub stretch: Vec<f32>,
    /// Mean stretch weighted by 3D area.
    pub mean: f64,
    /// Largest stretch.
    pub worst: f64,
    /// Triangles whose UV image is mirrored.
    pub flipped: usize,
    /// Triangles with no 3D area or no UV area.
    pub degenerate: usize,
    /// Total 3D area in square metres (after the world scale).
    pub area_3d: f64,
    /// Total UV area.
    pub area_uv: f64,
    /// UV units per metre on average.
    pub uv_per_metre: f64,
    /// Millimetres one UV unit spans on average.
    pub mm_per_uv: f64,
    /// Fraction of UV area outside the unit square.
    pub outside: f64,
}

fn singular(j: [[f64; 2]; 2]) -> (f64, f64, f64) {
    let (a, b, c, d) = (j[0][0], j[0][1], j[1][0], j[1][1]);
    let e = (a + d) * 0.5;
    let f = (a - d) * 0.5;
    let g = (c + b) * 0.5;
    let h = (c - b) * 0.5;
    let q = (e * e + h * h).sqrt();
    let r = (f * f + g * g).sqrt();
    (q + r, (q - r).abs(), a * d - b * c)
}

fn clipped_area(p: [P2; 3]) -> f64 {
    let mut poly: Vec<P2> = p.to_vec();
    for (axis, keep_low, edge) in [(0, false, 0.0), (0, true, 1.0), (1, false, 0.0), (1, true, 1.0)] {
        let inside = |q: &P2| if keep_low { q[axis] <= edge } else { q[axis] >= edge };
        let mut out = Vec::with_capacity(poly.len() + 2);
        for i in 0..poly.len() {
            let (a, b) = (poly[i], poly[(i + 1) % poly.len()]);
            let (ia, ib) = (inside(&a), inside(&b));
            if ia {
                out.push(a);
            }
            if ia != ib {
                let t = (edge - a[axis]) / (b[axis] - a[axis]);
                out.push([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t]);
            }
        }
        poly = out;
        if poly.is_empty() {
            return 0.0;
        }
    }
    let mut s = 0.0;
    for i in 0..poly.len() {
        let (a, b) = (poly[i], poly[(i + 1) % poly.len()]);
        s += a[0] * b[1] - b[0] * a[1];
    }
    (0.5 * s).abs()
}

/// Stretch per triangle from the singular values of the 3D-to-UV map, and the layout's texel density; `scale` turns
/// mesh metres into world metres (a part's scale).
pub fn measure(m: &MeshView, scale: f64) -> Measures {
    let tris = m.triangles();
    let mut out = Measures { stretch: vec![1.0; tris], ..Default::default() };
    if m.uvs.len() != m.positions.len() {
        return out;
    }
    let mut jac = Vec::with_capacity(tris);
    let mut outside_area = 0.0;
    for t in 0..tris {
        let v = m.tri(t);
        let w = v.map(|i| m.uv(i));
        let a2 = crate::area2d(w[0], w[1], w[2]).abs();
        out.area_uv += a2;
        outside_area += a2 - clipped_area(w).min(a2);
        let Some((q, area)) = tri_local(v.map(|i| m.pos(i))) else {
            jac.push(None);
            continue;
        };
        let area = area * scale * scale;
        out.area_3d += area;
        let (q1x, q2x, q2y) = (q[1][0] * scale, q[2][0] * scale, q[2][1] * scale);
        let det = q1x * q2y;
        let inv = [[q2y / det, -q2x / det], [0.0, q1x / det]];
        let wm = [[w[1][0] - w[0][0], w[2][0] - w[0][0]], [w[1][1] - w[0][1], w[2][1] - w[0][1]]];
        let j = [
            [wm[0][0] * inv[0][0] + wm[0][1] * inv[1][0], wm[0][0] * inv[0][1] + wm[0][1] * inv[1][1]],
            [wm[1][0] * inv[0][0] + wm[1][1] * inv[1][0], wm[1][0] * inv[0][1] + wm[1][1] * inv[1][1]],
        ];
        jac.push(Some((singular(j), area)));
    }
    let k = if out.area_3d > 0.0 { (out.area_uv / out.area_3d).sqrt() } else { 0.0 };
    out.uv_per_metre = k;
    out.mm_per_uv = if k > 0.0 { 1000.0 / k } else { 0.0 };
    out.outside = if out.area_uv > 0.0 { outside_area / out.area_uv } else { 0.0 };
    let mut weighted = 0.0;
    let mut weight = 0.0;
    for (t, j) in jac.into_iter().enumerate() {
        let Some(((s1, s2, det), area)) = j else {
            out.degenerate += 1;
            continue;
        };
        if det < 0.0 {
            out.flipped += 1;
        }
        let s = if k <= 0.0 || s2 <= 1e-12 * k {
            out.degenerate += 1;
            STRETCH_CAP
        } else {
            (s1 / k).max(k / s2).min(STRETCH_CAP)
        };
        out.stretch[t] = s as f32;
        weighted += s * area;
        weight += area;
        out.worst = out.worst.max(s);
    }
    out.mean = if weight > 0.0 { weighted / weight } else { 1.0 };
    out
}

/// Fraction of the covered texels of a `size` square picture that two different charts both cover.
pub fn overlap_fraction(m: &MeshView, charts: &Charts, size: u32) -> f64 {
    let n = size.max(8) as usize;
    let mut owner = vec![u32::MAX; n * n];
    let mut both = vec![false; n * n];
    if m.uvs.len() != m.positions.len() {
        return 0.0;
    }
    for t in 0..m.triangles() {
        let chart = charts.tri_chart[t];
        let p = m.tri(t).map(|i| {
            let u = m.uv(i);
            [u[0] * n as f64, (1.0 - u[1]) * n as f64]
        });
        crate::picture::cover(p, n, n, |x, y| {
            let i = y * n + x;
            if owner[i] == u32::MAX {
                owner[i] = chart;
            } else if owner[i] != chart {
                both[i] = true;
            }
        });
    }
    let covered = owner.iter().filter(|o| **o != u32::MAX).count();
    if covered == 0 {
        return 0.0;
    }
    both.iter().filter(|b| **b).count() as f64 / covered as f64
}
