use crate::charts::Charts;
use crate::layout::MeshView;
use crate::{v2, P2};
use fsh_core::Vec2;
use std::collections::HashMap;

/// A mesh's vertices after a UV edit: vertex `i` copies every other attribute from vertex `source[i]` and takes
/// `uvs[i]` in the edited set. Original vertices keep their index; vertices that must split (one vertex now needing
/// two UVs) are appended.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Rebuilt {
    /// Original vertex of every vertex.
    pub source: Vec<u32>,
    /// New triangle list.
    pub indices: Vec<u32>,
    /// The edited UV set, one entry per vertex.
    pub uvs: Vec<Vec2>,
}

impl Rebuilt {
    /// Vertices appended by splits.
    pub fn added(&self, before: usize) -> usize {
        self.source.len().saturating_sub(before)
    }
}

fn key(w: Vec2) -> u64 {
    (w.x.to_bits() as u64) << 32 | w.y.to_bits() as u64
}

/// Gives every corner its own UV, splitting a vertex only where its corners now disagree.
pub fn rebuild_from_corners(m: &MeshView, corner_uv: &[P2]) -> Rebuilt {
    let n = m.positions.len();
    let mut uvs: Vec<Vec2> = (0..n).map(|v| m.uvs.get(v).copied().unwrap_or(Vec2::ZERO)).collect();
    let mut source: Vec<u32> = (0..n as u32).collect();
    let mut claimed: Vec<Option<u64>> = vec![None; n];
    let mut copies: HashMap<(u32, u64), u32> = HashMap::new();
    let mut indices = Vec::with_capacity(m.indices.len());
    for (c, &v) in m.indices.iter().enumerate() {
        let w = v2(corner_uv[c]);
        let k = key(w);
        let slot = &mut claimed[v as usize];
        let id = match *slot {
            None => {
                *slot = Some(k);
                uvs[v as usize] = w;
                v
            }
            Some(old) if old == k => v,
            Some(_) => *copies.entry((v, k)).or_insert_with(|| {
                source.push(v);
                uvs.push(w);
                (source.len() - 1) as u32
            }),
        };
        indices.push(id);
    }
    Rebuilt { source, indices, uvs }
}

/// Gives every chart vertex a UV (`class_uv` indexed by chart vertex) and rebuilds the vertices to match.
pub fn rebuild_from_classes(m: &MeshView, charts: &Charts, class_uv: &[P2]) -> Rebuilt {
    let corner: Vec<P2> = charts.corner_class.iter().map(|&k| class_uv[k as usize]).collect();
    rebuild_from_corners(m, &corner)
}
