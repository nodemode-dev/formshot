use super::zlib::huffman;
use crate::error::{IoError, Result};

const ENCSIZE: usize = (1 << 16) + 1;
const SHORT_ZEROCODE_RUN: u64 = 59;
const LONG_ZEROCODE_RUN: u64 = 63;
const SHORTEST_LONG_RUN: usize = 2 + (LONG_ZEROCODE_RUN - SHORT_ZEROCODE_RUN) as usize;
const LONGEST_LONG_RUN: usize = 255 + SHORTEST_LONG_RUN;

struct Out {
    bytes: Vec<u8>,
    c: u64,
    lc: u32,
}

impl Out {
    #[inline]
    fn bits(&mut self, n: u32, v: u64) {
        self.c = (self.c << n) | v;
        self.lc += n;
        while self.lc >= 8 {
            self.lc -= 8;
            self.bytes.push((self.c >> self.lc) as u8);
        }
    }

    #[inline]
    fn code(&mut self, code: u64) {
        self.bits((code & 63) as u32, code >> 6);
    }

    fn finish(&mut self) {
        if self.lc > 0 {
            self.bytes.push((self.c << (8 - self.lc)) as u8);
        }
    }
}

fn canonical(code: &mut [u64]) {
    let mut n = [0u64; 59];
    for &c in code.iter() {
        n[c as usize] += 1;
    }
    let mut c = 0u64;
    for i in (1..=58).rev() {
        let nc = (c + n[i]) >> 1;
        n[i] = c;
        c = nc;
    }
    for e in code.iter_mut() {
        let l = *e as usize;
        if l > 0 {
            *e = l as u64 | (n[l] << 6);
            n[l] += 1;
        }
    }
}

fn send(out: &mut Out, s: u64, run: usize, rlc: u64) {
    if (s & 63) + (rlc & 63) + 8 < (s & 63) * run as u64 {
        out.code(s);
        out.code(rlc);
        out.bits(8, run as u64);
    } else {
        for _ in 0..=run {
            out.code(s);
        }
    }
}

fn huf_compress(raw: &[u16]) -> Result<Vec<u8>> {
    if raw.is_empty() {
        return Ok(Vec::new());
    }
    let mut freq = vec![0u32; ENCSIZE];
    for &v in raw {
        freq[v as usize] += 1;
    }
    let im = freq.iter().position(|&f| f > 0).unwrap_or(0);
    let imax = freq.iter().rposition(|&f| f > 0).unwrap_or(0) + 1;
    freq[imax] = 1;
    let mut shift = 0;
    let lens = loop {
        let l = huffman(&freq, shift);
        if l.iter().all(|&x| x <= 58) {
            break l;
        }
        shift += 1;
    };
    let mut code: Vec<u64> = lens.iter().map(|&l| l as u64).collect();
    canonical(&mut code);
    let mut out = Out { bytes: vec![0; 20], c: 0, lc: 0 };
    let mut i = im;
    while i <= imax {
        let l = code[i] & 63;
        if l == 0 {
            let mut run = 1;
            while i < imax && run < LONGEST_LONG_RUN && code[i + 1] & 63 == 0 {
                i += 1;
                run += 1;
            }
            if run >= 2 {
                if run >= SHORTEST_LONG_RUN {
                    out.bits(6, LONG_ZEROCODE_RUN);
                    out.bits(8, (run - SHORTEST_LONG_RUN) as u64);
                } else {
                    out.bits(6, SHORT_ZEROCODE_RUN + run as u64 - 2);
                }
                i += 1;
                continue;
            }
        }
        out.bits(6, l);
        i += 1;
    }
    out.finish();
    let table_len = out.bytes.len() - 20;
    let data_start = out.bytes.len();
    out.c = 0;
    out.lc = 0;
    let rlc = code[imax];
    let mut s = raw[0];
    let mut run = 0usize;
    for &v in &raw[1..] {
        if v == s && run < 255 {
            run += 1;
        } else {
            send(&mut out, code[s as usize], run, rlc);
            run = 0;
        }
        s = v;
    }
    send(&mut out, code[s as usize], run, rlc);
    let tail = out.lc;
    out.finish();
    let nbits = (out.bytes.len() - data_start - usize::from(tail > 0)) * 8 + tail as usize;
    if nbits > u32::MAX as usize {
        return Err(IoError::InvalidData("a PIZ block is too large".into()));
    }
    for (k, v) in [im as u32, imax as u32, table_len as u32, nbits as u32, 0].into_iter().enumerate() {
        out.bytes[k * 4..k * 4 + 4].copy_from_slice(&v.to_le_bytes());
    }
    Ok(out.bytes)
}

