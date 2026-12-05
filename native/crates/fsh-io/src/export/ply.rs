//! PLY, binary little endian or ASCII, in world space (0.12.0).

use super::obj::{line, world_parts, WorldPart};
use super::ExportScene;
use crate::error::{IoError, Result};
use fsh_core::srgb_encode;
use std::fmt::Write as _;

/// PLY writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct PlyOptions {
    /// Write ASCII instead of binary.
    pub ascii: bool,
}

fn smooth_normals(part: &WorldPart) -> Vec<[f32; 3]> {
    let mut acc = vec![[0.0f64; 3]; part.positions.len()];
    for t in part.indices.as_chunks::<3>().0 {
        let p =|i: u32| part.positions[i as usize].map(|v| v as f64);
        let (a, b, c) = (p(t[0]), p(t[1]), p(t[2]));
        let u = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
        let v = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
        let n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
        for &i in t {
            for k in 0..3 {
                acc[i as usize][k] += n[k];
            }
        }
    }
    acc.iter()
        .map(|n| {
            let len = (n[0] * n[0] + n[1] * n[1] + n[2] * n[2]).sqrt();
            if len > 0.0 && len.is_finite() {
                [(n[0] / len) as f32, (n[1] / len) as f32, (n[2] / len) as f32]
            } else {
                [0.0, 0.0, 1.0]
            }
        })
        .collect()
}

fn byte(v: f32) -> u8 {
    (v.clamp(0.0, 1.0) * 255.0 + 0.5) as u8
}

fn comment(text: &str) -> String {
    line(text).replace("end_header", "end header")
}

/// Writes the scene as one PLY file.
pub fn write_ply(scene: &ExportScene, opts: &PlyOptions) -> Result<Vec<u8>> {
    let parts = world_parts(scene)?;
    let vertices: usize = parts.iter().map(|p| p.positions.len()).sum();
    let faces: usize = parts.iter().map(|p| p.indices.len() / 3).sum();
    if vertices > i32::MAX as usize || faces > i32::MAX as usize {
        return Err(IoError::InvalidData("the scene is larger than a PLY file can index".into()));
    }
    let with_n = parts.iter().any(|p| !p.normals.is_empty());
    let with_uv = parts.iter().any(|p| !p.uvs.is_empty());
    let with_c = parts.iter().any(|p| !p.colours.is_empty());

    let mut head = String::from("ply\n");
    head.push_str(if opts.ascii { "format ascii 1.0\n" } else { "format binary_little_endian 1.0\n" });
    for c in [&scene.generator, &scene.copyright] {
        let c = comment(c);
        if !c.is_empty() {
            writeln!(head, "comment {c}").ok();
        }
    }
    writeln!(head, "element vertex {vertices}").ok();
    for p in ["x", "y", "z"] {
        writeln!(head, "property float {p}").ok();
    }
    if with_n {
        for p in ["nx", "ny", "nz"] {
            writeln!(head, "property float {p}").ok();
        }
    }
    if with_uv {
        head.push_str("property float s\nproperty float t\n");
    }
    if with_c {
        for p in ["red", "green", "blue", "alpha"] {
            writeln!(head, "property uchar {p}").ok();
        }
    }
    writeln!(head, "element face {faces}\nproperty list uchar int vertex_indices\nend_header").ok();

    let mut body_text = String::new();
    let mut body_bin: Vec<u8> = Vec::new();
    let mut put = |values: &[f32], colour: Option<[u8; 4]>| {
        if opts.ascii {
            let mut first = true;
            for v in values {
                if !first {
                    body_text.push(' ');
                }
                first = false;
                write!(body_text, "{}", v + 0.0).ok();
            }
            if let Some(c) = colour {
                write!(body_text, " {} {} {} {}", c[0], c[1], c[2], c[3]).ok();
            }
            body_text.push('\n');
        } else {
            for v in values {
                body_bin.extend_from_slice(&(v + 0.0).to_le_bytes());
            }
            if let Some(c) = colour {
                body_bin.extend_from_slice(&c);
            }
        }
    };
    for part in &parts {
        let computed = if with_n && part.normals.is_empty() { smooth_normals(part) } else { Vec::new() };
        for (i, p) in part.positions.iter().enumerate() {
            let mut row: Vec<f32> = p.to_vec();
            if with_n {
                row.extend_from_slice(&part.normals.get(i).copied().unwrap_or_else(|| computed[i]));
            }
            if with_uv {
                row.extend_from_slice(&part.uvs.get(i).copied().unwrap_or([0.0, 0.0]));
            }
            let colour = with_c.then(|| {
                let c = part.colours.get(i).copied().unwrap_or([1.0; 4]);
                [byte(srgb_encode(c[0])), byte(srgb_encode(c[1])), byte(srgb_encode(c[2])), byte(c[3])]
            });
            put(&row, colour);
        }
    }
    let mut base = 0u32;
    for part in &parts {
        for t in part.indices.as_chunks::<3>().0 {
            let (a, b, c) = (base + t[0], base + t[1], base + t[2]);
            if opts.ascii {
                writeln!(body_text, "3 {a} {b} {c}").ok();
            } else {
                body_bin.push(3);
                for i in [a, b, c] {
                    body_bin.extend_from_slice(&(i as i32).to_le_bytes());
                }
            }
        }
        base += part.positions.len() as u32;
    }
    let mut out = head.into_bytes();
    if opts.ascii {
        out.extend_from_slice(body_text.as_bytes());
    } else {
        out.extend_from_slice(&body_bin);
    }
    Ok(out)
}
