use crate::error::{malformed, Result};

const LEN_BASE: [u16; 29] = [
    3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258,
];
const LEN_EXTRA: [u8; 29] = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
const DIST_BASE: [u16; 30] = [
    1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145,
    8193, 12289, 16385, 24577,
];
const DIST_EXTRA: [u8; 30] = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];
const CL_ORDER: [usize; 19] = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];

/// CRC-32 (IEEE) as used by PNG.
pub fn crc32(data: &[u8]) -> u32 {
    crc32_update(0xFFFF_FFFF, data) ^ 0xFFFF_FFFF
}

pub(crate) fn crc32_update(mut c: u32, data: &[u8]) -> u32 {
    static TABLE: std::sync::OnceLock<[u32; 256]> = std::sync::OnceLock::new();
    let t = TABLE.get_or_init(|| {
        let mut t = [0u32; 256];
        for (n, e) in t.iter_mut().enumerate() {
            let mut c = n as u32;
            for _ in 0..8 {
                c = if c & 1 != 0 { 0xEDB8_8320 ^ (c >> 1) } else { c >> 1 };
            }
            *e = c;
        }
        t
    });
    for &b in data {
        c = t[((c ^ b as u32) & 0xFF) as usize] ^ (c >> 8);
    }
    c
}

/// Adler-32 as used by zlib.
pub fn adler32(data: &[u8]) -> u32 {
    let (mut a, mut b) = (1u32, 0u32);
    for chunk in data.chunks(5552) {
        for &x in chunk {
            a += x as u32;
            b += a;
        }
        a %= 65521;
        b %= 65521;
    }
    (b << 16) | a
}

struct Bits<'a> {
    data: &'a [u8],
    pos: usize,
    buf: u64,
    cnt: u32,
    over: u32,
}

impl<'a> Bits<'a> {
    fn new(data: &'a [u8]) -> Self {
        Self { data, pos: 0, buf: 0, cnt: 0, over: 0 }
    }

    fn fill(&mut self) {
        while self.cnt <= 56 {
            let b = if self.pos < self.data.len() {
                self.data[self.pos]
            } else {
                self.over += 1;
                0
            };
            self.pos += 1;
            self.buf |= (b as u64) << self.cnt;
            self.cnt += 8;
        }
    }

    fn need(&mut self, n: u32) -> Result<u32> {
        if self.cnt < n {
            self.fill();
        }
        let v = (self.buf & ((1u64 << n) - 1)) as u32;
        self.buf >>= n;
        self.cnt -= n;
        self.check()?;
        Ok(v)
    }

    fn check(&self) -> Result<()> {
        if (self.over as u64) * 8 > self.cnt as u64 {
            return malformed("compressed data ends early");
        }
        Ok(())
    }

    fn align(&mut self) {
        let r = self.cnt % 8;
        self.buf >>= r;
        self.cnt -= r;
    }

    fn byte_pos(&self) -> usize {
        self.pos - (self.cnt / 8) as usize
    }
}

struct Table {
    lut: Vec<u16>,
    bits: u32,
}

impl Table {
    fn new(lengths: &[u8]) -> Result<Table> {
        let max = lengths.iter().copied().max().unwrap_or(0) as u32;
        if max == 0 {
            return Ok(Table { lut: vec![0; 2], bits: 1 });
        }
        let mut count = [0u32; 16];
        for &l in lengths {
            count[l as usize] += 1;
        }
        count[0] = 0;
        let mut left: i64 = 1;
        for &c in &count[1..16] {
            left = left * 2 - c as i64;
            if left < 0 {
                return malformed("over-subscribed Huffman code");
            }
        }
        let mut next = [0u32; 16];
        let mut code = 0u32;
        for l in 1..16 {
            code = (code + count[l - 1]) << 1;
            next[l] = code;
        }
        let mut lut = vec![0u16; 1 << max];
        for (sym, &l) in lengths.iter().enumerate() {
            if l == 0 {
                continue;
            }
            let l = l as u32;
            let c = next[l as usize];
            next[l as usize] += 1;
            let rev = c.reverse_bits() >> (32 - l);
            let mut k = rev;
            while k < (1 << max) {
                lut[k as usize] = ((sym as u16) << 4) | l as u16;
                k += 1 << l;
            }
        }
        Ok(Table { lut, bits: max })
    }

