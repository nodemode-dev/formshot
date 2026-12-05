use crate::charts::{build_charts, Charts};
use crate::seams::uv_cuts;
use crate::topo::Topology;
use crate::P2;
use fsh_core::{Vec2, Vec3};

/// The parts of a mesh a UV operation reads: positions in metres, the triangle list and one UV set (empty when the
/// mesh has none yet).
#[derive(Clone, Copy, Debug)]
pub struct MeshView<'a> {
    /// Vertex positions.
    pub positions: &'a [Vec3],
    /// Triangle list.
    pub indices: &'a [u32],
    /// The UV set worked on, one entry per vertex, or empty.
    pub uvs: &'a [Vec2],
}

impl MeshView<'_> {
    pub(crate) fn uv(&self, v: u32) -> P2 {
        self.uvs.get(v as usize).map(|u| crate::p2(*u)).unwrap_or([0.0, 0.0])
    }

    pub(crate) fn pos(&self, v: u32) -> crate::P3 {
        crate::p3(self.positions[v as usize])
    }

    pub(crate) fn tri(&self, t: usize) -> [u32; 3] {
        [self.indices[3 * t], self.indices[3 * t + 1], self.indices[3 * t + 2]]
    }

    pub(crate) fn triangles(&self) -> usize {
        self.indices.len() / 3
    }
}

/// The charts of the layout as it stands: islands of triangles joined where their UVs agree.
pub fn layout_charts(m: &MeshView, topo: &Topology) -> Charts {
    build_charts(m, topo, &uv_cuts(m, topo))
}

/// The UV of every chart vertex, read from its first corner.
pub fn chart_uvs(m: &MeshView, charts: &Charts) -> Vec<[f64; 2]> {
    let mut out = vec![[f64::NAN; 2]; charts.classes];
    for (c, &k) in charts.corner_class.iter().enumerate() {
        let slot = &mut out[k as usize];
        if slot[0].is_nan() {
            *slot = m.uv(m.indices[c]);
        }
    }
    out
}
