use crate::error::{CadError, Result};

/// `FCBM` in little-endian order, the first word of a worker `.mesh` file.
pub const MAGIC: u32 = 0x4D42_4346;
/// Layout version this parser reads.
pub const VERSION: u32 = 1;
/// Header size in bytes: 18 words, then the bounding box as six floats.
pub const HEADER: usize = 96;

/// One B-rep face's run of triangles.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct FaceRun {
    /// Face index in the shape's face map (0-based).
    pub face: u32,
    /// First triangle of the run.
    pub first: u32,
    /// Triangle count.
    pub count: u32,
    /// OpenCascade surface kind.
    pub kind: u32,
}

/// The triangles of one tessellated body, in millimetres, as the worker wrote them.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct BodyMesh {
    /// Positions.
    pub positions: Vec<[f32; 3]>,
    /// Normals, one per position (zero where the worker had none).
    pub normals: Vec<[f32; 3]>,
    /// Triangle list.
    pub indices: Vec<u32>,
    /// Face index of each triangle.
    pub tri_face: Vec<u32>,
    /// Face runs.
    pub faces: Vec<FaceRun>,
}

impl BodyMesh {
    /// Number of triangles.
    pub fn triangle_count(&self) -> usize {
        self.indices.len() / 3
    }
}

fn bad(msg: impl Into<String>) -> CadError {
    CadError::Protocol(format!("the tessellation file is damaged: {}", msg.into()))
}

fn word(b: &[u8], i: usize) -> u32 {
    u32::from_le_bytes([b[i * 4], b[i * 4 + 1], b[i * 4 + 2], b[i * 4 + 3]])
}

fn section<'a>(b: &'a [u8], offset: u32, count: usize, size: usize, what: &str) -> Result<&'a [u8]> {
    let start = offset as usize;
    let len = count.checked_mul(size).ok_or_else(|| bad(format!("{what} size overflows")))?;
    let end = start.checked_add(len).ok_or_else(|| bad(format!("{what} size overflows")))?;
    if count > 0 && (start < HEADER || !start.is_multiple_of(4) || end > b.len()) {
        return Err(bad(format!("{what} lies outside the file")));
    }
    Ok(if count == 0 { &[] } else { &b[start..end] })
}

fn floats3(s: &[u8]) -> Vec<[f32; 3]> {
    s.as_chunks::<12>()
        .0
        .iter()
        .map(|c| {
            let f = |k: usize| f32::from_le_bytes([c[k], c[k + 1], c[k + 2], c[k + 3]]);
            [f(0), f(4), f(8)]
        })
        .collect()
}

fn words(s: &[u8]) -> Vec<u32> {
    s.as_chunks::<4>().0.iter().map(|c| u32::from_le_bytes(*c)).collect()
}

/// Parses a worker `.mesh` file; every count and offset is checked against the bytes before anything is read.
pub fn parse(b: &[u8]) -> Result<BodyMesh> {
    if b.len() < HEADER {
        return Err(bad("shorter than its header"));
    }
    if word(b, 0) != MAGIC {
        return Err(bad("wrong magic"));
    }
    if word(b, 1) != VERSION {
        return Err(bad(format!("layout version {} (this FormShot reads {VERSION})", word(b, 1))));
    }
    if word(b, 16) as usize != b.len() {
        return Err(bad(format!("header says {} bytes, file has {}", word(b, 16), b.len())));
    }
    if fsh_io::deflate::crc32(&b[HEADER..]) != word(b, 17) {
        return Err(bad("checksum mismatch"));
    }
    let nv = word(b, 2) as usize;
    let nt = word(b, 3) as usize;
    let nf = word(b, 4) as usize;
    let off = |k: usize| word(b, 8 + k);
    let positions = floats3(section(b, off(0), nv, 12, "positions")?);
    let normals = floats3(section(b, off(1), nv, 12, "normals")?);
    let indices = words(section(b, off(2), nt, 12, "indices")?);
    let tri_face = words(section(b, off(3), nt, 4, "triangle faces")?);
    let face_words = words(section(b, off(4), nf, 16, "face table")?);
    if indices.iter().any(|&i| i as usize >= nv) {
        return Err(bad("a triangle names a vertex that does not exist"));
    }
    if positions.iter().chain(normals.iter()).flatten().any(|v| !v.is_finite()) {
        return Err(bad("a position or normal is not a finite number"));
    }
    let faces: Vec<FaceRun> = face_words
        .as_chunks::<4>()
        .0
        .iter()
        .map(|w| FaceRun { face: w[0], first: w[1], count: w[2], kind: w[3] })
        .collect();
    for f in &faces {
        if (f.first as usize).saturating_add(f.count as usize) > nt {
            return Err(bad("a face run passes the last triangle"));
        }
    }
    Ok(BodyMesh { positions, normals, indices, tri_face, faces })
}
