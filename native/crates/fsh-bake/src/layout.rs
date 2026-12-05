use crate::raster::{centres, NONE};
use crate::surface::{unit, uv_derivatives, Surface};
use fsh_core::{orthonormal_basis, Vec2, Vec3, Vec4};
use std::collections::HashMap;

/// Where each triangle of a surface lands in the baked pictures: a uv per layout vertex (v up), the surface vertex it
/// copies, and three layout vertices per triangle in the surface's triangle order.
#[derive(Clone, Debug, PartialEq)]
pub struct Layout {
    /// Uv per layout vertex.
    pub uvs: Vec<Vec2>,
    /// Surface vertex each layout vertex copies.
    pub source: Vec<u32>,
    /// Three layout vertices per surface triangle.
    pub indices: Vec<u32>,
    /// True for an atlas made by `atlas`, false for the surface's own uv set 0.
    pub atlas: bool,
    /// Gutter in texels around every chart (atlases only).
    pub padding: u32,
}

/// Why a surface's own uvs cannot carry a bake.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum UvIssue {
    /// No uv set 0.
    Missing,
    /// A uv lies outside the unit square.
    OutsideUnitSquare,
    /// Triangles share texels (mirrored or stacked islands).
    Overlapping,
    /// Triangles with area have no area in uv space.
    Degenerate,
}

impl std::fmt::Display for UvIssue {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(match self {
            UvIssue::Missing => "it has no uvs",
            UvIssue::OutsideUnitSquare => "its uvs leave the unit square",
            UvIssue::Overlapping => "its uvs overlap",
            UvIssue::Degenerate => "some of its triangles have no uv area",
        })
    }
}

/// Share of texels claimed twice tolerated in a surface's own uvs.
const OVERLAP_SHARE: f64 = 0.002;
/// Share of the surface area tolerated on triangles without uv area.
const DEGENERATE_SHARE: f64 = 0.01;
/// Uv slack beyond the unit square.
const UV_SLACK: f32 = 1.0e-4;

/// The surface's uv set 0 as a layout, when it lies in the unit square, has area wherever the surface has, and does not
/// overlap at `size` by `size` texels.
pub fn own_layout(s: &Surface, size: u32) -> Result<Layout, UvIssue> {
    let Some(uv) = s.uvs.first().filter(|u| u.len() == s.positions.len() && !u.is_empty()) else { return Err(UvIssue::Missing) };
    if uv.iter().any(|p| !p.is_finite() || p.x < -UV_SLACK || p.y < -UV_SLACK || p.x > 1.0 + UV_SLACK || p.y > 1.0 + UV_SLACK) {
        return Err(UvIssue::OutsideUnitSquare);
    }
    let (mut total, mut flat) = (0.0f64, 0.0f64);
    for t in 0..s.triangle_count() {
        let Some(c) = s.corners(t) else { continue };
        let a = s.area(t) as f64;
        total += a;
        let q = c.map(|i| uv[i]);
        if (q[1] - q[0]).perp_dot(q[2] - q[0]).abs() < 1.0e-12 {
            flat += a;
        }
    }
    if total > 0.0 && flat / total > DEGENERATE_SHARE {
        return Err(UvIssue::Degenerate);
    }
    let mut seen = vec![0u8; size as usize * size as usize];
    let (mut covered, mut twice) = (0u64, 0u64);
    centres(uv, s.indices, size, |i, _| {
        match seen[i] {
            0 => covered += 1,
            1 => twice += 1,
            _ => {}
        }
        seen[i] = seen[i].saturating_add(1);
    });
    if covered > 0 && twice as f64 / covered as f64 > OVERLAP_SHARE {
        return Err(UvIssue::Overlapping);
    }
    Ok(Layout { uvs: uv.clone(), source: (0..s.positions.len() as u32).collect(), indices: s.indices.to_vec(), atlas: false, padding: 0 })
}

/// Cosine of the largest angle between a triangle's normal and its chart's axis.
const CHART_COS: f32 = 0.766;
/// Rotations tried when fitting a chart's bounding box.
const TURNS: usize = 18;

