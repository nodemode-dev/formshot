//! USD Mesh prims to raw meshes: polygons triangulated, primvars of every interpolation (vertices split where they
//! differ per face or corner), several UV sets, displayColor as vertex colours and GeomSubsets as per-face materials.

use super::{note, Reader, View};
use crate::error::Result;
use crate::triangulate::triangulate;
use crate::usd::{PropertyKind, Value};
use crate::watch::Stage as Step;
use crate::RawMesh;
use fsh_core::{Vec2, Vec3, Vec4};
use std::collections::{HashMap, HashSet};

#[derive(Clone, Copy, PartialEq, Eq)]
enum Interp {
    Constant,
    Uniform,
    Vertex,
    FaceVarying,
}

struct Pv<T> {
    values: Vec<T>,
    indices: Option<Vec<i32>>,
    interp: Interp,
}

struct Counts {
    faces: usize,
    corners: usize,
    points: usize,
}

impl<T: Copy> Pv<T> {
    fn raw(&self, face: usize, corner: usize, point: usize) -> usize {
        match self.interp {
            Interp::Constant => 0,
            Interp::Uniform => face,
            Interp::Vertex => point,
            Interp::FaceVarying => corner,
        }
    }

    fn index(&self, face: usize, corner: usize, point: usize) -> u32 {
        let r = self.raw(face, corner, point);
        match &self.indices {
            Some(ix) => ix.get(r).copied().unwrap_or(0).max(0) as u32,
            None => r as u32,
        }
    }

    fn get(&self, face: usize, corner: usize, point: usize) -> T {
        let i = self.index(face, corner, point) as usize;
        self.values[i.min(self.values.len() - 1)]
    }

    fn fits(&self, c: &Counts) -> bool {
        let need = match self.interp {
            Interp::Constant => 1,
            Interp::Uniform => c.faces,
            Interp::Vertex => c.points,
            Interp::FaceVarying => c.corners,
        };
        if self.values.is_empty() {
            return false;
        }
        match &self.indices {
            Some(ix) => ix.len() >= need && ix.iter().all(|&i| i >= 0 && (i as usize) < self.values.len()),
            None => self.values.len() >= need,
        }
    }

    fn varies(&self) -> bool {
        matches!(self.interp, Interp::Uniform | Interp::FaceVarying)
    }
}

fn f3(v: &Value) -> Option<Vec<[f32; 3]>> {
    match v {
        Value::Float3Array(a) => Some(a.clone()),
        Value::Float3(a) => Some(vec![*a]),
        Value::Double3(a) => Some(vec![a.map(|x| x as f32)]),
        Value::DoubleArray(a) if a.len() % 3 == 0 => Some(a.chunks_exact(3).map(|c| [c[0] as f32, c[1] as f32, c[2] as f32]).collect()),
        _ => None,
    }
}

fn f2(v: &Value) -> Option<Vec<[f32; 2]>> {
    match v {
        Value::Float2Array(a) => Some(a.clone()),
        Value::DoubleArray(a) if a.len() % 2 == 0 => Some(a.chunks_exact(2).map(|c| [c[0] as f32, c[1] as f32]).collect()),
        _ => None,
    }
}

fn is_uv_type(p: &crate::usd::Property) -> bool {
    match &p.kind {
        PropertyKind::Attribute { type_name, .. } => {
            ["texCoord2f[]", "texCoord2d[]", "texCoord2h[]", "float2[]", "double2[]", "half2[]"].contains(&type_name.as_str())
        }
        PropertyKind::Relationship { .. } => false,
    }
}

fn f1(v: &Value) -> Option<Vec<f32>> {
    match v {
        Value::FloatArray(a) => Some(a.clone()),
        Value::DoubleArray(a) => Some(a.iter().map(|&x| x as f32).collect()),
        Value::Float(f) | Value::Half(f) => Some(vec![*f]),
        _ => None,
    }
}

fn ints(v: Option<&Value>) -> Vec<i32> {
    match v {
        Some(Value::IntArray(a)) => a.clone(),
        _ => Vec::new(),
    }
}

