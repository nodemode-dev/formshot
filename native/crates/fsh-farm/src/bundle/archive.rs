use crate::{FarmError, Result};
use sha2::{Digest, Sha256};
use std::fs::File;
use std::io::{BufReader, BufWriter, Read, Write};
use std::path::{Path, PathBuf};

pub(super) const MAGIC: &[u8; 8] = b"FSHBNDL1";
pub(super) const PROJECT_MEMBER: &str = "project.fshot";
pub(super) const FILES_PREFIX: &str = "files/";
pub(super) const MAX_MEMBERS: usize = 65_535;
pub(super) const MAX_BYTES: u64 = 4 << 30;
const KIND_FILE: u8 = 0;
const STEM_DIGITS: usize = 32;
const COPY_CHUNK: usize = 1 << 20;

pub(super) enum Source {
    Bytes(Vec<u8>),
    File(PathBuf),
}

pub(super) struct Member {
    pub name: String,
    pub size: u64,
    pub sha: [u8; 32],
    pub source: Source,
}

pub(super) struct Entry {
    pub name: String,
    pub size: u64,
    pub sha: [u8; 32],
}

pub(super) fn bad(m: impl Into<String>) -> FarmError {
    FarmError::Bundle(m.into())
}

pub(super) fn io_at(path: &Path, e: std::io::Error) -> FarmError {
    FarmError::Bundle(format!("{}: {e}", path.display()))
}

pub(super) fn hex(bytes: &[u8]) -> String {
    const DIGITS: &[u8; 16] = b"0123456789abcdef";
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        s.push(DIGITS[(b >> 4) as usize] as char);
        s.push(DIGITS[(b & 15) as usize] as char);
    }
    s
}

