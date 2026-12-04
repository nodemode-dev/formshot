use crate::error::{CoreError, Result};
use core::ops::Mul;

/// Pi.
pub const PI: f32 = core::f32::consts::PI;
/// Two pi.
pub const TWO_PI: f32 = 2.0 * core::f32::consts::PI;
/// Half pi.
pub const HALF_PI: f32 = core::f32::consts::FRAC_PI_2;
/// Quarter pi.
pub const QUARTER_PI: f32 = core::f32::consts::FRAC_PI_4;
/// One over pi.
pub const INV_PI: f32 = core::f32::consts::FRAC_1_PI;
/// One over two pi.
pub const INV_2PI: f32 = 0.5 * core::f32::consts::FRAC_1_PI;
/// One over four pi.
pub const INV_4PI: f32 = 0.25 * core::f32::consts::FRAC_1_PI;
/// Largest f32 strictly below one.
pub const ONE_MINUS_EPSILON: f32 = 1.0 - f32::EPSILON * 0.5;

/// Linear interpolation `a + (b - a) * t`.
#[inline]
pub fn lerp(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t
}

/// Clamps `v` to `[lo, hi]`; NaN maps to `lo`.
#[inline]
pub fn clamp(v: f32, lo: f32, hi: f32) -> f32 {
    if v >= lo {
        if v <= hi {
            v
        } else {
            hi
        }
    } else {
        lo
    }
}

/// Clamps `v` to `[0, 1]`; NaN maps to 0.
#[inline]
pub fn saturate(v: f32) -> f32 {
    clamp(v, 0.0, 1.0)
}

/// Square root that returns 0 for negative input.
#[inline]
pub fn safe_sqrt(v: f32) -> f32 {
    v.max(0.0).sqrt()
}

/// Arc cosine with the argument clamped to `[-1, 1]`.
#[inline]
pub fn safe_acos(v: f32) -> f32 {
    clamp(v, -1.0, 1.0).acos()
}

/// Arc sine with the argument clamped to `[-1, 1]`.
#[inline]
pub fn safe_asin(v: f32) -> f32 {
    clamp(v, -1.0, 1.0).asin()
}

/// Degrees to radians.
#[inline]
pub fn radians(deg: f32) -> f32 {
    deg * (PI / 180.0)
}

/// Radians to degrees.
#[inline]
pub fn degrees(rad: f32) -> f32 {
    rad * (180.0 / PI)
}

/// Smooth Hermite step between `e0` and `e1`.
#[inline]
pub fn smoothstep(e0: f32, e1: f32, x: f32) -> f32 {
    let t = saturate((x - e0) / (e1 - e0));
    t * t * (3.0 - 2.0 * t)
}

/// Conservative floating point error bound `n * eps / (1 - n * eps)` with eps = half ULP of one.
#[inline]
pub fn gamma(n: i32) -> f32 {
    let e = n as f32 * f32::EPSILON * 0.5;
    e / (1.0 - e)
}

/// Two-component f32 vector.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Vec2 {
    pub x: f32,
    pub y: f32,
}

/// Three-component f32 vector (positions, directions, normals; never colour).
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Vec3 {
    pub x: f32,
    pub y: f32,
    pub z: f32,
}

/// Four-component f32 vector.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Vec4 {
    pub x: f32,
    pub y: f32,
    pub z: f32,
    pub w: f32,
}

componentwise!(Vec2 { x, y });
componentwise!(Vec3 { x, y, z });
componentwise!(Vec4 { x, y, z, w });
vector_ops!(Vec2 { x, y });
vector_ops!(Vec3 { x, y, z });
vector_ops!(Vec4 { x, y, z, w });
indexable!(Vec2, 2 { 0 => x, 1 => y });
indexable!(Vec3, 3 { 0 => x, 1 => y, 2 => z });
indexable!(Vec4, 4 { 0 => x, 1 => y, 2 => z, 3 => w });

impl Vec2 {
    /// All zeros.
    pub const ZERO: Self = Self::splat(0.0);
    /// All ones.
    pub const ONE: Self = Self::splat(1.0);

    /// Builds a vector.
    #[inline]
    pub const fn new(x: f32, y: f32) -> Self {
        Self { x, y }
    }

    /// 2D cross product (z of the 3D cross).
    #[inline]
    pub fn perp_dot(self, o: Self) -> f32 {
        self.x * o.y - self.y * o.x
    }

    /// Extends to a Vec3.
    #[inline]
    pub const fn extend(self, z: f32) -> Vec3 {
        Vec3::new(self.x, self.y, z)
    }
}

impl Vec3 {
    /// All zeros.
    pub const ZERO: Self = Self::splat(0.0);
    /// All ones.
    pub const ONE: Self = Self::splat(1.0);
    /// Unit X.
    pub const X: Self = Self::new(1.0, 0.0, 0.0);
    /// Unit Y (world up).
    pub const Y: Self = Self::new(0.0, 1.0, 0.0);
    /// Unit Z.
    pub const Z: Self = Self::new(0.0, 0.0, 1.0);