    fn decode(&self, b: &mut Bits) -> Result<u32> {
        if b.cnt < self.bits {
            b.fill();
        }
        let e = self.lut[(b.buf & ((1u64 << self.bits) - 1)) as usize];
        let l = (e & 15) as u32;
        if l == 0 {
            return malformed("invalid Huffman code");
        }
        b.buf >>= l;
        b.cnt -= l;
        b.check()?;
        Ok((e >> 4) as u32)
    }
}

fn fixed_tables() -> Result<(Table, Table)> {
    let mut l = [0u8; 288];
    l[..144].fill(8);
    l[144..256].fill(9);
    l[256..280].fill(7);
    l[280..].fill(8);
    Ok((Table::new(&l)?, Table::new(&[5u8; 30])?))
}

/// Inflates raw deflate data, refusing to produce more than `max_out` bytes; returns the output and bytes used.
pub fn inflate(data: &[u8], max_out: usize) -> Result<(Vec<u8>, usize)> {
    let mut out: Vec<u8> = Vec::new();
    let mut b = Bits::new(data);
    loop {
        let last = b.need(1)?;
        let kind = b.need(2)?;
        match kind {
            0 => {
                b.align();
                let len = b.need(16)? as usize;
                let nlen = b.need(16)? as usize;
                if len != !nlen & 0xFFFF {
                    return malformed("stored block length check failed");
                }
                for _ in 0..len {
                    if out.len() >= max_out {
                        return malformed("decompressed data is larger than declared");
                    }
                    out.push(b.need(8)? as u8);
                }
            }
            1 => {
                let (lit, dist) = fixed_tables()?;
                block(&mut b, &mut out, &lit, &dist, max_out)?;
            }
            2 => {
                let hlit = b.need(5)? as usize + 257;
                let hdist = b.need(5)? as usize + 1;
                let hclen = b.need(4)? as usize + 4;
                let mut cl = [0u8; 19];
                for &o in CL_ORDER.iter().take(hclen) {
                    cl[o] = b.need(3)? as u8;
                }
                let clt = Table::new(&cl)?;
                let mut lens = vec![0u8; hlit + hdist];
                let mut i = 0;
                while i < hlit + hdist {
                    let s = clt.decode(&mut b)?;
                    let (val, rep) = match s {
                        0..=15 => (s as u8, 1),
                        16 => {
                            if i == 0 {
                                return malformed("length repeat with nothing before it");
                            }
                            (lens[i - 1], 3 + b.need(2)? as usize)
                        }
                        17 => (0, 3 + b.need(3)? as usize),
                        _ => (0, 11 + b.need(7)? as usize),
                    };
                    if i + rep > hlit + hdist {
                        return malformed("code lengths overrun");
                    }
                    lens[i..i + rep].fill(val);
                    i += rep;
                }
                if lens[256] == 0 {
                    return malformed("no end-of-block code");
                }
                let lit = Table::new(&lens[..hlit])?;
                let dist = Table::new(&lens[hlit..])?;
                block(&mut b, &mut out, &lit, &dist, max_out)?;
            }
            _ => return malformed("invalid deflate block type"),
        }
        if last == 1 {
            break;
        }
    }
    b.align();
    Ok((out, b.byte_pos().min(data.len())))
}

fn block(b: &mut Bits, out: &mut Vec<u8>, lit: &Table, dist: &Table, max_out: usize) -> Result<()> {
    loop {
        let s = lit.decode(b)?;
        if s < 256 {
            if out.len() >= max_out {
                return malformed("decompressed data is larger than declared");
            }
            out.push(s as u8);
            continue;
        }
        if s == 256 {
            return Ok(());
        }
        let li = (s - 257) as usize;
        if li >= 29 {
            return malformed("invalid length code");
        }
        let len = LEN_BASE[li] as usize + b.need(LEN_EXTRA[li] as u32)? as usize;
        let di = dist.decode(b)? as usize;
        if di >= 30 {
            return malformed("invalid distance code");
        }
        let d = DIST_BASE[di] as usize + b.need(DIST_EXTRA[di] as u32)? as usize;
        if d > out.len() {
            return malformed("distance reaches before the start of the data");
        }
        if out.len() + len > max_out {
            return malformed("decompressed data is larger than declared");
        }
        let start = out.len() - d;
        for k in 0..len {
            let v = out[start + k];
            out.push(v);
        }
    }
}

