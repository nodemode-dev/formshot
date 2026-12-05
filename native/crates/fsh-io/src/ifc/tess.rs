use super::math::{cross, dot, norm, sub, P2, P3};

const MAX_RING: usize = 20_000;

fn area(p: &[P2]) -> f64 {
    let mut a = 0.0;
    for i in 0..p.len() {
        let (u, v) = (p[i], p[(i + 1) % p.len()]);
        a += u[0] * v[1] - v[0] * u[1];
    }
    a * 0.5
}

fn cross2(o: P2, a: P2, b: P2) -> f64 {
    (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
}

/// Drops repeated corners (and a closing corner equal to the first).
pub(crate) fn dedup2(p: &mut Vec<P2>) {
    p.dedup();
    while p.len() > 1 && p.first() == p.last() {
        p.pop();
    }
}

pub(crate) fn dedup3(p: &mut Vec<P3>) {
    p.dedup();
    while p.len() > 1 && p.first() == p.last() {
        p.pop();
    }
}

/// Signed area of a closed 2D loop (positive when counter-clockwise).
pub(crate) fn signed_area(p: &[P2]) -> f64 {
    area(p)
}

fn inside_tri(a: P2, b: P2, c: P2, p: P2, eps: f64) -> bool {
    cross2(a, b, p) >= -eps && cross2(b, c, p) >= -eps && cross2(c, a, p) >= -eps
}

fn bridge(pts: &[P2], ring: &[usize], hole: &[usize]) -> Option<(usize, usize)> {
    let (hm, m) = hole.iter().enumerate().max_by(|a, b| pts[*a.1][0].total_cmp(&pts[*b.1][0]))?;
    let mp = pts[*m];
    let mut best: Option<(f64, usize)> = None;
    let n = ring.len();
    for i in 0..n {
        let (a, b) = (pts[ring[i]], pts[ring[(i + 1) % n]]);
        let spans = (a[1] <= mp[1] && b[1] >= mp[1]) || (a[1] >= mp[1] && b[1] <= mp[1]);
        if !spans || a[1] == b[1] {
            continue;
        }
        let t = (mp[1] - a[1]) / (b[1] - a[1]);
        let x = a[0] + t * (b[0] - a[0]);
        if x < mp[0] {
            continue;
        }
        let d = x - mp[0];
        if best.is_none_or(|(bd, _)| d < bd) {
            let k = if a[0] > b[0] { i } else { (i + 1) % n };
            best = Some((d, k));
        }
    }
    let (d, mut k) = best?;
    let ix = [mp[0] + d, mp[1]];
    let p = pts[ring[k]];
    let mut best_angle = f64::INFINITY;
    for (j, &r) in ring.iter().enumerate() {
        let q = pts[r];
        if q == p || q == mp {
            continue;
        }
        let (t1, t2, t3) = if cross2(mp, ix, p) >= 0.0 { (mp, ix, p) } else { (mp, p, ix) };
        if inside_tri(t1, t2, t3, q, 0.0) {
            let ang = (q[1] - mp[1]).abs().atan2(q[0] - mp[0]);
            if ang < best_angle {
                best_angle = ang;
                k = j;
            }
        }
    }
    Some((k, hm))
}

/// Triangles of a polygon with holes in the plane; indices count the outer corners first, then each hole's corners.
/// Winding of the input is free: outer loops are taken counter-clockwise and the triangles wind that way.
pub(crate) fn triangulate2(outer: &[P2], holes: &[Vec<P2>]) -> Vec<[usize; 3]> {
    let mut pts: Vec<P2> = outer.to_vec();
    let mut ring: Vec<usize> = (0..outer.len()).collect();
    let flip_out = area(outer) < 0.0;
    if flip_out {
        ring.reverse();
    }
    let mut hole_rings: Vec<Vec<usize>> = Vec::new();
    for h in holes {
        if h.len() < 3 {
            pts.extend_from_slice(h);
            continue;
        }
        let base = pts.len();
        pts.extend_from_slice(h);
        let mut r: Vec<usize> = (base..base + h.len()).collect();
        if area(h) > 0.0 {
            r.reverse();
        }
        hole_rings.push(r);
    }
    if outer.len() < 3 {
        return Vec::new();
    }
    hole_rings.sort_by(|a, b| {
        let ma = a.iter().map(|&i| pts[i][0]).fold(f64::NEG_INFINITY, f64::max);
        let mb = b.iter().map(|&i| pts[i][0]).fold(f64::NEG_INFINITY, f64::max);
        mb.total_cmp(&ma)
    });
    for h in &hole_rings {
        if ring.len() + h.len() > MAX_RING {
            break;
        }
        let Some((k, hm)) = bridge(&pts, &ring, h) else { continue };
        let mut ins: Vec<usize> = Vec::with_capacity(h.len() + 2);
        for j in 0..=h.len() {
            ins.push(h[(hm + j) % h.len()]);
        }
        ins.push(ring[k]);
        ring.splice(k + 1..k + 1, ins);
    }
    clip(&pts, ring)
}

fn clip(q: &[P2], mut ring: Vec<usize>) -> Vec<[usize; 3]> {
    let mut out = Vec::with_capacity(ring.len());
    if ring.len() > MAX_RING {
        for i in 1..ring.len() - 1 {
            out.push([ring[0], ring[i], ring[i + 1]]);
        }
        return out;
    }
    let scale = ring.iter().fold(0.0f64, |m, &i| m.max(q[i][0].abs()).max(q[i][1].abs())).max(1e-30);
    let eps = 1e-14 * scale * scale;
    let mut guard = 0usize;
    let mut i = 0usize;
    while ring.len() > 3 {
        let m = ring.len();
        let (a, b, c) = (ring[(i + m - 1) % m], ring[i % m], ring[(i + 1) % m]);
        let (qa, qb, qc) = (q[a], q[b], q[c]);
        let convex = cross2(qa, qb, qc) > eps;
        let ear = convex
            && ring.iter().all(|&k| {
                let p = q[k];
                if p == qa || p == qb || p == qc {
                    return true;
                }
                !inside_tri(qa, qb, qc, p, -eps)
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
            let k = (0..m).find(|&k| cross2(q[ring[(k + m - 1) % m]], q[ring[k]], q[ring[(k + 1) % m]]) > eps);
            match k {
                Some(k) => {
                    out.push([ring[(k + m - 1) % m], ring[k], ring[(k + 1) % m]]);
                    ring.remove(k);
                }
                None => {
                    ring.remove(i % m);
                }
            }
            guard = 0;
            i = 0;
        }
    }
    if ring.len() == 3 && cross2(q[ring[0]], q[ring[1]], q[ring[2]]) > 0.0 {
        out.push([ring[0], ring[1], ring[2]]);
    }
    out
}

/// Newell normal of a 3D loop (not normalised).
pub(crate) fn newell(p: &[P3]) -> P3 {
    let mut n = [0.0f64; 3];
    for i in 0..p.len() {
        let (a, b) = (p[i], p[(i + 1) % p.len()]);
        n[0] += (a[1] - b[1]) * (a[2] + b[2]);
        n[1] += (a[2] - b[2]) * (a[0] + b[0]);
        n[2] += (a[0] - b[0]) * (a[1] + b[1]);
    }
    n
}

/// Triangles of a planar 3D face with holes, wound like the outer loop; indices as in [`triangulate2`].
pub(crate) fn triangulate3(outer: &[P3], holes: &[Vec<P3>]) -> Vec<[usize; 3]> {
    if outer.len() == 3 && holes.is_empty() {
        return vec![[0, 1, 2]];
    }
    let Some(n) = norm(newell(outer)) else { return Vec::new() };
    let h = if n[0].abs() < 0.9 { [1.0, 0.0, 0.0] } else { [0.0, 1.0, 0.0] };
    let Some(u) = norm(cross(h, n)) else { return Vec::new() };
    let v = cross(n, u);
    let o = outer[0];
    let proj = |p: &P3| -> P2 {
        let d = sub(*p, o);
        [dot(d, u), dot(d, v)]
    };
    let o2: Vec<P2> = outer.iter().map(proj).collect();
    let h2: Vec<Vec<P2>> = holes.iter().map(|l| l.iter().map(proj).collect()).collect();
    triangulate2(&o2, &h2)
}