struct Chart {
    tris: Vec<u32>,
    axis: Vec3,
    turn: f32,
    lo: Vec2,
    size: Vec2,
    point: bool,
}

fn weld(s: &Surface) -> Vec<u32> {
    let mut ids: HashMap<[u32; 3], u32> = HashMap::new();
    s.positions
        .iter()
        .map(|p| {
            let k = [p.x.to_bits(), p.y.to_bits(), p.z.to_bits()];
            let next = ids.len() as u32;
            *ids.entry(k).or_insert(next)
        })
        .collect()
}

fn neighbours(s: &Surface, welded: &[u32]) -> (Vec<u32>, Vec<u32>) {
    let n = s.triangle_count();
    let mut edges: Vec<(u32, u32, u32)> = Vec::with_capacity(n * 3);
    for t in 0..n {
        let Some(c) = s.corners(t) else { continue };
        for k in 0..3 {
            let (a, b) = (welded[c[k]], welded[c[(k + 1) % 3]]);
            if a != b {
                edges.push((a.min(b), a.max(b), t as u32));
            }
        }
    }
    edges.sort_unstable();
    let mut pairs: Vec<(u32, u32)> = Vec::new();
    let mut i = 0;
    while i < edges.len() {
        let mut j = i + 1;
        while j < edges.len() && edges[j].0 == edges[i].0 && edges[j].1 == edges[i].1 {
            j += 1;
        }
        for a in i..j {
            for b in i..j {
                if edges[a].2 != edges[b].2 {
                    pairs.push((edges[a].2, edges[b].2));
                }
            }
        }
        i = j;
    }
    pairs.sort_unstable();
    pairs.dedup();
    let mut start = vec![0u32; n + 1];
    for &(a, _) in &pairs {
        start[a as usize + 1] += 1;
    }
    for t in 0..n {
        start[t + 1] += start[t];
    }
    (start, pairs.into_iter().map(|(_, b)| b).collect())
}

fn grow(s: &Surface, normals: &[Option<Vec3>], start: &[u32], adj: &[u32]) -> (Vec<Vec<u32>>, Vec<u32>) {
    let n = s.triangle_count();
    let mut chart_of = vec![NONE; n];
    let mut charts = Vec::new();
    let mut flat = Vec::new();
    for seed in 0..n {
        if chart_of[seed] != NONE {
            continue;
        }
        let Some(axis) = normals[seed] else {
            flat.push(seed as u32);
            continue;
        };
        let id = charts.len() as u32;
        chart_of[seed] = id;
        let mut tris = vec![seed as u32];
        let mut head = 0;
        while head < tris.len() {
            let t = tris[head] as usize;
            head += 1;
            for &u in &adj[start[t] as usize..start[t + 1] as usize] {
                let u = u as usize;
                if chart_of[u] == NONE && normals[u].is_some_and(|nu| nu.dot(axis) >= CHART_COS) {
                    chart_of[u] = id;
                    tris.push(u as u32);
                }
            }
        }
        charts.push(tris);
    }
    (charts, flat)
}

fn flat_coords(p: Vec3, axis: Vec3, turn: f32) -> Vec2 {
    let (bu, bv) = orthonormal_basis(axis);
    let (x, y) = (p.dot(bu), p.dot(bv));
    let (sn, cs) = turn.sin_cos();
    Vec2::new(cs * x - sn * y, sn * x + cs * y)
}