/// Inflates a zlib stream (header, deflate data, Adler-32), refusing more than `max_out` bytes.
pub fn zlib_decompress(data: &[u8], max_out: usize) -> Result<Vec<u8>> {
    if data.len() < 6 {
        return malformed("zlib stream is cut short");
    }
    let (cmf, flg) = (data[0], data[1]);
    if cmf & 0x0F != 8 || !((cmf as u16) << 8 | flg as u16).is_multiple_of(31) {
        return malformed("bad zlib header");
    }
    if flg & 0x20 != 0 {
        return malformed("zlib preset dictionaries are not used by PNG");
    }
    let (out, used) = inflate(&data[2..], max_out)?;
    let at = 2 + used;
    let Some(sum) = data.get(at..at + 4) else {
        return malformed("zlib checksum is missing");
    };
    if u32::from_be_bytes([sum[0], sum[1], sum[2], sum[3]]) != adler32(&out) {
        return malformed("zlib checksum does not match");
    }
    Ok(out)
}

struct Writer {
    out: Vec<u8>,
    buf: u64,
    cnt: u32,
}

impl Writer {
    fn put(&mut self, v: u32, n: u32) {
        self.buf |= (v as u64) << self.cnt;
        self.cnt += n;
        while self.cnt >= 8 {
            self.out.push(self.buf as u8);
            self.buf >>= 8;
            self.cnt -= 8;
        }
    }

    fn flush(&mut self) {
        if self.cnt > 0 {
            self.out.push(self.buf as u8);
            self.buf = 0;
            self.cnt = 0;
        }
    }
}

fn huffman_lengths(freq: &[u32], limit: u8) -> Vec<u8> {
    let mut f: Vec<u64> = freq.iter().map(|&x| x as u64).collect();
    loop {
        let lens = huffman_once(&f);
        if lens.iter().all(|&l| l <= limit) {
            return lens;
        }
        for x in f.iter_mut() {
            if *x > 0 {
                *x = (*x >> 1).max(1);
            }
        }
    }
}

fn huffman_once(freq: &[u64]) -> Vec<u8> {
    let n = freq.len();
    let mut lens = vec![0u8; n];
    let live: Vec<usize> = (0..n).filter(|&i| freq[i] > 0).collect();
    if live.is_empty() {
        return lens;
    }
    if live.len() == 1 {
        lens[live[0]] = 1;
        return lens;
    }
    let mut weight: Vec<u64> = Vec::new();
    let mut parent: Vec<usize> = Vec::new();
    let mut heap = std::collections::BinaryHeap::new();
    for &i in &live {
        weight.push(freq[i]);
        parent.push(usize::MAX);
        heap.push(std::cmp::Reverse((freq[i], weight.len() - 1)));
    }
    while heap.len() > 1 {
        let std::cmp::Reverse((wa, a)) = heap.pop().unwrap_or(std::cmp::Reverse((0, 0)));
        let std::cmp::Reverse((wb, b)) = heap.pop().unwrap_or(std::cmp::Reverse((0, 0)));
        weight.push(wa + wb);
        parent.push(usize::MAX);
        let p = weight.len() - 1;
        parent[a] = p;
        parent[b] = p;
        heap.push(std::cmp::Reverse((wa + wb, p)));
    }
    for (k, &sym) in live.iter().enumerate() {
        let mut d = 0u32;
        let mut x = k;
        while parent[x] != usize::MAX {
            x = parent[x];
            d += 1;
        }
        lens[sym] = d.min(255) as u8;
    }
    lens
}

fn canonical(lens: &[u8]) -> Vec<u32> {
    let mut count = [0u32; 16];
    for &l in lens {
        count[l as usize] += 1;
    }
    count[0] = 0;
    let mut next = [0u32; 16];
    let mut code = 0;
    for l in 1..16 {
        code = (code + count[l - 1]) << 1;
        next[l] = code;
    }
    lens.iter()
        .map(|&l| {
            if l == 0 {
                0
            } else {
                let c = next[l as usize];
                next[l as usize] += 1;
                c.reverse_bits() >> (32 - l as u32)
            }
        })
        .collect()
}

fn len_code(len: usize) -> (usize, u32, u32) {
    let mut i = 28;
    while LEN_BASE[i] as usize > len {
        i -= 1;
    }
    (257 + i, (len - LEN_BASE[i] as usize) as u32, LEN_EXTRA[i] as u32)
}

