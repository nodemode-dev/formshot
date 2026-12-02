//! Minimal ZIP container: stored members only, fixed timestamps, CRC-32, strict validating reader.

use crate::error::{FormatError, Result};
use std::collections::BTreeSet;

const LOCAL_SIG: u32 = 0x0403_4b50;
const CENTRAL_SIG: u32 = 0x0201_4b50;
const EOCD_SIG: u32 = 0x0605_4b50;
const LOCAL_LEN: usize = 30;
const CENTRAL_LEN: usize = 46;
const EOCD_LEN: usize = 22;
const FLAG_UTF8: u16 = 0x0800;
const FLAG_ENCRYPTED: u16 = 0x0001;
const FLAG_STRONG_ENCRYPTION: u16 = 0x0040;
const DOS_TIME: u16 = 0;
const DOS_DATE: u16 = (1 << 5) | 1;
const MADE_BY: u16 = (3 << 8) | 20;
const NEEDED: u16 = 10;
const UNIX_FILE_MODE: u32 = 0o100_644;
const PAD_EXTRA_ID: u16 = 0x4653;

/// Largest number of members an archive may hold (no ZIP64).
pub const MAX_MEMBERS: usize = 65_535;
/// Largest archive or member size in bytes (no ZIP64).
pub const MAX_BYTES: u64 = u32::MAX as u64;
/// Member data offsets are aligned to this many bytes.
pub const ALIGN: usize = 4;

const fn crc_table() -> [u32; 256] {
    let mut t = [0u32; 256];
    let mut i = 0;
    while i < 256 {
        let mut c = i as u32;
        let mut k = 0;
        while k < 8 {
            c = if c & 1 != 0 { 0xEDB8_8320 ^ (c >> 1) } else { c >> 1 };
            k += 1;
        }
        t[i] = c;
        i += 1;
    }
    t
}

static CRC_TABLE: [u32; 256] = crc_table();

/// CRC-32 (IEEE 802.3, reflected, as ZIP uses).
pub fn crc32(bytes: &[u8]) -> u32 {
    let mut c = 0xFFFF_FFFFu32;
    for b in bytes {
        c = CRC_TABLE[((c ^ *b as u32) & 0xFF) as usize] ^ (c >> 8);
    }
    c ^ 0xFFFF_FFFF
}

/// Checks a member name: relative, forward slashes, no empty, `.` or `..` parts, no drive letters or control characters.
pub fn check_member_name(name: &str) -> core::result::Result<(), String> {
    if name.is_empty() {
        return Err("empty member name".into());
    }
    if name.len() > 1024 {
        return Err("member name longer than 1024 bytes".into());
    }
    if name.starts_with('/') {
        return Err(format!("{name:?} is an absolute path"));
    }
    if name.contains('\\') {
        return Err(format!("{name:?} contains a backslash"));
    }
    if name.contains(':') {
        return Err(format!("{name:?} contains a drive or stream separator"));
    }
    if name.chars().any(|c| c.is_control()) {
        return Err(format!("{name:?} contains a control character"));
    }
    let body = name.strip_suffix('/').unwrap_or(name);
    for part in body.split('/') {
        if part.is_empty() || part == "." || part == ".." {
            return Err(format!("{name:?} escapes or is not a plain relative path"));
        }
    }
    Ok(())
}

fn put16(out: &mut Vec<u8>, v: u16) {
    out.extend_from_slice(&v.to_le_bytes());
}

fn put32(out: &mut Vec<u8>, v: u32) {
    out.extend_from_slice(&v.to_le_bytes());
}

/// Builds a stored ZIP archive in memory, member order as added.
#[derive(Debug, Default)]
pub struct ZipWriter {
    out: Vec<u8>,
    central: Vec<u8>,
    count: usize,
    names: BTreeSet<String>,
}

impl ZipWriter {
    /// Empty archive.
    pub fn new() -> Self {
        Self::default()
    }

