use super::classes::{display, is_void};
use super::geom::{Ctx, Tris, MAX_TRIANGLES};
use super::math::{len, Aff, P3};
use super::step::{at, Model, V};
use super::style::Styles;
use crate::error::Result;
use crate::raw::{RawMesh, RawNode, RawScene};
use crate::watch::{Stage, Watch};
use fsh_core::Vec3;
use std::collections::{HashMap, HashSet};

const MAX_NODES: usize = 2_000_000;
const MAX_META_PER_NODE: usize = 160;
const MAX_META_VALUE: usize = 256;
const MAX_META_TOTAL: usize = 16 << 20;
const FAR_METRES: f64 = 1000.0;
const RECENTRE_METRES: f64 = 100.0;

/// Metadata entries of one node.
pub type Meta = Vec<(String, String)>;

struct Obj {
    k: u32,
    parent: Option<usize>,
    world: Aff,
}

pub(crate) struct Built {
    pub scene: RawScene,
    pub meta: Vec<Meta>,
}

fn spatial(t: &[u8]) -> bool {
    matches!(
        t,
        b"IFCPROJECT" | b"IFCSITE" | b"IFCBUILDING" | b"IFCBUILDINGSTOREY" | b"IFCSPACE" | b"IFCEXTERNALSPATIALELEMENT" | b"IFCSPATIALZONE"
    ) || t.starts_with(b"IFCFACILITY")
        || t.starts_with(b"IFCBRIDGE")
        || t.starts_with(b"IFCROAD")
        || t.starts_with(b"IFCRAILWAY")
        || t.starts_with(b"IFCMARINEFACILITY")
}

fn has_global_id(raw: &[u8]) -> bool {
    raw.len() > 25 && raw[1] == b'\'' && raw[24] == b'\''
}

fn fmt_value(v: &V, depth: usize) -> Option<String> {
    if depth > 4 {
        return None;
    }
    match v {
        V::Typed(_, inner) => fmt_value(inner, depth + 1),
        V::Str(_) => v.text(),
        V::Enum(e) => Some(match *e {
            b"T" => "true".into(),
            b"F" => "false".into(),
            b"U" => "unknown".into(),
            other => String::from_utf8_lossy(other).into_owned(),
        }),
        V::Int(i) => Some(i.to_string()),
        V::Real(r) => Some(format!("{r}")),
        V::List(l) => {
            let parts: Vec<String> = l.iter().filter_map(|x| fmt_value(x, depth + 1)).take(32).collect();
            (!parts.is_empty()).then(|| parts.join(", "))
        }
        _ => None,
    }
}

fn clip(mut s: String) -> String {
    if s.len() > MAX_META_VALUE {
        let mut e = MAX_META_VALUE;
        while !s.is_char_boundary(e) {
            e -= 1;
        }
        s.truncate(e);
        s.push_str("...");
    }
    s
}

struct Build<'c, 'm, 'a> {
    ctx: &'c mut Ctx<'m, 'a>,
    styles: Styles,
    scene: RawScene,
    shared: HashMap<(u32, usize), Vec<usize>>,
    type_of: HashMap<u32, u32>,
    props_of: HashMap<u32, Vec<u32>>,
    meta_total: usize,
    meta_capped: bool,
    spaces: usize,
    no_body: usize,
}

impl<'c, 'm, 'a> Build<'c, 'm, 'a> {
    fn m(&self) -> &'m Model<'a> {
        self.ctx.m
    }

