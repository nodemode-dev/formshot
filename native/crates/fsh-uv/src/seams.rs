use crate::layout::MeshView;
use crate::topo::{next, Topology};
use crate::{cross3, dot3, len3, sub3, P3};

const SAME_UV: f64 = 1e-6;

fn same(a: [f64; 2], b: [f64; 2]) -> bool {
    (a[0] - b[0]).abs() <= SAME_UV && (a[1] - b[1]).abs() <= SAME_UV
}

/// Edges where the layout is cut: the two triangles disagree on a UV at either end, or the edge does not join exactly
/// two triangles. A mesh without UVs has no cuts but its boundaries.
pub fn uv_cuts(m: &MeshView, topo: &Topology) -> Vec<bool> {
    topo.edges
        .iter()
        .enumerate()
        .map(|(e, edge)| {
            if edge.len != 2 {
                return true;
            }
            if m.uvs.is_empty() {
                return false;
            }
            let cs = topo.corners(e);
            let (c1, c2) = (cs[0] as usize, cs[1] as usize);
            let (v1, w1, v2, w2) = (m.indices[c1], m.indices[next(c1)], m.indices[c2], m.indices[next(c2)]);
            let (a2, b2) = if topo.geo[v1 as usize] == topo.geo[v2 as usize] { (v2, w2) } else { (w2, v2) };
            !(same(m.uv(v1), m.uv(a2)) && same(m.uv(w1), m.uv(b2)))
        })
        .collect()
}

pub(crate) fn face_normal(m: &MeshView, t: usize) -> P3 {
    let [a, b, c] = m.tri(t);
    let n = cross3(sub3(m.pos(b), m.pos(a)), sub3(m.pos(c), m.pos(a)));
    let l = len3(n);
    if l > 0.0 {
        [n[0] / l, n[1] / l, n[2] / l]
    } else {
        [0.0, 0.0, 0.0]
    }
}

/// Edges whose two triangles meet at more than `degrees` (the angle between their normals).
pub fn angle_cuts(m: &MeshView, topo: &Topology, degrees: f64) -> Vec<bool> {
    let limit = degrees.to_radians().cos();
    topo.edges
        .iter()
        .enumerate()
        .map(|(e, edge)| {
            if edge.len != 2 {
                return true;
            }
            let cs = topo.corners(e);
            let n1 = face_normal(m, cs[0] as usize / 3);
            let n2 = face_normal(m, cs[1] as usize / 3);
            dot3(n1, n2) < limit
        })
        .collect()
}

/// Edge indices for vertex pairs (any copy of either vertex names the welded edge); pairs that are no edge are
/// counted in the second value.
pub fn edge_lookup(topo: &Topology, pairs: &[[u32; 2]]) -> (Vec<usize>, usize) {
    let mut found = Vec::new();
    let mut missing = 0;
    for p in pairs {
        match topo.find(p[0], p[1]) {
            Some(e) => found.push(e),
            None => missing += 1,
        }
    }
    (found, missing)
}
