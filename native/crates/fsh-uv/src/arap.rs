use crate::cg::{solve_spd, Symmetric};
use crate::layout::{chart_uvs, layout_charts, MeshView};
use crate::rebuild::{rebuild_from_classes, Rebuilt};
use crate::topo::Topology;
use crate::{area2d, tri_local, Result, UvError, P2, P3};

const COT_LIMIT: f64 = 1e3;

/// What `relax` does.
#[derive(Clone, Debug)]
pub struct RelaxOptions {
    /// Local-global rounds.
    pub iterations: usize,
    /// Charts to relax (layout chart ids); all when empty.
    pub charts: Vec<u32>,
}

impl Default for RelaxOptions {
    fn default() -> Self {
        RelaxOptions { iterations: 10, charts: Vec::new() }
    }
}

/// As-rigid-as-possible relaxing of one chart in place: each round fits a rotation to every triangle (local step)
/// then solves the cotangent Laplacian for the positions that follow them best (global step), with the first vertex
/// held. Returns the solver iterations spent.
pub(crate) fn arap(pos: &[P3], tris: &[[u32; 3]], uv: &mut [P2], rounds: usize) -> usize {
    let n = pos.len();
    if n < 3 || tris.is_empty() {
        return 0;
    }
    let mut flat = Vec::with_capacity(tris.len());
    let mut lap = Symmetric::new(n);
    for t in tris {
        let Some((q, area)) = tri_local(t.map(|i| pos[i as usize])) else { continue };
        let mut w = [0.0; 3];
        for (k, wk) in w.iter_mut().enumerate() {
            let (i, j) = ((k + 1) % 3, (k + 2) % 3);
            let a = [q[i][0] - q[k][0], q[i][1] - q[k][1]];
            let b = [q[j][0] - q[k][0], q[j][1] - q[k][1]];
            let cot = (a[0] * b[0] + a[1] * b[1]) / (2.0 * area);
            *wk = 0.5 * cot.clamp(-COT_LIMIT, COT_LIMIT);
            let (vi, vj) = (t[i] as usize, t[j] as usize);
            lap.add(vi, vi, *wk);
            lap.add(vj, vj, *wk);
            lap.add(vi, vj, -*wk);
            lap.add(vj, vi, -*wk);
        }
        flat.push((*t, q, w));
    }
    let mut free = vec![true; n];
    free[0] = false;
    let mut iters = 0;
    let mut xs: Vec<f64> = uv.iter().map(|p| p[0]).collect();
    let mut ys: Vec<f64> = uv.iter().map(|p| p[1]).collect();
    for _ in 0..rounds {
        let mut bx = vec![0.0; n];
        let mut by = vec![0.0; n];
        for (t, q, w) in &flat {
            let mut s = [[0.0; 2]; 2];
            for (k, wk) in w.iter().enumerate() {
                let (i, j) = ((k + 1) % 3, (k + 2) % 3);
                let (vi, vj) = (t[i] as usize, t[j] as usize);
                let du = [xs[vi] - xs[vj], ys[vi] - ys[vj]];
                let dq = [q[i][0] - q[j][0], q[i][1] - q[j][1]];
                for (r, row) in s.iter_mut().enumerate() {
                    for (c, cell) in row.iter_mut().enumerate() {
                        *cell += wk * du[r] * dq[c];
                    }
                }
            }
            let th = (s[1][0] - s[0][1]).atan2(s[0][0] + s[1][1]);
            let (sn, cs) = th.sin_cos();
            for (k, wk) in w.iter().enumerate() {
                let (i, j) = ((k + 1) % 3, (k + 2) % 3);
                let (vi, vj) = (t[i] as usize, t[j] as usize);
                let dq = [q[i][0] - q[j][0], q[i][1] - q[j][1]];
                let r = [cs * dq[0] - sn * dq[1], sn * dq[0] + cs * dq[1]];
                bx[vi] += wk * r[0];
                by[vi] += wk * r[1];
                bx[vj] -= wk * r[0];
                by[vj] -= wk * r[1];
            }
        }
        iters += solve_spd(&lap, &bx, &free, &mut xs, 400, 1e-7);
        iters += solve_spd(&lap, &by, &free, &mut ys, 400, 1e-7);
    }
    for (i, p) in uv.iter_mut().enumerate() {
        *p = [xs[i], ys[i]];
    }
    iters
}

