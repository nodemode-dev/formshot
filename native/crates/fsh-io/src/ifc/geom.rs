use super::math::{add, cross, dot, frame, len, mul, norm, sub, Aff, P2, P3};
use super::nurbs;
use super::step::{at, Model, V};
use super::tess::{dedup3, triangulate2, triangulate3};
use std::collections::{BTreeMap, HashMap};

pub(crate) const MAX_DEPTH: usize = 24;
pub(crate) const MAX_TRIANGLES: usize = 30_000_000;

/// One planar region: an outer loop and its holes.
#[derive(Clone, Debug, Default)]
pub(crate) struct Poly {
    pub outer: Vec<P2>,
    pub holes: Vec<Vec<P2>>,
}

/// Triangles in double precision, with authored normals while every vertex has one.
#[derive(Clone, Debug, Default)]
pub(crate) struct Tris {
    pub pos: Vec<P3>,
    pub nrm: Vec<[f32; 3]>,
    pub idx: Vec<u32>,
}

impl Tris {
    pub fn tri_count(&self) -> usize {
        self.idx.len() / 3
    }

    fn add(&mut self, p: &[P3], n: Option<&[[f32; 3]]>, tris: &[[usize; 3]]) {
        if p.len() > u32::MAX as usize - self.pos.len() {
            return;
        }
        let had = self.pos.is_empty() || self.nrm.len() == self.pos.len();
        let b = self.pos.len() as u32;
        self.pos.extend_from_slice(p);
        match n {
            Some(n) if had && n.len() == p.len() => self.nrm.extend_from_slice(n),
            _ => self.nrm.clear(),
        }
        for t in tris {
            if t.iter().all(|&i| i < p.len()) {
                self.idx.extend(t.iter().map(|&i| b + i as u32));
            }
        }
    }

    pub fn push(&mut self, p: &[P3], tris: &[[usize; 3]]) {
        self.add(p, None, tris);
    }

    pub fn push_with_normals(&mut self, p: &[P3], n: &[[f32; 3]], tris: &[[usize; 3]]) {
        self.add(p, Some(n), tris);
    }

    pub fn append(&mut self, o: &Tris, xf: &Aff) {
        let mut c = o.clone();
        c.transform(xf);
        let tris: Vec<[usize; 3]> = c.idx.as_chunks::<3>().0.iter().map(|t| [t[0] as usize, t[1] as usize, t[2] as usize]).collect();
        let n = (!c.nrm.is_empty() && c.nrm.len() == c.pos.len()).then_some(c.nrm.as_slice());
        self.add(&c.pos, n, &tris);
    }

    /// Applies a placement in place; a mirroring placement reverses the winding.
    pub fn transform(&mut self, xf: &Aff) {
        if *xf == Aff::ID {
            return;
        }
        for p in &mut self.pos {
            *p = xf.point(*p);
        }
        let inv = xf.inverse().unwrap_or(Aff::ID);
        for n in &mut self.nrm {
            let v = [n[0] as f64, n[1] as f64, n[2] as f64];
            let t = [
                inv.0[0][0] * v[0] + inv.0[1][0] * v[1] + inv.0[2][0] * v[2],
                inv.0[0][1] * v[0] + inv.0[1][1] * v[1] + inv.0[2][1] * v[2],
                inv.0[0][2] * v[0] + inv.0[1][2] * v[1] + inv.0[2][2] * v[2],
            ];
            let w = norm(t).unwrap_or([0.0, 0.0, 1.0]);
            *n = [w[0] as f32, w[1] as f32, w[2] as f32];
        }
        if xf.det() < 0.0 {
            for t in self.idx.as_chunks_mut::<3>().0 {
                t.swap(1, 2);
            }
        }
    }
}

fn flip_tris(t: &[[usize; 3]]) -> Vec<[usize; 3]> {
    t.iter().map(|t| [t[0], t[2], t[1]]).collect()
}

/// What the geometry readers share: the model, the angle and length units, caches and warning counts.
pub(crate) struct Ctx<'m, 'a> {
    pub m: &'m Model<'a>,
    pub angle: f64,
    pub metre: f64,
    pub notes: BTreeMap<String, usize>,
    pub triangles: usize,
    placements: HashMap<u32, Aff>,
}

impl<'m, 'a> Ctx<'m, 'a> {
    pub fn new(m: &'m Model<'a>, angle: f64, metre: f64) -> Self {
        Ctx { m, angle, metre, notes: BTreeMap::new(), triangles: 0, placements: HashMap::new() }
    }

    pub fn note(&mut self, what: impl Into<String>) {
        *self.notes.entry(what.into()).or_insert(0) += 1;
    }

