//! A finished garment on a posed body: after skinning, every garment point closer to the body than its own
//! clearance is moved out along the body's surface normal. One way: the body never changes. Each move is a single
//! closed-form step to the clearance shell, spread over the neighbouring points so it does not leave a spike; there
//! are no constraints between garment points, no masses, no velocities and nothing carried from one pose to the
//! next. This file needs only `glam`, so another app can take it as it is.

use glam::Vec3;

const CELL: f32 = 0.02;
const REACH: f32 = 0.10;
const ROUNDS: usize = 3;
const SPREAD: usize = 6;
const VALLEY: f32 = 0.03;
/// Points this much further out than their clearance stay where the skin weights put them.
const FAR: f32 = 0.03;
/// How deep one garment may lie inside another before they count as apart.
const LAP: f32 = 0.04;
const NUDGE: f32 = 0.0015;
const NUDGES: usize = 6;
const PLEATS: usize = 40;
const AGAIN: usize = 3;
const THINNEST: f32 = 0.0001;
/// How far a garment stays off the one under it (metres).
const GAP: f32 = 0.002;
const THINNER: usize = 8;

pub const TRUNK: u16 = 1;
pub const ARM: [u16; 2] = [2, 8];
pub const FORE: [u16; 2] = [4, 16];
pub const LEG: [u16; 2] = [32, 128];
pub const SHIN: [u16; 2] = [64, 256];

/// The parts of the body a garment point answers to, from its weight on each part (trunk, then arm, forearm, thigh
/// and shin, left and right): the parts that carry it, the thighs for a point the trunk carries, the trunk for one a
/// thigh carries. So a sleeve never answers to the chest it rests against, nor one trouser leg to the other thigh.
pub fn answers(share: impl Fn(u16) -> f32) -> u16 {
    let mut mask = 0;
    for bit in [TRUNK, ARM[0], ARM[1], FORE[0], FORE[1], LEG[0], LEG[1], SHIN[0], SHIN[1]] {
        if share(bit) >= 0.1 {
            mask |= bit;
        }
    }
    if mask & TRUNK != 0 {
        mask |= LEG[0] | LEG[1];
    }
    if mask & (LEG[0] | LEG[1]) != 0 {
        mask |= TRUNK;
    }
    mask
}

/// The closest point of a triangle, and which feature it is on: 0 the face, 1 to 3 the edges ab, bc, ca, 4 to 6 the
/// corners.
fn closest(p: Vec3, a: Vec3, b: Vec3, c: Vec3) -> (Vec3, u8) {
    let (ab, ac, ap) = (b - a, c - a, p - a);
    let (d1, d2) = (ab.dot(ap), ac.dot(ap));
    if d1 <= 0.0 && d2 <= 0.0 {
        return (a, 4);
    }
    let bp = p - b;
    let (d3, d4) = (ab.dot(bp), ac.dot(bp));
    if d3 >= 0.0 && d4 <= d3 {
        return (b, 5);
    }
    let vc = d1 * d4 - d3 * d2;
    if vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0 {
        return (a + ab * (d1 / (d1 - d3)), 1);
    }
    let cp = p - c;
    let (d5, d6) = (ab.dot(cp), ac.dot(cp));
    if d6 >= 0.0 && d5 <= d6 {
        return (c, 6);
    }
    let vb = d5 * d2 - d1 * d6;
    if vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0 {
        return (a + ac * (d2 / (d2 - d6)), 3);
    }
    let va = d3 * d6 - d5 * d4;
    if va <= 0.0 && d4 - d3 >= 0.0 && d5 - d6 >= 0.0 {
        return (b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6))), 2);
    }
    let k = 1.0 / (va + vb + vc);
    (a + ab * (vb * k) + ac * (vc * k), 0)
}

/// A posed surface in a grid, for nearest points and crossings. `zones` holds one part bit per point.
pub struct Surface<'a> {
    pub points: &'a [Vec3],
    pub triangles: &'a [[u32; 3]],
    zone: Vec<u16>,
    face: Vec<Vec3>,
    edge: Vec<[Vec3; 3]>,
    corner: Vec<Vec3>,
    low: Vec3,
    size: [usize; 3],
    start: Vec<u32>,
    held: Vec<u32>,
}

