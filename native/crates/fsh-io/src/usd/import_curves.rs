//! USD BasisCurves prims to strand meshes: linear curves as they are, cubic curves sampled along their basis
//! (Bezier, B-spline, Catmull-Rom), widths halved to radii, displayColor per point when it varies.

use super::{note, Reader, View};
use crate::error::Result;
use crate::usd::Value;
use crate::RawMesh;
use fsh_core::{Vec3, Vec4};

fn f3(v: &Value) -> Option<Vec<[f32; 3]>> {
    match v {
        Value::Float3Array(a) => Some(a.clone()),
        Value::DoubleArray(a) if a.len() % 3 == 0 => Some(a.as_chunks::<3>().0.iter().map(|c| c.map(|x| x as f32)).collect()),
        _ => None,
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

/// Samples per span of a cubic curve.
const STEPS: usize = 4;

fn cubic(basis: &str, p: [Vec3; 4], t: f32) -> Vec3 {
    let (t2, t3) = (t * t, t * t * t);
    let w = match basis {
        "bezier" => {
            let s = 1.0 - t;
            [s * s * s, 3.0 * s * s * t, 3.0 * s * t2, t3]
        }
        "bspline" => [
            (1.0 - 3.0 * t + 3.0 * t2 - t3) / 6.0,
            (4.0 - 6.0 * t2 + 3.0 * t3) / 6.0,
            (1.0 + 3.0 * t + 3.0 * t2 - 3.0 * t3) / 6.0,
            t3 / 6.0,
        ],
        _ => [
            0.5 * (-t + 2.0 * t2 - t3),
            0.5 * (2.0 - 5.0 * t2 + 3.0 * t3),
            0.5 * (t + 4.0 * t2 - 3.0 * t3),
            0.5 * (-t2 + t3),
        ],
    };
    p[0] * w[0] + p[1] * w[1] + p[2] * w[2] + p[3] * w[3]
}

/// One curve's points and the source index each comes from (for widths and colours), sampled along its basis.
fn sample(kind: &str, basis: &str, pts: &[Vec3]) -> Vec<(Vec3, f32)> {
    let n = pts.len();
    if kind != "cubic" || n < 4 {
        return pts.iter().enumerate().map(|(i, p)| (*p, i as f32)).collect();
    }
    let mut out = Vec::new();
    if basis == "bezier" {
        let spans = (n - 1) / 3;
        for s in 0..spans {
            let q = [pts[3 * s], pts[3 * s + 1], pts[3 * s + 2], pts[3 * s + 3]];
            for k in 0..STEPS {
                let t = k as f32 / STEPS as f32;
                out.push((cubic(basis, q, t), (3 * s) as f32 + 3.0 * t));
            }
        }
        out.push((pts[3 * spans], (3 * spans) as f32));
        return out;
    }
    for s in 0..n - 3 {
        let q = [pts[s], pts[s + 1], pts[s + 2], pts[s + 3]];
        for k in 0..STEPS {
            let t = k as f32 / STEPS as f32;
            out.push((cubic(basis, q, t), s as f32 + 1.0 + t));
        }
    }
    let q = [pts[n - 4], pts[n - 3], pts[n - 2], pts[n - 1]];
    out.push((cubic(basis, q, 1.0), (n - 2) as f32));
    out
}

fn lerp_at(values: &[f32], start: usize, at: f32, extent: usize, c: usize) -> f32 {
    let i = at.floor().max(0.0) as usize;
    let t = at - i as f32;
    let a = values.get((start + i) * extent + c).copied().unwrap_or(0.0);
    let b = values.get((start + i + 1) * extent + c).copied().unwrap_or(a);
    a + (b - a) * t
}

impl<'a> Reader<'a, '_> {
    /// Reads a BasisCurves prim into one strand mesh.
    pub(super) fn curves(&mut self, view: &View<'a>) -> Result<Vec<usize>> {
        let points: Vec<Vec3> = view.value("points").and_then(f3).unwrap_or_default().into_iter().map(|p| Vec3::new(p[0], p[1], p[2])).collect();
        let counts = ints(view.value("curveVertexCounts"));
        if points.is_empty() || counts.is_empty() {
            return Ok(Vec::new());
        }
        let kind = view.token("type").unwrap_or("cubic");
        let basis = view.token("basis").unwrap_or("bezier");
        if view.token("wrap") == Some("periodic") {
            note(&mut self.notes, "periodic curves were read as open strands");
        }
        let widths = view.value("widths").and_then(f1).unwrap_or_default();
        let colours = view.value("primvars:displayColor").and_then(f3).unwrap_or_default().into_iter().flatten().collect::<Vec<f32>>();
        let total = points.len();
        let mut out = RawMesh { name: view.name.clone(), ..RawMesh::default() };
        let mut at = 0usize;
        let mut dropped = 0usize;
        for (ci, c) in counts.iter().enumerate() {
            let n = usize::try_from(*c).unwrap_or(0);
            let start = at;
            at += n;
            if n < 2 || at > total {
                dropped += 1;
                continue;
            }
            let pts = sample(kind, basis, &points[start..at]);
            if pts.len() < 2 || pts.len() > fsh_scene::MAX_STRAND_POINTS as usize {
                dropped += 1;
                continue;
            }
            out.strands.push(pts.len() as u32);
            for (p, src) in &pts {
                out.positions.push(*p);
                let w = if widths.len() == total {
                    lerp_at(&widths, start, *src, 1, 0)
                } else if widths.len() == counts.len() {
                    widths[ci]
                } else {
                    widths.first().copied().unwrap_or(1.0e-4)
                };
                out.radii.push(if w.is_finite() { 0.5 * w.max(0.0) } else { 0.0 });
                if colours.len() == 3 * total {
                    out.colours.push(Vec4::new(
                        lerp_at(&colours, start, *src, 3, 0),
                        lerp_at(&colours, start, *src, 3, 1),
                        lerp_at(&colours, start, *src, 3, 2),
                        1.0,
                    ));
                } else if colours.len() == 3 * counts.len() {
                    out.colours.push(Vec4::new(colours[3 * ci], colours[3 * ci + 1], colours[3 * ci + 2], 1.0));
                }
            }
        }
        if dropped > 0 {
            note(&mut self.notes, format!("{dropped} curves of {} had too few or too many points and were left out", view.name));
        }
        if out.strands.is_empty() {
            return Ok(Vec::new());
        }
        if out.colours.len() != out.positions.len() {
            out.colours.clear();
        }
        self.scene.meshes.push(out);
        Ok(vec![self.scene.meshes.len() - 1])
    }
}