    pub fn ty(&self, k: u32) -> &'m [u8] {
        self.m.type_name(k)
    }

    pub fn kind(&self, v: &V) -> Option<(u32, &'m [u8])> {
        let k = self.m.find(v.id()?)?;
        Some((k, self.ty(k)))
    }

    pub fn point(&self, v: &V) -> Option<P3> {
        let k = self.m.find(v.id()?)?;
        let (c, _) = self.m.coords(k)?;
        Some(c)
    }

    pub fn direction(&self, v: &V) -> Option<P3> {
        self.point(v)
    }

    /// IfcAxis2Placement3D, IfcAxis2Placement2D or IfcAxis1Placement as a map from its frame to the parent's.
    pub fn placement(&self, v: &V) -> Option<Aff> {
        let (k, t) = self.kind(v)?;
        let a = self.m.args(k);
        let o = self.point(at(&a, 0)).unwrap_or([0.0; 3]);
        let (x, y, z) = match t {
            b"IFCAXIS2PLACEMENT3D" => frame(self.direction(at(&a, 1)), self.direction(at(&a, 2))),
            b"IFCAXIS2PLACEMENT2D" => frame(None, self.direction(at(&a, 1))),
            b"IFCAXIS1PLACEMENT" => frame(self.direction(at(&a, 1)), None),
            _ => return None,
        };
        let r = Aff::from_axes(x, y, z, o);
        r.is_finite().then_some(r)
    }

    pub fn placement_or_id(&self, v: &V) -> Aff {
        self.placement(v).unwrap_or(Aff::ID)
    }

    /// World map of an IfcLocalPlacement chain (memoised, cycles and deep chains cut).
    pub fn object_placement(&mut self, v: &V) -> Aff {
        let Some((k, _)) = self.kind(v) else { return Aff::ID };
        self.local_placement(k, 0)
    }

    fn local_placement(&mut self, k: u32, depth: usize) -> Aff {
        if let Some(a) = self.placements.get(&k) {
            return *a;
        }
        if depth > 64 {
            self.note("placement chains deeper than 64 were cut");
            return Aff::ID;
        }
        let a = self.m.args(k);
        let r = match self.ty(k) {
            b"IFCLOCALPLACEMENT" => {
                let rel = self.placement_or_id(at(&a, 1));
                match self.kind(at(&a, 0)) {
                    Some((p, _)) if p != k => self.local_placement(p, depth + 1).then(&rel),
                    _ => rel,
                }
            }
            b"IFCGRIDPLACEMENT" => {
                self.note("grid placements were read as the grid's origin");
                Aff::ID
            }
            other => {
                let name = String::from_utf8_lossy(other).into_owned();
                self.note(format!("placements of type {name} were read as the origin"));
                Aff::ID
            }
        };
        self.placements.insert(k, r);
        r
    }

    /// IfcCartesianTransformationOperator2D or 3D, uniform or not.
    pub fn operator(&self, v: &V) -> Option<Aff> {
        let (k, t) = self.kind(v)?;
        let a = self.m.args(k);
        let o = self.point(at(&a, 2)).unwrap_or([0.0; 3]);
        let s = at(&a, 3).num().unwrap_or(1.0);
        let three = t.starts_with(b"IFCCARTESIANTRANSFORMATIONOPERATOR3D");
        let two = t.starts_with(b"IFCCARTESIANTRANSFORMATIONOPERATOR2D");
        if !three && !two {
            return None;
        }
        let nonuniform = t.ends_with(b"NONUNIFORM");
        let z = if three { self.direction(at(&a, 4)).and_then(norm).unwrap_or([0.0, 0.0, 1.0]) } else { [0.0, 0.0, 1.0] };
        let (x, y0, z) = frame(Some(z), self.direction(at(&a, 0)));
        let y = match self.direction(at(&a, 1)).map(|d| sub(d, add(mul(z, dot(d, z)), mul(x, dot(d, x))))).and_then(norm) {
            Some(d) => d,
            None => y0,
        };
        let (s2, s3) = if nonuniform {
            let i = if three { 5 } else { 4 };
            (at(&a, i).num().unwrap_or(s), if three { at(&a, 6).num().unwrap_or(s) } else { 1.0 })
        } else {
            (s, if three { s } else { 1.0 })
        };
        let r = Aff::from_axes(mul(x, s), mul(y, s2), mul(z, s3), o);
        (r.is_finite() && r.det().abs() > 1e-18).then_some(r)
    }

    pub fn segments(&self, radius: f64, sweep: f64) -> usize {
        let r = (radius.abs() * self.metre).max(1e-6);
        let full = (12.0 + 36.0 * r.sqrt()).clamp(12.0, 72.0);
        ((full * sweep.abs() / std::f64::consts::TAU).ceil() as usize).clamp(1, 256)
    }

    fn budget(&mut self, added: usize) -> bool {
        self.triangles = self.triangles.saturating_add(added);
        self.triangles <= MAX_TRIANGLES
    }

    /// Triangles of one representation item in its representation's frame, appended to `out`.
    pub fn item(&mut self, k: u32, out: &mut Tris, depth: usize) {
        if depth > MAX_DEPTH || self.triangles > MAX_TRIANGLES {
            return;
        }
        let before = out.tri_count();
        let t = self.ty(k);
        let a = self.m.args(k);
        match t {
            b"IFCEXTRUDEDAREASOLID" | b"IFCEXTRUDEDAREASOLIDTAPERED" => self.extrusion(&a, out),
            b"IFCREVOLVEDAREASOLID" | b"IFCREVOLVEDAREASOLIDTAPERED" => self.revolution(&a, out),
            b"IFCFACETEDBREP" | b"IFCFACETEDBREPWITHVOIDS" | b"IFCADVANCEDBREP" | b"IFCADVANCEDBREPWITHVOIDS" => {
                if let Some((s, _)) = self.kind(at(&a, 0)) {
                    self.shell(s, out);
                }
                for v in at(&a, 1).list() {
                    if let Some((s, _)) = self.kind(v) {
                        self.shell(s, out);
                    }
                }
            }
            b"IFCCLOSEDSHELL" | b"IFCOPENSHELL" | b"IFCCONNECTEDFACESET" => self.shell(k, out),
            b"IFCSHELLBASEDSURFACEMODEL" | b"IFCFACEBASEDSURFACEMODEL" => {
                for v in at(&a, 0).list() {
                    if let Some((s, _)) = self.kind(v) {
                        self.shell(s, out);
                    }
                }
            }
            b"IFCFACE" | b"IFCFACESURFACE" | b"IFCADVANCEDFACE" => self.face(k, out),
            b"IFCTRIANGULATEDFACESET" | b"IFCTRIANGULATEDIRREGULARNETWORK" => self.triangulated(k, &a, out),
            b"IFCPOLYGONALFACESET" => self.polygonal(k, &a, out),
            b"IFCBOOLEANCLIPPINGRESULT" | b"IFCBOOLEANRESULT" => {
                let op = at(&a, 0).enumeration().unwrap_or(b"");
                if let Some((f, _)) = self.kind(at(&a, 1)) {
                    self.item(f, out, depth + 1);
                }
                if op == b"UNION" {
                    if let Some((s, _)) = self.kind(at(&a, 2)) {
                        self.item(s, out, depth + 1);
                    }
                } else {
                    self.note("boolean results were read as their first operand (nothing was cut away)");
                }
            }
            b"IFCCSGSOLID" => {
                if let Some((s, _)) = self.kind(at(&a, 0)) {
                    self.item(s, out, depth + 1);
                }
            }
            b"IFCBLOCK" => self.block(&a, out),
            b"IFCRIGHTCIRCULARCYLINDER" => self.cylinder(&a, out),
            b"IFCSWEPTDISKSOLID" | b"IFCSWEPTDISKSOLIDPOLYGONAL" => self.swept_disk(&a, out),
            b"IFCMAPPEDITEM" => {
                if let Some((rep, m)) = self.mapping(&a) {
                    let mut inner = Tris::default();
                    for it in self.rep_items(rep) {
                        self.item(it, &mut inner, depth + 1);
                    }
                    out.append(&inner, &m);
                }
            }
            b"IFCGEOMETRICSET" | b"IFCGEOMETRICCURVESET" | b"IFCPOLYLINE" | b"IFCINDEXEDPOLYCURVE" | b"IFCCOMPOSITECURVE"
            | b"IFCTRIMMEDCURVE" | b"IFCCARTESIANPOINT" | b"IFCCIRCLE" | b"IFCLINE" | b"IFCTEXTLITERAL"
            | b"IFCTEXTLITERALWITHEXTENT" | b"IFCANNOTATIONFILLAREA" | b"IFCCARTESIANPOINTLIST3D" | b"IFCPOLYLINE3D"
            | b"IFCBOUNDINGBOX" => {}
            other => {
                let name = super::classes::display(other);
                self.note(format!("representation items of type {name} are not read yet"));
            }
        }
        if !self.budget(out.tri_count().saturating_sub(before)) {
            self.note("the model passed 30 million triangles; the rest was skipped");
        }
    }

    /// Representation and placement of an IfcMappedItem: (IfcShapeRepresentation, target * origin).
    pub fn mapping(&self, a: &[V]) -> Option<(u32, Aff)> {
        let (src, _) = self.kind(at(a, 0))?;
        let s = self.m.args(src);
        let origin = match self.kind(at(&s, 0)) {
            Some((_, t)) if t.starts_with(b"IFCCARTESIANTRANSFORMATIONOPERATOR") => self.operator(at(&s, 0))?,
            _ => self.placement_or_id(at(&s, 0)),
        };
        let (rep, _) = self.kind(at(&s, 1))?;
        let target = self.operator(at(a, 1)).unwrap_or(Aff::ID);
        Some((rep, target.then(&origin)))
    }

    pub fn rep_items(&self, rep: u32) -> Vec<u32> {
        let a = self.m.args(rep);
        at(&a, 3).list().iter().filter_map(|v| self.m.find(v.id()?)).collect()
    }

    fn extrusion(&mut self, a: &[V], out: &mut Tris) {
        let polys = self.profile(at(a, 0), 0);
        if polys.is_empty() {
            return;
        }
        let pos = self.placement_or_id(at(a, 1));
        let dir = self.direction(at(a, 2)).and_then(norm).unwrap_or([0.0, 0.0, 1.0]);
        let Some(depth) = at(a, 3).num() else { return };
        let d = mul(dir, depth);
        if len(d) < 1e-12 {
            return;
        }
        let up = d[2] >= 0.0;
        let mut local = Tris::default();
        for p in &polys {
            prism(p, d, up, &mut local);
        }
        local.transform(&pos);
        out.append(&local, &Aff::ID);
    }

    fn revolution(&mut self, a: &[V], out: &mut Tris) {
        let polys = self.profile(at(a, 0), 0);
        if polys.is_empty() {
            return;
        }
        let pos = self.placement_or_id(at(a, 1));
        let Some(axis) = self.placement(at(a, 2)) else { return };
        let Some(angle) = at(a, 3).num().map(|v| v * self.angle) else { return };
        let angle = angle.clamp(-std::f64::consts::TAU, std::f64::consts::TAU);
        let o = axis.origin();
        let Some(ax) = norm(axis.col(2)) else { return };
        let radius = polys.iter().flat_map(|p| p.outer.iter()).map(|q| len(sub([q[0], q[1], 0.0], o))).fold(0.0, f64::max);
        let n = self.segments(radius, angle).max(3);
        let closed = (angle.abs() - std::f64::consts::TAU).abs() < 1e-9;
        let rot = |p: P3, t: f64| -> P3 {
            let v = sub(p, o);
            let (s, c) = t.sin_cos();
            let k = ax;
            let r = add(add(mul(v, c), mul(cross(k, v), s)), mul(k, dot(k, v) * (1.0 - c)));
            add(o, r)
        };
        let mut local = Tris::default();
        for p in &polys {
            let mut loops: Vec<Vec<P2>> = vec![p.outer.clone()];
            loops.extend(p.holes.iter().cloned());
            for (li, l) in loops.iter().enumerate() {
                let ccw = super::tess::signed_area(l) > 0.0;
                let want = li == 0;
                let l: Vec<P2> = if ccw == want { l.clone() } else { l.iter().rev().copied().collect() };
                let m = l.len();
                if m < 2 {
                    continue;
                }
                let mut pts = Vec::with_capacity(m * (n + 1));
                for s in 0..=n {
                    let t = angle * s as f64 / n as f64;
                    pts.extend(l.iter().map(|q| rot([q[0], q[1], 0.0], t)));
                }
                let mut tris = Vec::with_capacity(m * n * 2);
                for s in 0..n {
                    for i in 0..m {
                        let (a0, b0) = (s * m + i, s * m + (i + 1) % m);
                        let (a1, b1) = (a0 + m, b0 + m);
                        if angle > 0.0 {
                            tris.push([a0, b1, b0]);
                            tris.push([a0, a1, b1]);
                        } else {
                            tris.push([a0, b0, b1]);
                            tris.push([a0, b1, a1]);
                        }
                    }
                }
                local.push(&pts, &tris);
            }
            if !closed {
                let cap = triangulate2(&p.outer, &p.holes);
                let flat: Vec<P2> = p.outer.iter().chain(p.holes.iter().flatten()).copied().collect();
                let start: Vec<P3> = flat.iter().map(|q| [q[0], q[1], 0.0]).collect();
                let end: Vec<P3> = start.iter().map(|&q| rot(q, angle)).collect();
                let s_flip = angle > 0.0;
                local.push(&start, &if s_flip { cap.clone() } else { flip_tris(&cap) });
                local.push(&end, &if s_flip { flip_tris(&cap) } else { cap });
            }
        }
        local.transform(&pos);
        out.append(&local, &Aff::ID);
    }

    fn shell(&mut self, k: u32, out: &mut Tris) {
        let a = self.m.args(k);
        for (i, v) in at(&a, 0).list().iter().enumerate() {
            if i & 0x3FF == 0 && self.triangles > MAX_TRIANGLES {
                return;
            }
            if let Some(f) = v.id().and_then(|id| self.m.find(id)) {
                self.face(f, out);
            }
        }
    }

    fn bound_loop(&mut self, v: &V) -> Option<Vec<P3>> {
        let (k, t) = self.kind(v)?;
        let a = self.m.args(k);
        let mut pts: Vec<P3> = match t {
            b"IFCPOLYLOOP" => at(&a, 0).list().iter().filter_map(|p| self.point(p)).collect(),
            b"IFCEDGELOOP" => self.edge_loop(&a)?,
            _ => {
                self.note("face bounds that are neither polygon nor edge loops were skipped");
                return None;
            }
        };
        dedup3(&mut pts);
        (pts.len() >= 3).then_some(pts)
    }

    fn vertex(&self, v: &V) -> Option<P3> {
        let (k, t) = self.kind(v)?;
        if t != b"IFCVERTEXPOINT" {
            return None;
        }
        self.point(at(&self.m.args(k), 0))
    }

    fn edge_loop(&mut self, a: &[V]) -> Option<Vec<P3>> {
        let mut out: Vec<P3> = Vec::new();
        for (i, oe) in at(a, 0).list().iter().enumerate() {
            if i > 100_000 {
                break;
            }
            let Some((ok, ot)) = self.kind(oe) else { continue };
            let oa = self.m.args(ok);
            let (edge, orient) = if ot == b"IFCORIENTEDEDGE" { (at(&oa, 2).clone(), at(&oa, 3).is_true().unwrap_or(true)) } else { (oe.clone(), true) };
            let Some((ek, et)) = self.kind(&edge) else { continue };
            let ea = self.m.args(ek);
            let (Some(p0), Some(p1)) = (self.vertex(at(&ea, 0)), self.vertex(at(&ea, 1))) else { continue };
            let mut seg = if et == b"IFCEDGECURVE" {
                let same = at(&ea, 3).is_true().unwrap_or(true);
                let (s, e) = if same { (p0, p1) } else { (p1, p0) };
                let mut c = self.edge_curve(at(&ea, 2), s, e, true).unwrap_or_else(|| vec![s, e]);
                if !same {
                    c.reverse();
                }
                c
            } else {
                vec![p0, p1]
            };
            if !orient {
                seg.reverse();
            }
            if out.last().is_some_and(|l| seg.first().is_some_and(|f| len(sub(*l, *f)) < 1e-9)) {
                seg.remove(0);
            }
            out.extend(seg);
        }
        Some(out)
    }

    fn spline_face(&mut self, sk: u32, same: bool, out: &mut Tris) {
        let a = self.m.args(sk);
        let (Some(pu), Some(pv)) = (at(&a, 0).int(), at(&a, 1).int()) else { return };
        let (Ok(pu), Ok(pv)) = (usize::try_from(pu), usize::try_from(pv)) else { return };
        let rows: Vec<Vec<P3>> = at(&a, 2).list().iter().map(|r| r.list().iter().filter_map(|p| self.point(p)).collect()).collect();
        let cv = rows.first().map(|r| r.len()).unwrap_or(0);
        if rows.is_empty() || cv == 0 || rows.iter().any(|r| r.len() != cv) || rows.len() * cv > 1 << 16 {
            return;
        }
        let ints = |i: usize| -> Vec<i64> { at(&a, i).list().iter().filter_map(V::int).collect() };
        let nums = |i: usize| -> Vec<f64> { at(&a, i).list().iter().filter_map(V::num).collect() };
        let (Some(ku), Some(kv)) = (nurbs::knots(&nums(9), &ints(7), pu, rows.len()), nurbs::knots(&nums(10), &ints(8), pv, cv)) else {
            self.note("B-spline faces with inconsistent knots were skipped");
            return;
        };
        let w: Vec<Vec<f64>> = at(&a, 12).list().iter().map(|r| r.list().iter().filter_map(V::num).collect()).collect();
        let w = if w.len() == rows.len() && w.iter().all(|r| r.len() == cv) { w } else { Vec::new() };
        let steps = |c: usize, p: usize| if p == 1 { c - 1 } else { (c * 3).clamp(4, 48) };
        let (nu, nv) = (steps(rows.len(), pu), steps(cv, pv));
        let pts = nurbs::sample_surface(&rows, &w, pu, pv, &ku, &kv, nu, nv);
        let mut tris = Vec::with_capacity(nu * nv * 2);
        for i in 0..nu {
            for j in 0..nv {
                let (a0, b0) = (i * (nv + 1) + j, i * (nv + 1) + j + 1);
                let (a1, b1) = (a0 + nv + 1, b0 + nv + 1);
                if same {
                    tris.push([a0, a1, b1]);
                    tris.push([a0, b1, b0]);
                } else {
                    tris.push([a0, b1, a1]);
                    tris.push([a0, b0, b1]);
                }
            }
        }
        self.note("B-spline faces were drawn over their whole surface, without trimming");
        out.push(&pts, &tris);
    }

    fn cylinder_face(&self, sk: u32, outer: &[P3], holes: &[Vec<P3>]) -> Option<Vec<[usize; 3]>> {
        let a = self.m.args(sk);
        let pos = self.placement(at(&a, 0))?;
        let r = at(&a, 1).num().filter(|r| *r > 0.0)?;
        let inv = pos.inverse()?;
        let map = |l: &[P3]| -> Vec<P2> {
            let mut prev: Option<f64> = None;
            l.iter()
                .map(|p| {
                    let q = inv.point(*p);
                    let mut t = q[1].atan2(q[0]);
                    if let Some(pt) = prev {
                        while t - pt > std::f64::consts::PI {
                            t -= std::f64::consts::TAU;
                        }
                        while pt - t > std::f64::consts::PI {
                            t += std::f64::consts::TAU;
                        }
                    }
                    prev = Some(t);
                    [t * r, q[2]]
                })
                .collect()
        };
        let o2 = map(outer);
        let h2: Vec<Vec<P2>> = holes.iter().map(|h| map(h)).collect();
        let mut tris = triangulate2(&o2, &h2);
        if super::tess::signed_area(&o2) < 0.0 {
            tris = flip_tris(&tris);
        }
        Some(tris)
    }

    fn face(&mut self, k: u32, out: &mut Tris) {
        let a = self.m.args(k);
        let t = self.ty(k);
        let surface = if t == b"IFCFACESURFACE" || t == b"IFCADVANCEDFACE" { self.kind(at(&a, 1)) } else { None };
        if let Some((sk, st)) = surface {
            if st == b"IFCBSPLINESURFACEWITHKNOTS" || st == b"IFCRATIONALBSPLINESURFACEWITHKNOTS" {
                self.spline_face(sk, at(&a, 2).is_true().unwrap_or(true), out);
                return;
            }
        }
        let mut outer: Option<Vec<P3>> = None;
        let mut holes: Vec<Vec<P3>> = Vec::new();
        let mut first: Option<Vec<P3>> = None;
        for b in at(&a, 0).list() {
            let Some((bk, bt)) = self.kind(b) else { continue };
            let ba = self.m.args(bk);
            let Some(mut l) = self.bound_loop(at(&ba, 0)) else { continue };
            if at(&ba, 1).is_true() == Some(false) {
                l.reverse();
            }
            if bt == b"IFCFACEOUTERBOUND" && outer.is_none() {
                outer = Some(l);
            } else if first.is_none() && outer.is_none() {
                first = Some(l);
            } else {
                holes.push(l);
            }
        }
        let outer = match (outer, first) {
            (Some(o), Some(f)) => {
                holes.push(f);
                o
            }
            (Some(o), None) => o,
            (None, Some(f)) => f,
            (None, None) => return,
        };
        let tris = match surface {
            Some((sk, b"IFCCYLINDRICALSURFACE")) => self.cylinder_face(sk, &outer, &holes).unwrap_or_else(|| triangulate3(&outer, &holes)),
            Some((_, b"IFCPLANE")) | None => triangulate3(&outer, &holes),
            Some((_, st)) => {
                let name = super::classes::display(st);
                self.note(format!("faces on {name} surfaces were drawn flat between their edges"));
                triangulate3(&outer, &holes)
            }
        };
        let mut pts = outer;
        for h in holes {
            pts.extend(h);
        }
        out.push(&pts, &tris);
    }

    pub fn point_list(&self, v: &V) -> Vec<P3> {
        let Some((k, _)) = self.kind(v) else { return Vec::new() };
        let Some(raw) = self.m.arg_raw(k, 0) else { return Vec::new() };
        let Some((vals, lens)) = self.m.tuples(raw) else { return Vec::new() };
        let mut out = Vec::with_capacity(lens.len());
        let mut i = 0usize;
        for &l in &lens {
            let l = l as usize;
            let c = &vals[i..i + l];
            out.push([c.first().copied().unwrap_or(0.0), c.get(1).copied().unwrap_or(0.0), c.get(2).copied().unwrap_or(0.0)]);
            i += l;
        }
        out
    }

    fn index_lists(&self, k: u32, n: usize) -> Option<(Vec<f64>, Vec<u32>)> {
        let raw = self.m.arg_raw(k, n)?;
        if raw.first() != Some(&b'(') {
            return None;
        }
        self.m.tuples(raw)
    }

    fn triangulated(&mut self, k: u32, a: &[V], out: &mut Tris) {
        let coords = self.point_list(at(a, 0));
        if coords.is_empty() {
            return;
        }
        let normals: Vec<[f32; 3]> = match self.m.arg_raw(k, 1).and_then(|r| self.m.tuples(r)) {
            Some((v, l)) if l.iter().all(|&x| x == 3) => v.as_chunks::<3>().0.iter().map(|c| [c[0] as f32, c[1] as f32, c[2] as f32]).collect(),
            _ => Vec::new(),
        };
        let Some((idx, lens)) = self.index_lists(k, 3) else { return };
        let pn: Vec<usize> = match self.m.arg_raw(k, 4) {
            Some(r) if r.first() == Some(&b'(') && !r[1..].trim_ascii_start().starts_with(b"(") => {
                at(a, 4).list().iter().filter_map(|v| v.int()).map(|i| i.max(0) as usize).collect()
            }
            _ => Vec::new(),
        };
        let resolve = |i: f64| -> Option<usize> {
            let i = i as i64 - 1;
            if i < 0 {
                return None;
            }
            let i = i as usize;
            if pn.is_empty() {
                (i < coords.len()).then_some(i)
            } else {
                pn.get(i).and_then(|&p| p.checked_sub(1)).filter(|&p| p < coords.len())
            }
        };
        let use_normals = normals.len() == if pn.is_empty() { coords.len() } else { pn.len() } && !normals.is_empty();
        let mut tris = Vec::with_capacity(lens.len());
        let mut o = 0usize;
        let mut nidx: Vec<usize> = Vec::new();
        for &l in &lens {
            let l = l as usize;
            if l == 3 {
                let t = &idx[o..o + 3];
                if let (Some(x), Some(y), Some(z)) = (resolve(t[0]), resolve(t[1]), resolve(t[2])) {
                    tris.push([x, y, z]);
                    nidx.push(t[0] as usize - 1);
                    nidx.push(t[1] as usize - 1);
                    nidx.push(t[2] as usize - 1);
                }
            }
            o += l;
        }
        if use_normals {
            let mut p = Vec::with_capacity(tris.len() * 3);
            let mut n = Vec::with_capacity(tris.len() * 3);
            let mut t2 = Vec::with_capacity(tris.len());
            for (ti, t) in tris.iter().enumerate() {
                for c in 0..3 {
                    p.push(coords[t[c]]);
                    n.push(normals.get(nidx[ti * 3 + c]).copied().unwrap_or([0.0, 0.0, 1.0]));
                }
                t2.push([ti * 3, ti * 3 + 1, ti * 3 + 2]);
            }
            out.push_with_normals(&p, &n, &t2);
        } else {
            out.push(&coords, &tris);
        }
    }

    fn polygonal(&mut self, _k: u32, a: &[V], out: &mut Tris) {
        let coords = self.point_list(at(a, 0));
        if coords.is_empty() {
            return;
        }
        let pn: Vec<usize> = at(a, 3).list().iter().filter_map(|v| v.int()).map(|i| i.max(0) as usize).collect();
        let resolve = |i: i64| -> Option<P3> {
            let i = usize::try_from(i - 1).ok()?;
            let j = if pn.is_empty() { i } else { pn.get(i)?.checked_sub(1)? };
            coords.get(j).copied()
        };
        let lp = |v: &V| -> Vec<P3> {
            let mut l: Vec<P3> = v.list().iter().filter_map(|x| resolve(x.int()?)).collect();
            dedup3(&mut l);
            l
        };
        for (i, f) in at(a, 2).list().iter().enumerate() {
            if i & 0x3FF == 0 && self.triangles > MAX_TRIANGLES {
                return;
            }
            let Some((fk, _)) = self.kind(f) else { continue };
            let fa = self.m.args(fk);
            let outer = lp(at(&fa, 0));
            if outer.len() < 3 {
                continue;
            }
            let holes: Vec<Vec<P3>> = at(&fa, 1).list().iter().map(lp).filter(|h| h.len() >= 3).collect();
            let tris = triangulate3(&outer, &holes);
            let mut pts = outer;
            for h in holes {
                pts.extend(h);
            }
            out.push(&pts, &tris);
        }
    }

    fn block(&mut self, a: &[V], out: &mut Tris) {
        let pos = self.placement_or_id(at(a, 0));
        let (Some(x), Some(y), Some(z)) = (at(a, 1).num(), at(a, 2).num(), at(a, 3).num()) else { return };
        let p = Poly { outer: vec![[0.0, 0.0], [x, 0.0], [x, y], [0.0, y]], holes: Vec::new() };
        let mut local = Tris::default();
        prism(&p, [0.0, 0.0, z], z >= 0.0, &mut local);
        local.transform(&pos);
        out.append(&local, &Aff::ID);
    }

    fn cylinder(&mut self, a: &[V], out: &mut Tris) {
        let pos = self.placement_or_id(at(a, 0));
        let (Some(h), Some(r)) = (at(a, 1).num(), at(a, 2).num()) else { return };
        let p = Poly { outer: self.circle(r, r), holes: Vec::new() };
        let mut local = Tris::default();
        prism(&p, [0.0, 0.0, h], h >= 0.0, &mut local);
        local.transform(&pos);
        out.append(&local, &Aff::ID);
    }

    pub fn circle(&self, rx: f64, ry: f64) -> Vec<P2> {
        let n = self.segments(rx.abs().max(ry.abs()), std::f64::consts::TAU).max(8);
        (0..n)
            .map(|i| {
                let t = std::f64::consts::TAU * i as f64 / n as f64;
                [rx * t.cos(), ry * t.sin()]
            })
            .collect()
    }

    fn swept_disk(&mut self, a: &[V], out: &mut Tris) {
        let Some(r) = at(a, 1).num().filter(|r| *r > 0.0) else { return };
        let Some(mut path) = self.curve(at(a, 0), 0) else { return };
        dedup3(&mut path);
        if path.len() < 2 {
            return;
        }
        let n = self.segments(r, std::f64::consts::TAU).clamp(8, 32);
        let t0 = norm(sub(path[1], path[0])).unwrap_or([0.0, 0.0, 1.0]);
        let (mut u, _, _) = frame(Some(t0), None);
        let mut pts: Vec<P3> = Vec::with_capacity(path.len() * n);
        for i in 0..path.len() {
            let tin = if i > 0 { norm(sub(path[i], path[i - 1])) } else { None };
            let tout = if i + 1 < path.len() { norm(sub(path[i + 1], path[i])) } else { None };
            let t = match (tin, tout) {
                (Some(a), Some(b)) => norm(add(a, b)).unwrap_or(b),
                (Some(a), None) => a,
                (None, Some(b)) => b,
                (None, None) => t0,
            };
            u = norm(sub(u, mul(t, dot(u, t)))).unwrap_or_else(|| frame(Some(t), None).0);
            let v = cross(t, u);
            let scale = match (tin, tout) {
                (Some(a), Some(b)) => 1.0 / dot(norm(add(a, b)).unwrap_or(b), b).max(0.25),
                _ => 1.0,
            };
            for s in 0..n {
                let ang = std::f64::consts::TAU * s as f64 / n as f64;
                let (sn, cs) = ang.sin_cos();
                let off = add(mul(u, r * cs * scale), mul(v, r * sn));
                pts.push(add(path[i], off));
            }
        }
        let mut tris = Vec::new();
        for i in 0..path.len() - 1 {
            for s in 0..n {
                let (a0, b0) = (i * n + s, i * n + (s + 1) % n);
                let (a1, b1) = (a0 + n, b0 + n);
                tris.push([a0, b0, b1]);
                tris.push([a0, b1, a1]);
            }
        }
        let last = (path.len() - 1) * n;
        for s in 1..n - 1 {
            tris.push([0, s + 1, s]);
            tris.push([last, last + s, last + s + 1]);
        }
        out.push(&pts, &tris);
    }
}

