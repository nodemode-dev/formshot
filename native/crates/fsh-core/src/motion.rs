//! Motion keys: affine transforms split into translation, rotation and stretch, and interpolated across a shutter
//! (translation and stretch linearly, rotation by quaternion slerp).

use crate::math::{Aabb, Mat4, Quat, Transform, Vec3};

/// Substeps per key interval when bounding a motion.
const BOUND_SUBSTEPS: usize = 16;
/// Iterations of the polar decomposition.
const POLAR_ITERATIONS: usize = 32;

type M3 = [[f32; 3]; 3];

fn upper(m: &Mat4) -> M3 {
    let m = &m.m;
    [[m[0][0], m[0][1], m[0][2]], [m[1][0], m[1][1], m[1][2]], [m[2][0], m[2][1], m[2][2]]]
}

fn det3(a: &M3) -> f32 {
    a[0][0] * (a[1][1] * a[2][2] - a[1][2] * a[2][1]) - a[0][1] * (a[1][0] * a[2][2] - a[1][2] * a[2][0])
        + a[0][2] * (a[1][0] * a[2][1] - a[1][1] * a[2][0])
}

fn inverse_transpose3(a: &M3) -> Option<M3> {
    let d = det3(a);
    if d == 0.0 || !d.is_finite() {
        return None;
    }
    let c = |r0: usize, c0: usize, r1: usize, c1: usize| a[r0][c0] * a[r1][c1] - a[r0][c1] * a[r1][c0];
    let cof = [
        [c(1, 1, 2, 2), -c(1, 0, 2, 2), c(1, 0, 2, 1)],
        [-c(0, 1, 2, 2), c(0, 0, 2, 2), -c(0, 0, 2, 1)],
        [c(0, 1, 1, 2), -c(0, 0, 1, 2), c(0, 0, 1, 1)],
    ];
    Some(cof.map(|row| row.map(|v| v / d)))
}

fn mul3(a: &M3, b: &M3) -> M3 {
    let mut r = [[0.0; 3]; 3];
    for (i, row) in r.iter_mut().enumerate() {
        for (j, v) in row.iter_mut().enumerate() {
            *v = a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j];
        }
    }
    r
}

fn transpose3(a: &M3) -> M3 {
    [[a[0][0], a[1][0], a[2][0]], [a[0][1], a[1][1], a[2][1]], [a[0][2], a[1][2], a[2][2]]]
}

fn apply3(a: &M3, v: Vec3) -> Vec3 {
    Vec3::new(
        a[0][0] * v.x + a[0][1] * v.y + a[0][2] * v.z,
        a[1][0] * v.x + a[1][1] * v.y + a[1][2] * v.z,
        a[2][0] * v.x + a[2][1] * v.y + a[2][2] * v.z,
    )
}

/// The unit quaternion of a proper rotation matrix (Shepperd's method).
pub fn quat_from_rotation(r: &[[f32; 3]; 3]) -> Quat {
    let tr = r[0][0] + r[1][1] + r[2][2];
    let q = if tr > 0.0 {
        let s = (tr + 1.0).sqrt() * 2.0;
        Quat::new((r[2][1] - r[1][2]) / s, (r[0][2] - r[2][0]) / s, (r[1][0] - r[0][1]) / s, 0.25 * s)
    } else if r[0][0] > r[1][1] && r[0][0] > r[2][2] {
        let s = (1.0 + r[0][0] - r[1][1] - r[2][2]).max(0.0).sqrt() * 2.0;
        Quat::new(0.25 * s, (r[0][1] + r[1][0]) / s, (r[0][2] + r[2][0]) / s, (r[2][1] - r[1][2]) / s)
    } else if r[1][1] > r[2][2] {
        let s = (1.0 + r[1][1] - r[0][0] - r[2][2]).max(0.0).sqrt() * 2.0;
        Quat::new((r[0][1] + r[1][0]) / s, 0.25 * s, (r[1][2] + r[2][1]) / s, (r[0][2] - r[2][0]) / s)
    } else {
        let s = (1.0 + r[2][2] - r[0][0] - r[1][1]).max(0.0).sqrt() * 2.0;
        Quat::new((r[0][2] + r[2][0]) / s, (r[1][2] + r[2][1]) / s, 0.25 * s, (r[1][0] - r[0][1]) / s)
    };
    q.normalize()
}

/// An affine transform as translation, proper rotation and stretch (`M = T R S`, polar decomposition of the linear
/// part; a mirroring transform keeps its mirror in the stretch).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pose {
    /// Translation.
    pub translation: Vec3,
    /// Unit rotation.
    pub rotation: Quat,
    /// Symmetric stretch (scale and shear) applied before the rotation, row-major.
    pub stretch: [[f32; 3]; 3],
}

impl Pose {
    /// Decomposes a transform; a singular linear part keeps it whole in the stretch with no rotation.
    pub fn from_transform(t: &Transform) -> Self {
        let m = &t.m.m;
        let translation = Vec3::new(m[0][3], m[1][3], m[2][3]);
        let a = upper(&t.m);
        let sign = if det3(&a) < 0.0 { -1.0 } else { 1.0 };
        let mut q = a.map(|row| row.map(|v| v * sign));
        for _ in 0..POLAR_ITERATIONS {
            let Some(it) = inverse_transpose3(&q) else {
                return Self { translation, rotation: Quat::IDENTITY, stretch: a };
            };
            let mut next = q;
            let mut change = 0.0f32;
            for i in 0..3 {
                for j in 0..3 {
                    next[i][j] = 0.5 * (q[i][j] + it[i][j]);
                    change = change.max((next[i][j] - q[i][j]).abs());
                }
            }
            q = next;
            if change <= 1.0e-7 {
                break;
            }
        }
        let rotation = quat_from_rotation(&q);
        let r = upper(&rotation.to_mat4());
        let stretch = mul3(&transpose3(&r), &a);
        Self { translation, rotation, stretch }
    }

