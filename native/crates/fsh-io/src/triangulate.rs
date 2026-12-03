use fsh_core::Vec3;

/// Polygons with more corners than this are fanned: ear clipping costs up to the cube of the corner count.
pub(crate) const MAX_CLIPPED: usize = 512;

fn newell(p: &[Vec3]) -> [f64; 3] {
    let mut n = [0.0f64; 3];
    for i in 0..p.len() {
        let (a, b) = (p[i], p[(i + 1) % p.len()]);
        let (ax, ay, az) = (a.x as f64, a.y as f64, a.z as f64);
        let (bx, by, bz) = (b.x as f64, b.y as f64, b.z as f64);
        n[0] += (ay - by) * (az + bz);
        n[1] += (az - bz) * (ax + bx);
        n[2] += (ax - bx) * (ay + by);
    }
    n
}

fn cross2(o: [f64; 2], a: [f64; 2], b: [f64; 2]) -> f64 {
    (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
}

fn fan(n: usize, out: &mut Vec<[usize; 3]>) {
    for i in 1..n.saturating_sub(1) {
        out.push([0, i, i + 1]);
    }
}

/// Triangles of a simple polygon (concave or slightly non-planar) by ear clipping in its best-fit plane; corners
/// keep the polygon's winding. Falls back to a fan when the polygon has no area, clipping gets stuck, or it has
/// more than [`MAX_CLIPPED`] corners.
pub(crate) fn triangulate(p: &[Vec3]) -> Vec<[usize; 3]> {
    let n = p.len();
    let mut out = Vec::with_capacity(n.saturating_sub(2));
    if n < 3 {
        return out;
    }
    if n == 3 {
        out.push([0, 1, 2]);
        return out;
    }
    if n > MAX_CLIPPED {
        fan(n, &mut out);
        return out;
    }
    let nn = newell(p);
    let len = (nn[0] * nn[0] + nn[1] * nn[1] + nn[2] * nn[2]).sqrt();
    if len <= 0.0 || !len.is_finite() {
        fan(n, &mut out);
        return out;
    }
    let nz = [nn[0] / len, nn[1] / len, nn[2] / len];
    let helper = if nz[0].abs() < 0.9 { [1.0, 0.0, 0.0] } else { [0.0, 1.0, 0.0] };
    let u = {
        let c = [nz[1] * helper[2] - nz[2] * helper[1], nz[2] * helper[0] - nz[0] * helper[2], nz[0] * helper[1] - nz[1] * helper[0]];
        let l = (c[0] * c[0] + c[1] * c[1] + c[2] * c[2]).sqrt();
        [c[0] / l, c[1] / l, c[2] / l]
    };
    let v = [nz[1] * u[2] - nz[2] * u[1], nz[2] * u[0] - nz[0] * u[2], nz[0] * u[1] - nz[1] * u[0]];
    let q: Vec<[f64; 2]> = p
        .iter()
        .map(|a| {
            let a = [a.x as f64, a.y as f64, a.z as f64];
            [a[0] * u[0] + a[1] * u[1] + a[2] * u[2], a[0] * v[0] + a[1] * v[1] + a[2] * v[2]]
        })
        .collect();
    let scale = q.iter().fold(0.0f64, |m, a| m.max(a[0].abs()).max(a[1].abs())).max(1e-30);
    let eps = 1e-12 * scale * scale;
    let mut ring: Vec<usize> = (0..n).collect();
    let mut guard = 0usize;
    let mut i = 0usize;
    while ring.len() > 3 {
        let m = ring.len();
        let (a, b, c) = (ring[(i + m - 1) % m], ring[i % m], ring[(i + 1) % m]);
        let convex = cross2(q[a], q[b], q[c]) > eps;
        let ear = convex
            && ring.iter().all(|&k| {
                if k == a || k == b || k == c || q[k] == q[a] || q[k] == q[b] || q[k] == q[c] {
                    return true;
                }
                let (d1, d2, d3) = (cross2(q[a], q[b], q[k]), cross2(q[b], q[c], q[k]), cross2(q[c], q[a], q[k]));
                !(d1 >= -eps && d2 >= -eps && d3 >= -eps)
            });
        if ear {
            out.push([a, b, c]);
            ring.remove(i % m);
            guard = 0;
            if i >= ring.len() {
                i = 0;
            }
            continue;
        }
        i = (i + 1) % m;
        guard += 1;
        if guard > m {
            let k = (0..m).find(|&k| cross2(q[ring[(k + m - 1) % m]], q[ring[k]], q[ring[(k + 1) % m]]) > eps).unwrap_or(0);
            out.push([ring[(k + m - 1) % m], ring[k], ring[(k + 1) % m]]);
            ring.remove(k);
            guard = 0;
            i = 0;
        }
    }
    out.push([ring[0], ring[1], ring[2]]);
    out
}
