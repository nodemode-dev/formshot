use crate::raw::RawMesh;
use bevy_mikktspace::{generate_tangents, Geometry, TangentSpace};
use fsh_core::{Vec3, Vec4};
use std::collections::HashMap;

struct Corners<'a> {
    m: &'a RawMesh,
    out: Vec<Option<[f32; 4]>>,
}

impl Corners<'_> {
    fn v(&self, face: usize, vert: usize) -> usize {
        self.m.indices[face * 3 + vert] as usize
    }
}

impl Geometry for Corners<'_> {
    fn num_faces(&self) -> usize {
        self.m.indices.len() / 3
    }

    fn num_vertices_of_face(&self, _face: usize) -> usize {
        3
    }

    fn position(&self, face: usize, vert: usize) -> [f32; 3] {
        let p = self.m.positions[self.v(face, vert)];
        [p.x, p.y, p.z]
    }

    fn normal(&self, face: usize, vert: usize) -> [f32; 3] {
        let n = self.m.normals[self.v(face, vert)];
        [n.x, n.y, n.z]
    }

    fn tex_coord(&self, face: usize, vert: usize) -> [f32; 2] {
        let t = self.m.uvs[0][self.v(face, vert)];
        [t.x, 1.0 - t.y]
    }

    fn set_tangent(&mut self, t: Option<TangentSpace>, face: usize, vert: usize) {
        self.out[face * 3 + vert] = t.map(|t| t.tangent_encoded()).filter(|t| t.iter().all(|v| v.is_finite()));
    }
}

fn any_perpendicular(n: Vec3) -> Vec4 {
    let h = if n.x.abs() < 0.9 { Vec3::X } else { Vec3::Y };
    let t = (h - n * n.dot(h)).normalize_or(Vec3::X);
    Vec4::new(t.x, t.y, t.z, 1.0)
}

/// MikkTSpace tangents from the first UV set, taken with v pointing up as glTF's own tangents are; vertices whose corners disagree are split, so the mesh's vertex
/// order changes. Needs normals and at least one UV set. Returns the tangents, one per (new) vertex.
pub(crate) fn mikktspace(m: &mut RawMesh) -> Vec<Vec4> {
    if m.uvs.is_empty() || m.normals.len() != m.positions.len() || m.indices.is_empty() {
        return Vec::new();
    }
    let mut g = Corners { m: &*m, out: vec![None; m.indices.len()] };
    let ok = generate_tangents(&mut g).is_ok();
    let corners = g.out;
    let mut order: Vec<u32> = Vec::new();
    let mut tangents: Vec<Vec4> = Vec::new();
    let mut map: HashMap<(u32, [u32; 4]), u32> = HashMap::new();
    let mut idx = Vec::with_capacity(m.indices.len());
    for (k, &v) in m.indices.iter().enumerate() {
        let t = match corners[k] {
            Some(t) if ok => Vec4::new(t[0], t[1], t[2], if t[3] < 0.0 { -1.0 } else { 1.0 }),
            _ => any_perpendicular(m.normals[v as usize]),
        };
        let key = (v, [t.x.to_bits(), t.y.to_bits(), t.z.to_bits(), t.w.to_bits()]);
        let next = order.len() as u32;
        let id = *map.entry(key).or_insert_with(|| {
            order.push(v);
            tangents.push(t);
            next
        });
        idx.push(id);
    }
    m.indices = idx;
    crate::clean::remap(m, &order);
    tangents
}