/// For each triangle's edges, the triangle on the other side (`u32::MAX` at a border); the same for every pose.
pub fn across(triangles: &[[u32; 3]]) -> Vec<[u32; 3]> {
    let mut open = std::collections::HashMap::with_capacity(triangles.len() * 2);
    let mut out = vec![[u32::MAX; 3]; triangles.len()];
    for (f, t) in triangles.iter().enumerate() {
        for k in 0..3 {
            let (a, b) = (t[k], t[(k + 1) % 3]);
            match open.remove(&(a.min(b), a.max(b))) {
                Some((g, j)) => {
                    out[f][k] = g;
                    let (g, j): (u32, usize) = (g, j);
                    out[g as usize][j] = f as u32;
                }
                None => {
                    open.insert((a.min(b), a.max(b)), (f as u32, k));
                }
            }
        }
    }
    out
}

impl<'a> Surface<'a> {
    pub fn new(points: &'a [Vec3], triangles: &'a [[u32; 3]], across: &[[u32; 3]], zones: &[u16]) -> Surface<'a> {
        let mut corner = vec![Vec3::ZERO; points.len()];
        let face: Vec<Vec3> = triangles
            .iter()
            .map(|t| {
                let p = t.map(|v| points[v as usize]);
                let n = (p[1] - p[0]).cross(p[2] - p[0]).normalize_or_zero();
                for k in 0..3 {
                    let (u, v) = ((p[(k + 1) % 3] - p[k]).normalize_or_zero(), (p[(k + 2) % 3] - p[k]).normalize_or_zero());
                    corner[t[k] as usize] += n * u.dot(v).clamp(-1.0, 1.0).acos();
                }
                n
            })
            .collect();
        corner.iter_mut().for_each(|n| *n = n.normalize_or_zero());
        let edge = across.iter().enumerate().map(|(f, o)| o.map(|g| (face[f] + face.get(g as usize).copied().unwrap_or(Vec3::ZERO)).normalize_or(face[f]))).collect();
        let (lo, hi) = points.iter().fold((Vec3::MAX, Vec3::MIN), |(l, h), p| (l.min(*p), h.max(*p)));
        let low = lo - CELL;
        let size = ((hi - low) / CELL).to_array().map(|x| x.max(0.0) as usize + 2);
        let at = |c: [usize; 3]| c[0] + size[0] * (c[1] + size[1] * c[2]);
        let span = |t: &[u32; 3]| {
            let p = t.map(|v| (points[v as usize] - low) / CELL);
            let (a, b) = (p[0].min(p[1]).min(p[2]), p[0].max(p[1]).max(p[2]));
            (a.to_array().map(|x| x as usize), b.to_array().map(|x| x as usize))
        };
        let each = |t: &[u32; 3], f: &mut dyn FnMut(usize)| {
            let (a, b) = span(t);
            for z in a[2]..=b[2] {
                for y in a[1]..=b[1] {
                    for x in a[0]..=b[0] {
                        f(at([x, y, z]));
                    }
                }
            }
        };
        let mut start = vec![0u32; size.iter().product::<usize>() + 1];
        triangles.iter().for_each(|t| each(t, &mut |c| start[c + 1] += 1));
        for i in 1..start.len() {
            start[i] += start[i - 1];
        }
        let mut next = start.clone();
        let mut held = vec![0u32; *start.last().unwrap_or(&0) as usize];
        for (f, t) in triangles.iter().enumerate() {
            each(t, &mut |c| {
                held[next[c] as usize] = f as u32;
                next[c] += 1;
            });
        }
        let zone = triangles.iter().map(|t| t.iter().fold(0, |m, v| m | zones.get(*v as usize).copied().unwrap_or(u16::MAX))).collect();
        Surface { points, triangles, zone, face, edge, corner, low, size, start, held }
    }

    fn cells(&self, lo: Vec3, hi: Vec3) -> impl Iterator<Item = u32> + '_ {
        let cap = |v: Vec3| { let g = ((v - self.low) / CELL).to_array(); [0, 1, 2].map(|k| (g[k].max(0.0) as usize).min(self.size[k] - 1)) };
        let (a, b) = (cap(lo), cap(hi));
        (a[2]..=b[2]).flat_map(move |z| (a[1]..=b[1]).flat_map(move |y| (a[0]..=b[0]).map(move |x| x + self.size[0] * (y + self.size[1] * z)))).flat_map(move |c| self.held[self.start[c] as usize..self.start[c + 1] as usize].iter().copied())
    }

    /// The nearest point on the parts in `mask`: how far `p` stands outside it (negative inside), the point and the
    /// way out.
    pub fn nearest(&self, p: Vec3, mask: u16) -> Option<(f32, Vec3, Vec3)> {
        if p.cmplt(self.low - REACH).any() || self.points.is_empty() {
            return None;
        }
        let mut best: Option<(f32, Vec3, u32, u8)> = None;
        let mut reach = 0.6 * CELL;
        loop {
            for f in self.cells(p - reach, p + reach) {
                if self.zone[f as usize] & mask == 0 {
                    continue;
                }
                let t = self.triangles[f as usize].map(|v| self.points[v as usize]);
                let (q, on) = closest(p, t[0], t[1], t[2]);
                let d = q.distance_squared(p);
                if best.is_none_or(|b| d < b.0) {
                    best = Some((d, q, f, on));
                }
            }
            if best.is_some_and(|b| b.0 <= reach * reach) || reach >= REACH {
                break;
            }
            reach = best.map_or(reach * 2.0, |b| b.0.sqrt() * 1.0001).min(REACH);
        }
        let (d, q, f, on) = best.filter(|b| b.0 <= REACH * REACH)?;
        let n = match on {
            0 => self.face[f as usize],
            1..=3 => self.edge[f as usize][on as usize - 1],
            _ => self.corner[self.triangles[f as usize][on as usize - 4] as usize],
        };
        let d = d.sqrt();
        let out = p - q;
        if d < 1e-6 {
            Some((0.0, q, n))
        } else if out.dot(n) >= 0.0 {
            Some((d, q, out / d))
        } else {
            Some((-d, q, n))
        }
    }

    pub fn normal(&self, v: u32) -> Vec3 {
        self.corner[v as usize]
    }

    /// How far it is from `q` on the surface along `n` to one of the parts in `mask` that faces it, up to `reach`: the gap a
    /// fold of the hip, an armpit or an arm against the side leaves.
    pub fn gap(&self, q: Vec3, n: Vec3, reach: f32, mask: u16) -> Option<f32> {
        self.ahead(q, n, 1e-5, reach, -1.0, mask)
    }

    /// The first surface of the parts in `mask` that `n` meets between `from` and `reach`: one turned toward `q`
    /// (`turn` -1) or away (1).
    pub fn ahead(&self, q: Vec3, n: Vec3, from: f32, reach: f32, turn: f32, mask: u16) -> Option<f32> {
        let end = q + n * reach;
        let mut best = f32::MAX;
        for f in self.cells(q.min(end), q.max(end)) {
            if self.zone[f as usize] & mask == 0 {
                continue;
            }
            let face = self.face[f as usize];
            let along = face.dot(n);
            if along * turn <= 0.05 {
                continue;
            }
            let t = self.triangles[f as usize].map(|v| self.points[v as usize]);
            let d = (t[0] - q).dot(face) / along;
            if d <= from || d >= best || d > reach {
                continue;
            }
            let x = q + n * d;
            if (0..3).all(|k| (t[(k + 1) % 3] - t[k]).cross(x - t[k]).dot(face) >= -1e-8) {
                best = d;
            }
        }
        (best < f32::MAX).then_some(best)
    }

    /// Whether a ray from `p` meets this surface at all, on either side.
    pub fn stops(&self, p: Vec3, way: Vec3) -> bool {
        let inv = way.map(|x| if x.abs() < 1e-9 { 1e9 } else { 1.0 / x });
        let high = self.low + Vec3::new(self.size[0] as f32, self.size[1] as f32, self.size[2] as f32) * CELL;
        let (a, b) = ((self.low - p) * inv, (high - p) * inv);
        let (enter, leave) = (a.min(b).max_element().max(0.0), a.max(b).min_element());
        if enter >= leave {
            return false;
        }
        let at = (p + way * (enter + 1e-5) - self.low) / CELL;
        let mut cell = [0, 1, 2].map(|k| (at[k].max(0.0) as i64).min(self.size[k] as i64 - 1));
        let step = [0, 1, 2].map(|k| if way[k] >= 0.0 { 1i64 } else { -1 });
        let mut next = [0, 1, 2].map(|k| (self.low[k] + (cell[k] + i64::from(way[k] >= 0.0)) as f32 * CELL - p[k]) * inv[k]);
        loop {
            let c = cell[0] as usize + self.size[0] * (cell[1] as usize + self.size[1] * cell[2] as usize);
            for f in &self.held[self.start[c] as usize..self.start[c + 1] as usize] {
                let t = self.triangles[*f as usize].map(|v| self.points[v as usize]);
                let (u, v) = (t[1] - t[0], t[2] - t[0]);
                let h = way.cross(v);
                let det = u.dot(h);
                if det.abs() < 1e-14 {
                    continue;
                }
                let s = p - t[0];
                let q = s.cross(u);
                let (x, y) = (s.dot(h) / det, way.dot(q) / det);
                if x >= 0.0 && y >= 0.0 && x + y <= 1.0 && v.dot(q) / det > 1e-5 {
                    return true;
                }
            }
            let k = if next[0] <= next[1] && next[0] <= next[2] { 0 } else if next[1] <= next[2] { 1 } else { 2 };
            cell[k] += step[k];
            if cell[k] < 0 || cell[k] >= self.size[k] as i64 {
                return false;
            }
            next[k] += (CELL * inv[k]).abs();
        }
    }

    /// The triangles of this surface that cut through the triangle `t`, among the parts in `mask`, and where.
    pub fn crossing(&self, t: [Vec3; 3], mask: u16, found: &mut Vec<(u32, Vec3)>) {
        found.clear();
        let (lo, hi) = (t[0].min(t[1]).min(t[2]), t[0].max(t[1]).max(t[2]));
        let mut seen: Vec<u32> = self.cells(lo, hi).filter(|f| self.zone[*f as usize] & mask != 0).collect();
        seen.sort_unstable();
        seen.dedup();
        for f in seen {
            let u = self.triangles[f as usize].map(|v| self.points[v as usize]);
            if u[0].min(u[1]).min(u[2]).cmpgt(hi).any() || u[0].max(u[1]).max(u[2]).cmplt(lo).any() {
                continue;
            }
            if let Some(x) = (0..3).find_map(|k| pierces(t[k], t[(k + 1) % 3], u).or_else(|| pierces(u[k], u[(k + 1) % 3], t))) {
                found.push((f, x));
            }
        }
    }
}

