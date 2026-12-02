use crate::error::{malformed, IoError, Result};
use crate::raw::{RawMesh, RawNode, RawScene};
use crate::watch::{Stage, Watch};
use fsh_core::{srgb_decode, Vec3, Vec4};

/// True when the size matches a binary STL's declared triangle count.
pub fn is_binary_stl(bytes: &[u8]) -> bool {
    if bytes.len() < 84 {
        return false;
    }
    let n = u32::from_le_bytes([bytes[80], bytes[81], bytes[82], bytes[83]]) as u64;
    84 + 50 * n == bytes.len() as u64
}

/// True when the bytes look like an ASCII STL.
pub fn is_ascii_stl(bytes: &[u8]) -> bool {
    let head = &bytes[..bytes.len().min(1024)];
    let t = String::from_utf8_lossy(head);
    t.trim_start().starts_with("solid") && (t.contains("facet") || t.contains("endsolid"))
}

fn push_tri(m: &mut RawMesh, n: Vec3, v: [Vec3; 3]) {
    let mut v = v;
    let face = (v[1] - v[0]).cross(v[2] - v[0]);
    if n.is_finite() && n.length_squared() > 0.0 && face.dot(n) < 0.0 {
        v.swap(1, 2);
    }
    let base = m.positions.len() as u32;
    m.positions.extend_from_slice(&v);
    m.indices.extend_from_slice(&[base, base + 1, base + 2]);
}

/// Reads binary or ASCII STL; facet normals only decide winding.
pub fn read_stl(bytes: &[u8], name: &str, watch: &Watch) -> Result<RawScene> {
    watch.step(Stage::Reading, 0.0)?;
    let mut scene = RawScene::named(name);
    if !is_binary_stl(bytes) && is_ascii_stl(bytes) {
        read_ascii(bytes, &mut scene, watch)?;
    } else {
        read_binary(bytes, &mut scene, watch)?;
    }
    let root = RawNode::new(name, None, (0..scene.meshes.len()).collect());
    scene.nodes.push(root);
    watch.step(Stage::Reading, 1.0)?;
    Ok(scene)
}

fn f32_at(b: &[u8], at: usize) -> f32 {
    f32::from_le_bytes([b[at], b[at + 1], b[at + 2], b[at + 3]])
}

fn read_binary(bytes: &[u8], scene: &mut RawScene, watch: &Watch) -> Result<()> {
    if bytes.len() < 84 {
        return malformed("binary STL header is cut short");
    }
    let n = u32::from_le_bytes([bytes[80], bytes[81], bytes[82], bytes[83]]) as usize;
    let need = n.checked_mul(50).and_then(|x| x.checked_add(84));
    if need.is_none_or(|need| need > bytes.len()) {
        return malformed(format!("binary STL declares {n} triangles but the file holds {} bytes", bytes.len()));
    }
    let mut m = RawMesh { name: scene.name.clone(), ..Default::default() };
    m.positions.reserve(n * 3);
    m.indices.reserve(n * 3);
    let header = &bytes[..80];
    let materialise = header.windows(6).position(|w| w == b"COLOR=");
    let default = materialise.and_then(|i| header.get(i + 6..i + 10)).map(|c| [c[0], c[1], c[2], c[3]]);
    let mut colours: Vec<Vec4> = Vec::new();
    let mut any = false;
    for t in 0..n {
        if t % 65536 == 0 {
            watch.step(Stage::Reading, t as f32 / n.max(1) as f32)?;
        }
        let b = 84 + t * 50;
        let v = |k: usize| Vec3::new(f32_at(bytes, b + k), f32_at(bytes, b + k + 4), f32_at(bytes, b + k + 8));
        push_tri(&mut m, v(0), [v(12), v(24), v(36)]);
        let attr = u16::from_le_bytes([bytes[b + 48], bytes[b + 49]]);
        let five = |s: u16| srgb_decode(((attr >> s) & 31) as f32 / 31.0);
        let c = match materialise {
            Some(_) if attr & 0x8000 == 0 => Some(Vec4::new(five(0), five(5), five(10), 1.0)),
            Some(_) => default.map(|c| Vec4::new(srgb_decode(c[0] as f32 / 255.0), srgb_decode(c[1] as f32 / 255.0), srgb_decode(c[2] as f32 / 255.0), c[3] as f32 / 255.0)),
            None if attr & 0x8000 != 0 => Some(Vec4::new(five(10), five(5), five(0), 1.0)),
            None => None,
        };
        any |= c.is_some();
        let c = c.unwrap_or(Vec4::ONE);
        colours.extend_from_slice(&[c, c, c]);
    }
    if any {
        m.colours = colours;
    }
    scene.meshes.push(m);
    Ok(())
}

fn read_ascii(bytes: &[u8], scene: &mut RawScene, watch: &Watch) -> Result<()> {
    let text = String::from_utf8_lossy(bytes);
    let mut cur: Option<RawMesh> = None;
    let mut normal = Vec3::ZERO;
    let mut verts: Vec<Vec3> = Vec::with_capacity(3);
    let total = text.len().max(1);
    let mut seen = 0usize;
    for (ln, line) in text.lines().enumerate() {
        seen += line.len() + 1;
        if ln % 65536 == 0 {
            watch.step(Stage::Reading, seen as f32 / total as f32)?;
        }
        let toks: Vec<&str> = line.split_whitespace().collect();
        let Some(&kw) = toks.first() else { continue };
        let vec = |at: usize| -> Result<Vec3> {
            let mut o = [0.0f32; 3];
            for (i, s) in o.iter_mut().enumerate() {
                let t = toks.get(at + i).ok_or_else(|| IoError::Malformed(format!("line {}: missing number", ln + 1)))?;
                *s = t.parse().map_err(|_| IoError::Malformed(format!("line {}: {t:?} is not a number", ln + 1)))?;
            }
            Ok(Vec3::from(o))
        };
        match kw {
            "solid" => {
                if let Some(m) = cur.take() {
                    scene.meshes.push(m);
                }
                let n = toks[1..].join(" ");
                cur = Some(RawMesh { name: if n.is_empty() { scene.name.clone() } else { n }, ..Default::default() });
            }
            "facet" => {
                normal = if toks.get(1) == Some(&"normal") { vec(2)? } else { Vec3::ZERO };
                verts.clear();
            }
            "vertex" => verts.push(vec(1)?),
            "endfacet" => {
                if verts.len() != 3 {
                    return malformed(format!("line {}: a facet has {} vertices", ln + 1, verts.len()));
                }
                let m = cur.get_or_insert_with(|| RawMesh { name: scene.name.clone(), ..Default::default() });
                push_tri(m, normal, [verts[0], verts[1], verts[2]]);
            }
            "endsolid" => {
                if let Some(m) = cur.take() {
                    scene.meshes.push(m);
                }
            }
            _ => {}
        }
    }
    if let Some(m) = cur.take() {
        scene.meshes.push(m);
    }
    scene.meshes.retain(|m| !m.indices.is_empty());
    if scene.meshes.is_empty() {
        return malformed("the ASCII STL holds no facets");
    }
    Ok(())
}
