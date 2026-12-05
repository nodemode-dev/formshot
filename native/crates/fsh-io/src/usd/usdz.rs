//! USDZ packages: a stored ZIP whose first file is the layer, every file's data aligned to 64 bytes (0.12.0).

use crate::deflate::crc32;
use crate::error::{malformed, IoError, Result};

const LOCAL: u32 = 0x0403_4b50;
const CENTRAL: u32 = 0x0201_4b50;
const EOCD: u32 = 0x0605_4b50;
const ALIGN: usize = 64;
const PAD_ID: u16 = 0x1986;
const DOS_DATE: u16 = (1 << 5) | 1;

fn le16(b: &[u8], at: usize) -> Option<u16> {
    b.get(at..at.checked_add(2)?).map(|s| u16::from_le_bytes([s[0], s[1]]))
}

fn le32(b: &[u8], at: usize) -> Option<u32> {
    b.get(at..at.checked_add(4)?).map(|s| u32::from_le_bytes([s[0], s[1], s[2], s[3]]))
}

fn cut<T>() -> Result<T> {
    malformed("the USDZ package is cut short")
}

fn check_name(name: &str) -> Result<()> {
    let bad = name.is_empty()
        || name.starts_with('/')
        || name.contains('\\')
        || name.split('/').any(|p| p.is_empty() || p == "." || p == "..")
        || name.len() > u16::MAX as usize;
    if bad {
        return Err(IoError::Unsupported(format!("\"{name}\" is not a relative file path a USDZ package can hold")));
    }
    Ok(())
}

struct Member {
    name: String,
    offset: usize,
    crc: u32,
    size: usize,
}

fn put16(out: &mut Vec<u8>, v: u16) {
    out.extend_from_slice(&v.to_le_bytes());
}

fn put32(out: &mut Vec<u8>, v: u32) {
    out.extend_from_slice(&v.to_le_bytes());
}

fn flags(name: &str) -> u16 {
    if name.is_ascii() {
        0
    } else {
        1 << 11
    }
}

/// The files of a USDZ package.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Package {
    /// File name of the layer (the package's first file).
    pub layer_name: String,
    /// The layer's bytes (usda text or usdc crate).
    pub layer: Vec<u8>,
    /// Every other file as (path inside the package, bytes).
    pub assets: Vec<(String, Vec<u8>)>,
}

/// Writes a package with the layer first and the assets after it.
pub fn write(layer_name: &str, layer: &[u8], assets: &[(String, Vec<u8>)]) -> Result<Vec<u8>> {
    let lower = layer_name.to_ascii_lowercase();
    if ![".usdc", ".usda", ".usd"].iter().any(|e| lower.ends_with(e)) {
        return Err(IoError::Unsupported(format!("the USDZ layer \"{layer_name}\" is not a .usdc, .usda or .usd file")));
    }
    let files: Vec<(&str, &[u8])> =
        std::iter::once((layer_name, layer)).chain(assets.iter().map(|(n, b)| (n.as_str(), b.as_slice()))).collect();
    let total: usize = files.iter().map(|f| f.1.len() + f.0.len() + 200).sum();
    if total > u32::MAX as usize {
        return Err(IoError::Unsupported("USDZ packages over 4 GB are not written".into()));
    }
    let mut out = Vec::with_capacity(total);
    let mut members = Vec::with_capacity(files.len());
    for (i, (name, data)) in files.iter().enumerate() {
        check_name(name)?;
        if files[..i].iter().any(|f| f.0 == *name) {
            return Err(IoError::Unsupported(format!("the USDZ package would hold \"{name}\" twice")));
        }
        let offset = out.len();
        let crc = crc32(data);
        let unpadded = offset + 30 + name.len();
        let mut pad = (ALIGN - unpadded % ALIGN) % ALIGN;
        if pad > 0 && pad < 4 {
            pad += ALIGN;
        }
        put32(&mut out, LOCAL);
        put16(&mut out, 10);
        put16(&mut out, flags(name));
        put16(&mut out, 0);
        put16(&mut out, 0);
        put16(&mut out, DOS_DATE);
        put32(&mut out, crc);
        put32(&mut out, data.len() as u32);
        put32(&mut out, data.len() as u32);
        put16(&mut out, name.len() as u16);
        put16(&mut out, pad as u16);
        out.extend_from_slice(name.as_bytes());
        if pad > 0 {
            put16(&mut out, PAD_ID);
            put16(&mut out, (pad - 4) as u16);
            out.resize(out.len() + pad - 4, 0);
        }
        out.extend_from_slice(data);
        members.push(Member { name: name.to_string(), offset, crc, size: data.len() });
    }
    let central = out.len();
    for m in &members {
        put32(&mut out, CENTRAL);
        put16(&mut out, 20);
        put16(&mut out, 10);
        put16(&mut out, flags(&m.name));
        put16(&mut out, 0);
        put16(&mut out, 0);
        put16(&mut out, DOS_DATE);
        put32(&mut out, m.crc);
        put32(&mut out, m.size as u32);
        put32(&mut out, m.size as u32);
        put16(&mut out, m.name.len() as u16);
        put16(&mut out, 0);
        put16(&mut out, 0);
        put16(&mut out, 0);
        put16(&mut out, 0);
        put32(&mut out, 0);
        put32(&mut out, m.offset as u32);
        out.extend_from_slice(m.name.as_bytes());
    }
    let central_size = out.len() - central;
    if out.len() > u32::MAX as usize || members.len() > u16::MAX as usize {
        return Err(IoError::Unsupported("USDZ packages over 4 GB or 65535 files are not written".into()));
    }
    put32(&mut out, EOCD);
    put16(&mut out, 0);
    put16(&mut out, 0);
    put16(&mut out, members.len() as u16);
    put16(&mut out, members.len() as u16);
    put32(&mut out, central_size as u32);
    put32(&mut out, central as u32);
    put16(&mut out, 0);
    Ok(out)
}

