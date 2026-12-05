use crate::arap::{chart_geometry, ChartGeometry};
use crate::layout::{chart_uvs, layout_charts, MeshView};
use crate::rebuild::{rebuild_from_classes, Rebuilt};
use crate::topo::Topology;
use crate::{area2d, tri_local, Result, UvError, P2};

const SEARCH_STEPS: usize = 24;

/// How `pack` places charts in the unit square.
#[derive(Clone, Debug)]
pub struct PackOptions {
    /// Gap between charts and to the border, in pixels of a `size` texture.
    pub margin_px: f64,
    /// Texture size the margin is measured in.
    pub size: u32,
    /// Allow quarter turns.
    pub rotate: bool,
    /// First turn every chart to its smallest bounding rectangle.
    pub fit: bool,
    /// Scale every chart by its 3D area so texel density is the same everywhere.
    pub uniform: bool,
}

impl Default for PackOptions {
    fn default() -> Self {
        PackOptions { margin_px: 4.0, size: 1024, rotate: true, fit: true, uniform: true }
    }
}

/// What a pack did.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct PackReport {
    /// Charts placed (stacked charts count once).
    pub charts: usize,
    /// Charts that lay exactly on another (a symmetry copy) and kept doing so.
    pub stacked: usize,
    /// Fraction of the unit square the charts cover.
    pub coverage: f64,
    /// Margin used in UV units.
    pub margin: f64,
}

#[derive(Clone, Copy, Debug, Default)]
struct Place {
    angle: f64,
    centre: P2,
    scale: f64,
    quarter: bool,
    at: P2,
    w: f64,
    h: f64,
}

fn rotate(p: P2, a: f64) -> P2 {
    let (s, c) = a.sin_cos();
    [c * p[0] - s * p[1], s * p[0] + c * p[1]]
}