fn dist_code(d: usize) -> (usize, u32, u32) {
    let mut i = 29;
    while DIST_BASE[i] as usize > d {
        i -= 1;
    }
    (i, (d - DIST_BASE[i] as usize) as u32, DIST_EXTRA[i] as u32)
}

#[derive(Clone, Copy)]
enum Tok {
    Lit(u8),
    Copy(u16, u16),
}

fn rle_lengths(lens: &[u8]) -> Vec<(u8, u8)> {
    let mut out = Vec::new();
    let mut i = 0;
    while i < lens.len() {
        let v = lens[i];
        let mut run = 1;
        while i + run < lens.len() && lens[i + run] == v {
            run += 1;
        }
        let mut left = run;
        if v == 0 {
            while left >= 11 {
                let n = left.min(138);
                out.push((18, (n - 11) as u8));
                left -= n;
            }
            if left >= 3 {
                out.push((17, (left - 3) as u8));
                left = 0;
            }
        } else {
            out.push((v, 0));
            left -= 1;
            while left >= 3 {
                let n = left.min(6);
                out.push((16, (n - 3) as u8));
                left -= n;
            }
        }
        for _ in 0..left {
            out.push((v, 0));
        }
        i += run;
    }
    out
}

fn write_block(w: &mut Writer, toks: &[Tok], raw: &[u8], last: bool) {
    let mut lf = vec![0u32; 286];
    let mut df = vec![0u32; 30];
    for t in toks {
        match *t {
            Tok::Lit(b) => lf[b as usize] += 1,
            Tok::Copy(l, d) => {
                lf[len_code(l as usize).0] += 1;
                df[dist_code(d as usize).0] += 1;
            }
        }
    }
    lf[256] += 1;
    let used_d = df.iter().filter(|&&f| f > 0).count();
    if used_d < 2 {
        df[0] = df[0].max(1);
        df[1] = df[1].max(1);
    }
    let ll = huffman_lengths(&lf, 15);
    let dl = huffman_lengths(&df, 15);
    let hlit = (257..=286).rev().find(|&n| ll[n - 1] != 0).unwrap_or(257).max(257);
    let hdist = (1..=30).rev().find(|&n| dl[n - 1] != 0).unwrap_or(1).max(1);
    let mut all = ll[..hlit].to_vec();
    all.extend_from_slice(&dl[..hdist]);
    let rle = rle_lengths(&all);
    let mut cf = vec![0u32; 19];
    for &(s, _) in &rle {
        cf[s as usize] += 1;
    }
    let cl = huffman_lengths(&cf, 7);
    let hclen = (4..=19).rev().find(|&n| cl[CL_ORDER[n - 1]] != 0).unwrap_or(4).max(4);
    let lc = canonical(&ll);
    let dc = canonical(&dl);
    let cc = canonical(&cl);

    let mut cost: u64 = 3 + 14 + 3 * hclen as u64;
    for &(s, _) in &rle {
        cost += cl[s as usize] as u64 + [2, 3, 7].get((s as usize).wrapping_sub(16)).copied().unwrap_or(0) as u64;
    }
    for t in toks {
        cost += match *t {
            Tok::Lit(b) => ll[b as usize] as u64,
            Tok::Copy(l, d) => {
                let (s, _, le) = len_code(l as usize);
                let (ds, _, de) = dist_code(d as usize);
                (ll[s] + dl[ds]) as u64 + (le + de) as u64
            }
        };
    }
    cost += ll[256] as u64;
    let stored_cost = (raw.len() as u64 + 5 * (raw.len() as u64 / 65535 + 1)) * 8 + 8;
    if cost > stored_cost {
        let chunks: Vec<&[u8]> = if raw.is_empty() { vec![&[][..]] } else { raw.chunks(65535).collect() };
        let n = chunks.len();
        for (k, c) in chunks.into_iter().enumerate() {
            w.put((last && k + 1 == n) as u32, 1);
            w.put(0, 2);
            w.flush();
            let len = c.len() as u16;
            w.out.extend_from_slice(&len.to_le_bytes());
            w.out.extend_from_slice(&(!len).to_le_bytes());
            w.out.extend_from_slice(c);
        }
        return;
    }
    w.put(last as u32, 1);
    w.put(2, 2);
    w.put((hlit - 257) as u32, 5);
    w.put((hdist - 1) as u32, 5);
    w.put((hclen - 4) as u32, 4);
    for &o in CL_ORDER.iter().take(hclen) {
        w.put(cl[o] as u32, 3);
    }
    for &(s, extra) in &rle {
        w.put(cc[s as usize], cl[s as usize] as u32);
        match s {
            16 => w.put(extra as u32, 2),
            17 => w.put(extra as u32, 3),
            18 => w.put(extra as u32, 7),
            _ => {}
        }
    }
    for t in toks {
        match *t {
            Tok::Lit(b) => w.put(lc[b as usize], ll[b as usize] as u32),
            Tok::Copy(l, d) => {
                let (s, ev, eb) = len_code(l as usize);
                w.put(lc[s], ll[s] as u32);
                w.put(ev, eb);
                let (ds, dv, db) = dist_code(d as usize);
                w.put(dc[ds], dl[ds] as u32);
                w.put(dv, db);
            }
        }
    }
    w.put(lc[256], ll[256] as u32);
}