/// Where the segment `p` to `q` goes through a triangle.
fn pierces(p: Vec3, q: Vec3, t: [Vec3; 3]) -> Option<Vec3> {
    let (p, q) = (p.as_dvec3(), q.as_dvec3());
    let [a, b, c] = t.map(|v| v.as_dvec3());
    let n = (b - a).cross(c - a);
    let (s, e) = ((p - a).dot(n), (q - a).dot(n));
    if s * e >= 0.0 {
        return None;
    }
    let x = p + (q - p) * (s / (s - e));
    let side = |u: glam::DVec3, v: glam::DVec3| (v - u).cross(x - u).dot(n);
    let (u, v, w) = (side(a, b), side(b, c), side(c, a));
    ((u > 0.0 && v > 0.0 && w > 0.0) || (u < 0.0 && v < 0.0 && w < 0.0)).then(|| x.as_vec3())
}

/// What a garment needs beside its skinned points: each point's clearance (metres), the parts it answers to and its
/// neighbours.
pub struct Shell {
    pub clearance: Vec<f32>,
    pub parts: Vec<u16>,
    start: Vec<u32>,
    next: Vec<u32>,
}

/// A garment already placed, for one worn over it: its points in this pose, all its triangles and its parts.
pub struct Under<'a> {
    pub points: &'a [Vec3],
    pub triangles: &'a [[u32; 3]],
    pub parts: &'a [u16],
}

