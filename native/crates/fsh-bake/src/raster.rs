use fsh_core::Vec2;

/// No triangle.
pub(crate) const NONE: u32 = u32::MAX;

/// Squared distance in texels within which a triangle claims a texel: half the texel diagonal, so every texel the
/// triangle touches is claimed.
const REACH2: f32 = 0.5001;

/// Pixel position of a uv (x right, y down, row 0 at v = 1).
pub(crate) fn to_pixel(uv: Vec2, size: u32) -> Vec2 {
    let s = size as f32;
    Vec2::new(uv.x * s, (1.0 - uv.y) * s)
}

/// Which triangle feeds each texel and where on it: texels a triangle touches are claimed conservatively; a texel
/// whose centre lies inside a triangle takes that triangle, otherwise the nearest one, at the point of the triangle
/// closest to its centre.
pub(crate) struct Coverage {
    pub tri: Vec<u32>,
    pub bary: Vec<[f32; 3]>,
}

fn closest_on_segment(q: Vec2, a: Vec2, b: Vec2) -> (f32, f32) {
    let ab = b - a;
    let len2 = ab.dot(ab);
    let s = if len2 > 0.0 { ((q - a).dot(ab) / len2).clamp(0.0, 1.0) } else { 0.0 };
    let d = a + ab * s - q;
    (d.dot(d), s)
}

/// Conservative coverage of a layout's triangles at `size` by `size` texels.
pub(crate) fn cover(uvs: &[Vec2], indices: &[u32], size: u32) -> Coverage {
    let n = (size as usize) * (size as usize);
    let mut cov = Coverage { tri: vec![NONE; n], bary: vec![[0.0; 3]; n] };
    let mut dist = vec![f32::INFINITY; n];
    for (t, c) in indices.as_chunks::<3>().0.iter().enumerate() {
        let Some(px) = corners(uvs, c, size) else { continue };
        let [a, b, cc] = px;
        let area = (b - a).perp_dot(cc - a);
        if !area.is_finite() || area.abs() < 1.0e-9 {
            continue;
        }
        let inv = 1.0 / area;
        let lo = a.min(b).min(cc);
        let hi = a.max(b).max(cc);
        let x0 = (lo.x - 0.71).floor().max(0.0) as i64;
        let y0 = (lo.y - 0.71).floor().max(0.0) as i64;
        let x1 = ((hi.x + 0.71).ceil() as i64).min(size as i64 - 1);
        let y1 = ((hi.y + 0.71).ceil() as i64).min(size as i64 - 1);
        for y in y0..=y1 {
            for x in x0..=x1 {
                let q = Vec2::new(x as f32 + 0.5, y as f32 + 0.5);
                let w1 = (cc - a).perp_dot(q - a) * -inv;
                let w2 = (b - a).perp_dot(q - a) * inv;
                let w0 = 1.0 - w1 - w2;
                let (d2, w) = if w0 >= 0.0 && w1 >= 0.0 && w2 >= 0.0 {
                    (0.0, [w0, w1, w2])
                } else {
                    let (dab, sab) = closest_on_segment(q, a, b);
                    let (dbc, sbc) = closest_on_segment(q, b, cc);
                    let (dca, sca) = closest_on_segment(q, cc, a);
                    if dab <= dbc && dab <= dca {
                        (dab, [1.0 - sab, sab, 0.0])
                    } else if dbc <= dca {
                        (dbc, [0.0, 1.0 - sbc, sbc])
                    } else {
                        (dca, [sca, 0.0, 1.0 - sca])
                    }
                };
                if d2 > REACH2 {
                    continue;
                }
                let i = y as usize * size as usize + x as usize;
                if d2 < dist[i] {
                    dist[i] = d2;
                    cov.tri[i] = t as u32;
                    cov.bary[i] = w;
                }
            }
        }
    }
    cov
}

fn corners(uvs: &[Vec2], c: &[u32], size: u32) -> Option<[Vec2; 3]> {
    let p = [uvs.get(c[0] as usize)?, uvs.get(c[1] as usize)?, uvs.get(c[2] as usize)?].map(|uv| to_pixel(*uv, size));
    p.iter().all(|v| v.is_finite()).then_some(p)
}

fn owns_edge(a: Vec2, b: Vec2) -> bool {
    let d = b - a;
    d.y < 0.0 || (d.y == 0.0 && d.x > 0.0)
}

/// Visits every texel whose centre lies inside a triangle (shared edges go to exactly one triangle), as `(texel,
/// triangle)`, triangles in order.
pub(crate) fn centres(uvs: &[Vec2], indices: &[u32], size: u32, mut visit: impl FnMut(usize, u32)) {
    for (t, c) in indices.as_chunks::<3>().0.iter().enumerate() {
        let Some([a, b0, c0]) = corners(uvs, c, size) else { continue };
        let area = (b0 - a).perp_dot(c0 - a);
        if !area.is_finite() || area == 0.0 {
            continue;
        }
        let (b, cc) = if area > 0.0 { (b0, c0) } else { (c0, b0) };
        let edges = [(a, b), (b, cc), (cc, a)];
        let own = edges.map(|(p, q)| owns_edge(p, q));
        let lo = a.min(b).min(cc);
        let hi = a.max(b).max(cc);
        let x0 = (lo.x - 0.5).floor().max(0.0) as i64;
        let y0 = (lo.y - 0.5).floor().max(0.0) as i64;
        let x1 = ((hi.x - 0.5).ceil() as i64).min(size as i64 - 1);
        let y1 = ((hi.y - 0.5).ceil() as i64).min(size as i64 - 1);
        for y in y0..=y1 {
            for x in x0..=x1 {
                let q = Vec2::new(x as f32 + 0.5, y as f32 + 0.5);
                let inside = edges.iter().zip(own).all(|(&(p, r), o)| {
                    let e = (r - p).perp_dot(q - p);
                    e > 0.0 || (e == 0.0 && o)
                });
                if inside {
                    visit(y as usize * size as usize + x as usize, t as u32);
                }
            }
        }
    }
}