    /// Builds a vector.
    #[inline]
    pub const fn new(x: f32, y: f32, z: f32) -> Self {
        Self { x, y, z }
    }

    /// Cross product (right-handed).
    #[inline]
    pub fn cross(self, o: Self) -> Self {
        Self::new(
            self.y * o.z - self.z * o.y,
            self.z * o.x - self.x * o.z,
            self.x * o.y - self.y * o.x,
        )
    }

    /// Index of the component with the largest magnitude.
    #[inline]
    pub fn max_dimension(self) -> usize {
        let a = self.abs();
        if a.x > a.y {
            if a.x > a.z {
                0
            } else {
                2
            }
        } else if a.y > a.z {
            1
        } else {
            2
        }
    }

    /// Reorders components by index.
    #[inline]
    pub fn permute(self, x: usize, y: usize, z: usize) -> Self {
        Self::new(self[x], self[y], self[z])
    }

    /// Mirror of `self` about normal `n` (both pointing away from the surface).
    #[inline]
    pub fn reflect(self, n: Self) -> Self {
        n * (2.0 * self.dot(n)) - self
    }

    /// Returns `self` flipped to lie in the hemisphere of `reference`.
    #[inline]
    pub fn face_forward(self, reference: Self) -> Self {
        if self.dot(reference) < 0.0 {
            -self
        } else {
            self
        }
    }

    /// Extends to a Vec4.
    #[inline]
    pub const fn extend(self, w: f32) -> Vec4 {
        Vec4::new(self.x, self.y, self.z, w)
    }

    /// Drops z.
    #[inline]
    pub const fn truncate(self) -> Vec2 {
        Vec2::new(self.x, self.y)
    }
}

impl Vec4 {
    /// All zeros.
    pub const ZERO: Self = Self::splat(0.0);
    /// All ones.
    pub const ONE: Self = Self::splat(1.0);

    /// Builds a vector.
    #[inline]
    pub const fn new(x: f32, y: f32, z: f32, w: f32) -> Self {
        Self { x, y, z, w }
    }

    /// Drops w.
    #[inline]
    pub const fn truncate(self) -> Vec3 {
        Vec3::new(self.x, self.y, self.z)
    }
}

/// Unit direction from spherical angles in a local frame where +Z is the pole.
#[inline]
pub fn spherical_direction(sin_theta: f32, cos_theta: f32, phi: f32) -> Vec3 {
    let st = clamp(sin_theta, -1.0, 1.0);
    Vec3::new(st * phi.cos(), st * phi.sin(), clamp(cos_theta, -1.0, 1.0))
}

/// Polar angle of a unit vector measured from +Z.
#[inline]
pub fn spherical_theta(v: Vec3) -> f32 {
    safe_acos(v.z)
}

/// Azimuth of a vector around +Z from +X, in `[0, 2pi)`.
#[inline]
pub fn spherical_phi(v: Vec3) -> f32 {
    let p = v.y.atan2(v.x);
    if p < 0.0 {
        p + TWO_PI
    } else {
        p
    }
}

/// Lat-long texture coordinate of a world direction (Y up): u = 0.5 + atan2(x, -z) / 2pi, v = acos(y) / pi.
#[inline]
pub fn equirect_uv_from_dir(d: Vec3) -> Vec2 {
    let u = 0.5 + d.x.atan2(-d.z) * INV_2PI;
    let v = safe_acos(d.y) * INV_PI;
    Vec2::new(u - u.floor(), v)
}

/// World direction (Y up) from a lat-long texture coordinate; inverse of `equirect_uv_from_dir`.
#[inline]
pub fn dir_from_equirect_uv(uv: Vec2) -> Vec3 {
    let phi = (uv.x - 0.5) * TWO_PI;
    let theta = uv.y * PI;
    let st = theta.sin();
    Vec3::new(st * phi.sin(), theta.cos(), -st * phi.cos())
}

/// Orthonormal frame; `n` maps to local +Z, `t` to +X, `b` to +Y.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Frame {
    pub t: Vec3,
    pub b: Vec3,
    pub n: Vec3,
}

/// Two unit tangents completing a right-handed basis `(t, b, n)` for unit `n`.
#[inline]
pub fn orthonormal_basis(n: Vec3) -> (Vec3, Vec3) {
    let sign = 1.0f32.copysign(n.z);
    let a = -1.0 / (sign + n.z);
    let b = n.x * n.y * a;
    let t = Vec3::new(1.0 + sign * n.x * n.x * a, sign * b, -sign * n.x);
    let bt = Vec3::new(b, sign + n.y * n.y * a, -n.y);
    (t, bt)
}

impl Frame {
    /// Frame around a unit normal with arbitrary but continuous tangents.
    #[inline]
    pub fn from_normal(n: Vec3) -> Self {
        let (t, b) = orthonormal_basis(n);
        Self { t, b, n }
    }

    /// Frame around a unit normal with the tangent Gram-Schmidt aligned to `tangent`.
    #[inline]
    pub fn from_normal_tangent(n: Vec3, tangent: Vec3) -> Self {
        match (tangent - n * n.dot(tangent)).try_normalize() {
            Some(t) => Self { t, b: n.cross(t), n },
            None => Self::from_normal(n),
        }
    }

