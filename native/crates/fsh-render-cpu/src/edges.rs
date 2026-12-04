//! Rounded edges: a shading normal blended from the surface found within a radius of a hit, so sharp CAD edges
//! catch light as if they were filleted. Only the shading normal changes; the geometry stays as it is.

use fsh_accel::{Hit, Intersector};
use fsh_core::math::PI;
use fsh_core::{orthonormal_basis, PixelSampler, Ray, Vec3};
use fsh_scene::{RayVisibility, RenderMaterial, RenderSnapshot, SurfaceParams};

use crate::geometry::{SurfacePoint, M_CAMERA, M_DIFFUSE, M_GLOSSY, M_SHADOW, M_TRANSMISSION};
use crate::integrator::Ctx;

/// First sampler dimension of the rounded-edge probes (in the hashed range, apart from the catcher and AO draws).
pub const EDGE_DIM_BASE: u32 = 1 << 18;
/// Probes traced at one shading point: an antithetic pair (a disc point and its mirror through the hit) on each of
/// the three axes, the geometric normal and the two tangents of `orthonormal_basis(normal)`.
pub const EDGE_PROBES: u32 = 6;
/// Dimensions per path vertex: one 2D disc position per axis (offset `2 * axis`), shared by the pair.
pub const EDGE_DIMS_PER_VERTEX: u32 = 6;
/// Most surfaces one probe collects along its chord.
pub const EDGE_MAX_HITS: u32 = 8;

const PROBES_PER_AXIS: f32 = 2.0;
const ANY_RAY: u32 = M_CAMERA | M_SHADOW | M_DIFFUSE | M_GLOSSY | M_TRANSMISSION;
const SAME_NORMAL: f32 = 1.0 - 1.0e-6;
/// Smallest radius, relative to the hit's largest coordinate, whose probes still resolve in single precision
/// (64 ulps: 76 micrometres for a hit 10 m from the origin); a smaller rounding is skipped.
pub const MIN_RELATIVE_RADIUS: f32 = 64.0 * f32::EPSILON;

/// Rounded-edge dimension `offset` at path vertex `vertex`.
#[inline]
pub const fn edge_dim(vertex: u32, offset: u32) -> u32 {
    EDGE_DIM_BASE + vertex * EDGE_DIMS_PER_VERTEX + offset
}

/// The rounding a material asks for.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub(crate) struct EdgeRounding {
    pub radius: f32,
    pub other_parts: bool,
}

impl EdgeRounding {
    pub(crate) fn of(p: &SurfaceParams) -> Self {
        let radius = if p.edge_radius.is_finite() && p.edge_radius > 0.0 { p.edge_radius } else { 0.0 };
        Self { radius, other_parts: p.edge_other_parts }
    }

    /// Rounding of a snapshot instance's material (the default material when its own is missing).
    pub(crate) fn instance(snap: &RenderSnapshot, idx: usize) -> Self {
        let Some(inst) = snap.instances.get(idx) else { return Self::default() };
        snap.materials
            .get(inst.material.index())
            .or_else(|| snap.materials.get(snap.default_material.index()))
            .map_or(Self::default(), |m| Self::of(&m.params))
    }
}

/// The first material worn by a part of the snapshot that rounds edges (the default material stands in for a
/// missing one), or `None` when no part asks for rounding. `transport.features` and the GPU refusal read it.
pub fn rounded_material(snap: &RenderSnapshot) -> Option<&RenderMaterial> {
    snap.instances
        .iter()
        .filter_map(|i| snap.materials.get(i.material.index()).or_else(|| snap.materials.get(snap.default_material.index())))
        .find(|m| EdgeRounding::of(&m.params).radius > 0.0)
}

/// Weight of a surface point at squared distance `d2` from the hit, for radius squared `r2`.
#[inline]
fn kernel(d2: f32, r2: f32) -> f32 {
    let x = 1.0 - d2 / r2;
    x * x
}

