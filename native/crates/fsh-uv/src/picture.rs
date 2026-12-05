use crate::charts::Charts;
use crate::layout::MeshView;
use crate::seams::uv_cuts;
use crate::topo::{next, Topology, NO_EDGE};
use crate::P2;
use std::fmt::Write;

/// How a layout picture is drawn.
#[derive(Clone, Debug)]
pub struct PictureOptions {
    /// Side in pixels.
    pub size: u32,
    /// Fill charts (each its own tint, or the stretch colour when `stretch` is given to the call).
    pub fill: bool,
    /// Draw a grid of eighths.
    pub grid: bool,
    /// Background colour, or transparent.
    pub background: Option<[u8; 4]>,
}

impl Default for PictureOptions {
    fn default() -> Self {
        PictureOptions { size: 2048, fill: true, grid: false, background: None }
    }
}

/// What a layout line is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum SegmentKind {
    /// An edge inside a chart.
    Inner,
    /// A cut between charts.
    Seam,
    /// An open edge of the mesh.
    Border,
}

/// One line of a layout in UV units.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Segment {
    /// Start.
    pub a: [f32; 2],
    /// End.
    pub b: [f32; 2],
    /// Kind.
    pub kind: SegmentKind,
}

/// The layout's lines: each inner edge once, each seam once per side, each border edge.
pub fn segments(m: &MeshView, topo: &Topology) -> Vec<Segment> {
    let cuts = uv_cuts(m, topo);
    let mut out = Vec::with_capacity(m.indices.len());
    for c in 0..m.indices.len() {
        let e = topo.corner_edge[c];
        if e == NO_EDGE {
            continue;
        }
        let edge = topo.edges[e as usize];
        let kind = if edge.len == 1 {
            SegmentKind::Border
        } else if cuts[e as usize] {
            SegmentKind::Seam
        } else {
            if topo.corners(e as usize)[0] as usize != c {
                continue;
            }
            SegmentKind::Inner
        };
        let (a, b) = (m.uv(m.indices[c]), m.uv(m.indices[next(c)]));
        out.push(Segment { a: [a[0] as f32, a[1] as f32], b: [b[0] as f32, b[1] as f32], kind });
    }
    out
}

/// Calls `hit(x, y)` for every pixel whose centre lies inside the triangle (pixel coordinates, either winding).
pub(crate) fn cover(p: [P2; 3], w: usize, h: usize, mut hit: impl FnMut(usize, usize)) {
    let area = (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[1][1] - p[0][1]) * (p[2][0] - p[0][0]);
    if !crate::above(area.abs(), 1e-12) || p.iter().any(|q| !q[0].is_finite() || !q[1].is_finite()) {
        return;
    }
    let lo_x = p.iter().map(|q| q[0]).fold(f64::INFINITY, f64::min).floor().max(0.0) as usize;
    let hi_x = (p.iter().map(|q| q[0]).fold(f64::NEG_INFINITY, f64::max).ceil().min(w as f64)) as usize;
    let lo_y = p.iter().map(|q| q[1]).fold(f64::INFINITY, f64::min).floor().max(0.0) as usize;
    let hi_y = (p.iter().map(|q| q[1]).fold(f64::NEG_INFINITY, f64::max).ceil().min(h as f64)) as usize;
    let s = area.signum();
    for y in lo_y..hi_y {
        let cy = y as f64 + 0.5;
        for x in lo_x..hi_x {
            let cx = x as f64 + 0.5;
            let mut inside = true;
            for k in 0..3 {
                let (a, b) = (p[k], p[(k + 1) % 3]);
                let e = (b[0] - a[0]) * (cy - a[1]) - (b[1] - a[1]) * (cx - a[0]);
                if e * s < 0.0 {
                    inside = false;
                    break;
                }
            }
            if inside {
                hit(x, y);
            }
        }
    }
}

fn hsv(h: f64, s: f64, v: f64) -> [u8; 3] {
    let i = (h * 6.0).floor();
    let f = h * 6.0 - i;
    let (p, q, t) = (v * (1.0 - s), v * (1.0 - f * s), v * (1.0 - (1.0 - f) * s));
    let (r, g, b) = match i as i64 % 6 {
        0 => (v, t, p),
        1 => (q, v, p),
        2 => (p, v, t),
        3 => (p, q, v),
        4 => (t, p, v),
        _ => (v, p, q),
    };
    [(r * 255.0).round() as u8, (g * 255.0).round() as u8, (b * 255.0).round() as u8]
}