/// Compresses with LZ77 (hash chains) and dynamic Huffman blocks, falling back to stored blocks.
pub fn deflate(data: &[u8]) -> Vec<u8> {
    const WIN: usize = 32768;
    const HBITS: u32 = 15;
    const CHAIN: usize = 48;
    let mut w = Writer { out: Vec::with_capacity(data.len() / 2 + 64), buf: 0, cnt: 0 };
    let mut head = vec![u32::MAX; 1 << HBITS];
    let mut prev = vec![u32::MAX; WIN];
    let hash = |i: usize| -> usize {
        let v = (data[i] as u32) | (data[i + 1] as u32) << 8 | (data[i + 2] as u32) << 16;
        (v.wrapping_mul(0x9E37_79B1) >> (32 - HBITS)) as usize
    };
    let mut toks: Vec<Tok> = Vec::with_capacity(1 << 16);
    let mut block_start = 0usize;
    let mut i = 0usize;
    let insert = |i: usize, head: &mut Vec<u32>, prev: &mut Vec<u32>| {
        if i + 2 < data.len() {
            let h = hash(i);
            prev[i % WIN] = head[h];
            head[h] = i as u32;
        }
    };
    while i < data.len() {
        let mut best_len = 0usize;
        let mut best_d = 0usize;
        if i + 2 < data.len() {
            let h = hash(i);
            let mut cand = head[h];
            let mut steps = 0;
            let max_len = (data.len() - i).min(258);
            while cand != u32::MAX && steps < CHAIN {
                let c = cand as usize;
                if c >= i || i - c > WIN - 1 {
                    break;
                }
                if data[c + best_len.min(max_len - 1)] == data[i + best_len.min(max_len - 1)] {
                    let mut l = 0;
                    while l < max_len && data[c + l] == data[i + l] {
                        l += 1;
                    }
                    if l > best_len {
                        best_len = l;
                        best_d = i - c;
                        if l == max_len {
                            break;
                        }
                    }
                }
                let p = prev[c % WIN];
                if p != u32::MAX && p as usize >= c {
                    break;
                }
                cand = p;
                steps += 1;
            }
        }
        if best_len >= 3 {
            toks.push(Tok::Copy(best_len as u16, best_d as u16));
            for k in 0..best_len {
                insert(i + k, &mut head, &mut prev);
            }
            i += best_len;
        } else {
            toks.push(Tok::Lit(data[i]));
            insert(i, &mut head, &mut prev);
            i += 1;
        }
        if toks.len() >= 1 << 16 {
            write_block(&mut w, &toks, &data[block_start..i], i >= data.len());
            toks.clear();
            block_start = i;
        }
    }
    if !toks.is_empty() || data.is_empty() || block_start < data.len() {
        write_block(&mut w, &toks, &data[block_start..], true);
    } else if block_start == data.len() && !data.is_empty() && w.out.is_empty() {
        write_block(&mut w, &[], &[], true);
    }
    w.flush();
    w.out
}

/// Wraps deflate output in a zlib stream.
pub fn zlib_compress(data: &[u8]) -> Vec<u8> {
    let mut out = vec![0x78, 0x9C];
    out.extend_from_slice(&deflate(data));
    out.extend_from_slice(&adler32(data).to_be_bytes());
    out
}
