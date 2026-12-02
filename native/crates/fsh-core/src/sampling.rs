use crate::math::{safe_sqrt, Vec2, Vec3, INV_2PI, INV_4PI, INV_PI, QUARTER_PI, HALF_PI, TWO_PI};

/// Maps the unit square to the unit disc preserving area and adjacency (Shirley-Chiu concentric map).
#[inline]
pub fn concentric_disk(u: Vec2) -> Vec2 {
    let o = Vec2::new(2.0 * u.x - 1.0, 2.0 * u.y - 1.0);
    if o.x == 0.0 && o.y == 0.0 {
        return Vec2::ZERO;
    }
    let (r, theta) = if o.x.abs() > o.y.abs() {
        (o.x, QUARTER_PI * (o.y / o.x))
    } else {
        (o.y, HALF_PI - QUARTER_PI * (o.x / o.y))
    };
    Vec2::new(r * theta.cos(), r * theta.sin())
}

/// Cosine-weighted direction on the +Z hemisphere.
#[inline]
pub fn cosine_hemisphere(u: Vec2) -> Vec3 {
    let d = concentric_disk(u);
    Vec3::new(d.x, d.y, safe_sqrt(1.0 - d.x * d.x - d.y * d.y))
}

/// Solid-angle pdf of `cosine_hemisphere`.
#[inline]
pub fn cosine_hemisphere_pdf(cos_theta: f32) -> f32 {
    cos_theta.max(0.0) * INV_PI
}

/// Uniform direction on the +Z hemisphere.
#[inline]
pub fn uniform_hemisphere(u: Vec2) -> Vec3 {
    let z = u.x;
    let r = safe_sqrt(1.0 - z * z);
    let phi = TWO_PI * u.y;
    Vec3::new(r * phi.cos(), r * phi.sin(), z)
}

/// Solid-angle pdf of `uniform_hemisphere`.
#[inline]
pub fn uniform_hemisphere_pdf() -> f32 {
    INV_2PI
}

/// Uniform direction on the unit sphere.
#[inline]
pub fn uniform_sphere(u: Vec2) -> Vec3 {
    let z = 1.0 - 2.0 * u.x;
    let r = safe_sqrt(1.0 - z * z);
    let phi = TWO_PI * u.y;
    Vec3::new(r * phi.cos(), r * phi.sin(), z)
}

/// Solid-angle pdf of `uniform_sphere`.
#[inline]
pub fn uniform_sphere_pdf() -> f32 {
    INV_4PI
}

/// Uniform direction in the cone around +Z with half-angle cosine `cos_max`.
#[inline]
pub fn uniform_cone(u: Vec2, cos_max: f32) -> Vec3 {
    let z = 1.0 - u.x * (1.0 - cos_max);
    let r = safe_sqrt(1.0 - z * z);
    let phi = TWO_PI * u.y;
    Vec3::new(r * phi.cos(), r * phi.sin(), z)
}

/// Solid-angle pdf of `uniform_cone`; zero for an empty cone.
#[inline]
pub fn uniform_cone_pdf(cos_max: f32) -> f32 {
    let s = TWO_PI * (1.0 - cos_max);
    if s > 0.0 {
        1.0 / s
    } else {
        0.0
    }
}

/// Uniform barycentrics `[b0, b1, b2]` on a triangle (pdf is one over its area).
#[inline]
pub fn uniform_triangle(u: Vec2) -> [f32; 3] {
    let su = safe_sqrt(u.x);
    let b0 = 1.0 - su;
    let b1 = u.y * su;
    [b0, b1, 1.0 - b0 - b1]
}

/// Uniform point on the unit disc (polar map).
#[inline]
pub fn uniform_disk_polar(u: Vec2) -> Vec2 {
    let r = safe_sqrt(u.x);
    let theta = TWO_PI * u.y;
    Vec2::new(r * theta.cos(), r * theta.sin())
}

/// MIS balance heuristic weight for strategy f.
#[inline]
pub fn balance_heuristic(nf: f32, f_pdf: f32, ng: f32, g_pdf: f32) -> f32 {
    let f = nf * f_pdf;
    let g = ng * g_pdf;
    if f + g > 0.0 {
        f / (f + g)
    } else {
        0.0
    }
}

/// MIS power heuristic (beta 2) weight for strategy f; robust to infinite pdfs.
#[inline]
pub fn power_heuristic(nf: f32, f_pdf: f32, ng: f32, g_pdf: f32) -> f32 {
    let f = nf * f_pdf;
    let g = ng * g_pdf;
    if f.is_infinite() {
        return 1.0;
    }
    let (f2, g2) = (f * f, g * g);
    if f2 + g2 > 0.0 {
        f2 / (f2 + g2)
    } else {
        0.0
    }
}
