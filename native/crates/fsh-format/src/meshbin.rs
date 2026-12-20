//! Binary mesh member (`meshes/<key>.fshmesh`): little endian, 64-byte header, 4-byte aligned arrays.

use crate::error::{FormatError, Result};
use fsh_core::{Vec2, Vec3, Vec4};
use fsh_scene::Mesh;

/// Eight-byte magic at the start of every mesh member.
pub const MAGIC: [u8; 8] = *b"FSHMESH\0";
/// Major version of the mesh layout this build writes.
pub const VERSION_MAJOR: u16 = 1;
/// Minor version of the mesh layout this build writes.
pub const VERSION_MINOR: u16 = 0;
/// Header size in bytes.
pub const HEADER_BYTES: u32 = 64;
/// Flag: normals present.
pub const FLAG_NORMALS: u32 = 1;
/// Flag: tangents present.
pub const FLAG_TANGENTS: u32 = 2;
/// Flag: vertex colours present.
pub const FLAG_COLOURS: u32 = 4;
/// Flag (layout 1.1): a strand section follows the indices.
pub const FLAG_STRANDS: u32 = 8;
/// Minor version written for a strand mesh; triangle meshes stay 1.0 byte for byte.
pub const VERSION_MINOR_STRANDS: u16 = 1;
const KNOWN_FLAGS: u32 = FLAG_NORMALS | FLAG_TANGENTS | FLAG_COLOURS | FLAG_STRANDS;
const MAX_UV_SETS: u32 = 16;
const MAX_NAME: u32 = 64 * 1024;

fn pad4(n: u64) -> u64 {
    (n + 3) & !3
}

/// Encodes a mesh; output is a pure function of the mesh.
pub fn encode(m: &Mesh) -> Result<Vec<u8>> {
    let v = m.positions.len();
    let vc = u32::try_from(v).map_err(|_| FormatError::Document(format!("mesh {:?} has too many vertices", m.name)))?;
    let ic = u32::try_from(m.indices.len())
        .map_err(|_| FormatError::Document(format!("mesh {:?} has too many indices", m.name)))?;
    let name = m.name.as_bytes();
    if name.len() as u32 > MAX_NAME {
        return Err(FormatError::Document(format!("mesh name longer than {MAX_NAME} bytes")));
    }
    let attr = |len: usize, what: &str| -> Result<bool> {
        if len == 0 {
            Ok(false)
        } else if len == v {
            Ok(true)
        } else {
            Err(FormatError::Document(format!("mesh {:?}: {what} has {len} entries for {v} vertices", m.name)))
        }
    };
    let mut flags = 0;
    if attr(m.normals.len(), "normals")? {
        flags |= FLAG_NORMALS;
    }
    if attr(m.tangents.len(), "tangents")? {
        flags |= FLAG_TANGENTS;
    }
    if attr(m.colours.len(), "colours")? {
        flags |= FLAG_COLOURS;
    }
    if m.is_strands() {
        if attr(m.radii.len(), "radii")? && !m.radii.is_empty() {
            flags |= FLAG_STRANDS;
        } else {
            return Err(FormatError::Document(format!("mesh {:?}: strands need a radius per point", m.name)));
        }
    }
    let sc = u32::try_from(m.strands.len()).map_err(|_| FormatError::Document(format!("mesh {:?} has too many strands", m.name)))?;
    if m.uvs.len() as u32 > MAX_UV_SETS {
        return Err(FormatError::Document(format!("mesh {:?} has more than {MAX_UV_SETS} UV sets", m.name)));
    }
    if let Some(s) = m.uvs.iter().find(|s| s.len() != v) {
        return Err(FormatError::Document(format!("mesh {:?}: a UV set has {} entries for {v} vertices", m.name, s.len())));
    }
    let (bmin, bmax) = bounds(&m.positions);
    let total = layout_size(vc, ic, flags, m.uvs.len() as u32, name.len() as u32) + strand_bytes(flags, vc, sc);
    let mut out = Vec::with_capacity(total as usize);
    out.extend_from_slice(&MAGIC);
    out.extend_from_slice(&VERSION_MAJOR.to_le_bytes());
    let minor = if flags & FLAG_STRANDS != 0 { VERSION_MINOR_STRANDS } else { VERSION_MINOR };
    out.extend_from_slice(&minor.to_le_bytes());
    for x in [HEADER_BYTES, vc, ic, flags, m.uvs.len() as u32, name.len() as u32] {
        out.extend_from_slice(&x.to_le_bytes());
    }
    for x in [bmin.x, bmin.y, bmin.z, bmax.x, bmax.y, bmax.z] {
        out.extend_from_slice(&x.to_le_bytes());
    }
    out.extend_from_slice(&0u32.to_le_bytes());
    out.extend_from_slice(name);
    out.resize(pad4(out.len() as u64) as usize, 0);
    let mut f = |x: f32| out.extend_from_slice(&x.to_le_bytes());
    for p in &m.positions {
        f(p.x);
        f(p.y);
        f(p.z);
    }
    for n in &m.normals {
        f(n.x);
        f(n.y);
        f(n.z);
    }
    for t in &m.tangents {
        f(t.x);
        f(t.y);
        f(t.z);
        f(t.w);
    }
    for set in &m.uvs {
        for uv in set {
            f(uv.x);
            f(uv.y);
        }
    }
    for c in &m.colours {
        f(c.x);
        f(c.y);
        f(c.z);
        f(c.w);
    }
    for i in &m.indices {
        out.extend_from_slice(&i.to_le_bytes());
    }
    if flags & FLAG_STRANDS != 0 {
        out.extend_from_slice(&sc.to_le_bytes());
        for c in &m.strands {
            out.extend_from_slice(&c.to_le_bytes());
        }
        for r in &m.radii {
            out.extend_from_slice(&r.to_le_bytes());
        }
    }
    Ok(out)
}

