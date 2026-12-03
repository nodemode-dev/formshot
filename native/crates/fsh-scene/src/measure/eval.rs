//! Where a measurement's points are now and what it reads: pinned points follow their parts, size boxes are
//! measured on the parts' vertices, values are given in metres (or degrees) and as display text.

use super::{Anchor, DistanceAxis, MeasureKind, Measurement, Measurements, SizeFrame};
use crate::document::Document;
use crate::settings::Projection;
use crate::snapshot::RenderCamera;
use fsh_core::{LengthUnit, Mat4, NodeId, Vec3};

/// What a measurement reads now.
#[derive(Clone, Debug, PartialEq)]
pub enum Value {
    /// A length in metres.
    Length(f64),
    /// Width (X), height (Y) and depth (Z) in metres.
    Size([f64; 3]),
    /// An angle in degrees.
    Angle(f64),
}

/// A measurement evaluated against the document as it is.
#[derive(Clone, Debug, PartialEq)]
pub struct Evaluation {
    /// World points: a distance's two ends; an angle's vertex, then its two arm ends; a size box's eight corners,
    /// corner `i` at the high end of the first axis when `i & 1`, of the second when `i & 2`, of the third when `i & 4`.
    pub points: Vec<Vec3>,
    /// The box's three axes in the world (a size box only; the world axes unless measured in the parts' own axes).
    pub axes: Option<[Vec3; 3]>,
    /// The value; `None` when a node it needs is gone or has nothing to measure.
    pub value: Option<Value>,
    /// The value as the label shows it, in the document's display unit.
    pub text: String,
    /// Nodes the measurement names that the document no longer has (or, for a size box, that have no geometry).
    pub missing: Vec<NodeId>,
}

fn unit_of(doc: &Document) -> LengthUnit {
    match doc.display_unit() {
        LengthUnit::Unspecified => LengthUnit::Metre,
        u => u,
    }
}

/// `metres` in `unit` with `precision` digits after the decimal point and the unit's short name.
pub fn format_length(metres: f64, unit: LengthUnit, precision: u8) -> String {
    let unit = if unit == LengthUnit::Unspecified { LengthUnit::Metre } else { unit };
    let v = LengthUnit::Metre.convert(metres, unit);
    format!("{} {}", fixed(v, precision), unit.as_str())
}

/// `degrees` with `precision` digits after the decimal point and the degree sign.
pub fn format_angle(degrees: f64, precision: u8) -> String {
    format!("{}\u{b0}", fixed(degrees, precision))
}

fn fixed(v: f64, precision: u8) -> String {
    let s = format!("{v:.*}", precision as usize);
    if s.starts_with('-') && s[1..].chars().all(|c| c == '0' || c == '.') {
        s[1..].to_string()
    } else {
        s
    }
}

fn world_point(doc: &Document, a: &Anchor, missing: &mut Vec<NodeId>) -> Option<Vec3> {
    match a.node {
        None => Some(a.point),
        Some(id) => match doc.world_transform(id) {
            Ok(t) => Some(t.point(a.point)),
            Err(_) => {
                missing.push(id);
                None
            }
        },
    }
}

fn parts_under(doc: &Document, nodes: &[NodeId], missing: &mut Vec<NodeId>) -> Vec<NodeId> {
    let mut all = Vec::new();
    let mut shown = Vec::new();
    for id in nodes {
        if doc.node(*id).is_none() {
            missing.push(*id);
            continue;
        }
        for n in doc.subtree(*id) {
            if doc.node(n).and_then(|x| x.mesh()).and_then(|k| doc.mesh(k)).is_some_and(|m| m.triangle_count() > 0) && !all.contains(&n) {
                all.push(n);
                if doc.is_visible(n) {
                    shown.push(n);
                }
            }
        }
    }
    if shown.is_empty() {
        all
    } else {
        shown
    }
}

fn axes_of(m: &Mat4) -> [Vec3; 3] {
    let col = |j: usize| {
        let c = m.col(j);
        Vec3::new(c.x, c.y, c.z)
    };
    let x = col(0).try_normalize().unwrap_or(Vec3::X);
    let y0 = col(1);
    let y = (y0 - x * y0.dot(x)).try_normalize().unwrap_or(Vec3::Y);
    let z = x.cross(y);
    [x, y, z]
}

/// Low and high ends of the parts along three orthonormal axes, measured on every vertex (or on the corners of a
/// part's own box when the part is not turned against the axes, which is exact).
fn extent(doc: &Document, parts: &[NodeId], axes: &[Vec3; 3]) -> Option<([f32; 3], [f32; 3])> {
    let mut lo = [f32::INFINITY; 3];
    let mut hi = [f32::NEG_INFINITY; 3];
    for p in parts {
        let (Some(mesh), Ok(world)) = (doc.node(*p).and_then(|n| n.mesh()).and_then(|k| doc.mesh(k)), doc.world_transform(*p)) else {
            continue;
        };
        let lin: [Vec3; 3] = core::array::from_fn(|j| {
            let c = world.m.col(j);
            Vec3::new(c.x, c.y, c.z)
        });
        let rows: [[f32; 3]; 3] = core::array::from_fn(|i| core::array::from_fn(|j| axes[i].dot(lin[j])));
        let aligned = (0..3).all(|i| (0..3).filter(|j| *j != i).all(|j| rows[i][j].abs() <= 1.0e-6 * (1.0 + rows[i][i].abs())));
        let mut take = |q: Vec3| {
            for i in 0..3 {
                let v = axes[i].dot(q);
                lo[i] = lo[i].min(v);
                hi[i] = hi[i].max(v);
            }
        };
        if aligned {
            let b = mesh.bounds();
            for c in 0..8 {
                let corner = Vec3::new(
                    if c & 1 == 0 { b.min.x } else { b.max.x },
                    if c & 2 == 0 { b.min.y } else { b.max.y },
                    if c & 4 == 0 { b.min.z } else { b.max.z },
                );
                take(world.point(corner));
            }
        } else {
            for v in &mesh.positions {
                take(world.point(*v));
            }
        }
    }
    (lo[0] <= hi[0] && lo.iter().chain(hi.iter()).all(|v| v.is_finite())).then_some((lo, hi))
}