/// The outer layer's triangles, by their place in the first half of the points.
fn outer(triangles: &[[u32; 3]], half: usize) -> Vec<[usize; 3]> {
    triangles.iter().filter(|t| t.iter().all(|v| *v as usize >= half)).map(|t| t.map(|v| v as usize - half)).collect()
}

impl Shell {
    /// For a garment of two layers, the inner points first: the inner layer's triangles need not all be there (it
    /// may be a facing along the openings), its points are joined as the outer ones are.
    pub fn two(triangles: &[[u32; 3]], clearance: Vec<f32>, parts: Vec<u16>) -> Shell {
        let inner = outer(triangles, clearance.len() / 2);
        let all: Vec<[u32; 3]> = triangles.iter().copied().chain(inner.iter().map(|t| t.map(|v| v as u32))).collect();
        Shell::new(&all, clearance, parts)
    }

    pub fn new(triangles: &[[u32; 3]], clearance: Vec<f32>, parts: Vec<u16>) -> Shell {
        let mut pairs: Vec<(u32, u32)> = triangles.iter().flat_map(|t| (0..3).flat_map(move |k| [(t[k], t[(k + 1) % 3]), (t[(k + 1) % 3], t[k])])).collect();
        pairs.sort_unstable();
        pairs.dedup();
        let mut start = vec![0u32; clearance.len() + 1];
        pairs.iter().for_each(|p| start[p.0 as usize + 1] += 1);
        for i in 1..start.len() {
            start[i] += start[i - 1];
        }
        Shell { clearance, parts, start, next: pairs.into_iter().map(|p| p.1).collect() }
    }