/// Reads a package.
pub fn read(bytes: &[u8]) -> Result<Package> {
    if bytes.len() < 22 {
        return cut();
    }
    let lowest = bytes.len().saturating_sub(22 + u16::MAX as usize);
    let Some(eocd) = (lowest..=bytes.len() - 22).rev().find(|&i| le32(bytes, i) == Some(EOCD)) else {
        return malformed("the USDZ package has no ZIP directory");
    };
    let count = le16(bytes, eocd + 10).unwrap_or(0) as usize;
    let mut at = le32(bytes, eocd + 16).unwrap_or(u32::MAX) as usize;
    if count == 0 {
        return malformed("the USDZ package holds no files");
    }
    let mut members: Vec<(usize, String, Vec<u8>)> = Vec::with_capacity(count.min(4096));
    for _ in 0..count {
        if le32(bytes, at) != Some(CENTRAL) {
            return malformed("the USDZ package's ZIP directory is damaged");
        }
        let (Some(flags), Some(method), Some(crc), Some(csize), Some(size), Some(nlen), Some(xlen), Some(clen), Some(local)) = (
            le16(bytes, at + 8),
            le16(bytes, at + 10),
            le32(bytes, at + 16),
            le32(bytes, at + 20),
            le32(bytes, at + 24),
            le16(bytes, at + 28),
            le16(bytes, at + 30),
            le16(bytes, at + 32),
            le32(bytes, at + 42),
        ) else {
            return cut();
        };
        let Some(name) = bytes.get(at + 46..at + 46 + nlen as usize) else { return cut() };
        let name = String::from_utf8_lossy(name).into_owned();
        at += 46 + nlen as usize + xlen as usize + clen as usize;
        if method != 0 || csize != size {
            return Err(IoError::Unsupported(format!(
                "\"{name}\" is compressed inside the USDZ package (method {method}), and USDZ allows only stored files"
            )));
        }
        if flags & 1 != 0 {
            return Err(IoError::Unsupported(format!("\"{name}\" is encrypted inside the USDZ package")));
        }
        if size == u32::MAX || local == u32::MAX {
            return Err(IoError::Unsupported("USDZ packages with ZIP64 records are not read".into()));
        }
        let local = local as usize;
        if le32(bytes, local) != Some(LOCAL) {
            return malformed(format!("the USDZ package's header for \"{name}\" is damaged"));
        }
        let (Some(ln), Some(lx)) = (le16(bytes, local + 26), le16(bytes, local + 28)) else { return cut() };
        let start = local + 30 + ln as usize + lx as usize;
        let Some(data) = bytes.get(start..start + size as usize) else { return cut() };
        if crc32(data) != crc {
            return malformed(format!("\"{name}\" inside the USDZ package fails its checksum"));
        }
        members.push((local, name, data.to_vec()));
    }
    members.sort_by_key(|m| m.0);
    let mut members = members.into_iter();
    let Some((_, layer_name, layer)) = members.next() else { return malformed("the USDZ package holds no files") };
    let lower = layer_name.to_ascii_lowercase();
    if ![".usdc", ".usda", ".usd"].iter().any(|e| lower.ends_with(e)) {
        return malformed(format!("the first file of the USDZ package, \"{layer_name}\", is not a USD layer"));
    }
    Ok(Package { layer_name, layer, assets: members.map(|(_, n, d)| (n, d)).collect() })
}