fn wenc14(a: u16, b: u16) -> (u16, u16) {
    let (a, b) = (a as i16 as i32, b as i16 as i32);
    (((a + b) >> 1) as i16 as u16, (a - b) as i16 as u16)
}

fn wenc16(a: u16, b: u16) -> (u16, u16) {
    let ao = (a as i32 + 0x8000) & 0xffff;
    let mut m = (ao + b as i32) >> 1;
    let d = ao - b as i32;
    if d < 0 {
        m = (m + 0x8000) & 0xffff;
    }
    (m as u16, (d & 0xffff) as u16)
}

fn wavelet(v: &mut [u16], base: usize, nx: usize, ox: usize, ny: usize, oy: usize, max: u16) {
    let enc = if max < (1 << 14) { wenc14 } else { wenc16 };
    let n = nx.min(ny);
    let mut p = 1usize;
    let mut p2 = 2usize;
    while p2 <= n {
        let (oy1, oy2, ox1, ox2) = (oy * p, oy * p2, ox * p, ox * p2);
        let ey = base + oy * (ny - p2);
        let mut py = base;
        while py <= ey {
            let ex = py + ox * (nx - p2);
            let mut px = py;
            while px <= ex {
                let (p01, p10) = (px + ox1, px + oy1);
                let p11 = p10 + ox1;
                let (i00, i01) = enc(v[px], v[p01]);
                let (i10, i11) = enc(v[p10], v[p11]);
                (v[px], v[p10]) = enc(i00, i10);
                (v[p01], v[p11]) = enc(i01, i11);
                px += ox2;
            }
            if nx & p != 0 {
                let p10 = px + oy1;
                let (i00, h) = enc(v[px], v[p10]);
                v[p10] = h;
                v[px] = i00;
            }
            py += oy2;
        }
        if ny & p != 0 {
            let ex = py + ox * (nx - p2);
            let mut px = py;
            while px <= ex {
                let p01 = px + ox1;
                let (i00, h) = enc(v[px], v[p01]);
                v[p01] = h;
                v[px] = i00;
                px += ox2;
            }
        }
        p = p2;
        p2 <<= 1;
    }
}

/// One PIZ block of `lines` scanlines `width` wide from the uncompressed line layout; `half[c]` says whether channel
/// `c` holds one 16-bit word per sample (half) or two (float).
pub(super) fn encode(raw: &[u8], width: usize, lines: usize, half: &[bool]) -> Result<Vec<u8>> {
    let sizes: Vec<usize> = half.iter().map(|&h| if h { 1 } else { 2 }).collect();
    let total: usize = sizes.iter().map(|s| width * lines * s).sum();
    let mut v = vec![0u16; total];
    let mut starts = Vec::with_capacity(sizes.len());
    let mut s = 0;
    for &sz in &sizes {
        starts.push(s);
        s += width * lines * sz;
    }
    let mut at = 0;
    for y in 0..lines {
        for (c, &sz) in sizes.iter().enumerate() {
            let n = width * sz;
            let dst = starts[c] + y * n;
            for (k, w) in raw[at..at + 2 * n].as_chunks::<2>().0.iter().enumerate() {
                v[dst + k] = u16::from_le_bytes([w[0], w[1]]);
            }
            at += 2 * n;
        }
    }
    let mut bitmap = vec![0u8; 8192];
    for &x in &v {
        bitmap[(x >> 3) as usize] |= 1 << (x & 7);
    }
    bitmap[0] &= !1;
    let min_nz = bitmap.iter().position(|&b| b != 0).unwrap_or(8191);
    let max_nz = bitmap.iter().rposition(|&b| b != 0).unwrap_or(0);
    let mut lut = vec![0u16; 1 << 16];
    let mut k = 0u32;
    for (i, l) in lut.iter_mut().enumerate() {
        if i == 0 || bitmap[i >> 3] & (1 << (i & 7)) != 0 {
            *l = k as u16;
            k += 1;
        }
    }
    let max_value = (k - 1) as u16;
    for x in v.iter_mut() {
        *x = lut[*x as usize];
    }
    for (c, &sz) in sizes.iter().enumerate() {
        for j in 0..sz {
            wavelet(&mut v, starts[c] + j, width, sz, lines, width * sz, max_value);
        }
    }
    let huf = huf_compress(&v)?;
    let mut out = Vec::with_capacity(huf.len() + 8200);
    out.extend_from_slice(&(min_nz as u16).to_le_bytes());
    out.extend_from_slice(&(max_nz as u16).to_le_bytes());
    if min_nz <= max_nz {
        out.extend_from_slice(&bitmap[min_nz..=max_nz]);
    }
    out.extend_from_slice(&(huf.len() as i32).to_le_bytes());
    out.extend_from_slice(&huf);
    Ok(out)
}