impl<'a> Reader<'a, '_> {
    fn primvar<T: Copy>(
        &mut self,
        view: &View<'a>,
        name: &str,
        fallback: Interp,
        counts: &Counts,
        read: fn(&Value) -> Option<Vec<T>>,
    ) -> Option<Pv<T>> {
        let values = read(view.value(name)?)?;
        let mut authored = None;
        for p in view.layers.iter().filter_map(|l| l.property(name)) {
            if let Some((_, Value::Token(t) | Value::String(t))) = p.metadata.iter().find(|(k, _)| k == "interpolation") {
                authored = Some(t.clone());
                break;
            }
            if let Some((_, v)) = p.metadata.iter().find(|(k, _)| k == "elementSize") {
                if !matches!(v, Value::Int(1)) {
                    note(&mut self.notes, format!("{name} has an elementSize and was ignored"));
                    return None;
                }
            }
        }
        let indices = match view.value(&format!("{name}:indices")) {
            Some(Value::IntArray(a)) => Some(a.clone()),
            _ => None,
        };
        let interp = match authored.as_deref() {
            Some("constant") => Interp::Constant,
            Some("uniform") => Interp::Uniform,
            Some("vertex") | Some("varying") => Interp::Vertex,
            Some("faceVarying") => Interp::FaceVarying,
            _ => {
                let n = indices.as_ref().map(Vec::len).unwrap_or(values.len());
                if n == counts.points && n > 1 {
                    Interp::Vertex
                } else if n == counts.corners && n > 1 {
                    Interp::FaceVarying
                } else if n == counts.faces && n > 1 {
                    Interp::Uniform
                } else {
                    fallback
                }
            }
        };
        let pv = Pv { values, indices, interp };
        if !pv.fits(counts) {
            note(&mut self.notes, format!("{name} on {} has too few values for its interpolation and was ignored", view.name));
            return None;
        }
        Some(pv)
    }

    /// Reads a Mesh prim into raw meshes (one per material its subsets bind), sharing the result between instances.
    pub(super) fn mesh(&mut self, view: &View<'a>, binding: Option<&str>) -> Result<Vec<usize>> {
        let key = (view.key(), binding.map(str::to_string));
        if let Some(m) = self.meshes.get(&key) {
            return Ok(m.clone());
        }
        self.mesh_done += 1;
        self.watch.step(Step::Reading, self.mesh_done as f32 / self.mesh_total.max(1) as f32)?;
        let points = view.value("points").and_then(f3).unwrap_or_default();
        let fv_counts = ints(view.value("faceVertexCounts"));
        let fv_indices = ints(view.value("faceVertexIndices"));
        if points.is_empty() || fv_counts.is_empty() {
            self.meshes.insert(key, Vec::new());
            return Ok(Vec::new());
        }
        let counts = Counts { faces: fv_counts.len(), corners: fv_indices.len(), points: points.len() };
        let base = binding.and_then(|b| self.material(b));
        let mut groups = vec![base];
        let mut face_group = Vec::new();
        for sub in self.layer.children(view, &mut self.notes) {
            if sub.type_name() != "GeomSubset" || !sub.defined() {
                continue;
            }
            if sub.token("elementType").is_some_and(|t| t != "face") {
                continue;
            }
            let Some(path) = self.binding(&sub) else { continue };
            let mat = self.material(&path);
            if face_group.is_empty() {
                face_group = vec![0u32; counts.faces];
            }
            groups.push(mat);
            let g = (groups.len() - 1) as u32;
            for f in ints(sub.value("indices")) {
                if let Some(slot) = usize::try_from(f).ok().and_then(|f| face_group.get_mut(f)) {
                    *slot = g;
                }
            }
        }
        let normals = match self.primvar(view, "primvars:normals", Interp::Constant, &counts, f3) {
            Some(n) => Some(n),
            None => self.primvar(view, "normals", Interp::Vertex, &counts, f3),
        }
        .filter(|n| n.interp != Interp::Constant);
        let mut uv_names = Vec::new();
        for l in &view.layers {
            for p in &l.properties {
                let Some(n) = p.name.strip_prefix("primvars:") else { continue };
                if n.ends_with(":indices") || uv_names.iter().any(|u: &String| u == n) || !is_uv_type(p) {
                    continue;
                }
                if view.value(&p.name).and_then(f2).is_some() {
                    uv_names.push(n.to_string());
                }
            }
        }
        let mut uvs = Vec::new();
        for n in uv_names {
            let set = self.uv_set(&n) as usize;
            if let Some(pv) = self.primvar(view, &format!("primvars:{n}"), Interp::Constant, &counts, f2) {
                uvs.push((set, pv));
            }
        }
        let colour = self.primvar(view, "primvars:displayColor", Interp::Constant, &counts, f3);
        let opacity = self.primvar(view, "primvars:displayOpacity", Interp::Constant, &counts, f1);
        let constant_colour = colour.as_ref().filter(|c| c.interp == Interp::Constant).map(|c| {
            let rgb = c.get(0, 0, 0);
            let a = opacity.as_ref().map(|o| o.get(0, 0, 0)).unwrap_or(1.0);
            [rgb[0], rgb[1], rgb[2], a]
        });
        let colour = colour.filter(|c| c.interp != Interp::Constant);
        let opacity = opacity.filter(|_| colour.is_some());
        let left = view.token("orientation") == Some("leftHanded");
        let holes: HashSet<usize> = ints(view.value("holeIndices")).into_iter().filter_map(|h| usize::try_from(h).ok()).collect();

        let split = normals.as_ref().is_some_and(Pv::varies)
            || uvs.iter().any(|(_, p)| p.varies())
            || colour.as_ref().is_some_and(Pv::varies)
            || opacity.as_ref().is_some_and(Pv::varies);
        let uv_slots = uvs.iter().map(|(s, _)| s + 1).max().unwrap_or(0);
        let mut out = RawMesh { name: view.name.clone(), ..RawMesh::default() };
        out.uvs = vec![Vec::new(); uv_slots];
        let push_vertex = |out: &mut RawMesh, f: usize, c: usize, p: usize| {
            let q = points[p];
            out.positions.push(Vec3::new(q[0], q[1], q[2]));
            if let Some(n) = &normals {
                let v = n.get(f, c, p);
                out.normals.push(Vec3::new(v[0], v[1], v[2]));
            }
            for (set, pv) in &uvs {
                let v = pv.get(f, c, p);
                out.uvs[*set].push(Vec2::new(v[0], v[1]));
            }
            if let Some(col) = &colour {
                let v = col.get(f, c, p);
                let a = opacity.as_ref().map(|o| o.get(f, c, p)).unwrap_or(1.0);
                out.colours.push(Vec4::new(v[0], v[1], v[2], a));
            }
        };
        if !split {
            for p in 0..points.len() {
                push_vertex(&mut out, 0, 0, p);
            }
        }
        let mut keys: HashMap<Vec<u32>, u32> = HashMap::new();
        let mut tris: Vec<Vec<u32>> = vec![Vec::new(); groups.len()];
        let mut offset = 0usize;
        let mut bad = false;
        for (f, &count) in fv_counts.iter().enumerate() {
            self.watch.poll(f)?;
            let Ok(n) = usize::try_from(count) else {
                bad = true;
                break;
            };
            if offset + n > fv_indices.len() {
                bad = true;
                break;
            }
            let start = offset;
            offset += n;
            if n < 3 || holes.contains(&f) {
                continue;
            }
            let pts: Vec<usize> = fv_indices[start..start + n].iter().filter_map(|&i| usize::try_from(i).ok()).collect();
            if pts.len() != n || pts.iter().any(|&p| p >= points.len()) {
                bad = true;
                continue;
            }
            let mut verts = Vec::with_capacity(n);
            for (k, &p) in pts.iter().enumerate() {
                if !split {
                    verts.push(p as u32);
                    continue;
                }
                let c = start + k;
                let mut key = vec![p as u32];
                if let Some(nv) = &normals {
                    key.push(nv.index(f, c, p));
                }
                for (_, pv) in &uvs {
                    key.push(pv.index(f, c, p));
                }
                if let Some(col) = &colour {
                    key.push(col.index(f, c, p));
                }
                if let Some(o) = &opacity {
                    key.push(o.index(f, c, p));
                }
                let next = out.positions.len() as u32;
                let v = *keys.entry(key).or_insert(next);
                if v == next {
                    push_vertex(&mut out, f, c, p);
                }
                verts.push(v);
            }
            let g = face_group.get(f).copied().unwrap_or(0) as usize;
            let list = &mut tris[g.min(groups.len() - 1)];
            let corner_tris = if n == 3 {
                vec![[0, 1, 2]]
            } else {
                let poly: Vec<Vec3> = pts.iter().map(|&p| Vec3::new(points[p][0], points[p][1], points[p][2])).collect();
                triangulate(&poly)
            };
            for t in corner_tris {
                if left {
                    list.extend([verts[t[0]], verts[t[2]], verts[t[1]]]);
                } else {
                    list.extend([verts[t[0]], verts[t[1]], verts[t[2]]]);
                }
            }
        }
        if bad {
            note(&mut self.notes, format!("{}: faces with indices out of range were skipped", view.name));
        }
        let mut made = Vec::new();
        let used: Vec<usize> = (0..groups.len()).filter(|&g| !tris[g].is_empty()).collect();
        for &g in &used {
            let mut m = if used.len() == 1 {
                let mut m = std::mem::take(&mut out);
                m.indices = std::mem::take(&mut tris[g]);
                m
            } else {
                compact(&out, &tris[g], g)
            };
            m.material = groups[g].or_else(|| constant_colour.map(|c| self.colour_material(c)));
            self.scene.meshes.push(m);
            made.push(self.scene.meshes.len() - 1);
        }
        self.meshes.insert(key, made.clone());
        Ok(made)
    }
}

fn compact(src: &RawMesh, tris: &[u32], group: usize) -> RawMesh {
    let mut map = vec![u32::MAX; src.positions.len()];
    let mut m = RawMesh { name: format!("{} {group}", src.name), uvs: vec![Vec::new(); src.uvs.len()], ..RawMesh::default() };
    for &v in tris {
        let v = v as usize;
        if map[v] == u32::MAX {
            map[v] = m.positions.len() as u32;
            m.positions.push(src.positions[v]);
            if let Some(n) = src.normals.get(v) {
                m.normals.push(*n);
            }
            for (k, set) in src.uvs.iter().enumerate() {
                if let Some(t) = set.get(v) {
                    m.uvs[k].push(*t);
                }
            }
            if let Some(c) = src.colours.get(v) {
                m.colours.push(*c);
            }
        }
        m.indices.push(map[v]);
    }
    m
}