    fn body(&self, shape: u32) -> Option<u32> {
        let m = self.m();
        let a = m.args(shape);
        let mut fallback = None;
        for r in at(&a, 2).list() {
            let Some(k) = r.id().and_then(|id| m.find(id)) else { continue };
            if m.type_name(k) != b"IFCSHAPEREPRESENTATION" {
                continue;
            }
            let ra = m.args(k);
            let id = at(&ra, 1).text().unwrap_or_default();
            let ty = at(&ra, 2).text().unwrap_or_default();
            if id.eq_ignore_ascii_case("Body") {
                return Some(k);
            }
            let skip_id = ["Axis", "FootPrint", "Box", "Annotation", "Profile", "Clearance", "Reference", "CoG", "Lighting", "Survey", "Plan"]
                .iter()
                .any(|s| id.eq_ignore_ascii_case(s));
            let skip_ty = ["Curve", "Curve2D", "Curve3D", "Point", "PointCloud", "Annotation2D", "BoundingBox", "GeometricCurveSet", "GeometricSet"]
                .iter()
                .any(|s| ty.eq_ignore_ascii_case(s));
            if fallback.is_none() && !skip_id && !skip_ty {
                fallback = Some(k);
            }
        }
        fallback
    }

    fn element_mat(&mut self, k: u32, cache: &mut Option<usize>) -> usize {
        if let Some(c) = *cache {
            return c;
        }
        let m = self.m();
        let ty = self.type_of.get(&k).copied();
        let c = self.styles.of_element(m, k, ty, m.type_name(k));
        *cache = Some(c);
        c
    }

    fn push_mesh(&mut self, name: &str, mat: usize, t: &Tris, offset: P3) -> Option<usize> {
        if t.idx.is_empty() {
            return None;
        }
        let positions: Vec<Vec3> = t
            .pos
            .iter()
            .map(|p| Vec3::new((p[0] - offset[0]) as f32, (p[1] - offset[1]) as f32, (p[2] - offset[2]) as f32))
            .collect();
        if positions.iter().any(|p| !p.is_finite()) {
            self.ctx.note("shapes with coordinates beyond the single-precision range were skipped");
            return None;
        }
        let normals: Vec<Vec3> = if t.nrm.len() == t.pos.len() { t.nrm.iter().map(|n| Vec3::new(n[0], n[1], n[2])).collect() } else { Vec::new() };
        self.scene.meshes.push(RawMesh {
            name: name.to_string(),
            positions,
            normals,
            indices: t.idx.clone(),
            material: Some(mat),
            ..RawMesh::default()
        });
        Some(self.scene.meshes.len() - 1)
    }

    fn shared_meshes(&mut self, rep: u32, default: usize, name: &str) -> Vec<usize> {
        if let Some(v) = self.shared.get(&(rep, default)) {
            return v.clone();
        }
        let mut by_mat: Vec<(usize, Tris)> = Vec::new();
        for it in self.ctx.rep_items(rep) {
            let mat = self.styles.of_item(it).unwrap_or(default);
            let slot = match by_mat.iter().position(|(m, _)| *m == mat) {
                Some(i) => i,
                None => {
                    by_mat.push((mat, Tris::default()));
                    by_mat.len() - 1
                }
            };
            self.ctx.item(it, &mut by_mat[slot].1, 1);
        }
        let mut out = Vec::new();
        for (mat, t) in &by_mat {
            if let Some(mi) = self.push_mesh(name, *mat, t, [0.0; 3]) {
                out.push(mi);
            }
        }
        self.shared.insert((rep, default), out.clone());
        out
    }