    pub fn beside(&self, v: usize) -> &[u32] {
        &self.next[self.start[v] as usize..self.start[v + 1] as usize]
    }

    /// Where point `v` goes from `p`: onto its clearance over the nearest skin; where another part of the body closes
    /// in over that skin, into the near half of the gap between them; where two surfaces meet in a valley, along the
    /// first until it clears the second as well.
    fn out(&self, body: &Surface, v: usize, p: Vec3) -> Vec3 {
        let c = self.clearance[v];
        let Some((d, q, n)) = body.nearest(p, self.parts[v]) else { return p };
        if d >= c {
            return p;
        }
        if let Some(h) = body.gap(q, n, 4.0 * c, self.parts[v]) {
            let room = 0.45 * h * c / (c + 0.003);
            if room < c {
                return q + n * room;
            }
        }
        let x = q + n * c;
        if let Some((e, _, m)) = body.nearest(x, self.parts[v]) {
            let slope = m - n * m.dot(n);
            let steep = slope.length();
            if e < 0.9 * c && steep > 0.35 {
                return x + slope / steep * ((c - e) / steep).min(VALLEY);
            }
        }
        x
    }

    /// Moves the skinned points `x` clear of the posed body.
    pub fn settle(&self, body: &Surface, x: &mut [Vec3]) {
        let clear: Vec<bool> = x.iter().enumerate().map(|(v, p)| body.nearest(*p, self.parts[v]).is_none_or(|n| n.0 > self.clearance[v] + FAR)).collect();
        for _ in 0..ROUNDS {
            let mut moved: Vec<Vec3> = x.iter().enumerate().map(|(v, p)| if clear[v] { Vec3::ZERO } else { self.out(body, v, *p) - *p }).collect();
            if moved.iter().all(|m| *m == Vec3::ZERO) {
                return;
            }
            for _ in 0..SPREAD {
                moved = (0..x.len())
                    .map(|v| {
                        let near = self.beside(v);
                        let mean = near.iter().map(|u| moved[*u as usize]).sum::<Vec3>() / near.len().max(1) as f32;
                        if mean.length_squared() > moved[v].length_squared() { moved[v].lerp(mean, 0.7) } else { moved[v] }
                    })
                    .collect();
            }
            x.iter_mut().zip(moved).for_each(|(p, m)| *p += m);
        }
        for (v, p) in x.iter_mut().enumerate().filter(|(v, _)| !clear[*v]) {
            *p = self.out(body, v, *p);
        }
    }

    /// The last step, after `settle` or `over`: where a triangle of the garment is still cut by a counted triangle of
    /// `solid` (a crease between points that are each clear of it), its points go `NUDGE` further out of `skin`, at
    /// most `NUDGES` times. For skin, `solid` and `skin` are both the body and the drawn triangles count; for a
    /// garment underneath, `solid` is all of it, `skin` its outer layer, and every triangle counts.
    pub fn free(&self, triangles: &[[u32; 3]], solid: &Surface, skin: &Surface, counts: impl Fn(u32) -> bool, x: &mut [Vec3]) {
        let mut hits = Vec::new();
        for _ in 0..NUDGES {
            let mut cut = vec![false; x.len()];
            for t in triangles {
                solid.crossing(t.map(|v| x[v as usize]), t.iter().fold(0, |m, v| m | self.parts[*v as usize]), &mut hits);
                if hits.iter().any(|h| counts(h.0)) {
                    t.iter().for_each(|v| cut[*v as usize] = true);
                }
            }
            if !cut.contains(&true) {
                return;
            }
            for v in (0..x.len()).filter(|v| cut[*v]) {
                if let Some((_, _, out)) = skin.nearest(x[v], self.parts[v]) {
                    x[v] += out * NUDGE;
                }
            }
        }
    }