pub(super) fn is_lower_hex(s: &str, digits: usize) -> bool {
    s.len() == digits && s.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

fn digest(h: Sha256) -> [u8; 32] {
    let mut out = [0u8; 32];
    out.copy_from_slice(h.finalize().as_slice());
    out
}

pub(super) fn sha_bytes(bytes: &[u8]) -> [u8; 32] {
    let mut h = Sha256::new();
    h.update(bytes);
    digest(h)
}

pub(super) fn sha_file(path: &Path) -> Result<([u8; 32], u64)> {
    let mut f = File::open(path).map_err(|e| io_at(path, e))?;
    let mut h = Sha256::new();
    let mut buf = vec![0u8; COPY_CHUNK];
    let mut size = 0u64;
    loop {
        let n = f.read(&mut buf).map_err(|e| io_at(path, e))?;
        if n == 0 {
            break;
        }
        h.update(&buf[..n]);
        size += n as u64;
    }
    Ok((digest(h), size))
}

pub(super) fn clean_ext(ext: &str) -> String {
    let e = ext.to_ascii_lowercase();
    if !e.is_empty() && e.len() <= 8 && e.bytes().all(|b| b.is_ascii_alphanumeric()) {
        e
    } else {
        "bin".to_string()
    }
}

pub(super) fn file_name(sha: &[u8; 32], ext: &str) -> String {
    format!("{}.{}", &hex(sha)[..STEM_DIGITS], clean_ext(ext))
}

pub(super) fn check_name(name: &str, sha: &[u8; 32]) -> std::result::Result<(), String> {
    if name == PROJECT_MEMBER {
        return Ok(());
    }
    let Some(rest) = name.strip_prefix(FILES_PREFIX) else {
        return Err(format!("member {name:?} is outside the bundle's layout (project.fshot and files/)"));
    };
    let Some((stem, ext)) = rest.split_once('.') else {
        return Err(format!("member {name:?} is not named files/<sha256>.<ext>"));
    };
    if !is_lower_hex(stem, STEM_DIGITS) || clean_ext(ext) != ext {
        return Err(format!("member {name:?} is not named files/<sha256>.<ext>"));
    }
    if hex(sha)[..STEM_DIGITS] != *stem {
        return Err(format!("member {name:?} declares a SHA-256 that does not match its name"));
    }
    Ok(())
}

struct Hashing<W> {
    inner: W,
    hash: Sha256,
    count: u64,
}

impl<W: Write> Hashing<W> {
    fn put(&mut self, bytes: &[u8]) -> std::io::Result<()> {
        self.hash.update(bytes);
        self.count += bytes.len() as u64;
        self.inner.write_all(bytes)
    }
}

pub(super) fn header_len(members: &[(&str, u64)]) -> u64 {
    12 + members.iter().map(|(n, _)| 1 + 2 + n.len() as u64 + 8 + 32).sum::<u64>()
}

/// Writes the archive to `path` (created new) and answers its SHA-256 and length.
pub(super) fn write(path: &Path, members: &[Member]) -> Result<([u8; 32], u64)> {
    let f = std::fs::OpenOptions::new().write(true).create_new(true).open(path).map_err(|e| io_at(path, e))?;
    let mut w = Hashing { inner: BufWriter::with_capacity(COPY_CHUNK, f), hash: Sha256::new(), count: 0 };
    let e = |e: std::io::Error| io_at(path, e);
    w.put(MAGIC).map_err(e)?;
    w.put(&(members.len() as u32).to_le_bytes()).map_err(e)?;
    for m in members {
        w.put(&[KIND_FILE]).map_err(e)?;
        w.put(&(m.name.len() as u16).to_le_bytes()).map_err(e)?;
        w.put(m.name.as_bytes()).map_err(e)?;
        w.put(&m.size.to_le_bytes()).map_err(e)?;
        w.put(&m.sha).map_err(e)?;
    }
    let mut buf = vec![0u8; COPY_CHUNK];
    for m in members {
        match &m.source {
            Source::Bytes(b) => w.put(b).map_err(e)?,
            Source::File(p) => {
                let mut f = File::open(p).map_err(|e| io_at(p, e))?;
                let mut h = Sha256::new();
                let mut left = m.size;
                while left > 0 {
                    let want = left.min(buf.len() as u64) as usize;
                    let n = f.read(&mut buf[..want]).map_err(|e| io_at(p, e))?;
                    if n == 0 {
                        return Err(bad(format!("{} became shorter while it was packed", p.display())));
                    }
                    h.update(&buf[..n]);
                    w.put(&buf[..n]).map_err(e)?;
                    left -= n as u64;
                }
                if f.read(&mut buf[..1]).map_err(|e| io_at(p, e))? != 0 || digest(h) != m.sha {
                    return Err(bad(format!("{} changed while it was packed", p.display())));
                }
            }
        }
    }
    let Hashing { inner, hash, count } = w;
    let f = inner.into_inner().map_err(|e| io_at(path, e.into_error()))?;
    f.sync_all().map_err(e)?;
    Ok((digest(hash), count))
}

/// A reader over a bundle file that hashes every byte it hands out.
pub(super) struct Reader {
    inner: BufReader<File>,
    hash: Sha256,
    path: PathBuf,
}

impl Reader {
    pub fn open(path: &Path) -> Result<Reader> {
        let f = File::open(path).map_err(|e| io_at(path, e))?;
        Ok(Reader { inner: BufReader::with_capacity(COPY_CHUNK, f), hash: Sha256::new(), path: path.to_path_buf() })
    }

    fn exact(&mut self, buf: &mut [u8]) -> Result<()> {
        self.inner.read_exact(buf).map_err(|e| match e.kind() {
            std::io::ErrorKind::UnexpectedEof => bad("the bundle is truncated"),
            _ => io_at(&self.path, e),
        })?;
        self.hash.update(&*buf);
        Ok(())
    }

    fn take<const N: usize>(&mut self) -> Result<[u8; N]> {
        let mut b = [0u8; N];
        self.exact(&mut b)?;
        Ok(b)
    }

    /// Reads and checks the header and the index against the file's length and `limit`.
    pub fn index(&mut self, file_len: u64, limit: u64) -> Result<Vec<Entry>> {
        if self.take::<8>()? != *MAGIC {
            return Err(bad("the file is not a FormShot bundle (no FSHBNDL1 signature)"));
        }
        let count = u32::from_le_bytes(self.take()?) as usize;
        if count == 0 || count > MAX_MEMBERS {
            return Err(bad(format!("the bundle declares {count} members (1 to {MAX_MEMBERS} allowed)")));
        }
        let mut entries: Vec<Entry> = Vec::with_capacity(count.min(4096));
        let mut header = 12u64;
        let mut total = 0u64;
        for i in 0..count {
            let [kind] = self.take::<1>()?;
            let nlen = u16::from_le_bytes(self.take()?) as usize;
            if nlen == 0 || nlen > 1024 {
                return Err(bad(format!("member {i} has a name of {nlen} bytes")));
            }
            let mut nb = vec![0u8; nlen];
            self.exact(&mut nb)?;
            let name = String::from_utf8(nb).map_err(|_| bad(format!("member {i} has a name that is not UTF-8")))?;
            let size = u64::from_le_bytes(self.take()?);
            let sha = self.take::<32>()?;
            if kind != KIND_FILE {
                return Err(bad(format!("member {name:?} is a link or another kind of entry ({kind}); only plain files are allowed")));
            }
            if name.starts_with('/') || name.contains('\\') || name.contains(':') || name.split('/').any(|p| p == ".." || p == "." || p.is_empty()) {
                return Err(bad(format!("member {name:?} is an absolute path or leaves the bundle's folder")));
            }
            check_name(&name, &sha).map_err(bad)?;
            if i == 0 && name != PROJECT_MEMBER {
                return Err(bad(format!("the first member is {name:?}, not {PROJECT_MEMBER}")));
            }
            if let Some(prev) = entries.last() {
                if name == PROJECT_MEMBER || (prev.name != PROJECT_MEMBER && name.as_str() <= prev.name.as_str()) {
                    return Err(bad(format!("member {name:?} is out of order or appears twice")));
                }
            }
            if size > MAX_BYTES {
                return Err(bad(format!("member {name:?} declares {size} bytes, more than the 4 GiB a bundle may hold")));
            }
            total = total.saturating_add(size);
            if total > limit {
                return Err(bad(format!("the bundle's members hold more than the {} MiB allowed here", limit >> 20)));
            }
            header += 1 + 2 + nlen as u64 + 8 + 32;
            entries.push(Entry { name, size, sha });
        }
        if header.checked_add(total) != Some(file_len) {
            return Err(bad(format!(
                "the bundle is {file_len} bytes but its index declares {} (a member's size is wrong)",
                header.saturating_add(total)
            )));
        }
        Ok(entries)
    }

    /// Copies the next member into `out` (created new), checking its SHA-256.
    pub fn member(&mut self, e: &Entry, out: &Path) -> Result<()> {
        let f = std::fs::OpenOptions::new().write(true).create_new(true).open(out).map_err(|x| io_at(out, x))?;
        let mut w = BufWriter::with_capacity(COPY_CHUNK, f);
        let mut h = Sha256::new();
        let mut buf = vec![0u8; COPY_CHUNK.min(e.size.max(1) as usize)];
        let mut left = e.size;
        while left > 0 {
            let n = left.min(buf.len() as u64) as usize;
            self.exact(&mut buf[..n])?;
            h.update(&buf[..n]);
            w.write_all(&buf[..n]).map_err(|x| io_at(out, x))?;
            left -= n as u64;
        }
        w.flush().map_err(|x| io_at(out, x))?;
        if digest(h) != e.sha {
            return Err(bad(format!("member {} does not match its SHA-256", e.name)));
        }
        Ok(())
    }

    /// Checks that nothing follows the last member and answers the whole file's SHA-256.
    pub fn finish(mut self) -> Result<[u8; 32]> {
        let mut one = [0u8; 1];
        if self.inner.read(&mut one).map_err(|e| io_at(&self.path, e))? != 0 {
            return Err(bad("bytes follow the bundle's last member"));
        }
        Ok(digest(self.hash))
    }
}