    /// Meshes of a product with the local map of each (relative to the product's placement).
    fn geometry(&mut self, k: u32, shape: u32, name: &str) -> Vec<(usize, Aff)> {
        let Some(rep) = self.body(shape) else {
            self.no_body += 1;
            return Vec::new();
        };
        let mut cache = None;
        let mut plain: Vec<(usize, Tris)> = Vec::new();
        let mut pieces: Vec<(usize, Aff)> = Vec::new();
        for it in self.ctx.rep_items(rep) {
            if self.ctx.triangles > MAX_TRIANGLES {
                break;
            }
            let m = self.m();
            if m.type_name(it) == b"IFCMAPPEDITEM" {
                let a = m.args(it);
                if let Some((inner, xf)) = self.ctx.mapping(&a) {
                    let default = match self.styles.of_item(it) {
                        Some(s) => s,
                        None => self.element_mat(k, &mut cache),
                    };
                    if xf.is_orthogonal() {
                        for mi in self.shared_meshes(inner, default, name) {
                            let tris = self.scene.meshes[mi].triangle_count();
                            self.ctx.triangles = self.ctx.triangles.saturating_add(tris);
                            pieces.push((mi, xf));
                        }
                        continue;
                    }
                }
            }
            let mat = match self.styles.of_item(it) {
                Some(s) => s,
                None => self.element_mat(k, &mut cache),
            };
            let slot = match plain.iter().position(|(m, _)| *m == mat) {
                Some(i) => i,
                None => {
                    plain.push((mat, Tris::default()));
                    plain.len() - 1
                }
            };
            self.ctx.item(it, &mut plain[slot].1, 0);
        }
        let (mut lo, mut hi) = ([f64::INFINITY; 3], [f64::NEG_INFINITY; 3]);
        for (_, t) in &plain {
            for p in &t.pos {
                for i in 0..3 {
                    lo[i] = lo[i].min(p[i]);
                    hi[i] = hi[i].max(p[i]);
                }
            }
        }
        let mut c = [0.0; 3];
        if lo[0] <= hi[0] {
            let mid = [(lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5, (lo[2] + hi[2]) * 0.5];
            if len(mid) * self.ctx.metre > RECENTRE_METRES {
                c = mid;
            }
        }
        for (mat, t) in &plain {
            if let Some(mi) = self.push_mesh(name, *mat, t, c) {
                pieces.push((mi, Aff::translate(c)));
            }
        }
        pieces
    }

    fn meta(&mut self, k: u32) -> Meta {
        let m = self.m();
        let a = m.args(k);
        let t = m.type_name(k);
        let mut out: Meta = vec![("ifc.class".into(), display(t))];
        if let Some(g) = at(&a, 0).text() {
            out.push(("ifc.global_id".into(), g));
        }
        let mut put = |key: &str, v: Option<String>| {
            if let Some(v) = v.filter(|v| !v.trim().is_empty()) {
                out.push((key.to_string(), clip(v)));
            }
        };
        put("ifc.name", at(&a, 2).text());
        put("ifc.description", at(&a, 3).text());
        if t != b"IFCPROJECT" {
            put("ifc.object_type", at(&a, 4).text());
            if spatial(t) {
                put("ifc.long_name", at(&a, 7).text());
            } else {
                put("ifc.tag", at(&a, 7).text());
            }
        } else {
            put("ifc.long_name", at(&a, 5).text());
            put("ifc.phase", at(&a, 6).text());
        }
        if t == b"IFCBUILDINGSTOREY" {
            put("ifc.elevation", at(&a, 9).num().map(|v| format!("{v}")));
        }
        let ty = self.type_of.get(&k).copied();
        if let Some(tk) = ty {
            let ta = m.args(tk);
            put("ifc.type", at(&ta, 2).text());
            put("ifc.type_class", Some(display(m.type_name(tk))));
        }
        if self.meta_capped {
            return out;
        }
        let mut defs: Vec<u32> = self.props_of.get(&k).cloned().unwrap_or_default();
        if let Some(tk) = ty {
            let ta = m.args(tk);
            defs.extend(at(&ta, 5).list().iter().filter_map(|v| v.id().and_then(|id| m.find(id))));
        }
        let mut seen: HashSet<String> = out.iter().map(|(k, _)| k.clone()).collect();
        'defs: for d in defs {
            let da = m.args(d);
            let (pset, list) = match m.type_name(d) {
                b"IFCPROPERTYSET" => (at(&da, 2).text().unwrap_or_default(), at(&da, 4)),
                b"IFCELEMENTQUANTITY" => (at(&da, 2).text().unwrap_or_default(), at(&da, 5)),
                _ => continue,
            };
            for p in list.list() {
                if out.len() >= MAX_META_PER_NODE {
                    break 'defs;
                }
                let Some((pk, pa)) = m.args_of(p) else { continue };
                let name = at(&pa, 0).text().unwrap_or_default();
                let value = match m.type_name(pk) {
                    b"IFCPROPERTYSINGLEVALUE" | b"IFCPROPERTYENUMERATEDVALUE" | b"IFCPROPERTYLISTVALUE" => fmt_value(at(&pa, 2), 0),
                    b"IFCPROPERTYBOUNDEDVALUE" => match (fmt_value(at(&pa, 3), 0), fmt_value(at(&pa, 2), 0)) {
                        (Some(lo), Some(hi)) => Some(format!("{lo} .. {hi}")),
                        (a, b) => a.or(b),
                    },
                    t if t.starts_with(b"IFCQUANTITY") => fmt_value(at(&pa, 3), 0),
                    _ => None,
                };
                let Some(value) = value else { continue };
                let key = format!("pset.{pset}.{name}");
                if !seen.insert(key.clone()) {
                    continue;
                }
                let value = clip(value);
                self.meta_total += key.len() + value.len();
                out.push((key, value));
                if self.meta_total > MAX_META_TOTAL {
                    self.meta_capped = true;
                    break 'defs;
                }
            }
        }
        out
    }
}

