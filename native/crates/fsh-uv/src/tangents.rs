use fsh_core::{Vec2, Vec3, Vec4};

/// Per-vertex tangents (xyz plus handedness in w) accumulated from every triangle's UV derivatives and made
/// perpendicular to the vertex normal; the vertices stay as they are (no splitting). Normals are taken from the
/// faces when `normals` is empty.
pub fn accumulate_tangents(positions: &[Vec3], normals: &[Vec3], indices: &[u32], uvs: &[Vec2]) -> Vec<Vec4> {
    let n = positions.len();
    if uvs.len() != n || n == 0 {
        return Vec::new();
    }
    let mut tan = vec![[0.0f64; 3]; n];
    let mut bit = vec![[0.0f64; 3]; n];
    let mut face = vec![[0.0f64; 3]; n];
    for t in indices.as_chunks::<3>().0 {
        let [a, b, c] = [t[0] as usize, t[1] as usize, t[2] as usize];
        let (p0, p1, p2) = (crate::p3(positions[a]), crate::p3(positions[b]), crate::p3(positions[c]));
        let (w0, w1, w2) = (crate::p2(uvs[a]), crate::p2(uvs[b]), crate::p2(uvs[c]));
        let e1 = crate::sub3(p1, p0);
        let e2 = crate::sub3(p2, p0);
        let (du1, dv1, du2, dv2) = (w1[0] - w0[0], w1[1] - w0[1], w2[0] - w0[0], w2[1] - w0[1]);
        let fnrm = crate::cross3(e1, e2);
        let det = du1 * dv2 - du2 * dv1;
        for &v in &[a, b, c] {
            for k in 0..3 {
                face[v][k] += fnrm[k];
            }
        }
        if det.abs() < 1e-20 {
            continue;
        }
        let r = 1.0 / det;
        let area = 0.5 * crate::len3(fnrm);
        let sdir = [(e1[0] * dv2 - e2[0] * dv1) * r, (e1[1] * dv2 - e2[1] * dv1) * r, (e1[2] * dv2 - e2[2] * dv1) * r];
        let tdir = [(e2[0] * du1 - e1[0] * du2) * r, (e2[1] * du1 - e1[1] * du2) * r, (e2[2] * du1 - e1[2] * du2) * r];
        let ls = crate::len3(sdir).max(1e-300);
        let lt = crate::len3(tdir).max(1e-300);
        for &v in &[a, b, c] {
            for k in 0..3 {
                tan[v][k] += sdir[k] / ls * area;
                bit[v][k] += tdir[k] / lt * area;
            }
        }
    }
    (0..n)
        .map(|v| {
            let nm = if normals.len() == n { crate::p3(normals[v]) } else { face[v] };
            let ln = crate::len3(nm);
            let nm = if ln > 0.0 { nm.map(|x| x / ln) } else { [0.0, 1.0, 0.0] };
            let t = tan[v];
            let d = crate::dot3(t, nm);
            let mut o = [t[0] - nm[0] * d, t[1] - nm[1] * d, t[2] - nm[2] * d];
            let lo = crate::len3(o);
            if lo > 1e-12 {
                o = o.map(|x| x / lo);
            } else {
                let h = if nm[0].abs() < 0.9 { [1.0, 0.0, 0.0] } else { [0.0, 1.0, 0.0] };
                let d = crate::dot3(h, nm);
                let q = [h[0] - nm[0] * d, h[1] - nm[1] * d, h[2] - nm[2] * d];
                let lq = crate::len3(q);
                o = q.map(|x| x / lq);
            }
            let w = if crate::dot3(crate::cross3(nm, o), bit[v]) < 0.0 { -1.0 } else { 1.0 };
            Vec4::new(o[0] as f32, o[1] as f32, o[2] as f32, w)
        })
        .collect()
}