    /// World vector to local coordinates.
    #[inline]
    pub fn to_local(&self, v: Vec3) -> Vec3 {
        Vec3::new(v.dot(self.t), v.dot(self.b), v.dot(self.n))
    }

    /// Local coordinates to a world vector.
    #[inline]
    pub fn to_world(&self, v: Vec3) -> Vec3 {
        self.t * v.x + self.b * v.y + self.n * v.z
    }
}

/// Unit quaternion rotation `(x, y, z, w)` with `w` the scalar part (glTF order).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Quat {
    pub x: f32,
    pub y: f32,
    pub z: f32,
    pub w: f32,
}

impl Default for Quat {
    fn default() -> Self {
        Self::IDENTITY
    }
}

impl Quat {
    /// No rotation.
    pub const IDENTITY: Self = Self { x: 0.0, y: 0.0, z: 0.0, w: 1.0 };

    /// Builds a quaternion from raw components.
    #[inline]
    pub const fn new(x: f32, y: f32, z: f32, w: f32) -> Self {
        Self { x, y, z, w }
    }

    /// Rotation of `angle` radians about `axis` (normalised internally; zero axis gives identity).
    pub fn from_axis_angle(axis: Vec3, angle: f32) -> Self {
        match axis.try_normalize() {
            Some(a) => {
                let (s, c) = (angle * 0.5).sin_cos();
                Self::new(a.x * s, a.y * s, a.z * s, c)
            }
            None => Self::IDENTITY,
        }
    }

    /// Rotation applying X, then Y, then Z about the fixed world axes (radians).
    pub fn from_euler_xyz(x: f32, y: f32, z: f32) -> Self {
        Self::from_axis_angle(Vec3::Z, z) * Self::from_axis_angle(Vec3::Y, y) * Self::from_axis_angle(Vec3::X, x)
    }

    /// Four-component dot product.
    #[inline]
    pub fn dot(self, o: Self) -> f32 {
        self.x * o.x + self.y * o.y + self.z * o.z + self.w * o.w
    }

    /// Unit quaternion, or identity for a degenerate input.
    pub fn normalize(self) -> Self {
        let l = self.dot(self).sqrt();
        if l > 0.0 && l.is_finite() {
            Self::new(self.x / l, self.y / l, self.z / l, self.w / l)
        } else {
            Self::IDENTITY
        }
    }

    /// Conjugate (the inverse of a unit quaternion).
    #[inline]
    pub fn conjugate(self) -> Self {
        Self::new(-self.x, -self.y, -self.z, self.w)
    }

    /// Rotates a vector.
    #[inline]
    pub fn rotate(self, v: Vec3) -> Vec3 {
        let q = Vec3::new(self.x, self.y, self.z);
        let t = q.cross(v) * 2.0;
        v + t * self.w + q.cross(t)
    }

    /// Spherical interpolation along the shorter arc.
    pub fn slerp(self, o: Self, t: f32) -> Self {
        let mut d = self.dot(o);
        let o = if d < 0.0 {
            d = -d;
            Self::new(-o.x, -o.y, -o.z, -o.w)
        } else {
            o
        };
        let (a, b) = if d > 0.9995 {
            (1.0 - t, t)
        } else {
            let th = safe_acos(d);
            let s = th.sin();
            (((1.0 - t) * th).sin() / s, (t * th).sin() / s)
        };
        Self::new(
            self.x * a + o.x * b,
            self.y * a + o.y * b,
            self.z * a + o.z * b,
            self.w * a + o.w * b,
        )
        .normalize()
    }

    /// Rotation matrix.
    pub fn to_mat4(self) -> Mat4 {
        let q = self.normalize();
        let (x, y, z, w) = (q.x, q.y, q.z, q.w);
        Mat4::from_rows([
            [1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - z * w), 2.0 * (x * z + y * w), 0.0],
            [2.0 * (x * y + z * w), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - x * w), 0.0],
            [2.0 * (x * z - y * w), 2.0 * (y * z + x * w), 1.0 - 2.0 * (x * x + y * y), 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ])
    }
}

impl Mul for Quat {
    type Output = Self;
    #[inline]
    fn mul(self, o: Self) -> Self {
        Self::new(
            self.w * o.x + self.x * o.w + self.y * o.z - self.z * o.y,
            self.w * o.y - self.x * o.z + self.y * o.w + self.z * o.x,
            self.w * o.z + self.x * o.y - self.y * o.x + self.z * o.w,
            self.w * o.w - self.x * o.x - self.y * o.y - self.z * o.z,
        )
    }
}

/// 4x4 f32 matrix stored row-major as `m[row][col]`, acting on column vectors (`p' = M p`), translation in column 3.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Mat4 {
    pub m: [[f32; 4]; 4],
}

impl Default for Mat4 {
    fn default() -> Self {
        Self::IDENTITY
    }
}

