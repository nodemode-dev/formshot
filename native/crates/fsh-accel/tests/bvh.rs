use fsh_accel::{Intersector, MeshBvh, MASK_ALL};
use fsh_core::math::{Ray, Vec3};

struct Lcg(u64);

impl Lcg {
    fn next(&mut self) -> f32 {
        self.0 = self.0.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
        ((self.0 >> 40) as f32) / ((1u64 << 24) as f32)
    }
    fn range(&mut self, lo: f32, hi: f32) -> f32 {
        lo + (hi - lo) * self.next()
    }
    fn point(&mut self, r: f32) -> Vec3 {
        Vec3::new(self.range(-r, r), self.range(-r, r), self.range(-r, r))
    }
}

/// Moller-Trumbore in f64: the reference the BVH must agree with.
fn reference(o: Vec3, d: Vec3, tri: [Vec3; 3]) -> Option<f64> {
    let f = |v: Vec3| [v.x as f64, v.y as f64, v.z as f64];
    let (o, d, a, b, c) = (f(o), f(d), f(tri[0]), f(tri[1]), f(tri[2]));
    let sub = |p: [f64; 3], q: [f64; 3]| [p[0] - q[0], p[1] - q[1], p[2] - q[2]];
    let cross = |p: [f64; 3], q: [f64; 3]| [p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0]];
    let dot = |p: [f64; 3], q: [f64; 3]| p[0] * q[0] + p[1] * q[1] + p[2] * q[2];
    let (e1, e2) = (sub(b, a), sub(c, a));
    let p = cross(d, e2);
    let det = dot(e1, p);
    if det.abs() < 1e-14 {
        return None;
    }
    let s = sub(o, a);
    let u = dot(s, p) / det;
    let q = cross(s, e1);
    let v = dot(d, q) / det;
    let t = dot(e2, q) / det;
    (u >= 0.0 && v >= 0.0 && u + v <= 1.0 && t > 0.0).then_some(t)
}

fn soup(rng: &mut Lcg, count: usize) -> (Vec<Vec3>, Vec<u32>) {
    let mut positions = Vec::new();
    for _ in 0..count {
        let centre = rng.point(5.0);
        for _ in 0..3 {
            positions.push(centre + rng.point(0.6));
        }
    }
    let indices = (0..positions.len() as u32).collect();
    (positions, indices)
}

#[test]
fn the_bvh_finds_the_same_nearest_triangle_as_testing_every_triangle() {
    let mut rng = Lcg(0x5eed_f00d);
    let (positions, indices) = soup(&mut rng, 3000);
    let bvh = MeshBvh::build(&positions, &indices).unwrap();
    assert_eq!(bvh.triangle_count(), 3000);
    let (mut hits, mut checked) = (0, 0);
    for _ in 0..4000 {
        let origin = rng.point(9.0);
        let target = rng.point(4.0);
        let dir = target - origin;
        let best = (0..indices.len() / 3)
            .filter_map(|i| reference(origin, dir, [positions[3 * i], positions[3 * i + 1], positions[3 * i + 2]]).map(|t| (t, i)))
            .min_by(|a, b| a.0.total_cmp(&b.0));
        let got = bvh.closest_hit(&Ray::new(origin, dir), MASK_ALL);
        match (best, got) {
            (None, None) => {}
            (Some((t, _)), None) => panic!("the BVH missed a triangle at t = {t}"),
            (None, Some(h)) => {
                let corners = bvh.triangle(h.prim).unwrap();
                let grazing = reference(origin, dir, corners).is_none();
                assert!(grazing, "the BVH reported a hit at t = {} that no triangle has", h.t);
            }
            (Some((t, i)), Some(h)) => {
                hits += 1;
                let rel = ((h.t as f64) - t).abs() / t.max(1e-3);
                assert!(rel < 1e-3, "nearest t differs: reference {t}, BVH {}", h.t);
                if h.prim as usize == i {
                    checked += 1;
                }
                assert!(bvh.occluded(&Ray::new(origin, dir), MASK_ALL), "closest_hit found a hit that occluded does not");
            }
        }
    }
    assert!(hits > 500, "too few rays hit anything to mean much: {hits}");
    assert!(checked * 100 >= hits * 99, "the BVH chose another triangle too often: {checked} of {hits}");
}

