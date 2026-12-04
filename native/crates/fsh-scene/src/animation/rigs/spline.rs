//! Centripetal Catmull-Rom curves through control points, walked at constant speed by arc length.

use fsh_core::Vec3;

type P = [f64; 3];

const SUB: usize = 128;
const ALPHA: f64 = 0.5;

fn sub(a: P, b: P) -> P {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

fn dist(a: P, b: P) -> f64 {
    let d = sub(a, b);
    (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt()
}

fn mix(a: P, wa: f64, b: P, wb: f64) -> P {
    [a[0] * wa + b[0] * wb, a[1] * wa + b[1] * wb, a[2] * wa + b[2] * wb]
}

fn lerp(a: P, b: P, ta: f64, tb: f64, t: f64) -> P {
    let w = (t - ta) / (tb - ta);
    mix(a, 1.0 - w, b, w)
}

struct Segment {
    p: [P; 4],
    t: [f64; 4],
}

impl Segment {
    fn new(p: [P; 4]) -> Self {
        let mut t = [0.0; 4];
        for i in 1..4 {
            t[i] = t[i - 1] + dist(p[i], p[i - 1]).powf(ALPHA).max(1.0e-12);
        }
        Self { p, t }
    }

    fn at(&self, u: f64) -> P {
        let [p0, p1, p2, p3] = self.p;
        let [t0, t1, t2, t3] = self.t;
        let t = t1 + (t2 - t1) * u;
        let a1 = lerp(p0, p1, t0, t1, t);
        let a2 = lerp(p1, p2, t1, t2, t);
        let a3 = lerp(p2, p3, t2, t3, t);
        let b1 = lerp(a1, a2, t0, t2, t);
        let b2 = lerp(a2, a3, t1, t3, t);
        lerp(b1, b2, t1, t2, t)
    }
}

/// A centripetal Catmull-Rom curve (alpha 0.5, so it neither loops nor cusps within a segment) through every control
/// point, with a table of arc length so it can be walked at constant speed. An open curve runs from the first point
/// to the last with mirrored end tangents; a closed one returns to its first point and joins smoothly.
pub struct ArcSpline {
    segments: Vec<Segment>,
    lengths: Vec<f64>,
    single: Option<P>,
}

impl ArcSpline {
    /// Builds the curve; repeated consecutive points are dropped. `None` without points.
    pub fn new(points: &[Vec3], closed: bool) -> Option<Self> {
        let mut pts: Vec<P> = Vec::with_capacity(points.len());
        for p in points {
            let q = [p.x as f64, p.y as f64, p.z as f64];
            if pts.last().is_none_or(|l| dist(*l, q) > 1.0e-9) {
                pts.push(q);
            }
        }
        if closed && pts.len() > 2 && dist(pts[0], pts[pts.len() - 1]) <= 1.0e-9 {
            pts.pop();
        }
        let n = pts.len();
        if n == 0 {
            return None;
        }
        if n == 1 {
            return Some(Self { segments: Vec::new(), lengths: vec![0.0], single: Some(pts[0]) });
        }
        let closed = closed && n > 2;
        let segments: Vec<Segment> = if closed {
            (0..n).map(|i| Segment::new([pts[(i + n - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]])).collect()
        } else {
            let first = mix(pts[0], 2.0, pts[1], -1.0);
            let last = mix(pts[n - 1], 2.0, pts[n - 2], -1.0);
            let mut ext = Vec::with_capacity(n + 2);
            ext.push(first);
            ext.extend_from_slice(&pts);
            ext.push(last);
            (0..n - 1).map(|i| Segment::new([ext[i], ext[i + 1], ext[i + 2], ext[i + 3]])).collect()
        };
        let mut lengths = Vec::with_capacity(segments.len() * SUB + 1);
        lengths.push(0.0);
        let mut total = 0.0;
        for s in &segments {
            let mut prev = s.at(0.0);
            for k in 1..=SUB {
                let p = s.at(k as f64 / SUB as f64);
                total += dist(p, prev);
                lengths.push(total);
                prev = p;
            }
        }
        Some(Self { segments, lengths, single: None })
    }

    /// Length of the whole curve.
    pub fn length(&self) -> f64 {
        self.lengths.last().copied().unwrap_or(0.0)
    }

    /// The point at a fraction 0..1 of the curve's length.
    pub fn at_fraction(&self, f: f64) -> Vec3 {
        if let Some(p) = self.single {
            return to_vec3(p);
        }
        let along = f.clamp(0.0, 1.0) * self.length();
        let last = self.lengths.len() - 2;
        let i = self.lengths.partition_point(|l| *l <= along).saturating_sub(1).min(last);
        let seg = (i / SUB).min(self.segments.len() - 1);
        let k = (i - seg * SUB) as f64;
        let s = &self.segments[seg];
        let (u0, u1) = (k / SUB as f64, ((k + 1.0) / SUB as f64).min(1.0));
        let start = s.at(u0);
        let want = (along - self.lengths[i]).max(0.0);
        let (mut lo, mut hi) = (u0, u1);
        for _ in 0..24 {
            let mid = 0.5 * (lo + hi);
            if dist(s.at(mid), start) < want {
                lo = mid;
            } else {
                hi = mid;
            }
        }
        to_vec3(s.at(0.5 * (lo + hi)))
    }
}

fn to_vec3(p: P) -> Vec3 {
    Vec3::new(p[0] as f32, p[1] as f32, p[2] as f32)
}