impl Mat4 {
    /// Identity matrix.
    pub const IDENTITY: Self = Self {
        m: [[1.0, 0.0, 0.0, 0.0], [0.0, 1.0, 0.0, 0.0], [0.0, 0.0, 1.0, 0.0], [0.0, 0.0, 0.0, 1.0]],
    };

    /// Builds from rows.
    #[inline]
    pub const fn from_rows(m: [[f32; 4]; 4]) -> Self {
        Self { m }
    }

    /// Builds from columns.
    pub fn from_cols(c: [[f32; 4]; 4]) -> Self {
        Self { m: c }.transpose()
    }

    /// Builds from 16 values in row-major order.
    pub fn from_rows_array(a: &[f32; 16]) -> Self {
        let mut m = [[0.0; 4]; 4];
        for (i, v) in a.iter().enumerate() {
            m[i / 4][i % 4] = *v;
        }
        Self { m }
    }

    /// Builds from 16 values in column-major order (glTF layout).
    pub fn from_cols_array(a: &[f32; 16]) -> Self {
        Self::from_rows_array(a).transpose()
    }

    /// 16 values in row-major order.
    pub fn to_rows_array(&self) -> [f32; 16] {
        let mut a = [0.0; 16];
        for (i, v) in a.iter_mut().enumerate() {
            *v = self.m[i / 4][i % 4];
        }
        a
    }

    /// 16 values in column-major order (glTF layout).
    pub fn to_cols_array(&self) -> [f32; 16] {
        self.transpose().to_rows_array()
    }

    /// Translation matrix.
    pub fn translation(t: Vec3) -> Self {
        Self::from_rows([[1.0, 0.0, 0.0, t.x], [0.0, 1.0, 0.0, t.y], [0.0, 0.0, 1.0, t.z], [0.0, 0.0, 0.0, 1.0]])
    }

    /// Scale matrix.
    pub fn scale(s: Vec3) -> Self {
        Self::from_rows([[s.x, 0.0, 0.0, 0.0], [0.0, s.y, 0.0, 0.0], [0.0, 0.0, s.z, 0.0], [0.0, 0.0, 0.0, 1.0]])
    }

    /// Counter-clockwise rotation about +X (radians).
    pub fn rotation_x(a: f32) -> Self {
        let (s, c) = a.sin_cos();
        Self::from_rows([[1.0, 0.0, 0.0, 0.0], [0.0, c, -s, 0.0], [0.0, s, c, 0.0], [0.0, 0.0, 0.0, 1.0]])
    }

    /// Counter-clockwise rotation about +Y (radians).
    pub fn rotation_y(a: f32) -> Self {
        let (s, c) = a.sin_cos();
        Self::from_rows([[c, 0.0, s, 0.0], [0.0, 1.0, 0.0, 0.0], [-s, 0.0, c, 0.0], [0.0, 0.0, 0.0, 1.0]])
    }

    /// Counter-clockwise rotation about +Z (radians).
    pub fn rotation_z(a: f32) -> Self {
        let (s, c) = a.sin_cos();
        Self::from_rows([[c, -s, 0.0, 0.0], [s, c, 0.0, 0.0], [0.0, 0.0, 1.0, 0.0], [0.0, 0.0, 0.0, 1.0]])
    }

    /// Rotation about an arbitrary axis (radians).
    pub fn rotation_axis(axis: Vec3, a: f32) -> Self {
        Quat::from_axis_angle(axis, a).to_mat4()
    }

    /// Translation times rotation times scale.
    pub fn from_trs(t: Vec3, r: Quat, s: Vec3) -> Self {
        Self::translation(t) * r.to_mat4() * Self::scale(s)
    }

    /// Right-handed perspective projection to clip space with depth in `[0, 1]`.
    pub fn perspective(fov_y: f32, aspect: f32, near: f32, far: f32) -> Self {
        let f = 1.0 / (fov_y * 0.5).tan();
        let r = far / (near - far);
        Self::from_rows([
            [f / aspect, 0.0, 0.0, 0.0],
            [0.0, f, 0.0, 0.0],
            [0.0, 0.0, r, r * near],
            [0.0, 0.0, -1.0, 0.0],
        ])
    }

    /// Row `i`.
    #[inline]
    pub fn row(&self, i: usize) -> Vec4 {
        Vec4::from_array(self.m[i])
    }

    /// Column `j`.
    #[inline]
    pub fn col(&self, j: usize) -> Vec4 {
        Vec4::new(self.m[0][j], self.m[1][j], self.m[2][j], self.m[3][j])
    }

    /// Transpose.
    pub fn transpose(&self) -> Self {
        let mut t = [[0.0; 4]; 4];
        for (i, row) in t.iter_mut().enumerate() {
            for (j, v) in row.iter_mut().enumerate() {
                *v = self.m[j][i];
            }
        }
        Self { m: t }
    }

    fn to_f64(self) -> [f64; 16] {
        let mut a = [0.0f64; 16];
        for (i, v) in a.iter_mut().enumerate() {
            *v = self.m[i / 4][i % 4] as f64;
        }
        a
    }

