//! FormShot's material ball: a sphere with an inset band, tilted, on a turned pedestal. Lathe meshes with smooth
//! normals, creased walls and UVs (u around, v along the profile), about 21k triangles in all.

use fsh_core::{Quat, Vec2, Vec3};
use fsh_scene::Mesh;
use std::f32::consts::{PI, TAU};

/// Ball radius in metres.
pub(crate) const RADIUS: f32 = 0.5;
/// Height of the ball's centre above the floor.
pub(crate) const CENTRE_Y: f32 = 0.63;
const COLUMNS: usize = 160;
const BAND: (f32, f32) = (1.22, 1.46);
const BAND_DEPTH: f32 = 0.035;
const TILT: f32 = 0.42;
const TURN: f32 = -0.5;

/// One ring of a lathe profile: radius and height, the profile normal (radial, axial), and v.
#[derive(Clone, Copy)]
struct Ring {
    r: f32,
    y: f32,
    nr: f32,
    ny: f32,
    v: f32,
}

fn sphere_ring(phi: f32, radius: f32, v: f32) -> Ring {
    Ring { r: radius * phi.sin(), y: radius * phi.cos(), nr: phi.sin(), ny: phi.cos(), v }
}

fn arc(from: f32, to: f32, steps: usize, radius: f32, v0: f32, v1: f32) -> Vec<Ring> {
    (0..=steps)
        .map(|i| {
            let t = i as f32 / steps as f32;
            sphere_ring(from + (to - from) * t, radius, v0 + (v1 - v0) * t)
        })
        .collect()
}

/// Profile strips of the ball: cap, upper wall, groove, lower wall, bottom. Each strip is meshed on its own, so the
/// walls keep hard edges.
fn ball_strips() -> Vec<Vec<Ring>> {
    let (a, b) = BAND;
    let inner = RADIUS - BAND_DEPTH;
    let va = a / PI;
    let vb = b / PI;
    let wall = |phi: f32, sign: f32, v: f32| {
        let (n_r, n_y) = (sign * phi.cos(), -sign * phi.sin());
        vec![
            Ring { r: RADIUS * phi.sin(), y: RADIUS * phi.cos(), nr: n_r, ny: n_y, v },
            Ring { r: inner * phi.sin(), y: inner * phi.cos(), nr: n_r, ny: n_y, v: v + 0.004 * sign },
        ]
    };
    vec![
        arc(0.0, a, 38, RADIUS, 0.0, va),
        wall(a, 1.0, va),
        arc(a, b, 8, inner, va + 0.004, vb - 0.004),
        wall(b, -1.0, vb),
        arc(b, PI, 48, RADIUS, vb, 1.0),
    ]
}

fn pedestal_strips() -> Vec<Vec<Ring>> {
    let top = CENTRE_Y - RADIUS + 0.03;
    let neck = 0.17;
    let foot = 0.36;
    let mut flank = Vec::new();
    for i in 0..=10 {
        let t = i as f32 / 10.0;
        let r = foot - 0.02 + (neck - foot + 0.02) * (t * t * (3.0 - 2.0 * t));
        let y = 0.05 + (top - 0.05) * t;
        let dr = -(foot - 0.02 - neck) * 6.0 * t * (1.0 - t);
        let dy = top - 0.05;
        let len = (dr * dr + dy * dy).sqrt().max(1e-6);
        flank.push(Ring { r, y, nr: dy / len, ny: -dr / len, v: 0.2 + 0.6 * t });
    }
    vec![
        vec![Ring { r: 0.0, y: 0.0, nr: 0.0, ny: -1.0, v: 0.0 }, Ring { r: foot, y: 0.0, nr: 0.0, ny: -1.0, v: 0.1 }],
        vec![Ring { r: foot, y: 0.0, nr: 1.0, ny: 0.0, v: 0.1 }, Ring { r: foot, y: 0.035, nr: 1.0, ny: 0.0, v: 0.14 }],
        vec![Ring { r: foot, y: 0.035, nr: 0.0, ny: 1.0, v: 0.14 }, Ring { r: foot - 0.02, y: 0.05, nr: 0.0, ny: 1.0, v: 0.2 }],
        flank,
        vec![Ring { r: neck, y: top, nr: 0.0, ny: 1.0, v: 0.8 }, Ring { r: 0.0, y: top, nr: 0.0, ny: 1.0, v: 1.0 }],
    ]
}

fn lathe(name: &str, strips: &[Vec<Ring>], place: impl Fn(Vec3) -> Vec3) -> Mesh {
    let mut positions = Vec::new();
    let mut normals = Vec::new();
    let mut uvs = Vec::new();
    let mut indices = Vec::new();
    for strip in strips {
        let base = positions.len() as u32;
        for ring in strip {
            for c in 0..=COLUMNS {
                let u = c as f32 / COLUMNS as f32;
                let (s, co) = (u * TAU).sin_cos();
                positions.push(place(Vec3::new(ring.r * co, ring.y, ring.r * s)));
                normals.push(place(Vec3::new(ring.nr * co, ring.ny, ring.nr * s)) - place(Vec3::ZERO));
                uvs.push(Vec2::new(u, 1.0 - ring.v));
            }
        }
        let row = (COLUMNS + 1) as u32;
        for k in 0..strip.len().saturating_sub(1) {
            for c in 0..COLUMNS as u32 {
                let a = base + k as u32 * row + c;
                let (b, d, e) = (a + 1, a + row, a + row + 1);
                for tri in [[a, d, b], [b, d, e]] {
                    let [p0, p1, p2] = tri.map(|i| positions[i as usize]);
                    let n = (p1 - p0).cross(p2 - p0);
                    if n.length() < 1e-12 {
                        continue;
                    }
                    let avg = normals[tri[0] as usize] + normals[tri[1] as usize] + normals[tri[2] as usize];
                    if n.dot(avg) < 0.0 {
                        indices.extend_from_slice(&[tri[0], tri[2], tri[1]]);
                    } else {
                        indices.extend_from_slice(&tri);
                    }
                }
            }
        }
    }
    let normals = normals.into_iter().map(|n| n.normalize()).collect();
    let mut m = Mesh::new(name, positions, indices).unwrap_or_default();
    m.normals = normals;
    m.uvs = vec![uvs];
    let _ = m.validate();
    m
}

/// The ball (wears the preset) and the pedestal (neutral), in metres, standing on y = 0.
pub(crate) fn meshes() -> (Mesh, Mesh) {
    let spin = Quat::from_axis_angle(Vec3::Y, TURN) * Quat::from_axis_angle(Vec3::X, TILT);
    let ball = lathe("Material ball", &ball_strips(), |p| spin.rotate(p) + Vec3::new(0.0, CENTRE_Y, 0.0));
    let pedestal = lathe("Pedestal", &pedestal_strips(), |p| p);
    (ball, pedestal)
}
