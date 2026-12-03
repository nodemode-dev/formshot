/// A 3x3 matrix acting on column vectors.
pub type M3 = [[f64; 3]; 3];

/// RGB primaries and white point as CIE 1931 xy chromaticities.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Chromaticities {
    pub r: [f64; 2],
    pub g: [f64; 2],
    pub b: [f64; 2],
    pub w: [f64; 2],
}

pub const WHITE_ACES: [f64; 2] = [0.32168, 0.33767];
pub const WHITE_D65: [f64; 2] = [0.3127, 0.329];
pub const WHITE_DCI: [f64; 2] = [0.314, 0.351];

pub const AP0: Chromaticities = Chromaticities { r: [0.7347, 0.2653], g: [0.0, 1.0], b: [0.0001, -0.077], w: WHITE_ACES };
pub const AP1: Chromaticities = Chromaticities { r: [0.713, 0.293], g: [0.165, 0.83], b: [0.128, 0.044], w: WHITE_ACES };
pub const REC709: Chromaticities = Chromaticities { r: [0.64, 0.33], g: [0.3, 0.6], b: [0.15, 0.06], w: WHITE_D65 };
pub const REC2020: Chromaticities = Chromaticities { r: [0.708, 0.292], g: [0.17, 0.797], b: [0.131, 0.046], w: WHITE_D65 };
pub const P3_D65: Chromaticities = Chromaticities { r: [0.68, 0.32], g: [0.265, 0.69], b: [0.15, 0.06], w: WHITE_D65 };
pub const P3_D60: Chromaticities = Chromaticities { w: WHITE_ACES, ..P3_D65 };
pub const P3_DCI: Chromaticities = Chromaticities { w: WHITE_DCI, ..P3_D65 };
pub const CANON_CGAMUT: Chromaticities = Chromaticities { r: [0.74, 0.27], g: [0.17, 1.14], b: [0.08, -0.1], w: WHITE_D65 };

/// Bradford cone response matrix.
pub const BRADFORD: M3 = [[0.8951, 0.2664, -0.1614], [-0.7502, 1.7135, 0.0367], [0.0389, -0.0685, 1.0296]];
/// CAT02 cone response matrix.
pub const CAT02: M3 = [[0.7328, 0.4296, -0.1624], [-0.7036, 1.6975, 0.0061], [0.003, 0.0136, 0.9834]];

pub const IDENTITY: M3 = [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]];

pub fn mul(a: &M3, b: &M3) -> M3 {
    let mut o = [[0.0; 3]; 3];
    for i in 0..3 {
        for j in 0..3 {
            o[i][j] = a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j];
        }
    }
    o
}

pub fn apply(m: &M3, v: [f64; 3]) -> [f64; 3] {
    [
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    ]
}

pub fn det(m: &M3) -> f64 {
    m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1]) - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
        + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0])
}

/// The inverse of a 3x3 matrix, or `None` when it is singular.
pub fn invert(m: &M3) -> Option<M3> {
    let d = det(m);
    if d.abs() < 1e-300 || !d.is_finite() {
        return None;
    }
    let i = 1.0 / d;
    Some([
        [
            (m[1][1] * m[2][2] - m[1][2] * m[2][1]) * i,
            (m[0][2] * m[2][1] - m[0][1] * m[2][2]) * i,
            (m[0][1] * m[1][2] - m[0][2] * m[1][1]) * i,
        ],
        [
            (m[1][2] * m[2][0] - m[1][0] * m[2][2]) * i,
            (m[0][0] * m[2][2] - m[0][2] * m[2][0]) * i,
            (m[0][2] * m[1][0] - m[0][0] * m[1][2]) * i,
        ],
        [
            (m[1][0] * m[2][1] - m[1][1] * m[2][0]) * i,
            (m[0][1] * m[2][0] - m[0][0] * m[2][1]) * i,
            (m[0][0] * m[1][1] - m[0][1] * m[1][0]) * i,
        ],
    ])
}

pub fn xy_to_xyz(xy: [f64; 2]) -> [f64; 3] {
    [xy[0] / xy[1], 1.0, (1.0 - xy[0] - xy[1]) / xy[1]]
}

/// RGB to CIE XYZ for the given primaries, white mapping to Y = 1.
pub fn rgb_to_xyz(c: &Chromaticities) -> M3 {
    let cols = [xy_to_xyz(c.r), xy_to_xyz(c.g), xy_to_xyz(c.b)];
    let p = [[cols[0][0], cols[1][0], cols[2][0]], [cols[0][1], cols[1][1], cols[2][1]], [cols[0][2], cols[1][2], cols[2][2]]];
    let s = apply(&invert(&p).expect("primaries are independent"), xy_to_xyz(c.w));
    let mut m = p;
    for row in &mut m {
        for (j, v) in row.iter_mut().enumerate() {
            *v *= s[j];
        }
    }
    m
}

pub fn xyz_to_rgb(c: &Chromaticities) -> M3 {
    invert(&rgb_to_xyz(c)).expect("primaries are independent")
}

/// A von Kries chromatic adaptation in XYZ from one white to another through `cone`.
pub fn adaptation(src: [f64; 2], dst: [f64; 2], cone: &M3) -> M3 {
    let s = apply(cone, xy_to_xyz(src));
    let d = apply(cone, xy_to_xyz(dst));
    let scale = [[d[0] / s[0], 0.0, 0.0], [0.0, d[1] / s[1], 0.0], [0.0, 0.0, d[2] / s[2]]];
    mul(&invert(cone).expect("cone matrix"), &mul(&scale, cone))
}

/// RGB in `src` primaries to RGB in `dst` primaries, adapting the white through `cone` when the whites differ.
pub fn rgb_to_rgb(src: &Chromaticities, dst: &Chromaticities, cone: &M3) -> M3 {
    let to_xyz = rgb_to_xyz(src);
    let from_xyz = xyz_to_rgb(dst);
    if src.w == dst.w {
        mul(&from_xyz, &to_xyz)
    } else {
        mul(&from_xyz, &mul(&adaptation(src.w, dst.w, cone), &to_xyz))
    }
}

/// A saturation matrix about the luminance weights `y`: `sat` 1 is identity, 0 is grey.
pub fn saturation(sat: f64, y: [f64; 3]) -> M3 {
    let mut m = [[0.0; 3]; 3];
    for (i, row) in m.iter_mut().enumerate() {
        for (j, v) in row.iter_mut().enumerate() {
            *v = (1.0 - sat) * y[j] + if i == j { sat } else { 0.0 };
        }
    }
    m
}