    /// Determinant (computed in f64).
    pub fn determinant(&self) -> f32 {
        cofactors(&self.to_f64()).1 as f32
    }

    /// General inverse computed in f64, or `None` when singular or not finite.
    pub fn inverse(&self) -> Option<Self> {
        let (c, det) = cofactors(&self.to_f64());
        if !det.is_finite() || det.abs() < 1e-30 {
            return None;
        }
        let r = 1.0 / det;
        let mut m = [[0.0f32; 4]; 4];
        for (i, row) in m.iter_mut().enumerate() {
            for (j, v) in row.iter_mut().enumerate() {
                *v = (c[i * 4 + j] * r) as f32;
            }
        }
        let out = Self { m };
        if out.m.iter().flatten().all(|v| v.is_finite()) {
            Some(out)
        } else {
            None
        }
    }

    /// Transforms a point (w = 1) assuming an affine matrix.
    #[inline]
    pub fn transform_point(&self, p: Vec3) -> Vec3 {
        let m = &self.m;
        Vec3::new(
            m[0][0] * p.x + m[0][1] * p.y + m[0][2] * p.z + m[0][3],
            m[1][0] * p.x + m[1][1] * p.y + m[1][2] * p.z + m[1][3],
            m[2][0] * p.x + m[2][1] * p.y + m[2][2] * p.z + m[2][3],
        )
    }

    /// Transforms a point (w = 1) and divides by the resulting w.
    pub fn project_point(&self, p: Vec3) -> Vec3 {
        let v = *self * p.extend(1.0);
        if v.w != 0.0 {
            v.truncate() / v.w
        } else {
            v.truncate()
        }
    }

    /// Transforms a direction (w = 0).
    #[inline]
    pub fn transform_vector(&self, v: Vec3) -> Vec3 {
        let m = &self.m;
        Vec3::new(
            m[0][0] * v.x + m[0][1] * v.y + m[0][2] * v.z,
            m[1][0] * v.x + m[1][1] * v.y + m[1][2] * v.z,
            m[2][0] * v.x + m[2][1] * v.y + m[2][2] * v.z,
        )
    }

    /// Transforms by the transpose of the upper 3x3 (used with an inverse to map normals).
    #[inline]
    pub fn transform_vector_transposed(&self, v: Vec3) -> Vec3 {
        let m = &self.m;
        Vec3::new(
            m[0][0] * v.x + m[1][0] * v.y + m[2][0] * v.z,
            m[0][1] * v.x + m[1][1] * v.y + m[2][1] * v.z,
            m[0][2] * v.x + m[1][2] * v.y + m[2][2] * v.z,
        )
    }

    /// True when every element is within `eps` of `o`.
    pub fn approx_eq(&self, o: &Self, eps: f32) -> bool {
        self.m.iter().flatten().zip(o.m.iter().flatten()).all(|(a, b)| (a - b).abs() <= eps)
    }
}

fn cofactors(a: &[f64; 16]) -> ([f64; 16], f64) {
    let s0 = a[0] * a[5] - a[4] * a[1];
    let s1 = a[0] * a[6] - a[4] * a[2];
    let s2 = a[0] * a[7] - a[4] * a[3];
    let s3 = a[1] * a[6] - a[5] * a[2];
    let s4 = a[1] * a[7] - a[5] * a[3];
    let s5 = a[2] * a[7] - a[6] * a[3];
    let c5 = a[10] * a[15] - a[14] * a[11];
    let c4 = a[9] * a[15] - a[13] * a[11];
    let c3 = a[9] * a[14] - a[13] * a[10];
    let c2 = a[8] * a[15] - a[12] * a[11];
    let c1 = a[8] * a[14] - a[12] * a[10];
    let c0 = a[8] * a[13] - a[12] * a[9];
    let det = s0 * c5 - s1 * c4 + s2 * c3 + s3 * c2 - s4 * c1 + s5 * c0;
    let b = [
        a[5] * c5 - a[6] * c4 + a[7] * c3,
        -a[1] * c5 + a[2] * c4 - a[3] * c3,
        a[13] * s5 - a[14] * s4 + a[15] * s3,
        -a[9] * s5 + a[10] * s4 - a[11] * s3,
        -a[4] * c5 + a[6] * c2 - a[7] * c1,
        a[0] * c5 - a[2] * c2 + a[3] * c1,
        -a[12] * s5 + a[14] * s2 - a[15] * s1,
        a[8] * s5 - a[10] * s2 + a[11] * s1,
        a[4] * c4 - a[5] * c2 + a[7] * c0,
        -a[0] * c4 + a[1] * c2 - a[3] * c0,
        a[12] * s4 - a[13] * s2 + a[15] * s0,
        -a[8] * s4 + a[9] * s2 - a[11] * s0,
        -a[4] * c3 + a[5] * c1 - a[6] * c0,
        a[0] * c3 - a[1] * c1 + a[2] * c0,
        -a[12] * s3 + a[13] * s1 - a[14] * s0,
        a[8] * s3 - a[9] * s1 + a[10] * s0,
    ];
    (b, det)
}

