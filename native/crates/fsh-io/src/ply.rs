use crate::error::{malformed, IoError, Result};
use crate::raw::{RawMesh, RawNode, RawScene};
use crate::triangulate::triangulate;
use crate::watch::{Stage, Watch};
use fsh_core::{srgb_decode, Vec2, Vec3, Vec4};

#[derive(Clone, Copy, PartialEq)]
enum Ty {
    I8,
    U8,
    I16,
    U16,
    I32,
    U32,
    F32,
    F64,
}

impl Ty {
    fn parse(s: &str) -> Result<Ty> {
        Ok(match s {
            "char" | "int8" => Ty::I8,
            "uchar" | "uint8" => Ty::U8,
            "short" | "int16" => Ty::I16,
            "ushort" | "uint16" => Ty::U16,
            "int" | "int32" => Ty::I32,
            "uint" | "uint32" => Ty::U32,
            "float" | "float32" => Ty::F32,
            "double" | "float64" => Ty::F64,
            _ => return malformed(format!("unknown PLY type {s:?}")),
        })
    }

    fn size(self) -> usize {
        match self {
            Ty::I8 | Ty::U8 => 1,
            Ty::I16 | Ty::U16 => 2,
            Ty::I32 | Ty::U32 | Ty::F32 => 4,
            Ty::F64 => 8,
        }
    }

    fn colour_scale(self) -> Option<f64> {
        match self {
            Ty::U8 | Ty::I8 => Some(255.0),
            Ty::U16 | Ty::I16 => Some(65535.0),
            Ty::U32 | Ty::I32 => Some(4_294_967_295.0),
            _ => None,
        }
    }
}

struct Prop {
    name: String,
    ty: Ty,
    list: Option<Ty>,
}

struct Element {
    name: String,
    count: usize,
    props: Vec<Prop>,
}

#[derive(Clone, Copy, PartialEq)]
enum Enc {
    Ascii,
    Le,
    Be,
}

enum Src<'a> {
    Bin { b: &'a [u8], at: usize, le: bool },
    Text { b: &'a [u8], at: usize },
}

impl Src<'_> {
    fn read(&mut self, ty: Ty) -> Result<f64> {
        match self {
            Src::Bin { b, at, le } => {
                let n = ty.size();
                let s = b.get(*at..*at + n).ok_or_else(|| IoError::Malformed("PLY data ends early".into()))?;
                *at += n;
                let mut a = [0u8; 8];
                a[..n].copy_from_slice(s);
                if !*le {
                    a[..n].reverse();
                }
                Ok(match ty {
                    Ty::I8 => a[0] as i8 as f64,
                    Ty::U8 => a[0] as f64,
                    Ty::I16 => i16::from_le_bytes([a[0], a[1]]) as f64,
                    Ty::U16 => u16::from_le_bytes([a[0], a[1]]) as f64,
                    Ty::I32 => i32::from_le_bytes([a[0], a[1], a[2], a[3]]) as f64,
                    Ty::U32 => u32::from_le_bytes([a[0], a[1], a[2], a[3]]) as f64,
                    Ty::F32 => f32::from_le_bytes([a[0], a[1], a[2], a[3]]) as f64,
                    Ty::F64 => f64::from_le_bytes(a),
                })
            }
            Src::Text { b, at } => {
                while *at < b.len() && b[*at].is_ascii_whitespace() {
                    *at += 1;
                }
                let start = *at;
                while *at < b.len() && !b[*at].is_ascii_whitespace() {
                    *at += 1;
                }
                if start == *at {
                    return malformed("PLY data ends early");
                }
                let t = std::str::from_utf8(&b[start..*at]).unwrap_or("?");
                t.parse::<f64>().map_err(|_| IoError::Malformed(format!("{t:?} is not a number")))
            }
        }
    }

    fn remaining(&self) -> usize {
        match self {
            Src::Bin { b, at, .. } | Src::Text { b, at } => b.len().saturating_sub(*at),
        }
    }
}

/// True when the bytes start like a PLY file.
pub fn is_ply(bytes: &[u8]) -> bool {
    bytes.starts_with(b"ply\n") || bytes.starts_with(b"ply\r\n")
}