fn fit(s: &Surface, tris: Vec<u32>, axis: Vec3) -> Chart {
    let mut verts: Vec<Vec3> = Vec::with_capacity(tris.len() * 3);
    for &t in &tris {
        if let Some(p) = s.triangle(t as usize) {
            verts.extend_from_slice(&p);
        }
    }
    let mut turns: Vec<f32> = (0..TURNS).map(|k| k as f32 * std::f32::consts::FRAC_PI_2 / TURNS as f32).collect();
    if tris.len() == 1 && verts.len() == 3 {
        let q: Vec<Vec2> = verts.iter().map(|p| flat_coords(*p, axis, 0.0)).collect();
        let longest = (0..3).max_by(|&a, &b| (q[(a + 1) % 3] - q[a]).length().total_cmp(&(q[(b + 1) % 3] - q[b]).length())).unwrap_or(0);
        let d = q[(longest + 1) % 3] - q[longest];
        turns.insert(0, -d.y.atan2(d.x));
    }
    let mut best = (f32::INFINITY, 0.0f32, Vec2::ZERO, Vec2::ZERO);
    for turn in turns {
        let (mut lo, mut hi) = (Vec2::splat(f32::INFINITY), Vec2::splat(f32::NEG_INFINITY));
        for p in &verts {
            let q = flat_coords(*p, axis, turn);
            lo = lo.min(q);
            hi = hi.max(q);
        }
        let size = (hi - lo).max(Vec2::ZERO);
        let area = size.x * size.y + 1.0e-12 * (size.x + size.y);
        if area < best.0 {
            best = (area, turn, lo, size);
        }
    }
    let (lo, size) = if best.0.is_finite() { (best.2, best.3) } else { (Vec2::ZERO, Vec2::ZERO) };
    Chart { tris, axis, turn: best.1, lo, size, point: false }
}

struct Placed {
    at: Vec<(u32, u32)>,
    scale: f32,
}

fn cell(c: &Chart, scale: f32, pad: u32) -> (u32, u32) {
    let w = ((c.size.x * scale).ceil().max(1.0) as u32).saturating_add(2 * pad);
    let h = ((c.size.y * scale).ceil().max(1.0) as u32).saturating_add(2 * pad);
    (w, h)
}

fn shelf(charts: &[Chart], order: &[usize], scale: f32, pad: u32, size: u32) -> Option<Vec<(u32, u32)>> {
    let mut at = vec![(0, 0); charts.len()];
    let (mut x, mut y, mut row) = (0u32, 0u32, 0u32);
    for &i in order {
        let (w, h) = cell(&charts[i], scale, pad);
        if w > size || h > size {
            return None;
        }
        if x + w > size {
            y = y.checked_add(row)?;
            x = 0;
            row = 0;
        }
        if y + h > size {
            return None;
        }
        at[i] = (x, y);
        x += w;
        row = row.max(h);
    }
    Some(at)
}

/// Charts above which the skyline gives way to shelves (the skyline costs charts times segments).
const SKYLINE_CHARTS: usize = 2048;

fn skyline(charts: &[Chart], order: &[usize], scale: f32, pad: u32, size: u32) -> Option<Vec<(u32, u32)>> {
    let mut at = vec![(0, 0); charts.len()];
    let mut line: Vec<(u32, u32, u32)> = vec![(0, 0, size)];
    for &i in order {
        let (w, h) = cell(&charts[i], scale, pad);
        if w > size || h > size {
            return None;
        }
        let mut best: Option<(u32, u32, usize)> = None;
        for s in 0..line.len() {
            let x = line[s].0;
            if x + w > size {
                break;
            }
            let mut y = 0;
            let mut k = s;
            while k < line.len() && line[k].0 < x + w {
                y = y.max(line[k].1);
                k += 1;
            }
            if y + h <= size && best.is_none_or(|(by, bx, _)| (y, x) < (by, bx)) {
                best = Some((y, x, s));
            }
        }
        let (y, x, s) = best?;
        at[i] = (x, y);
        let end = x + w;
        let mut next: Vec<(u32, u32, u32)> = Vec::with_capacity(line.len() + 2);
        next.extend_from_slice(&line[..s]);
        next.push((x, y + h, w));
        for &(sx, sy, sw) in &line[s..] {
            let sx_end = sx + sw;
            if sx_end <= end {
                continue;
            }
            let nx = sx.max(end);
            next.push((nx, sy, sx_end - nx));
        }
        let mut merged: Vec<(u32, u32, u32)> = Vec::with_capacity(next.len());
        for seg in next {
            match merged.last_mut() {
                Some(last) if last.1 == seg.1 && last.0 + last.2 == seg.0 => last.2 += seg.2,
                _ => merged.push(seg),
            }
        }
        line = merged;
    }
    Some(at)
}