impl Mul for Mat4 {
    type Output = Self;
    fn mul(self, o: Self) -> Self {
        let mut r = [[0.0f32; 4]; 4];
        for (i, row) in r.iter_mut().enumerate() {
            for (j, v) in row.iter_mut().enumerate() {
                *v = self.m[i][0] * o.m[0][j] + self.m[i][1] * o.m[1][j] + self.m[i][2] * o.m[2][j] + self.m[i][3] * o.m[3][j];
            }
        }
        Self { m: r }
    }
}

impl Mul<Vec4> for Mat4 {
    type Output = Vec4;
    #[inline]
    fn mul(self, v: Vec4) -> Vec4 {
        Vec4::new(self.row(0).dot(v), self.row(1).dot(v), self.row(2).dot(v), self.row(3).dot(v))
    }
}

/// Affine transform holding its matrix and inverse; `m` maps local to world.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Transform {
    pub m: Mat4,
    pub inv: Mat4,
}

impl Default for Transform {
    fn default() -> Self {
        Self::IDENTITY
    }
}

impl Transform {
    /// Identity transform.
    pub const IDENTITY: Self = Self { m: Mat4::IDENTITY, inv: Mat4::IDENTITY };

    /// Wraps a matrix, computing its inverse; fails when singular.
    pub fn from_matrix(m: Mat4) -> Result<Self> {
        m.inverse().map(|inv| Self { m, inv }).ok_or(CoreError::SingularMatrix)
    }

    /// Wraps a matrix and an inverse the caller guarantees to match.
    #[inline]
    pub const fn from_parts(m: Mat4, inv: Mat4) -> Self {
        Self { m, inv }
    }

    /// Translation.
    pub fn translate(t: Vec3) -> Self {
        Self { m: Mat4::translation(t), inv: Mat4::translation(-t) }
    }

    /// Non-uniform scale; fails when any factor is zero or not finite.
    pub fn scale(s: Vec3) -> Result<Self> {
        if s.x == 0.0 || s.y == 0.0 || s.z == 0.0 || !s.is_finite() {
            return Err(CoreError::SingularMatrix);
        }
        Ok(Self { m: Mat4::scale(s), inv: Mat4::scale(s.recip()) })
    }

    /// Rotation by a quaternion.
    pub fn rotate(q: Quat) -> Self {
        let m = q.to_mat4();
        Self { m, inv: m.transpose() }
    }

    /// Rotation about an axis (radians).
    pub fn rotate_axis(axis: Vec3, angle: f32) -> Self {
        Self::rotate(Quat::from_axis_angle(axis, angle))
    }

    /// Rotation about +X (radians).
    pub fn rotate_x(a: f32) -> Self {
        let m = Mat4::rotation_x(a);
        Self { m, inv: m.transpose() }
    }

    /// Rotation about +Y (radians).
    pub fn rotate_y(a: f32) -> Self {
        let m = Mat4::rotation_y(a);
        Self { m, inv: m.transpose() }
    }

    /// Rotation about +Z (radians).
    pub fn rotate_z(a: f32) -> Self {
        let m = Mat4::rotation_z(a);
        Self { m, inv: m.transpose() }
    }

    /// Translation times rotation times scale with an analytic inverse; fails on a zero scale.
    pub fn from_trs(t: Vec3, r: Quat, s: Vec3) -> Result<Self> {
        let sc = Self::scale(s)?;
        let ro = Self::rotate(r.normalize());
        Ok(Self::translate(t).compose(&ro).compose(&sc))
    }

    /// Camera-to-world transform at `eye` looking at `target`; the camera looks down its -Z with +Y up.
    pub fn look_at(eye: Vec3, target: Vec3, up: Vec3) -> Result<Self> {
        let z = (eye - target).try_normalize().ok_or(CoreError::Degenerate("look_at eye equals target"))?;
        let x = match up.cross(z).try_normalize() {
            Some(x) => x,
            None => {
                let alt = if z.y.abs() < 0.9 { Vec3::Y } else { Vec3::Z };
                alt.cross(z).normalize()
            }
        };
        let y = z.cross(x);
        let m = Mat4::from_rows([
            [x.x, y.x, z.x, eye.x],
            [x.y, y.y, z.y, eye.y],
            [x.z, y.z, z.z, eye.z],
            [0.0, 0.0, 0.0, 1.0],
        ]);
        let inv = Mat4::from_rows([
            [x.x, x.y, x.z, -x.dot(eye)],
            [y.x, y.y, y.z, -y.dot(eye)],
            [z.x, z.y, z.z, -z.dot(eye)],
            [0.0, 0.0, 0.0, 1.0],
        ]);
        Ok(Self { m, inv })
    }

    /// `self * inner`: applies `inner` first, then `self`.
    pub fn compose(&self, inner: &Transform) -> Self {
        Self { m: self.m * inner.m, inv: inner.inv * self.inv }
    }

    /// Inverse transform (swaps matrix and inverse).
    #[inline]
    pub fn inverse(&self) -> Self {
        Self { m: self.inv, inv: self.m }
    }

