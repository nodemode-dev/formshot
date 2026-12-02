use crate::error::{positive, Result, SceneError};
use crate::mesh::Mesh;
use fsh_core::math::PI;
use fsh_core::{Vec2, Vec3};
use serde::{Deserialize, Serialize};

/// A primitive shape with its parameters; all sizes in metres.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Primitive {
    /// Plane on XZ facing +Y, centred at the origin.
    Plane {
        #[serde(default = "one")]
        width: f32,
        #[serde(default = "one")]
        depth: f32,
        #[serde(default = "one_u")]
        subdivisions: u32,
    },
    /// Axis-aligned cube centred at the origin with per-face normals.
    Cube {
        #[serde(default = "one")]
        size: f32,
    },
    /// UV sphere centred at the origin.
    Sphere {
        #[serde(default = "half")]
        radius: f32,
        #[serde(default = "segs")]
        segments: u32,
        #[serde(default = "rings")]
        rings: u32,
    },
    /// Cylinder along Y centred at the origin.
    Cylinder {
        #[serde(default = "half")]
        radius: f32,
        #[serde(default = "one")]
        height: f32,
        #[serde(default = "segs")]
        segments: u32,
        #[serde(default = "yes")]
        capped: bool,
    },
}

fn one() -> f32 {
    1.0
}
fn half() -> f32 {
    0.5
}
fn one_u() -> u32 {
    1
}
fn segs() -> u32 {
    48
}
fn rings() -> u32 {
    24
}
fn yes() -> bool {
    true
}

const MAX_SEGMENTS: u32 = 4096;

impl Primitive {
    /// Stable kind name.
    pub fn kind_name(&self) -> &'static str {
        match self {
            Primitive::Plane { .. } => "plane",
            Primitive::Cube { .. } => "cube",
            Primitive::Sphere { .. } => "sphere",
            Primitive::Cylinder { .. } => "cylinder",
        }
    }

    /// Builds the mesh.
    pub fn build(&self) -> Result<Mesh> {
        match *self {
            Primitive::Plane { width, depth, subdivisions } => plane(width, depth, subdivisions),
            Primitive::Cube { size } => cube(size),
            Primitive::Sphere { radius, segments, rings } => uv_sphere(radius, segments, rings),
            Primitive::Cylinder { radius, height, segments, capped } => cylinder(radius, height, segments, capped),
        }
    }
}

fn count(field: &str, v: u32, lo: u32) -> Result<()> {
    if v < lo || v > MAX_SEGMENTS {
        Err(SceneError::value(field, format!("{v} is outside {lo}..{MAX_SEGMENTS}")))
    } else {
        Ok(())
    }
}

#[derive(Default)]
struct Builder {
    p: Vec<Vec3>,
    n: Vec<Vec3>,
    uv: Vec<Vec2>,
    i: Vec<u32>,
}

impl Builder {
    fn vert(&mut self, p: Vec3, n: Vec3, uv: Vec2) -> u32 {
        self.p.push(p);
        self.n.push(n);
        self.uv.push(uv);
        (self.p.len() - 1) as u32
    }

    fn tri(&mut self, a: u32, b: u32, c: u32) {
        self.i.extend_from_slice(&[a, b, c]);
    }

    fn quad(&mut self, a: u32, b: u32, c: u32, d: u32) {
        self.tri(a, b, c);
        self.tri(a, c, d);
    }

    fn finish(self, name: &str) -> Result<Mesh> {
        let mut m = Mesh::new(name, self.p, self.i)?;
        m.normals = self.n;
        m.uvs = vec![self.uv];
        m.validate()?;
        Ok(m)
    }
}

/// Plane on XZ facing +Y, `subdivisions` quads per side.
pub fn plane(width: f32, depth: f32, subdivisions: u32) -> Result<Mesh> {
    positive("width", width)?;
    positive("depth", depth)?;
    count("subdivisions", subdivisions, 1)?;
    let s = subdivisions;
    let mut b = Builder::default();
    for z in 0..=s {
        for x in 0..=s {
            let u = x as f32 / s as f32;
            let v = z as f32 / s as f32;
            b.vert(Vec3::new((u - 0.5) * width, 0.0, (v - 0.5) * depth), Vec3::Y, Vec2::new(u, 1.0 - v));
        }
    }
    let row = s + 1;
    for z in 0..s {
        for x in 0..s {
            let a = z * row + x;
            b.quad(a, a + row, a + row + 1, a + 1);
        }
    }
    b.finish("Plane")
}