fn arrange(charts: &[Chart], order: &[usize], scale: f32, pad: u32, size: u32) -> Option<Vec<(u32, u32)>> {
    if charts.len() <= SKYLINE_CHARTS {
        skyline(charts, order, scale, pad, size)
    } else {
        shelf(charts, order, scale, pad, size)
    }
}

fn pack(charts: &[Chart], size: u32, pad: u32) -> Option<Placed> {
    let mut order: Vec<usize> = (0..charts.len()).collect();
    order.sort_by(|&a, &b| charts[b].size.y.total_cmp(&charts[a].size.y).then(charts[b].size.x.total_cmp(&charts[a].size.x)).then(a.cmp(&b)));
    let area: f64 = charts.iter().map(|c| c.size.x as f64 * c.size.y as f64).sum();
    let widest = charts.iter().map(|c| c.size.x.max(c.size.y)).fold(0.0f32, f32::max);
    let mut hi = if area > 0.0 { ((size as f64) / area.sqrt()) as f32 } else { size as f32 };
    if widest > 0.0 {
        hi = hi.min(size as f32 / widest);
    }
    let mut lo = 0.0f32;
    let mut best = arrange(charts, &order, lo, pad, size)?;
    if let Some(at) = arrange(charts, &order, hi, pad, size) {
        return Some(Placed { at, scale: hi });
    }
    for _ in 0..24 {
        let mid = 0.5 * (lo + hi);
        match arrange(charts, &order, mid, pad, size) {
            Some(at) => {
                lo = mid;
                best = at;
            }
            None => hi = mid,
        }
    }
    Some(Placed { at: best, scale: lo })
}

fn assemble(s: &Surface, charts: &[Chart], placed: &Placed, size: u32, pad: u32) -> Layout {
    let n = s.triangle_count();
    let mut out = Layout { uvs: Vec::new(), source: Vec::new(), indices: vec![0; n * 3], atlas: true, padding: pad };
    let px = 1.0 / size as f32;
    for (ci, c) in charts.iter().enumerate() {
        let (ox, oy) = placed.at[ci];
        let mut slot: HashMap<usize, u32> = HashMap::new();
        let mut parked: Option<u32> = None;
        for &t in &c.tris {
            let t = t as usize;
            let corners = s.corners(t);
            let Some(corners) = corners.filter(|_| !c.point) else {
                let v = *parked.get_or_insert_with(|| {
                    let centre = (pad as f32 + 0.5) * px;
                    out.uvs.push(Vec2::new(ox as f32 * px + centre, 1.0 - oy as f32 * px - centre));
                    out.source.push(corners.map_or(0, |c| c[0] as u32));
                    out.uvs.len() as u32 - 1
                });
                out.indices[t * 3..t * 3 + 3].copy_from_slice(&[v; 3]);
                continue;
            };
            for (k, &vi) in corners.iter().enumerate() {
                let v = *slot.entry(vi).or_insert_with(|| {
                    let q = flat_coords(s.positions[vi], c.axis, c.turn) - c.lo;
                    let x = ox as f32 + pad as f32 + q.x * placed.scale;
                    let y = oy as f32 + pad as f32 + q.y * placed.scale;
                    out.uvs.push(Vec2::new(x * px, 1.0 - y * px));
                    out.source.push(vi as u32);
                    out.uvs.len() as u32 - 1
                });
                out.indices[t * 3 + k] = v;
            }
        }
    }
    out
}