    /// Transforms a point.
    #[inline]
    pub fn point(&self, p: Vec3) -> Vec3 {
        self.m.transform_point(p)
    }

    /// Transforms a direction.
    #[inline]
    pub fn vector(&self, v: Vec3) -> Vec3 {
        self.m.transform_vector(v)
    }

    /// Transforms a normal by the inverse transpose; the result is not normalised.
    #[inline]
    pub fn normal(&self, n: Vec3) -> Vec3 {
        self.inv.transform_vector_transposed(n)
    }

    /// Transforms a ray; the direction is not renormalised so `tmin`/`tmax` stay valid.
    #[inline]
    pub fn ray(&self, r: &Ray) -> Ray {
        Ray { origin: self.point(r.origin), direction: self.vector(r.direction), tmin: r.tmin, tmax: r.tmax, time: r.time }
    }

    /// Tight bounds of a transformed box; an empty box stays empty.
    pub fn aabb(&self, b: &Aabb) -> Aabb {
        if b.is_empty() {
            return Aabb::EMPTY;
        }
        let m = &self.m.m;
        let mut lo = [m[0][3], m[1][3], m[2][3]];
        let mut hi = lo;
        let bmin = b.min.to_array();
        let bmax = b.max.to_array();
        for i in 0..3 {
            for j in 0..3 {
                let a = m[i][j] * bmin[j];
                let c = m[i][j] * bmax[j];
                lo[i] += a.min(c);
                hi[i] += a.max(c);
            }
        }
        Aabb { min: Vec3::from_array(lo), max: Vec3::from_array(hi) }
    }

    /// True when the matrix flips handedness (negative determinant).
    pub fn swaps_handedness(&self) -> bool {
        let m = &self.m.m;
        let det = m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
            + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0]);
        det < 0.0
    }

    /// True when the matrix is exactly the identity.
    pub fn is_identity(&self) -> bool {
        self.m == Mat4::IDENTITY
    }
}

impl Mul for Transform {
    type Output = Self;
    #[inline]
    fn mul(self, o: Self) -> Self {
        self.compose(&o)
    }
}

/// Absolute part of the ray-origin offset, in metres.
pub const RAY_OFFSET_ABS: f32 = 1.0e-6;
/// Relative part of the ray-origin offset, times the largest coordinate magnitude.
pub const RAY_OFFSET_REL: f32 = 1.0 / 65536.0;

/// Moves a surface point off the surface along the geometric normal, to the side `dir` leaves on.
#[inline]
pub fn offset_ray_origin(p: Vec3, ng: Vec3, dir: Vec3) -> Vec3 {
    let d = RAY_OFFSET_ABS + RAY_OFFSET_REL * p.abs().max_element();
    let n = if ng.dot(dir) < 0.0 { -ng } else { ng };
    p + n * d
}

/// Ray with a parametric interval `[tmin, tmax]` and a time within the shutter.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Ray {
    pub origin: Vec3,
    pub direction: Vec3,
    pub tmin: f32,
    pub tmax: f32,
    /// Time across the open shutter in [0, 1); only moving geometry and a moving camera read it. 0 by default.
    pub time: f32,
}

impl Ray {
    /// Ray over `[0, inf)`.
    #[inline]
    pub fn new(origin: Vec3, direction: Vec3) -> Self {
        Self { origin, direction, tmin: 0.0, tmax: f32::INFINITY, time: 0.0 }
    }

    /// Ray over `[tmin, tmax]`.
    #[inline]
    pub fn with_range(origin: Vec3, direction: Vec3, tmin: f32, tmax: f32) -> Self {
        Self { origin, direction, tmin, tmax, time: 0.0 }
    }

    /// The same ray at shutter time `time`.
    #[inline]
    pub fn at_time(self, time: f32) -> Self {
        Self { time, ..self }
    }

    /// Ray leaving surface point `p` (geometric normal `ng`) along `dir`, origin offset off the surface.
    #[inline]
    pub fn spawn(p: Vec3, ng: Vec3, dir: Vec3) -> Self {
        Self::new(offset_ray_origin(p, ng, dir), dir)
    }

    /// Unit-direction shadow ray from surface point `p` toward `target`, stopping just short of it.
    pub fn spawn_to(p: Vec3, ng: Vec3, target: Vec3) -> Self {
        let o = offset_ray_origin(p, ng, target - p);
        let d = target - o;
        let len = d.length();
        if len > 0.0 && len.is_finite() {
            let shrink = RAY_OFFSET_ABS + RAY_OFFSET_REL * target.abs().max_element();
            Self { origin: o, direction: d / len, tmin: 0.0, tmax: (len - shrink).max(0.0), time: 0.0 }
        } else {
            Self { origin: o, direction: Vec3::Y, tmin: 0.0, tmax: 0.0, time: 0.0 }
        }
    }

    /// Point at parameter `t`.
    #[inline]
    pub fn at(&self, t: f32) -> Vec3 {
        self.origin + self.direction * t
    }
}

