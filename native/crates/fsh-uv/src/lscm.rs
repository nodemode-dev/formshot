use crate::cg::{least_squares, Sparse};
use crate::{dot3, len3, sub3, tri_local, P2, P3};

const MAX_ITER: usize = 6000;
const TOL: f64 = 1e-9;

fn farthest(pos: &[P3], from: usize) -> usize {
    let mut best = (from, -1.0);
    for (i, p) in pos.iter().enumerate() {
        let d = len3(sub3(*p, pos[from]));
        if d > best.1 {
            best = (i, d);
        }
    }
    best.0
}

/// Two far apart vertices of a chart: the farthest from the first vertex, then the farthest from that.
pub(crate) fn pins(pos: &[P3]) -> (usize, usize) {
    let a = farthest(pos, 0);
    let b = farthest(pos, a);
    (a, b)
}

/// A flat projection of the chart onto the plane across its area-weighted normal, used to start the solvers.
pub(crate) fn projection(pos: &[P3], tris: &[[u32; 3]]) -> Vec<P2> {
    let mut n = [0.0; 3];
    for t in tris {
        let [a, b, c] = t.map(|i| pos[i as usize]);
        let f = crate::cross3(sub3(b, a), sub3(c, a));
        n = [n[0] + f[0], n[1] + f[1], n[2] + f[2]];
    }
    let l = len3(n);
    let n = if l > 0.0 { [n[0] / l, n[1] / l, n[2] / l] } else { [0.0, 0.0, 1.0] };
    let h = if n[0].abs() < 0.9 { [1.0, 0.0, 0.0] } else { [0.0, 1.0, 0.0] };
    let d = dot3(h, n);
    let x0 = [h[0] - n[0] * d, h[1] - n[1] * d, h[2] - n[2] * d];
    let lx = len3(x0);
    let x = [x0[0] / lx, x0[1] / lx, x0[2] / lx];
    let y = crate::cross3(n, x);
    pos.iter().map(|p| [dot3(*p, x), dot3(*p, y)]).collect()
}

/// Least squares conformal map of one chart: the holomorphic energy of every triangle (in its own plane) is
/// minimised with two vertices pinned where `uv` has them, starting from `uv`. Returns the solver's iterations.
pub(crate) fn conformal(pos: &[P3], tris: &[[u32; 3]], uv: &mut [P2]) -> usize {
    let n = pos.len();
    if n < 3 || tris.is_empty() {
        return 0;
    }
    let (pa, pb) = pins(pos);
    if pa == pb {
        return 0;
    }
    if (uv[pa][0] - uv[pb][0]).hypot(uv[pa][1] - uv[pb][1]) <= 0.0 {
        let d = len3(sub3(pos[pa], pos[pb]));
        uv[pa] = [0.0, 0.0];
        uv[pb] = [d.max(1e-6), 0.0];
    }
    let mut a = Sparse::new(2 * n);
    for t in tris {
        let p = t.map(|i| pos[i as usize]);
        let Some((q, area)) = tri_local(p) else { continue };
        let s = area.sqrt();
        let k = 1.0 / (2.0 * area);
        let mut row1 = Vec::with_capacity(6);
        let mut row2 = Vec::with_capacity(6);
        for j in 0..3 {
            let e = [q[(j + 2) % 3][0] - q[(j + 1) % 3][0], q[(j + 2) % 3][1] - q[(j + 1) % 3][1]];
            let (gx, gy) = (-e[1] * k * s, e[0] * k * s);
            let (u, v) = (2 * t[j] as usize, 2 * t[j] as usize + 1);
            row1.push((u, gx));
            row1.push((v, -gy));
            row2.push((u, gy));
            row2.push((v, gx));
        }
        a.push_row(&row1);
        a.push_row(&row2);
    }
    let mut x: Vec<f64> = uv.iter().flat_map(|p| [p[0], p[1]]).collect();
    let mut free = vec![true; 2 * n];
    for p in [pa, pb] {
        free[2 * p] = false;
        free[2 * p + 1] = false;
    }
    let rhs = vec![0.0; a.rows()];
    let it = least_squares(&a, &rhs, &free, &mut x, MAX_ITER, TOL);
    for (i, p) in uv.iter_mut().enumerate() {
        *p = [x[2 * i], x[2 * i + 1]];
    }
    it
}
