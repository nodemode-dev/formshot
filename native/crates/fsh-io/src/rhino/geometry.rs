use super::archive::{children, f32_values, Cursor, Uuid, TC_ANON, TC_CLASS, TC_CLASS_DATA, TC_CLASS_UUID, TC_CLASS_USERDATA, TC_CLASS_USERDATA_HEADER};
use crate::error::{malformed, IoError, Result};
use crate::{RawMesh, Watch};
use fsh_core::{srgb_decode, Mat4, Vec2, Vec3, Vec4};

pub const CLASS_MESH: Uuid = Uuid::parse("4ED7D4E4-E947-11d3-BFE5-0010830122F0");
pub const CLASS_BREP: Uuid = Uuid::parse("60B5DBC5-E660-11d3-BFE4-0010830122F0");
const BREP_ALIASES: [Uuid; 3] = [
    Uuid::parse("F06FC243-A32A-4608-9DD8-A7D2C4CE2A36"),
    Uuid::parse("0705FDEF-3E2A-11d4-800E-0010830122F0"),
    Uuid::parse("2D4CFEDB-3E2A-11d4-800E-0010830122F0"),
];
pub const CLASS_EXTRUSION: Uuid = Uuid::parse("36F53175-72B8-4d47-BF1F-B4E6FC24F4B9");
pub const CLASS_SUBD: Uuid = Uuid::parse("F09BA4D9-455B-42C3-BA3B-E6CCACEF853B");
pub const CLASS_INSTANCE_REF: Uuid = Uuid::parse("F9CFB638-B9D4-4340-87E3-C56E7865D96A");
const V5_EXTRUSION_MESHES: Uuid = Uuid::parse("A8130A3E-E4F3-4CB0-BB8A-F10A473912D0");
const RENDER_MESH_ID: Uuid = Uuid::parse("F5E3BAA9-A7A2-49FD-B8A1-66EB274A5F91");

/// An object written with its class id: the id, the class data and the user data chunks that follow it.
pub struct ClassObject<'a> {
    pub class: Uuid,
    pub data: Cursor<'a>,
    pub userdata: Vec<&'a [u8]>,
}

/// Reads the body of a class chunk (the class id, the class data and any user data); `None` for a null object.
pub fn class_object<'a>(body: Cursor<'a>) -> Result<Option<ClassObject<'a>>> {
    let parts = children(&body.data[body.pos..], body.big)?;
    let mut it = parts.iter();
    let Some(id) = it.next().filter(|c| c.tc == TC_CLASS_UUID) else {
        return malformed("a 3DM object has no class id");
    };
    if !id.leaf_ok() {
        return malformed("a 3DM class id failed its checksum");
    }
    let mut class = body.sub(id.body).uuid()?;
    if class.is_nil() {
        return Ok(None);
    }
    if BREP_ALIASES.contains(&class) {
        class = CLASS_BREP;
    }
    let Some(data) = it.next().filter(|c| c.tc == TC_CLASS_DATA) else {
        return malformed("a 3DM object has no class data");
    };
    let userdata = it.filter(|c| c.tc == TC_CLASS_USERDATA).map(|c| c.body).collect();
    Ok(Some(ClassObject { class, data: body.sub(data.body), userdata }))
}

/// Reads a class chunk at the cursor.
pub fn read_class<'a>(c: &mut Cursor<'a>) -> Result<Option<ClassObject<'a>>> {
    let body = c.expect(TC_CLASS, "an object")?;
    class_object(body)
}

/// The class id and the body of a user data item.
pub fn userdata_item<'a>(body: &'a [u8], big: bool) -> Result<(Uuid, Cursor<'a>)> {
    let mut c = Cursor::new(body, big);
    let (major, _) = c.version()?;
    let class = match major {
        1 => c.uuid()?,
        2 => c.expect(TC_CLASS_USERDATA_HEADER, "a user data header")?.uuid()?,
        _ => return malformed("a 3DM user data item has an unknown version"),
    };
    if major == 1 {
        c.skip(16 + 4 + 128, "a user data header")?;
    }
    let data = c.expect(TC_ANON, "user data")?;
    Ok((class, data))
}