    /// A two-layered garment on the posed body, every step in its order: call it with the skinned points `x`, all of
    /// the garment's triangles, and which body triangles are drawn (not in `hide_skin`).
    pub fn wear(&self, triangles: &[[u32; 3]], body: &Surface, drawn: impl Fn(u32) -> bool, x: &mut [Vec3]) {
        let layer = outer(triangles, x.len() / 2);
        self.settle(body, x);
        self.unfold(&layer, 0, body, x);
        self.free(triangles, body, body, &drawn, x);
        self.thick(&layer, x);
        self.unfold(&layer, x.len() / 2, body, x);
    }

    /// The same for a garment worn over another that `wear` has already placed.
    pub fn wear_over(&self, triangles: &[[u32; 3]], body: &Surface, drawn: impl Fn(u32) -> bool, under: &Under, x: &mut [Vec3]) {
        let half = x.len() / 2;
        let layer = outer(triangles, half);
        let shell: Vec<[u32; 3]> = outer(under.triangles, under.points.len() / 2).iter().map(|t| t.map(|v| (v + under.points.len() / 2) as u32)).collect();
        let around = across(&shell);
        let top = Surface::new(under.points, &shell, &around, under.parts);
        let whole = Surface::new(under.points, under.triangles, &[], &[]);
        let gap: Vec<f32> = (0..x.len()).map(|v| if v < half { GAP } else { GAP + self.clearance[v] - self.clearance[v - half] }).collect();
        self.settle(body, x);
        for _ in 0..AGAIN {
            self.over(&top, &gap, x);
            self.unfold(&layer, 0, body, x);
        }
        self.free(triangles, &whole, &top, |_| true, x);
        self.free(triangles, body, body, &drawn, x);
        self.thick(&layer, x);
        self.unfold(&layer, half, body, x);
    }

    /// Opens small pleats of one layer (`at` 0 the inner, half the points the outer): points of a triangle that faces
    /// against the cloth round it go toward the middle of their neighbours (along the hem, of those on the hem), and
    /// out again to part of their clearance if that brought them near the skin.
    fn unfold(&self, layer: &[[usize; 3]], at: usize, body: &Surface, x: &mut [Vec3]) {
        let half = x.len() / 2;
        let edges: std::collections::HashSet<(usize, usize)> = layer.iter().flat_map(|t| (0..3).map(move |k| (t[k], t[(k + 1) % 3]))).collect();
        let mut rim = vec![Vec::new(); half];
        for (a, b) in edges.iter().filter(|(a, b)| !edges.contains(&(*b, *a))) {
            rim[*a].push(*b);
            rim[*b].push(*a);
        }
        rim.iter_mut().for_each(|r| r.sort_unstable());
        for round in 0..PLEATS {
            let face: Vec<Vec3> = layer.iter().map(|t| (x[t[1] + at] - x[t[0] + at]).cross(x[t[2] + at] - x[t[0] + at])).collect();
            let mut n = vec![Vec3::ZERO; half];
            layer.iter().zip(&face).for_each(|(t, f)| t.iter().for_each(|v| n[*v] += *f));
            let mut turned = vec![false; half];
            for (t, f) in layer.iter().zip(&face) {
                if f.normalize_or_zero().dot(t.iter().map(|v| n[*v].normalize_or_zero()).sum::<Vec3>().normalize_or_zero()) < 0.45 {
                    t.iter().for_each(|v| turned[*v] = true);
                }
            }
            if !turned.contains(&true) {
                return;
            }
            for _ in 0..(8 * round / PLEATS).min(3) {
                let near: Vec<usize> = (0..half).filter(|v| turned[*v]).flat_map(|v| self.beside(v).iter().map(|u| *u as usize)).filter(|u| *u < half).collect();
                near.into_iter().for_each(|u| turned[u] = true);
            }
            let old: Vec<Vec3> = x[at..at + half].to_vec();
            for v in (0..half).filter(|v| turned[*v]) {
                let near: Vec<usize> = if rim[v].is_empty() { self.beside(v).iter().map(|u| *u as usize).filter(|u| *u < half).collect() } else { rim[v].clone() };
                if near.is_empty() {
                    continue;
                }
                let to = old[v].lerp(near.iter().map(|u| old[*u]).sum::<Vec3>() / near.len() as f32, 0.7);
                let least = (0.5 - 0.45 * round as f32 / PLEATS as f32) * self.clearance[v + at];
                x[v + at] = match body.nearest(to, self.parts[v]) {
                    Some((d, _, out)) if d < least && d > -least => to + out * (least - d),
                    _ => to,
                };
            }
        }
    }