#[test]
fn rays_through_shared_edges_and_corners_of_a_closed_grid_never_slip_through() {
    let n = 16usize;
    let mut positions = Vec::new();
    for j in 0..=n {
        for i in 0..=n {
            positions.push(Vec3::new(i as f32 / n as f32 * 2.0 - 1.0, 0.0, j as f32 / n as f32 * 2.0 - 1.0));
        }
    }
    let at = |i: usize, j: usize| (j * (n + 1) + i) as u32;
    let mut indices = Vec::new();
    for j in 0..n {
        for i in 0..n {
            indices.extend([at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j), at(i + 1, j + 1), at(i, j + 1)]);
        }
    }
    let bvh = MeshBvh::build(&positions, &indices).unwrap();
    let mut rng = Lcg(42);
    let mut fired = 0;
    for j in 1..n {
        for i in 1..n {
            let corner = positions[at(i, j) as usize];
            let next = positions[at(i + 1, j + 1) as usize];
            let mid_diagonal = (corner + next) * 0.5;
            let mid_edge = (corner + positions[at(i + 1, j) as usize]) * 0.5;
            for target in [corner, mid_diagonal, mid_edge] {
                for _ in 0..4 {
                    let origin = target + Vec3::new(rng.range(-1.0, 1.0), rng.range(0.5, 3.0), rng.range(-1.0, 1.0));
                    let ray = Ray::new(origin, target - origin);
                    let hit = bvh.closest_hit(&ray, MASK_ALL);
                    let h = hit.unwrap_or_else(|| panic!("a ray at {target:?} slipped through the grid"));
                    assert!((h.t - 1.0).abs() < 1e-4, "hit at t = {}, expected 1", h.t);
                    assert!(bvh.occluded(&ray, MASK_ALL));
                    fired += 1;
                }
            }
        }
    }
    assert_eq!(fired, (n - 1) * (n - 1) * 12);
}

#[test]
fn the_ray_range_is_honoured_at_both_ends() {
    let positions = vec![Vec3::new(-1.0, -1.0, 2.0), Vec3::new(1.0, -1.0, 2.0), Vec3::new(0.0, 1.0, 2.0)];
    let bvh = MeshBvh::build(&positions, &[0, 1, 2]).unwrap();
    let o = Vec3::new(0.0, 0.0, 0.0);
    let d = Vec3::new(0.0, 0.0, 1.0);
    assert!(bvh.closest_hit(&Ray::with_range(o, d, 0.0, 3.0), MASK_ALL).is_some());
    assert!(bvh.closest_hit(&Ray::with_range(o, d, 0.0, 1.9), MASK_ALL).is_none(), "a hit beyond tmax was reported");
    assert!(bvh.closest_hit(&Ray::with_range(o, d, 2.1, 9.0), MASK_ALL).is_none(), "a hit before tmin was reported");
    assert!(bvh.closest_hit(&Ray::new(o, d * -1.0), MASK_ALL).is_none(), "a hit behind the origin was reported");
    assert!(!bvh.occluded(&Ray::with_range(o, d, 0.0, 1.9), MASK_ALL), "a shadow ray was blocked by geometry past the light");
}

#[test]
fn broken_input_is_refused_or_skipped_never_a_panic() {
    assert!(MeshBvh::build(&[Vec3::new(0.0, 0.0, 0.0)], &[0, 0]).is_err(), "an index count that is not a multiple of three was taken");
    let nan = Vec3::new(f32::NAN, 0.0, 0.0);
    let positions = vec![Vec3::new(0.0, 0.0, 1.0), Vec3::new(1.0, 0.0, 1.0), Vec3::new(0.0, 1.0, 1.0), nan];
    let bvh = MeshBvh::build(&positions, &[0, 1, 2, 0, 1, 3, 0, 1, 99, 0, 0, 0]).unwrap();
    assert_eq!(bvh.triangle_count(), 1, "triangles with NaN, out-of-range or repeated corners were kept");
    assert_eq!(bvh.source_triangle_count(), 4);
    let hit = bvh.closest_hit(&Ray::new(Vec3::new(0.2, 0.2, 0.0), Vec3::new(0.0, 0.0, 1.0)), MASK_ALL).unwrap();
    assert_eq!(hit.prim, 0);
    let bad = Ray::new(Vec3::new(0.0, 0.0, 0.0), Vec3::new(0.0, 0.0, 0.0));
    assert!(bvh.closest_hit(&bad, MASK_ALL).is_none());
    assert!(MeshBvh::build(&[], &[]).unwrap().closest_hit(&Ray::new(Vec3::new(0.0, 0.0, 0.0), Vec3::new(0.0, 0.0, 1.0)), MASK_ALL).is_none());
}
