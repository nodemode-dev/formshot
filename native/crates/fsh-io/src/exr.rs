use crate::error::{IoError, Result};
use crate::picture::FloatPicture;
use crate::write::Chromaticities;

fn attr(out: &mut Vec<u8>, name: &str, kind: &str, value: &[u8]) {
    out.extend_from_slice(name.as_bytes());
    out.push(0);
    out.extend_from_slice(kind.as_bytes());
    out.push(0);
    out.extend_from_slice(&(value.len() as i32).to_le_bytes());
    out.extend_from_slice(value);
}

/// Writes a single-part scanline OpenEXR with no compression and 32-bit float channels (RGB or RGBA).
pub fn write_exr(p: &FloatPicture) -> Result<Vec<u8>> {
    p.check()?;
    if p.width == 0 || p.height == 0 || p.width > i32::MAX as u32 || p.height > i32::MAX as u32 {
        return Err(IoError::InvalidData(format!("EXR size {}x{} is not allowed", p.width, p.height)));
    }
    let (w, h, nc) = (p.width as usize, p.height as usize, p.channels as usize);
    let names: &[(&str, usize)] = if nc == 4 { &[("A", 3), ("B", 2), ("G", 1), ("R", 0)] } else { &[("B", 2), ("G", 1), ("R", 0)] };
    let mut out = Vec::with_capacity(w * h * names.len() * 4 + 512 + h * 16);
    out.extend_from_slice(&[0x76, 0x2f, 0x31, 0x01]);
    out.extend_from_slice(&[2, 0, 0, 0]);
    let mut ch = Vec::new();
    for (n, _) in names {
        ch.extend_from_slice(n.as_bytes());
        ch.push(0);
        ch.extend_from_slice(&2i32.to_le_bytes());
        ch.extend_from_slice(&[0, 0, 0, 0]);
        ch.extend_from_slice(&1i32.to_le_bytes());
        ch.extend_from_slice(&1i32.to_le_bytes());
    }
    ch.push(0);
    attr(&mut out, "channels", "chlist", &ch);
    let primaries: Vec<u8> = Chromaticities::REC709.xy.iter().flatten().flat_map(|f| f.to_le_bytes()).collect();
    attr(&mut out, "chromaticities", "chromaticities", &primaries);
    attr(&mut out, "compression", "compression", &[0]);
    let mut b = Vec::new();
    for v in [0i32, 0, w as i32 - 1, h as i32 - 1] {
        b.extend_from_slice(&v.to_le_bytes());
    }
    attr(&mut out, "dataWindow", "box2i", &b);
    attr(&mut out, "displayWindow", "box2i", &b);
    attr(&mut out, "lineOrder", "lineOrder", &[0]);
    attr(&mut out, "pixelAspectRatio", "float", &1.0f32.to_le_bytes());
    let mut c = Vec::new();
    c.extend_from_slice(&0.0f32.to_le_bytes());
    c.extend_from_slice(&0.0f32.to_le_bytes());
    attr(&mut out, "screenWindowCenter", "v2f", &c);
    attr(&mut out, "screenWindowWidth", "float", &1.0f32.to_le_bytes());
    out.push(0);
    let line_bytes = w * names.len() * 4;
    let table_start = out.len();
    let first = table_start + h * 8;
    for y in 0..h {
        out.extend_from_slice(&((first + y * (8 + line_bytes)) as u64).to_le_bytes());
    }
    for y in 0..h {
        out.extend_from_slice(&(y as i32).to_le_bytes());
        out.extend_from_slice(&(line_bytes as i32).to_le_bytes());
        for &(_, src) in names {
            for x in 0..w {
                let v = p.data[(y * w + x) * nc + src];
                out.extend_from_slice(&v.to_le_bytes());
            }
        }
    }
    Ok(out)
}