fn strand_bytes(flags: u32, vc: u32, sc: u32) -> u64 {
    if flags & FLAG_STRANDS == 0 {
        0
    } else {
        4 + 4 * sc as u64 + 4 * vc as u64
    }
}

fn bounds(p: &[Vec3]) -> (Vec3, Vec3) {
    if p.is_empty() {
        return (Vec3::ZERO, Vec3::ZERO);
    }
    let mut lo = p[0];
    let mut hi = p[0];
    for q in p {
        lo = lo.min(*q);
        hi = hi.max(*q);
    }
    (lo, hi)
}

fn layout_size(vc: u32, ic: u32, flags: u32, uv_sets: u32, name: u32) -> u64 {
    let v = vc as u64;
    let mut floats = 3 * v;
    if flags & FLAG_NORMALS != 0 {
        floats += 3 * v;
    }
    if flags & FLAG_TANGENTS != 0 {
        floats += 4 * v;
    }
    floats += 2 * v * uv_sets as u64;
    if flags & FLAG_COLOURS != 0 {
        floats += 4 * v;
    }
    HEADER_BYTES as u64 + pad4(name as u64) + 4 * floats + 4 * ic as u64
}

struct Cursor<'a> {
    b: &'a [u8],
    at: usize,
}

impl Cursor<'_> {
    fn u32(&mut self) -> u32 {
        let s = &self.b[self.at..self.at + 4];
        self.at += 4;
        u32::from_le_bytes([s[0], s[1], s[2], s[3]])
    }

    fn f32(&mut self) -> f32 {
        f32::from_bits(self.u32())
    }

    fn vec3s(&mut self, n: usize) -> Vec<Vec3> {
        (0..n).map(|_| Vec3::new(self.f32(), self.f32(), self.f32())).collect()
    }

    fn vec4s(&mut self, n: usize) -> Vec<Vec4> {
        (0..n).map(|_| Vec4::new(self.f32(), self.f32(), self.f32(), self.f32())).collect()
    }
}