    /// Interpolates: translation and stretch linearly, rotation by slerp along the shorter arc.
    pub fn lerp(&self, o: &Self, t: f32) -> Self {
        let mut stretch = self.stretch;
        for (i, row) in stretch.iter_mut().enumerate() {
            for (j, v) in row.iter_mut().enumerate() {
                *v += (o.stretch[i][j] - *v) * t;
            }
        }
        Self {
            translation: self.translation + (o.translation - self.translation) * t,
            rotation: self.rotation.slerp(o.rotation, t),
            stretch,
        }
    }

    /// The transform `T R S` with its inverse built from the parts (`S^-1 R^T` and the turned-back translation),
    /// not by a general 4x4 inverse; `None` when the stretch is singular.
    pub fn transform(&self) -> Option<Transform> {
        let r = upper(&self.rotation.to_mat4());
        let s_inv = transpose3(&inverse_transpose3(&self.stretch)?);
        let l_inv = mul3(&s_inv, &transpose3(&r));
        let t = apply3(&l_inv, self.translation);
        let inv = Mat4::from_rows([
            [l_inv[0][0], l_inv[0][1], l_inv[0][2], -t.x],
            [l_inv[1][0], l_inv[1][1], l_inv[1][2], -t.y],
            [l_inv[2][0], l_inv[2][1], l_inv[2][2], -t.z],
            [0.0, 0.0, 0.0, 1.0],
        ]);
        let m = self.matrix();
        let finite = m.m.iter().chain(inv.m.iter()).all(|row| row.iter().all(|v| v.is_finite()));
        finite.then(|| Transform::from_parts(m, inv))
    }

    /// The local-to-world matrix `T R S`.
    pub fn matrix(&self) -> Mat4 {
        let l = mul3(&upper(&self.rotation.to_mat4()), &self.stretch);
        let t = self.translation;
        Mat4::from_rows([
            [l[0][0], l[0][1], l[0][2], t.x],
            [l[1][0], l[1][1], l[1][2], t.y],
            [l[2][0], l[2][1], l[2][2], t.z],
            [0.0, 0.0, 0.0, 1.0],
        ])
    }
}

/// Transforms keyed evenly across the open shutter, from time 0 (the first key) to time 1 (the last).
#[derive(Clone, Debug, PartialEq)]
pub struct MotionPath {
    keys: Vec<Transform>,
    poses: Vec<Pose>,
}

impl MotionPath {
    /// A path through `keys`; `None` with fewer than two keys.
    pub fn new(keys: &[Transform]) -> Option<Self> {
        (keys.len() >= 2).then(|| Self { keys: keys.to_vec(), poses: keys.iter().map(Pose::from_transform).collect() })
    }

    /// The keys as given.
    pub fn keys(&self) -> &[Transform] {
        &self.keys
    }

    fn segment(&self, time: f32) -> (usize, f32) {
        let n = self.poses.len() - 1;
        let x = if time.is_finite() { time.clamp(0.0, 1.0) * n as f32 } else { 0.0 };
        let i = (x.floor() as usize).min(n - 1);
        (i, x - i as f32)
    }

    /// The local-to-world matrix at shutter time `time` (clamped to 0..1).
    pub fn matrix_at(&self, time: f32) -> Mat4 {
        let (i, f) = self.segment(time);
        self.poses[i].lerp(&self.poses[i + 1], f).matrix()
    }

    /// The transform at shutter time `time` (clamped to 0..1); the nearer key where the blend is singular.
    pub fn at(&self, time: f32) -> Transform {
        let (i, f) = self.segment(time);
        self.poses[i].lerp(&self.poses[i + 1], f).transform().unwrap_or(self.keys[if f < 0.5 { i } else { i + 1 }])
    }

    /// World bounds of the box `local` over the whole motion: boxes at substeps of every key interval, padded by the
    /// most a point can leave the straight line between substeps (rotation sagitta and the stretch's turning).
    pub fn bounds(&self, local: &Aabb) -> Aabb {
        if local.is_empty() {
            return Aabb::EMPTY;
        }
        let corners: Vec<Vec3> = (0..8).map(|k| local.corner(k)).collect();
        let mut out = Aabb::EMPTY;
        for w in self.poses.windows(2) {
            let (a, b) = (&w[0], &w[1]);
            let d = a.rotation.dot(b.rotation).abs().min(1.0);
            let step = 2.0 * d.acos() / BOUND_SUBSTEPS as f32;
            let mut ds = b.stretch;
            for (i, row) in ds.iter_mut().enumerate() {
                for (j, v) in row.iter_mut().enumerate() {
                    *v -= a.stretch[i][j];
                }
            }
            let mut radius = 0.0f32;
            let mut turn = 0.0f32;
            for c in &corners {
                radius = radius.max(apply3(&a.stretch, *c).length()).max(apply3(&b.stretch, *c).length());
                turn = turn.max(apply3(&ds, *c).length() / BOUND_SUBSTEPS as f32);
            }
            let pad = (step * step * radius + 2.0 * step * turn) / 8.0;
            let mut seg = Aabb::EMPTY;
            for s in 0..=BOUND_SUBSTEPS {
                let m = a.lerp(b, s as f32 / BOUND_SUBSTEPS as f32).matrix();
                seg = seg.union(&Transform::from_parts(m, Mat4::IDENTITY).aabb(local));
            }
            let slop = 1.0e-6 * (seg.diagonal().length() + seg.min.abs().max_element().max(seg.max.abs().max_element()));
            out = out.union(&seg.expand(pad + slop));
        }
        out
    }
}
