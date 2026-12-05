use crate::deflate::{crc32, zlib_decompress};
use crate::error::{malformed, IoError, Result};

pub const TC_SHORT: u32 = 0x8000_0000;
pub const TC_CRC: u32 = 0x8000;
pub const TC_COMMENT: u32 = 0x0000_0001;
pub const TC_EOF: u32 = 0x0000_7FFF;
pub const TC_END_OF_TABLE: u32 = 0xFFFF_FFFF;
pub const TC_ANON: u32 = 0x4000_8000;
pub const TC_MODEL_ATTRIBUTES: u32 = 0x4000_8002;

pub const TC_PROPERTIES_TABLE: u32 = 0x1000_0014;
pub const TC_SETTINGS_TABLE: u32 = 0x1000_0015;
pub const TC_MATERIAL_TABLE: u32 = 0x1000_0010;
pub const TC_LAYER_TABLE: u32 = 0x1000_0011;
pub const TC_OBJECT_TABLE: u32 = 0x1000_0013;
pub const TC_IDEF_TABLE: u32 = 0x1000_0021;

pub const TC_OPENNURBS_VERSION: u32 = 0xA000_0026;
pub const TC_UNITS_AND_TOLERANCES: u32 = 0x2000_8031;
pub const TC_MATERIAL_RECORD: u32 = 0x2000_8040;
pub const TC_LAYER_RECORD: u32 = 0x2000_8050;
pub const TC_IDEF_RECORD: u32 = 0x2000_8076;
pub const TC_OBJECT_RECORD: u32 = 0x2000_8070;
pub const TC_OBJECT_TYPE: u32 = 0x8200_0071;
pub const TC_OBJECT_ATTRIBUTES: u32 = 0x0200_8072;
pub const TC_OBJECT_END: u32 = 0x8200_007F;

pub const TC_CLASS: u32 = 0x0002_7FFA;
pub const TC_CLASS_UUID: u32 = 0x0002_FFFB;
pub const TC_CLASS_DATA: u32 = 0x0002_FFFC;
pub const TC_CLASS_USERDATA: u32 = 0x0002_7FFD;
pub const TC_CLASS_USERDATA_HEADER: u32 = 0x0002_FFF9;
pub const TC_CLASS_END: u32 = 0x8002_7FFF;

/// Largest buffer a single compressed block may expand to.
const MAX_BUFFER: usize = 1 << 31;

/// A 16 byte class or object id in the file's field order.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub struct Uuid(pub [u8; 16]);

impl Uuid {
    pub const NIL: Uuid = Uuid([0; 16]);

    /// Parses the canonical text form ("8-4-4-4-12" hex digits) into the file's field order.
    pub const fn parse(s: &str) -> Uuid {
        let b = s.as_bytes();
        let mut hex = [0u8; 32];
        let mut n = 0;
        let mut i = 0;
        while i < b.len() {
            let c = b[i];
            let v = match c {
                b'0'..=b'9' => Some(c - b'0'),
                b'a'..=b'f' => Some(c - b'a' + 10),
                b'A'..=b'F' => Some(c - b'A' + 10),
                _ => None,
            };
            if let Some(v) = v {
                if n < 32 {
                    hex[n] = v;
                }
                n += 1;
            }
            i += 1;
        }
        let mut raw = [0u8; 16];
        let mut k = 0;
        while k < 16 {
            raw[k] = hex[2 * k] << 4 | hex[2 * k + 1];
            k += 1;
        }
        Uuid([raw[3], raw[2], raw[1], raw[0], raw[5], raw[4], raw[7], raw[6], raw[8], raw[9], raw[10], raw[11], raw[12], raw[13], raw[14], raw[15]])
    }

    pub fn is_nil(&self) -> bool {
        self.0 == [0; 16]
    }
}

/// One chunk: its typecode, its value (the length of a long chunk, the data of a short one) and its body, which
/// leaves out the trailing checksum of a chunk that has one.
#[derive(Clone, Copy, Debug)]
pub struct Chunk<'a> {
    pub tc: u32,
    pub value: i64,
    pub body: &'a [u8],
    pub crc_ok: bool,
}

impl Chunk<'_> {
    pub fn is_short(&self) -> bool {
        self.tc & TC_SHORT != 0
    }
}

/// A bounds-checked little-endian cursor over part of an archive.
#[derive(Clone, Copy, Debug)]
pub struct Cursor<'a> {
    pub data: &'a [u8],
    pub pos: usize,
    /// Chunk lengths take 8 bytes (archive version 50 and later) instead of 4.
    pub big: bool,
}

