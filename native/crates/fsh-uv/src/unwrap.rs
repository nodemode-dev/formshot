use crate::arap::{chart_geometry, signed_area, ChartGeometry};
use crate::charts::{build_charts, Charts};
use crate::layout::MeshView;
use crate::pack::{pack_classes, PackOptions};
use crate::rebuild::{rebuild_from_classes, Rebuilt};
use crate::seams::{angle_cuts, edge_lookup, face_normal, uv_cuts};
use crate::topo::Topology;
use crate::{cross3, len3, sub3, tri_local, Result, P2, P3};

const SPLIT_PASSES: usize = 8;

/// What `unwrap` cuts and how it lays the charts out.
#[derive(Clone, Debug)]
pub struct UnwrapOptions {
    /// Edges to cut, as vertex pairs.
    pub seams: Vec<[u32; 2]>,
    /// Edges never to cut, as vertex pairs (wins over the angle and the existing layout, not over `seams`).
    pub joins: Vec<[u32; 2]>,
    /// Cut where faces meet at more than this many degrees; none when `None`.
    pub angle: Option<f64>,
    /// Keep the cuts the current layout already has.
    pub keep_existing: bool,
    /// Relax rounds after the conformal map (0 for none).
    pub relax: usize,
    /// Packing of the flattened charts.
    pub pack: PackOptions,
}

impl Default for UnwrapOptions {
    fn default() -> Self {
        UnwrapOptions { seams: Vec::new(), joins: Vec::new(), angle: Some(66.0), keep_existing: true, relax: 0, pack: PackOptions::default() }
    }
}

/// What an unwrap did.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct UnwrapReport {
    /// Charts made.
    pub charts: usize,
    /// Edges cut, counting boundaries out.
    pub cut_edges: usize,
    /// Edges cut automatically so every chart lies flat as a disc.
    pub added_cuts: usize,
    /// Charts that are still not a disc (closed or with holes) after the automatic cuts.
    pub not_discs: usize,
    /// Seam or join pairs that name no edge.
    pub unknown_pairs: usize,
    /// Solver iterations over all charts.
    pub iterations: usize,
}

fn euler(g: &ChartGeometry) -> i64 {
    let mut edges: Vec<(u32, u32)> = g.tris.iter().flat_map(|t| (0..3).map(move |k| (t[k].min(t[(k + 1) % 3]), t[k].max(t[(k + 1) % 3])))).collect();
    edges.sort_unstable();
    edges.dedup();
    g.pos.len() as i64 - edges.len() as i64 + g.tris.len() as i64
}

fn principal(cov: [[f64; 3]; 3]) -> (P3, f64) {
    let mut v = [1.0, 0.7, 0.3];
    let mut lambda = 0.0;
    for _ in 0..64 {
        let w = [
            cov[0][0] * v[0] + cov[0][1] * v[1] + cov[0][2] * v[2],
            cov[1][0] * v[0] + cov[1][1] * v[1] + cov[1][2] * v[2],
            cov[2][0] * v[0] + cov[2][1] * v[1] + cov[2][2] * v[2],
        ];
        let l = len3(w);
        if !crate::above(l, 1e-300) {
            return (v, 0.0);
        }
        lambda = l;
        v = [w[0] / l, w[1] / l, w[2] / l];
    }
    (v, lambda)
}

fn covariance(items: &[(P3, f64)]) -> (P3, [[f64; 3]; 3]) {
    let total: f64 = items.iter().map(|x| x.1).sum::<f64>().max(1e-300);
    let mut mean = [0.0; 3];
    for (p, w) in items {
        for k in 0..3 {
            mean[k] += p[k] * w / total;
        }
    }
    let mut cov = [[0.0; 3]; 3];
    for (p, w) in items {
        let d = sub3(*p, mean);
        for r in 0..3 {
            for c in 0..3 {
                cov[r][c] += w / total * d[r] * d[c];
            }
        }
    }
    (mean, cov)
}

fn split_sides(m: &MeshView, tris: &[u32]) -> Vec<bool> {
    let normals: Vec<(P3, f64)> = tris
        .iter()
        .map(|&t| {
            let [a, b, c] = m.tri(t as usize).map(|v| m.pos(v));
            (face_normal(m, t as usize), 0.5 * len3(cross3(sub3(b, a), sub3(c, a))))
        })
        .collect();
    let (mean, cov) = covariance(&normals);
    let (axis, lambda) = principal(cov);
    if lambda > 0.02 {
        return normals.iter().map(|(n, _)| crate::dot3(sub3(*n, mean), axis) >= 0.0).collect();
    }
    let centres: Vec<(P3, f64)> = tris
        .iter()
        .zip(&normals)
        .map(|(&t, (_, a))| {
            let [p, q, r] = m.tri(t as usize).map(|v| m.pos(v));
            ([(p[0] + q[0] + r[0]) / 3.0, (p[1] + q[1] + r[1]) / 3.0, (p[2] + q[2] + r[2]) / 3.0], *a)
        })
        .collect();
    let (mean, cov) = covariance(&centres);
    let (axis, _) = principal(cov);
    centres.iter().map(|(c, _)| crate::dot3(sub3(*c, mean), axis) >= 0.0).collect()
}

