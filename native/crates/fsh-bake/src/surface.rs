use fsh_core::{orthonormal_basis, Rgb, Transform, Vec2, Vec3, Vec4};
use fsh_materials::{HitContext, MAX_UV_SETS};

/// Triangle geometry in object space, read the way the path tracers read a mesh.
#[derive(Clone, Copy, Debug)]
pub struct Surface<'a> {
    /// Corner positions (metres).
    pub positions: &'a [Vec3],
    /// Unit normals; empty for flat shading.
    pub normals: &'a [Vec3],
    /// Uv sets, v up; a set shorter than `positions` ends the list.
    pub uvs: &'a [Vec<Vec2>],
    /// Tangents with handedness in w; empty when none.
    pub tangents: &'a [Vec4],
    /// Three indices per triangle.
    pub indices: &'a [u32],
}

impl<'a> Surface<'a> {
    /// A document mesh as a surface.
    pub fn of_mesh(m: &'a fsh_scene::Mesh) -> Self {
        Self { positions: &m.positions, normals: &m.normals, uvs: &m.uvs, tangents: &m.tangents, indices: &m.indices }
    }

    /// Number of triangles.
    pub fn triangle_count(&self) -> usize {
        self.indices.len() / 3
    }

    /// Vertex indices of triangle `t`, `None` when one is out of range.
    pub fn corners(&self, t: usize) -> Option<[usize; 3]> {
        let c = [*self.indices.get(t * 3)? as usize, *self.indices.get(t * 3 + 1)? as usize, *self.indices.get(t * 3 + 2)? as usize];
        c.iter().all(|&i| i < self.positions.len()).then_some(c)
    }

    /// True when every vertex has a normal.
    pub fn has_normals(&self) -> bool {
        !self.normals.is_empty() && self.normals.len() == self.positions.len()
    }

    /// Uv sets that cover every vertex (the tracers stop at the first short set).
    pub fn uv_sets(&self) -> usize {
        self.uvs.iter().take(MAX_UV_SETS).take_while(|s| s.len() == self.positions.len()).count()
    }

    /// Object-space corners of triangle `t`.
    pub fn triangle(&self, t: usize) -> Option<[Vec3; 3]> {
        let c = self.corners(t)?;
        Some(c.map(|i| self.positions[i]))
    }

    /// Unit object-space face normal of triangle `t` following its winding.
    pub fn face_normal(&self, t: usize) -> Option<Vec3> {
        let p = self.triangle(t)?;
        unit((p[1] - p[0]).cross(p[2] - p[0]))
    }

    /// Object-space area of triangle `t`.
    pub fn area(&self, t: usize) -> f32 {
        self.triangle(t).map_or(0.0, |p| 0.5 * (p[1] - p[0]).cross(p[2] - p[0]).length())
    }
}

/// Where a surface sits and the part tint that replaces its base colour, as the tracers apply them.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Placement {
    /// Object to world.
    pub transform: Transform,
    /// Part colour replacing `base_color` after the program ran.
    pub tint: Option<Rgb>,
}

impl Default for Placement {
    fn default() -> Self {
        Self { transform: Transform::IDENTITY, tint: None }
    }
}

pub(crate) fn unit(v: Vec3) -> Option<Vec3> {
    v.try_normalize().filter(|n| n.is_finite())
}

fn lerp3<T: Copy + std::ops::Mul<f32, Output = T> + std::ops::Add<Output = T>>(c: [T; 3], w: [f32; 3]) -> T {
    c[0] * w[0] + c[1] * w[1] + c[2] * w[2]
}

/// dP/du and dP/dv of a triangle from its corners and uvs; `None` when the uv mapping is degenerate.
pub(crate) fn uv_derivatives(p: [Vec3; 3], uv: [Vec2; 3]) -> Option<(Vec3, Vec3)> {
    let (dp1, dp2) = (p[1] - p[0], p[2] - p[0]);
    let (d1, d2) = (uv[1] - uv[0], uv[2] - uv[0]);
    let det = d1.x * d2.y - d1.y * d2.x;
    if !det.is_finite() || det.abs() < 1.0e-12 {
        return None;
    }
    let inv = 1.0 / det;
    let dpdu = (dp1 * d2.y - dp2 * d1.y) * inv;
    let dpdv = (dp2 * d1.x - dp1 * d2.x) * inv;
    (dpdu.is_finite() && dpdv.is_finite()).then_some((dpdu, dpdv))
}

/// One shading point: what the program reads, and the object-space normal the baked normal map is relative to.
pub(crate) struct Point {
    pub ctx: HitContext,
    pub n_object: Vec3,
}

/// The shading point at barycentrics `w` of triangle `t`, built as the CPU tracer's `hit_context` builds it for a hit
/// there: world corners and winding normal, interpolated and transformed shading normal, every uv set, dP/du and
/// dP/dv of uv set 0 (a frame around the normal without uvs) and the mesh tangent.
pub(crate) fn point(s: &Surface, xf: &Transform, t: usize, w: [f32; 3], footprint: f32) -> Option<Point> {
    let idx = s.corners(t)?;
    let pos = idx.map(|i| s.positions[i]);
    let world = pos.map(|p| xf.point(p));
    let p_object = lerp3(pos, w);
    let p = lerp3(world, w);
    let ng = unit((world[1] - world[0]).cross(world[2] - world[0])).unwrap_or(Vec3::Z);
    let n_geo = unit((pos[1] - pos[0]).cross(pos[2] - pos[0])).unwrap_or(Vec3::Z);
    let (n_object, ns) = if s.has_normals() {
        let n = lerp3(idx.map(|i| s.normals[i]), w);
        (unit(n).unwrap_or(n_geo), unit(xf.normal(n)).unwrap_or(ng))
    } else {
        (n_geo, ng)
    };
    let mut ctx = HitContext { p, p_object, ng, ns, n_object, footprint, ..HitContext::default() };
    let mut derivs = None;
    for (k, set) in s.uvs.iter().take(MAX_UV_SETS).enumerate() {
        if set.len() != s.positions.len() {
            break;
        }
        let c = idx.map(|i| set[i]);
        ctx.uv[k] = lerp3(c, w);
        ctx.uv_count = k as u32 + 1;
        if k == 0 {
            derivs = uv_derivatives(pos, c);
        }
    }
    match derivs {
        Some((du, dv)) => {
            ctx.dpdu_object = du;
            ctx.dpdv_object = dv;
            ctx.dpdu = xf.vector(du);
            ctx.dpdv = xf.vector(dv);
        }
        None => {
            (ctx.dpdu, ctx.dpdv) = orthonormal_basis(ns);
            (ctx.dpdu_object, ctx.dpdv_object) = orthonormal_basis(n_object);
        }
    }
    if s.tangents.len() == s.positions.len() {
        let tg = lerp3(idx.map(|i| s.tangents[i]), w);
        let tw = xf.vector(Vec3::new(tg.x, tg.y, tg.z));
        if let Some(tu) = unit(tw - ns * ns.dot(tw)) {
            let flip = if xf.swaps_handedness() { -1.0 } else { 1.0 };
            ctx.tangent = tu;
            ctx.tangent_sign = if tg.w < 0.0 { -flip } else { flip };
        }
    }
    Some(Point { ctx, n_object })
}

/// Object-space normal `n_world` seen from the object (the transpose of the linear part undoes the inverse transpose).
pub(crate) fn to_object_normal(xf: &Transform, n_world: Vec3) -> Option<Vec3> {
    unit(xf.m.transform_vector_transposed(n_world))
}
