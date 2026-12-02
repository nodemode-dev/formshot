use crate::deflate::{crc32, inflate};
use crate::error::{malformed, IoError, Result};

const EOCD: u32 = 0x0605_4b50;
const EOCD64: u32 = 0x0606_4b50;
const EOCD64_LOCATOR: u32 = 0x0706_4b50;
const CENTRAL: u32 = 0x0201_4b50;
const LOCAL: u32 = 0x0403_4b50;

/// Largest member this reader inflates.
pub(crate) const MAX_MEMBER: u64 = 2 << 30;

/// One member of a ZIP archive, as its central directory describes it.
#[derive(Clone, Debug)]
pub(crate) struct Entry {
    pub name: String,
    method: u16,
    flags: u16,
    compressed: u64,
    pub size: u64,
    crc: u32,
    local: u64,
}

/// A ZIP archive held in memory (stored and deflated members, ZIP64 sizes).
pub(crate) struct Zip<'a> {
    data: &'a [u8],
    pub entries: Vec<Entry>,
}

pub(crate) fn is_zip(bytes: &[u8]) -> bool {
    bytes.len() >= 4 && u32le(bytes, 0) == Some(LOCAL)
}

fn u16le(b: &[u8], at: usize) -> Option<u16> {
    b.get(at..at.checked_add(2)?).map(|s| u16::from_le_bytes([s[0], s[1]]))
}

fn u32le(b: &[u8], at: usize) -> Option<u32> {
    b.get(at..at.checked_add(4)?).map(|s| u32::from_le_bytes([s[0], s[1], s[2], s[3]]))
}

fn u64le(b: &[u8], at: usize) -> Option<u64> {
    let s = b.get(at..at.checked_add(8)?)?;
    let mut a = [0u8; 8];
    a.copy_from_slice(s);
    Some(u64::from_le_bytes(a))
}

fn cut() -> IoError {
    IoError::Malformed("the ZIP archive is cut short".into())
}

fn find_eocd(data: &[u8]) -> Option<usize> {
    if data.len() < 22 {
        return None;
    }
    let lowest = data.len().saturating_sub(22 + 65535);
    (lowest..=data.len() - 22).rev().find(|&i| u32le(data, i) == Some(EOCD))
}

fn zip64_fields(extra: &[u8], size: &mut u64, compressed: &mut u64, local: &mut u64) -> Result<()> {
    let mut i = 0;
    while i + 4 <= extra.len() {
        let id = u16le(extra, i).ok_or_else(cut)?;
        let len = u16le(extra, i + 2).ok_or_else(cut)? as usize;
        let body = extra.get(i + 4..i + 4 + len).ok_or_else(cut)?;
        if id == 1 {
            let mut at = 0;
            for slot in [size, compressed, local] {
                if *slot == u32::MAX as u64 {
                    *slot = u64le(body, at).ok_or_else(|| IoError::Malformed("ZIP64 extra field is cut short".into()))?;
                    at += 8;
                }
            }
            return Ok(());
        }
        i += 4 + len;
    }
    Ok(())
}