/// A straight prism over a planar region: caps and sides, outward facing.
pub(crate) fn prism(p: &Poly, d: P3, up: bool, out: &mut Tris) {
    if p.outer.len() < 3 {
        return;
    }
    let cap = triangulate2(&p.outer, &p.holes);
    if cap.is_empty() {
        return;
    }
    let flat: Vec<P2> = p.outer.iter().chain(p.holes.iter().flatten()).copied().collect();
    let bottom: Vec<P3> = flat.iter().map(|q| [q[0], q[1], 0.0]).collect();
    let top: Vec<P3> = bottom.iter().map(|&q| add(q, d)).collect();
    let mut local = Tris::default();
    local.push(&bottom, &flip_tris(&cap));
    local.push(&top, &cap);
    let mut loops: Vec<Vec<P2>> = vec![p.outer.clone()];
    loops.extend(p.holes.iter().cloned());
    for (li, l) in loops.iter().enumerate() {
        if l.len() < 2 {
            continue;
        }
        let ccw = super::tess::signed_area(l) > 0.0;
        let l: Vec<P2> = if ccw == (li == 0) { l.clone() } else { l.iter().rev().copied().collect() };
        let m = l.len();
        let mut pts = Vec::with_capacity(m * 4);
        let mut tris = Vec::with_capacity(m * 2);
        for i in 0..m {
            let (a, b) = (l[i], l[(i + 1) % m]);
            let a0 = [a[0], a[1], 0.0];
            let b0 = [b[0], b[1], 0.0];
            let s = pts.len();
            pts.extend_from_slice(&[a0, b0, add(b0, d), add(a0, d)]);
            tris.push([s, s + 1, s + 2]);
            tris.push([s, s + 2, s + 3]);
        }
        local.push(&pts, &tris);
    }
    if !up {
        for t in local.idx.as_chunks_mut::<3>().0 {
            t.swap(1, 2);
        }
    }
    out.append(&local, &Aff::ID);
}
