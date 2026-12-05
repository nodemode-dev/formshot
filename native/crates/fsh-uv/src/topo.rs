use crate::layout::MeshView;

/// Marks a corner whose edge joins a vertex to itself (a degenerate triangle).
pub const NO_EDGE: u32 = u32::MAX;

/// One geometric edge between two welded vertices, with the corners whose edge it is (corner `c` of triangle
/// `c / 3` runs from its vertex to the next corner's vertex).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Edge {
    /// Smaller welded vertex.
    pub a: u32,
    /// Larger welded vertex.
    pub b: u32,
    /// First entry in `Topology::edge_corners`.
    pub start: u32,
    /// Number of corners (1 on a boundary, 2 inside, more where the surface is not a manifold).
    pub len: u32,
}

/// Welded vertices and edges of a triangle list. Vertices weld by the exact bits of their position, the canonical
/// vertex being the lowest index with that position, so appending split vertices never renames one.
#[derive(Clone, Debug, Default)]
pub struct Topology {
    /// Canonical vertex of every vertex.
    pub geo: Vec<u32>,
    /// Edges sorted by `(a, b)`.
    pub edges: Vec<Edge>,
    /// Corners of each edge, runs given by `Edge::start` and `Edge::len`.
    pub edge_corners: Vec<u32>,
    /// Edge of every corner, or `NO_EDGE`.
    pub corner_edge: Vec<u32>,
}

fn bits(x: f32) -> u32 {
    if x == 0.0 {
        0
    } else {
        x.to_bits()
    }
}

/// The corner after `c` in its triangle.
pub(crate) fn next(c: usize) -> usize {
    if c % 3 == 2 {
        c - 2
    } else {
        c + 1
    }
}

impl Topology {
    /// Welds and links a mesh.
    pub fn new(m: &MeshView) -> Self {
        let n = m.positions.len();
        let mut order: Vec<u32> = (0..n as u32).collect();
        let key = |i: u32| {
            let p = m.positions[i as usize];
            (bits(p.x), bits(p.y), bits(p.z), i)
        };
        order.sort_unstable_by_key(|&i| key(i));
        let mut geo = vec![0u32; n];
        let mut run = 0usize;
        while run < order.len() {
            let first = order[run];
            let (x, y, z, _) = key(first);
            let mut end = run;
            while end < order.len() {
                let (a, b, c, _) = key(order[end]);
                if (a, b, c) != (x, y, z) {
                    break;
                }
                geo[order[end] as usize] = first;
                end += 1;
            }
            run = end;
        }
        let corners = m.indices.len();
        let mut list: Vec<(u32, u32, u32)> = Vec::with_capacity(corners);
        for c in 0..corners {
            let a = geo[m.indices[c] as usize];
            let b = geo[m.indices[next(c)] as usize];
            if a != b {
                list.push((a.min(b), a.max(b), c as u32));
            }
        }
        list.sort_unstable();
        let mut edges = Vec::new();
        let mut edge_corners = Vec::with_capacity(list.len());
        let mut corner_edge = vec![NO_EDGE; corners];
        let mut i = 0;
        while i < list.len() {
            let (a, b, _) = list[i];
            let start = edge_corners.len() as u32;
            let id = edges.len() as u32;
            while i < list.len() && list[i].0 == a && list[i].1 == b {
                edge_corners.push(list[i].2);
                corner_edge[list[i].2 as usize] = id;
                i += 1;
            }
            edges.push(Edge { a, b, start, len: edge_corners.len() as u32 - start });
        }
        Topology { geo, edges, edge_corners, corner_edge }
    }

    /// Corners of edge `e`.
    pub fn corners(&self, e: usize) -> &[u32] {
        let x = self.edges[e];
        &self.edge_corners[x.start as usize..(x.start + x.len) as usize]
    }

    /// The edge between two vertices (any of their copies), if there is one.
    pub fn find(&self, a: u32, b: u32) -> Option<usize> {
        let (a, b) = (*self.geo.get(a as usize)?, *self.geo.get(b as usize)?);
        let k = (a.min(b), a.max(b));
        self.edges.binary_search_by(|e| (e.a, e.b).cmp(&k)).ok()
    }
}