fn relate(m: &Model, children: &mut HashMap<u32, Vec<u32>>, parent: &mut HashMap<u32, u32>, owner: &V, owned: &V) {
    let Some(o) = owner.id().and_then(|id| m.find(id)) else { return };
    let list: Vec<&V> = match owned {
        V::List(l) => l.iter().collect(),
        v => vec![v],
    };
    for c in list {
        let Some(ck) = c.id().and_then(|id| m.find(id)) else { continue };
        if ck == o || parent.contains_key(&ck) {
            continue;
        }
        parent.insert(ck, o);
        children.entry(o).or_default().push(ck);
    }
}

pub(crate) fn build(ctx: &mut Ctx, name: &str, watch: &Watch) -> Result<Built> {
    let m = ctx.m;
    let mut children: HashMap<u32, Vec<u32>> = HashMap::new();
    let mut parent: HashMap<u32, u32> = HashMap::new();
    for &k in m.all("IFCRELAGGREGATES").iter().chain(m.all("IFCRELNESTS")) {
        let a = m.args(k);
        relate(m, &mut children, &mut parent, at(&a, 4), at(&a, 5));
    }
    for &k in m.all("IFCRELCONTAINEDINSPATIALSTRUCTURE") {
        let a = m.args(k);
        relate(m, &mut children, &mut parent, at(&a, 5), at(&a, 4));
    }
    let mut type_of = HashMap::new();
    for &k in m.all("IFCRELDEFINESBYTYPE") {
        let a = m.args(k);
        let Some(t) = at(&a, 5).id().and_then(|id| m.find(id)) else { continue };
        for o in at(&a, 4).list() {
            if let Some(ok) = o.id().and_then(|id| m.find(id)) {
                type_of.entry(ok).or_insert(t);
            }
        }
    }
    let mut props_of: HashMap<u32, Vec<u32>> = HashMap::new();
    for &k in m.all("IFCRELDEFINESBYPROPERTIES") {
        let a = m.args(k);
        let defs: Vec<u32> = match at(&a, 5) {
            V::List(l) => l.iter().filter_map(|v| v.id().and_then(|id| m.find(id))).collect(),
            v => v.id().and_then(|id| m.find(id)).into_iter().collect(),
        };
        let objs: Vec<&V> = match at(&a, 4) {
            V::List(l) => l.iter().collect(),
            v => vec![v],
        };
        for o in objs {
            if let Some(ok) = o.id().and_then(|id| m.find(id)) {
                props_of.entry(ok).or_default().extend(defs.iter().copied());
            }
        }
    }
    let openings = m.all("IFCRELVOIDSELEMENT").len();

    let mut shape_of: HashMap<u32, u32> = HashMap::new();
    let mut products: Vec<u32> = Vec::new();
    for k in 0..m.len() as u32 {
        if k & 0xFFFF == 0 {
            watch.step(Stage::Reading, 0.6 + 0.05 * k as f32 / m.len().max(1) as f32)?;
        }
        if !has_global_id(m.raw(k)) || m.is(k, b"IFCPROJECT") {
            continue;
        }
        let Some(r) = m.arg_raw(k, 6) else { continue };
        if r.first() != Some(&b'#') {
            continue;
        }
        let Some(s) = std::str::from_utf8(&r[1..]).ok().and_then(|s| s.trim().parse::<u64>().ok()).and_then(|id| m.find(id)) else { continue };
        if m.type_name(s) == b"IFCPRODUCTDEFINITIONSHAPE" {
            shape_of.insert(k, s);
            products.push(k);
        }
    }

    let projects: Vec<u32> = m.all("IFCPROJECT").to_vec();
    let mut roots: Vec<u32> = projects.clone();
    let mut visited: HashSet<u32> = HashSet::new();
    let mut order: Vec<Obj> = Vec::new();
    let mut stack: Vec<(u32, Option<usize>)> = roots.iter().rev().map(|&r| (r, None)).collect();
    let walk = |stack: &mut Vec<(u32, Option<usize>)>, order: &mut Vec<Obj>, visited: &mut HashSet<u32>, ctx: &mut Ctx| {
        while let Some((k, p)) = stack.pop() {
            if !visited.insert(k) || order.len() >= MAX_NODES {
                continue;
            }
            let a = ctx.m.args(k);
            let placed = !ctx.m.is(k, b"IFCPROJECT") && ctx.kind(at(&a, 5)).is_some_and(|(_, t)| t.ends_with(b"PLACEMENT"));
            let world = if placed {
                ctx.object_placement(at(&a, 5))
            } else {
                p.map(|i: usize| order[i].world).unwrap_or(Aff::ID)
            };
            let idx = order.len();
            order.push(Obj { k, parent: p, world });
            if let Some(cs) = children.get(&k) {
                for &c in cs.iter().rev() {
                    stack.push((c, Some(idx)));
                }
            }
        }
    };
    walk(&mut stack, &mut order, &mut visited, ctx);
    let loose: Vec<u32> = products.iter().copied().filter(|k| !visited.contains(k)).collect();
    let attach = if projects.len() == 1 { order.iter().position(|o| o.k == projects[0]) } else { None };
    for &k in &loose {
        if visited.contains(&k) {
            continue;
        }
        let mut top = k;
        let mut guard = 0;
        while let Some(&p) = parent.get(&top) {
            if visited.contains(&p) || guard > 64 {
                break;
            }
            top = p;
            guard += 1;
        }
        if visited.contains(&top) {
            continue;
        }
        roots.push(top);
        stack.push((top, attach));
        walk(&mut stack, &mut order, &mut visited, ctx);
    }

    let mut b = Build {
        ctx,
        styles: Styles::build(m),
        scene: RawScene::named(name),
        shared: HashMap::new(),
        type_of,
        props_of,
        meta_total: 0,
        meta_capped: false,
        spaces: 0,
        no_body: 0,
    };
    let n = order.len();
    let mut pieces: Vec<Vec<(usize, Aff)>> = vec![Vec::new(); n];
    let mut names: Vec<String> = Vec::with_capacity(n);
    for (i, o) in order.iter().enumerate() {
        if i & 0x3F == 0 {
            watch.step(Stage::Reading, 0.65 + 0.35 * i as f32 / n.max(1) as f32)?;
        }
        let a = m.args(o.k);
        let t = m.type_name(o.k);
        let label = at(&a, 2).text().filter(|s| !s.trim().is_empty());
        let nm = match label {
            Some(l) => l,
            None if spatial(t) => display(t),
            None => format!("{} {}", display(t), at(&a, 0).text().unwrap_or_default()),
        };
        names.push(nm);
        let Some(&shape) = shape_of.get(&o.k) else { continue };
        if is_void(t) {
            continue;
        }
        if t == b"IFCSPACE" {
            b.spaces += 1;
            continue;
        }
        if b.ctx.triangles > MAX_TRIANGLES {
            continue;
        }
        let nm = names[i].clone();
        pieces[i] = b.geometry(o.k, shape, &nm);
    }

    let mut keep = vec![false; n];
    for i in (0..n).rev() {
        if !pieces[i].is_empty() {
            keep[i] = true;
        }
        if keep[i] {
            if let Some(p) = order[i].parent {
                keep[p] = true;
            }
        }
    }
    let mut origins: [Vec<f64>; 3] = [Vec::new(), Vec::new(), Vec::new()];
    for (i, o) in order.iter().enumerate() {
        if !pieces[i].is_empty() {
            let w = o.world.then(&pieces[i][0].1).origin();
            if w.iter().all(|v| v.is_finite() && v.abs() < 1e15) {
                for j in 0..3 {
                    origins[j].push(w[j]);
                }
            }
        }
    }
    let mut shift = [0.0; 3];
    if !origins[0].is_empty() {
        let mid = |v: &mut Vec<f64>| {
            v.sort_by(f64::total_cmp);
            v[v.len() / 2]
        };
        let c = [mid(&mut origins[0]), mid(&mut origins[1]), mid(&mut origins[2])];
        if len(c) * b.ctx.metre > FAR_METRES {
            shift = [c[0].round(), c[1].round(), c[2].round()];
            b.scene.warnings.push(format!(
                "the model lies {:.1} km from its origin; it was moved near the origin to keep precision",
                len(c) * b.ctx.metre / 1000.0
            ));
        }
    }

    let mut node_of: Vec<Option<usize>> = vec![None; n];
    let mut meta: Vec<Meta> = Vec::new();
    for i in 0..n {
        if !keep[i] {
            continue;
        }
        let o = &order[i];
        let parent_node = o.parent.and_then(|p| node_of[p]);
        let parent_world = match o.parent {
            Some(p) if parent_node.is_some() => order[p].world,
            _ => Aff::translate(shift),
        };
        let base = parent_world.inverse().unwrap_or(Aff::ID).then(&o.world);
        let ps = &pieces[i];
        let same = ps.windows(2).all(|w| w[0].1 == w[1].1);
        let mut node = RawNode::new(names[i].clone(), parent_node, Vec::new());
        let own = if same && !ps.is_empty() { base.then(&ps[0].1) } else { base };
        node.transform = own.to_mat4();
        if node.transform.m.iter().flatten().any(|v| !v.is_finite()) {
            b.ctx.note("objects placed beyond the single-precision range were left out");
            continue;
        }
        if same && !ps.is_empty() {
            node.meshes = ps.iter().map(|p| p.0).collect();
        }
        let id = b.scene.nodes.len();
        b.scene.nodes.push(node);
        meta.push(b.meta(o.k));
        node_of[i] = Some(id);
        if !same {
            for (mi, xf) in ps {
                let mut child = RawNode::new(b.scene.meshes[*mi].name.clone(), Some(id), vec![*mi]);
                child.transform = xf.to_mat4();
                if child.transform.m.iter().flatten().any(|v| !v.is_finite()) {
                    continue;
                }
                b.scene.nodes.push(child);
                meta.push(Vec::new());
            }
        }
    }
    if b.scene.nodes.len() >= MAX_NODES || order.len() >= MAX_NODES {
        b.scene.warnings.push("the model has more than two million objects; the rest was skipped".into());
    }
    if openings > 0 {
        b.scene.warnings.push(format!("{openings} openings were not cut; walls and slabs keep their full shape"));
    }
    if b.spaces > 0 {
        b.scene.warnings.push(format!("{} spaces were kept as groups without their volumes", b.spaces));
    }
    if b.no_body > 0 {
        b.scene.warnings.push(format!("{} objects have no body representation and were left out", b.no_body));
    }
    if b.meta_capped {
        b.scene.warnings.push("property sets passed 16 MB of metadata; later objects keep only their class, id and name".into());
    }
    let mats = std::mem::take(&mut b.styles.mats);
    let mut scene = b.scene;
    scene.materials = mats;
    Ok(Built { scene, meta })
}