    /// Appends one stored member; its data starts on a 4-byte boundary.
    pub fn add(&mut self, name: &str, data: &[u8]) -> Result<()> {
        check_member_name(name).map_err(FormatError::container)?;
        if !self.names.insert(name.to_ascii_lowercase()) {
            return Err(FormatError::container(format!("duplicate member {name:?}")));
        }
        if self.count >= MAX_MEMBERS {
            return Err(FormatError::container("more than 65535 members"));
        }
        let size = u32::try_from(data.len()).map_err(|_| FormatError::member(name, "larger than 4 GiB"))?;
        let offset = self.out.len();
        let header_end = offset + LOCAL_LEN + name.len();
        let mut pad = (ALIGN - header_end % ALIGN) % ALIGN;
        if pad != 0 {
            pad += ALIGN;
        }
        let crc = crc32(data);
        put32(&mut self.out, LOCAL_SIG);
        put16(&mut self.out, NEEDED);
        put16(&mut self.out, FLAG_UTF8);
        put16(&mut self.out, 0);
        put16(&mut self.out, DOS_TIME);
        put16(&mut self.out, DOS_DATE);
        put32(&mut self.out, crc);
        put32(&mut self.out, size);
        put32(&mut self.out, size);
        put16(&mut self.out, name.len() as u16);
        put16(&mut self.out, pad as u16);
        self.out.extend_from_slice(name.as_bytes());
        if pad != 0 {
            put16(&mut self.out, PAD_EXTRA_ID);
            put16(&mut self.out, (pad - 4) as u16);
            self.out.resize(self.out.len() + pad - 4, 0);
        }
        self.out.extend_from_slice(data);
        if self.out.len() as u64 > MAX_BYTES {
            return Err(FormatError::container("archive larger than 4 GiB"));
        }
        let c = &mut self.central;
        put32(c, CENTRAL_SIG);
        put16(c, MADE_BY);
        put16(c, NEEDED);
        put16(c, FLAG_UTF8);
        put16(c, 0);
        put16(c, DOS_TIME);
        put16(c, DOS_DATE);
        put32(c, crc);
        put32(c, size);
        put32(c, size);
        put16(c, name.len() as u16);
        put16(c, 0);
        put16(c, 0);
        put16(c, 0);
        put16(c, 0);
        put32(c, UNIX_FILE_MODE << 16);
        put32(c, offset as u32);
        c.extend_from_slice(name.as_bytes());
        self.count += 1;
        Ok(())
    }

    /// True when a member with this name (ignoring ASCII case) was already added.
    pub fn contains(&self, name: &str) -> bool {
        self.names.contains(&name.to_ascii_lowercase())
    }

    /// Writes the central directory and returns the archive bytes.
    pub fn finish(mut self) -> Result<Vec<u8>> {
        let cd_offset = self.out.len();
        let cd_size = self.central.len();
        self.out.extend_from_slice(&self.central);
        if self.out.len() as u64 + EOCD_LEN as u64 > MAX_BYTES {
            return Err(FormatError::container("archive larger than 4 GiB"));
        }
        let o = &mut self.out;
        put32(o, EOCD_SIG);
        put16(o, 0);
        put16(o, 0);
        put16(o, self.count as u16);
        put16(o, self.count as u16);
        put32(o, cd_size as u32);
        put32(o, cd_offset as u32);
        put16(o, 0);
        Ok(self.out)
    }
}

/// One member found by the reader.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ZipEntry {
    /// Member path inside the archive.
    pub name: String,
    /// Offset of the member data in the archive.
    pub data_offset: usize,
    /// Size of the member data.
    pub size: usize,
    /// Stored CRC-32 (already verified).
    pub crc32: u32,
    /// True for a directory entry (name ending in `/`).
    pub is_dir: bool,
}

/// A validated view of a stored ZIP archive held in memory.
#[derive(Debug)]
pub struct ZipArchive<'a> {
    bytes: &'a [u8],
    entries: Vec<ZipEntry>,
}

fn rd16(b: &[u8], at: usize) -> Option<u16> {
    b.get(at..at + 2).map(|s| u16::from_le_bytes([s[0], s[1]]))
}

fn rd32(b: &[u8], at: usize) -> Option<u32> {
    b.get(at..at + 4).map(|s| u32::from_le_bytes([s[0], s[1], s[2], s[3]]))
}

