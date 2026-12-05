use fsh_core::Mat4;

pub(crate) type P3 = [f64; 3];
pub(crate) type P2 = [f64; 2];

pub(crate) fn add(a: P3, b: P3) -> P3 {
    [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
}

pub(crate) fn sub(a: P3, b: P3) -> P3 {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

pub(crate) fn mul(a: P3, s: f64) -> P3 {
    [a[0] * s, a[1] * s, a[2] * s]
}

pub(crate) fn dot(a: P3, b: P3) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

pub(crate) fn cross(a: P3, b: P3) -> P3 {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

pub(crate) fn len(a: P3) -> f64 {
    dot(a, a).sqrt()
}

pub(crate) fn norm(a: P3) -> Option<P3> {
    let l = len(a);
    (l > 1e-12 && l.is_finite()).then(|| mul(a, 1.0 / l))
}

/// An affine map in double precision: rows of a 3x4 matrix (the last column is the translation).
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Aff(pub [[f64; 4]; 3]);

impl Aff {
    pub const ID: Aff = Aff([[1.0, 0.0, 0.0, 0.0], [0.0, 1.0, 0.0, 0.0], [0.0, 0.0, 1.0, 0.0]]);

    pub fn from_axes(x: P3, y: P3, z: P3, o: P3) -> Aff {
        Aff([[x[0], y[0], z[0], o[0]], [x[1], y[1], z[1], o[1]], [x[2], y[2], z[2], o[2]]])
    }

    pub fn translate(t: P3) -> Aff {
        Aff::from_axes([1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0], t)
    }

    pub fn col(&self, c: usize) -> P3 {
        [self.0[0][c], self.0[1][c], self.0[2][c]]
    }

    pub fn origin(&self) -> P3 {
        self.col(3)
    }

    pub fn point(&self, p: P3) -> P3 {
        let m = &self.0;
        [
            m[0][0] * p[0] + m[0][1] * p[1] + m[0][2] * p[2] + m[0][3],
            m[1][0] * p[0] + m[1][1] * p[1] + m[1][2] * p[2] + m[1][3],
            m[2][0] * p[0] + m[2][1] * p[1] + m[2][2] * p[2] + m[2][3],
        ]
    }

    pub fn then(&self, inner: &Aff) -> Aff {
        let (a, b) = (&self.0, &inner.0);
        let mut r = [[0.0; 4]; 3];
        for (i, row) in r.iter_mut().enumerate() {
            for (j, v) in row.iter_mut().enumerate() {
                *v = a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j] + if j == 3 { a[i][3] } else { 0.0 };
            }
        }
        Aff(r)
    }

    pub fn det(&self) -> f64 {
        let m = &self.0;
        m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
            + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0])
    }

    pub fn inverse(&self) -> Option<Aff> {
        let d = self.det();
        if d.abs() <= 1e-300 || !d.is_finite() {
            return None;
        }
        let m = &self.0;
        let inv = 1.0 / d;
        let c = [
            [
                (m[1][1] * m[2][2] - m[1][2] * m[2][1]) * inv,
                (m[0][2] * m[2][1] - m[0][1] * m[2][2]) * inv,
                (m[0][1] * m[1][2] - m[0][2] * m[1][1]) * inv,
            ],
            [
                (m[1][2] * m[2][0] - m[1][0] * m[2][2]) * inv,
                (m[0][0] * m[2][2] - m[0][2] * m[2][0]) * inv,
                (m[0][2] * m[1][0] - m[0][0] * m[1][2]) * inv,
            ],
            [
                (m[1][0] * m[2][1] - m[1][1] * m[2][0]) * inv,
                (m[0][1] * m[2][0] - m[0][0] * m[2][1]) * inv,
                (m[0][0] * m[1][1] - m[0][1] * m[1][0]) * inv,
            ],
        ];
        let t = self.origin();
        let mut r = [[0.0; 4]; 3];
        for i in 0..3 {
            r[i][..3].copy_from_slice(&c[i]);
            r[i][3] = -(c[i][0] * t[0] + c[i][1] * t[1] + c[i][2] * t[2]);
        }
        Some(Aff(r))
    }

    /// True when the columns are orthogonal (a rotation with an axis-aligned scale, possibly mirrored).
    pub fn is_orthogonal(&self) -> bool {
        let (x, y, z) = (self.col(0), self.col(1), self.col(2));
        let s = len(x).max(len(y)).max(len(z));
        if s.is_nan() || s <= 0.0 {
            return false;
        }
        let tol = 1e-5 * s * s;
        dot(x, y).abs() < tol && dot(y, z).abs() < tol && dot(x, z).abs() < tol
    }

    pub fn is_finite(&self) -> bool {
        self.0.iter().flatten().all(|v| v.is_finite())
    }

    pub fn to_mat4(self) -> Mat4 {
        let m = &self.0;
        let f = |v: f64| v as f32;
        Mat4::from_rows([
            [f(m[0][0]), f(m[0][1]), f(m[0][2]), f(m[0][3])],
            [f(m[1][0]), f(m[1][1]), f(m[1][2]), f(m[1][3])],
            [f(m[2][0]), f(m[2][1]), f(m[2][2]), f(m[2][3])],
            [0.0, 0.0, 0.0, 1.0],
        ])
    }
}

/// Right-handed frame from a z axis and a reference x direction (either may be missing or degenerate).
pub(crate) fn frame(z: Option<P3>, x: Option<P3>) -> (P3, P3, P3) {
    let z = z.and_then(norm).unwrap_or([0.0, 0.0, 1.0]);
    let x = x
        .and_then(|x| norm(sub(x, mul(z, dot(x, z)))))
        .or_else(|| {
            let h = if z[0].abs() < 0.9 { [1.0, 0.0, 0.0] } else { [0.0, 1.0, 0.0] };
            norm(sub(h, mul(z, dot(h, z))))
        })
        .unwrap_or([1.0, 0.0, 0.0]);
    let y = cross(z, x);
    (x, y, z)
}
