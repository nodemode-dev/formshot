use std::sync::OnceLock;

pub(crate) type M3 = [[f64; 3]; 3];
pub(crate) type M3f = [[f32; 3]; 3];

pub(crate) const AP0: [[f64; 2]; 4] = [[0.7347, 0.2653], [0.0, 1.0], [0.0001, -0.077], [0.32168, 0.33767]];
pub(crate) const AP1: [[f64; 2]; 4] = [[0.713, 0.293], [0.165, 0.830], [0.128, 0.044], [0.32168, 0.33767]];
pub(crate) const REC709: [[f64; 2]; 4] = [[0.64, 0.33], [0.30, 0.60], [0.15, 0.06], [0.3127, 0.3290]];
pub(crate) const REC2020: [[f64; 2]; 4] = [[0.708, 0.292], [0.170, 0.797], [0.131, 0.046], [0.3127, 0.3290]];

pub(crate) const BRADFORD: M3 = [[0.8951, 0.2664, -0.1614], [-0.7502, 1.7135, 0.0367], [0.0389, -0.0685, 1.0296]];

pub(crate) fn mul(a: &M3, b: &M3) -> M3 {
    let mut m = [[0.0; 3]; 3];
    for (i, row) in m.iter_mut().enumerate() {
        for (j, v) in row.iter_mut().enumerate() {
            *v = a[i][0] * b[0][j] + a[i][1] * b[1][j] + a[i][2] * b[2][j];
        }
    }
    m
}

pub(crate) fn apply(m: &M3, v: [f64; 3]) -> [f64; 3] {
    [
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    ]
}

#[inline]
pub(crate) fn apply_f(m: &M3f, v: [f32; 3]) -> [f32; 3] {
    [
        m[0][0] * v[0] + m[0][1] * v[1] + m[0][2] * v[2],
        m[1][0] * v[0] + m[1][1] * v[1] + m[1][2] * v[2],
        m[2][0] * v[0] + m[2][1] * v[1] + m[2][2] * v[2],
    ]
}

pub(crate) fn inverse(m: &M3) -> M3 {
    let c = |r0: usize, c0: usize, r1: usize, c1: usize| m[r0][c0] * m[r1][c1] - m[r0][c1] * m[r1][c0];
    let det = m[0][0] * c(1, 1, 2, 2) - m[0][1] * c(1, 0, 2, 2) + m[0][2] * c(1, 0, 2, 1);
    let d = 1.0 / det;
    [
        [c(1, 1, 2, 2) * d, -c(0, 1, 2, 2) * d, c(0, 1, 1, 2) * d],
        [-c(1, 0, 2, 2) * d, c(0, 0, 2, 2) * d, -c(0, 0, 1, 2) * d],
        [c(1, 0, 2, 1) * d, -c(0, 0, 2, 1) * d, c(0, 0, 1, 1) * d],
    ]
}

pub(crate) fn to_f32(m: &M3) -> M3f {
    m.map(|r| r.map(|v| v as f32))
}

pub(crate) fn xy_to_xyz(x: f64, y: f64) -> [f64; 3] {
    [x / y, 1.0, (1.0 - x - y) / y]
}

pub(crate) fn rgb_to_xyz(p: &[[f64; 2]; 4]) -> M3 {
    let cols = [xy_to_xyz(p[0][0], p[0][1]), xy_to_xyz(p[1][0], p[1][1]), xy_to_xyz(p[2][0], p[2][1])];
    let pm = [[cols[0][0], cols[1][0], cols[2][0]], [cols[0][1], cols[1][1], cols[2][1]], [cols[0][2], cols[1][2], cols[2][2]]];
    let s = apply(&inverse(&pm), xy_to_xyz(p[3][0], p[3][1]));
    [
        [pm[0][0] * s[0], pm[0][1] * s[1], pm[0][2] * s[2]],
        [pm[1][0] * s[0], pm[1][1] * s[1], pm[1][2] * s[2]],
        [pm[2][0] * s[0], pm[2][1] * s[1], pm[2][2] * s[2]],
    ]
}

pub(crate) fn cat(src_xy: [f64; 2], dst_xy: [f64; 2], cone: &M3) -> M3 {
    let s = apply(cone, xy_to_xyz(src_xy[0], src_xy[1]));
    let d = apply(cone, xy_to_xyz(dst_xy[0], dst_xy[1]));
    let k = [[d[0] / s[0], 0.0, 0.0], [0.0, d[1] / s[1], 0.0], [0.0, 0.0, d[2] / s[2]]];
    mul(&inverse(cone), &mul(&k, cone))
}

pub(crate) fn conversion(src: &[[f64; 2]; 4], dst: &[[f64; 2]; 4]) -> M3 {
    let adapt = cat(src[3], dst[3], &BRADFORD);
    mul(&inverse(&rgb_to_xyz(dst)), &mul(&adapt, &rgb_to_xyz(src)))
}

pub(crate) struct Matrices {
    pub ap1_to_xyz: M3,
    pub ap1_to_ap0: M3f,
    pub ap0_to_ap1: M3f,
    pub ap1_to_xyz_f: M3f,
    pub xyz_to_ap1_f: M3f,
    pub odt_xyz_to_rec709: M3f,
    pub ap1_to_rec2020: M3f,
    pub rec709_to_rec2020: M3f,
    pub rec2020_to_rec709: M3f,
    pub ap1_y: [f32; 3],
}

pub(crate) fn matrices() -> &'static Matrices {
    static M: OnceLock<Matrices> = OnceLock::new();
    M.get_or_init(|| {
        let ap1_to_xyz = rgb_to_xyz(&AP1);
        let ap0_to_xyz = rgb_to_xyz(&AP0);
        let d60_to_d65 = cat(AP0[3], REC709[3], &BRADFORD);
        Matrices {
            ap1_to_xyz,
            ap1_to_ap0: to_f32(&mul(&inverse(&ap0_to_xyz), &ap1_to_xyz)),
            ap0_to_ap1: to_f32(&mul(&inverse(&ap1_to_xyz), &ap0_to_xyz)),
            ap1_to_xyz_f: to_f32(&ap1_to_xyz),
            xyz_to_ap1_f: to_f32(&inverse(&ap1_to_xyz)),
            odt_xyz_to_rec709: to_f32(&mul(&inverse(&rgb_to_xyz(&REC709)), &d60_to_d65)),
            ap1_to_rec2020: to_f32(&conversion(&AP1, &REC2020)),
            rec709_to_rec2020: to_f32(&conversion(&REC709, &REC2020)),
            rec2020_to_rec709: to_f32(&conversion(&REC2020, &REC709)),
            ap1_y: [ap1_to_xyz[1][0] as f32, ap1_to_xyz[1][1] as f32, ap1_to_xyz[1][2] as f32],
        }
    })
}