fn chart_colour(id: u32) -> [u8; 3] {
    hsv((id as f64 * 0.618_033_988_75).fract(), 0.42, 0.78)
}

/// The heatmap colour of a stretch value: blue at none, yellow at 1.5, red from 2 on.
pub(crate) fn stretch_colour(s: f32) -> [u8; 3] {
    let stops: [(f32, [f32; 3]); 3] = [(1.0, [64.0, 132.0, 222.0]), (1.5, [236.0, 200.0, 72.0]), (2.0, [222.0, 64.0, 52.0])];
    if s <= stops[0].0 {
        return stops[0].1.map(|c| c as u8);
    }
    for w in stops.windows(2) {
        if s <= w[1].0 {
            let t = (s - w[0].0) / (w[1].0 - w[0].0);
            return [0, 1, 2].map(|k| (w[0].1[k] + (w[1].1[k] - w[0].1[k]) * t).round() as u8);
        }
    }
    stops[2].1.map(|c| c as u8)
}

fn hex(c: [u8; 3]) -> String {
    format!("#{:02x}{:02x}{:02x}", c[0], c[1], c[2])
}

const INNER: [u8; 3] = [40, 44, 52];
const SEAM: [u8; 3] = [255, 140, 40];
const BORDER: [u8; 3] = [16, 18, 22];
const GRID: [u8; 3] = [150, 156, 168];

/// The layout as SVG text: the unit square at `size` pixels (v up), charts filled, inner edges thin, seams and
/// borders strong. `stretch` (one value per triangle) colours the fill as a heatmap.
pub fn svg(m: &MeshView, topo: &Topology, charts: &Charts, stretch: Option<&[f32]>, opts: &PictureOptions) -> String {
    let n = opts.size.max(16) as f64;
    let xy = |p: [f64; 2]| (p[0] * n, (1.0 - p[1]) * n);
    let mut s = String::new();
    let _ = writeln!(s, "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"{0}\" height=\"{0}\" viewBox=\"0 0 {0} {0}\">", n as u32);
    if let Some(b) = opts.background {
        let _ = writeln!(s, "<rect width=\"{n}\" height=\"{n}\" fill=\"{}\" fill-opacity=\"{:.3}\"/>", hex([b[0], b[1], b[2]]), b[3] as f64 / 255.0);
    }
    if opts.grid {
        let mut d = String::new();
        for i in 1..8 {
            let g = n * i as f64 / 8.0;
            let _ = write!(d, "M{g:.2} 0V{n:.2}M0 {g:.2}H{n:.2}");
        }
        let _ = writeln!(s, "<path d=\"{d}\" stroke=\"{}\" stroke-width=\"1\" fill=\"none\" opacity=\"0.5\"/>", hex(GRID));
    }
    if opts.fill && m.uvs.len() == m.positions.len() {
        match stretch {
            Some(st) => {
                for t in 0..m.triangles() {
                    let p = m.tri(t).map(|i| xy(m.uv(i)));
                    let c = stretch_colour(st.get(t).copied().unwrap_or(1.0));
                    let _ = writeln!(s, "<path d=\"M{:.2} {:.2}L{:.2} {:.2}L{:.2} {:.2}Z\" fill=\"{}\"/>", p[0].0, p[0].1, p[1].0, p[1].1, p[2].0, p[2].1, hex(c));
                }
            }
            None => {
                let mut paths = vec![String::new(); charts.count];
                for t in 0..m.triangles() {
                    let p = m.tri(t).map(|i| xy(m.uv(i)));
                    let d = &mut paths[charts.tri_chart[t] as usize];
                    let _ = write!(d, "M{:.2} {:.2}L{:.2} {:.2}L{:.2} {:.2}Z", p[0].0, p[0].1, p[1].0, p[1].1, p[2].0, p[2].1);
                }
                for (id, d) in paths.iter().enumerate() {
                    if !d.is_empty() {
                        let _ = writeln!(s, "<path d=\"{d}\" fill=\"{}\" fill-opacity=\"0.85\"/>", hex(chart_colour(id as u32)));
                    }
                }
            }
        }
    }
    let mut lines = [String::new(), String::new(), String::new()];
    for seg in segments(m, topo) {
        let (a, b) = (xy([seg.a[0] as f64, seg.a[1] as f64]), xy([seg.b[0] as f64, seg.b[1] as f64]));
        let k = match seg.kind {
            SegmentKind::Inner => 0,
            SegmentKind::Seam => 1,
            SegmentKind::Border => 2,
        };
        let _ = write!(lines[k], "M{:.2} {:.2}L{:.2} {:.2}", a.0, a.1, b.0, b.1);
    }
    let style = [(INNER, 0.6, 0.7), (SEAM, 1.6, 1.0), (BORDER, 1.6, 1.0)];
    for (d, (c, w, o)) in lines.iter().zip(style) {
        if !d.is_empty() {
            let _ = writeln!(s, "<path d=\"{d}\" stroke=\"{}\" stroke-width=\"{w}\" stroke-opacity=\"{o}\" fill=\"none\" stroke-linecap=\"round\"/>", hex(c));
        }
    }
    let _ = writeln!(s, "<rect x=\"0.5\" y=\"0.5\" width=\"{0:.1}\" height=\"{0:.1}\" fill=\"none\" stroke=\"{1}\" stroke-width=\"1\"/>", n - 1.0, hex(GRID));
    s.push_str("</svg>\n");
    s
}