/// What a geometry record turned into.
pub enum Geometry {
    /// A mesh, or the render mesh saved with a surface; true when some faces of a polysurface had no mesh.
    Mesh(Box<RawMesh>, bool),
    /// A polysurface, extrusion or SubD saved without a render mesh (its class id says which).
    NoMesh(Uuid),
    /// A block instance: the definition's id and the placement.
    Instance(Uuid, Mat4),
    /// Something else, skipped by kind.
    Other,
}

/// Reads one geometry object of the object table or of a render mesh list.
pub fn read_geometry(obj: &ClassObject<'_>, watch: &Watch) -> Result<Geometry> {
    let mut d = obj.data;
    let g = match obj.class {
        CLASS_MESH => Geometry::Mesh(Box::new(read_mesh(&mut d, watch)?), false),
        CLASS_BREP => match read_brep(&mut d, watch)? {
            Some((m, partial)) => Geometry::Mesh(Box::new(m), partial),
            None => Geometry::NoMesh(CLASS_BREP),
        },
        CLASS_EXTRUSION => match read_extrusion(&mut d, &obj.userdata, watch)? {
            Some(m) => Geometry::Mesh(Box::new(m), false),
            None => Geometry::NoMesh(CLASS_EXTRUSION),
        },
        CLASS_SUBD => Geometry::NoMesh(CLASS_SUBD),
        CLASS_INSTANCE_REF => {
            let (major, _) = d.version()?;
            if major != 1 {
                return malformed("a 3DM block instance has an unknown version");
            }
            let idef = d.uuid()?;
            let x = d.f64s::<16>()?;
            if x.iter().any(|v| !v.is_finite()) {
                return Err(IoError::InvalidData("a block instance has a transform that is not finite".into()));
            }
            let m = Mat4::from_rows([
                [x[0] as f32, x[1] as f32, x[2] as f32, x[3] as f32],
                [x[4] as f32, x[5] as f32, x[6] as f32, x[7] as f32],
                [x[8] as f32, x[9] as f32, x[10] as f32, x[11] as f32],
                [x[12] as f32, x[13] as f32, x[14] as f32, x[15] as f32],
            ]);
            Geometry::Instance(idef, m)
        }
        _ => Geometry::Other,
    };
    Ok(g)
}

/// Reads a class chunk that must hold a mesh.
fn read_mesh_object(c: &mut Cursor<'_>, watch: &Watch) -> Result<Option<RawMesh>> {
    let Some(obj) = read_class(c)? else { return Ok(None) };
    if obj.class != CLASS_MESH {
        return Ok(None);
    }
    let mut d = obj.data;
    read_mesh(&mut d, watch).map(Some)
}

/// Joins meshes into one (the faces of a polysurface's render mesh).
fn join(meshes: Vec<RawMesh>) -> RawMesh {
    let mut out = RawMesh::default();
    let all_n = meshes.iter().all(|m| m.normals.len() == m.positions.len());
    let all_uv = meshes.iter().all(|m| m.uvs.first().is_some_and(|u| u.len() == m.positions.len()));
    let any_c = meshes.iter().any(|m| !m.colours.is_empty());
    let mut uv = Vec::new();
    for m in meshes {
        let base = out.positions.len() as u32;
        out.indices.extend(m.indices.iter().map(|i| i + base));
        if all_n {
            out.normals.extend_from_slice(&m.normals);
        }
        if all_uv {
            if let Some(u) = m.uvs.first() {
                uv.extend_from_slice(u);
            }
        }
        if any_c {
            if m.colours.len() == m.positions.len() {
                out.colours.extend_from_slice(&m.colours);
            } else {
                out.colours.extend(std::iter::repeat_n(Vec4::new(1.0, 1.0, 1.0, 1.0), m.positions.len()));
            }
        }
        out.positions.extend_from_slice(&m.positions);
    }
    if all_uv && !out.positions.is_empty() {
        out.uvs.push(uv);
    }
    out
}

fn skip_chunk(c: &mut Cursor<'_>) -> Result<()> {
    c.chunk().map(|_| ())
}

