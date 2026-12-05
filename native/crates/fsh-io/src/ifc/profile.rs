use super::geom::{Ctx, Poly, MAX_DEPTH};
use super::nurbs;
use super::math::{len, norm, sub, Aff, P2, P3};
use super::step::{at, V};
use super::tess::{dedup2, dedup3, signed_area};
use std::f64::consts::TAU;

fn rect(x: f64, y: f64) -> Vec<P2> {
    let (hx, hy) = (x * 0.5, y * 0.5);
    vec![[-hx, -hy], [hx, -hy], [hx, hy], [-hx, hy]]
}

fn centred(mut l: Vec<P2>) -> Vec<P2> {
    let (mut lo, mut hi) = ([f64::INFINITY; 2], [f64::NEG_INFINITY; 2]);
    for p in &l {
        for i in 0..2 {
            lo[i] = lo[i].min(p[i]);
            hi[i] = hi[i].max(p[i]);
        }
    }
    let c = [(lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5];
    for p in &mut l {
        p[0] -= c[0];
        p[1] -= c[1];
    }
    l
}

fn pos(v: f64) -> Option<f64> {
    (v.is_finite() && v > 0.0).then_some(v)
}

fn flat(p: &[P3]) -> Vec<P2> {
    p.iter().map(|q| [q[0], q[1]]).collect()
}

impl Ctx<'_, '_> {
    /// Planar regions of an IfcProfileDef in the profile's own plane (its Position applied).
    pub fn profile(&mut self, v: &V, depth: usize) -> Vec<Poly> {
        let Some((k, t)) = self.kind(v) else { return Vec::new() };
        if depth > MAX_DEPTH {
            return Vec::new();
        }
        let a = self.m.args(k);
        if at(&a, 0).enumeration() == Some(b"CURVE") {
            return Vec::new();
        }
        let n = |i: usize| at(&a, i).num();
        let shape: Option<Vec<P2>> = match t {
            b"IFCRECTANGLEPROFILEDEF" | b"IFCROUNDEDRECTANGLEPROFILEDEF" => match (pos(n(3).unwrap_or(0.0)), pos(n(4).unwrap_or(0.0))) {
                (Some(x), Some(y)) => Some(rect(x, y)),
                _ => None,
            },
            b"IFCRECTANGLEHOLLOWPROFILEDEF" => {
                let (x, y, w) = (n(3).unwrap_or(0.0), n(4).unwrap_or(0.0), n(5).unwrap_or(0.0));
                let mut out = Vec::new();
                if let (Some(x), Some(y)) = (pos(x), pos(y)) {
                    let mut p = Poly { outer: rect(x, y), holes: Vec::new() };
                    if let (Some(ix), Some(iy)) = (pos(x - 2.0 * w), pos(y - 2.0 * w)) {
                        p.holes.push(rect(ix, iy));
                    }
                    out.push(p);
                }
                return self.place_profile(at(&a, 2), out);
            }
            b"IFCCIRCLEPROFILEDEF" => pos(n(3).unwrap_or(0.0)).map(|r| self.circle(r, r)),
            b"IFCCIRCLEHOLLOWPROFILEDEF" => {
                let (r, w) = (n(3).unwrap_or(0.0), n(4).unwrap_or(0.0));
                let mut out = Vec::new();
                if let Some(r) = pos(r) {
                    let mut p = Poly { outer: self.circle(r, r), holes: Vec::new() };
                    if let Some(ri) = pos(r - w) {
                        p.holes.push(self.circle(ri, ri));
                    }
                    out.push(p);
                }
                return self.place_profile(at(&a, 2), out);
            }
            b"IFCELLIPSEPROFILEDEF" => match (pos(n(3).unwrap_or(0.0)), pos(n(4).unwrap_or(0.0))) {
                (Some(x), Some(y)) => Some(self.circle(x, y)),
                _ => None,
            },
            b"IFCISHAPEPROFILEDEF" | b"IFCASYMMETRICISHAPEPROFILEDEF" => {
                let (w, d, tw, tf) = (n(3).unwrap_or(0.0), n(4).unwrap_or(0.0), n(5).unwrap_or(0.0), n(6).unwrap_or(0.0));
                let (hw, hd, ht) = (w * 0.5, d * 0.5, tw * 0.5);
                (w > 0.0 && d > 0.0 && tw > 0.0 && tf > 0.0 && 2.0 * tf < d).then(|| {
                    vec![
                        [-hw, -hd],
                        [hw, -hd],
                        [hw, -hd + tf],
                        [ht, -hd + tf],
                        [ht, hd - tf],
                        [hw, hd - tf],
                        [hw, hd],
                        [-hw, hd],
                        [-hw, hd - tf],
                        [-ht, hd - tf],
                        [-ht, -hd + tf],
                        [-hw, -hd + tf],
                    ]
                })
            }
            b"IFCLSHAPEPROFILEDEF" => {
                let d = n(3).unwrap_or(0.0);
                let w = n(4).unwrap_or(d);
                let th = n(5).unwrap_or(0.0);
                (d > 0.0 && w > 0.0 && th > 0.0 && th < d && th < w)
                    .then(|| centred(vec![[0.0, 0.0], [w, 0.0], [w, th], [th, th], [th, d], [0.0, d]]))
            }
            b"IFCTSHAPEPROFILEDEF" => {
                let (d, fw, tw, tf) = (n(3).unwrap_or(0.0), n(4).unwrap_or(0.0), n(5).unwrap_or(0.0), n(6).unwrap_or(0.0));
                let (hf, ht) = (fw * 0.5, tw * 0.5);
                (d > tf && fw > tw && tw > 0.0 && tf > 0.0).then(|| {
                    centred(vec![[-ht, 0.0], [ht, 0.0], [ht, d - tf], [hf, d - tf], [hf, d], [-hf, d], [-hf, d - tf], [-ht, d - tf]])
                })
            }
            b"IFCUSHAPEPROFILEDEF" => {
                let (d, fw, tw, tf) = (n(3).unwrap_or(0.0), n(4).unwrap_or(0.0), n(5).unwrap_or(0.0), n(6).unwrap_or(0.0));
                (d > 2.0 * tf && fw > tw && tw > 0.0 && tf > 0.0).then(|| {
                    centred(vec![[0.0, 0.0], [fw, 0.0], [fw, tf], [tw, tf], [tw, d - tf], [fw, d - tf], [fw, d], [0.0, d]])
                })
            }
            b"IFCCSHAPEPROFILEDEF" => {
                let (d, w, t, g) = (n(3).unwrap_or(0.0), n(4).unwrap_or(0.0), n(5).unwrap_or(0.0), n(6).unwrap_or(0.0));
                (d > 2.0 * t && w > 2.0 * t && t > 0.0).then(|| {
                    let g = g.clamp(t, d * 0.5);
                    centred(vec![
                        [0.0, 0.0],
                        [w, 0.0],
                        [w, g],
                        [w - t, g],
                        [w - t, t],
                        [t, t],
                        [t, d - t],
                        [w - t, d - t],
                        [w - t, d - g],
                        [w, d - g],
                        [w, d],
                        [0.0, d],
                    ])
                })
            }
            b"IFCZSHAPEPROFILEDEF" => {
                let (d, fw, tw, tf) = (n(3).unwrap_or(0.0), n(4).unwrap_or(0.0), n(5).unwrap_or(0.0), n(6).unwrap_or(0.0));
                let (hd, ht) = (d * 0.5, tw * 0.5);
                (d > 2.0 * tf && fw > tw && tw > 0.0 && tf > 0.0).then(|| {
                    vec![
                        [-ht, -hd],
                        [fw - ht, -hd],
                        [fw - ht, -hd + tf],
                        [ht, -hd + tf],
                        [ht, hd],
                        [ht - fw, hd],
                        [ht - fw, hd - tf],
                        [-ht, hd - tf],
                    ]
                })
            }
            b"IFCARBITRARYCLOSEDPROFILEDEF" | b"IFCARBITRARYPROFILEDEFWITHVOIDS" => {
                let Some(outer) = self.curve(at(&a, 2), depth + 1).map(|c| flat(&c)) else { return Vec::new() };
                let mut outer = outer;
                dedup2(&mut outer);
                if outer.len() < 3 {
                    return Vec::new();
                }
                let mut holes = Vec::new();
                for c in at(&a, 3).list() {
                    if let Some(mut h) = self.curve(c, depth + 1).map(|c| flat(&c)) {
                        dedup2(&mut h);
                        if h.len() >= 3 {
                            holes.push(h);
                        }
                    }
                }
                return vec![Poly { outer, holes }];
            }
            b"IFCDERIVEDPROFILEDEF" => {
                let parent = self.profile(at(&a, 2), depth + 1);
                let Some(op) = self.operator(at(&a, 3)) else { return parent };
                return transform(parent, &op);
            }
            b"IFCCOMPOSITEPROFILEDEF" => {
                let mut out = Vec::new();
                for p in at(&a, 2).list() {
                    out.extend(self.profile(p, depth + 1));
                }
                return out;
            }
            b"IFCARBITRARYOPENPROFILEDEF" | b"IFCCENTERLINEPROFILEDEF" => return Vec::new(),
            other => {
                let name = super::classes::display(other);
                self.note(format!("profiles of type {name} are not read yet"));
                return Vec::new();
            }
        };
        let Some(outer) = shape else { return Vec::new() };
        self.place_profile(at(&a, 2), vec![Poly { outer, holes: Vec::new() }])
    }

    fn place_profile(&self, p: &V, polys: Vec<Poly>) -> Vec<Poly> {
        match self.placement(p) {
            Some(m) => transform(polys, &m),
            None => polys,
        }
    }

    /// Points along a curve in its own frame, arcs tessellated; 2D curves get z = 0.
    pub fn curve(&mut self, v: &V, depth: usize) -> Option<Vec<P3>> {
        let (k, t) = self.kind(v)?;
        if depth > MAX_DEPTH {
            return None;
        }
        let a = self.m.args(k);
        let pts = match t {
            b"IFCPOLYLINE" => at(&a, 0).list().iter().filter_map(|p| self.point(p)).collect(),
            b"IFCINDEXEDPOLYCURVE" => self.indexed_curve(&a),
            b"IFCCOMPOSITECURVE" | b"IFCCOMPOSITECURVEONSURFACE" | b"IFCOUTERBOUNDARYCURVE" | b"IFCBOUNDARYCURVE" => {
                let mut out: Vec<P3> = Vec::new();
                for s in at(&a, 0).list() {
                    let Some((sk, st)) = self.kind(s) else { continue };
                    let sa = self.m.args(sk);
                    let (sense, parent) = match st {
                        b"IFCCOMPOSITECURVESEGMENT" | b"IFCREPARAMETRISEDCOMPOSITECURVESEGMENT" => (at(&sa, 1).is_true().unwrap_or(true), at(&sa, 2)),
                        _ => {
                            self.note("composite curve segments of a newer kind were skipped");
                            continue;
                        }
                    };
                    let Some(mut seg) = self.curve(parent, depth + 1) else { continue };
                    if !sense {
                        seg.reverse();
                    }
                    if out.last().is_some_and(|l| seg.first().is_some_and(|f| len(sub(*l, *f)) < 1e-9)) {
                        seg.remove(0);
                    }
                    out.extend(seg);
                }
                out
            }
            b"IFCTRIMMEDCURVE" => self.trimmed(&a, depth)?,
            b"IFCBSPLINECURVEWITHKNOTS" | b"IFCRATIONALBSPLINECURVEWITHKNOTS" => {
                let p = usize::try_from(at(&a, 0).int()?).ok()?;
                let ctrl: Vec<P3> = at(&a, 1).list().iter().filter_map(|v| self.point(v)).collect();
                let mults: Vec<i64> = at(&a, 5).list().iter().filter_map(V::int).collect();
                let vals: Vec<f64> = at(&a, 6).list().iter().filter_map(V::num).collect();
                let k = nurbs::knots(&vals, &mults, p, ctrl.len())?;
                let w: Vec<f64> = at(&a, 8).list().iter().filter_map(V::num).collect();
                let w = if w.len() == ctrl.len() { w } else { Vec::new() };
                let steps = if p == 1 { ctrl.len() - 1 } else { (ctrl.len() * 4).clamp(8, 128) };
                if p == 1 && w.is_empty() {
                    ctrl
                } else {
                    nurbs::sample_curve(&ctrl, &w, p, &k, steps)
                }
            }
            b"IFCCIRCLE" | b"IFCELLIPSE" => {
                let m = self.placement(at(&a, 0)).unwrap_or(Aff::ID);
                let rx = at(&a, 1).num()?;
                let ry = if t == b"IFCELLIPSE" { at(&a, 2).num()? } else { rx };
                self.circle(rx, ry).iter().map(|p| m.point([p[0], p[1], 0.0])).collect()
            }
            _ => {
                let name = super::classes::display(t);
                self.note(format!("curves of type {name} are not read yet"));
                return None;
            }
        };
        let mut pts: Vec<P3> = pts;
        pts.retain(|p| p.iter().all(|v| v.is_finite()));
        if t != b"IFCTRIMMEDCURVE" {
            let closed = pts.len() > 2 && pts.first() == pts.last();
            pts.dedup();
            if closed {
                dedup3(&mut pts);
            }
        }
        (pts.len() >= 2).then_some(pts)
    }

    fn indexed_curve(&mut self, a: &[V]) -> Vec<P3> {
        let pts = self.point_list(at(a, 0));
        let get = |i: i64| -> Option<P3> { pts.get(usize::try_from(i - 1).ok()?).copied() };
        let segs = at(a, 1).list();
        if segs.is_empty() {
            return pts.clone();
        }
        let mut out: Vec<P3> = Vec::new();
        for s in segs {
            let V::Typed(name, inner) = s else { continue };
            let idx: Vec<P3> = inner.list().iter().filter_map(|v| get(v.int()?)).collect();
            let mut seg = if name.eq_ignore_ascii_case(b"IFCARCINDEX") && idx.len() == 3 {
                self.arc3(idx[0], idx[1], idx[2])
            } else {
                idx
            };
            if out.last().is_some_and(|l| seg.first() == Some(l)) {
                seg.remove(0);
            }
            out.extend(seg);
        }
        out
    }

    /// Arc through three points, tessellated from the first to the last.
    pub fn arc3(&self, p1: P3, p2: P3, p3: P3) -> Vec<P3> {
        let (ax, ay) = (p1[0], p1[1]);
        let (bx, by) = (p2[0], p2[1]);
        let (cx, cy) = (p3[0], p3[1]);
        let d = 2.0 * (ax * (by - cy) + bx * (cy - ay) + cx * (ay - by));
        if d.abs() < 1e-14 * (1.0 + ax.abs() + bx.abs() + cx.abs()).powi(2) {
            return vec![p1, p2, p3];
        }
        let ux = ((ax * ax + ay * ay) * (by - cy) + (bx * bx + by * by) * (cy - ay) + (cx * cx + cy * cy) * (ay - by)) / d;
        let uy = ((ax * ax + ay * ay) * (cx - bx) + (bx * bx + by * by) * (ax - cx) + (cx * cx + cy * cy) * (bx - ax)) / d;
        let r = ((ax - ux).powi(2) + (ay - uy).powi(2)).sqrt();
        let t1 = (ay - uy).atan2(ax - ux);
        let t2 = (by - uy).atan2(bx - ux);
        let t3 = (cy - uy).atan2(cx - ux);
        let ccw = (bx - ax) * (cy - by) - (by - ay) * (cx - bx) > 0.0;
        let wrap = |mut x: f64, from: f64| {
            if ccw {
                while x < from {
                    x += TAU;
                }
            } else {
                while x > from {
                    x -= TAU;
                }
            }
            x
        };
        let t2 = wrap(t2, t1);
        let t3 = wrap(t3, t2);
        let sweep = t3 - t1;
        let n = self.segments(r, sweep).max(2);
        let mut out = Vec::with_capacity(n + 1);
        for i in 0..=n {
            let t = t1 + sweep * i as f64 / n as f64;
            let z = p1[2] + (p3[2] - p1[2]) * i as f64 / n as f64;
            out.push([ux + r * t.cos(), uy + r * t.sin(), z]);
        }
        out[0] = p1;
        out[n] = p3;
        out
    }

    fn trimmed(&mut self, a: &[V], depth: usize) -> Option<Vec<P3>> {
        let (bk, bt) = self.kind(at(a, 0))?;
        let ba = self.m.args(bk);
        let sense = at(a, 3).is_true().unwrap_or(true);
        let prefer_param = at(a, 4).enumeration() == Some(b"PARAMETER");
        let trim = |v: &V| -> (Option<f64>, Option<P3>) {
            let mut par = None;
            let mut pt = None;
            for x in v.list() {
                match x {
                    V::Typed(n, inner) if n.eq_ignore_ascii_case(b"IFCPARAMETERVALUE") => par = inner.num(),
                    V::Ref(_) => pt = self.point(x),
                    _ => {}
                }
            }
            (par, pt)
        };
        let (t1, t2) = (trim(at(a, 1)), trim(at(a, 2)));
        match bt {
            b"IFCCIRCLE" | b"IFCELLIPSE" => {
                let m = self.placement(at(&ba, 0)).unwrap_or(Aff::ID);
                let rx = at(&ba, 1).num()?;
                let ry = if bt == b"IFCELLIPSE" { at(&ba, 2).num()? } else { rx };
                if !(rx > 0.0 && ry > 0.0) {
                    return None;
                }
                let inv = m.inverse()?;
                let angle_of = |(par, pt): (Option<f64>, Option<P3>)| -> Option<f64> {
                    let from_pt = pt.map(|p| {
                        let l = inv.point(p);
                        (l[1] / ry).atan2(l[0] / rx)
                    });
                    let from_par = par.map(|v| v * self.angle);
                    if prefer_param {
                        from_par.or(from_pt)
                    } else {
                        from_pt.or(from_par)
                    }
                };
                let a0 = angle_of(t1)?;
                let mut a1 = angle_of(t2)?;
                if sense {
                    while a1 <= a0 {
                        a1 += TAU;
                    }
                    while a1 - a0 > TAU + 1e-12 {
                        a1 -= TAU;
                    }
                } else {
                    while a1 >= a0 {
                        a1 -= TAU;
                    }
                    while a0 - a1 > TAU + 1e-12 {
                        a1 += TAU;
                    }
                }
                let sweep = a1 - a0;
                let n = self.segments(rx.max(ry), sweep).max(1);
                let mut out: Vec<P3> = (0..=n)
                    .map(|i| {
                        let t = a0 + sweep * i as f64 / n as f64;
                        m.point([rx * t.cos(), ry * t.sin(), 0.0])
                    })
                    .collect();
                if !prefer_param {
                    if let (Some(p), Some(q)) = (t1.1, t2.1) {
                        out[0] = p;
                        out[n] = q;
                    }
                }
                Some(out)
            }
            b"IFCLINE" => {
                let o = self.point(at(&ba, 0))?;
                let (vk, _) = self.kind(at(&ba, 1))?;
                let va = self.m.args(vk);
                let d = norm(self.direction(at(&va, 0))?)?;
                let mag = at(&va, 1).num().unwrap_or(1.0);
                let at_par = |p: f64| [o[0] + d[0] * mag * p, o[1] + d[1] * mag * p, o[2] + d[2] * mag * p];
                let pick = |(par, pt): (Option<f64>, Option<P3>)| -> Option<P3> {
                    if prefer_param {
                        par.map(at_par).or(pt)
                    } else {
                        pt.or(par.map(at_par))
                    }
                };
                let (p, q) = (pick(t1)?, pick(t2)?);
                Some(vec![p, q])
            }
            _ => {
                let mut c = self.curve(at(a, 0), depth + 1)?;
                if let (Some(p), Some(q)) = (t1.1, t2.1) {
                    let near = |x: P3| (0..c.len()).min_by(|&i, &j| len(sub(c[i], x)).total_cmp(&len(sub(c[j], x))));
                    if let (Some(i), Some(j)) = (near(p), near(q)) {
                        c = if i <= j { c[i..=j].to_vec() } else { c[j..=i].iter().rev().copied().collect() };
                    }
                }
                if !sense {
                    c.reverse();
                }
                Some(c)
            }
        }
    }

    /// Points along an edge's curve from one vertex to the other (`sense` false runs against the curve).
    pub fn edge_curve(&mut self, v: &V, p0: P3, p1: P3, sense: bool) -> Option<Vec<P3>> {
        let (k, t) = self.kind(v)?;
        if t == b"IFCLINE" {
            return Some(vec![p0, p1]);
        }
        if t == b"IFCCIRCLE" || t == b"IFCELLIPSE" {
            let a = self.m.args(k);
            let m = self.placement(at(&a, 0)).unwrap_or(Aff::ID);
            let rx = at(&a, 1).num()?;
            let ry = if t == b"IFCELLIPSE" { at(&a, 2).num()? } else { rx };
            if !(rx > 0.0 && ry > 0.0) {
                return None;
            }
            let inv = m.inverse()?;
            let ang = |p: P3| {
                let l = inv.point(p);
                (l[1] / ry).atan2(l[0] / rx)
            };
            let a0 = ang(p0);
            let mut a1 = ang(p1);
            if sense {
                while a1 <= a0 + 1e-12 {
                    a1 += TAU;
                }
            } else {
                while a1 >= a0 - 1e-12 {
                    a1 -= TAU;
                }
            }
            let sweep = a1 - a0;
            let n = self.segments(rx.max(ry), sweep).max(1);
            let mut out: Vec<P3> = (0..=n)
                .map(|i| {
                    let t = a0 + sweep * i as f64 / n as f64;
                    m.point([rx * t.cos(), ry * t.sin(), 0.0])
                })
                .collect();
            out[0] = p0;
            out[n] = p1;
            return Some(out);
        }
        let mut c = self.curve(v, 1)?;
        let d = |a: P3, b: P3| len(sub(a, b));
        if d(c[c.len() - 1], p0) + d(c[0], p1) < d(c[0], p0) + d(c[c.len() - 1], p1) {
            c.reverse();
        }
        let n = c.len();
        c[0] = p0;
        c[n - 1] = p1;
        Some(c)
    }
}

fn transform(polys: Vec<Poly>, m: &Aff) -> Vec<Poly> {
    let f = |l: &Vec<P2>| -> Vec<P2> {
        l.iter()
            .map(|p| {
                let q = m.point([p[0], p[1], 0.0]);
                [q[0], q[1]]
            })
            .collect()
    };
    polys
        .into_iter()
        .map(|p| {
            let outer = f(&p.outer);
            let holes = p.holes.iter().map(f).collect();
            Poly { outer, holes }
        })
        .filter(|p| signed_area(&p.outer).abs() > 0.0)
        .collect()
}