/// Evaluates one measurement of `all` against the document as it is now.
pub fn evaluate(doc: &Document, all: &Measurements, m: &Measurement) -> Evaluation {
    let unit = unit_of(doc);
    let precision = all.precision_of(m);
    let mut missing = Vec::new();
    let mut axes = None;
    let (points, value) = match &m.kind {
        MeasureKind::Distance { a, b, axis } => {
            let pa = world_point(doc, a, &mut missing);
            let pb = world_point(doc, b, &mut missing);
            match (pa, pb) {
                (Some(pa), Some(pb)) => {
                    let d = pb - pa;
                    let len = match axis {
                        DistanceAxis::Direct => d.length(),
                        DistanceAxis::X => d.x.abs(),
                        DistanceAxis::Y => d.y.abs(),
                        DistanceAxis::Z => d.z.abs(),
                    };
                    (vec![pa, pb], Some(Value::Length(len as f64)))
                }
                (pa, pb) => (pa.into_iter().chain(pb).collect(), None),
            }
        }
        MeasureKind::Angle { vertex, a, b } => {
            let pv = world_point(doc, vertex, &mut missing);
            let pa = world_point(doc, a, &mut missing);
            let pb = world_point(doc, b, &mut missing);
            match (pv, pa, pb) {
                (Some(v), Some(a), Some(b)) => {
                    let value = match ((a - v).try_normalize(), (b - v).try_normalize()) {
                        (Some(da), Some(db)) => Some(Value::Angle((da.dot(db).clamp(-1.0, 1.0) as f64).acos().to_degrees())),
                        _ => None,
                    };
                    (vec![v, a, b], value)
                }
                (v, a, b) => (v.into_iter().chain(a).chain(b).collect(), None),
            }
        }
        MeasureKind::Size { nodes, frame } => {
            let parts = parts_under(doc, nodes, &mut missing);
            let frame_axes = match frame {
                SizeFrame::World => [Vec3::X, Vec3::Y, Vec3::Z],
                SizeFrame::Local => nodes
                    .iter()
                    .find_map(|n| doc.world_transform(*n).ok())
                    .map(|t| axes_of(&t.m))
                    .unwrap_or([Vec3::X, Vec3::Y, Vec3::Z]),
            };
            if parts.is_empty() {
                missing.extend(nodes.iter().filter(|n| doc.node(**n).is_some()));
            }
            match extent(doc, &parts, &frame_axes) {
                Some((lo, hi)) => {
                    axes = Some(frame_axes);
                    let corners = (0..8)
                        .map(|c| {
                            let pick = |i: usize| if c & (1 << i) == 0 { lo[i] } else { hi[i] };
                            frame_axes[0] * pick(0) + frame_axes[1] * pick(1) + frame_axes[2] * pick(2)
                        })
                        .collect();
                    let size = [(hi[0] - lo[0]) as f64, (hi[1] - lo[1]) as f64, (hi[2] - lo[2]) as f64];
                    (corners, Some(Value::Size(size)))
                }
                None => (Vec::new(), None),
            }
        }
    };
    missing.sort();
    missing.dedup();
    let text = match &value {
        None => String::new(),
        Some(Value::Length(l)) => format_length(*l, unit, precision),
        Some(Value::Angle(a)) => format_angle(*a, precision),
        Some(Value::Size(s)) => {
            let v = |x: f64| fixed(LengthUnit::Metre.convert(x, unit), precision);
            format!("{} x {} x {} {}", v(s[0]), v(s[1]), v(s[2]), unit.as_str())
        }
    };
    let text = if m.label.show_name && !text.is_empty() { format!("{}: {text}", m.name) } else { text };
    Evaluation { points, axes, value, text, missing }
}

/// Where world point `p` lands in a `width` by `height` picture of the camera, in pixels from the top-left, with its
/// distance in front of the camera; `None` behind the camera or for projections other than the pinhole and
/// orthographic ones.
pub fn project(cam: &RenderCamera, p: Vec3, width: f32, height: f32) -> Option<(f32, f32, f32)> {
    let aspect = width / height.max(1.0);
    let d = p - cam.position;
    let (x, y, z) = (d.dot(cam.right), d.dot(cam.up), d.dot(cam.forward));
    let (sx, sy) = match cam.projection {
        Projection::Orthographic => {
            let half_h = cam.ortho_height.max(1.0e-6) * 0.5;
            (x / (half_h * aspect), y / half_h)
        }
        Projection::Perspective | Projection::ShiftedPerspective => {
            if z <= 1.0e-6 {
                return None;
            }
            let tan_x = (cam.sensor_width.max(1.0e-5) / (2.0 * cam.focal_length.max(1.0e-5))).min(1.0e4);
            let tan_y = tan_x / aspect;
            let (mut sx, mut sy) = (x / (z * tan_x), y / (z * tan_y));
            if cam.projection == Projection::ShiftedPerspective {
                sx -= 2.0 * cam.shift_x;
                sy -= 2.0 * cam.shift_y;
            }
            (sx, sy)
        }
        _ => return None,
    };
    Some(((sx + 1.0) * 0.5 * width, (1.0 - sy) * 0.5 * height, z))
}