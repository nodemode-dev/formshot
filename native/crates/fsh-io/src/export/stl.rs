//! STL, binary or ASCII, in world space (0.12.0).

use super::obj::{line, token, world_parts};
use super::ExportScene;
use crate::error::{IoError, Result};
use std::fmt::Write as _;

/// STL writer options.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct StlOptions {
    /// Write ASCII instead of binary.
    pub ascii: bool,
}

fn facet_normal(a: [f32; 3], b: [f32; 3], c: [f32; 3]) -> [f32; 3] {
    let u = [0, 1, 2].map(|k| b[k] as f64 - a[k] as f64);
    let v = [0, 1, 2].map(|k| c[k] as f64 - a[k] as f64);
    let n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
    let len = (n[0] * n[0] + n[1] * n[1] + n[2] * n[2]).sqrt();
    if len.is_finite() && len > 0.0 {
        [(n[0] / len) as f32, (n[1] / len) as f32, (n[2] / len) as f32]
    } else {
        [0.0; 3]
    }
}

/// Writes the scene as one STL file.
pub fn write_stl(scene: &ExportScene, opts: &StlOptions) -> Result<Vec<u8>> {
    let parts = world_parts(scene)?;
    let total: usize = parts.iter().map(|p| p.indices.len() / 3).sum();
    let triangles = parts.iter().flat_map(|p| p.indices.as_chunks::<3>().0.iter().map(move |t| [p.positions[t[0] as usize], p.positions[t[1] as usize], p.positions[t[2] as usize]]));
    if opts.ascii {
        let name = token(&scene.name, "FormShot");
        let mut s = String::with_capacity(total * 250 + 64);
        writeln!(s, "solid {name}").ok();
        for [a, b, c] in triangles {
            let n = facet_normal(a, b, c);
            writeln!(s, "  facet normal {:e} {:e} {:e}\n    outer loop", n[0] + 0.0, n[1] + 0.0, n[2] + 0.0).ok();
            for p in [a, b, c] {
                writeln!(s, "      vertex {:e} {:e} {:e}", p[0] + 0.0, p[1] + 0.0, p[2] + 0.0).ok();
            }
            writeln!(s, "    endloop\n  endfacet").ok();
        }
        writeln!(s, "endsolid {name}").ok();
        return Ok(s.into_bytes());
    }
    let count = u32::try_from(total).map_err(|_| IoError::InvalidData(format!("{total} triangles are more than a binary STL can hold")))?;
    let mut header = line(&scene.generator);
    if header.is_empty() || header.to_ascii_lowercase().starts_with("solid") {
        header = format!("FormShot {header}").trim().to_string();
    }
    let mut head = [b' '; 80];
    let bytes = header.as_bytes();
    let mut n = bytes.len().min(80);
    while !header.is_char_boundary(n) {
        n -= 1;
    }
    head[..n].copy_from_slice(&bytes[..n]);
    let mut out = Vec::with_capacity(84 + total * 50);
    out.extend_from_slice(&head);
    out.extend_from_slice(&count.to_le_bytes());
    for [a, b, c] in triangles {
        for v in facet_normal(a, b, c).into_iter().chain(a).chain(b).chain(c) {
            out.extend_from_slice(&(v + 0.0).to_le_bytes());
        }
        out.extend_from_slice(&[0, 0]);
    }
    Ok(out)
}