fn header(bytes: &[u8]) -> Result<(Enc, Vec<Element>, usize)> {
    let end_tag = b"end_header";
    let pos = bytes
        .windows(end_tag.len())
        .take(64 * 1024)
        .position(|w| w == end_tag)
        .ok_or_else(|| IoError::Malformed("PLY header has no end_header".into()))?;
    let mut data = pos + end_tag.len();
    while data < bytes.len() && (bytes[data] == b'\r' || bytes[data] == b' ') {
        data += 1;
    }
    if data < bytes.len() && bytes[data] == b'\n' {
        data += 1;
    }
    let text = String::from_utf8_lossy(&bytes[..pos]);
    let mut enc = None;
    let mut elements: Vec<Element> = Vec::new();
    for line in text.lines() {
        let t: Vec<&str> = line.split_whitespace().collect();
        match t.as_slice() {
            ["format", f, ..] => {
                enc = Some(match *f {
                    "ascii" => Enc::Ascii,
                    "binary_little_endian" => Enc::Le,
                    "binary_big_endian" => Enc::Be,
                    _ => return malformed(format!("unknown PLY format {f:?}")),
                })
            }
            ["element", name, count] => {
                let count = count.parse::<usize>().map_err(|_| IoError::Malformed(format!("bad element count {count:?}")))?;
                elements.push(Element { name: name.to_string(), count, props: Vec::new() });
            }
            ["property", "list", ct, it, name] => {
                let e = elements.last_mut().ok_or_else(|| IoError::Malformed("property before any element".into()))?;
                e.props.push(Prop { name: name.to_string(), ty: Ty::parse(it)?, list: Some(Ty::parse(ct)?) });
            }
            ["property", ty, name] => {
                let e = elements.last_mut().ok_or_else(|| IoError::Malformed("property before any element".into()))?;
                e.props.push(Prop { name: name.to_string(), ty: Ty::parse(ty)?, list: None });
            }
            _ => {}
        }
    }
    let enc = enc.ok_or_else(|| IoError::Malformed("PLY header has no format line".into()))?;
    Ok((enc, elements, data))
}