/// A deterministic atlas for a surface whose own uvs cannot carry a bake: triangles grouped into charts of nearly
/// facing triangles (connected through shared positions), each projected flat along its axis, turned to its tightest
/// box and shelf-packed at one scale (so texel density follows area), with `padding` texels around each; a chart that
/// would overlap itself is split into single triangles. `None` when the triangles cannot fit at `size`.
pub fn atlas(s: &Surface, size: u32, padding: u32) -> Option<Layout> {
    let n = s.triangle_count();
    let normals: Vec<Option<Vec3>> = (0..n).map(|t| s.face_normal(t).filter(|_| s.area(t) > 0.0)).collect();
    let welded = weld(s);
    let (start, adj) = neighbours(s, &welded);
    let (groups, flat) = grow(s, &normals, &start, &adj);
    let mut charts: Vec<Chart> = groups
        .into_iter()
        .map(|tris| {
            let axis = normals[tris[0] as usize].unwrap_or(Vec3::Z);
            fit(s, tris, axis)
        })
        .collect();
    if !flat.is_empty() {
        charts.push(Chart { tris: flat, axis: Vec3::Z, turn: 0.0, lo: Vec2::ZERO, size: Vec2::ZERO, point: true });
    }
    for _ in 0..4 {
        let mut pad = padding;
        let placed = loop {
            if let Some(p) = pack(&charts, size, pad) {
                break p;
            }
            if pad == 0 {
                return None;
            }
            pad /= 2;
        };
        let layout = assemble(s, &charts, &placed, size, pad);
        let mut chart_of = vec![0u32; n];
        for (ci, c) in charts.iter().enumerate() {
            for &t in &c.tris {
                chart_of[t as usize] = ci as u32;
            }
        }
        let mut owner = vec![NONE; size as usize * size as usize];
        let mut bad = vec![false; charts.len()];
        centres(&layout.uvs, &layout.indices, size, |i, t| {
            let c = chart_of[t as usize];
            if owner[i] == c {
                bad[c as usize] = true;
            }
            owner[i] = c;
        });
        if !bad.iter().any(|b| *b) {
            return Some(layout);
        }
        let mut next = Vec::with_capacity(charts.len());
        for (ci, c) in charts.into_iter().enumerate() {
            if bad[ci] && c.tris.len() > 1 {
                for t in c.tris {
                    let axis = normals[t as usize].unwrap_or(Vec3::Z);
                    next.push(fit(s, vec![t], axis));
                }
            } else {
                next.push(c);
            }
        }
        charts = next;
    }
    None
}

/// Object-space tangents (handedness in w) per layout vertex, from the layout's uvs: per-triangle dP/du summed with
/// area weights onto each layout vertex and made orthogonal to the vertex normal (the face normals' sum without
/// normals); the bitangent sign follows dP/dv.
pub fn layout_tangents(s: &Surface, layout: &Layout) -> Vec<Vec4> {
    let m = layout.uvs.len();
    let (mut tu, mut tv, mut nn) = (vec![Vec3::ZERO; m], vec![Vec3::ZERO; m], vec![Vec3::ZERO; m]);
    for (t, c) in layout.indices.as_chunks::<3>().0.iter().enumerate() {
        let Some(p) = s.triangle(t) else { continue };
        let lv = [c[0] as usize, c[1] as usize, c[2] as usize];
        if lv.iter().any(|&v| v >= m) {
            continue;
        }
        let face = (p[1] - p[0]).cross(p[2] - p[0]);
        let Some((du, dv)) = uv_derivatives(p, lv.map(|v| layout.uvs[v])) else { continue };
        let a = 0.5 * face.length();
        let (du, dv) = (unit(du).unwrap_or(Vec3::ZERO) * a, unit(dv).unwrap_or(Vec3::ZERO) * a);
        for &v in &lv {
            tu[v] += du;
            tv[v] += dv;
            nn[v] += face;
        }
    }
    (0..m)
        .map(|v| {
            let src = layout.source[v] as usize;
            let n = if s.has_normals() { s.normals.get(src).and_then(|n| unit(*n)) } else { None };
            let n = n.or_else(|| unit(nn[v])).unwrap_or(Vec3::Z);
            let t = unit(tu[v] - n * n.dot(tu[v])).unwrap_or_else(|| orthonormal_basis(n).0);
            let w = if n.cross(t).dot(tv[v]) < 0.0 { -1.0 } else { 1.0 };
            Vec4::new(t.x, t.y, t.z, w)
        })
        .collect()
}