fn short(what: &str) -> IoError {
    IoError::Malformed(format!("the 3DM data ends inside {what}"))
}

impl<'a> Cursor<'a> {
    pub fn new(data: &'a [u8], big: bool) -> Self {
        Self { data, pos: 0, big }
    }

    pub fn left(&self) -> usize {
        self.data.len().saturating_sub(self.pos)
    }

    pub fn at_end(&self) -> bool {
        self.pos >= self.data.len()
    }

    pub fn bytes(&mut self, n: usize, what: &str) -> Result<&'a [u8]> {
        if n > self.left() {
            return Err(short(what));
        }
        let s = &self.data[self.pos..self.pos + n];
        self.pos += n;
        Ok(s)
    }

    pub fn skip(&mut self, n: usize, what: &str) -> Result<()> {
        self.bytes(n, what).map(|_| ())
    }

    pub fn u8(&mut self) -> Result<u8> {
        Ok(self.bytes(1, "a byte")?[0])
    }

    pub fn bool(&mut self) -> Result<bool> {
        Ok(self.u8()? != 0)
    }

    pub fn u32(&mut self) -> Result<u32> {
        let b = self.bytes(4, "an integer")?;
        Ok(u32::from_le_bytes([b[0], b[1], b[2], b[3]]))
    }

    pub fn i32(&mut self) -> Result<i32> {
        Ok(self.u32()? as i32)
    }

    pub fn i64(&mut self) -> Result<i64> {
        let b = self.bytes(8, "an integer")?;
        let mut a = [0u8; 8];
        a.copy_from_slice(b);
        Ok(i64::from_le_bytes(a))
    }

    pub fn f64(&mut self) -> Result<f64> {
        Ok(f64::from_bits(self.i64()? as u64))
    }

    pub fn f32(&mut self) -> Result<f32> {
        Ok(f32::from_bits(self.u32()?))
    }

    pub fn f64s<const N: usize>(&mut self) -> Result<[f64; N]> {
        let mut a = [0.0; N];
        for v in &mut a {
            *v = self.f64()?;
        }
        Ok(a)
    }

    pub fn f32s<const N: usize>(&mut self) -> Result<[f32; N]> {
        let mut a = [0.0; N];
        for v in &mut a {
            *v = self.f32()?;
        }
        Ok(a)
    }

    pub fn uuid(&mut self) -> Result<Uuid> {
        let b = self.bytes(16, "an id")?;
        let mut a = [0u8; 16];
        a.copy_from_slice(b);
        Ok(Uuid(a))
    }

    /// An 8 bit colour as stored (red, green, blue, then a transparency byte where 0 is opaque).
    pub fn colour(&mut self) -> Result<[u8; 4]> {
        let b = self.bytes(4, "a colour")?;
        Ok([b[0], b[1], b[2], b[3]])
    }

    /// A UTF-16 string: an element count that includes the terminator, then the elements.
    pub fn wstring(&mut self) -> Result<String> {
        let n = self.u32()? as usize;
        if n == 0 {
            return Ok(String::new());
        }
        if n & 0x0F00_0000 != 0 || n.saturating_mul(2) > self.left() {
            return malformed("a 3DM string is longer than its chunk");
        }
        let b = self.bytes(n * 2, "a string")?;
        let units: Vec<u16> = b.chunks_exact(2).map(|c| u16::from_le_bytes([c[0], c[1]])).take_while(|&u| u != 0).collect();
        Ok(String::from_utf16_lossy(&units))
    }

    /// A byte string with an element count that includes the terminator.
    pub fn string8(&mut self) -> Result<String> {
        let n = self.u32()? as usize;
        if n == 0 {
            return Ok(String::new());
        }
        if n > self.left() {
            return malformed("a 3DM string is longer than its chunk");
        }
        let b = self.bytes(n, "a string")?;
        let end = b.iter().position(|&c| c == 0).unwrap_or(b.len());
        Ok(String::from_utf8_lossy(&b[..end]).into_owned())
    }

    /// An array of 32 bit integers with its count in front.
    pub fn int_array(&mut self) -> Result<Vec<i32>> {
        let n = self.u32()? as usize;
        if n.saturating_mul(4) > self.left() {
            return malformed("a 3DM array is longer than its chunk");
        }
        (0..n).map(|_| self.i32()).collect()
    }

    /// An array of ids with its count in front.
    pub fn uuid_array(&mut self) -> Result<Vec<Uuid>> {
        let n = self.u32()? as usize;
        if n.saturating_mul(16) > self.left() {
            return malformed("a 3DM id list is longer than its chunk");
        }
        (0..n).map(|_| self.uuid()).collect()
    }

    /// The one byte chunk version: major in the high nibble, minor in the low one.
    pub fn version(&mut self) -> Result<(u8, u8)> {
        let v = self.u8()?;
        Ok((v >> 4, v & 0x0F))
    }

    /// Reads the next chunk header and its body, checking the body's checksum when the typecode carries one.
    pub fn chunk(&mut self) -> Result<Chunk<'a>> {
        let tc = self.u32()?;
        let value = if self.big { self.i64()? } else { self.u32()? as i64 };
        if tc & TC_SHORT != 0 {
            return Ok(Chunk { tc, value, body: &[], crc_ok: true });
        }
        if value < 0 || value as u64 > self.left() as u64 {
            return Err(IoError::Malformed(format!("a 3DM chunk ({tc:#010x}) is longer than the data around it")));
        }
        let all = self.bytes(value as usize, "a chunk")?;
        if tc & TC_CRC != 0 && all.len() >= 4 {
            let (body, tail) = all.split_at(all.len() - 4);
            let stored = u32::from_le_bytes([tail[0], tail[1], tail[2], tail[3]]);
            return Ok(Chunk { tc, value, body, crc_ok: true }.with_crc(stored));
        }
        Ok(Chunk { tc, value, body: all, crc_ok: true })
    }

    /// Reads a chunk that must have the given typecode and returns a cursor over its body.
    pub fn expect(&mut self, tc: u32, what: &str) -> Result<Cursor<'a>> {
        let c = self.chunk()?;
        if c.tc != tc {
            return Err(IoError::Malformed(format!("expected {what} in the 3DM data, found chunk {:#010x}", c.tc)));
        }
        Ok(self.sub(c.body))
    }

    /// An anonymous chunk with a major and minor version written as two integers.
    pub fn versioned_chunk(&mut self, what: &str) -> Result<(i32, i32, Cursor<'a>)> {
        let mut c = self.expect(TC_ANON, what)?;
        let major = c.i32()?;
        let minor = c.i32()?;
        Ok((major, minor, c))
    }

    pub fn sub(&self, body: &'a [u8]) -> Cursor<'a> {
        Cursor { data: body, pos: 0, big: self.big }
    }

    /// A compressed buffer of exactly `expect` bytes (or empty when the file stored none).
    pub fn compressed(&mut self, expect: usize, what: &str) -> Result<Option<Vec<u8>>> {
        let size = self.u32()? as usize;
        if size == 0 {
            return Ok(None);
        }
        if size != expect {
            return Err(IoError::Malformed(format!("the 3DM {what} buffer has {size} bytes where {expect} were expected")));
        }
        if size > MAX_BUFFER {
            return malformed("a 3DM buffer is too large");
        }
        let crc = self.u32()?;
        let method = self.u8()?;
        let data = match method {
            0 => self.bytes(size, "an uncompressed buffer")?.to_vec(),
            1 => {
                let c = self.chunk()?;
                if c.tc != TC_ANON {
                    return malformed("a 3DM compressed buffer is missing its data chunk");
                }
                zlib_decompress(c.body, size)?
            }
            _ => return malformed("a 3DM buffer names an unknown compression method"),
        };
        if data.len() != size {
            return Err(IoError::Malformed(format!("the 3DM {what} buffer expanded to {} bytes, not {size}", data.len())));
        }
        if crc32(&data) != crc {
            return Err(IoError::Malformed(format!("the 3DM {what} buffer failed its checksum")));
        }
        Ok(Some(data))
    }
}

impl<'a> Chunk<'a> {
    fn with_crc(mut self, stored: u32) -> Self {
        self.crc_ok = crc32(self.body) == stored;
        self
    }
}

/// Splits a chunk body into the chunks it holds, stopping at the first that does not fit.
pub fn children<'a>(body: &'a [u8], big: bool) -> Result<Vec<Chunk<'a>>> {
    let mut c = Cursor::new(body, big);
    let mut out = Vec::new();
    while c.left() >= if big { 12 } else { 8 } {
        out.push(c.chunk()?);
    }
    Ok(out)
}

pub fn f32_values(bytes: &[u8]) -> impl Iterator<Item = f32> + '_ {
    bytes.chunks_exact(4).map(|c| f32::from_le_bytes([c[0], c[1], c[2], c[3]]))
}

pub fn u32_values(bytes: &[u8]) -> impl Iterator<Item = u32> + '_ {
    bytes.chunks_exact(4).map(|c| u32::from_le_bytes([c[0], c[1], c[2], c[3]]))
}