fn trunc(what: &str) -> FormatError {
    FormatError::container(format!("truncated {what}"))
}

impl<'a> ZipArchive<'a> {
    /// Parses and fully validates an archive: structure, sizes against bytes present, CRCs, names, duplicates, overlaps.
    pub fn parse(bytes: &'a [u8]) -> Result<Self> {
        if bytes.len() < EOCD_LEN || !(bytes.starts_with(b"PK\x03\x04") || bytes.starts_with(b"PK\x05\x06")) {
            return Err(FormatError::NotZip(format!(
                "the file starts with {:02x?} instead of a ZIP signature",
                &bytes[..bytes.len().min(4)]
            )));
        }
        if bytes.len() as u64 > MAX_BYTES {
            return Err(FormatError::container("archive larger than 4 GiB (ZIP64 is not supported)"));
        }
        let eocd = Self::find_eocd(bytes)?;
        let disk = rd16(bytes, eocd + 4).ok_or_else(|| trunc("end record"))?;
        let cd_disk = rd16(bytes, eocd + 6).ok_or_else(|| trunc("end record"))?;
        let on_disk = rd16(bytes, eocd + 8).ok_or_else(|| trunc("end record"))?;
        let total = rd16(bytes, eocd + 10).ok_or_else(|| trunc("end record"))?;
        let cd_size = rd32(bytes, eocd + 12).ok_or_else(|| trunc("end record"))? as usize;
        let cd_offset = rd32(bytes, eocd + 16).ok_or_else(|| trunc("end record"))? as usize;
        if disk != 0 || cd_disk != 0 || on_disk != total {
            return Err(FormatError::container("multi-volume archives are not supported"));
        }
        if total == 0xFFFF || cd_size == 0xFFFF_FFFF || cd_offset == 0xFFFF_FFFF {
            return Err(FormatError::container("ZIP64 archives are not supported"));
        }
        let total = total as usize;
        if cd_offset.checked_add(cd_size).is_none_or(|end| end > eocd) {
            return Err(FormatError::container(format!(
                "central directory ({cd_size} bytes at {cd_offset}) runs past the end record at {eocd}"
            )));
        }
        if total.saturating_mul(CENTRAL_LEN) > cd_size {
            return Err(FormatError::container(format!(
                "{total} members declared but the central directory holds only {cd_size} bytes"
            )));
        }
        let mut entries = Vec::with_capacity(total);
        let mut seen = BTreeSet::new();
        let mut at = cd_offset;
        let cd_end = cd_offset + cd_size;
        for i in 0..total {
            if at + CENTRAL_LEN > cd_end || rd32(bytes, at) != Some(CENTRAL_SIG) {
                return Err(FormatError::container(format!("central directory record {i} is damaged")));
            }
            let flags = rd16(bytes, at + 8).unwrap_or(0);
            let method = rd16(bytes, at + 10).unwrap_or(0);
            let crc = rd32(bytes, at + 16).unwrap_or(0);
            let csize = rd32(bytes, at + 20).unwrap_or(0) as usize;
            let usize_ = rd32(bytes, at + 24).unwrap_or(0) as usize;
            let nlen = rd16(bytes, at + 28).unwrap_or(0) as usize;
            let elen = rd16(bytes, at + 30).unwrap_or(0) as usize;
            let clen = rd16(bytes, at + 32).unwrap_or(0) as usize;
            let local = rd32(bytes, at + 42).unwrap_or(0) as usize;
            let rec_end = at + CENTRAL_LEN + nlen + elen + clen;
            if rec_end > cd_end {
                return Err(FormatError::container(format!("central directory record {i} runs past the directory")));
            }
            let name = std::str::from_utf8(&bytes[at + CENTRAL_LEN..at + CENTRAL_LEN + nlen])
                .map_err(|_| FormatError::container(format!("member {i} has a name that is not UTF-8")))?
                .to_string();
            check_member_name(&name).map_err(FormatError::container)?;
            if !seen.insert(name.to_ascii_lowercase()) {
                return Err(FormatError::container(format!("member {name:?} appears more than once")));
            }
            if flags & (FLAG_ENCRYPTED | FLAG_STRONG_ENCRYPTION) != 0 {
                return Err(FormatError::member(&name, "is encrypted"));
            }
            match method {
                0 => {}
                8 => {
                    return Err(FormatError::member(
                        &name,
                        "is compressed with deflate; FormShot projects store every member uncompressed",
                    ))
                }
                m => return Err(FormatError::member(&name, format!("uses unsupported compression method {m}"))),
            }
            if csize != usize_ {
                return Err(FormatError::member(&name, "is stored but its packed and unpacked sizes differ"));
            }
            if csize == 0xFFFF_FFFF || local == 0xFFFF_FFFF {
                return Err(FormatError::member(&name, "needs ZIP64, which is not supported"));
            }
            if local + LOCAL_LEN > cd_offset || rd32(bytes, local) != Some(LOCAL_SIG) {
                return Err(FormatError::member(&name, "local header is missing or damaged"));
            }
            let lmethod = rd16(bytes, local + 8).unwrap_or(u16::MAX);
            let lnlen = rd16(bytes, local + 26).unwrap_or(0) as usize;
            let lelen = rd16(bytes, local + 28).unwrap_or(0) as usize;
            if lmethod != method || lnlen != nlen || bytes.get(local + LOCAL_LEN..local + LOCAL_LEN + lnlen) != Some(name.as_bytes())
            {
                return Err(FormatError::member(&name, "local header disagrees with the central directory"));
            }
            let data_offset = local + LOCAL_LEN + lnlen + lelen;
            if data_offset.checked_add(csize).is_none_or(|end| end > cd_offset) {
                return Err(FormatError::member(
                    &name,
                    format!("declares {csize} bytes but the archive ends before them"),
                ));
            }
            let data = &bytes[data_offset..data_offset + csize];
            let actual = crc32(data);
            if actual != crc {
                return Err(FormatError::member(&name, format!("checksum mismatch (stored {crc:08x}, actual {actual:08x})")));
            }
            let is_dir = name.ends_with('/');
            if is_dir && csize != 0 {
                return Err(FormatError::member(&name, "is a directory entry with data"));
            }
            entries.push((local, ZipEntry { name, data_offset, size: csize, crc32: crc, is_dir }));
            at = rec_end;
        }
        let mut order: Vec<&(usize, ZipEntry)> = entries.iter().collect();
        order.sort_by_key(|(l, _)| *l);
        for w in order.windows(2) {
            let (_, a) = w[0];
            let (lb, b) = w[1];
            if a.data_offset + a.size > *lb {
                return Err(FormatError::member(&b.name, format!("overlaps member {:?}", a.name)));
            }
        }
        Ok(Self { bytes, entries: entries.into_iter().map(|(_, e)| e).collect() })
    }