/// Cube of edge `size` with 24 vertices (per-face normals and UVs).
pub fn cube(size: f32) -> Result<Mesh> {
    positive("size", size)?;
    let h = size * 0.5;
    let faces: [(Vec3, Vec3, Vec3); 6] = [
        (Vec3::X, Vec3::new(0.0, 0.0, -1.0), Vec3::Y),
        (Vec3::new(-1.0, 0.0, 0.0), Vec3::Z, Vec3::Y),
        (Vec3::Y, Vec3::X, Vec3::new(0.0, 0.0, -1.0)),
        (Vec3::new(0.0, -1.0, 0.0), Vec3::X, Vec3::Z),
        (Vec3::Z, Vec3::X, Vec3::Y),
        (Vec3::new(0.0, 0.0, -1.0), Vec3::new(-1.0, 0.0, 0.0), Vec3::Y),
    ];
    let mut b = Builder::default();
    for (n, u, v) in faces {
        let c = n * h;
        let a = b.vert(c - u * h - v * h, n, Vec2::new(0.0, 0.0));
        let b1 = b.vert(c + u * h - v * h, n, Vec2::new(1.0, 0.0));
        let c1 = b.vert(c + u * h + v * h, n, Vec2::new(1.0, 1.0));
        let d = b.vert(c - u * h + v * h, n, Vec2::new(0.0, 1.0));
        b.quad(a, b1, c1, d);
    }
    b.finish("Cube")
}

/// UV sphere with `segments` around and `rings` from pole to pole.
pub fn uv_sphere(radius: f32, segments: u32, rings: u32) -> Result<Mesh> {
    positive("radius", radius)?;
    count("segments", segments, 3)?;
    count("rings", rings, 2)?;
    let mut b = Builder::default();
    for r in 0..=rings {
        let v = r as f32 / rings as f32;
        let theta = v * PI;
        for s in 0..=segments {
            let u = s as f32 / segments as f32;
            let phi = u * 2.0 * PI;
            let n = Vec3::new(theta.sin() * phi.sin(), theta.cos(), theta.sin() * phi.cos());
            b.vert(n * radius, n, Vec2::new(u, 1.0 - v));
        }
    }
    let row = segments + 1;
    for r in 0..rings {
        for s in 0..segments {
            let a = r * row + s;
            let (b0, c0, d0) = (a + row, a + row + 1, a + 1);
            if r != 0 {
                b.tri(a, b0, d0);
            }
            if r != rings - 1 {
                b.tri(d0, b0, c0);
            }
        }
    }
    b.finish("Sphere")
}

/// Cylinder along Y, optionally capped, with hard edges at the caps.
pub fn cylinder(radius: f32, height: f32, segments: u32, capped: bool) -> Result<Mesh> {
    positive("radius", radius)?;
    positive("height", height)?;
    count("segments", segments, 3)?;
    let h = height * 0.5;
    let mut b = Builder::default();
    for s in 0..=segments {
        let u = s as f32 / segments as f32;
        let phi = u * 2.0 * PI;
        let n = Vec3::new(phi.sin(), 0.0, phi.cos());
        b.vert(Vec3::new(n.x * radius, -h, n.z * radius), n, Vec2::new(u, 0.0));
        b.vert(Vec3::new(n.x * radius, h, n.z * radius), n, Vec2::new(u, 1.0));
    }
    for s in 0..segments {
        let a = 2 * s;
        b.quad(a, a + 2, a + 3, a + 1);
    }
    if capped {
        for (y, n) in [(h, Vec3::Y), (-h, Vec3::new(0.0, -1.0, 0.0))] {
            let centre = b.vert(Vec3::new(0.0, y, 0.0), n, Vec2::new(0.5, 0.5));
            let first = b.p.len() as u32;
            for s in 0..=segments {
                let phi = s as f32 / segments as f32 * 2.0 * PI;
                let (sx, cz) = (phi.sin(), phi.cos());
                let v = if y > 0.0 { 0.5 - 0.5 * cz } else { 0.5 + 0.5 * cz };
                b.vert(Vec3::new(sx * radius, y, cz * radius), n, Vec2::new(0.5 + 0.5 * sx, v));
            }
            for s in 0..segments {
                if y > 0.0 {
                    b.tri(centre, first + s, first + s + 1);
                } else {
                    b.tri(centre, first + s + 1, first + s);
                }
            }
        }
    }
    b.finish("Cylinder")
}
