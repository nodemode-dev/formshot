//! UV layouts for FormShot's UV editor: seams, charts, conformal unwrapping, relaxing, symmetry, packing, stretch and
//! texel measures, and layout pictures (0.11.0). std only, so it builds for wasm32 too.

mod arap;
mod charts;
mod cg;
mod layout;
mod lscm;
mod measure;
mod pack;
mod picture;
mod rebuild;
mod seams;
mod symmetry;
mod tangents;
mod topo;
mod transform;
mod unwrap;

pub use arap::{relax, RelaxOptions};
pub use charts::{build_charts, Charts};
pub use layout::{chart_uvs, layout_charts, MeshView};
pub use measure::{measure, overlap_fraction, Measures};
pub use pack::{pack, PackOptions, PackReport};
pub use picture::{raster, segments, svg, PictureOptions, Segment, SegmentKind};
pub use rebuild::{rebuild_from_classes, rebuild_from_corners, Rebuilt};
pub use seams::{angle_cuts, edge_lookup, uv_cuts};
pub use symmetry::{symmetrize, Axis, SymmetryOptions, SymmetryReport};
pub use tangents::accumulate_tangents;
pub use topo::{Edge, Topology, NO_EDGE};
pub use transform::{transform_charts, ChartTransform};
pub use unwrap::{unwrap, UnwrapOptions, UnwrapReport};

/// A failure the caller can show as it is.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct UvError(pub String);

impl std::fmt::Display for UvError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for UvError {}

/// Result of a UV operation.
pub type Result<T> = std::result::Result<T, UvError>;

pub(crate) type P3 = [f64; 3];
pub(crate) type P2 = [f64; 2];

pub(crate) fn sub3(a: P3, b: P3) -> P3 {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

pub(crate) fn dot3(a: P3, b: P3) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

pub(crate) fn cross3(a: P3, b: P3) -> P3 {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

pub(crate) fn len3(a: P3) -> f64 {
    dot3(a, a).sqrt()
}

pub(crate) fn p3(v: fsh_core::Vec3) -> P3 {
    [v.x as f64, v.y as f64, v.z as f64]
}

pub(crate) fn p2(v: fsh_core::Vec2) -> P2 {
    [v.x as f64, v.y as f64]
}

pub(crate) fn v2(p: P2) -> fsh_core::Vec2 {
    fsh_core::Vec2::new(p[0] as f32, p[1] as f32)
}

/// The triangle laid flat in its own plane (first edge along +x, counter-clockwise seen from its normal) and its area.
pub(crate) fn tri_local(p: [P3; 3]) -> Option<([P2; 3], f64)> {
    let e1 = sub3(p[1], p[0]);
    let e2 = sub3(p[2], p[0]);
    let n = cross3(e1, e2);
    let area2 = len3(n);
    let l1 = len3(e1);
    if !above(area2, 1e-30) || !above(l1, 0.0) {
        return None;
    }
    let x = [e1[0] / l1, e1[1] / l1, e1[2] / l1];
    let y0 = cross3(n, x);
    let ly = len3(y0);
    let y = [y0[0] / ly, y0[1] / ly, y0[2] / ly];
    Some(([[0.0, 0.0], [l1, 0.0], [dot3(e2, x), dot3(e2, y)]], 0.5 * area2))
}

/// True when `x` is a number greater than `limit` (false for NaN).
pub(crate) fn above(x: f64, limit: f64) -> bool {
    x > limit
}

pub(crate) fn area2d(a: P2, b: P2, c: P2) -> f64 {
    0.5 * ((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]))
}