fn hull(points: &[P2]) -> Vec<P2> {
    let mut p: Vec<P2> = points.to_vec();
    p.sort_by(|a, b| a[0].total_cmp(&b[0]).then(a[1].total_cmp(&b[1])));
    p.dedup();
    if p.len() < 3 {
        return p;
    }
    let cross = |o: P2, a: P2, b: P2| (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
    let mut h: Vec<P2> = Vec::with_capacity(2 * p.len());
    for pass in 0..2 {
        let start = h.len();
        let iter: Box<dyn Iterator<Item = &P2>> = if pass == 0 { Box::new(p.iter()) } else { Box::new(p.iter().rev()) };
        for &q in iter {
            while h.len() >= start + 2 && cross(h[h.len() - 2], h[h.len() - 1], q) <= 0.0 {
                h.pop();
            }
            h.push(q);
        }
        h.pop();
    }
    h
}

fn bounds(points: &[P2]) -> (P2, P2) {
    let mut lo = [f64::INFINITY; 2];
    let mut hi = [f64::NEG_INFINITY; 2];
    for p in points {
        for k in 0..2 {
            lo[k] = lo[k].min(p[k]);
            hi[k] = hi[k].max(p[k]);
        }
    }
    (lo, hi)
}

fn best_angle(points: &[P2]) -> f64 {
    let h = hull(points);
    if h.len() < 3 {
        return 0.0;
    }
    let mut best = (f64::INFINITY, 0.0);
    for i in 0..h.len() {
        let (a, b) = (h[i], h[(i + 1) % h.len()]);
        let ang = -(b[1] - a[1]).atan2(b[0] - a[0]);
        let r: Vec<P2> = h.iter().map(|p| rotate(*p, ang)).collect();
        let (lo, hi) = bounds(&r);
        let area = (hi[0] - lo[0]) * (hi[1] - lo[1]);
        if area < best.0 - 1e-15 {
            best = (area, ang);
        }
    }
    best.1
}

struct Skyline {
    width: f64,
    segs: Vec<(f64, f64, f64)>,
}

impl Skyline {
    fn new(width: f64) -> Self {
        Skyline { width, segs: vec![(0.0, 0.0, width)] }
    }

    fn fit(&self, w: f64) -> Option<(f64, f64)> {
        let mut best: Option<(f64, f64)> = None;
        for i in 0..self.segs.len() {
            let x = self.segs[i].0;
            if x + w > self.width + 1e-12 {
                break;
            }
            let mut y: f64 = 0.0;
            for s in &self.segs[i..] {
                if s.0 >= x + w - 1e-12 {
                    break;
                }
                y = y.max(s.1);
            }
            if best.is_none_or(|(by, _)| y < by - 1e-12) {
                best = Some((y, x));
            }
        }
        best.map(|(y, x)| (x, y))
    }

    fn add(&mut self, x: f64, y: f64, w: f64) {
        let end = x + w;
        let mut out = Vec::with_capacity(self.segs.len() + 2);
        for &(sx, sy, sw) in &self.segs {
            let se = sx + sw;
            if se <= x + 1e-15 || sx >= end - 1e-15 {
                out.push((sx, sy, sw));
                continue;
            }
            if sx < x {
                out.push((sx, sy, x - sx));
            }
            if se > end {
                out.push((end, sy, se - end));
            }
        }
        out.push((x, y, w));
        out.sort_by(|a, b| a.0.total_cmp(&b.0));
        let mut merged: Vec<(f64, f64, f64)> = Vec::with_capacity(out.len());
        for s in out {
            match merged.last_mut() {
                Some(l) if (l.1 - s.1).abs() < 1e-15 => l.2 = s.0 + s.2 - l.0,
                _ => merged.push(s),
            }
        }
        self.segs = merged;
    }
}

fn place_all(boxes: &[(usize, f64, f64)], k: f64, m: f64, rotate: bool) -> Option<Vec<(usize, P2, bool)>> {
    let inner = 1.0 - m;
    let mut sky = Skyline::new(inner);
    let mut out = Vec::with_capacity(boxes.len());
    for &(id, w, h) in boxes {
        let mut choice: Option<(f64, f64, f64, bool, f64)> = None;
        let mut options = vec![(w, h, false)];
        if rotate && (w - h).abs() > 1e-12 {
            options.push((h, w, true));
        }
        for (bw, bh, turned) in options {
            let (pw, ph) = (bw * k + m, bh * k + m);
            if let Some((x, y)) = sky.fit(pw) {
                let top = y + ph;
                if top <= inner + 1e-12 && choice.is_none_or(|c| top < c.0 - 1e-12) {
                    choice = Some((top, x, y, turned, pw));
                }
            }
        }
        let (top, x, y, turned, pw) = choice?;
        sky.add(x, top, pw);
        out.push((id, [x + m, y + m], turned));
    }
    Some(out)
}

/// Packs the charts whose flattened positions are in `class_uv` into the unit square (each chart possibly scaled by
/// its 3D area, turned to its smallest rectangle and by quarter turns), deterministically.
pub(crate) fn pack_classes(geometry: &[ChartGeometry], class_uv: &mut [P2], opts: &PackOptions) -> PackReport {
    let margin = if opts.size > 0 { (opts.margin_px.max(0.0) / opts.size as f64).min(0.25) } else { 0.0 };
    let mut places = vec![Place::default(); geometry.len()];
    let mut leader: Vec<Option<usize>> = vec![None; geometry.len()];
    let mut seen: std::collections::HashMap<(usize, [i64; 4], bool), usize> = std::collections::HashMap::new();
    let mut boxes = Vec::new();
    let mut total_area = 0.0;
    for (id, g) in geometry.iter().enumerate() {
        let pts: Vec<P2> = g.classes.iter().map(|&c| class_uv[c as usize]).collect();
        if pts.is_empty() {
            continue;
        }
        let (lo, hi) = bounds(&pts);
        let q = |x: f64| (x * 1e6).round() as i64;
        let signed: f64 = g.tris.iter().map(|t| area2d(pts[t[0] as usize], pts[t[1] as usize], pts[t[2] as usize])).sum();
        let bbox = [q(lo[0]), q(lo[1]), q(hi[0]), q(hi[1])];
        if let Some(&first) = seen.get(&(g.tris.len(), bbox, signed < 0.0)) {
            leader[id] = Some(first);
            continue;
        }
        seen.entry((g.tris.len(), bbox, signed >= 0.0)).or_insert(id);
        let a2: f64 = g.tris.iter().map(|t| area2d(pts[t[0] as usize], pts[t[1] as usize], pts[t[2] as usize]).abs()).sum();
        let a3: f64 = g.tris.iter().filter_map(|t| tri_local(t.map(|i| g.pos[i as usize])).map(|x| x.1)).sum();
        let scale = if opts.uniform && a2 > 1e-300 && a3 > 0.0 { (a3 / a2).sqrt() } else { 1.0 };
        let centre = [(lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5];
        let angle = if opts.fit { best_angle(&pts) } else { 0.0 };
        let moved: Vec<P2> = pts.iter().map(|p| rotate([(p[0] - centre[0]) * scale, (p[1] - centre[1]) * scale], angle)).collect();
        let (lo2, hi2) = bounds(&moved);
        let (mut w, mut h) = (hi2[0] - lo2[0], hi2[1] - lo2[1]);
        let mut extra = 0.0;
        if opts.fit && h > w {
            extra = std::f64::consts::FRAC_PI_2;
            std::mem::swap(&mut w, &mut h);
        }
        total_area += a2 * scale * scale;
        places[id] = Place { angle: angle + extra, centre, scale, quarter: false, at: [0.0, 0.0], w: w.max(1e-12), h: h.max(1e-12) };
        boxes.push((id, places[id].w, places[id].h));
    }
    boxes.sort_by(|a, b| b.1.max(b.2).total_cmp(&a.1.max(a.2)).then((b.1 * b.2).total_cmp(&(a.1 * a.2))).then(a.0.cmp(&b.0)));
    let biggest = boxes.iter().map(|b| b.1.max(b.2)).fold(0.0, f64::max).max(1e-12);
    let mut use_margin = margin;
    let mut placed = None;
    for _ in 0..2 {
        let mut lo = 0.0;
        let mut hi = (1.0 - 2.0 * use_margin).max(1e-9) / biggest;
        if let Some(p) = place_all(&boxes, hi, use_margin, opts.rotate) {
            placed = Some((hi, p));
        } else {
            for _ in 0..SEARCH_STEPS {
                let mid = 0.5 * (lo + hi);
                match place_all(&boxes, mid, use_margin, opts.rotate) {
                    Some(p) => {
                        lo = mid;
                        placed = Some((mid, p));
                    }
                    None => hi = mid,
                }
            }
        }
        if placed.is_some() {
            break;
        }
        use_margin = 0.0;
    }
    let (k, list) = placed.unwrap_or((0.0, Vec::new()));
    for (id, at, turned) in list {
        places[id].at = at;
        places[id].quarter = turned;
    }
    let mut stacked = 0;
    for (id, g) in geometry.iter().enumerate() {
        let p = match leader[id] {
            Some(l) => {
                stacked += 1;
                places[l]
            }
            None => places[id],
        };
        let mut pts: Vec<P2> = g
            .classes
            .iter()
            .map(|&c| {
                let q = class_uv[c as usize];
                let r = rotate([(q[0] - p.centre[0]) * p.scale * k, (q[1] - p.centre[1]) * p.scale * k], p.angle);
                if p.quarter {
                    rotate(r, std::f64::consts::FRAC_PI_2)
                } else {
                    r
                }
            })
            .collect();
        let (lo, _) = bounds(&pts);
        for q in pts.iter_mut() {
            *q = [q[0] - lo[0] + p.at[0], q[1] - lo[1] + p.at[1]];
        }
        for (i, q) in pts.into_iter().enumerate() {
            class_uv[g.classes[i] as usize] = q;
        }
    }
    PackReport { charts: boxes.len(), stacked, coverage: total_area * k * k, margin: use_margin }
}

/// Packs the charts of a layout as they stand.
pub fn pack(m: &MeshView, topo: &Topology, opts: &PackOptions) -> Result<(Rebuilt, PackReport)> {
    if m.uvs.len() != m.positions.len() {
        return Err(UvError("the mesh has no UVs in this set to pack; unwrap it first".into()));
    }
    let charts = layout_charts(m, topo);
    let geometry = chart_geometry(m, &charts);
    let mut uv = chart_uvs(m, &charts);
    let report = pack_classes(&geometry, &mut uv, opts);
    Ok((rebuild_from_classes(m, &charts, &uv), report))
}