/// Decodes and validates a mesh member: header, declared sizes against bytes present (before allocating), finite
/// values, index range and stored bounds.
pub fn decode(member: &str, b: &[u8]) -> Result<Mesh> {
    let bad = |r: String| FormatError::member(member, r);
    if b.len() < HEADER_BYTES as usize {
        return Err(bad(format!("is {} bytes, shorter than the {HEADER_BYTES}-byte mesh header", b.len())));
    }
    if b[..8] != MAGIC {
        return Err(bad("does not start with the FormShot mesh magic".into()));
    }
    let major = u16::from_le_bytes([b[8], b[9]]);
    let minor = u16::from_le_bytes([b[10], b[11]]);
    if major != VERSION_MAJOR {
        return Err(bad(format!(
            "mesh layout {major}.{minor} is not readable by this build (it reads {VERSION_MAJOR}.x)"
        )));
    }
    let mut c = Cursor { b, at: 12 };
    let header = c.u32();
    let vc = c.u32();
    let ic = c.u32();
    let flags = c.u32();
    let uv_sets = c.u32();
    let name_len = c.u32();
    let bmin = Vec3::new(c.f32(), c.f32(), c.f32());
    let bmax = Vec3::new(c.f32(), c.f32(), c.f32());
    if header != HEADER_BYTES {
        return Err(bad(format!("declares a {header}-byte header, expected {HEADER_BYTES}")));
    }
    let newer = minor > VERSION_MINOR_STRANDS;
    if !newer && flags & !KNOWN_FLAGS != 0 {
        return Err(bad(format!("has unknown flags {flags:#x}")));
    }
    if uv_sets > MAX_UV_SETS {
        return Err(bad(format!("declares {uv_sets} UV sets (at most {MAX_UV_SETS})")));
    }
    if name_len > MAX_NAME {
        return Err(bad(format!("declares a {name_len}-byte name (at most {MAX_NAME})")));
    }
    if !ic.is_multiple_of(3) {
        return Err(bad(format!("index count {ic} is not a multiple of 3")));
    }
    let mut need = layout_size(vc, ic, flags & KNOWN_FLAGS, uv_sets, name_len);
    let have = b.len() as u64;
    let mut sc = 0u32;
    if flags & FLAG_STRANDS != 0 && have >= need + 4 {
        let at = need as usize;
        sc = u32::from_le_bytes([b[at], b[at + 1], b[at + 2], b[at + 3]]);
        need += strand_bytes(flags, vc, sc);
    } else if flags & FLAG_STRANDS != 0 {
        need += 4;
    }
    if have < need || (!newer && have != need) {
        return Err(bad(format!(
            "declares {vc} vertices and {ic} indices needing {need} bytes, but holds {have}"
        )));
    }
    c.at = HEADER_BYTES as usize;
    let name = std::str::from_utf8(&b[c.at..c.at + name_len as usize])
        .map_err(|_| bad("has a name that is not UTF-8".into()))?
        .to_string();
    c.at += pad4(name_len as u64) as usize;
    let v = vc as usize;
    let positions = c.vec3s(v);
    let normals = if flags & FLAG_NORMALS != 0 { c.vec3s(v) } else { Vec::new() };
    let tangents = if flags & FLAG_TANGENTS != 0 { c.vec4s(v) } else { Vec::new() };
    let uvs: Vec<Vec<Vec2>> =
        (0..uv_sets).map(|_| (0..v).map(|_| Vec2::new(c.f32(), c.f32())).collect()).collect();
    let colours = if flags & FLAG_COLOURS != 0 { c.vec4s(v) } else { Vec::new() };
    let indices: Vec<u32> = (0..ic).map(|_| c.u32()).collect();
    if let Some(bad_i) = indices.iter().find(|&&i| i >= vc) {
        return Err(bad(format!("index {bad_i} is out of range for {vc} vertices")));
    }
    let (strands, radii) = if flags & FLAG_STRANDS != 0 {
        c.at += 4;
        let counts: Vec<u32> = (0..sc).map(|_| c.u32()).collect();
        let radii: Vec<f32> = (0..vc).map(|_| c.f32()).collect();
        (counts, radii)
    } else {
        (Vec::new(), Vec::new())
    };
    let mut mesh = Mesh::default();
    mesh.name = name;
    mesh.positions = positions;
    mesh.normals = normals;
    mesh.uvs = uvs;
    mesh.colours = colours;
    mesh.tangents = tangents;
    mesh.indices = indices;
    mesh.strands = strands;
    mesh.radii = radii;
    mesh.validate().map_err(|e| bad(e.to_string()))?;
    let (lo, hi) = bounds(&mesh.positions);
    if lo != bmin || hi != bmax {
        return Err(bad("stored bounds disagree with the positions (the data is damaged)".into()));
    }
    Ok(mesh)
}