    /// Lays the outer layer (the second half of the points) back over the inner one, along the cloth's own normals,
    /// after every other step: they move each point on its own, and a millimetre of thickness turns inside out
    /// easily. Between a quarter and the whole of the thickness is kept, as much as the fold leaves; in a crease
    /// tighter than the cloth is thick, where the outer side would turn over, it thins out until it does not.
    fn thick(&self, layer: &[[usize; 3]], x: &mut [Vec3]) {
        let half = x.len() / 2;
        let facing = |t: &[usize; 3], x: &[Vec3], at: usize| (x[t[1] + at] - x[t[0] + at]).cross(x[t[2] + at] - x[t[0] + at]);
        let mut n = vec![Vec3::ZERO; half];
        layer.iter().for_each(|t| {
            let f = facing(t, x, 0);
            t.iter().for_each(|v| n[*v] += f);
        });
        n.iter_mut().for_each(|n| *n = n.normalize_or_zero());
        let mut has: Vec<f32> = (0..half)
            .map(|v| {
                let full = self.clearance[v + half] - self.clearance[v];
                x[v + half].distance(x[v]).clamp(0.25 * full, full)
            })
            .collect();
        for _ in 0..THINNER {
            for v in 0..half {
                x[v + half] = x[v] + n[v] * has[v];
            }
            let mut round = vec![Vec3::ZERO; half];
            let face: Vec<Vec3> = layer.iter().map(|t| facing(t, x, half)).collect();
            layer.iter().zip(&face).for_each(|(t, f)| t.iter().for_each(|v| round[*v] += *f));
            let mut thin = false;
            for (t, f) in layer.iter().zip(&face) {
                let f = f.normalize_or_zero();
                let mean = t.iter().map(|v| round[*v].normalize_or_zero()).sum::<Vec3>().normalize_or_zero();
                if f.dot(mean) < 0.2 || f.dot(facing(t, x, 0).normalize_or_zero()) < 0.3 {
                    let one = t.iter().map(|v| n[*v]).sum::<Vec3>().normalize_or(n[t[0]]);
                    t.iter().for_each(|v| (n[*v], has[*v]) = (one, (0.4 * has[*v]).max(THINNEST)));
                    thin = true;
                }
            }
            if !thin {
                return;
            }
            for _ in 0..3 {
                for v in 0..half {
                    let least = self.beside(v).iter().map(|u| *u as usize).filter(|u| *u < half).map(|u| has[u] + 0.03 * x[u].distance(x[v])).fold(f32::MAX, f32::min);
                    has[v] = has[v].min(least);
                }
            }
        }
    }

    /// Moves the points `x` of a garment, already clear of the body, outside another one worn under it: `under` is
    /// that garment's outer layer as it stands in this pose, `gap` how far each point stays off it (metres). The
    /// push fades out past the edges of `under`, where there is nothing to cover.
    pub fn over(&self, under: &Surface, gap: &[f32], x: &mut [Vec3]) {
        let push = |v: usize, p: Vec3| {
            let Some((_, q, n)) = under.nearest(p, self.parts[v]) else { return Vec3::ZERO };
            let r = p - q;
            let side = r.dot(n);
            let past = (r - n * side).length();
            if side >= gap[v] || side < -LAP {
                return Vec3::ZERO;
            }
            n * (gap[v] - side) * (1.0 - (past - 0.002) / 0.02).clamp(0.0, 1.0)
        };
        for round in 0..=ROUNDS {
            let mut moved: Vec<Vec3> = x.iter().enumerate().map(|(v, p)| push(v, *p)).collect();
            for _ in 0..if round < ROUNDS { SPREAD } else { 0 } {
                moved = (0..x.len())
                    .map(|v| {
                        let near = self.beside(v);
                        let mean = near.iter().map(|u| moved[*u as usize]).sum::<Vec3>() / near.len().max(1) as f32;
                        if mean.length_squared() > moved[v].length_squared() { moved[v].lerp(mean, 0.7) } else { moved[v] }
                    })
                    .collect();
            }
            x.iter_mut().zip(moved).for_each(|(p, m)| *p += m);
        }
    }
}
