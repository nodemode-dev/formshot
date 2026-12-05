use crate::layout::MeshView;
use crate::rebuild::{rebuild_from_corners, Rebuilt};
use crate::topo::Topology;
use crate::{Result, UvError, P2, P3};
use std::collections::HashMap;

/// A mirror plane's normal axis.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Axis {
    /// The plane x = offset.
    X,
    /// The plane y = offset.
    Y,
    /// The plane z = offset.
    Z,
}

impl Axis {
    fn index(self) -> usize {
        match self {
            Axis::X => 0,
            Axis::Y => 1,
            Axis::Z => 2,
        }
    }
}

/// Which plane mirrors the mesh and which side's layout wins.
#[derive(Clone, Debug)]
pub struct SymmetryOptions {
    /// Plane normal.
    pub axis: Axis,
    /// Plane position along the axis, in mesh metres.
    pub offset: f64,
    /// Copy from the positive side to the negative side (else the other way).
    pub from_positive: bool,
    /// Largest distance between a vertex and its mirror image; a millionth of the mesh's size when `None`.
    pub tolerance: Option<f64>,
}

impl Default for SymmetryOptions {
    fn default() -> Self {
        SymmetryOptions { axis: Axis::X, offset: 0.0, from_positive: true, tolerance: None }
    }
}

/// What a symmetry did.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct SymmetryReport {
    /// Triangles on the receiving side that now share their mirror image's UVs.
    pub matched: usize,
    /// Triangles on the receiving side with no mirror image (left as they were).
    pub unmatched: usize,
    /// Tolerance used.
    pub tolerance: f64,
}

fn cell(p: P3, size: f64) -> [i64; 3] {
    p.map(|x| (x / size).floor() as i64)
}

/// Gives every triangle on the receiving side of the plane the UVs of its mirror image on the other side, so both
/// halves share one region of the texture (the receiving half's UV image is mirrored). Triangles across or on the
/// plane are left alone.
pub fn symmetrize(m: &MeshView, topo: &Topology, opts: &SymmetryOptions) -> Result<(Rebuilt, SymmetryReport)> {
    if m.uvs.len() != m.positions.len() {
        return Err(UvError("the mesh has no UVs in this set; unwrap it first".into()));
    }
    let ax = opts.axis.index();
    let mut lo = [f64::INFINITY; 3];
    let mut hi = [f64::NEG_INFINITY; 3];
    for v in 0..m.positions.len() as u32 {
        let p = m.pos(v);
        for k in 0..3 {
            lo[k] = lo[k].min(p[k]);
            hi[k] = hi[k].max(p[k]);
        }
    }
    let diag = crate::len3(crate::sub3(hi, lo));
    let tol = opts.tolerance.filter(|t| *t > 0.0).unwrap_or((diag * 1e-6).max(1e-9));
    let mut grid: HashMap<[i64; 3], Vec<u32>> = HashMap::new();
    let mut canon: Vec<u32> = topo.geo.clone();
    canon.sort_unstable();
    canon.dedup();
    for &g in &canon {
        grid.entry(cell(m.pos(g), tol)).or_default().push(g);
    }
    let mirror_of = |g: u32| -> Option<u32> {
        let mut p = m.pos(g);
        p[ax] = 2.0 * opts.offset - p[ax];
        let c = cell(p, tol);
        let mut best: Option<(f64, u32)> = None;
        for dx in -1..=1 {
            for dy in -1..=1 {
                for dz in -1..=1 {
                    if let Some(list) = grid.get(&[c[0] + dx, c[1] + dy, c[2] + dz]) {
                        for &q in list {
                            let d = crate::len3(crate::sub3(m.pos(q), p));
                            if d <= tol && best.is_none_or(|b| (d, q) < b) {
                                best = Some((d, q));
                            }
                        }
                    }
                }
            }
        }
        best.map(|b| b.1)
    };
    let mut mirror: HashMap<u32, Option<u32>> = HashMap::new();
    let tris = m.triangles();
    let geo_tri = |t: usize| m.tri(t).map(|v| topo.geo[v as usize]);
    let mut by_set: HashMap<[u32; 3], usize> = HashMap::new();
    for t in 0..tris {
        let mut k = geo_tri(t);
        k.sort_unstable();
        by_set.entry(k).or_insert(t);
    }
    let sign = if opts.from_positive { 1.0 } else { -1.0 };
    let side = |t: usize| -> f64 {
        let c = m.tri(t).iter().map(|&v| m.pos(v)[ax]).sum::<f64>() / 3.0;
        (c - opts.offset) * sign
    };
    let mut corner_uv: Vec<P2> = m.indices.iter().map(|&v| m.uv(v)).collect();
    let mut report = SymmetryReport { tolerance: tol, ..Default::default() };
    for t in 0..tris {
        if side(t) >= -tol {
            continue;
        }
        let g = geo_tri(t);
        let mut img = [0u32; 3];
        let mut ok = true;
        for k in 0..3 {
            let mg = *mirror.entry(g[k]).or_insert_with(|| mirror_of(g[k]));
            match mg {
                Some(x) => img[k] = x,
                None => ok = false,
            }
        }
        let source = if ok {
            let mut key = img;
            key.sort_unstable();
            by_set.get(&key).copied().filter(|&s| s != t && side(s) > tol)
        } else {
            None
        };
        let Some(s) = source else {
            report.unmatched += 1;
            continue;
        };
        let sg = geo_tri(s);
        for k in 0..3 {
            if let Some(j) = (0..3).find(|&j| sg[j] == img[k]) {
                corner_uv[3 * t + k] = m.uv(m.indices[3 * s + j]);
            }
        }
        report.matched += 1;
    }
    Ok((rebuild_from_corners(m, &corner_uv), report))
}