/// Reads a polysurface: its topology is skipped by chunk, then the render mesh of each face is read.
fn read_brep(d: &mut Cursor<'_>, watch: &Watch) -> Result<Option<(RawMesh, bool)>> {
    let (major, minor) = d.version()?;
    if major != 3 {
        return Ok(None);
    }
    for _ in 0..8 {
        skip_chunk(d)?;
    }
    d.skip(48, "a polysurface box")?;
    if minor < 1 {
        return Ok(None);
    }
    let mut list = d.expect(TC_ANON, "the render meshes")?;
    let mut faces = Vec::new();
    let mut missing = 0usize;
    while !list.at_end() {
        if list.u8()? == 0 {
            missing += 1;
            continue;
        }
        match read_mesh_object(&mut list, watch)? {
            Some(m) => faces.push(m),
            None => missing += 1,
        }
    }
    if faces.is_empty() {
        return Ok(None);
    }
    Ok(Some((join(faces), missing > 0)))
}

/// Reads an extrusion: the profile is skipped, then the mesh cache (V6 and later) or the V5 display mesh user data.
fn read_extrusion(d: &mut Cursor<'_>, userdata: &[&[u8]], watch: &Watch) -> Result<Option<RawMesh>> {
    let (major, minor, mut c) = d.versioned_chunk("an extrusion")?;
    if major == 1 {
        skip_chunk(&mut c)?;
        c.skip(8 * (6 + 2 + 3), "an extrusion")?;
        c.skip(2, "an extrusion")?;
        c.skip(8 * (3 + 3 + 2), "an extrusion")?;
        c.skip(1, "an extrusion")?;
        if minor >= 3 {
            c.skip(4 + 2, "an extrusion")?;
            if let Some(m) = read_mesh_cache(&mut c, watch)? {
                return Ok(Some(m));
            }
        }
    }
    for ud in userdata {
        let Ok((class, mut body)) = userdata_item(ud, d.big) else { continue };
        if class == V5_EXTRUSION_MESHES {
            if let Some(m) = read_mesh_object(&mut body, watch)? {
                return Ok(Some(m));
            }
        }
    }
    Ok(None)
}

/// Reads a mesh cache (render, analysis and preview meshes by id) and returns the render mesh, else the first mesh.
fn read_mesh_cache(c: &mut Cursor<'_>, watch: &Watch) -> Result<Option<RawMesh>> {
    let (major, _, mut list) = c.versioned_chunk("a mesh cache")?;
    if major != 1 {
        return Ok(None);
    }
    let mut first = None;
    loop {
        match list.u8()? {
            0 => break,
            1 => {}
            _ => return malformed("a 3DM mesh cache is damaged"),
        }
        let (imajor, _, mut item) = list.versioned_chunk("a mesh cache item")?;
        if imajor != 1 {
            continue;
        }
        let id = item.uuid()?;
        let Some(m) = read_mesh_object(&mut item, watch)? else { continue };
        if id == RENDER_MESH_ID {
            return Ok(Some(m));
        }
        if first.is_none() {
            first = Some(m);
        }
    }
    Ok(first)
}