fn blend(px: &mut [u8], c: [u8; 3], a: f32) {
    for k in 0..3 {
        px[k] = (px[k] as f32 * (1.0 - a) + c[k] as f32 * a).round() as u8;
    }
    px[3] = (px[3] as f32 + (255.0 - px[3] as f32) * a).round() as u8;
}

fn line(img: &mut [u8], n: usize, a: (f64, f64), b: (f64, f64), c: [u8; 3], width: f64, alpha: f32) {
    let len = ((b.0 - a.0).powi(2) + (b.1 - a.1).powi(2)).sqrt();
    let steps = (len * 2.0).ceil().max(1.0) as usize;
    let r = (width * 0.5).max(0.5);
    let ri = r.ceil() as i64;
    let mut last = (i64::MIN, i64::MIN);
    for i in 0..=steps {
        let t = i as f64 / steps as f64;
        let (x, y) = (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t);
        let (cx, cy) = (x.floor() as i64, y.floor() as i64);
        if (cx, cy) == last {
            continue;
        }
        last = (cx, cy);
        for dy in -ri + 1..ri {
            for dx in -ri + 1..ri {
                let (px, py) = (cx + dx, cy + dy);
                if px < 0 || py < 0 || px >= n as i64 || py >= n as i64 {
                    continue;
                }
                let i = (py as usize * n + px as usize) * 4;
                blend(&mut img[i..i + 4], c, alpha);
            }
        }
    }
}

/// The same picture as `svg` as RGBA bytes, `size` by `size`, rows from the top (v = 1).
pub fn raster(m: &MeshView, topo: &Topology, charts: &Charts, stretch: Option<&[f32]>, opts: &PictureOptions) -> Vec<u8> {
    let n = opts.size.max(16) as usize;
    let mut img = vec![0u8; n * n * 4];
    if let Some(b) = opts.background {
        for px in img.as_chunks_mut::<4>().0 {
            *px = b;
        }
    }
    let xy = |p: [f64; 2]| (p[0] * n as f64, (1.0 - p[1]) * n as f64);
    if opts.grid {
        for i in 1..8 {
            let g = (n * i / 8) as f64;
            line(&mut img, n, (g, 0.0), (g, n as f64), GRID, 1.0, 0.5);
            line(&mut img, n, (0.0, g), (n as f64, g), GRID, 1.0, 0.5);
        }
    }
    if opts.fill && m.uvs.len() == m.positions.len() {
        for t in 0..m.triangles() {
            let p = m.tri(t).map(|i| {
                let q = xy(m.uv(i));
                [q.0, q.1]
            });
            let c = match stretch {
                Some(st) => stretch_colour(st.get(t).copied().unwrap_or(1.0)),
                None => chart_colour(charts.tri_chart[t]),
            };
            let a = if stretch.is_some() { 1.0 } else { 0.85 };
            cover(p, n, n, |x, y| {
                let i = (y * n + x) * 4;
                blend(&mut img[i..i + 4], c, a);
            });
        }
    }
    let w = (n as f64 / 1024.0).max(1.0);
    let segs = segments(m, topo);
    for kind in [SegmentKind::Inner, SegmentKind::Seam, SegmentKind::Border] {
        let (c, width, alpha) = match kind {
            SegmentKind::Inner => (INNER, w, 0.7),
            SegmentKind::Seam => (SEAM, 2.0 * w, 1.0),
            SegmentKind::Border => (BORDER, 2.0 * w, 1.0),
        };
        for s in segs.iter().filter(|s| s.kind == kind) {
            line(&mut img, n, xy([s.a[0] as f64, s.a[1] as f64]), xy([s.b[0] as f64, s.b[1] as f64]), c, width, alpha);
        }
    }
    img
}
