use crate::layout::{chart_uvs, layout_charts, MeshView};
use crate::rebuild::{rebuild_from_classes, Rebuilt};
use crate::topo::Topology;
use crate::{Result, UvError};

/// A move, turn and scale of some charts about a pivot.
#[derive(Clone, Debug)]
pub struct ChartTransform {
    /// Layout chart ids to change.
    pub charts: Vec<u32>,
    /// Offset in UV units, applied last.
    pub translate: [f64; 2],
    /// Counter-clockwise turn in degrees.
    pub rotate: f64,
    /// Scale along u and v (negative mirrors).
    pub scale: [f64; 2],
    /// Pivot; the centre of the charts' bounds when `None`.
    pub pivot: Option<[f64; 2]>,
}

impl Default for ChartTransform {
    fn default() -> Self {
        ChartTransform { charts: Vec::new(), translate: [0.0; 2], rotate: 0.0, scale: [1.0; 2], pivot: None }
    }
}

/// Moves, turns and scales chosen charts of the layout; returns the rebuilt vertices and the pivot used.
pub fn transform_charts(m: &MeshView, topo: &Topology, t: &ChartTransform) -> Result<(Rebuilt, [f64; 2])> {
    if m.uvs.len() != m.positions.len() {
        return Err(UvError("the mesh has no UVs in this set; unwrap it first".into()));
    }
    if t.charts.is_empty() {
        return Err(UvError("name at least one chart".into()));
    }
    if [t.translate[0], t.translate[1], t.rotate, t.scale[0], t.scale[1]].iter().any(|v| !v.is_finite()) {
        return Err(UvError("the transform must be finite".into()));
    }
    let charts = layout_charts(m, topo);
    if let Some(bad) = t.charts.iter().find(|c| **c as usize >= charts.count) {
        return Err(UvError(format!("chart {bad} does not exist (the layout has {} charts)", charts.count)));
    }
    let mut chosen = vec![false; charts.count];
    for &c in &t.charts {
        chosen[c as usize] = true;
    }
    let mut uv = chart_uvs(m, &charts);
    let pivot = match t.pivot {
        Some(p) => p,
        None => {
            let mut lo = [f64::INFINITY; 2];
            let mut hi = [f64::NEG_INFINITY; 2];
            for (k, p) in uv.iter().enumerate() {
                if chosen[charts.class_chart[k] as usize] {
                    for a in 0..2 {
                        lo[a] = lo[a].min(p[a]);
                        hi[a] = hi[a].max(p[a]);
                    }
                }
            }
            [(lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5]
        }
    };
    let (s, c) = t.rotate.to_radians().sin_cos();
    for (k, p) in uv.iter_mut().enumerate() {
        if !chosen[charts.class_chart[k] as usize] {
            continue;
        }
        let d = [(p[0] - pivot[0]) * t.scale[0], (p[1] - pivot[1]) * t.scale[1]];
        *p = [c * d[0] - s * d[1] + pivot[0] + t.translate[0], s * d[0] + c * d[1] + pivot[1] + t.translate[1]];
    }
    Ok((rebuild_from_classes(m, &charts, &uv), pivot))
}