/// Reads the class data of a mesh: vertices, faces as triangles and quads, normals, texture coordinates and colours.
pub fn read_mesh(d: &mut Cursor<'_>, watch: &Watch) -> Result<RawMesh> {
    let (major, _) = d.version()?;
    if major != 1 && major != 3 {
        return Err(IoError::Unsupported(format!("3DM mesh version {major}")));
    }
    let vcount = d.i32()?;
    let fcount = d.i32()?;
    if vcount < 0 || fcount < 0 {
        return malformed("a 3DM mesh has a negative count");
    }
    let (vcount, fcount) = (vcount as usize, fcount as usize);
    d.skip(80 + 64 + 4, "a mesh header")?;
    if d.u8()? != 0 {
        skip_chunk(d)?;
    }
    for _ in 0..4 {
        if d.u8()? != 0 {
            skip_chunk(d)?;
        }
    }
    let size = d.i32()?;
    let width = match size {
        1 | 2 | 4 => size as usize,
        _ if fcount == 0 => 0,
        _ => return malformed("a 3DM mesh has an unknown face index size"),
    };
    let fbytes = d.bytes(fcount.saturating_mul(4 * width), "the mesh faces")?;
    let mut faces = Vec::with_capacity(if width == 0 { 0 } else { fcount });
    for (k, f) in fbytes.chunks_exact(4 * width.max(1)).enumerate() {
        watch.poll(k)?;
        let idx = |i: usize| -> u32 {
            match width {
                1 => f[i] as u32,
                2 => u16::from_le_bytes([f[2 * i], f[2 * i + 1]]) as u32,
                _ => u32::from_le_bytes([f[4 * i], f[4 * i + 1], f[4 * i + 2], f[4 * i + 3]]),
            }
        };
        faces.push([idx(0), idx(1), idx(2), idx(3)]);
    }
    let (v, n, t, col) = if major == 1 {
        let v = old_array(d, 12)?;
        let n = old_array(d, 12)?;
        let t = old_array(d, 8)?;
        let _k = old_array(d, 16)?;
        let c = old_array(d, 4)?;
        (v, n, t, c)
    } else if vcount > 0 {
        let v = d.compressed(vcount * 12, "vertex")?.unwrap_or_default();
        let n = d.compressed(vcount * 12, "normal")?.unwrap_or_default();
        let t = d.compressed(vcount * 8, "texture coordinate")?.unwrap_or_default();
        skip_compressed(d, vcount * 16)?;
        let c = d.compressed(vcount * 4, "vertex colour")?.unwrap_or_default();
        (v, n, t, c)
    } else {
        Default::default()
    };
    let nv = v.len() / 12;
    if major == 1 && nv != vcount {
        return malformed("a 3DM mesh has a vertex count that does not match its vertices");
    }
    let mut m = RawMesh { positions: Vec::with_capacity(nv), ..Default::default() };
    let mut it = f32_values(&v);
    while let (Some(x), Some(y), Some(z)) = (it.next(), it.next(), it.next()) {
        m.positions.push(Vec3::new(x, y, z));
    }
    if m.positions.iter().any(|p| !p.is_finite()) {
        return Err(IoError::InvalidData("a 3DM mesh has vertices that are not finite".into()));
    }
    if n.len() == nv * 12 && nv > 0 {
        let mut it = f32_values(&n);
        while let (Some(x), Some(y), Some(z)) = (it.next(), it.next(), it.next()) {
            m.normals.push(Vec3::new(x, y, z));
        }
        if m.normals.iter().any(|p| !p.is_finite()) {
            m.normals.clear();
        }
    }
    if t.len() == nv * 8 && nv > 0 {
        let mut it = f32_values(&t);
        let mut uv = Vec::with_capacity(nv);
        while let (Some(x), Some(y)) = (it.next(), it.next()) {
            uv.push(Vec2::new(x, y));
        }
        if uv.iter().all(|p| p.x.is_finite() && p.y.is_finite()) {
            m.uvs.push(uv);
        }
    }
    if col.len() == nv * 4 && nv > 0 {
        m.colours = col
            .as_chunks::<4>()
            .0
            .iter()
            .map(|c| {
                Vec4::new(
                    srgb_decode(c[0] as f32 / 255.0),
                    srgb_decode(c[1] as f32 / 255.0),
                    srgb_decode(c[2] as f32 / 255.0),
                    1.0 - c[3] as f32 / 255.0,
                )
            })
            .collect();
    }
    let nv32 = nv as u32;
    m.indices.reserve(faces.len() * 3);
    for f in faces {
        if f.iter().any(|&i| i >= nv32) {
            continue;
        }
        m.indices.extend_from_slice(&[f[0], f[1], f[2]]);
        if f[2] != f[3] {
            m.indices.extend_from_slice(&[f[0], f[2], f[3]]);
        }
    }
    Ok(m)
}

/// An uncompressed array (version 1 meshes): a count, then `width` bytes per element.
fn old_array(d: &mut Cursor<'_>, width: usize) -> Result<Vec<u8>> {
    let n = d.i32()?;
    if n <= 0 {
        return Ok(Vec::new());
    }
    Ok(d.bytes((n as usize).saturating_mul(width), "a mesh array")?.to_vec())
}

/// Steps over a compressed buffer without expanding it.
fn skip_compressed(d: &mut Cursor<'_>, expect: usize) -> Result<()> {
    let size = d.u32()? as usize;
    if size == 0 {
        return Ok(());
    }
    if size != expect {
        return malformed("a 3DM mesh buffer has the wrong size");
    }
    d.skip(4, "a buffer")?;
    match d.u8()? {
        0 => d.skip(size, "a buffer"),
        1 => skip_chunk(d),
        _ => malformed("a 3DM buffer names an unknown compression method"),
    }
}