    fn find_eocd(bytes: &[u8]) -> Result<usize> {
        let last = bytes.len() - EOCD_LEN;
        let first = last.saturating_sub(0xFFFF);
        let mut pos = last + 1;
        while pos > first {
            pos -= 1;
            if rd32(bytes, pos) == Some(EOCD_SIG) {
                let clen = rd16(bytes, pos + 20).unwrap_or(u16::MAX) as usize;
                if pos + EOCD_LEN + clen == bytes.len() {
                    return Ok(pos);
                }
            }
        }
        Err(FormatError::container("no end-of-central-directory record (the file is truncated or not a ZIP)"))
    }

    /// Members in central-directory order.
    pub fn entries(&self) -> &[ZipEntry] {
        &self.entries
    }

    /// Finds a member by exact name.
    pub fn entry(&self, name: &str) -> Option<&ZipEntry> {
        self.entries.iter().find(|e| e.name == name)
    }

    /// Data of a member (already CRC-checked).
    pub fn data(&self, e: &ZipEntry) -> &'a [u8] {
        &self.bytes[e.data_offset..e.data_offset + e.size]
    }

    /// Data of a member by name.
    pub fn read(&self, name: &str) -> Option<&'a [u8]> {
        self.entry(name).map(|e| self.data(e))
    }
}