/// Reads ASCII or binary PLY: positions, normals, colours, UVs and polygon faces.
pub fn read_ply(bytes: &[u8], name: &str, watch: &Watch) -> Result<RawScene> {
    watch.step(Stage::Reading, 0.0)?;
    if !is_ply(bytes) {
        return malformed("not a PLY file");
    }
    let (enc, elements, data) = header(bytes)?;
    let body = &bytes[data.min(bytes.len())..];
    let mut src = match enc {
        Enc::Ascii => Src::Text { b: body, at: 0 },
        Enc::Le => Src::Bin { b: body, at: 0, le: true },
        Enc::Be => Src::Bin { b: body, at: 0, le: false },
    };
    let mut scene = RawScene::named(name);
    let mut m = RawMesh { name: name.to_string(), ..Default::default() };
    let mut has_vertex = false;
    for e in &elements {
        let min_size: usize = e
            .props
            .iter()
            .map(|p| match (enc, p.list) {
                (Enc::Ascii, _) => 2,
                (_, Some(c)) => c.size(),
                (_, None) => p.ty.size(),
            })
            .sum::<usize>()
            .max(1);
        if e.count.checked_mul(min_size).is_none_or(|n| n > src.remaining()) {
            return malformed(format!("PLY element {} declares {} entries but the file is too short", e.name, e.count));
        }
        let find = |names: &[&str]| e.props.iter().position(|p| p.list.is_none() && names.contains(&p.name.as_str()));
        let is_vertex = e.name == "vertex" && !has_vertex;
        let is_face = e.name == "face" && m.indices.is_empty();
        let (px, py, pz) = (find(&["x"]), find(&["y"]), find(&["z"]));
        let (nx, ny, nz) = (find(&["nx"]), find(&["ny"]), find(&["nz"]));
        let (cr, cg, cb) = (
            find(&["red", "r", "diffuse_red"]),
            find(&["green", "g", "diffuse_green"]),
            find(&["blue", "b", "diffuse_blue"]),
        );
        let ca = find(&["alpha", "a"]);
        let (tu, tv) = (find(&["s", "u", "texture_u"]), find(&["t", "v", "texture_v"]));
        let list_prop = e
            .props
            .iter()
            .position(|p| p.list.is_some() && (p.name == "vertex_indices" || p.name == "vertex_index"))
            .or_else(|| e.props.iter().position(|p| p.list.is_some()));
        if is_vertex && (px.is_none() || py.is_none() || pz.is_none()) {
            return malformed("PLY vertex element lacks x, y or z");
        }
        let want_n = is_vertex && nx.is_some() && ny.is_some() && nz.is_some();
        let want_c = is_vertex && cr.is_some() && cg.is_some() && cb.is_some();
        let want_uv = is_vertex && tu.is_some() && tv.is_some();
        let mut uv = Vec::new();
        let mut row = vec![0.0f64; e.props.len()];
        let mut list: Vec<f64> = Vec::new();
        for r in 0..e.count {
            if r % 65536 == 0 {
                watch.step(Stage::Reading, r as f32 / e.count.max(1) as f32)?;
            }
            for (pi, p) in e.props.iter().enumerate() {
                match p.list {
                    None => row[pi] = src.read(p.ty)?,
                    Some(ct) => {
                        let n = src.read(ct)?;
                        if !(0.0..=65536.0).contains(&n) {
                            return malformed(format!("PLY list length {n} is out of range"));
                        }
                        let keep = is_face && Some(pi) == list_prop;
                        if keep {
                            list.clear();
                        }
                        for _ in 0..n as usize {
                            let v = src.read(p.ty)?;
                            if keep {
                                list.push(v);
                            }
                        }
                    }
                }
            }
            if is_vertex {
                let g = |i: Option<usize>| i.map(|i| row[i] as f32).unwrap_or(0.0);
                m.positions.push(Vec3::new(g(px), g(py), g(pz)));
                if want_n {
                    m.normals.push(Vec3::new(g(nx), g(ny), g(nz)));
                }
                if want_c {
                    let c = |i: Option<usize>| -> f32 {
                        let Some(i) = i else { return 1.0 };
                        match e.props[i].ty.colour_scale() {
                            Some(s) => srgb_decode((row[i] / s).clamp(0.0, 1.0) as f32),
                            None => row[i] as f32,
                        }
                    };
                    let a = ca.map(|i| match e.props[i].ty.colour_scale() {
                        Some(s) => (row[i] / s).clamp(0.0, 1.0) as f32,
                        None => row[i] as f32,
                    });
                    m.colours.push(Vec4::new(c(cr), c(cg), c(cb), a.unwrap_or(1.0)));
                }
                if want_uv {
                    uv.push(Vec2::new(g(tu), 1.0 - g(tv)));
                }
            }
            if is_face && list.len() >= 3 {
                let idx = |v: f64| if v >= 0.0 && v <= u32::MAX as f64 { v as u32 } else { u32::MAX };
                let ids: Vec<u32> = list.iter().map(|&v| idx(v)).collect();
                if ids.len() > 3 && ids.iter().all(|&i| (i as usize) < m.positions.len()) {
                    let pts: Vec<Vec3> = ids.iter().map(|&i| m.positions[i as usize]).collect();
                    for t in triangulate(&pts) {
                        m.indices.extend_from_slice(&[ids[t[0]], ids[t[1]], ids[t[2]]]);
                    }
                } else {
                    for i in 1..ids.len() - 1 {
                        m.indices.extend_from_slice(&[ids[0], ids[i], ids[i + 1]]);
                    }
                }
            }
        }
        if is_vertex {
            has_vertex = true;
            if want_uv {
                m.uvs.push(uv);
            }
        }
    }
    if !has_vertex {
        return malformed("PLY file has no vertex element");
    }
    if m.indices.is_empty() {
        scene.warnings.push("the PLY file has no faces (a point cloud); nothing to render".into());
    }
    scene.meshes.push(m);
    scene.nodes.push(RawNode::new(name, None, vec![0]));
    watch.step(Stage::Reading, 1.0)?;
    Ok(scene)
}