impl Ctx<'_> {
    /// True when another part may lend its surface to a rounding: the camera sees it and it is not fully clear.
    fn blends(&self, instance: u32) -> bool {
        self.geo
            .instances
            .get(instance as usize)
            .is_some_and(|i| i.rays & RayVisibility::CAMERA != 0 && i.inputs.opacity > 0.0)
    }

    /// Sign that turns the normals `surface` reports for an instance into outward normals: interpolated normals
    /// already are, winding normals of a mirrored instance point in.
    fn outward_sign(&self, instance: u32) -> f32 {
        let Some(inst) = self.geo.instances.get(instance as usize) else { return 1.0 };
        let smooth = self.geo.meshes.get(inst.mesh).is_some_and(|m| m.mesh.has_normals());
        if !smooth && inst.transform.swaps_handedness() {
            -1.0
        } else {
            1.0
        }
    }

    /// The rounded shading normal at a hit whose material has an edge radius, or `None` when the material has none
    /// or the probes found only surface parallel to the hit's own.
    ///
    /// Probes are chords of the sphere of the radius around the hit, through points on discs perpendicular to the
    /// geometric normal and to the two tangents, two mirrored probes per disc. Disc points are drawn with density
    /// `3 w(s) / (pi r^2)`, `w(s) = (1 - s^2 / r^2)^2` (`s^2 = r^2 (1 - (1 - u)^(1/3))`). Every surface point a chord
    /// crosses adds its outward shading normal weighted by `w(d)` over the density with which the three disc
    /// families find it (`2 sum_k 3 w(s_k) |ng . axis_k| / (pi r^2)`, `s_k` its distance from axis k through the hit:
    /// the balance heuristic over the probes); surface
    /// facing away from the hit (the far side of a sheet thinner than the radius) is skipped. The sum, normalised,
    /// replaces the normal; a normal a material program bent keeps its bend relative to it.
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn round_edges(
        &self,
        sp: &PixelSampler,
        vertex: u32,
        hit: &Hit,
        surf: &SurfacePoint,
        ns: Vec3,
        time: f32,
        rays: &mut u64,
    ) -> Option<Vec3> {
        let round = self.geo.instances.get(hit.instance_id as usize)?.edges;
        if round.radius <= 0.0 {
            return None;
        }
        let r = round.radius;
        if r <= MIN_RELATIVE_RADIUS * surf.p.abs().max_element() {
            return None;
        }
        let r2 = r * r;
        let (t, b) = orthonormal_basis(surf.ng);
        let axes = [surf.ng, t, b];
        let own = self.outward_sign(hit.instance_id);
        let base = surf.ns * own;
        let density = |offset: Vec3, d2: f32, ng: Vec3| -> f32 {
            let mut p = 0.0;
            for a in axes {
                let along = offset.dot(a);
                p += kernel(d2 - along * along, r2) * ng.dot(a).abs();
            }
            PROBES_PER_AXIS * 3.0 * p / (PI * r2)
        };
        let mut sum = Vec3::ZERO;
        let mut bent = false;
        for k in 0..EDGE_PROBES as usize {
            let ai = k / 2;
            let a = axes[ai];
            let (du, dv) = (axes[(ai + 1) % 3], axes[(ai + 2) % 3]);
            let u = sp.get_2d(edge_dim(vertex, 2 * ai as u32));
            let s = r * (1.0 - (1.0 - u.x).cbrt()).max(0.0).sqrt();
            let phi = 2.0 * PI * u.y;
            let half = (r2 - s * s).max(0.0).sqrt();
            if half <= 0.0 {
                continue;
            }
            let side = if k % 2 == 0 { 1.0 } else { -1.0 };
            let q = surf.p + (du * (s * phi.cos()) + dv * (s * phi.sin())) * side;
            let mut ray = Ray::with_range(q + a * half, -a, 0.0, 2.0 * half).at_time(time);
            for _ in 0..EDGE_MAX_HITS {
                *rays += 1;
                let Some(h) = self.geo.scene.closest_hit(&ray, ANY_RAY) else { break };
                ray.tmin = h.t;
                if h.instance_id != hit.instance_id && !(round.other_parts && self.blends(h.instance_id)) {
                    continue;
                }
                let Some(x) = self.geo.surface(&h, time) else { continue };
                let offset = x.p - surf.p;
                let d2 = offset.length_squared();
                let pdf = density(offset, d2, h.ng);
                if d2 >= r2 || pdf <= 0.0 {
                    continue;
                }
                let n = x.ns * self.outward_sign(h.instance_id);
                let facing = n.dot(base);
                if facing < 0.0 {
                    continue;
                }
                if facing < SAME_NORMAL {
                    bent = true;
                }
                sum += n * (kernel(d2, r2) / pdf);
            }
        }
        if !bent {
            return None;
        }
        let rounded = sum.try_normalize().filter(|n| n.is_finite())? * own;
        if ns == surf.ns {
            return Some(rounded);
        }
        (ns + rounded - surf.ns).try_normalize().filter(|n| n.is_finite())
    }
}