/// Axis-aligned bounding box; `EMPTY` has min = +inf and max = -inf.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Aabb {
    pub min: Vec3,
    pub max: Vec3,
}

impl Default for Aabb {
    fn default() -> Self {
        Self::EMPTY
    }
}

impl Aabb {
    /// The empty box (identity for union).
    pub const EMPTY: Self = Self { min: Vec3::splat(f32::INFINITY), max: Vec3::splat(f32::NEG_INFINITY) };

    /// Box spanning two corners in any order.
    #[inline]
    pub fn new(a: Vec3, b: Vec3) -> Self {
        Self { min: a.min(b), max: a.max(b) }
    }

    /// Degenerate box around one point.
    #[inline]
    pub fn from_point(p: Vec3) -> Self {
        Self { min: p, max: p }
    }

    /// Bounds of a set of points.
    pub fn from_points(points: &[Vec3]) -> Self {
        points.iter().fold(Self::EMPTY, |b, p| b.union_point(*p))
    }

    /// True when the box contains no point.
    #[inline]
    pub fn is_empty(&self) -> bool {
        self.min.x > self.max.x || self.min.y > self.max.y || self.min.z > self.max.z
    }

    /// Smallest box containing both.
    #[inline]
    pub fn union(&self, o: &Aabb) -> Self {
        Self { min: self.min.min(o.min), max: self.max.max(o.max) }
    }

    /// Smallest box containing `self` and `p`.
    #[inline]
    pub fn union_point(&self, p: Vec3) -> Self {
        Self { min: self.min.min(p), max: self.max.max(p) }
    }

    /// Overlap of both boxes (may be empty).
    #[inline]
    pub fn intersection(&self, o: &Aabb) -> Self {
        Self { min: self.min.max(o.min), max: self.max.min(o.max) }
    }

    /// `max - min` (zero for an empty box).
    #[inline]
    pub fn diagonal(&self) -> Vec3 {
        if self.is_empty() {
            Vec3::ZERO
        } else {
            self.max - self.min
        }
    }

    /// Surface area (zero for an empty box).
    #[inline]
    pub fn surface_area(&self) -> f32 {
        let d = self.diagonal();
        2.0 * (d.x * d.y + d.y * d.z + d.z * d.x)
    }

    /// Volume (zero for an empty box).
    #[inline]
    pub fn volume(&self) -> f32 {
        let d = self.diagonal();
        d.x * d.y * d.z
    }

    /// Centre point.
    #[inline]
    pub fn centroid(&self) -> Vec3 {
        (self.min + self.max) * 0.5
    }

    /// Axis of greatest extent.
    #[inline]
    pub fn max_axis(&self) -> usize {
        self.diagonal().max_dimension()
    }

    /// Position of `p` relative to the box, 0 at min and 1 at max per axis.
    pub fn offset(&self, p: Vec3) -> Vec3 {
        let mut o = p - self.min;
        let d = self.diagonal();
        for i in 0..3 {
            if d[i] > 0.0 {
                o[i] /= d[i];
            }
        }
        o
    }

    /// Corner `i` in 0..8 (bit 0 x, bit 1 y, bit 2 z selects max).
    #[inline]
    pub fn corner(&self, i: usize) -> Vec3 {
        Vec3::new(
            if i & 1 != 0 { self.max.x } else { self.min.x },
            if i & 2 != 0 { self.max.y } else { self.min.y },
            if i & 4 != 0 { self.max.z } else { self.min.z },
        )
    }

    /// True when `p` lies inside or on the boundary.
    #[inline]
    pub fn contains(&self, p: Vec3) -> bool {
        p.x >= self.min.x && p.x <= self.max.x && p.y >= self.min.y && p.y <= self.max.y && p.z >= self.min.z && p.z <= self.max.z
    }

    /// Box grown by `d` on every side.
    #[inline]
    pub fn expand(&self, d: f32) -> Self {
        Self { min: self.min - Vec3::splat(d), max: self.max + Vec3::splat(d) }
    }

    /// Slab test with a precomputed reciprocal direction; returns the clipped `(t0, t1)` or `None`.
    #[inline]
    pub fn intersect_slab(&self, origin: Vec3, inv_dir: Vec3, tmin: f32, tmax: f32) -> Option<(f32, f32)> {
        let mut t0 = tmin;
        let mut t1 = tmax;
        let k = 1.0 + 2.0 * gamma(3);
        for i in 0..3 {
            let a = (self.min[i] - origin[i]) * inv_dir[i];
            let b = (self.max[i] - origin[i]) * inv_dir[i];
            let (near, far) = if a <= b { (a, b) } else { (b, a) };
            let far = far * k;
            t0 = if near > t0 { near } else { t0 };
            t1 = if far < t1 { far } else { t1 };
            if t0 > t1 {
                return None;
            }
        }
        Some((t0, t1))
    }

    /// Slab test against a ray over its `[tmin, tmax]`.
    #[inline]
    pub fn intersect_ray(&self, r: &Ray) -> Option<(f32, f32)> {
        self.intersect_slab(r.origin, r.direction.recip(), r.tmin, r.tmax)
    }
}
