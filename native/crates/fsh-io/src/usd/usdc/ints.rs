use super::lz4;
use crate::error::{malformed, Result};
use std::collections::HashMap;

/// A signed integer width USD's integer coding works on: 32 bits (small 8, medium 16) or 64 bits (small 16,
/// medium 32).
pub(super) trait Coded: Copy + Eq + std::hash::Hash + Ord + Default {
    const BYTES: usize;
    fn delta(self, prev: Self) -> Self;
    fn undelta(self, prev: Self) -> Self;
    fn code(self) -> u8;
    fn put(self, code: u8, out: &mut Vec<u8>);
    fn get(code: u8, b: &[u8]) -> Self;
}

impl Coded for i32 {
    const BYTES: usize = 4;
    fn delta(self, prev: Self) -> Self {
        self.wrapping_sub(prev)
    }
    fn undelta(self, prev: Self) -> Self {
        prev.wrapping_add(self)
    }
    fn code(self) -> u8 {
        if i8::try_from(self).is_ok() {
            1
        } else if i16::try_from(self).is_ok() {
            2
        } else {
            3
        }
    }
    fn put(self, code: u8, out: &mut Vec<u8>) {
        match code {
            1 => out.push(self as i8 as u8),
            2 => out.extend_from_slice(&(self as i16).to_le_bytes()),
            _ => out.extend_from_slice(&self.to_le_bytes()),
        }
    }
    fn get(code: u8, b: &[u8]) -> Self {
        match code {
            1 => b[0] as i8 as i32,
            2 => i16::from_le_bytes([b[0], b[1]]) as i32,
            _ => i32::from_le_bytes([b[0], b[1], b[2], b[3]]),
        }
    }
}

impl Coded for i64 {
    const BYTES: usize = 8;
    fn delta(self, prev: Self) -> Self {
        self.wrapping_sub(prev)
    }
    fn undelta(self, prev: Self) -> Self {
        prev.wrapping_add(self)
    }
    fn code(self) -> u8 {
        if i16::try_from(self).is_ok() {
            1
        } else if i32::try_from(self).is_ok() {
            2
        } else {
            3
        }
    }
    fn put(self, code: u8, out: &mut Vec<u8>) {
        match code {
            1 => out.extend_from_slice(&(self as i16).to_le_bytes()),
            2 => out.extend_from_slice(&(self as i32).to_le_bytes()),
            _ => out.extend_from_slice(&self.to_le_bytes()),
        }
    }
    fn get(code: u8, b: &[u8]) -> Self {
        match code {
            1 => i16::from_le_bytes([b[0], b[1]]) as i64,
            2 => i32::from_le_bytes([b[0], b[1], b[2], b[3]]) as i64,
            _ => {
                let mut a = [0u8; 8];
                a.copy_from_slice(&b[..8]);
                i64::from_le_bytes(a)
            }
        }
    }
}

fn width<T: Coded>(code: u8) -> usize {
    match code {
        0 => 0,
        1 => T::BYTES / 4,
        2 => T::BYTES / 2,
        _ => T::BYTES,
    }
}

fn encode<T: Coded>(values: &[T]) -> Vec<u8> {
    let mut out = Vec::new();
    if values.is_empty() {
        return out;
    }
    let mut common = T::default();
    let mut best = 0usize;
    let mut counts: HashMap<T, usize> = HashMap::new();
    let mut prev = T::default();
    for &v in values {
        let d = v.delta(prev);
        let c = counts.entry(d).or_insert(0);
        *c += 1;
        if *c > best || (*c == best && d > common) {
            best = *c;
            common = d;
        }
        prev = v;
    }
    let ncodes = (values.len() * 2).div_ceil(8);
    common.put(3, &mut out);
    let codes_at = out.len();
    out.resize(codes_at + ncodes, 0);
    let mut prev = T::default();
    for (i, &v) in values.iter().enumerate() {
        let d = v.delta(prev);
        prev = v;
        let code = if d == common { 0 } else { d.code() };
        out[codes_at + i / 4] |= code << (2 * (i % 4));
        if code != 0 {
            d.put(code, &mut out);
        }
    }
    out
}

fn decode<T: Coded>(b: &[u8], n: usize) -> Result<Vec<T>> {
    if n == 0 {
        return Ok(Vec::new());
    }
    let ncodes = (n * 2).div_ceil(8);
    if b.len() < T::BYTES + ncodes {
        return malformed("a compressed integer array is shorter than its codes");
    }
    let common = T::get(3, b);
    let codes = &b[T::BYTES..T::BYTES + ncodes];
    let mut at = T::BYTES + ncodes;
    let mut out = Vec::with_capacity(n);
    let mut prev = T::default();
    for i in 0..n {
        let code = (codes[i / 4] >> (2 * (i % 4))) & 3;
        let d = if code == 0 {
            common
        } else {
            let w = width::<T>(code);
            let Some(s) = b.get(at..at + w) else { return malformed("a compressed integer array is cut short") };
            at += w;
            T::get(code, s)
        };
        prev = d.undelta(prev);
        out.push(prev);
    }
    Ok(out)
}

/// Writes integers as USD's crate does: the u64 size of the compressed bytes, then the LZ4 framing around the
/// delta-coded integers.
pub(super) fn write<T: Coded>(values: &[T], out: &mut Vec<u8>) {
    let packed = lz4::compress(&encode(values));
    out.extend_from_slice(&(packed.len() as u64).to_le_bytes());
    out.extend_from_slice(&packed);
}

/// Reads `n` integers written by [`write`] at `at`; returns them and the offset after them.
pub(super) fn read<T: Coded>(b: &[u8], at: usize, n: usize) -> Result<(Vec<T>, usize)> {
    let Some(size) = b.get(at..at + 8) else { return malformed("a compressed integer array header is cut short") };
    let size = u64::from_le_bytes(size.try_into().unwrap_or_default());
    let Some(end) = usize::try_from(size).ok().and_then(|s| at.checked_add(8)?.checked_add(s)).filter(|&e| e <= b.len())
    else {
        return malformed("a compressed integer array runs past the end of the file");
    };
    if n / 4 > (end - at).saturating_mul(256) {
        return malformed("a compressed integer array claims more values than its bytes can hold");
    }
    let encoded_max = T::BYTES + (n * 2).div_ceil(8) + n * T::BYTES;
    let raw = lz4::decompress(&b[at + 8..end], encoded_max)?;
    Ok((decode(&raw, n)?, end))
}