fn existing_ok(uv: &[P2], g: &ChartGeometry) -> bool {
    if uv.iter().any(|p| !p[0].is_finite() || !p[1].is_finite()) {
        return false;
    }
    let mut flipped = 0usize;
    let mut total = 0.0;
    for t in &g.tris {
        let a = crate::area2d(uv[t[0] as usize], uv[t[1] as usize], uv[t[2] as usize]);
        total += a;
        if a <= 0.0 {
            flipped += 1;
        }
    }
    total.abs() > 1e-12 && flipped * 10 < g.tris.len().max(1)
}

/// Flattens a chart conformally (with an optional relax) and scales it to its true size; local UVs in metres.
pub(crate) fn flatten(g: &ChartGeometry, start: Option<Vec<P2>>, relax: usize) -> (Vec<P2>, usize) {
    let mut uv = match start {
        Some(s) if existing_ok(&s, g) => s,
        _ => crate::lscm::projection(&g.pos, &g.tris),
    };
    let mut it = crate::lscm::conformal(&g.pos, &g.tris, &mut uv);
    if relax > 0 {
        it += crate::arap::arap(&g.pos, &g.tris, &mut uv, relax);
    }
    let area3: f64 = g.tris.iter().filter_map(|t| tri_local(t.map(|i| g.pos[i as usize])).map(|x| x.1)).sum();
    let area2 = signed_area(&uv, &g.tris);
    if area2 < 0.0 {
        uv.iter_mut().for_each(|p| p[0] = -p[0]);
    }
    if area2.abs() > 1e-300 && area3 > 0.0 {
        let s = (area3 / area2.abs()).sqrt();
        uv.iter_mut().for_each(|p| *p = [p[0] * s, p[1] * s]);
    }
    (uv, it)
}

/// Cuts the mesh into charts (marked seams, sharp edges, the existing layout's cuts, and automatic cuts until every
/// chart is a disc), flattens each by least squares conformal maps, scales each to its true area and packs them.
pub fn unwrap(m: &MeshView, topo: &Topology, opts: &UnwrapOptions) -> Result<(Rebuilt, UnwrapReport)> {
    let mut report = UnwrapReport::default();
    let mut cut = vec![false; topo.edges.len()];
    if opts.keep_existing && m.uvs.len() == m.positions.len() {
        for (c, u) in cut.iter_mut().zip(uv_cuts(m, topo)) {
            *c |= u;
        }
    }
    if let Some(a) = opts.angle.filter(|a| *a > 0.0) {
        for (c, u) in cut.iter_mut().zip(angle_cuts(m, topo, a)) {
            *c |= u;
        }
    }
    let (joins, bad_joins) = edge_lookup(topo, &opts.joins);
    for e in joins {
        cut[e] = false;
    }
    let (seams, bad_seams) = edge_lookup(topo, &opts.seams);
    for e in seams {
        cut[e] = true;
    }
    report.unknown_pairs = bad_joins + bad_seams;
    let mut charts: Charts = build_charts(m, topo, &cut);
    for _ in 0..SPLIT_PASSES {
        let geometry = chart_geometry(m, &charts);
        let per_chart = charts.triangles();
        let mut side = vec![false; m.triangles()];
        let mut split = false;
        for (id, g) in geometry.iter().enumerate() {
            if euler(g) == 1 || g.tris.len() < 2 {
                continue;
            }
            split = true;
            for (&t, s) in per_chart[id].iter().zip(split_sides(m, &per_chart[id])) {
                side[t as usize] = s;
            }
        }
        if !split {
            break;
        }
        let mut added = 0;
        for (e, edge) in topo.edges.iter().enumerate() {
            if cut[e] || edge.len != 2 {
                continue;
            }
            let cs = topo.corners(e);
            let (t1, t2) = (cs[0] as usize / 3, cs[1] as usize / 3);
            if charts.tri_chart[t1] == charts.tri_chart[t2] && side[t1] != side[t2] {
                cut[e] = true;
                added += 1;
            }
        }
        report.added_cuts += added;
        if added == 0 {
            break;
        }
        charts = build_charts(m, topo, &cut);
    }
    let geometry = chart_geometry(m, &charts);
    report.not_discs = geometry.iter().filter(|g| euler(g) != 1 && g.tris.len() > 1).count();
    report.charts = charts.count;
    report.cut_edges = topo.edges.iter().zip(&cut).filter(|(e, c)| **c && e.len == 2).count();
    let existing = if opts.keep_existing && m.uvs.len() == m.positions.len() { Some(crate::layout::chart_uvs(m, &charts)) } else { None };
    let mut class_uv = vec![[0.0; 2]; charts.classes];
    for g in &geometry {
        let start = existing.as_ref().map(|e| g.classes.iter().map(|&c| e[c as usize]).collect());
        let (uv, it) = flatten(g, start, opts.relax);
        report.iterations += it;
        for (k, p) in uv.into_iter().enumerate() {
            class_uv[g.classes[k] as usize] = p;
        }
    }
    pack_classes(&geometry, &mut class_uv, &opts.pack);
    Ok((rebuild_from_classes(m, &charts, &class_uv), report))
}
