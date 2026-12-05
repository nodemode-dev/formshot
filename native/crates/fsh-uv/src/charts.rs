use crate::layout::MeshView;
use crate::topo::{next, Topology};

/// Triangles grouped into charts across uncut edges, and corners grouped into chart vertices (a chart vertex is one
/// UV position: the corners that meet at a welded vertex without a cut between them).
#[derive(Clone, Debug, Default)]
pub struct Charts {
    /// Chart of every triangle, numbered in order of each chart's first triangle.
    pub tri_chart: Vec<u32>,
    /// Number of charts.
    pub count: usize,
    /// Chart vertex of every corner, numbered in order of first corner.
    pub corner_class: Vec<u32>,
    /// Number of chart vertices.
    pub classes: usize,
    /// Chart of every chart vertex.
    pub class_chart: Vec<u32>,
}

pub(crate) struct Union(Vec<u32>);

impl Union {
    pub(crate) fn new(n: usize) -> Self {
        Union((0..n as u32).collect())
    }

    pub(crate) fn find(&mut self, mut x: u32) -> u32 {
        while self.0[x as usize] != x {
            let p = self.0[x as usize];
            self.0[x as usize] = self.0[p as usize];
            x = p;
        }
        x
    }

    pub(crate) fn join(&mut self, a: u32, b: u32) {
        let (ra, rb) = (self.find(a), self.find(b));
        if ra != rb {
            let (lo, hi) = (ra.min(rb), ra.max(rb));
            self.0[hi as usize] = lo;
        }
    }

    pub(crate) fn numbered(mut self) -> (Vec<u32>, usize) {
        let n = self.0.len();
        let mut id = vec![u32::MAX; n];
        let mut out = vec![0u32; n];
        let mut count = 0u32;
        for i in 0..n as u32 {
            let r = self.find(i) as usize;
            if id[r] == u32::MAX {
                id[r] = count;
                count += 1;
            }
            out[i as usize] = id[r];
        }
        (out, count as usize)
    }
}

/// Charts of a mesh with `cut[e]` true for every edge a chart may not cross. Edges with other than two corners are
/// always cut.
pub fn build_charts(m: &MeshView, topo: &Topology, cut: &[bool]) -> Charts {
    let tris = m.indices.len() / 3;
    let mut corners = Union::new(tris * 3);
    let mut faces = Union::new(tris);
    for (e, edge) in topo.edges.iter().enumerate() {
        if edge.len != 2 || cut.get(e).copied().unwrap_or(true) {
            continue;
        }
        let cs = topo.corners(e);
        let (c1, c2) = (cs[0] as usize, cs[1] as usize);
        let g = |c: usize| topo.geo[m.indices[c] as usize];
        let (n1, n2) = (next(c1), next(c2));
        if g(c1) == g(c2) {
            corners.join(c1 as u32, c2 as u32);
            corners.join(n1 as u32, n2 as u32);
        } else {
            corners.join(c1 as u32, n2 as u32);
            corners.join(n1 as u32, c2 as u32);
        }
        faces.join((c1 / 3) as u32, (c2 / 3) as u32);
    }
    let (tri_chart, count) = faces.numbered();
    let (corner_class, classes) = corners.numbered();
    let mut class_chart = vec![0u32; classes];
    for (c, &k) in corner_class.iter().enumerate() {
        class_chart[k as usize] = tri_chart[c / 3];
    }
    Charts { tri_chart, count, corner_class, classes, class_chart }
}

impl Charts {
    /// Triangles of every chart, in triangle order.
    pub fn triangles(&self) -> Vec<Vec<u32>> {
        let mut out = vec![Vec::new(); self.count];
        for (t, &c) in self.tri_chart.iter().enumerate() {
            out[c as usize].push(t as u32);
        }
        out
    }
}