pub(crate) struct ChartGeometry {
    pub(crate) classes: Vec<u32>,
    pub(crate) pos: Vec<P3>,
    pub(crate) tris: Vec<[u32; 3]>,
}

/// The local vertices and triangles of every chart (local vertex `i` is chart vertex `classes[i]`).
pub(crate) fn chart_geometry(m: &MeshView, charts: &crate::Charts) -> Vec<ChartGeometry> {
    let mut out: Vec<ChartGeometry> = (0..charts.count).map(|_| ChartGeometry { classes: Vec::new(), pos: Vec::new(), tris: Vec::new() }).collect();
    let mut local = vec![u32::MAX; charts.classes];
    for t in 0..m.triangles() {
        let g = &mut out[charts.tri_chart[t] as usize];
        let mut tri = [0u32; 3];
        for (k, slot) in tri.iter_mut().enumerate() {
            let c = 3 * t + k;
            let class = charts.corner_class[c] as usize;
            if local[class] == u32::MAX {
                local[class] = g.classes.len() as u32;
                g.classes.push(class as u32);
                g.pos.push(m.pos(m.indices[c]));
            }
            *slot = local[class];
        }
        g.tris.push(tri);
    }
    out
}

pub(crate) fn signed_area(uv: &[P2], tris: &[[u32; 3]]) -> f64 {
    tris.iter().map(|t| area2d(uv[t[0] as usize], uv[t[1] as usize], uv[t[2] as usize])).sum()
}

pub(crate) fn centroid(uv: &[P2]) -> P2 {
    let n = uv.len().max(1) as f64;
    let s = uv.iter().fold([0.0, 0.0], |a, p| [a[0] + p[0], a[1] + p[1]]);
    [s[0] / n, s[1] / n]
}

/// Relaxes the chosen charts of a layout towards the least stretch, keeping each chart's UV area and centre so the
/// packing around it holds. Charts with no UV area yet are flattened conformally first.
pub fn relax(m: &MeshView, topo: &Topology, opts: &RelaxOptions) -> Result<Rebuilt> {
    if m.uvs.len() != m.positions.len() {
        return Err(UvError("the mesh has no UVs in this set to relax; unwrap it first".into()));
    }
    let charts = layout_charts(m, topo);
    let mut uvs = chart_uvs(m, &charts);
    for (id, g) in chart_geometry(m, &charts).into_iter().enumerate() {
        if !opts.charts.is_empty() && !opts.charts.contains(&(id as u32)) {
            continue;
        }
        let mut uv: Vec<P2> = g.classes.iter().map(|&c| uvs[c as usize]).collect();
        let before = signed_area(&uv, &g.tris);
        let centre = centroid(&uv);
        if before.abs() <= 1e-14 {
            uv = crate::lscm::projection(&g.pos, &g.tris);
            crate::lscm::conformal(&g.pos, &g.tris, &mut uv);
        }
        arap(&g.pos, &g.tris, &mut uv, opts.iterations.max(1));
        let after = signed_area(&uv, &g.tris);
        let scale = if before.abs() > 1e-14 && after.abs() > 1e-30 { (before.abs() / after.abs()).sqrt() } else { 1.0 };
        let mid = centroid(&uv);
        let target = if before.abs() > 1e-14 { centre } else { mid };
        for (k, p) in uv.iter().enumerate() {
            uvs[g.classes[k] as usize] = [(p[0] - mid[0]) * scale + target[0], (p[1] - mid[1]) * scale + target[1]];
        }
    }
    Ok(rebuild_from_classes(m, &charts, &uvs))
}