impl<'a> Zip<'a> {
    /// Reads the central directory.
    pub fn open(data: &'a [u8]) -> Result<Self> {
        let e = find_eocd(data).ok_or_else(|| IoError::Malformed("no ZIP end-of-directory record".into()))?;
        let mut count = u16le(data, e + 10).ok_or_else(cut)? as u64;
        let mut dir_size = u32le(data, e + 12).ok_or_else(cut)? as u64;
        let mut dir_at = u32le(data, e + 16).ok_or_else(cut)? as u64;
        if e >= 20 && u32le(data, e - 20) == Some(EOCD64_LOCATOR) {
            let at = u64le(data, e - 12).ok_or_else(cut)?;
            let at = usize::try_from(at).map_err(|_| cut())?;
            if u32le(data, at) != Some(EOCD64) {
                return malformed("ZIP64 end-of-directory record is missing");
            }
            count = u64le(data, at + 32).ok_or_else(cut)?;
            dir_size = u64le(data, at + 40).ok_or_else(cut)?;
            dir_at = u64le(data, at + 48).ok_or_else(cut)?;
        }
        let end = dir_at.checked_add(dir_size).ok_or_else(cut)?;
        if end > data.len() as u64 {
            return Err(cut());
        }
        if count > dir_size / 46 + 1 {
            return malformed("the ZIP directory claims more members than it can hold");
        }
        let mut entries = Vec::with_capacity(count as usize);
        let mut p = dir_at as usize;
        for _ in 0..count {
            if u32le(data, p) != Some(CENTRAL) {
                return malformed("bad ZIP central directory entry");
            }
            let flags = u16le(data, p + 8).ok_or_else(cut)?;
            let method = u16le(data, p + 10).ok_or_else(cut)?;
            let crc = u32le(data, p + 16).ok_or_else(cut)?;
            let mut compressed = u32le(data, p + 20).ok_or_else(cut)? as u64;
            let mut size = u32le(data, p + 24).ok_or_else(cut)? as u64;
            let name_len = u16le(data, p + 28).ok_or_else(cut)? as usize;
            let extra_len = u16le(data, p + 30).ok_or_else(cut)? as usize;
            let comment_len = u16le(data, p + 32).ok_or_else(cut)? as usize;
            let mut local = u32le(data, p + 42).ok_or_else(cut)? as u64;
            let name = data.get(p + 46..p + 46 + name_len).ok_or_else(cut)?;
            let extra = data.get(p + 46 + name_len..p + 46 + name_len + extra_len).ok_or_else(cut)?;
            zip64_fields(extra, &mut size, &mut compressed, &mut local)?;
            entries.push(Entry {
                name: String::from_utf8_lossy(name).into_owned(),
                method,
                flags,
                compressed,
                size,
                crc,
                local,
            });
            p += 46 + name_len + extra_len + comment_len;
        }
        Ok(Self { data, entries })
    }

    /// Member by path, ignoring a leading slash and letter case.
    pub fn find(&self, path: &str) -> Option<&Entry> {
        let want = path.trim_start_matches('/');
        self.entries
            .iter()
            .find(|e| e.name == want)
            .or_else(|| self.entries.iter().find(|e| e.name.trim_start_matches('/').eq_ignore_ascii_case(want)))
    }

    /// Bytes of one member, refusing members larger than `cap`.
    pub fn read(&self, e: &Entry, cap: u64) -> Result<Vec<u8>> {
        if e.flags & 1 != 0 {
            return Err(IoError::Unsupported(format!("{} is encrypted", e.name)));
        }
        if e.size > cap.min(MAX_MEMBER) {
            return Err(IoError::Unsupported(format!("{} is too large ({} bytes)", e.name, e.size)));
        }
        let at = usize::try_from(e.local).map_err(|_| cut())?;
        if u32le(self.data, at) != Some(LOCAL) {
            return malformed(format!("bad ZIP local header for {}", e.name));
        }
        let n = u16le(self.data, at + 26).ok_or_else(cut)? as usize;
        let x = u16le(self.data, at + 28).ok_or_else(cut)? as usize;
        let start = at + 30 + n + x;
        let len = usize::try_from(e.compressed).map_err(|_| cut())?;
        let body = self.data.get(start..start.checked_add(len).ok_or_else(cut)?).ok_or_else(cut)?;
        if e.method == 8 && e.size > e.compressed.saturating_mul(1032).saturating_add(64) {
            return malformed(format!("{} declares more data than deflate can hold", e.name));
        }
        let out = match e.method {
            0 => body.to_vec(),
            8 => inflate(body, e.size as usize)?.0,
            m => return Err(IoError::Unsupported(format!("{} uses ZIP compression method {m}", e.name))),
        };
        if out.len() as u64 != e.size {
            return malformed(format!("{} inflated to {} bytes, not the {} declared", e.name, out.len(), e.size));
        }
        if crc32(&out) != e.crc {
            return malformed(format!("{} fails its CRC check", e.name));
        }
        Ok(out)
    }
}
